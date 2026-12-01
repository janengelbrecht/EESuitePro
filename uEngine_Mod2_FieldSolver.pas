{ ============================================================================
  EE-Suite Pro  -  uEngine_Mod2_FieldSolver.pas
  2D kvasi-statisk feltløser (finite difference / finite volume) til
  transmissionslinje-tværsnit.

  Metode
  ------
  * Laplace-ligningen  div(eps grad V) = 0  løses på et ikke-uniformt
    rektangulært gitter. Gitterlinjer placeres på alle geometrikanter og
    graderes geometrisk (faktor ~1.25) væk fra kanterne, så tynde ledere
    og kantfelter opløses fint uden et enormt gitter.
  * Finite-volume diskretisering: koblingskoefficienten for hver gitterkant
    er  eps0 * (sum af tilstødende celle-eps * halv cellehøjde) / kantlængde.
    Celle-permittiviteten tages fra cellens midtpunkt.
  * Successive over-relaxation (SOR).
  * Kapacitans pr. længde findes af den diskrete feltenergi
    W = 1/2 * sum a_k (dV_k)^2  (stationær -> 2. ordens nøjagtig).
  * Hver løsning udføres med dielektrikum og i luft (eps_r = 1):
        Z0 = 1 / (c0 * sqrt(C * Cair)),   eps_eff = C / Cair
  * To ledere: even-mode (+1,+1) og odd-mode (+1,-1) excitation giver
    Ce og Co pr. leder og dermed Z0e, Z0o, Zdiff = 2*Z0o, Zcm = Z0e/2.

  Randbetingelser: y = 0 er altid jordplan. Toppen er enten jordplan
  (stripline) eller en fjern jordet rand (microstrip, åbent rum tilnærmet
  ved stor afstand). Sidevæggene er Neumann (magnetisk væg) i stor afstand.
  Ekstra jordledere (f.eks. GCPW-sideplaner) angives som ledere på net 0.
  ============================================================================ }
unit uEngine_Mod2_FieldSolver;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Math;

type
  TFSRect = record
    X1, Y1, X2, Y2: Double;
  end;

  TFSConductor = record
    R: TFSRect;
    Net: Integer;     { 0 = jord, 1 = leder A, 2 = leder B }
  end;

  TFSDielectric = record
    R: TFSRect;
    Er: Double;       { senere rektangler overskriver tidligere }
  end;

  TFSProblem = record
    Width, Height: Double;      { domæne [0..Width] x [0..Height]  (m) }
    TopIsGround: Boolean;       { informativ: toppen er altid jordet }
    BackgroundEr: Double;
    Conductors: array of TFSConductor;
    Dielectrics: array of TFSDielectric;
    MinCell: Double;            { 0 = automatisk }
    MaxCell: Double;            { 0 = automatisk }
  end;

  TFSResult = record
    OK: Boolean;
    Msg: string;
    NumLines: Integer;
    { enkelt leder }
    C, Cair: Double;            { F/m }
    Z0, EpsEff: Double;
    { koblet par (pr. leder) }
    Ce, Co, CeAir, CoAir: Double;
    Z0e, Z0o, EpsEffE, EpsEffO: Double;
    Zdiff, Zcm: Double;
    Nodes, Iterations: Integer;
  end;

function FSRect(X1, Y1, X2, Y2: Double): TFSRect;
procedure FSInit(out P: TFSProblem; AWidth, AHeight: Double; ATopGround: Boolean);
procedure FSAddConductor(var P: TFSProblem; const R: TFSRect; Net: Integer);
procedure FSAddDielectric(var P: TFSProblem; const R: TFSRect; Er: Double);
{ Løser problemet. NumLines = 1 eller 2 (antal signalnet) }
function FSSolve(const P: TFSProblem; NumLines: Integer): TFSResult;
{ Kun luft-kapacitans (bruges til Wheeler-tab): returnerer Z0 i luft }
function FSSolveAirZ0(const P: TFSProblem; NumLines: Integer; OddMode: Boolean): Double;

const
  FS_C0 = 299792458.0;
  FS_EPS0 = 8.8541878128e-12;

implementation

type
  TGrid = record
    X, Y: array of Double;
    Nx, Ny: Integer;            { antal knuder i hver retning }
    EpsCell: array of Double;   { (Nx-1)*(Ny-1) celler }
    Fixed: array of Boolean;    { knuder med fast potential }
    NetOf: array of Integer;    { net for faste knuder (-1 = rand/jord) }
    aE, aN: array of Double;    { koblingskoefficient mod øst/nord }
  end;

function FSRect(X1, Y1, X2, Y2: Double): TFSRect;
begin
  Result.X1 := Min(X1, X2);
  Result.X2 := Max(X1, X2);
  Result.Y1 := Min(Y1, Y2);
  Result.Y2 := Max(Y1, Y2);
end;

procedure FSInit(out P: TFSProblem; AWidth, AHeight: Double; ATopGround: Boolean);
begin
  P.Width := AWidth;
  P.Height := AHeight;
  P.TopIsGround := ATopGround;
  P.BackgroundEr := 1.0;
  P.Conductors := nil;
  P.Dielectrics := nil;
  P.MinCell := 0;
  P.MaxCell := 0;
end;

procedure FSAddConductor(var P: TFSProblem; const R: TFSRect; Net: Integer);
begin
  SetLength(P.Conductors, Length(P.Conductors) + 1);
  P.Conductors[High(P.Conductors)].R := R;
  P.Conductors[High(P.Conductors)].Net := Net;
end;

procedure FSAddDielectric(var P: TFSProblem; const R: TFSRect; Er: Double);
begin
  SetLength(P.Dielectrics, Length(P.Dielectrics) + 1);
  P.Dielectrics[High(P.Dielectrics)].R := R;
  P.Dielectrics[High(P.Dielectrics)].Er := Er;
end;

{ ------------------------------------------------------------ gitter -- }

type
  TDynD = array of Double;

procedure SortDyn(var A: TDynD);
var
  i, j: Integer;
  T: Double;
begin
  { indsættelsessortering – få elementer }
  for i := 1 to High(A) do
  begin
    T := A[i];
    j := i - 1;
    while (j >= 0) and (A[j] > T) do
    begin
      A[j + 1] := A[j];
      Dec(j);
    end;
    A[j + 1] := T;
  end;
end;

{ Underopdeler intervallet [A, B] med fine celler ved begge ender }
procedure SubdivideInterval(A, B, HMin, HMax, Ratio: Double; var Pts: TDynD);
var
  Len, H, Tot, Mid, Step: Double;
  Steps: TDynD;
  NS, NM, i: Integer;
  Pos: Double;

  procedure Push(V: Double);
  begin
    SetLength(Pts, Length(Pts) + 1);
    Pts[High(Pts)] := V;
  end;

begin
  Len := B - A;
  if Len <= 0 then Exit;
  if Len <= 2.5 * HMin then
  begin
    NM := Max(1, Round(Len / HMin));
    for i := 1 to NM - 1 do Push(A + Len * i / NM);
    Exit;
  end;
  Steps := nil;
  NS := 0;
  H := HMin;
  Tot := 0;
  while (Tot + H < Len / 2) and (H < HMax) do
  begin
    SetLength(Steps, NS + 1);
    Steps[NS] := H;
    Inc(NS);
    Tot := Tot + H;
    H := H * Ratio;
  end;
  Mid := Len - 2 * Tot;
  Step := Min(H, HMax);
  NM := Max(1, Ceil(Mid / Step - 1e-9));
  Pos := A;
  for i := 0 to NS - 1 do
  begin
    Pos := Pos + Steps[i];
    Push(Pos);
  end;
  for i := 1 to NM - 1 do Push(A + Tot + Mid * i / NM);
  if NS > 0 then
  begin
    Pos := A + Tot + Mid;
    Push(Pos);
    for i := NS - 1 downto 1 do
    begin
      Pos := Pos + Steps[i];
      Push(Pos);
    end;
  end;
end;

function BuildAxis(var Keys: TDynD; HMin, HMax: Double): TDynD;
var
  U: TDynD;
  i, n: Integer;
  Tol: Double;
begin
  SortDyn(Keys);
  Tol := HMin * 1e-3;
  U := nil;
  n := 0;
  for i := 0 to High(Keys) do
    if (n = 0) or (Keys[i] - U[n - 1] > Tol) then
    begin
      SetLength(U, n + 1);
      U[n] := Keys[i];
      Inc(n);
    end;
  Result := nil;
  for i := 0 to n - 1 do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := U[i];
    if i < n - 1 then
      SubdivideInterval(U[i], U[i + 1], HMin, HMax, 1.25, Result);
  end;
end;

function InRect(const R: TFSRect; X, Y, Tol: Double): Boolean; inline;
begin
  Result := (X >= R.X1 - Tol) and (X <= R.X2 + Tol) and (Y >= R.Y1 - Tol) and (Y <= R.Y2 + Tol);
end;

procedure BuildGrid(const P: TFSProblem; out G: TGrid);
var
  KX, KY: TDynD;
  i, j, k, Idx: Integer;
  MinFeat, HMin, HMax, Xc, Yc, Er, Tol, hxw, hxe, hys, hyn: Double;

  procedure AddK(var A: TDynD; V: Double);
  begin
    SetLength(A, Length(A) + 1);
    A[High(A)] := V;
  end;

  procedure Feat(V: Double);
  begin
    if V > 1e-12 then MinFeat := Min(MinFeat, V);
  end;

  function CellEps(ci, cj: Integer): Double;
  begin
    if (ci < 0) or (cj < 0) or (ci >= G.Nx - 1) or (cj >= G.Ny - 1) then
      Exit(0);
    Result := G.EpsCell[cj * (G.Nx - 1) + ci];
  end;

begin
  KX := nil;
  KY := nil;
  AddK(KX, 0);
  AddK(KX, P.Width);
  AddK(KY, 0);
  AddK(KY, P.Height);
  MinFeat := Min(P.Width, P.Height);
  for k := 0 to High(P.Conductors) do
    with P.Conductors[k].R do
    begin
      AddK(KX, X1); AddK(KX, X2); AddK(KY, Y1); AddK(KY, Y2);
      Feat(X2 - X1); Feat(Y2 - Y1); Feat(Y1);
    end;
  for k := 0 to High(P.Dielectrics) do
    with P.Dielectrics[k].R do
    begin
      AddK(KX, Max(0, Min(P.Width, X1))); AddK(KX, Max(0, Min(P.Width, X2)));
      AddK(KY, Max(0, Min(P.Height, Y1))); AddK(KY, Max(0, Min(P.Height, Y2)));
      Feat(Y2 - Y1);
    end;
  { afstande mellem ledere (gap) som feature }
  for i := 0 to High(P.Conductors) do
    for j := 0 to High(P.Conductors) do
      if i <> j then
      begin
        Feat(P.Conductors[j].R.X1 - P.Conductors[i].R.X2);
        Feat(P.Conductors[j].R.Y1 - P.Conductors[i].R.Y2);
      end;
  if P.MinCell > 0 then HMin := P.MinCell else HMin := MinFeat / 12;
  if P.MaxCell > 0 then HMax := P.MaxCell else HMax := Max(HMin * 4, MinFeat * 4);
  { begræns gitterets størrelse: ingen celle mindre end 1/4000 af domænet }
  HMin := Max(HMin, Max(P.Width, P.Height) / 4000);
  HMax := Max(HMax, HMin);
  { kantområder langt væk kan være grovere }
  G.X := BuildAxis(KX, HMin, Max(HMax, P.Width / 40));
  G.Y := BuildAxis(KY, HMin, Max(HMax, P.Height / 40));
  G.Nx := Length(G.X);
  G.Ny := Length(G.Y);
  { celle-permittivitet }
  SetLength(G.EpsCell, (G.Nx - 1) * (G.Ny - 1));
  for j := 0 to G.Ny - 2 do
    for i := 0 to G.Nx - 2 do
    begin
      Xc := 0.5 * (G.X[i] + G.X[i + 1]);
      Yc := 0.5 * (G.Y[j] + G.Y[j + 1]);
      Er := P.BackgroundEr;
      for k := 0 to High(P.Dielectrics) do
        if InRect(P.Dielectrics[k].R, Xc, Yc, 0) then Er := P.Dielectrics[k].Er;
      G.EpsCell[j * (G.Nx - 1) + i] := Er;
    end;
  { faste knuder }
  Tol := HMin * 1e-3;
  SetLength(G.Fixed, G.Nx * G.Ny);
  SetLength(G.NetOf, G.Nx * G.Ny);
  for j := 0 to G.Ny - 1 do
    for i := 0 to G.Nx - 1 do
    begin
      Idx := j * G.Nx + i;
      G.Fixed[Idx] := (j = 0) or (j = G.Ny - 1);
      G.NetOf[Idx] := 0;
      for k := 0 to High(P.Conductors) do
        if InRect(P.Conductors[k].R, G.X[i], G.Y[j], Tol) then
        begin
          G.Fixed[Idx] := True;
          G.NetOf[Idx] := P.Conductors[k].Net;
        end;
    end;
  { koblingskoefficienter (uden eps0; ganges på i energien) }
  SetLength(G.aE, G.Nx * G.Ny);
  SetLength(G.aN, G.Nx * G.Ny);
  for j := 0 to G.Ny - 1 do
    for i := 0 to G.Nx - 1 do
    begin
      Idx := j * G.Nx + i;
      if j > 0 then hys := G.Y[j] - G.Y[j - 1] else hys := 0;
      if j < G.Ny - 1 then hyn := G.Y[j + 1] - G.Y[j] else hyn := 0;
      if i > 0 then hxw := G.X[i] - G.X[i - 1] else hxw := 0;
      if i < G.Nx - 1 then hxe := G.X[i + 1] - G.X[i] else hxe := 0;
      if i < G.Nx - 1 then
        G.aE[Idx] := (CellEps(i, j - 1) * hys * 0.5 + CellEps(i, j) * hyn * 0.5) / hxe
      else
        G.aE[Idx] := 0;
      if j < G.Ny - 1 then
        G.aN[Idx] := (CellEps(i - 1, j) * hxw * 0.5 + CellEps(i, j) * hxe * 0.5) / hyn
      else
        G.aN[Idx] := 0;
    end;
end;

{ Erstatter alle permittiviteter med 1 (luft) }
procedure MakeAirGrid(const P: TFSProblem; out G: TGrid);
var
  PA: TFSProblem;
  k: Integer;
begin
  PA := P;
  PA.Dielectrics := Copy(P.Dielectrics);
  for k := 0 to High(PA.Dielectrics) do PA.Dielectrics[k].Er := 1.0;
  PA.BackgroundEr := 1.0;
  BuildGrid(PA, G);
end;

{ Løser for givne net-potentialer (VNet[0..2]) og returnerer energien/eps0 }
function SolveEnergy(const G: TGrid; const VNet: array of Double; var V: array of Double;
  WarmStart: Boolean; out Iter: Integer): Double;
var
  i, j, Idx, it, MaxIt: Integer;
  Sum, SumA, NewV, dV, MaxD, Omega, a: Double;
begin
  if not WarmStart then
    for Idx := 0 to G.Nx * G.Ny - 1 do V[Idx] := 0;
  for Idx := 0 to G.Nx * G.Ny - 1 do
    if G.Fixed[Idx] then
    begin
      if (G.NetOf[Idx] >= 1) and (G.NetOf[Idx] <= High(VNet)) then
        V[Idx] := VNet[G.NetOf[Idx]]
      else
        V[Idx] := 0;
    end;
  Omega := 2.0 / (1.0 + Sin(Pi / Max(G.Nx, G.Ny)));
  Omega := Min(Omega, 1.97);
  MaxIt := 20000;
  it := 0;
  repeat
    Inc(it);
    MaxD := 0;
    for j := 1 to G.Ny - 2 do
      for i := 0 to G.Nx - 1 do
      begin
        Idx := j * G.Nx + i;
        if G.Fixed[Idx] then Continue;
        Sum := 0;
        SumA := 0;
        if i < G.Nx - 1 then
        begin
          a := G.aE[Idx];
          Sum := Sum + a * V[Idx + 1];
          SumA := SumA + a;
        end;
        if i > 0 then
        begin
          a := G.aE[Idx - 1];
          Sum := Sum + a * V[Idx - 1];
          SumA := SumA + a;
        end;
        a := G.aN[Idx];
        Sum := Sum + a * V[Idx + G.Nx];
        SumA := SumA + a;
        a := G.aN[Idx - G.Nx];
        Sum := Sum + a * V[Idx - G.Nx];
        SumA := SumA + a;
        if SumA <= 0 then Continue;
        NewV := Sum / SumA;
        dV := NewV - V[Idx];
        V[Idx] := V[Idx] + Omega * dV;
        if Abs(dV) > MaxD then MaxD := Abs(dV);
      end;
  until (MaxD < 1e-7) or (it >= MaxIt);
  Iter := it;
  { energi = 1/2 * sum a (dV)^2 }
  Sum := 0;
  for j := 0 to G.Ny - 1 do
    for i := 0 to G.Nx - 1 do
    begin
      Idx := j * G.Nx + i;
      if i < G.Nx - 1 then Sum := Sum + G.aE[Idx] * Sqr(V[Idx + 1] - V[Idx]);
      if j < G.Ny - 1 then Sum := Sum + G.aN[Idx] * Sqr(V[Idx + G.Nx] - V[Idx]);
    end;
  Result := 0.5 * Sum;
end;

function FSSolve(const P: TFSProblem; NumLines: Integer): TFSResult;
var
  G, GA: TGrid;
  V, VA: array of Double;
  It1, It2, It3, It4: Integer;
  We, Wo, WeA, WoA: Double;
begin
  Result := Default(TFSResult);
  Result.NumLines := NumLines;
  if (P.Width <= 0) or (P.Height <= 0) or (Length(P.Conductors) = 0) then
  begin
    Result.Msg := 'Ugyldig geometri';
    Exit;
  end;
  BuildGrid(P, G);
  MakeAirGrid(P, GA);
  if (G.Nx <> GA.Nx) or (G.Ny <> GA.Ny) then
  begin
    Result.Msg := 'Intern gitterfejl';
    Exit;
  end;
  Result.Nodes := G.Nx * G.Ny;
  SetLength(V, G.Nx * G.Ny);
  SetLength(VA, G.Nx * G.Ny);
  if NumLines <= 1 then
  begin
    We := SolveEnergy(G, [0, 1, 0], V, False, It1);
    VA := Copy(V);
    WeA := SolveEnergy(GA, [0, 1, 0], VA, True, It2);
    Result.C := 2 * We * FS_EPS0;
    Result.Cair := 2 * WeA * FS_EPS0;
    Result.Iterations := It1 + It2;
    if (Result.C <= 0) or (Result.Cair <= 0) then
    begin
      Result.Msg := 'Løsningen konvergerede ikke';
      Exit;
    end;
    Result.Z0 := 1 / (FS_C0 * Sqrt(Result.C * Result.Cair));
    Result.EpsEff := Result.C / Result.Cair;
  end
  else
  begin
    We := SolveEnergy(G, [0, 1, 1], V, False, It1);
    VA := Copy(V);
    WeA := SolveEnergy(GA, [0, 1, 1], VA, True, It2);
    Wo := SolveEnergy(G, [0, 1, -1], V, False, It3);
    VA := Copy(V);
    WoA := SolveEnergy(GA, [0, 1, -1], VA, True, It4);
    Result.Iterations := It1 + It2 + It3 + It4;
    { energi for par = Ce (even) hhv. Co (odd), pr. leder, i enheder af eps0 }
    Result.Ce := We * FS_EPS0;
    Result.CeAir := WeA * FS_EPS0;
    Result.Co := Wo * FS_EPS0;
    Result.CoAir := WoA * FS_EPS0;
    if (Result.Ce <= 0) or (Result.CeAir <= 0) or (Result.Co <= 0) or (Result.CoAir <= 0) then
    begin
      Result.Msg := 'Løsningen konvergerede ikke';
      Exit;
    end;
    Result.Z0e := 1 / (FS_C0 * Sqrt(Result.Ce * Result.CeAir));
    Result.Z0o := 1 / (FS_C0 * Sqrt(Result.Co * Result.CoAir));
    Result.EpsEffE := Result.Ce / Result.CeAir;
    Result.EpsEffO := Result.Co / Result.CoAir;
    Result.Zdiff := 2 * Result.Z0o;
    Result.Zcm := Result.Z0e / 2;
    Result.Z0 := Sqrt(Result.Z0e * Result.Z0o);
    Result.EpsEff := 0.5 * (Result.EpsEffE + Result.EpsEffO);
  end;
  Result.OK := True;
  Result.Msg := Format('2D FD: %d knuder, %d iterationer', [Result.Nodes, Result.Iterations]);
end;

function FSSolveAirZ0(const P: TFSProblem; NumLines: Integer; OddMode: Boolean): Double;
var
  GA: TGrid;
  VA: array of Double;
  It: Integer;
  W: Double;
begin
  MakeAirGrid(P, GA);
  SetLength(VA, GA.Nx * GA.Ny);
  if NumLines <= 1 then
  begin
    W := SolveEnergy(GA, [0, 1, 0], VA, False, It);
    W := 2 * W;
  end
  else if OddMode then
    W := SolveEnergy(GA, [0, 1, -1], VA, False, It)
  else
    W := SolveEnergy(GA, [0, 1, 1], VA, False, It);
  if W <= 0 then Exit(0);
  { i luft: Z0 = 1/(c0*C) }
  Result := 1 / (FS_C0 * W * FS_EPS0);
end;

end.
