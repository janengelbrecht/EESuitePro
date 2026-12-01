{ ============================================================================
  EE-Suite Pro  -  uEngine_Mod2_Thermal.pas
  Modul 2 motor: strømkapacitet, vias og PCB-spiralspoler.

  Strømkapacitet (IPC-2152)
  -------------------------
  * Grundligning: Brooks & Adam (2015), kurvetilpasning af IPC-2152-data
    (W og Th i mil, I i A, dT i grader C):
        ekstern:        dT = 215.3 * I^2.0  * W^-1.15 * Th^-1.0
        intern 0.5 oz:  dT = 120   * I^2.0  * W^-1.10 * Th^-1.52
        intern 1 oz:    dT = 200   * I^1.9  * W^-1.10 * Th^-1.52
        intern 2 oz:    dT = 300   * I^2.0  * W^-1.15 * Th^-1.52
        intern 3 oz:    dT = 262.5 * I^1.9  * W^-1.15 * Th^-1.52
    (intern 0.5 oz og 3 oz er midtpunktet af de publicerede intervaller
    110-130 og 225-300; mellemliggende kobbervægte interpoleres logaritmisk.)
    Gyldighed: IPC-2152 basiskonfiguration – 70 mil polyimid, ingen
    kobberplan, stillestående luft, isoleret leder.
  * Korrektioner (board-tykkelse, kobberplan og afstand, substratets
    varmeledningsevne, luft/vakuum, IMS-aluminiumskerne) beregnes med en
    fysisk 1D-finne-model af printet:
        G' = h*W (banens top)  +  1/( R_d + 1/(2*sqrt(2*h*kt) + h*W) )
    hvor kt = k_lam*t_board + k_plan*t_plan (lateralt spredende laminat),
    R_d = d/(k_z*W) (varmevej gennem dielektrikum til planet) og
    h = konvektion + stråling. dT skaleres med G'(basis)/G'(konfiguration).
    Modellens basislaminat (k = 0.70 W/mK) er kalibreret, så korrektionen for
    et plan i 10 mil og 63 mil afstand rammer Brooks & Adams simulerede
    forhold (0.355 og 0.505) inden for 0.01.
  * IPC-2221 (ældre):  I = k * dT^0.44 * A^0.725  (k = 0.048 ekstern / 0.024 intern)
  * Modstand, spændingsfald og I^2R ved sluttemperaturen (alpha = 0.00393/K).
  * Onderdonk (fusing):  I = A_cmil * sqrt( log10(1 + (Tm-Ta)/(234+Ta)) / (33*t) )

  Vias
  ----
  * L = 2e-7 * h * (ln(4h/d) + 1)  [H]            (Johnson & Graham)
  * C = 5.55e-11 * eps_r * T * D1/(D2 - D1) [F]    (Johnson & Graham, SI-form)
  * Z = sqrt(L/C), f_res = 1/(2 pi sqrt(LC)), T10-90-forringelse = 2.2*C*Z0/2
  * Stub-resonans (kvartbølge), barrel-modstand, termisk modstand (med fyld),
    via-arrays med gensidig induktans (Grover) og stitching-afstand lambda/20.

  Spiralspoler
  ------------
  * Mohan et al. (1999): modificeret Wheeler (kvadratisk, sekskantet,
    ottekantet) og current-sheet (inkl. cirkulær).
  * AC-modstand med skin-effekt (Yue & Wong), Q = wL/R, SRF fra
    kapacitans til jordplan (pi-model).
  ============================================================================ }
unit uEngine_Mod2_Thermal;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Math, Types;

type
  TEnvironment = (envAir, envVacuum);
  TViaFill = (vfNone, vfEpoxy, vfConductiveEpoxy, vfCopper);
  TSpiralShape = (ssSquare, ssHexagonal, ssOctagonal, ssCircular);

  TBoardMaterial = record
    Name: string;
    KIn: Double;      { lateral (in-plane) ledningsevne W/mK }
    KZ: Double;       { gennem tykkelsen W/mK }
    IsIMS: Boolean;   { metalkerne: plan = aluminium under dielektrikum }
  end;

  TTraceThermalInput = record
    Current: Double;          { A }
    Width: Double;            { m }
    CopperOz: Double;         { oz/ft^2 }
    Internal: Boolean;
    BoardThickness: Double;   { m }
    MaterialIndex: Integer;
    KIn, KZ: Double;          { W/mK (fra materiale eller brugerdefineret) }
    PlanePresent: Boolean;
    PlaneDistance: Double;    { m, dielektrikum mellem bane og plan }
    PlaneOz: Double;          { kobbervægt for planet }
    IMSBaseThickness: Double; { m, aluminium for IMS }
    Environment: TEnvironment;
    Emissivity: Double;
    Ambient: Double;          { grader C }
    Length: Double;           { m }
    TargetRise: Double;       { grader C, til breddesyntese }
    FuseTime: Double;         { s, Onderdonk }
  end;

  TTraceThermalResult = record
    OK: Boolean;
    Msg: string;
    ThicknessM: Double;
    Area: Double;               { m^2 }
    RiseBase: Double;           { IPC-2152 basis (Brooks & Adam) }
    Modifier: Double;           { korrektionsfaktor }
    Rise: Double;               { korrigeret dT }
    Rise2221: Double;           { IPC-2221 dT for samme strøm }
    TempFinal: Double;
    Resistance: Double;         { ohm ved sluttemperatur }
    VoltageDrop: Double;
    Power: Double;
    PowerPerLength: Double;     { W/m }
    WidthForTarget: Double;     { m, IPC-2152 korrigeret }
    WidthForTarget2221: Double; { m }
    CurrentForTarget: Double;   { A ved nuværende bredde }
    FusingCurrent: Double;      { A, Onderdonk }
    HTotal: Double;             { W/m^2K anvendt }
  end;

  TViaInput = record
    Drill: Double;            { m, færdigt hul (barrel-diameter) }
    Pad: Double;              { m }
    Antipad: Double;          { m }
    Length: Double;           { m, via-højde (boardtykkelse) }
    StubLength: Double;       { m }
    Plating: Double;          { m }
    Er: Double;
    Fill: TViaFill;
    Count: Integer;           { antal vias i array }
    Pitch: Double;            { m }
    TraceZ0: Double;          { ohm, til stigetidsforringelse }
    FMax: Double;             { Hz, til stitching-afstand }
    Ambient: Double;
    Current: Double;          { A pr. via, til temperatur }
  end;

  TViaResult = record
    OK: Boolean;
    Msg: string;
    L, C, Z, FRes, Delay, RiseDegrade: Double;
    StubFRes: Double;
    RDC: Double;
    RTherm: Double;             { K/W pr. via }
    ArrayL, ArrayRTherm, ArrayRDC: Double;
    MutualAvg: Double;
    StitchSpacing20, StitchSpacing10: Double;
    BarrelArea: Double;
    RiseAtCurrent: Double;      { dT ved Current (konservativ trace-ækvivalent) }
    MaxCurrent10K: Double;      { A for dT = 10 K }
  end;

  TSpiralInput = record
    Shape: TSpiralShape;
    Turns: Double;
    Width: Double;            { m }
    Spacing: Double;          { m }
    DOut: Double;             { m, ydre diameter }
    CopperOz: Double;
    Freq: Double;             { Hz }
    PlaneDistance: Double;    { m (0 = intet plan) }
    Er: Double;
  end;

  TSpiralResult = record
    OK: Boolean;
    Msg: string;
    DIn, DAvg, Fill: Double;
    LWheeler, LSheet, L: Double;
    TraceLength: Double;
    RDC, RAC, Q: Double;
    CPlane, SRF: Double;
  end;

const
  CuResistivity20 = 1.72e-8;      { ohm*m }
  CuAlpha = 0.00393;              { 1/K }
  CuMeltC = 1083.0;
  KCopper = 390.0;
  KAluminium = 200.0;
  OzToM = 34.79e-6;
  Mil = 25.4e-6;
  StefanBoltzmann = 5.670374e-8;
  HAirTotal = 10.0;               { W/m^2K, still luft inkl. stråling (Adam) }

  BoardMaterials: array[0..7] of TBoardMaterial = (
    (Name: 'Polyimid (IPC-2152 basis)'; KIn: 0.70; KZ: 0.70; IsIMS: False),
    (Name: 'FR-4 (standard Tg)'; KIn: 0.81; KZ: 0.29; IsIMS: False),
    (Name: 'FR-4 (high-Tg / halogenfri)'; KIn: 0.90; KZ: 0.40; IsIMS: False),
    (Name: 'Rogers RO4350B'; KIn: 0.69; KZ: 0.69; IsIMS: False),
    (Name: 'Rogers RO3003 (PTFE/keramik)'; KIn: 0.50; KZ: 0.50; IsIMS: False),
    (Name: 'PTFE/glas (RT/duroid 5880)'; KIn: 0.20; KZ: 0.20; IsIMS: False),
    (Name: 'IMS (Al-kerne, 2.2 W/mK dielektrikum)'; KIn: 2.2; KZ: 2.2; IsIMS: True),
    (Name: 'Keramik Al2O3 96 %'; KIn: 24.0; KZ: 24.0; IsIMS: False));

  EnvironmentNames: array[TEnvironment] of string = ('Luft (stillestående)', 'Vakuum (kun stråling)');
  ViaFillNames: array[TViaFill] of string = ('Ufyldt (luft)', 'Epoxy (0.25 W/mK)',
    'Ledende epoxy (3.5 W/mK)', 'Kobberfyldt');
  ViaFillK: array[TViaFill] of Double = (0.026, 0.25, 3.5, KCopper);
  SpiralShapeNames: array[TSpiralShape] of string = ('Kvadratisk', 'Sekskantet',
    'Ottekantet', 'Cirkulær');

function DefaultTraceThermal: TTraceThermalInput;
function DefaultVia: TViaInput;
function DefaultSpiral: TSpiralInput;

{ Brooks & Adam basis: dT for strøm I [A], bredde W [m], tykkelse Th [m] }
function IPC2152BaseRise(I, W, Th: Double; Internal: Boolean; Oz: Double): Double;
function IPC2221Current(Rise, AreaM2: Double; Internal: Boolean): Double;
function IPC2221Area(I, Rise: Double; Internal: Boolean): Double;
{ korrektionsfaktor for konfigurationen (1 = IPC-2152 basis) }
function ThermalModifier(const P: TTraceThermalInput; W: Double): Double;
function OnderdonkCurrent(AreaM2, TAmbient, TimeS: Double): Double;
function AnalyzeTrace(const P: TTraceThermalInput): TTraceThermalResult;
{ dT vs strøm til diagram }
procedure TraceRiseCurve(const P: TTraceThermalInput; IMax: Double; N: Integer;
  out I, Rise2152, Rise2221: TDoubleDynArray);

function AnalyzeVia(const V: TViaInput): TViaResult;
function MutualInductanceWires(Len, Sep: Double): Double;

function AnalyzeSpiral(const S: TSpiralInput): TSpiralResult;
procedure SpiralQCurve(const S: TSpiralInput; FMin, FMax: Double; N: Integer;
  out F, Q, Lf: TDoubleDynArray);

implementation

const
  MU0 = 4e-7 * Pi;
  EPS0 = 8.8541878128e-12;
  C0 = 299792458.0;
  BaseBoard = 70 * Mil;           { IPC-2152 basis: 0.070" }

function DefaultTraceThermal: TTraceThermalInput;
begin
  Result := Default(TTraceThermalInput);
  Result.Current := 3.0;
  Result.Width := 1.0e-3;
  Result.CopperOz := 1.0;
  Result.Internal := False;
  Result.BoardThickness := 1.6e-3;
  Result.MaterialIndex := 1;
  Result.KIn := BoardMaterials[1].KIn;
  Result.KZ := BoardMaterials[1].KZ;
  Result.PlanePresent := False;
  Result.PlaneDistance := 0.2e-3;
  Result.PlaneOz := 1.0;
  Result.IMSBaseThickness := 1.5e-3;
  Result.Environment := envAir;
  Result.Emissivity := 0.9;
  Result.Ambient := 25;
  Result.Length := 50e-3;
  Result.TargetRise := 20;
  Result.FuseTime := 1.0;
end;

function DefaultVia: TViaInput;
begin
  Result := Default(TViaInput);
  Result.Drill := 0.3e-3;
  Result.Pad := 0.6e-3;
  Result.Antipad := 0.9e-3;
  Result.Length := 1.6e-3;
  Result.StubLength := 0.8e-3;
  Result.Plating := 25e-6;
  Result.Er := 4.2;
  Result.Fill := vfNone;
  Result.Count := 9;
  Result.Pitch := 1.0e-3;
  Result.TraceZ0 := 50;
  Result.FMax := 5e9;
  Result.Ambient := 25;
  Result.Current := 1.0;
end;

function DefaultSpiral: TSpiralInput;
begin
  Result := Default(TSpiralInput);
  Result.Shape := ssSquare;
  Result.Turns := 5;
  Result.Width := 0.2e-3;
  Result.Spacing := 0.2e-3;
  Result.DOut := 6e-3;
  Result.CopperOz := 1.0;
  Result.Freq := 13.56e6;
  Result.PlaneDistance := 1.5e-3;
  Result.Er := 4.2;
end;

{ ================================================= IPC-2152 (Brooks & Adam) }

procedure InternalCoeffs(Oz: Double; out K, A, B: Double);
const
  { kobbervægt, konstant, strømeksponent, breddeeksponent }
  T: array[0..3, 0..3] of Double = (
    (0.5, 120.0, 2.0, 1.10),
    (1.0, 200.0, 1.9, 1.10),
    (2.0, 300.0, 2.0, 1.15),
    (3.0, 262.5, 1.9, 1.15));
var
  i: Integer;
  f: Double;
begin
  if Oz <= T[0, 0] then
  begin
    K := T[0, 1]; A := T[0, 2]; B := T[0, 3];
    Exit;
  end;
  if Oz >= T[3, 0] then
  begin
    K := T[3, 1]; A := T[3, 2]; B := T[3, 3];
    Exit;
  end;
  i := 0;
  while (i < 2) and (Oz > T[i + 1, 0]) do Inc(i);
  f := Ln(Oz / T[i, 0]) / Ln(T[i + 1, 0] / T[i, 0]);
  K := Exp(Ln(T[i, 1]) + f * (Ln(T[i + 1, 1]) - Ln(T[i, 1])));
  A := T[i, 2] + f * (T[i + 1, 2] - T[i, 2]);
  B := T[i, 3] + f * (T[i + 1, 3] - T[i, 3]);
end;

function IPC2152BaseRise(I, W, Th: Double; Internal: Boolean; Oz: Double): Double;
var
  Wm, Tm, K, A, B: Double;
begin
  Wm := W / Mil;
  Tm := Th / Mil;
  if (Wm <= 0) or (Tm <= 0) then Exit(NaN);
  if Internal then
  begin
    InternalCoeffs(Oz, K, A, B);
    Result := K * Power(Abs(I), A) * Power(Wm, -B) * Power(Tm, -1.52);
  end
  else
    Result := 215.3 * Sqr(I) * Power(Wm, -1.15) / Tm;
end;

function IPC2221Current(Rise, AreaM2: Double; Internal: Boolean): Double;
var
  K: Double;
begin
  if Internal then K := 0.024 else K := 0.048;
  Result := K * Power(Max(Rise, 0), 0.44) * Power(AreaM2 / Sqr(Mil), 0.725);
end;

function IPC2221Area(I, Rise: Double; Internal: Boolean): Double;
var
  K: Double;
begin
  if Internal then K := 0.024 else K := 0.048;
  Result := Power(I / (K * Power(Rise, 0.44)), 1 / 0.725) * Sqr(Mil);
end;

{ --------------------------------------------------- finne-modellen --- }

function HTotal(Env: TEnvironment; Emis, AmbientC, RiseGuess: Double): Double;
var
  Ts, Ta: Double;
begin
  Ta := AmbientC + 273.15;
  Ts := Ta + Max(RiseGuess, 0);
  { linearisieret stråling 4*eps*sigma*Tm^3 }
  if Env = envVacuum then
    Result := Emis * StefanBoltzmann * (Ts * Ts + Ta * Ta) * (Ts + Ta)
  else
    Result := HAirTotal;
end;

function FinConductance(W, H, KIn, KZ, Board: Double; Internal: Boolean;
  Plane: Boolean; D, PlaneK, PlaneT: Double): Double;
var
  GTop, GFin, Rd, Kt: Double;
begin
  if Internal then GTop := 0 else GTop := H * W;
  if Plane then
  begin
    Kt := KIn * Board + PlaneK * PlaneT;
    GFin := 2 * Sqrt(2 * H * Kt) + H * W;
    Rd := D / (KZ * W);
    if Internal then
      { varmen går både mod planet og (via laminatet) mod den modsatte flade:
        én lateral laminatfinne + konvektion fra fladen over banen }
      Result := 1 / (Rd + 1 / GFin) + Sqrt(2 * H * KIn * Board) + H * W
    else
      Result := GTop + 1 / (Rd + 1 / GFin);
  end
  else
  begin
    Kt := KIn * Board;
    if Internal then
      Result := 2 * Sqrt(2 * H * Kt) + 2 * H * W
    else
      Result := GTop + 2 * Sqrt(2 * H * Kt) + H * W;
  end;
end;

function ThermalModifier(const P: TTraceThermalInput; W: Double): Double;
var
  H, GBase, GCfg, PlaneK, PlaneT, D: Double;
  Mat: TBoardMaterial;
  IMS: Boolean;
begin
  { basis: polyimid 70 mil, intet plan, luft }
  GBase := FinConductance(W, HAirTotal, BoardMaterials[0].KIn, BoardMaterials[0].KZ,
    BaseBoard, P.Internal, False, 0, 0, 0);
  H := HTotal(P.Environment, P.Emissivity, P.Ambient, 20);
  IMS := False;
  if (P.MaterialIndex >= 0) and (P.MaterialIndex <= High(BoardMaterials)) then
  begin
    Mat := BoardMaterials[P.MaterialIndex];
    IMS := Mat.IsIMS;
  end;
  if IMS then
  begin
    { IMS: dielektrikum (PlaneDistance) + aluminiumskerne som "plan" }
    PlaneK := KAluminium;
    PlaneT := P.IMSBaseThickness;
    D := P.PlaneDistance;
    GCfg := FinConductance(W, H, P.KIn, P.KZ, P.PlaneDistance, P.Internal, True, D,
      PlaneK, PlaneT);
  end
  else if P.PlanePresent then
  begin
    PlaneK := KCopper;
    PlaneT := P.PlaneOz * OzToM;
    D := P.PlaneDistance;
    GCfg := FinConductance(W, H, P.KIn, P.KZ, P.BoardThickness, P.Internal, True, D,
      PlaneK, PlaneT);
  end
  else
    GCfg := FinConductance(W, H, P.KIn, P.KZ, P.BoardThickness, P.Internal, False, 0, 0, 0);
  if GCfg <= 0 then Exit(NaN);
  Result := GBase / GCfg;
end;

function OnderdonkCurrent(AreaM2, TAmbient, TimeS: Double): Double;
var
  ACmil: Double;
begin
  if (TimeS <= 0) or (AreaM2 <= 0) then Exit(NaN);
  ACmil := AreaM2 / Sqr(Mil) * 4 / Pi;
  Result := ACmil * Sqrt(Log10(1 + (CuMeltC - TAmbient) / (234 + TAmbient)) / (33 * TimeS));
end;

function RiseAt(const P: TTraceThermalInput; I, W, Th: Double): Double;
begin
  Result := IPC2152BaseRise(I, W, Th, P.Internal, P.CopperOz) * ThermalModifier(P, W);
end;

function AnalyzeTrace(const P: TTraceThermalInput): TTraceThermalResult;
var
  Th, Lo, Hi, Mid, R20: Double;
  i: Integer;
begin
  Result := Default(TTraceThermalResult);
  if (P.Width <= 0) or (P.CopperOz <= 0) or (P.BoardThickness <= 0) or (P.Length <= 0) then
  begin
    Result.Msg := 'Bredde, kobbervægt, boardtykkelse og længde skal være > 0';
    Exit;
  end;
  if (P.KIn <= 0) or (P.KZ <= 0) then
  begin
    Result.Msg := 'Varmeledningsevnen skal være > 0';
    Exit;
  end;
  if P.PlanePresent and (P.PlaneDistance <= 0) then
  begin
    Result.Msg := 'Afstanden til planet skal være > 0';
    Exit;
  end;
  Th := P.CopperOz * OzToM;
  Result.ThicknessM := Th;
  Result.Area := P.Width * Th;
  Result.HTotal := HTotal(P.Environment, P.Emissivity, P.Ambient, 20);
  Result.RiseBase := IPC2152BaseRise(P.Current, P.Width, Th, P.Internal, P.CopperOz);
  Result.Modifier := ThermalModifier(P, P.Width);
  Result.Rise := Result.RiseBase * Result.Modifier;
  { IPC-2221: dT = (I/(k A^0.725))^(1/0.44) }
  if P.Internal then
    Result.Rise2221 := Power(P.Current / (0.024 * Power(Result.Area / Sqr(Mil), 0.725)), 1 / 0.44)
  else
    Result.Rise2221 := Power(P.Current / (0.048 * Power(Result.Area / Sqr(Mil), 0.725)), 1 / 0.44);
  Result.TempFinal := P.Ambient + Result.Rise;
  R20 := CuResistivity20 * P.Length / Result.Area;
  Result.Resistance := R20 * (1 + CuAlpha * (Result.TempFinal - 20));
  Result.VoltageDrop := P.Current * Result.Resistance;
  Result.Power := Sqr(P.Current) * Result.Resistance;
  Result.PowerPerLength := Result.Power / P.Length;
  { bredde for mål-dT (monoton faldende i W) }
  if P.TargetRise > 0 then
  begin
    Lo := 1e-6;
    Hi := 1.0;
    if RiseAt(P, P.Current, Hi, Th) > P.TargetRise then
      Result.WidthForTarget := NaN
    else
    begin
      for i := 1 to 100 do
      begin
        Mid := Sqrt(Lo * Hi);
        if RiseAt(P, P.Current, Mid, Th) > P.TargetRise then Lo := Mid else Hi := Mid;
        if Hi / Lo < 1 + 1e-9 then Break;
      end;
      Result.WidthForTarget := Hi;
    end;
    Result.WidthForTarget2221 := IPC2221Area(P.Current, P.TargetRise, P.Internal) / Th;
    { strøm ved nuværende bredde (dT ~ I^a, løses numerisk) }
    Lo := 0;
    Hi := 1000;
    for i := 1 to 100 do
    begin
      Mid := 0.5 * (Lo + Hi);
      if RiseAt(P, Mid, P.Width, Th) > P.TargetRise then Hi := Mid else Lo := Mid;
    end;
    Result.CurrentForTarget := 0.5 * (Lo + Hi);
  end;
  Result.FusingCurrent := OnderdonkCurrent(Result.Area, P.Ambient, P.FuseTime);
  Result.OK := not IsNan(Result.Rise);
  if Result.OK then
    Result.Msg := 'OK'
  else
    Result.Msg := 'Beregningen fejlede';
end;

procedure TraceRiseCurve(const P: TTraceThermalInput; IMax: Double; N: Integer;
  out I, Rise2152, Rise2221: TDoubleDynArray);
var
  k: Integer;
  Th, A, Md, Kc: Double;
begin
  SetLength(I, N);
  SetLength(Rise2152, N);
  SetLength(Rise2221, N);
  Th := P.CopperOz * OzToM;
  A := P.Width * Th;
  Md := ThermalModifier(P, P.Width);
  if P.Internal then Kc := 0.024 else Kc := 0.048;
  for k := 0 to N - 1 do
  begin
    I[k] := IMax * k / (N - 1);
    Rise2152[k] := IPC2152BaseRise(I[k], P.Width, Th, P.Internal, P.CopperOz) * Md;
    Rise2221[k] := Power(I[k] / (Kc * Power(A / Sqr(Mil), 0.725)), 1 / 0.44);
  end;
end;

{ ================================================================ vias }

function MutualInductanceWires(Len, Sep: Double): Double;
var
  r: Double;
begin
  { Grover: to parallelle tråde, længde l, afstand d }
  if (Len <= 0) or (Sep <= 0) then Exit(0);
  r := Len / Sep;
  Result := MU0 * Len / (2 * Pi) * (Ln(r + Sqrt(1 + r * r)) - Sqrt(1 + 1 / (r * r)) + 1 / r);
end;

function AnalyzeVia(const V: TViaInput): TViaResult;
var
  ROut, RIn, AFill, i, j: Double;
  ii, jj, N: Integer;
  SumM: Double;
  Pairs: Integer;
  ThEq: Double;
  Lo, Hi, Mid: Double;
  k: Integer;
begin
  Result := Default(TViaResult);
  if (V.Drill <= 0) or (V.Length <= 0) or (V.Plating <= 0) or (V.Pad <= V.Drill) or
     (V.Antipad <= V.Pad) or (V.Er < 1) then
  begin
    Result.Msg := 'Kræver bor > 0, pad > bor, antipad > pad, længde og plating > 0';
    Exit;
  end;
  { Johnson & Graham }
  Result.L := 2e-7 * V.Length * (Ln(4 * V.Length / V.Drill) + 1);
  Result.C := 5.551e-11 * V.Er * V.Length * V.Pad / (V.Antipad - V.Pad);
  Result.Z := Sqrt(Result.L / Result.C);
  Result.FRes := 1 / (2 * Pi * Sqrt(Result.L * Result.C));
  Result.Delay := Sqrt(Result.L * Result.C);
  Result.RiseDegrade := 2.2 * Result.C * V.TraceZ0 / 2;
  if V.StubLength > 0 then
    Result.StubFRes := C0 / (4 * V.StubLength * Sqrt(V.Er))
  else
    Result.StubFRes := Infinity;
  ROut := V.Drill / 2 + V.Plating;     { bor er færdigt hul; plating udenpå hullet }
  RIn := V.Drill / 2;
  Result.BarrelArea := Pi * (Sqr(ROut) - Sqr(RIn));
  Result.RDC := CuResistivity20 * V.Length / Result.BarrelArea;
  AFill := Pi * Sqr(RIn);
  Result.RTherm := V.Length / (KCopper * Result.BarrelArea + ViaFillK[V.Fill] * AFill);
  { array }
  N := Max(1, V.Count);
  SumM := 0;
  Pairs := 0;
  for ii := 0 to N - 1 do
    for jj := 0 to N - 1 do
      if ii <> jj then
      begin
        { kvadratisk gitter: placering (ii mod side, ii div side) }
        i := ii mod Ceil(Sqrt(N)) - jj mod Ceil(Sqrt(N));
        j := ii div Ceil(Sqrt(N)) - jj div Ceil(Sqrt(N));
        SumM := SumM + MutualInductanceWires(V.Length, V.Pitch * Sqrt(i * i + j * j));
        Inc(Pairs);
      end;
  if Pairs > 0 then Result.MutualAvg := SumM / Pairs else Result.MutualAvg := 0;
  Result.ArrayL := (Result.L + (N - 1) * Result.MutualAvg) / N;
  Result.ArrayRTherm := Result.RTherm / N;
  Result.ArrayRDC := Result.RDC / N;
  if V.FMax > 0 then
  begin
    Result.StitchSpacing20 := C0 / (V.FMax * Sqrt(V.Er)) / 20;
    Result.StitchSpacing10 := C0 / (V.FMax * Sqrt(V.Er)) / 10;
  end;
  { strømkapacitet: barrel som ekstern bane med bredde = omkreds (konservativt) }
  ThEq := V.Plating;
  Result.RiseAtCurrent := IPC2152BaseRise(V.Current, Pi * V.Drill, ThEq, False, 1);
  Lo := 0;
  Hi := 1000;
  for k := 1 to 100 do
  begin
    Mid := 0.5 * (Lo + Hi);
    if IPC2152BaseRise(Mid, Pi * V.Drill, ThEq, False, 1) > 10 then Hi := Mid else Lo := Mid;
  end;
  Result.MaxCurrent10K := 0.5 * (Lo + Hi);
  Result.OK := True;
  Result.Msg := 'OK';
end;

{ ============================================================ spiraler }

function AnalyzeSpiral(const S: TSpiralInput): TSpiralResult;
const
  { Mohan 1999: modificeret Wheeler K1, K2 }
  K1: array[TSpiralShape] of Double = (2.34, 2.33, 2.25, 0);
  K2: array[TSpiralShape] of Double = (2.75, 3.82, 3.55, 0);
  { current sheet c1..c4 }
  CS: array[TSpiralShape, 0..3] of Double = (
    (1.27, 2.07, 0.18, 0.13),
    (1.09, 2.23, 0.00, 0.17),
    (1.07, 2.29, 0.00, 0.19),
    (1.00, 2.46, 0.00, 0.20));
  { omkreds pr. gennemsnitsdiameter (polygon målt over flader) }
  PerimFactor: array[TSpiralShape] of Double = (4.0, 3.4641016, 3.3137085, Pi);
var
  n, rho, Th, Dl, Rs, Dlt: Double;
begin
  Result := Default(TSpiralResult);
  n := S.Turns;
  if (n < 1) or (S.Width <= 0) or (S.Spacing <= 0) or (S.DOut <= 0) or (S.CopperOz <= 0) then
  begin
    Result.Msg := 'Kræver vindinger >= 1 og positive mål';
    Exit;
  end;
  Result.DIn := S.DOut - 2 * n * S.Width - 2 * (n - 1) * S.Spacing;
  if Result.DIn <= 0 then
  begin
    Result.Msg := 'Spolen passer ikke: indre diameter <= 0';
    Exit;
  end;
  Result.DAvg := 0.5 * (S.DOut + Result.DIn);
  rho := (S.DOut - Result.DIn) / (S.DOut + Result.DIn);
  Result.Fill := rho;
  if S.Shape <> ssCircular then
    Result.LWheeler := K1[S.Shape] * MU0 * n * n * Result.DAvg / (1 + K2[S.Shape] * rho)
  else
    Result.LWheeler := NaN;
  Result.LSheet := MU0 * n * n * Result.DAvg * CS[S.Shape, 0] / 2 *
    (Ln(CS[S.Shape, 1] / rho) + CS[S.Shape, 2] * rho + CS[S.Shape, 3] * rho * rho);
  if S.Shape = ssCircular then Result.L := Result.LSheet else Result.L := Result.LWheeler;
  Result.TraceLength := PerimFactor[S.Shape] * Result.DAvg * n;
  Th := S.CopperOz * OzToM;
  Result.RDC := CuResistivity20 * Result.TraceLength / (S.Width * Th);
  if S.Freq > 0 then
  begin
    Dl := 1 / Sqrt(Pi * S.Freq * MU0 / CuResistivity20);
    { Yue & Wong: R = rho*l / (w*delta*(1-exp(-t/delta))) ; begrænses af DC }
    Dlt := Dl * (1 - Exp(-Th / Dl));
    Rs := CuResistivity20 * Result.TraceLength / (S.Width * Dlt);
    Result.RAC := Max(Rs, Result.RDC);
    Result.Q := 2 * Pi * S.Freq * Result.L / Result.RAC;
  end;
  if S.PlaneDistance > 0 then
  begin
    Result.CPlane := EPS0 * S.Er * S.Width * Result.TraceLength / S.PlaneDistance;
    { pi-model: halvdelen af kapacitansen ved hver port, port 2 til jord }
    Result.SRF := 1 / (2 * Pi * Sqrt(Result.L * Result.CPlane / 2));
  end
  else
    Result.SRF := NaN;
  Result.OK := True;
  Result.Msg := 'OK';
end;

procedure SpiralQCurve(const S: TSpiralInput; FMin, FMax: Double; N: Integer;
  out F, Q, Lf: TDoubleDynArray);
var
  k: Integer;
  SS: TSpiralInput;
  R: TSpiralResult;
  w, Leff: Double;
begin
  SetLength(F, N);
  SetLength(Q, N);
  SetLength(Lf, N);
  SS := S;
  for k := 0 to N - 1 do
  begin
    F[k] := FMin * Power(FMax / FMin, k / (N - 1));
    SS.Freq := F[k];
    R := AnalyzeSpiral(SS);
    if not R.OK then
    begin
      Q[k] := NaN;
      Lf[k] := NaN;
      Continue;
    end;
    w := 2 * Pi * F[k];
    { effektiv induktans og Q med parallel kapacitans Cp = C/2 (port til jord) }
    if (R.CPlane > 0) and (F[k] < R.SRF) then
    begin
      Leff := R.L / (1 - w * w * R.L * R.CPlane / 2);
      Q[k] := w * R.L / R.RAC * (1 - w * w * R.L * R.CPlane / 2 - Sqr(R.RAC) * R.CPlane / 2 / R.L);
    end
    else if R.CPlane > 0 then
    begin
      Leff := NaN;
      Q[k] := NaN;
    end
    else
    begin
      Leff := R.L;
      Q[k] := R.Q;
    end;
    Lf[k] := Leff;
  end;
end;

end.
