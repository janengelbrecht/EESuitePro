{ ============================================================================
  EE-Suite Pro  -  uEngine_Mod6_Match.pas
  Modul 6 motor: impedanstilpasning med L-, Pi- og T-netværk.

  Opgave: tilpas en kompleks kilde Z_S = R_S + jX_S til en kompleks last
  Z_L = R_L + jX_L ved f0, dvs. netværket skal (set fra kilden) vise
  Z_in = Z_S* (konjugeret tilpasning = maksimal effektoverførsel).

  L-netværk (to elementer, Q er låst af impedansforholdet)
  ---------------------------------------------------------
  Type A: shunt ved lasten, serie mod kilden.
      Y_L = G_L + jB_L.   Shunt-elementet giver Y1 = G_L + jB'
      Re(1/Y1) = R_S  =>  B' = ±sqrt(G_L/R_S - G_L²)   (kræver R_S·G_L <= 1)
      B_shunt = B' - B_L,   X_serie = -X_S - Im(1/Y1),   Q = |B'|/G_L
  Type B: serie ved lasten, shunt mod kilden.
      Y_S = G_S + jB_S.   Serie-elementet giver Z1 = R_L + jX'
      Re(1/Z1) = G_S  =>  X' = ±sqrt(R_L/G_S - R_L²)   (kræver R_L·G_S <= 1)
      X_serie = X' - X_L,   B_shunt = -B_S - Im(1/Z1),   Q = |X'|/R_L
  Der findes op til fire løsninger (to af hver type).

  Pi-netværk (shunt - serie - shunt) og T-netværk (serie - shunt - serie)
  ------------------------------------------------------------------------
  Opdeles i to L-netværk mod en virtuel, reel modstand R_v:
      Pi: R_v = R_p,max/(Q²+1), hvor R_p = 1/G er parallel-ækvivalenten.
          Kræver R_v <= R_p,min, dvs. Q >= Q_min = sqrt(R_p,max/R_p,min - 1).
      T:  R_v = R_s,min·(Q²+1) med seriedelene R_S, R_L.
          Kræver R_v >= R_s,max, dvs. Q >= Q_min = sqrt(R_max/R_min - 1).
  De to midterste elementer lægges sammen (serie: X_a + X_b, shunt: B_a + B_b).
  Lavpas = serie-L og shunt-C; højpas = serie-C og shunt-L.

  Frekvensrespons
  ---------------
  ABCD-kæde fra kilde til last.  Transducer-forstærkning
      G_T = 4·R_S·R_L / |A·Z_L + B + C·Z_S·Z_L + D·Z_S|²
  Returtab mod kilden: Γ = (Z_in - Z_S*)/(Z_in + Z_S).
  Komponenttab: spole R = ωL/Q_L, kondensator R = 1/(ωC·Q_C) (konstant Q).
  Kilde og last modelleres som R i serie med den L eller C, der giver X ved
  f0 (X > 0: L = X/ω0, X < 0: C = -1/(ω0·X)).
  ============================================================================ }
unit uEngine_Mod6_Match;

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}

interface

uses
  SysUtils, Math, Types, uComplex, uCore_ESeries, uCore_WorstCase;

type
  TMatchTopology = (mtL, mtPi, mtT);
  TMatchResponse = (mrLowpass, mrHighpass);
  TElemPos = (epSeries, epShunt);
  TElemKind = (ekNone, ekL, ekC);

  TMatchElem = record
    Pos: TElemPos;
    React: Double;    { serie: X [Ω], shunt: B [S] ved f0 }
    Kind: TElemKind;  { ekNone: kortslutning (serie) / afbrydelse (shunt) }
    Value: Double;    { ideel værdi [H] eller [F] }
    EValue: Double;   { afrundet til E-serie }
  end;
  TMatchElems = array of TMatchElem;   { rækkefølge: fra kilde mod last }

  TLSolution = record
    ShuntAtLoad: Boolean;   { True = type A }
    Elems: TMatchElems;
    Q: Double;
    Score: Integer;
  end;
  TLSolutions = array of TLSolution;

  TMatchInput = record
    F0: Double;
    Rs, Xs: Double;
    RL, XL: Double;
    Z0: Double;             { Smith-diagrammets normering }
    Topology: TMatchTopology;
    Response: TMatchResponse;
    Q: Double;              { belastet Q for Pi/T }
    LChoice: Integer;       { 0 = automatisk, 1..4 = L-løsning nr. }
    QInd, QCap: Double;     { komponent-Q, 0 = tabsfri }
    Series: TESeries;
    FMin, FMax: Double;     { 0 = automatisk (f0/4 .. 4·f0) }
    NPts: Integer;
  end;

  TMatchResult = record
    OK: Boolean;
    Msg: string;
    Elems: TMatchElems;
    LSol: TLSolutions;
    LSelected: Integer;     { indeks i LSol }
    QNode, QMin, RVirt: Double;
    { respons }
    F: TDoubleDynArray;
    GT, GTE: TDoubleDynArray;         { transducer-forstærkning [dB] }
    RLoss, RLossE: TDoubleDynArray;   { returtab [dB] }
    GamRe, GamIm, GamReE, GamImE: TDoubleDynArray;  { Z_in normeret til Z0 }
    GT0, GT0E, RL0, RL0E: Double;
    VSWR0E: Double;
    FLo, FHi, BW3, QBW: Double;       { -3 dB-båndbredde (ideelle værdier) }
    FLoE, FHiE, BW3E: Double;
    FPeakE: Double;                   { frekvens hvor E-netværket tilpasser bedst }
    { Smith-vej ved f0 (fra Z_L mod Z_S*) }
    PathRe, PathIm: TDoubleDynArray;
    PathMarks: array of Integer;      { indeks for knudepunkterne }
    ZinRe0, ZinIm0, ZinRe0E, ZinIm0E: Double;
  end;

const
  MatchTopologyNames: array[TMatchTopology] of string = ('L-netværk', 'Pi-netværk', 'T-netværk');
  MatchResponseNames: array[TMatchResponse] of string = ('Lavpas (serie-L, shunt-C)',
    'Højpas (serie-C, shunt-L)');

function DefaultMatch: TMatchInput;
function AnalyzeMatch(const I: TMatchInput): TMatchResult;
{ Hjælpefunktioner, også til test }
function ElemZ(const E: TMatchElem; F: Double; UseE: Boolean; QL, QC: Double): Complex;
function TermZ(R, X, F0, F: Double): Complex;
function ChainGT(const Elems: TMatchElems; const ZS, ZL: Complex; F: Double; UseE: Boolean;
  QL, QC: Double; out Zin: Complex): Double;
function ElemKindText(const E: TMatchElem): string;
{ fælles worst-case (Etape 15): E-serie-L og -C med tolerance + TK -> G_T og returtab ved f0 }
procedure MatchWorstCase(const I: TMatchInput; const R: TMatchResult; const S: TWCSettings;
  out Vars: TWCVarArray; out WGT, WRL: TWCResult);

implementation

const
  TinyRel = 1e-9;

function DefaultMatch: TMatchInput;
begin
  Result.F0 := 2.45e9;
  Result.Rs := 50;
  Result.Xs := 0;
  Result.RL := 12;
  Result.XL := -18;
  Result.Z0 := 50;
  Result.Topology := mtL;
  Result.Response := mrLowpass;
  Result.Q := 3;
  Result.LChoice := 0;
  Result.QInd := 40;
  Result.QCap := 300;
  Result.Series := esE24;
  Result.FMin := 0;
  Result.FMax := 0;
  Result.NPts := 801;
end;

function ElemKindText(const E: TMatchElem): string;
const
  PosTxt: array[TElemPos] of string = ('serie', 'shunt');
begin
  case E.Kind of
    ekL: Result := PosTxt[E.Pos] + '-L';
    ekC: Result := PosTxt[E.Pos] + '-C';
  else
    if E.Pos = epSeries then Result := 'serie (kortslutning)'
    else Result := 'shunt (ingen)';
  end;
end;

{ Omsætter reaktans/susceptans ved f0 til komponent }
procedure Realize(var E: TMatchElem; F0: Double; S: TESeries; ZScale: Double);
var
  w, Lim: Double;
begin
  w := 2 * Pi * F0;
  E.Kind := ekNone;
  E.Value := 0;
  E.EValue := 0;
  if E.Pos = epSeries then Lim := TinyRel * ZScale else Lim := TinyRel / ZScale;
  if Abs(E.React) <= Lim then
  begin
    E.React := 0;
    Exit;
  end;
  if E.Pos = epSeries then
  begin
    if E.React > 0 then
    begin
      E.Kind := ekL;
      E.Value := E.React / w;
    end
    else
    begin
      E.Kind := ekC;
      E.Value := -1 / (w * E.React);
    end;
  end
  else
  begin
    if E.React > 0 then
    begin
      E.Kind := ekC;
      E.Value := E.React / w;
    end
    else
    begin
      E.Kind := ekL;
      E.Value := -1 / (w * E.React);
    end;
  end;
  E.EValue := ENearest(E.Value, S);
end;

function MakeElem(P: TElemPos; React: Double): TMatchElem;
begin
  Result.Pos := P;
  Result.React := React;
  Result.Kind := ekNone;
  Result.Value := 0;
  Result.EValue := 0;
end;

{ Type A: shunt ved last, serie mod kilde. Returnerer False hvis umulig. }
function LTypeA(const ZS, ZL: Complex; Sgn: Integer; out X, B, Q: Double): Boolean;
var
  YL: Complex;
  GL, BL, Rs, D, Bp, ImZ1: Double;
begin
  Result := False;
  X := 0; B := 0; Q := 0;
  if (ZL.re <= 0) or (ZS.re <= 0) then Exit;
  YL := 1 / ZL;
  GL := YL.re;
  BL := YL.im;
  Rs := ZS.re;
  D := GL / Rs - GL * GL;
  if D < -1e-12 * GL * GL then Exit;
  if D < 0 then D := 0;
  Bp := Sgn * Sqrt(D);
  B := Bp - BL;
  ImZ1 := -Bp / (GL * GL + Bp * Bp);
  X := -ZS.im - ImZ1;
  Q := Abs(Bp) / GL;
  Result := True;
end;

{ Type B: serie ved last, shunt mod kilde. }
function LTypeB(const ZS, ZL: Complex; Sgn: Integer; out X, B, Q: Double): Boolean;
var
  YS: Complex;
  GS, BS, RL, D, Xp, ImY1: Double;
begin
  Result := False;
  X := 0; B := 0; Q := 0;
  if (ZL.re <= 0) or (ZS.re <= 0) then Exit;
  YS := 1 / ZS;
  GS := YS.re;
  BS := YS.im;
  RL := ZL.re;
  D := RL / GS - RL * RL;
  if D < -1e-12 * RL * RL then Exit;
  if D < 0 then D := 0;
  Xp := Sgn * Sqrt(D);
  X := Xp - ZL.im;
  ImY1 := -Xp / (RL * RL + Xp * Xp);
  B := -BS - ImY1;
  Q := Abs(Xp) / RL;
  Result := True;
end;

function TermZ(R, X, F0, F: Double): Complex;
begin
  if X > 0 then Result := cinit(R, X * F / F0)
  else if X < 0 then Result := cinit(R, X * F0 / F)
  else Result := cinit(R, 0);
end;

function ElemZ(const E: TMatchElem; F: Double; UseE: Boolean; QL, QC: Double): Complex;
var
  w, V, X: Double;
begin
  w := 2 * Pi * F;
  if UseE then V := E.EValue else V := E.Value;
  case E.Kind of
    ekL:
      begin
        X := w * V;
        if QL > 0 then Result := cinit(X / QL, X) else Result := cinit(0, X);
      end;
    ekC:
      begin
        X := -1 / (w * V);
        if QC > 0 then Result := cinit(Abs(X) / QC, X) else Result := cinit(0, X);
      end;
  else
    Result := cinit(0, 0);
  end;
end;

function ChainGT(const Elems: TMatchElems; const ZS, ZL: Complex; F: Double; UseE: Boolean;
  QL, QC: Double; out Zin: Complex): Double;
var
  A, B, C, D, A2, B2, C2, D2, Z, Den: Complex;
  k: Integer;
begin
  A := cinit(1, 0); B := cinit(0, 0); C := cinit(0, 0); D := cinit(1, 0);
  for k := 0 to High(Elems) do
  begin
    if Elems[k].Kind = ekNone then Continue;
    Z := ElemZ(Elems[k], F, UseE, QL, QC);
    if Elems[k].Pos = epSeries then
    begin
      { [A B; C D]·[1 Z; 0 1] }
      A2 := A; B2 := A * Z + B; C2 := C; D2 := C * Z + D;
    end
    else
    begin
      { [A B; C D]·[1 0; Y 1] }
      A2 := A + B / Z; B2 := B; C2 := C + D / Z; D2 := D;
    end;
    A := A2; B := B2; C := C2; D := D2;
  end;
  Den := A * ZL + B + C * ZS * ZL + D * ZS;
  Zin := (A * ZL + B) / (C * ZL + D);
  Result := 4 * ZS.re * ZL.re / Sqr(cmod(Den));
end;

function ScoreElems(const E: TMatchElems; R: TMatchResponse): Integer;
var
  k: Integer;
begin
  Result := 0;
  for k := 0 to High(E) do
  begin
    if E[k].Kind = ekNone then Inc(Result)
    else if R = mrLowpass then
    begin
      if ((E[k].Pos = epSeries) and (E[k].Kind = ekL)) or
         ((E[k].Pos = epShunt) and (E[k].Kind = ekC)) then Inc(Result);
    end
    else
    begin
      if ((E[k].Pos = epSeries) and (E[k].Kind = ekC)) or
         ((E[k].Pos = epShunt) and (E[k].Kind = ekL)) then Inc(Result);
    end;
  end;
end;

{ Lineær interpolation af krydsning på log-frekvens }
function CrossF(F1, F2, Y1, Y2, Lvl: Double): Double;
var
  t: Double;
begin
  if Y2 = Y1 then Exit(F1);
  t := (Lvl - Y1) / (Y2 - Y1);
  Result := Exp(Ln(F1) + t * (Ln(F2) - Ln(F1)));
end;

procedure FindBW(const F, G: TDoubleDynArray; F0: Double; out FLo, FHi: Double);
var
  i, i0: Integer;
  Lvl: Double;
begin
  FLo := NaN;
  FHi := NaN;
  i0 := 0;
  for i := 0 to High(F) do
    if Abs(Ln(F[i] / F0)) < Abs(Ln(F[i0] / F0)) then i0 := i;
  Lvl := G[i0] - 3;
  for i := i0 downto 1 do
    if (G[i - 1] < Lvl) and (G[i] >= Lvl) then
    begin
      FLo := CrossF(F[i - 1], F[i], G[i - 1], G[i], Lvl);
      Break;
    end;
  for i := i0 to High(F) - 1 do
    if (G[i] >= Lvl) and (G[i + 1] < Lvl) then
    begin
      FHi := CrossF(F[i], F[i + 1], G[i], G[i + 1], Lvl);
      Break;
    end;
end;

function GammaOf(const Z: Complex; Z0: Double): Complex;
begin
  Result := (Z - Z0) / (Z + Z0);
end;

function AnalyzeMatch(const I: TMatchInput): TMatchResult;
var
  ZS, ZL, ZSc, Zv, Zin, Z, Y, G: Complex;
  Scale, X1, B1, Q1, X2, B2, Q2, RpS, RpL, Rhi, Rlo, FMin, FMax, w0, BestG: Double;
  Sg, k, n, Best, BestScore, j, NP: Integer;
  S: TLSolution;
  Fq: TDoubleDynArray;
  t: Double;

  procedure AddSol(ShuntLoad: Boolean; X, B, Q: Double);
  var
    m: Integer;
  begin
    S.ShuntAtLoad := ShuntLoad;
    SetLength(S.Elems, 2);
    if ShuntLoad then
    begin
      S.Elems[0] := MakeElem(epSeries, X);
      S.Elems[1] := MakeElem(epShunt, B);
    end
    else
    begin
      S.Elems[0] := MakeElem(epShunt, B);
      S.Elems[1] := MakeElem(epSeries, X);
    end;
    Realize(S.Elems[0], I.F0, I.Series, Scale);
    Realize(S.Elems[1], I.F0, I.Series, Scale);
    S.Q := Q;
    S.Score := ScoreElems(S.Elems, I.Response);
    { undgå dubletter (Q = 0 giver to ens løsninger) }
    for m := 0 to High(Result.LSol) do
      if (Result.LSol[m].ShuntAtLoad = ShuntLoad) and
         SameValue(Result.LSol[m].Elems[0].React, S.Elems[0].React,
           1e-9 * Abs(S.Elems[0].React) + 1e-300) and
         SameValue(Result.LSol[m].Elems[1].React, S.Elems[1].React,
           1e-9 * Abs(S.Elems[1].React) + 1e-300) then Exit;
    SetLength(Result.LSol, Length(Result.LSol) + 1);
    Result.LSol[High(Result.LSol)] := S;
    Result.LSol[High(Result.LSol)].Elems := Copy(S.Elems);
  end;

  procedure AddPath(const Zp: Complex);
  begin
    SetLength(Result.PathRe, Length(Result.PathRe) + 1);
    SetLength(Result.PathIm, Length(Result.PathIm) + 1);
    G := GammaOf(Zp, I.Z0);
    Result.PathRe[High(Result.PathRe)] := G.re;
    Result.PathIm[High(Result.PathIm)] := G.im;
  end;

begin
  Result := Default(TMatchResult);
  Result.LSelected := -1;
  Result.QNode := NaN;
  Result.QMin := NaN;
  Result.RVirt := NaN;
  Result.FLo := NaN; Result.FHi := NaN; Result.BW3 := NaN; Result.QBW := NaN;
  Result.FLoE := NaN; Result.FHiE := NaN; Result.BW3E := NaN; Result.FPeakE := NaN;
  if not ((I.F0 > 0) and (I.Rs > 0) and (I.RL > 0) and (I.Z0 > 0) and (I.QInd >= 0) and
     (I.QCap >= 0) and (I.NPts >= 11)) then
  begin
    Result.Msg := 'Kræver f0 > 0, R_S > 0, R_L > 0 og Z0 > 0 (en ren reaktans kan ikke tilpasses).';
    Exit;
  end;
  if IsNan(I.Rs + I.Xs + I.RL + I.XL + I.F0) then
  begin
    Result.Msg := 'Ugyldige tal.';
    Exit;
  end;
  ZS := cinit(I.Rs, I.Xs);
  ZL := cinit(I.RL, I.XL);
  ZSc := cinit(I.Rs, -I.Xs);
  Scale := Max(cmod(ZS), cmod(ZL)) + 1e-300;
  w0 := 2 * Pi * I.F0;

  case I.Topology of
    mtL:
      begin
        for Sg := 1 downto 0 do
          if LTypeA(ZS, ZL, 2 * Sg - 1, X1, B1, Q1) then AddSol(True, X1, B1, Q1);
        for Sg := 1 downto 0 do
          if LTypeB(ZS, ZL, 2 * Sg - 1, X1, B1, Q1) then AddSol(False, X1, B1, Q1);
        if Length(Result.LSol) = 0 then
        begin
          Result.Msg := 'Ingen L-løsning fundet.';
          Exit;
        end;
        Best := 0;
        BestScore := -1;
        for k := 0 to High(Result.LSol) do
          if (Result.LSol[k].Score > BestScore) or
             ((Result.LSol[k].Score = BestScore) and (Result.LSol[k].Q < Result.LSol[Best].Q)) then
          begin
            Best := k;
            BestScore := Result.LSol[k].Score;
          end;
        if (I.LChoice >= 1) and (I.LChoice <= Length(Result.LSol)) then Best := I.LChoice - 1;
        Result.LSelected := Best;
        Result.Elems := Copy(Result.LSol[Best].Elems);
        Result.QNode := Result.LSol[Best].Q;
        Result.QMin := Result.LSol[0].Q;
        for k := 1 to High(Result.LSol) do Result.QMin := Min(Result.QMin, Result.LSol[k].Q);
      end;
    mtPi:
      begin
        RpS := 1 / (1 / ZS).re;
        RpL := 1 / (1 / ZL).re;
        Rhi := Max(RpS, RpL);
        Rlo := Min(RpS, RpL);
        Result.QMin := Sqrt(Max(0, Rhi / Rlo - 1));
        if not (I.Q > Result.QMin * (1 + 1e-9)) then
        begin
          Result.Msg := Format('Q skal være større end Q_min = %.3g for Pi-netværket.',
            [Result.QMin]);
          Exit;
        end;
        Result.RVirt := Rhi / (I.Q * I.Q + 1);
        Zv := cinit(Result.RVirt, 0);
        if I.Response = mrLowpass then Sg := 1 else Sg := -1;
        { lasthalvdel: type A mod R_v }
        if not LTypeA(Zv, ZL, Sg, X1, B1, Q1) then
        begin
          Result.Msg := 'Lasthalvdelen kan ikke realiseres.';
          Exit;
        end;
        { kildehalvdel: type B med last R_v }
        if not LTypeB(ZS, Zv, Sg, X2, B2, Q2) then
        begin
          Result.Msg := 'Kildehalvdelen kan ikke realiseres.';
          Exit;
        end;
        SetLength(Result.Elems, 3);
        Result.Elems[0] := MakeElem(epShunt, B2);
        Result.Elems[1] := MakeElem(epSeries, X1 + X2);
        Result.Elems[2] := MakeElem(epShunt, B1);
        Result.QNode := Max(Q1, Q2);
      end;
    mtT:
      begin
        Rhi := Max(I.Rs, I.RL);
        Rlo := Min(I.Rs, I.RL);
        Result.QMin := Sqrt(Max(0, Rhi / Rlo - 1));
        if not (I.Q > Result.QMin * (1 + 1e-9)) then
        begin
          Result.Msg := Format('Q skal være større end Q_min = %.3g for T-netværket.',
            [Result.QMin]);
          Exit;
        end;
        Result.RVirt := Rlo * (I.Q * I.Q + 1);
        Zv := cinit(Result.RVirt, 0);
        if I.Response = mrLowpass then Sg := 1 else Sg := -1;
        { lasthalvdel: type B mod R_v }
        if not LTypeB(Zv, ZL, Sg, X1, B1, Q1) then
        begin
          Result.Msg := 'Lasthalvdelen kan ikke realiseres.';
          Exit;
        end;
        { kildehalvdel: type A med last R_v }
        if not LTypeA(ZS, Zv, Sg, X2, B2, Q2) then
        begin
          Result.Msg := 'Kildehalvdelen kan ikke realiseres.';
          Exit;
        end;
        SetLength(Result.Elems, 3);
        Result.Elems[0] := MakeElem(epSeries, X2);
        Result.Elems[1] := MakeElem(epShunt, B1 + B2);
        Result.Elems[2] := MakeElem(epSeries, X1);
        Result.QNode := Max(Q1, Q2);
      end;
  end;
  if I.Topology <> mtL then
    for k := 0 to High(Result.Elems) do
      Realize(Result.Elems[k], I.F0, I.Series, Scale);

  { -------- respons -------- }
  FMin := I.FMin;
  FMax := I.FMax;
  if not (FMin > 0) then FMin := I.F0 / 4;
  if not (FMax > 0) then FMax := I.F0 * 4;
  if FMax <= FMin * 1.0001 then
  begin
    FMin := I.F0 / 4;
    FMax := I.F0 * 4;
  end;
  NP := I.NPts;
  SetLength(Fq, NP);
  for k := 0 to NP - 1 do
    Fq[k] := Exp(Ln(FMin) + (Ln(FMax) - Ln(FMin)) * k / (NP - 1));
  Result.F := Fq;
  SetLength(Result.GT, NP); SetLength(Result.GTE, NP);
  SetLength(Result.RLoss, NP); SetLength(Result.RLossE, NP);
  SetLength(Result.GamRe, NP); SetLength(Result.GamIm, NP);
  SetLength(Result.GamReE, NP); SetLength(Result.GamImE, NP);
  BestG := -1;
  for k := 0 to NP - 1 do
  begin
    for n := 0 to 1 do
    begin
      ZS := TermZ(I.Rs, I.Xs, I.F0, Fq[k]);
      ZL := TermZ(I.RL, I.XL, I.F0, Fq[k]);
      t := ChainGT(Result.Elems, ZS, ZL, Fq[k], n = 1, I.QInd, I.QCap, Zin);
      Z := (Zin - cong(ZS)) / (Zin + ZS);
      G := GammaOf(Zin, I.Z0);
      if n = 0 then
      begin
        Result.GT[k] := 10 * Log10(Max(t, 1e-30));
        Result.RLoss[k] := -20 * Log10(Max(cmod(Z), 1e-15));
        Result.GamRe[k] := G.re;
        Result.GamIm[k] := G.im;
      end
      else
      begin
        Result.GTE[k] := 10 * Log10(Max(t, 1e-30));
        Result.RLossE[k] := -20 * Log10(Max(cmod(Z), 1e-15));
        Result.GamReE[k] := G.re;
        Result.GamImE[k] := G.im;
        if t > BestG then
        begin
          BestG := t;
          Result.FPeakE := Fq[k];
        end;
      end;
    end;
  end;
  { værdier ved f0 }
  ZS := cinit(I.Rs, I.Xs);
  ZL := cinit(I.RL, I.XL);
  t := ChainGT(Result.Elems, ZS, ZL, I.F0, False, I.QInd, I.QCap, Zin);
  Result.GT0 := 10 * Log10(Max(t, 1e-30));
  Result.RL0 := -20 * Log10(Max(cmod((Zin - ZSc) / (Zin + ZS)), 1e-15));
  Result.ZinRe0 := Zin.re;
  Result.ZinIm0 := Zin.im;
  t := ChainGT(Result.Elems, ZS, ZL, I.F0, True, I.QInd, I.QCap, Zin);
  Result.GT0E := 10 * Log10(Max(t, 1e-30));
  Z := (Zin - ZSc) / (Zin + ZS);
  Result.RL0E := -20 * Log10(Max(cmod(Z), 1e-15));
  if cmod(Z) < 1 then Result.VSWR0E := (1 + cmod(Z)) / (1 - cmod(Z)) else Result.VSWR0E := Infinity;
  Result.ZinRe0E := Zin.re;
  Result.ZinIm0E := Zin.im;
  if (I.F0 > FMin) and (I.F0 < FMax) then
  begin
    FindBW(Result.F, Result.GT, I.F0, Result.FLo, Result.FHi);
    if not (IsNan(Result.FLo) or IsNan(Result.FHi)) then
    begin
      Result.BW3 := Result.FHi - Result.FLo;
      Result.QBW := I.F0 / Result.BW3;
    end;
    FindBW(Result.F, Result.GTE, I.F0, Result.FLoE, Result.FHiE);
    if not (IsNan(Result.FLoE) or IsNan(Result.FHiE)) then
      Result.BW3E := Result.FHiE - Result.FLoE;
  end;

  { -------- Smith-vej ved f0 (tabsfri, ideelle værdier) -------- }
  Z := ZL;
  AddPath(Z);
  SetLength(Result.PathMarks, 1);
  Result.PathMarks[0] := 0;
  for k := High(Result.Elems) downto 0 do
  begin
    if Result.Elems[k].Kind <> ekNone then
    begin
      if Result.Elems[k].Pos = epSeries then
      begin
        for j := 1 to 40 do AddPath(Z + cinit(0, Result.Elems[k].React * j / 40));
        Z := Z + cinit(0, Result.Elems[k].React);
      end
      else
      begin
        Y := 1 / Z;
        for j := 1 to 40 do AddPath(1 / (Y + cinit(0, Result.Elems[k].React * j / 40)));
        Z := 1 / (Y + cinit(0, Result.Elems[k].React));
      end;
    end;
    SetLength(Result.PathMarks, Length(Result.PathMarks) + 1);
    Result.PathMarks[High(Result.PathMarks)] := High(Result.PathRe);
  end;
  Result.OK := w0 > 0;
end;

{ ======================================================================== }
{                       Fælles worst-case (Etape 15)                        }
{ ======================================================================== }

procedure MatchWorstCase(const I: TMatchInput; const R: TMatchResult; const S: TWCSettings;
  out Vars: TWCVarArray; out WGT, WRL: TWCResult);
var
  Idx: array of Integer;
  ZS, ZL: Complex;
  k, n: Integer;

  function Eval(const X: TDoubleDynArray; Which: Integer): Double;
  var
    E: TMatchElems;
    Zin: Complex;
    q: Integer;
    t: Double;
  begin
    E := Copy(R.Elems);
    for q := 0 to High(Idx) do E[Idx[q]].EValue := X[q];
    t := ChainGT(E, ZS, ZL, I.F0, True, I.QInd, I.QCap, Zin);
    if Which = 0 then Result := 10 * Log10(Max(t, 1e-30))
    else Result := -20 * Log10(Max(cmod((Zin - cong(ZS)) / (Zin + ZS)), 1e-15));
  end;

  function FG(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := Eval(X, 0);
  end;

  function FR(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := Eval(X, 1);
  end;

begin
  Vars := nil;
  Idx := nil;
  WGT := Default(TWCResult);
  WRL := Default(TWCResult);
  if not R.OK then Exit;
  ZS := cinit(I.Rs, I.Xs);
  ZL := cinit(I.RL, I.XL);
  for k := 0 to High(R.Elems) do
    if R.Elems[k].Kind <> ekNone then
    begin
      n := Length(Idx);
      SetLength(Idx, n + 1);
      Idx[n] := k;
      if R.Elems[k].Kind = ekL then
        WCAdd(Vars, WCInd(Format('L%d', [k + 1]), R.Elems[k].EValue, S))
      else
        WCAdd(Vars, WCCap(Format('C%d', [k + 1]), R.Elems[k].EValue, S));
    end;
  if Length(Vars) = 0 then Exit;
  WGT := WCAnalyze(Vars, S, @FG);
  WRL := WCAnalyze(Vars, S, @FR);
end;

end.
