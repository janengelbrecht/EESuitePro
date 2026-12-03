{ ============================================================================
  EE-Suite Pro  -  uEngine_Tools.pas
  Motor for Værktøjer-fanens hurtigberegnere ("Quick Bench Calculators").
  Ingen LCL-afhængighed; alle funktioner er rene beregninger.

  1. Enheder ........... AWG <-> mm²/diameter/mΩ/m, effekt/spænding (dBm,
                          dBW, W, mW, V_rms, V_pk, V_pp, dBV, dBu, dBµV) ved Z0
  2. dB-typer .......... effekt-/spændingsforhold, dB <-> lineær, summering
                          (inkohærent/kohærent), niveauer inkl. dBFS og dBc
  3. Netværk ........... Y <-> Δ (komplekse impedanser); Pi-, T-, bridged-T-
                          og L-dæmpningsled med E-serie og nodalanalyse
  4. Spændingsdeler .... n modstande i serie med belastning på knudepunkter
                          (Thomas-algoritmen) + E-serie-optimering af 2-R-deler
  5. Strømdeler ........ n parallelle grene
  6. RC-attenuator ..... frekvenskompenseret n-trins deler (R_k·C_k = τ)
  7. Effekttab/køling .. lineær regulator, MOSFET (R_DS(on)(T_J) lukket
                          form med løbskhedstest), køleplade R_θSA,max
  8. Batterilevetid .... to-tilstands hurtigestimat
  9. RC-tid & NE555 .... tid til tærskel, Schmitt-oscillator, astabil/mono
 10. Kabelfald ......... ΔV for Cu/Al ved T, syntese af mindste tværsnit
 11. Passive filtre .... RC/RL 1. orden, LC 2. orden (serie-R for Q)
  ============================================================================ }
unit uEngine_Tools;

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}

interface

uses
  SysUtils, Math, Types, uComplex, uCore_ESeries, uCore_WorstCase;

const
  { resistivitet ved 20 °C [Ω·m] og temperaturkoefficient [1/K] }
  RhoCu20 = 1.7241e-8;          { IEC 60028 annealed copper (100 % IACS) }
  AlphaCu = 0.00393;
  RhoAl20 = 2.8264e-8;          { IEC 60889 hard-drawn aluminium (61 % IACS) }
  AlphaAl = 0.00403;
  AWGMin = -3;                  { 0000 (4/0) }
  AWGMax = 40;
  ToolMaxRows = 12;
  { IEC 60228 standardtværsnit [mm²] }
  StdAreasMM2: array[0..21] of Double = (0.5, 0.75, 1, 1.5, 2.5, 4, 6, 10, 16, 25, 35, 50,
    70, 95, 120, 150, 185, 240, 300, 400, 500, 630);

type
  { ------------------------------------------------------------- 1. enheder }
  TPowerUnit = (puDBm, puDBW, puW, puMW, puVrms, puVpk, puVpp, puDBV, puDBu, puDBuV);

  TPowerConv = record
    OK: Boolean;
    Msg: string;
    PW: Double;
    Vrms: Double;
    Values: array[TPowerUnit] of Double;
  end;

  TAWGInfo = record
    Gauge: Integer;
    DiamM: Double;
    AreaM2: Double;
    ROhmPerM: Double;           { kobber ved 20 °C }
  end;

  { ------------------------------------------------------------- 2. dB }
  TLevelUnit = (luDBm, luDBW, luDBV, luDBu, luDBuV, luDBFS, luVrms, luW);

  TDBInput = record
    P1, P2: Double;
    V1, V2: Double;
    DB: Double;
    Levels: TDoubleDynArray;     { [dB] til summering }
    Level: Double;
    LevelUnit: TLevelUnit;
    Z0: Double;
    VFSPeak: Double;             { fuldskala-amplitude (sinus) for dBFS }
    Carrier, Spur: Double;       { [dBm] }
  end;

  TDBResult = record
    OK: Boolean;
    Msg: string;
    PowerDB, VoltDB: Double;
    LinP, LinV: Double;
    SumIncoh, SumCoh: Double;
    LevelOK: Boolean;
    LevelVals: array[TLevelUnit] of Double;
    DBc: Double;
  end;

  { ------------------------------------------------------------- 3. netværk }
  TPadKind = (pkPi, pkT, pkBridgedT, pkL);

  TPadInput = record
    Kind: TPadKind;
    AdB: Double;
    Zin, Zout: Double;
    Pin: Double;                 { [W] indgangseffekt til effektafsættelse }
    Series: TESeries;
  end;

  TPadResult = record
    OK: Boolean;
    Msg: string;
    AMinDB: Double;              { mindste dæmpning for Zin <> Zout }
    N: Integer;
    Names: array of string;
    RIdeal, RE: TDoubleDynArray; { +∞ = udeladt (åben) }
    PDiss: TDoubleDynArray;      { [W] med E-serie-værdier ved Pin }
    AActIdeal, AAct: Double;     { [dB] med ideelle og E-serie-værdier }
    ZinAct, ZoutAct: Double;
    RLIn, RLOut: Double;         { returtab [dB] }
    POut: Double;
  end;

  { ------------------------------------------------------------- 4. deler }
  TVDivInput = record
    Vin: Double;
    R: TDoubleDynArray;          { R1..Rn fra Vin mod GND }
    RL: TDoubleDynArray;         { belastning på knude k (1..n-1); 0 = ingen }
  end;

  TVDivResult = record
    OK: Boolean;
    Msg: string;
    N: Integer;
    V: TDoubleDynArray;          { knude 0..n (V[0] = Vin, V[n] = 0) }
    VUnloaded: TDoubleDynArray;
    IR, PR: TDoubleDynArray;     { strøm og effekt i R1..Rn }
    IL, PL: TDoubleDynArray;     { strøm og effekt i lasten på knude 1..n-1 (indeks 0..n-2) }
    IIn, PIn, RIn: Double;
  end;

  TDivPair = record
    R1, R2: Double;              { R1 øverst, R2 nederst }
    Ratio: Double;
    ErrPct: Double;
    RSum: Double;
  end;
  TDivPairArray = array of TDivPair;

  TIDivInput = record
    UseVoltage: Boolean;
    Iin, Vin: Double;
    R: TDoubleDynArray;
  end;

  TIDivResult = record
    OK: Boolean;
    Msg: string;
    N: Integer;
    Req, Iin, Vin, PTot: Double;
    I, Share, P: TDoubleDynArray;
  end;

  { ------------------------------------------------------------- 6. RC-att. }
  TRCAttInput = record
    R: TDoubleDynArray;          { sektion 1 (øverst) .. n (nederst = udgang) }
    CStray: TDoubleDynArray;     { parasitkapacitet over hver sektion }
    CIn: Double;                 { indgangskapacitet over nederste sektion }
    TauUser: Double;             { 0 = automatisk (mindste mulige τ) }
    TrimPct: Double;             { afvigelse af C1 for under-/overkompensering }
    Series: TESeries;
  end;

  TRCAttResult = record
    OK: Boolean;
    Msg: string;
    N: Integer;
    Tau: Double;
    CTotReq, CAdd, CAddE, CTotAct: TDoubleDynArray;
    TapDC, TapHF: TDoubleDynArray;  { forhold ved knude k (under sektion k) }
    RatioDC, RatioHF, MismatchDB: Double;
    F, MagAct, MagUnder, MagOver, PhAct: TDoubleDynArray;
  end;

  { ------------------------------------------------------------- 7. termik }
  TThermKind = (tkLinear, tkMOSFET, tkDirect);

  TThermInput = record
    Kind: TThermKind;
    Vin, Vout, ILoad, IQ: Double;
    IRms, RDS25, AlphaPct: Double;  { α i %/°C for R_DS(on) }
    PDirect: Double;
    TA, RJC, RCS, RSA, RJA, TJMax: Double;
  end;

  TThermResult = record
    OK: Boolean;
    Msg: string;
    P: Double;                   { ved T_J med køleplade }
    TJ: Double;
    Runaway: Boolean;
    PNoHS, TJNoHS: Double;
    RunawayNoHS: Boolean;
    PMaxNoHS: Double;
    PAtTJMax: Double;
    RSAMax: Double;
    RDSHot: Double;
    Eff: Double;                 { lineær regulator: V_out·I/(V_in·(I+I_Q)) }
  end;

  { ------------------------------------------------------------- 8. batteri }
  TBattQInput = record
    CmAh: Double;
    Derate: Double;              { 0..1 }
    IAct, TAct, ISleep, TSleep: Double;
  end;

  TBattQResult = record
    OK: Boolean;
    Msg: string;
    Duty, IAvg, LifeH, LifeD, LifeY, QCycle: Double;
  end;

  TBattChem = record
    Name: string;
    Derate: Double;
    Note: string;
  end;

  { ------------------------------------------------------------- 9. RC/555 }
  TRCTimeInput = record
    R, C, VCC, V0, VTh, VTPlus, VTMinus: Double;
  end;

  TRCTimeResult = record
    OK: Boolean;
    Msg: string;
    Tau, TCharge, TDischarge: Double;
    SchmittOK: Boolean;
    TH, TL, FOsc, Duty: Double;
    T, VC: TDoubleDynArray;      { ladekurve fra V0 }
  end;

  T555Mode = (m5Astable, m5Mono);

  T555QInput = record
    Mode: T555Mode;
    F, DutyPct, TPulse, C, VCC: Double;
    Series: TESeries;
  end;

  T555QResult = record
    OK: Boolean;
    Msg: string;
    RAIdeal, RBIdeal, RA, RB: Double;
    F, DutyPct, TH, TL, TPulse, TFirst: Double;
    T, VC, VOut: TDoubleDynArray;
  end;

  { ------------------------------------------------------------- 10. kabel }
  TCableMaterial = (cmCopper, cmAluminium);
  TCableSystem = (csDC, csThreePhase);

  TCableInput = record
    Material: TCableMaterial;
    System: TCableSystem;
    TempC, Length, I, AreaM2, VSource: Double;
    DVMax: Double;               { [V] }
  end;

  TCableResult = record
    OK: Boolean;
    Msg: string;
    Rho: Double;
    RCond: Double;               { én leder [Ω] }
    DV, DVPct, PLoss, VLoad: Double;
    AMin: Double;                { [m²] for ΔV_max }
    AStd: Double;                { nærmeste IEC 60228 >= AMin [m²], NaN hvis ingen }
    AWGStd: Integer;             { største AWG-nummer med areal >= AMin; AWGMin-1 hvis ingen }
    AWGEq: Double;               { AWG for det givne tværsnit }
  end;

  { ------------------------------------------------------------- 11. filtre }
  TPFKind = (pfRCLP, pfRCHP, pfRLLP, pfRLHP, pfLCLP, pfLCHP);

  TPFInput = record
    Kind: TPFKind;
    FC: Double;                  { RC/RL: -3 dB; LC: naturlig f0 }
    Q: Double;                   { kun LC }
    Fixed: Double;               { RC: C; RL: R; LC: C }
    SeriesR, SeriesC, SeriesL: TESeries;
  end;

  TPFResult = record
    OK: Boolean;
    Msg: string;
    RI, LI, CI: Double;          { ideelle værdier (NaN = bruges ikke) }
    RE, LE, CE: Double;          { E-serie }
    F3Ideal, F3Act, F0Act, QAct, Zeta: Double;
    PhAtF3: Double;              { [°] ved faktisk -3 dB-frekvens }
    F, MagI, PhI, MagA, PhA: TDoubleDynArray;
  end;

const
  PowerUnitNames: array[TPowerUnit] of string = ('dBm', 'dBW', 'W', 'mW', 'V_rms', 'V_pk',
    'V_pp', 'dBV', 'dBu', 'dBµV');
  LevelUnitNames: array[TLevelUnit] of string = ('dBm', 'dBW', 'dBV', 'dBu', 'dBµV',
    'dBFS', 'V_rms', 'W');
  PadNames: array[TPadKind] of string = ('Pi-led', 'T-led', 'Bridged-T', 'L-led');
  PFNames: array[TPFKind] of string = ('RC lavpas', 'RC højpas', 'RL lavpas', 'RL højpas',
    'LC lavpas (2. orden)', 'LC højpas (2. orden)');
  BattChems: array[0..6] of TBattChem = (
    (Name: 'Li-ion / Li-po'; Derate: 0.85; Note: 'ca. 2-3 %/måned selvafladning, mister kapacitet med alderen'),
    (Name: 'LiFePO4'; Derate: 0.90; Note: 'flad afladekurve, ca. 3 %/måned'),
    (Name: 'LiSOCl2 (Li-thionylklorid)'; Derate: 0.80; Note: 'meget lav selvafladning, men passivering og pulsbegrænsning'),
    (Name: 'Li-MnO2 knapcelle (CR2032)'; Derate: 0.70; Note: 'kapaciteten falder kraftigt ved pulser over ca. 1 mA'),
    (Name: 'NiMH'; Derate: 0.70; Note: 'høj selvafladning (LSD-typer ca. 1 %/måned)'),
    (Name: 'Alkaline'; Derate: 0.60; Note: 'kapaciteten afhænger stærkt af strøm og cut-off-spænding'),
    (Name: 'Brugerdefineret'; Derate: 0.80; Note: ''));

{ 1 }
function AWGName(N: Integer): string;
function AWGDiameter(const N: Double): Double;
function AWGArea(const N: Double): Double;
function AWGFromArea(const A: Double): Double;
function AWGFromDiameter(const D: Double): Double;
function AWGInfo(N: Integer): TAWGInfo;
function SmallestAWGForArea(const A: Double): Integer;
function ConvertPower(const Value: Double; U: TPowerUnit; const Z0: Double): TPowerConv;
{ 2 }
function AnalyzeDB(const I: TDBInput): TDBResult;
{ 3 }
function WyeToDelta(const Z1, Z2, Z3: complex; out ZA, ZB, ZC: complex): Boolean;
function DeltaToWye(const ZA, ZB, ZC: complex; out Z1, Z2, Z3: complex): Boolean;
function DesignPad(const I: TPadInput): TPadResult;
function DefaultPad: TPadInput;
{ 4/5 }
function AnalyzeVDiv(const I: TVDivInput): TVDivResult;
{ worst-case for knudespændingen V[Node] (1..n-1): V_in (forsyningstolerance),
  R_1..R_n og de belastende R_L (tolerance + TK) over T_min..T_max }
function VDivWorstCase(const I: TVDivInput; Node: Integer; const S: TWCSettings;
  out Vars: TWCVarArray): TWCResult;
{ worst-case for strømmen i gren k (0-baseret): R (tolerance + TK), V_in ved spændingskilde }
function IDivWorstCase(const I: TIDivInput; Branch: Integer; const S: TWCSettings;
  out Vars: TWCVarArray): TWCResult;
{ worst-case for RC-attenuatorens HF/DC-fejltilpasning [dB]: R_k og de tilføjede C_k }
function RCAttWorstCase(const I: TRCAttInput; const R: TRCAttResult; const S: TWCSettings;
  out Vars: TWCVarArray): TWCResult;
{ RC-tider: ladetid til V_th (WCharge) og Schmitt-oscillatorens frekvens (WOsc) }
procedure RCTimeWorstCase(const I: TRCTimeInput; const S: TWCSettings; out Vars: TWCVarArray;
  out WCharge, WOsc: TWCResult);
{ NE555-hurtigberegner: frekvens, duty [%] og pulsbredde }
procedure T555QWorstCase(const I: T555QInput; const R: T555QResult; const S: TWCSettings;
  out Vars: TWCVarArray; out WF, WD, WT: TWCResult);
{ passive filtre: faktisk -3 dB-frekvens med R, L og C }
function PFWorstCase(const I: TPFInput; const R: TPFResult; const S: TWCSettings;
  out Vars: TWCVarArray): TWCResult;
{ effekttab: T_J med T_A = T_min..T_max og V_in-tolerance (lineær regulator) }
function ThermWorstCase(const I: TThermInput; const S: TWCSettings;
  out Vars: TWCVarArray): TWCResult;
{ kabel: spænding ved lasten med lederen ved T_min..T_max og kildespændingens tolerance }
function CableWorstCase(const I: TCableInput; const S: TWCSettings;
  out Vars: TWCVarArray): TWCResult;
function OptimizeDivider(const Ratio, RTot: Double; S: TESeries; MaxResults: Integer): TDivPairArray;
function AnalyzeIDiv(const I: TIDivInput): TIDivResult;
{ 6 }
function AnalyzeRCAtt(const I: TRCAttInput): TRCAttResult;
{ 7 }
function DefaultTherm: TThermInput;
function AnalyzeTherm(const I: TThermInput): TThermResult;
{ 8 }
function AnalyzeBattQ(const I: TBattQInput): TBattQResult;
{ 9 }
function AnalyzeRCTime(const I: TRCTimeInput): TRCTimeResult;
function Analyze555Q(const I: T555QInput): T555QResult;
{ 10 }
function DefaultCable: TCableInput;
function AnalyzeCable(const I: TCableInput): TCableResult;
{ 11 }
function DefaultPF: TPFInput;
function AnalyzePF(const I: TPFInput): TPFResult;

{ 12. Feedback-deler til regulator (Etape 12) }
type
  TFBInput = record
    Vout: Double;            { ønsket udgangsspænding [V] }
    Vref: Double;            { referencespænding (typisk) [V] }
    VrefTolPct: Double;      { ± tolerance på V_ref over temperatur [%] }
    Ifb: Double;             { maks. |I_FB| (bias-strøm i FB-benet) [A] }
    LockR2: Boolean;         { True: R2 er låst; False: R2 ud fra deler-strøm }
    Idiv: Double;            { ønsket strøm i deleren [A] }
    R2Lock: Double;          { låst R2 [Ω] }
    Series: TESeries;
    RTolPct: Double;         { modstandstolerance [%] }
    RTCppm: Double;          { modstandens temperaturkoefficient [ppm/°C] }
    DeltaT: Double;          { største afvigelse fra 25 °C [K] }
    VoutTolReqPct: Double;   { krævet ± V_out-tolerance [%] (0 = intet krav) }
    R1Own, R2Own: Double;    { eget par til kontrol (0 = intet) }
  end;

  TFBPair = record
    R1, R2: Double;          { R1 øverst (V_out - FB), R2 nederst (FB - GND) }
    VNom: Double;            { nominel V_out med I_FB = 0 }
    ErrPct: Double;          { E-serie-fejl i forhold til ønsket V_out }
    VMin, VMax: Double;      { worst-case (ekstremværdi) }
    WCPct: Double;           { største |afvigelse| fra ønsket V_out [%] }
    RSSPct: Double;          { statistisk (RSS) spredning om VNom [%] }
    IDivA: Double;           { strøm i deleren [A] }
    P1, P2: Double;          { effekt i R1 og R2 [W] }
    IfbErrPct: Double;       { I_FB·R1 / V_out [%] }
    Meets: Boolean;          { opfylder krævet tolerance (worst-case) }
    Own: Boolean;            { brugerens eget par }
  end;
  TFBPairArray = array of TFBPair;

  TFBResult = record
    OK: Boolean;
    Msg: string;
    Gain: Double;            { V_out / V_ref }
    Sens: Double;            { følsomhed |d ln V_out / d ln R| = 1 - V_ref/V_out }
    ERPct: Double;           { modstandens samlede worst-case afvigelse [%] }
    RTolMaxPct: Double;      { største R-tolerance der opfylder kravet (NaN = umuligt / intet krav) }
    Pairs: TFBPairArray;
  end;

function DefaultFB: TFBInput;
function EvalFBPair(const I: TFBInput; const R1, R2: Double): TFBPair;
function AnalyzeFB(const I: TFBInput): TFBResult;

implementation

function Fin(const X: Double): Boolean; inline;
begin
  Result := not (IsNan(X) or IsInfinite(X));
end;

function Pos0(const X: Double): Boolean; inline;
begin
  Result := Fin(X) and (X > 0);
end;

function SafeLog10(const X: Double): Double;
begin
  if IsNan(X) then Exit(NaN);
  if X <= 0 then Exit(NegInfinity);
  if IsInfinite(X) then Exit(Infinity);
  Result := Log10(X);
end;

function DBPow(const R: Double): Double; inline;
begin
  Result := 10 * SafeLog10(R);
end;

function DBVolt(const R: Double): Double; inline;
begin
  Result := 20 * SafeLog10(R);
end;

function Pow10(const X: Double): Double;
begin
  if IsNan(X) then Exit(NaN);
  if X > 300 then Exit(Infinity);
  if X < -300 then Exit(0);
  Result := Power(10, X);
end;

function SafeExp(X: Double): Double;
begin
  if X > 700 then X := 700;
  if X < -700 then Exit(0);
  Result := Exp(X);
end;

function ERound(const X: Double; S: TESeries): Double;
begin
  if not Pos0(X) then Exit(X);
  if S = esExact then Exit(X);
  Result := ENearest(X, S);
end;

function ReturnLoss(const Z, Z0: Double): Double;
var
  D: Double;
begin
  if not (Fin(Z) and Pos0(Z0)) then Exit(NaN);
  D := Abs(Z - Z0);
  if D <= 1e-12 * Z0 then Exit(Infinity);
  Result := 20 * Log10((Z + Z0) / D);
end;

{ ============================================================== 1. enheder }

function AWGName(N: Integer): string;
begin
  case N of
    -3: Result := '0000 (4/0)';
    -2: Result := '000 (3/0)';
    -1: Result := '00 (2/0)';
    0: Result := '0 (1/0)';
  else
    Result := IntToStr(N);
  end;
end;

{ ASTM B258: d = 0,127 mm · 92^((36 - n)/39); 0000 = -3, 000 = -2, 00 = -1 }
function AWGDiameter(const N: Double): Double;
begin
  Result := 0.127e-3 * Power(92, (36 - N) / 39);
end;

function AWGArea(const N: Double): Double;
begin
  Result := Pi / 4 * Sqr(AWGDiameter(N));
end;

function AWGFromDiameter(const D: Double): Double;
begin
  if not Pos0(D) then Exit(NaN);
  Result := 36 - 39 * Ln(D / 0.127e-3) / Ln(92);
end;

function AWGFromArea(const A: Double): Double;
begin
  if not Pos0(A) then Exit(NaN);
  Result := AWGFromDiameter(Sqrt(4 * A / Pi));
end;

function AWGInfo(N: Integer): TAWGInfo;
begin
  Result.Gauge := N;
  Result.DiamM := AWGDiameter(N);
  Result.AreaM2 := AWGArea(N);
  Result.ROhmPerM := RhoCu20 / Result.AreaM2;
end;

function SmallestAWGForArea(const A: Double): Integer;
var
  N: Integer;
begin
  { største AWG-nummer (tyndeste tråd) hvis areal stadig er >= A }
  if not Pos0(A) then Exit(AWGMax);
  for N := AWGMax downto AWGMin do
    if AWGArea(N) >= A * (1 - 1e-9) then Exit(N);
  Result := AWGMin - 1;
end;

function ConvertPower_Impl(const Value: Double; U: TPowerUnit; const Z0: Double): TPowerConv;
var
  R: TPowerConv;
  P, Vr: Double;
begin
  R := Default(TPowerConv);
  R.OK := False;
  if not Pos0(Z0) then
  begin
    R.Msg := 'Z0 skal være > 0.';
    Exit(R);
  end;
  if not Fin(Value) then
  begin
    R.Msg := 'Ugyldig værdi.';
    Exit(R);
  end;
  P := NaN; Vr := NaN;
  case U of
    puDBm: P := 1e-3 * Pow10(Value / 10);
    puDBW: P := Pow10(Value / 10);
    puW: P := Value;
    puMW: P := Value * 1e-3;
    puVrms: Vr := Value;
    puVpk: Vr := Value / Sqrt(2);
    puVpp: Vr := Value / (2 * Sqrt(2));
    puDBV: Vr := Pow10(Value / 20);
    puDBu: Vr := Sqrt(0.6) * Pow10(Value / 20);
    puDBuV: Vr := 1e-6 * Pow10(Value / 20);
  end;
  if IsNan(Vr) then
  begin
    if P < 0 then
    begin
      R.Msg := 'Effekten skal være >= 0.';
      Exit(R);
    end;
    Vr := Sqrt(P * Z0);
  end
  else
  begin
    if Vr < 0 then
    begin
      R.Msg := 'Spændingen skal være >= 0.';
      Exit(R);
    end;
    P := Sqr(Vr) / Z0;
  end;
  if not (Fin(P) and Fin(Vr)) then
  begin
    R.Msg := 'Værdien ligger uden for det regnbare område.';
    Exit(R);
  end;
  R.PW := P;
  R.Vrms := Vr;
  R.Values[puDBm] := DBPow(P / 1e-3);
  R.Values[puDBW] := DBPow(P);
  R.Values[puW] := P;
  R.Values[puMW] := P * 1e3;
  R.Values[puVrms] := Vr;
  R.Values[puVpk] := Vr * Sqrt(2);
  R.Values[puVpp] := Vr * 2 * Sqrt(2);
  R.Values[puDBV] := DBVolt(Vr);
  R.Values[puDBu] := DBVolt(Vr / Sqrt(0.6));
  R.Values[puDBuV] := DBVolt(Vr / 1e-6);
  R.OK := True;
  Result := R;
end;

{ ================================================================== 2. dB }

function AnalyzeDB_Impl(const I: TDBInput): TDBResult;
var
  R: TDBResult;
  q: Integer;
  SP, SV, Vr, P, VFSrms: Double;
  U: TLevelUnit;
begin
  R := Default(TDBResult);
  R.PowerDB := NaN; R.VoltDB := NaN; R.LinP := NaN; R.LinV := NaN;
  R.SumIncoh := NaN; R.SumCoh := NaN; R.DBc := NaN;
  for U := Low(TLevelUnit) to High(TLevelUnit) do R.LevelVals[U] := NaN;
  if Pos0(I.P1) and Fin(I.P2) and (I.P2 >= 0) then R.PowerDB := DBPow(I.P2 / I.P1);
  if Pos0(I.V1) and Fin(I.V2) then R.VoltDB := DBVolt(Abs(I.V2) / I.V1);
  if Fin(I.DB) then
  begin
    R.LinP := Pow10(I.DB / 10);
    R.LinV := Pow10(I.DB / 20);
  end;
  if Length(I.Levels) > 0 then
  begin
    SP := 0; SV := 0;
    for q := 0 to High(I.Levels) do
      if Fin(I.Levels[q]) then
      begin
        SP := SP + Pow10(I.Levels[q] / 10);
        SV := SV + Pow10(I.Levels[q] / 20);
      end;
    R.SumIncoh := DBPow(SP);
    R.SumCoh := DBVolt(SV);
  end;
  { niveaukonvertering: alt via V_rms og P ved Z0 }
  R.LevelOK := False;
  if Pos0(I.Z0) and Fin(I.Level) then
  begin
    VFSrms := NaN;
    if Pos0(I.VFSPeak) then VFSrms := I.VFSPeak / Sqrt(2);
    Vr := NaN;
    case I.LevelUnit of
      luDBm: Vr := Sqrt(1e-3 * Pow10(I.Level / 10) * I.Z0);
      luDBW: Vr := Sqrt(Pow10(I.Level / 10) * I.Z0);
      luDBV: Vr := Pow10(I.Level / 20);
      luDBu: Vr := Sqrt(0.6) * Pow10(I.Level / 20);
      luDBuV: Vr := 1e-6 * Pow10(I.Level / 20);
      luDBFS: if Fin(VFSrms) then Vr := VFSrms * Pow10(I.Level / 20);
      luVrms: if I.Level >= 0 then Vr := I.Level;
      luW: if I.Level >= 0 then Vr := Sqrt(I.Level * I.Z0);
    end;
    if Fin(Vr) then
    begin
      P := Sqr(Vr) / I.Z0;
      R.LevelVals[luDBm] := DBPow(P / 1e-3);
      R.LevelVals[luDBW] := DBPow(P);
      R.LevelVals[luDBV] := DBVolt(Vr);
      R.LevelVals[luDBu] := DBVolt(Vr / Sqrt(0.6));
      R.LevelVals[luDBuV] := DBVolt(Vr / 1e-6);
      if Fin(VFSrms) then R.LevelVals[luDBFS] := DBVolt(Vr / VFSrms);
      R.LevelVals[luVrms] := Vr;
      R.LevelVals[luW] := P;
      R.LevelOK := True;
    end;
  end;
  if Fin(I.Carrier) and Fin(I.Spur) then R.DBc := I.Spur - I.Carrier;
  R.OK := True;
  Result := R;
end;

{ =============================================================== 3. netværk }

{ Knudenavne: Y-impedans Z1, Z2, Z3 sidder ved knude 1, 2, 3.
  Δ: Z_A mellem 2-3 (modsat knude 1), Z_B mellem 3-1, Z_C mellem 1-2. }
function WyeToDelta_Impl(const Z1, Z2, Z3: complex; out ZA, ZB, ZC: complex): Boolean;
var
  S: complex;
begin
  ZA := cinit(0, 0); ZB := cinit(0, 0); ZC := cinit(0, 0);
  if (cmod(Z1) = 0) or (cmod(Z2) = 0) or (cmod(Z3) = 0) then Exit(False);
  S := Z1 * Z2 + Z2 * Z3 + Z3 * Z1;
  ZA := S / Z1;
  ZB := S / Z2;
  ZC := S / Z3;
  Result := True;
end;

function DeltaToWye_Impl(const ZA, ZB, ZC: complex; out Z1, Z2, Z3: complex): Boolean;
var
  S: complex;
begin
  Z1 := cinit(0, 0); Z2 := cinit(0, 0); Z3 := cinit(0, 0);
  S := ZA + ZB + ZC;
  if cmod(S) = 0 then Exit(False);
  Z1 := ZB * ZC / S;
  Z2 := ZC * ZA / S;
  Z3 := ZA * ZB / S;
  Result := True;
end;

type
  TRes = record
    A, B: Integer;              { knuder, 0 = GND }
    R: Double;                  { +∞ = åben }
  end;
  TResArray = array of TRes;

{ Løser G·V = Iinj for knuder 1..NN (Gauss med delvis pivotering). }
function SolveNodal(NN: Integer; const E: TResArray; const GExtra, IInj: array of Double;
  out V: TDoubleDynArray): Boolean;
var
  G: array of array of Double;
  B: TDoubleDynArray;
  q, j, p, r: Integer;
  g0, f, mx: Double;

  procedure AddG(a, bb: Integer; gv: Double);
  begin
    if a > 0 then G[a - 1, a - 1] := G[a - 1, a - 1] + gv;
    if bb > 0 then G[bb - 1, bb - 1] := G[bb - 1, bb - 1] + gv;
    if (a > 0) and (bb > 0) then
    begin
      G[a - 1, bb - 1] := G[a - 1, bb - 1] - gv;
      G[bb - 1, a - 1] := G[bb - 1, a - 1] - gv;
    end;
  end;

begin
  V := nil;
  SetLength(G, NN, NN);
  SetLength(B, NN);
  for q := 0 to NN - 1 do
  begin
    for j := 0 to NN - 1 do G[q, j] := 0;
    B[q] := IInj[q];
    G[q, q] := GExtra[q];
  end;
  for q := 0 to High(E) do
    if Fin(E[q].R) and (E[q].R > 0) then
    begin
      g0 := 1 / E[q].R;
      AddG(E[q].A, E[q].B, g0);
    end;
  for q := 0 to NN - 1 do
  begin
    p := q;
    mx := Abs(G[q, q]);
    for r := q + 1 to NN - 1 do
      if Abs(G[r, q]) > mx then
      begin
        mx := Abs(G[r, q]);
        p := r;
      end;
    if mx < 1e-300 then Exit(False);
    if p <> q then
    begin
      for j := 0 to NN - 1 do
      begin
        f := G[q, j]; G[q, j] := G[p, j]; G[p, j] := f;
      end;
      f := B[q]; B[q] := B[p]; B[p] := f;
    end;
    for r := q + 1 to NN - 1 do
    begin
      f := G[r, q] / G[q, q];
      if f <> 0 then
      begin
        for j := q to NN - 1 do G[r, j] := G[r, j] - f * G[q, j];
        B[r] := B[r] - f * B[q];
      end;
    end;
  end;
  SetLength(V, NN + 1);
  V[0] := 0;
  for q := NN - 1 downto 0 do
  begin
    f := B[q];
    for j := q + 1 to NN - 1 do f := f - G[q, j] * V[j + 1];
    V[q + 1] := f / G[q, q];
  end;
  Result := True;
end;

function DefaultPad: TPadInput;
begin
  Result.Kind := pkPi;
  Result.AdB := 10;
  Result.Zin := 50;
  Result.Zout := 50;
  Result.Pin := 1;
  Result.Series := esE96;
end;

{ Evaluerer et dæmpningsled: knude 1 = indgang, 2 = udgang, 3 = intern }
procedure EvalPad(const E: TResArray; NN: Integer; const Zs, ZL, Pin: Double;
  out AdB, ZinA, ZoutA, POut: Double; out PD: TDoubleDynArray);
var
  GX, II: TDoubleDynArray;
  V: TDoubleDynArray;
  q: Integer;
  I1, PinPad, Sc: Double;
begin
  AdB := NaN; ZinA := NaN; ZoutA := NaN; POut := NaN;
  PD := nil;
  SetLength(GX, NN);
  SetLength(II, NN);
  { indgangsimpedans: 1 A ind i knude 1, last på knude 2 }
  for q := 0 to NN - 1 do begin GX[q] := 0; II[q] := 0; end;
  GX[1] := 1 / ZL;
  II[0] := 1;
  if not SolveNodal(NN, E, GX, II, V) then Exit;
  ZinA := V[1];
  { udgangsimpedans: 1 A ind i knude 2, kilde-Z på knude 1 }
  for q := 0 to NN - 1 do begin GX[q] := 0; II[q] := 0; end;
  GX[0] := 1 / Zs;
  II[1] := 1;
  if not SolveNodal(NN, E, GX, II, V) then Exit;
  ZoutA := V[2];
  { drift: Norton-kilde (1 V bag Zs) og last ZL }
  for q := 0 to NN - 1 do begin GX[q] := 0; II[q] := 0; end;
  GX[0] := 1 / Zs;
  GX[1] := 1 / ZL;
  II[0] := 1 / Zs;
  if not SolveNodal(NN, E, GX, II, V) then Exit;
  I1 := (1 - V[1]) / Zs;
  PinPad := V[1] * I1;
  POut := Sqr(V[2]) / ZL;
  if (PinPad <= 0) or (POut <= 0) then Exit;
  AdB := 10 * Log10(PinPad / POut);
  if Pos0(Pin) then Sc := Pin / PinPad else Sc := 1 / PinPad;
  POut := POut * Sc;
  SetLength(PD, Length(E));
  for q := 0 to High(E) do
    if Fin(E[q].R) and (E[q].R > 0) then
      PD[q] := Sqr(V[E[q].A] - V[E[q].B]) / E[q].R * Sc
    else
      PD[q] := 0;
end;

function DesignPad_Impl(const I: TPadInput): TPadResult;
var
  R: TPadResult;
  K, Kmin, Z1, Z2, Rp, NV, Tmp, AI, ZI, ZO, PO: Double;
  E: TResArray;
  NN, q: Integer;
  PD: TDoubleDynArray;

  procedure SetN(Count: Integer);
  begin
    R.N := Count;
    SetLength(R.Names, Count);
    SetLength(R.RIdeal, Count);
    SetLength(R.RE, Count);
    SetLength(E, Count);
  end;

  procedure Elem(Idx: Integer; const Nm: string; a, b: Integer; const Rv: Double);
  begin
    R.Names[Idx] := Nm;
    R.RIdeal[Idx] := Rv;
    E[Idx].A := a;
    E[Idx].B := b;
    E[Idx].R := Rv;
  end;

begin
  R := Default(TPadResult);
  R.OK := False;
  R.AMinDB := NaN; R.AActIdeal := NaN; R.AAct := NaN;
  R.ZinAct := NaN; R.ZoutAct := NaN; R.RLIn := NaN; R.RLOut := NaN; R.POut := NaN;
  E := nil;
  if not (Pos0(I.Zin) and Pos0(I.Zout) and Pos0(I.AdB)) then
  begin
    R.Msg := 'Kræver dæmpning > 0 dB og Z_in, Z_out > 0.';
    Exit(R);
  end;
  if I.AdB > 200 then
  begin
    R.Msg := 'Dæmpningen er begrænset til 200 dB.';
    Exit(R);
  end;
  K := Pow10(I.AdB / 10);
  Z1 := I.Zin;
  Z2 := I.Zout;
  { mindste dæmpning for et tilpasset led mellem forskellige impedanser }
  Tmp := Max(Z1, Z2) / Min(Z1, Z2);
  Kmin := Sqr(Sqrt(Tmp) + Sqrt(Tmp - 1));
  R.AMinDB := 10 * Log10(Kmin);
  NN := 2;
  case I.Kind of
    pkPi, pkT:
      begin
        if K < Kmin * (1 - 1e-12) then
        begin
          R.Msg := Format('Et tilpasset %s mellem %s Ω og %s Ω kræver mindst %.3f dB dæmpning.',
            [PadNames[I.Kind], FloatToStr(Z1), FloatToStr(Z2), R.AMinDB]);
          Exit(R);
        end;
        SetN(3);
        if I.Kind = pkT then
        begin
          NN := 3;
          Tmp := 2 * Sqrt(K * Z1 * Z2) / (K - 1);
          Elem(0, 'R1 (serie, indgang)', 1, 3, Max(0, Z1 * (K + 1) / (K - 1) - Tmp));
          Elem(1, 'R2 (serie, udgang)', 3, 2, Max(0, Z2 * (K + 1) / (K - 1) - Tmp));
          Elem(2, 'R3 (shunt)', 3, 0, Tmp);
        end
        else
        begin
          Tmp := (K - 1) / 2 * Sqrt(Z1 * Z2 / K);
          NV := (K + 1) / (Z1 * (K - 1)) - 1 / Tmp;
          if NV > 1e-15 / Z1 then Elem(0, 'R1 (shunt, indgang)', 1, 0, 1 / NV)
          else Elem(0, 'R1 (shunt, indgang)', 1, 0, Infinity);
          NV := (K + 1) / (Z2 * (K - 1)) - 1 / Tmp;
          if NV > 1e-15 / Z2 then Elem(1, 'R2 (shunt, udgang)', 2, 0, 1 / NV)
          else Elem(1, 'R2 (shunt, udgang)', 2, 0, Infinity);
          Elem(2, 'R3 (serie)', 1, 2, Tmp);
        end;
      end;
    pkBridgedT:
      begin
        if Abs(Z1 - Z2) > 1e-9 * Z1 then
        begin
          R.Msg := 'Bridged-T findes kun for Z_in = Z_out. Brug Pi- eller T-led.';
          Exit(R);
        end;
        NV := Sqrt(K);
        NN := 3;
        SetN(4);
        Elem(0, 'Ra (serie, = Z0)', 1, 3, Z1);
        Elem(1, 'Rb (serie, = Z0)', 3, 2, Z1);
        Elem(2, 'R_bro', 1, 2, Z1 * (NV - 1));
        Elem(3, 'R_shunt', 3, 0, Z1 / (NV - 1));
      end;
    pkL:
      begin
        { tilpasset mod indgangen (Z_in) med lasten Z_out; udgangssiden er
          kun tilpasset i minimum-tab-tilfældet }
        Rp := Sqrt(Z1 * Z2 / K);           { R2 || Z_out }
        if (Rp > Z1 * (1 + 1e-12)) or (Rp > Z2 * (1 + 1e-12)) then
        begin
          R.Msg := Format('L-led: dæmpningen skal være mindst %.3f dB ved disse impedanser.',
            [10 * Log10(Max(Z1 / Z2, Z2 / Z1))]);
          Exit(R);
        end;
        SetN(2);
        Elem(0, 'R1 (serie)', 1, 2, Max(0, Z1 - Rp));
        if Z2 - Rp > 1e-12 * Z2 then
          Elem(1, 'R2 (shunt over lasten)', 2, 0, Rp * Z2 / (Z2 - Rp))
        else
          Elem(1, 'R2 (shunt over lasten)', 2, 0, Infinity);
      end;
  end;
  { serie-R = 0 kortslutter: modelleres som meget lille modstand }
  for q := 0 to R.N - 1 do
    if E[q].R <= 0 then E[q].R := 1e-9 * Min(Z1, Z2);
  EvalPad(E, NN, Z1, Z2, I.Pin, AI, ZI, ZO, PO, PD);
  R.AActIdeal := AI;
  for q := 0 to R.N - 1 do
  begin
    if Fin(R.RIdeal[q]) and (R.RIdeal[q] > 0) then R.RE[q] := ERound(R.RIdeal[q], I.Series)
    else R.RE[q] := R.RIdeal[q];
    if Fin(R.RE[q]) and (R.RE[q] > 0) then E[q].R := R.RE[q]
    else if Fin(R.RE[q]) then E[q].R := 1e-9 * Min(Z1, Z2)
    else E[q].R := Infinity;
  end;
  EvalPad(E, NN, Z1, Z2, I.Pin, AI, ZI, ZO, PO, PD);
  R.AAct := AI;
  R.ZinAct := ZI;
  R.ZoutAct := ZO;
  R.RLIn := ReturnLoss(ZI, Z1);
  R.RLOut := ReturnLoss(ZO, Z2);
  R.POut := PO;
  R.PDiss := PD;
  if Length(R.PDiss) <> R.N then
  begin
    R.Msg := 'Netværket kunne ikke løses.';
    Exit(R);
  end;
  R.OK := True;
  Result := R;
end;

{ ============================================================ 4./5. delere }

function AnalyzeVDiv_Impl(const I: TVDivInput): TVDivResult;
var
  R: TVDivResult;
  N, k: Integer;
  Gs, GL, aa, bb, cc, dd, cp, dp: TDoubleDynArray;
  den, RSum: Double;
begin
  R := Default(TVDivResult);
  R.OK := False;
  N := Length(I.R);
  R.N := N;
  if (N < 1) or (N > ToolMaxRows) then
  begin
    R.Msg := Format('Kræver 1 til %d modstande.', [ToolMaxRows]);
    Exit(R);
  end;
  if not Fin(I.Vin) then
  begin
    R.Msg := 'Ugyldig V_in.';
    Exit(R);
  end;
  for k := 0 to N - 1 do
    if not Pos0(I.R[k]) then
    begin
      R.Msg := Format('R%d skal være > 0.', [k + 1]);
      Exit(R);
    end;
  SetLength(Gs, N);
  for k := 0 to N - 1 do Gs[k] := 1 / I.R[k];
  SetLength(GL, N + 1);
  for k := 0 to N do GL[k] := 0;
  for k := 1 to N - 1 do
    if (k - 1 < Length(I.RL)) and Fin(I.RL[k - 1]) and (I.RL[k - 1] > 0) then
      GL[k] := 1 / I.RL[k - 1];
  SetLength(R.V, N + 1);
  R.V[0] := I.Vin;
  R.V[N] := 0;
  { Thomas-algoritme for knude 1..N-1:
    -G(k)·V(k-1) + (G(k) + G(k+1) + GL(k))·V(k) - G(k+1)·V(k+1) = 0 }
  if N > 1 then
  begin
    SetLength(aa, N); SetLength(bb, N); SetLength(cc, N); SetLength(dd, N);
    SetLength(cp, N); SetLength(dp, N);
    for k := 1 to N - 1 do
    begin
      aa[k] := -Gs[k - 1];
      bb[k] := Gs[k - 1] + Gs[k] + GL[k];
      cc[k] := -Gs[k];
      dd[k] := 0;
    end;
    dd[1] := Gs[0] * I.Vin;
    aa[1] := 0;
    cc[N - 1] := 0;
    cp[1] := cc[1] / bb[1];
    dp[1] := dd[1] / bb[1];
    for k := 2 to N - 1 do
    begin
      den := bb[k] - aa[k] * cp[k - 1];
      cp[k] := cc[k] / den;
      dp[k] := (dd[k] - aa[k] * dp[k - 1]) / den;
    end;
    R.V[N - 1] := dp[N - 1];
    for k := N - 2 downto 1 do R.V[k] := dp[k] - cp[k] * R.V[k + 1];
  end;
  SetLength(R.IR, N);
  SetLength(R.PR, N);
  for k := 0 to N - 1 do
  begin
    R.IR[k] := (R.V[k] - R.V[k + 1]) * Gs[k];
    R.PR[k] := Sqr(R.V[k] - R.V[k + 1]) * Gs[k];
  end;
  SetLength(R.IL, Max(0, N - 1));
  SetLength(R.PL, Max(0, N - 1));
  for k := 1 to N - 1 do
  begin
    R.IL[k - 1] := R.V[k] * GL[k];
    R.PL[k - 1] := Sqr(R.V[k]) * GL[k];
  end;
  R.IIn := R.IR[0];
  R.PIn := I.Vin * R.IIn;
  if R.IIn <> 0 then R.RIn := I.Vin / R.IIn else R.RIn := Infinity;
  RSum := 0;
  for k := 0 to N - 1 do RSum := RSum + I.R[k];
  SetLength(R.VUnloaded, N + 1);
  den := 0;
  R.VUnloaded[0] := I.Vin;
  for k := 0 to N - 1 do
  begin
    den := den + I.R[k];
    R.VUnloaded[k + 1] := I.Vin * (1 - den / RSum);
  end;
  R.VUnloaded[N] := 0;
  R.OK := True;
  Result := R;
end;

function OptimizeDivider_Impl(const Ratio, RTot: Double; S: TESeries; MaxResults: Integer): TDivPairArray;
var
  Ms: TDoubleArray;
  L: TDivPairArray;
  d, d0, m, c, k, j: Integer;
  R2, R1i, R1, Rs, Rt, Err: Double;
  P: TDivPair;
  Cand: array[0..2] of Double;

  function Score(const X: TDivPair): Double;
  begin
    Result := Abs(X.ErrPct) + 0.01 * Abs(Ln(X.RSum / RTot));
  end;

  procedure AddPair(const A, B: Double);
  var
    q: Integer;
  begin
    if not (Pos0(A) and Pos0(B)) then Exit;
    Rs := A + B;
    if (Rs < RTot / 3) or (Rs > RTot * 3) then Exit;
    Rt := B / Rs;
    Err := (Rt - Ratio) / Ratio * 100;
    for q := 0 to High(L) do
      if (Abs(L[q].R1 - A) < 1e-9 * A) and (Abs(L[q].R2 - B) < 1e-9 * B) then Exit;
    SetLength(L, Length(L) + 1);
    L[High(L)].R1 := A;
    L[High(L)].R2 := B;
    L[High(L)].Ratio := Rt;
    L[High(L)].ErrPct := Err;
    L[High(L)].RSum := Rs;
  end;

begin
  Result := nil;
  L := nil;
  if not (Fin(Ratio) and (Ratio > 0) and (Ratio < 1) and Pos0(RTot)) then Exit;
  if (RTot > 1e12) or (RTot < 1e-3) then Exit;
  if S = esExact then S := esE192;
  Ms := ESeriesMantissas(S);
  d0 := Floor(Log10(RTot));
  for d := d0 - 3 to d0 + 1 do
    for m := 0 to High(Ms) do
    begin
      R2 := Ms[m] * Power(10, d);
      R1i := R2 * (1 - Ratio) / Ratio;
      Cand[0] := ENearest(R1i, S);
      Cand[1] := ENextUp(R1i, S);
      Cand[2] := ENextDown(R1i, S);
      for c := 0 to 2 do
      begin
        R1 := Cand[c];
        AddPair(R1, R2);
      end;
    end;
  { simpel sortering (få elementer) }
  for k := 1 to High(L) do
  begin
    P := L[k];
    j := k - 1;
    while (j >= 0) and (Score(L[j]) > Score(P)) do
    begin
      L[j + 1] := L[j];
      Dec(j);
    end;
    L[j + 1] := P;
  end;
  if Length(L) > MaxResults then SetLength(L, MaxResults);
  Result := L;
end;

function AnalyzeIDiv_Impl(const I: TIDivInput): TIDivResult;
var
  R: TIDivResult;
  N, k: Integer;
  G: Double;
begin
  R := Default(TIDivResult);
  R.OK := False;
  N := Length(I.R);
  R.N := N;
  if (N < 1) or (N > ToolMaxRows) then
  begin
    R.Msg := Format('Kræver 1 til %d grene.', [ToolMaxRows]);
    Exit(R);
  end;
  G := 0;
  for k := 0 to N - 1 do
  begin
    if not Pos0(I.R[k]) then
    begin
      R.Msg := Format('R%d skal være > 0.', [k + 1]);
      Exit(R);
    end;
    G := G + 1 / I.R[k];
  end;
  R.Req := 1 / G;
  if I.UseVoltage then
  begin
    if not Fin(I.Vin) then
    begin
      R.Msg := 'Ugyldig V_in.';
      Exit(R);
    end;
    R.Vin := I.Vin;
    R.Iin := I.Vin / R.Req;
  end
  else
  begin
    if not Fin(I.Iin) then
    begin
      R.Msg := 'Ugyldig I_in.';
      Exit(R);
    end;
    R.Iin := I.Iin;
    R.Vin := I.Iin * R.Req;
  end;
  SetLength(R.I, N);
  SetLength(R.Share, N);
  SetLength(R.P, N);
  R.PTot := 0;
  for k := 0 to N - 1 do
  begin
    R.I[k] := R.Vin / I.R[k];
    R.Share[k] := R.Req / I.R[k] * 100;
    R.P[k] := Sqr(R.I[k]) * I.R[k];
    R.PTot := R.PTot + R.P[k];
  end;
  R.OK := True;
  Result := R;
end;

{ ========================================================== 6. RC-attenuator }

function AnalyzeRCAtt_Impl(const I: TRCAttInput): TRCAttResult;
const
  NPts = 241;
var
  R: TRCAttResult;
  N, k, j: Integer;
  CPar, RSum, InvC, InvCSum, Tau, f0, w, fl, fh: Double;
  H: complex;
  CSet: TDoubleDynArray;

  function Resp(const Cs: TDoubleDynArray; const wv: Double): complex;
  var
    q: Integer;
    Zq, Zs: complex;
  begin
    Zs := cinit(0, 0);
    Zq := cinit(0, 0);
    for q := 0 to N - 1 do
    begin
      Zq := I.R[q] / cinit(1, wv * I.R[q] * Cs[q]);
      Zs := Zs + Zq;
    end;
    Result := Zq / Zs;          { sidste sektion = udgang }
  end;

begin
  R := Default(TRCAttResult);
  R.OK := False;
  R.RatioDC := NaN; R.RatioHF := NaN; R.MismatchDB := NaN;
  N := Length(I.R);
  R.N := N;
  if (N < 2) or (N > ToolMaxRows) then
  begin
    R.Msg := Format('Kræver 2 til %d sektioner.', [ToolMaxRows]);
    Exit(R);
  end;
  for k := 0 to N - 1 do
    if not Pos0(I.R[k]) then
    begin
      R.Msg := Format('R%d skal være > 0.', [k + 1]);
      Exit(R);
    end;
  if not (Fin(I.CIn) and (I.CIn >= 0)) or not (Fin(I.TauUser) and (I.TauUser >= 0)) or
    not (Fin(I.TrimPct) and (I.TrimPct >= 0) and (I.TrimPct < 95)) then
  begin
    R.Msg := 'C_in >= 0, τ >= 0 og trim-afvigelse 0..95 % kræves.';
    Exit(R);
  end;
  SetLength(R.CTotReq, N); SetLength(R.CAdd, N); SetLength(R.CAddE, N);
  SetLength(R.CTotAct, N); SetLength(R.TapDC, N); SetLength(R.TapHF, N);
  { mindste τ: hver sektion skal mindst have sin parasitkapacitet }
  Tau := 0;
  for k := 0 to N - 1 do
  begin
    CPar := 0;
    if (k < Length(I.CStray)) and Fin(I.CStray[k]) and (I.CStray[k] > 0) then CPar := I.CStray[k];
    if k = N - 1 then CPar := CPar + I.CIn;
    Tau := Max(Tau, I.R[k] * CPar);
  end;
  if I.TauUser > 0 then
  begin
    if I.TauUser < Tau * (1 - 1e-9) then
    begin
      R.Msg := Format('τ skal være mindst %s s (parasitkapaciteterne bestemmer mindste τ).',
        [FloatToStrF(Tau, ffGeneral, 4, 0)]);
      Exit(R);
    end;
    Tau := I.TauUser;
  end;
  if Tau <= 0 then
  begin
    R.Msg := 'Angiv τ eller mindst én parasit-/indgangskapacitet.';
    Exit(R);
  end;
  R.Tau := Tau;
  for k := 0 to N - 1 do
  begin
    CPar := 0;
    if (k < Length(I.CStray)) and Fin(I.CStray[k]) and (I.CStray[k] > 0) then CPar := I.CStray[k];
    if k = N - 1 then CPar := CPar + I.CIn;
    R.CTotReq[k] := Tau / I.R[k];
    R.CAdd[k] := Max(0, R.CTotReq[k] - CPar);
    if R.CAdd[k] > 1e-3 * R.CTotReq[k] then R.CAddE[k] := ERound(R.CAdd[k], I.Series)
    else R.CAddE[k] := 0;
    R.CTotAct[k] := R.CAddE[k] + CPar;
  end;
  { forhold ved hver knude (spænding over sektion k+1..n relativt til Vin) }
  RSum := 0; InvCSum := 0;
  for k := 0 to N - 1 do
  begin
    RSum := RSum + I.R[k];
    if R.CTotAct[k] > 0 then InvCSum := InvCSum + 1 / R.CTotAct[k]
    else InvCSum := Infinity;
  end;
  fl := 0; InvC := 0;
  for k := 0 to N - 1 do
  begin
    fl := fl + I.R[k];
    R.TapDC[k] := 1 - fl / RSum;
    if Fin(InvCSum) then
    begin
      InvC := InvC + 1 / R.CTotAct[k];
      R.TapHF[k] := 1 - InvC / InvCSum;
    end
    else
      R.TapHF[k] := NaN;
  end;
  R.RatioDC := I.R[N - 1] / RSum;
  if Fin(InvCSum) then R.RatioHF := (1 / R.CTotAct[N - 1]) / InvCSum
  else R.RatioHF := NaN;
  if Fin(R.RatioHF) and (R.RatioHF > 0) then R.MismatchDB := 20 * Log10(R.RatioHF / R.RatioDC);
  { frekvensplot }
  f0 := 1 / (2 * Pi * Tau);
  fl := f0 * 1e-3;
  fh := f0 * 1e3;
  SetLength(R.F, NPts); SetLength(R.MagAct, NPts); SetLength(R.MagUnder, NPts);
  SetLength(R.MagOver, NPts); SetLength(R.PhAct, NPts);
  SetLength(CSet, N);
  for j := 0 to NPts - 1 do
  begin
    R.F[j] := fl * Power(fh / fl, j / (NPts - 1));
    w := 2 * Pi * R.F[j];
    for k := 0 to N - 1 do CSet[k] := R.CTotAct[k];
    H := Resp(CSet, w);
    R.MagAct[j] := 20 * SafeLog10(cmod(H));
    R.PhAct[j] := carg(H) * 180 / Pi;
    CSet[0] := R.CTotAct[0] * (1 - I.TrimPct / 100);
    H := Resp(CSet, w);
    R.MagUnder[j] := 20 * SafeLog10(cmod(H));
    CSet[0] := R.CTotAct[0] * (1 + I.TrimPct / 100);
    H := Resp(CSet, w);
    R.MagOver[j] := 20 * SafeLog10(cmod(H));
  end;
  R.OK := True;
  Result := R;
end;

{ ============================================================ 7. termik }

function DefaultTherm: TThermInput;
begin
  Result.Kind := tkLinear;
  Result.Vin := 12;
  Result.Vout := 5;
  Result.ILoad := 0.5;
  Result.IQ := 5e-3;
  Result.IRms := 10;
  Result.RDS25 := 10e-3;
  Result.AlphaPct := 0.5;
  Result.PDirect := 2;
  Result.TA := 50;
  Result.RJC := 3;
  Result.RCS := 0.5;
  Result.RSA := 10;
  Result.RJA := 50;
  Result.TJMax := 125;
end;

function AnalyzeTherm_Impl(const I: TThermInput): TThermResult;
var
  R: TThermResult;
  RthHS, a, k2, den: Double;

  { lukket løsning for P(T_J) = P0·(1 + α(T_J - 25)): T_J = T_A + P·Rth }
  procedure SolveTJ(const Rth: Double; out TJv, Pv: Double; out Run: Boolean);
  begin
    Run := False;
    if I.Kind = tkMOSFET then
    begin
      k2 := Sqr(I.IRms) * I.RDS25;
      den := 1 - k2 * a * Rth;
      if den <= 1e-12 then
      begin
        Run := True;
        TJv := Infinity;
        Pv := Infinity;
        Exit;
      end;
      TJv := (I.TA + k2 * (1 - 25 * a) * Rth) / den;
      Pv := k2 * (1 + a * (TJv - 25));
    end
    else
    begin
      Pv := R.P;
      TJv := I.TA + Pv * Rth;
    end;
  end;

begin
  R := Default(TThermResult);
  R.OK := False;
  R.Eff := NaN; R.RDSHot := NaN;
  if not (Fin(I.TA) and Fin(I.TJMax) and (I.TJMax > I.TA) and Fin(I.RJC) and (I.RJC >= 0) and
    Fin(I.RCS) and (I.RCS >= 0) and Fin(I.RSA) and (I.RSA >= 0) and Pos0(I.RJA)) then
  begin
    R.Msg := 'Kræver T_J,max > T_A, R_θJC, R_θCS, R_θSA >= 0 og R_θJA > 0.';
    Exit(R);
  end;
  a := 0;
  case I.Kind of
    tkLinear:
      begin
        if not (Fin(I.Vin) and Fin(I.Vout) and Fin(I.ILoad) and Fin(I.IQ) and (I.Vin > I.Vout) and
          (I.Vout >= 0) and (I.ILoad >= 0) and (I.IQ >= 0)) then
        begin
          R.Msg := 'Lineær regulator: kræver V_in > V_out >= 0 og I_last, I_Q >= 0.';
          Exit(R);
        end;
        R.P := (I.Vin - I.Vout) * I.ILoad + I.Vin * I.IQ;
        if I.ILoad + I.IQ > 0 then R.Eff := I.Vout * I.ILoad / (I.Vin * (I.ILoad + I.IQ));
      end;
    tkMOSFET:
      begin
        if not (Fin(I.IRms) and (I.IRms >= 0) and Pos0(I.RDS25) and Fin(I.AlphaPct) and
          (I.AlphaPct >= 0) and (I.AlphaPct <= 5)) then
        begin
          R.Msg := 'MOSFET: kræver I_rms >= 0, R_DS(on) > 0 og α 0..5 %/°C.';
          Exit(R);
        end;
        a := I.AlphaPct / 100;
        R.P := Sqr(I.IRms) * I.RDS25;
      end;
    tkDirect:
      begin
        if not (Fin(I.PDirect) and (I.PDirect >= 0)) then
        begin
          R.Msg := 'Effekten skal være >= 0.';
          Exit(R);
        end;
        R.P := I.PDirect;
      end;
  end;
  RthHS := I.RJC + I.RCS + I.RSA;
  SolveTJ(I.RJA, R.TJNoHS, R.PNoHS, R.RunawayNoHS);
  SolveTJ(RthHS, R.TJ, R.P, R.Runaway);
  { effekt der giver præcis T_J,max }
  if I.Kind = tkMOSFET then
  begin
    R.PAtTJMax := Sqr(I.IRms) * I.RDS25 * (1 + a * (I.TJMax - 25));
    if Fin(R.TJ) then R.RDSHot := I.RDS25 * (1 + a * (R.TJ - 25));
  end
  else
    R.PAtTJMax := R.P;
  R.PMaxNoHS := (I.TJMax - I.TA) / I.RJA;
  if R.PAtTJMax > 0 then
    R.RSAMax := (I.TJMax - I.TA) / R.PAtTJMax - I.RJC - I.RCS
  else
    R.RSAMax := Infinity;
  R.OK := True;
  Result := R;
end;

{ =========================================================== 8. batteri }

function AnalyzeBattQ_Impl(const I: TBattQInput): TBattQResult;
var
  R: TBattQResult;
begin
  R := Default(TBattQResult);
  R.OK := False;
  if not (Pos0(I.CmAh) and Fin(I.Derate) and (I.Derate > 0) and (I.Derate <= 1) and
    Fin(I.IAct) and (I.IAct >= 0) and Fin(I.TAct) and (I.TAct >= 0) and Fin(I.ISleep) and
    (I.ISleep >= 0) and Fin(I.TSleep) and (I.TSleep >= 0) and (I.TAct + I.TSleep > 0)) then
  begin
    R.Msg := 'Kræver kapacitet > 0, derating 0..1, strømme og tider >= 0 og t_aktiv + t_sleep > 0.';
    Exit(R);
  end;
  R.Duty := I.TAct / (I.TAct + I.TSleep);
  R.IAvg := (I.IAct * I.TAct + I.ISleep * I.TSleep) / (I.TAct + I.TSleep);
  R.QCycle := I.IAct * I.TAct + I.ISleep * I.TSleep;
  if R.IAvg > 0 then R.LifeH := I.CmAh * 1e-3 * I.Derate / R.IAvg
  else R.LifeH := Infinity;
  R.LifeD := R.LifeH / 24;
  R.LifeY := R.LifeH / 8766;
  R.OK := True;
  Result := R;
end;

{ ========================================================= 9. RC og 555 }

function AnalyzeRCTime_Impl(const I: TRCTimeInput): TRCTimeResult;
const
  NPts = 301;
var
  R: TRCTimeResult;
  k: Integer;
  TEnd: Double;
begin
  R := Default(TRCTimeResult);
  R.OK := False;
  R.TCharge := NaN; R.TDischarge := NaN; R.TH := NaN; R.TL := NaN; R.FOsc := NaN; R.Duty := NaN;
  if not (Pos0(I.R) and Pos0(I.C) and Pos0(I.VCC) and Fin(I.V0) and Fin(I.VTh)) then
  begin
    R.Msg := 'Kræver R, C og V_CC > 0.';
    Exit(R);
  end;
  R.Tau := I.R * I.C;
  if not Pos0(R.Tau) then
  begin
    R.Msg := 'τ = R·C ligger uden for det regnbare område.';
    Exit(R);
  end;
  if (I.V0 < I.VTh) and (I.VTh < I.VCC) then
    R.TCharge := R.Tau * Ln((I.VCC - I.V0) / (I.VCC - I.VTh));
  if (I.VTh > 0) and (I.VTh < I.VCC) then
    R.TDischarge := R.Tau * Ln(I.VCC / I.VTh);
  R.SchmittOK := Fin(I.VTPlus) and Fin(I.VTMinus) and (I.VTMinus > 0) and
    (I.VTPlus > I.VTMinus) and (I.VTPlus < I.VCC);
  if R.SchmittOK then
  begin
    R.TH := R.Tau * Ln((I.VCC - I.VTMinus) / (I.VCC - I.VTPlus));
    R.TL := R.Tau * Ln(I.VTPlus / I.VTMinus);
    R.FOsc := 1 / (R.TH + R.TL);
    R.Duty := R.TH / (R.TH + R.TL) * 100;
  end;
  TEnd := 5 * R.Tau;
  if Fin(R.TCharge) then TEnd := Max(TEnd, 1.2 * R.TCharge);
  SetLength(R.T, NPts);
  SetLength(R.VC, NPts);
  for k := 0 to NPts - 1 do
  begin
    R.T[k] := TEnd * k / (NPts - 1);
    R.VC[k] := I.VCC + (I.V0 - I.VCC) * SafeExp(-R.T[k] / R.Tau);
  end;
  R.OK := True;
  Result := R;
end;

function Analyze555Q_Impl(const I: T555QInput): T555QResult;
const
  PerSeg = 60;
var
  R: T555QResult;
  T, TH0, TL0, Ln2, Ln3, tt, v, tauC, tauD, t0: Double;
  k, Cyc, Cnt: Integer;

  procedure Add(const tx, vc, vo: Double);
  begin
    if Cnt >= Length(R.T) then
    begin
      SetLength(R.T, Cnt + 256);
      SetLength(R.VC, Cnt + 256);
      SetLength(R.VOut, Cnt + 256);
    end;
    R.T[Cnt] := tx;
    R.VC[Cnt] := vc;
    R.VOut[Cnt] := vo;
    Inc(Cnt);
  end;

begin
  R := Default(T555QResult);
  R.OK := False;
  R.RAIdeal := NaN; R.RBIdeal := NaN; R.RA := NaN; R.RB := NaN; R.F := NaN; R.DutyPct := NaN;
  R.TH := NaN; R.TL := NaN; R.TPulse := NaN; R.TFirst := NaN;
  Ln2 := Ln(2);
  Ln3 := Ln(3);
  if not (Pos0(I.C) and Pos0(I.VCC)) then
  begin
    R.Msg := 'Kræver C og V_CC > 0.';
    Exit(R);
  end;
  Cnt := 0;
  if I.Mode = m5Astable then
  begin
    if not (Pos0(I.F) and Fin(I.DutyPct) and (I.DutyPct > 50) and (I.DutyPct < 100)) then
    begin
      R.Msg := 'Astabil: kræver f > 0 og duty cycle mellem 50 og 100 % (under 50 % kræver en ' +
        'diode over R_B; se Modul 9).';
      Exit(R);
    end;
    T := 1 / I.F;
    TH0 := I.DutyPct / 100 * T;
    TL0 := T - TH0;
    R.RBIdeal := TL0 / (Ln2 * I.C);
    R.RAIdeal := TH0 / (Ln2 * I.C) - R.RBIdeal;
    R.RA := ERound(R.RAIdeal, I.Series);
    R.RB := ERound(R.RBIdeal, I.Series);
    if not (Pos0(R.RA) and Pos0(R.RB)) then
    begin
      R.Msg := 'Modstandene ligger uden for det regnbare område.';
      Exit(R);
    end;
    R.TH := Ln2 * (R.RA + R.RB) * I.C;
    R.TL := Ln2 * R.RB * I.C;
    R.F := 1 / (R.TH + R.TL);
    R.DutyPct := R.TH / (R.TH + R.TL) * 100;
    R.TFirst := Ln3 * (R.RA + R.RB) * I.C;
    tauC := (R.RA + R.RB) * I.C;
    tauD := R.RB * I.C;
    { første opladning fra 0 V til 2/3 V_CC, derefter 3 perioder }
    for k := 0 to PerSeg do
    begin
      tt := R.TFirst * k / PerSeg;
      Add(tt, I.VCC * (1 - SafeExp(-tt / tauC)), I.VCC);
    end;
    t0 := R.TFirst;
    for Cyc := 1 to 3 do
    begin
      for k := 1 to PerSeg do
      begin
        tt := R.TL * k / PerSeg;
        v := 2 / 3 * I.VCC * SafeExp(-tt / tauD);
        Add(t0 + tt, v, 0);
      end;
      t0 := t0 + R.TL;
      for k := 1 to PerSeg do
      begin
        tt := R.TH * k / PerSeg;
        v := I.VCC - 2 / 3 * I.VCC * SafeExp(-tt / tauC);
        Add(t0 + tt, v, I.VCC);
      end;
      t0 := t0 + R.TH;
    end;
  end
  else
  begin
    if not Pos0(I.TPulse) then
    begin
      R.Msg := 'Monostabil: kræver pulsvarighed > 0.';
      Exit(R);
    end;
    R.RAIdeal := I.TPulse / (Ln3 * I.C);
    R.RA := ERound(R.RAIdeal, I.Series);
    if not Pos0(R.RA) then
    begin
      R.Msg := 'Modstanden ligger uden for det regnbare område.';
      Exit(R);
    end;
    R.TPulse := Ln3 * R.RA * I.C;
    tauC := R.RA * I.C;
    Add(0, 0, 0);
    Add(0.1 * R.TPulse, 0, 0);
    for k := 0 to PerSeg * 2 do
    begin
      tt := R.TPulse * k / (PerSeg * 2);
      Add(0.1 * R.TPulse + tt, I.VCC * (1 - SafeExp(-tt / tauC)), I.VCC);
    end;
    Add(1.1 * R.TPulse, 0, 0);
    Add(1.6 * R.TPulse, 0, 0);
  end;
  SetLength(R.T, Cnt);
  SetLength(R.VC, Cnt);
  SetLength(R.VOut, Cnt);
  R.OK := True;
  Result := R;
end;

{ ============================================================ 10. kabel }

function DefaultCable: TCableInput;
begin
  Result.Material := cmCopper;
  Result.System := csDC;
  Result.TempC := 20;
  Result.Length := 10;
  Result.I := 5;
  Result.AreaM2 := 1.5e-6;
  Result.VSource := 24;
  Result.DVMax := 0.72;
end;

function AnalyzeCable_Impl(const I: TCableInput): TCableResult;
var
  R: TCableResult;
  Rho20, Alpha, Fac: Double;
  k: Integer;
begin
  R := Default(TCableResult);
  R.OK := False;
  R.AMin := NaN; R.AStd := NaN; R.AWGStd := AWGMin - 1; R.AWGEq := NaN;
  if not (Pos0(I.Length) and Fin(I.I) and (I.I >= 0) and Pos0(I.AreaM2) and Fin(I.TempC) and
    (I.TempC > -200) and (I.TempC < 400) and Pos0(I.VSource)) then
  begin
    R.Msg := 'Kræver længde > 0, I >= 0, tværsnit > 0, V_kilde > 0 og T mellem -200 og 400 °C.';
    Exit(R);
  end;
  if I.Material = cmCopper then
  begin
    Rho20 := RhoCu20; Alpha := AlphaCu;
  end
  else
  begin
    Rho20 := RhoAl20; Alpha := AlphaAl;
  end;
  R.Rho := Rho20 * (1 + Alpha * (I.TempC - 20));
  if R.Rho <= 0 then
  begin
    R.Msg := 'Temperaturen giver negativ resistivitet i den lineære model.';
    Exit(R);
  end;
  if I.System = csDC then Fac := 2 else Fac := Sqrt(3);
  R.RCond := R.Rho * I.Length / I.AreaM2;
  R.DV := Fac * I.I * R.RCond;
  R.DVPct := R.DV / I.VSource * 100;
  if I.System = csDC then R.PLoss := 2 * Sqr(I.I) * R.RCond
  else R.PLoss := 3 * Sqr(I.I) * R.RCond;
  R.VLoad := I.VSource - R.DV;
  R.AWGEq := AWGFromArea(I.AreaM2);
  if Pos0(I.DVMax) and (I.I > 0) then
  begin
    R.AMin := Fac * I.Length * I.I * R.Rho / I.DVMax;
    for k := 0 to High(StdAreasMM2) do
      if StdAreasMM2[k] * 1e-6 >= R.AMin * (1 - 1e-9) then
      begin
        R.AStd := StdAreasMM2[k] * 1e-6;
        Break;
      end;
    R.AWGStd := SmallestAWGForArea(R.AMin);
  end;
  R.OK := True;
  Result := R;
end;

{ ====================================================== 11. passive filtre }

function DefaultPF: TPFInput;
begin
  Result.Kind := pfRCLP;
  Result.FC := 1e3;
  Result.Q := 0.7071;
  Result.Fixed := 10e-9;
  Result.SeriesR := esE96;
  Result.SeriesC := esE12;
  Result.SeriesL := esE12;
end;

function PFResp(Kind: TPFKind; const Rv, Lv, Cv, w: Double): complex;
var
  den: complex;
begin
  case Kind of
    pfRCLP: Result := 1 / cinit(1, w * Rv * Cv);
    pfRCHP: Result := cinit(0, w * Rv * Cv) / cinit(1, w * Rv * Cv);
    pfRLLP: Result := Rv / cinit(Rv, w * Lv);
    pfRLHP: Result := cinit(0, w * Lv) / cinit(Rv, w * Lv);
    pfLCLP, pfLCHP:
      begin
        den := cinit(1 - w * w * Lv * Cv, w * Rv * Cv);
        if Kind = pfLCLP then Result := 1 / den
        else Result := cinit(-w * w * Lv * Cv, 0) / den;
      end;
  else
    Result := cinit(0, 0);
  end;
end;

{ -3 dB-frekvens for 2. ordens lavpas relativt til f0 }
function LC3dBRatio(const Q: Double): Double;
var
  a: Double;
begin
  a := 1 - 1 / (2 * Sqr(Q));
  Result := Sqrt(a + Sqrt(Sqr(a) + 1));
end;

function AnalyzePF_Impl(const I: TPFInput): TPFResult;
const
  NPts = 241;
var
  R: TPFResult;
  w0, fl, fh, w, x, Ph: Double;
  k: Integer;
  H: complex;
  Prev: Double;
begin
  R := Default(TPFResult);
  R.OK := False;
  R.RI := NaN; R.LI := NaN; R.CI := NaN; R.RE := NaN; R.LE := NaN; R.CE := NaN;
  R.F3Ideal := NaN; R.F3Act := NaN; R.F0Act := NaN; R.QAct := NaN; R.Zeta := NaN;
  R.PhAtF3 := NaN;
  if not (Pos0(I.FC) and Pos0(I.Fixed)) then
  begin
    R.Msg := 'Kræver f_c > 0 og den faste komponent > 0.';
    Exit(R);
  end;
  w0 := 2 * Pi * I.FC;
  case I.Kind of
    pfRCLP, pfRCHP:
      begin
        R.CI := I.Fixed;
        R.RI := 1 / (w0 * R.CI);
        R.CE := ERound(R.CI, I.SeriesC);
        R.RE := ERound(R.RI, I.SeriesR);
        R.F3Ideal := I.FC;
        R.F3Act := 1 / (2 * Pi * R.RE * R.CE);
      end;
    pfRLLP, pfRLHP:
      begin
        R.RI := I.Fixed;
        R.LI := R.RI / w0;
        R.RE := ERound(R.RI, I.SeriesR);
        R.LE := ERound(R.LI, I.SeriesL);
        R.F3Ideal := I.FC;
        R.F3Act := R.RE / (2 * Pi * R.LE);
      end;
    pfLCLP, pfLCHP:
      begin
        if not (Pos0(I.Q) and (I.Q <= 1000)) then
        begin
          R.Msg := 'LC: kræver 0 < Q <= 1000.';
          Exit(R);
        end;
        R.CI := I.Fixed;
        R.LI := 1 / (Sqr(w0) * R.CI);
        R.RI := Sqrt(R.LI / R.CI) / I.Q;
        R.CE := ERound(R.CI, I.SeriesC);
        R.LE := ERound(R.LI, I.SeriesL);
        R.RE := ERound(R.RI, I.SeriesR);
        R.F0Act := 1 / (2 * Pi * Sqrt(R.LE * R.CE));
        R.QAct := Sqrt(R.LE / R.CE) / R.RE;
        R.Zeta := 1 / (2 * R.QAct);
        x := LC3dBRatio(I.Q);
        if I.Kind = pfLCLP then R.F3Ideal := I.FC * x else R.F3Ideal := I.FC / x;
        x := LC3dBRatio(R.QAct);
        if I.Kind = pfLCLP then R.F3Act := R.F0Act * x else R.F3Act := R.F0Act / x;
      end;
  end;
  if not (Pos0(R.F3Act) and Pos0(R.F3Ideal)) then
  begin
    R.Msg := 'Værdierne ligger uden for det regnbare område.';
    Exit(R);
  end;
  H := PFResp(I.Kind, R.RE, R.LE, R.CE, 2 * Pi * R.F3Act);
  R.PhAtF3 := carg(H) * 180 / Pi;
  fl := Min(R.F3Ideal, R.F3Act) * 1e-2;
  fh := Max(R.F3Ideal, R.F3Act) * 1e2;
  SetLength(R.F, NPts); SetLength(R.MagI, NPts); SetLength(R.PhI, NPts);
  SetLength(R.MagA, NPts); SetLength(R.PhA, NPts);
  for k := 0 to NPts - 1 do
  begin
    R.F[k] := fl * Power(fh / fl, k / (NPts - 1));
    w := 2 * Pi * R.F[k];
    H := PFResp(I.Kind, R.RI, R.LI, R.CI, w);
    R.MagI[k] := 20 * SafeLog10(cmod(H));
    R.PhI[k] := carg(H) * 180 / Pi;
    H := PFResp(I.Kind, R.RE, R.LE, R.CE, w);
    R.MagA[k] := 20 * SafeLog10(cmod(H));
    R.PhA[k] := carg(H) * 180 / Pi;
  end;
  { højpas 2. orden: fasen starter ved +180°; gør kurverne sammenhængende }
  for k := 1 to NPts - 1 do
  begin
    Prev := R.PhI[k - 1];
    Ph := R.PhI[k];
    while Ph - Prev > 180 do Ph := Ph - 360;
    while Ph - Prev < -180 do Ph := Ph + 360;
    R.PhI[k] := Ph;
    Prev := R.PhA[k - 1];
    Ph := R.PhA[k];
    while Ph - Prev > 180 do Ph := Ph - 360;
    while Ph - Prev < -180 do Ph := Ph + 360;
    R.PhA[k] := Ph;
  end;
  R.OK := True;
  Result := R;
end;


{ ===================================================== offentlige indgange }
{ Ekstreme indtastninger kan give overløb, når FPU-undtagelser er slået til
  (som på Windows uden maske). Hver beregning fanges her og meldes som
  ugyldig i stedet for at stoppe programmet. }

const
  RangeMsg = 'Indtastningerne ligger uden for det regnbare område.';

function ConvertPower(const Value: Double; U: TPowerUnit; const Z0: Double): TPowerConv;
begin
  try
    Result := ConvertPower_Impl(Value, U, Z0);
    ClearExceptions(True);   { udløs ventende x87-undtagelser inden for try }
  except
    on E: Exception do
      if (E is EMathError) or (E is EIntError) then
      begin
        ClearExceptions(False);
        Result := Default(TPowerConv);
        Result.OK := False;
        Result.Msg := RangeMsg;
      end
      else
        raise;
  end;
end;

function AnalyzeDB(const I: TDBInput): TDBResult;
begin
  try
    Result := AnalyzeDB_Impl(I);
    ClearExceptions(True);   { udløs ventende x87-undtagelser inden for try }
  except
    on E: Exception do
      if (E is EMathError) or (E is EIntError) then
      begin
        ClearExceptions(False);
        Result := Default(TDBResult);
        Result.OK := False;
        Result.Msg := RangeMsg;
      end
      else
        raise;
  end;
end;

function DesignPad(const I: TPadInput): TPadResult;
begin
  try
    Result := DesignPad_Impl(I);
    ClearExceptions(True);   { udløs ventende x87-undtagelser inden for try }
  except
    on E: Exception do
      if (E is EMathError) or (E is EIntError) then
      begin
        ClearExceptions(False);
        Result := Default(TPadResult);
        Result.OK := False;
        Result.Msg := RangeMsg;
      end
      else
        raise;
  end;
end;

function AnalyzeVDiv(const I: TVDivInput): TVDivResult;
begin
  try
    Result := AnalyzeVDiv_Impl(I);
    ClearExceptions(True);   { udløs ventende x87-undtagelser inden for try }
  except
    on E: Exception do
      if (E is EMathError) or (E is EIntError) then
      begin
        ClearExceptions(False);
        Result := Default(TVDivResult);
        Result.OK := False;
        Result.Msg := RangeMsg;
      end
      else
        raise;
  end;
end;

function AnalyzeIDiv(const I: TIDivInput): TIDivResult;
begin
  try
    Result := AnalyzeIDiv_Impl(I);
    ClearExceptions(True);   { udløs ventende x87-undtagelser inden for try }
  except
    on E: Exception do
      if (E is EMathError) or (E is EIntError) then
      begin
        ClearExceptions(False);
        Result := Default(TIDivResult);
        Result.OK := False;
        Result.Msg := RangeMsg;
      end
      else
        raise;
  end;
end;

function AnalyzeRCAtt(const I: TRCAttInput): TRCAttResult;
begin
  try
    Result := AnalyzeRCAtt_Impl(I);
    ClearExceptions(True);   { udløs ventende x87-undtagelser inden for try }
  except
    on E: Exception do
      if (E is EMathError) or (E is EIntError) then
      begin
        ClearExceptions(False);
        Result := Default(TRCAttResult);
        Result.OK := False;
        Result.Msg := RangeMsg;
      end
      else
        raise;
  end;
end;

function AnalyzeTherm(const I: TThermInput): TThermResult;
begin
  try
    Result := AnalyzeTherm_Impl(I);
    ClearExceptions(True);   { udløs ventende x87-undtagelser inden for try }
  except
    on E: Exception do
      if (E is EMathError) or (E is EIntError) then
      begin
        ClearExceptions(False);
        Result := Default(TThermResult);
        Result.OK := False;
        Result.Msg := RangeMsg;
      end
      else
        raise;
  end;
end;

function AnalyzeBattQ(const I: TBattQInput): TBattQResult;
begin
  try
    Result := AnalyzeBattQ_Impl(I);
    ClearExceptions(True);   { udløs ventende x87-undtagelser inden for try }
  except
    on E: Exception do
      if (E is EMathError) or (E is EIntError) then
      begin
        ClearExceptions(False);
        Result := Default(TBattQResult);
        Result.OK := False;
        Result.Msg := RangeMsg;
      end
      else
        raise;
  end;
end;

function AnalyzeRCTime(const I: TRCTimeInput): TRCTimeResult;
begin
  try
    Result := AnalyzeRCTime_Impl(I);
    ClearExceptions(True);   { udløs ventende x87-undtagelser inden for try }
  except
    on E: Exception do
      if (E is EMathError) or (E is EIntError) then
      begin
        ClearExceptions(False);
        Result := Default(TRCTimeResult);
        Result.OK := False;
        Result.Msg := RangeMsg;
      end
      else
        raise;
  end;
end;

function Analyze555Q(const I: T555QInput): T555QResult;
begin
  try
    Result := Analyze555Q_Impl(I);
    ClearExceptions(True);   { udløs ventende x87-undtagelser inden for try }
  except
    on E: Exception do
      if (E is EMathError) or (E is EIntError) then
      begin
        ClearExceptions(False);
        Result := Default(T555QResult);
        Result.OK := False;
        Result.Msg := RangeMsg;
      end
      else
        raise;
  end;
end;

function AnalyzeCable(const I: TCableInput): TCableResult;
begin
  try
    Result := AnalyzeCable_Impl(I);
    ClearExceptions(True);   { udløs ventende x87-undtagelser inden for try }
  except
    on E: Exception do
      if (E is EMathError) or (E is EIntError) then
      begin
        ClearExceptions(False);
        Result := Default(TCableResult);
        Result.OK := False;
        Result.Msg := RangeMsg;
      end
      else
        raise;
  end;
end;

function AnalyzePF(const I: TPFInput): TPFResult;
begin
  try
    Result := AnalyzePF_Impl(I);
    ClearExceptions(True);   { udløs ventende x87-undtagelser inden for try }
  except
    on E: Exception do
      if (E is EMathError) or (E is EIntError) then
      begin
        ClearExceptions(False);
        Result := Default(TPFResult);
        Result.OK := False;
        Result.Msg := RangeMsg;
      end
      else
        raise;
  end;
end;

function OptimizeDivider(const Ratio, RTot: Double; S: TESeries; MaxResults: Integer): TDivPairArray;
begin
  try
    Result := OptimizeDivider_Impl(Ratio, RTot, S, MaxResults);
    ClearExceptions(True);   { udløs ventende x87-undtagelser inden for try }
  except
    on E: Exception do
      if (E is EMathError) or (E is EIntError) then
      begin
        ClearExceptions(False);
        Result := nil;
      end
      else raise;
  end;
end;


function WyeToDelta(const Z1, Z2, Z3: complex; out ZA, ZB, ZC: complex): Boolean;
begin
  try
    Result := WyeToDelta_Impl(Z1, Z2, Z3, ZA, ZB, ZC);
    ClearExceptions(True);   { udløs ventende x87-undtagelser inden for try }
    if Result then
      Result := not (IsNan(ZA.re + ZA.im + ZB.re + ZB.im + ZC.re + ZC.im));
  except
    on E: Exception do
      if E is EMathError then
      begin
        ClearExceptions(False);
        ZA := cinit(0, 0); ZB := cinit(0, 0); ZC := cinit(0, 0);
        Result := False;
      end
      else
        raise;
  end;
end;


function DeltaToWye(const ZA, ZB, ZC: complex; out Z1, Z2, Z3: complex): Boolean;
begin
  try
    Result := DeltaToWye_Impl(ZA, ZB, ZC, Z1, Z2, Z3);
    ClearExceptions(True);   { udløs ventende x87-undtagelser inden for try }
    if Result then
      Result := not (IsNan(Z1.re + Z1.im + Z2.re + Z2.im + Z3.re + Z3.im));
  except
    on E: Exception do
      if E is EMathError then
      begin
        ClearExceptions(False);
        Z1 := cinit(0, 0); Z2 := cinit(0, 0); Z3 := cinit(0, 0);
        Result := False;
      end
      else
        raise;
  end;
end;


{ ====================================================== 12. Feedback-deler }
{ V_out = V_ref·(1 + R1/R2) + I_FB·R1.  Worst-case ved ekstremværdier:
    e_R = tol_R + TK·ΔT (hver modstand for sig, modsat retning i R1 og R2),
    V_max = V_ref,max·(1 + R1(1+e_R)/(R2(1-e_R))) + |I_FB|·R1(1+e_R)
    V_min = V_ref,min·(1 + R1(1-e_R)/(R2(1+e_R))) - |I_FB|·R1(1+e_R)
  Følsomheden af V_out for hver modstand er k = R1/(R1+R2) = 1 - V_ref/V_out,
  så RSS-spredningen er sqrt(t_ref² + 2(k·e_R)² + (I_FB·R1/V_out)²). }

function DefaultFB: TFBInput;
begin
  Result := Default(TFBInput);
  Result.Vout := 3.3;
  Result.Vref := 0.8;
  Result.VrefTolPct := 1.0;
  Result.Ifb := 50e-9;
  Result.LockR2 := False;
  Result.Idiv := 50e-6;
  Result.R2Lock := 10e3;
  Result.Series := esE96;
  Result.RTolPct := 1.0;
  Result.RTCppm := 100;
  Result.DeltaT := 60;
  Result.VoutTolReqPct := 5.0;
  Result.R1Own := 0;
  Result.R2Own := 0;
end;

function EvalFBPair(const I: TFBInput; const R1, R2: Double): TFBPair;
var
  eR, tv, R1hi, R1lo, R2hi, R2lo, k, ifbT, vr, r1c, r2c, v: Double;
  c: Integer;
begin
  Result := Default(TFBPair);
  Result.R1 := R1;
  Result.R2 := R2;
  eR := I.RTolPct / 100 + Abs(I.RTCppm) * 1e-6 * Abs(I.DeltaT);
  tv := I.VrefTolPct / 100;
  R1hi := R1 * (1 + eR); R1lo := R1 * (1 - eR);
  R2hi := R2 * (1 + eR); R2lo := R2 * (1 - eR);
  Result.VNom := I.Vref * (1 + R1 / R2);
  Result.ErrPct := (Result.VNom - I.Vout) / I.Vout * 100;
  { alle 16 hjørner (V_ref ±, R1 ±, R2 ±, I_FB ±) – eksakt ekstremværdi }
  Result.VMax := -Infinity;
  Result.VMin := Infinity;
  for c := 0 to 15 do
  begin
    if (c and 1) = 0 then vr := I.Vref * (1 - tv) else vr := I.Vref * (1 + tv);
    if (c and 2) = 0 then r1c := R1lo else r1c := R1hi;
    if (c and 4) = 0 then r2c := R2lo else r2c := R2hi;
    if (c and 8) = 0 then v := vr * (1 + r1c / r2c) - Abs(I.Ifb) * r1c
    else v := vr * (1 + r1c / r2c) + Abs(I.Ifb) * r1c;
    if v > Result.VMax then Result.VMax := v;
    if v < Result.VMin then Result.VMin := v;
  end;
  Result.WCPct := Max(Result.VMax - I.Vout, I.Vout - Result.VMin) / I.Vout * 100;
  k := R1 / (R1 + R2);
  ifbT := Abs(I.Ifb) * R1 / Result.VNom;
  Result.IfbErrPct := ifbT * 100;
  Result.RSSPct := Sqrt(Sqr(tv) + 2 * Sqr(k * eR) + Sqr(ifbT)) * 100;
  Result.IDivA := Result.VNom / (R1 + R2);
  Result.P1 := Sqr(Result.VNom - I.Vref) / R1;
  Result.P2 := Sqr(I.Vref) / R2;
  if I.VoutTolReqPct > 0 then
    Result.Meets := (Result.VMax <= I.Vout * (1 + I.VoutTolReqPct / 100)) and
      (Result.VMin >= I.Vout * (1 - I.VoutTolReqPct / 100))
  else
    Result.Meets := True;
end;

function AnalyzeFB(const I: TFBInput): TFBResult;
var
  Ratio, R2t, R1i, Budget: Double;
  P: TDivPairArray;
  k, j, n: Integer;
  Tmp: TFBPair;
  S: TESeries;
  Cand: array[0..2] of Double;

  procedure Add(const X: TFBPair);
  var
    q: Integer;
  begin
    for q := 0 to High(Result.Pairs) do
      if (Abs(Result.Pairs[q].R1 - X.R1) < 1e-9 * X.R1) and
        (Abs(Result.Pairs[q].R2 - X.R2) < 1e-9 * X.R2) and (Result.Pairs[q].Own = X.Own) then Exit;
    SetLength(Result.Pairs, Length(Result.Pairs) + 1);
    Result.Pairs[High(Result.Pairs)] := X;
  end;

begin
  Result := Default(TFBResult);
  Result.RTolMaxPct := NaN;
  if not (Pos0(I.Vref) and Pos0(I.Vout)) then
  begin
    Result.Msg := 'V_ref og V_out skal være > 0';
    Exit;
  end;
  if I.Vout <= I.Vref * 1.0001 then
  begin
    Result.Msg := 'V_out skal være større end V_ref (ellers bruges ingen deler)';
    Exit;
  end;
  if not (Fin(I.VrefTolPct) and Fin(I.RTolPct) and Fin(I.RTCppm) and Fin(I.DeltaT) and
    Fin(I.Ifb) and (I.VrefTolPct >= 0) and (I.RTolPct >= 0) and (I.RTolPct < 50)) then
  begin
    Result.Msg := 'Ugyldige tolerancer';
    Exit;
  end;
  if I.LockR2 then
  begin
    if not Pos0(I.R2Lock) then
    begin
      Result.Msg := 'Låst R2 skal være > 0';
      Exit;
    end;
    R2t := I.R2Lock;
  end
  else
  begin
    if not Pos0(I.Idiv) then
    begin
      Result.Msg := 'Deler-strømmen skal være > 0';
      Exit;
    end;
    R2t := I.Vref / I.Idiv;
  end;
  Result.OK := True;
  Result.Gain := I.Vout / I.Vref;
  Result.Sens := 1 - I.Vref / I.Vout;
  Result.ERPct := I.RTolPct + Abs(I.RTCppm) * 1e-4 * Abs(I.DeltaT);
  Ratio := I.Vref / I.Vout;
  S := I.Series;
  if S = esExact then S := esE192;
  if I.LockR2 then
  begin
    R1i := R2t * (I.Vout / I.Vref - 1);
    Cand[0] := ENearest(R1i, S);
    Cand[1] := ENextUp(R1i, S);
    Cand[2] := ENextDown(R1i, S);
    for k := 0 to 2 do
      if Pos0(Cand[k]) then Add(EvalFBPair(I, Cand[k], R2t));
  end
  else
  begin
    P := OptimizeDivider(Ratio, R2t / Ratio, S, 8);
    for k := 0 to High(P) do Add(EvalFBPair(I, P[k].R1, P[k].R2));
  end;
  { sortér efter worst-case afvigelse }
  n := Length(Result.Pairs);
  for k := 1 to n - 1 do
  begin
    Tmp := Result.Pairs[k];
    j := k - 1;
    while (j >= 0) and (Result.Pairs[j].WCPct > Tmp.WCPct) do
    begin
      Result.Pairs[j + 1] := Result.Pairs[j];
      Dec(j);
    end;
    Result.Pairs[j + 1] := Tmp;
  end;
  if Pos0(I.R1Own) and Pos0(I.R2Own) then
  begin
    SetLength(Result.Pairs, Length(Result.Pairs) + 1);
    Result.Pairs[High(Result.Pairs)] := EvalFBPair(I, I.R1Own, I.R2Own);
    Result.Pairs[High(Result.Pairs)].Own := True;
  end;
  { største R-tolerance (lineariseret worst-case) for krævet V_out-tolerance:
    krav >= |E-fejl| + t_ref + I_FB-led + 2·k·e_R }
  if (I.VoutTolReqPct > 0) and (Length(Result.Pairs) > 0) and not Result.Pairs[0].Own then
  begin
    Budget := I.VoutTolReqPct - Abs(Result.Pairs[0].ErrPct) - I.VrefTolPct - Result.Pairs[0].IfbErrPct;
    if Budget > 0 then
      Result.RTolMaxPct := Budget / (2 * Result.Sens) - Abs(I.RTCppm) * 1e-4 * Abs(I.DeltaT)
    else
      Result.RTolMaxPct := NaN;
    if not IsNan(Result.RTolMaxPct) and (Result.RTolMaxPct <= 0) then
      Result.RTolMaxPct := NaN;
  end;
end;

{ ------------------------------------------------- worst-case: spændingsdeler }

function VDivWorstCase(const I: TVDivInput; Node: Integer; const S: TWCSettings;
  out Vars: TWCVarArray): TWCResult;
var
  N, k: Integer;

  { X = (V_in, R1..Rn, de belastede R_L i rækkefølge) }
  function FV(const X: TDoubleDynArray; TempC: Double): Double;
  var
    J: TVDivInput;
    RR: TVDivResult;
    q, p: Integer;
  begin
    J.Vin := X[0];
    SetLength(J.R, N);
    SetLength(J.RL, Length(I.RL));
    for q := 0 to N - 1 do J.R[q] := X[1 + q];
    p := 1 + N;
    for q := 0 to High(I.RL) do
      if I.RL[q] > 0 then
      begin
        J.RL[q] := X[p];
        Inc(p);
      end
      else
        J.RL[q] := 0;
    RR := AnalyzeVDiv(J);
    if RR.OK then Result := RR.V[Node] else Result := NaN;
  end;

begin
  Vars := nil;
  Result := Default(TWCResult);
  N := Length(I.R);
  if (Node < 1) or (Node >= N) or (Length(I.RL) > N) then
  begin
    Result.Msg := 'Ugyldig knude.';
    Exit;
  end;
  WCAdd(Vars, WCSupply('V_in', I.Vin, S));
  for k := 0 to N - 1 do WCAdd(Vars, WCRes(Format('R%d', [k + 1]), I.R[k], S));
  for k := 0 to High(I.RL) do
    if I.RL[k] > 0 then WCAdd(Vars, WCRes(Format('R_L%d', [k + 1]), I.RL[k], S));
  Result := WCAnalyze(Vars, S, @FV);
end;

{ ------------------------------------------- worst-case: øvrige værktøjer }

function IDivWorstCase(const I: TIDivInput; Branch: Integer; const S: TWCSettings;
  out Vars: TWCVarArray): TWCResult;
var
  N, k: Integer;

  function F(const X: TDoubleDynArray; TempC: Double): Double;
  var
    q: Integer;
    G: Double;
  begin
    if I.UseVoltage then Exit(X[0] / X[1 + Branch]);
    G := 0;
    for q := 0 to N - 1 do G := G + 1 / X[1 + q];
    Result := X[0] * (1 / X[1 + Branch]) / G;
  end;

begin
  Vars := nil;
  Result := Default(TWCResult);
  N := Length(I.R);
  if (Branch < 0) or (Branch >= N) then
  begin
    Result.Msg := 'Ugyldig gren.';
    Exit;
  end;
  if I.UseVoltage then WCAdd(Vars, WCSupply('V_in', I.Vin, S))
  else WCAdd(Vars, WCVar('I_in', I.Iin, 0, 0));
  for k := 0 to N - 1 do WCAdd(Vars, WCRes(Format('R%d', [k + 1]), I.R[k], S));
  Result := WCAnalyze(Vars, S, @F);
end;

function RCAttWorstCase(const I: TRCAttInput; const R: TRCAttResult; const S: TWCSettings;
  out Vars: TWCVarArray): TWCResult;
var
  N, k: Integer;
  CPar: TDoubleDynArray;
  CIdx: array of Integer;

  { X = (R1..Rn, de tilføjede C'er i rækkefølge) }
  function F(const X: TDoubleDynArray; TempC: Double): Double;
  var
    q: Integer;
    RSum, InvC, C, DC, HF: Double;
  begin
    RSum := 0;
    InvC := 0;
    for q := 0 to N - 1 do
    begin
      RSum := RSum + X[q];
      C := CPar[q];
      if CIdx[q] >= 0 then C := C + X[CIdx[q]];
      if C <= 0 then Exit(NaN);
      InvC := InvC + 1 / C;
    end;
    DC := X[N - 1] / RSum;
    C := CPar[N - 1];
    if CIdx[N - 1] >= 0 then C := C + X[CIdx[N - 1]];
    HF := (1 / C) / InvC;
    Result := 20 * Log10(HF / DC);
  end;

begin
  Vars := nil;
  Result := Default(TWCResult);
  N := Length(I.R);
  if not R.OK or (Length(R.CAddE) <> N) then
  begin
    Result.Msg := R.Msg;
    Exit;
  end;
  SetLength(CPar, N);
  SetLength(CIdx, N);
  for k := 0 to N - 1 do
  begin
    WCAdd(Vars, WCRes(Format('R%d', [k + 1]), I.R[k], S));
    CPar[k] := 0;
    if (k < Length(I.CStray)) and Fin(I.CStray[k]) and (I.CStray[k] > 0) then CPar[k] := I.CStray[k];
    if k = N - 1 then CPar[k] := CPar[k] + I.CIn;
  end;
  for k := 0 to N - 1 do
    if R.CAddE[k] > 0 then
    begin
      CIdx[k] := Length(Vars);
      WCAdd(Vars, WCCap(Format('C%d', [k + 1]), R.CAddE[k], S));
    end
    else
      CIdx[k] := -1;
  Result := WCAnalyze(Vars, S, @F);
end;

procedure RCTimeWorstCase(const I: TRCTimeInput; const S: TWCSettings; out Vars: TWCVarArray;
  out WCharge, WOsc: TWCResult);

  { X = (R, C, V_CC, V_th, V_T+, V_T-) }
  function FCharge(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    if not ((I.V0 < X[3]) and (X[3] < X[2])) then Exit(NaN);
    Result := X[0] * X[1] * Ln((X[2] - I.V0) / (X[2] - X[3]));
  end;

  function FOsc(const X: TDoubleDynArray; TempC: Double): Double;
  var
    TH, TL: Double;
  begin
    if not ((X[5] > 0) and (X[4] > X[5]) and (X[4] < X[2])) then Exit(NaN);
    TH := X[0] * X[1] * Ln((X[2] - X[5]) / (X[2] - X[4]));
    TL := X[0] * X[1] * Ln(X[4] / X[5]);
    Result := 1 / (TH + TL);
  end;

var
  RR: TRCTimeResult;
begin
  Vars := nil;
  WCharge := Default(TWCResult);
  WOsc := Default(TWCResult);
  RR := AnalyzeRCTime(I);
  if not RR.OK then Exit;
  WCAdd(Vars, WCRes('R', I.R, S));
  WCAdd(Vars, WCCap('C', I.C, S));
  WCAdd(Vars, WCSupply('V_CC', I.VCC, S));
  WCAdd(Vars, WCRef('V_th', I.VTh, S));
  if RR.SchmittOK then
  begin
    WCAdd(Vars, WCRef('V_T+', I.VTPlus, S));
    WCAdd(Vars, WCRef('V_T-', I.VTMinus, S));
  end
  else
  begin
    WCAdd(Vars, WCVar('V_T+', 0, 0, 0));
    WCAdd(Vars, WCVar('V_T-', 0, 0, 0));
  end;
  if Fin(RR.TCharge) then WCharge := WCAnalyze(Vars, S, @FCharge);
  if RR.SchmittOK then WOsc := WCAnalyze(Vars, S, @FOsc);
end;

procedure T555QWorstCase(const I: T555QInput; const R: T555QResult; const S: TWCSettings;
  out Vars: TWCVarArray; out WF, WD, WT: TWCResult);

  { X = (k_int, R_A, C [, R_B]); NE555 uden diode }
  function FF(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := 1 / (X[0] * Ln(2) * X[2] * (X[1] + 2 * X[3]));
  end;

  function FD(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := 100 * (X[1] + X[3]) / (X[1] + 2 * X[3]);
  end;

  function FT(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := X[0] * Ln(3) * X[1] * X[2];
  end;

begin
  Vars := nil;
  WF := Default(TWCResult);
  WD := Default(TWCResult);
  WT := Default(TWCResult);
  if not R.OK then Exit;
  if I.Mode = m5Astable then
    WCAdd(Vars, WCVar('555 intern', 1, 2.25, 150))
  else
    WCAdd(Vars, WCVar('555 intern', 1, 1.0, 50));
  WCAdd(Vars, WCRes('R_A', R.RA, S));
  WCAdd(Vars, WCCap('C', I.C, S));
  if I.Mode = m5Astable then
  begin
    WCAdd(Vars, WCRes('R_B', R.RB, S));
    WF := WCAnalyze(Vars, S, @FF);
    WD := WCAnalyze(Vars, S, @FD);
  end
  else
    WT := WCAnalyze(Vars, S, @FT);
end;

function PFWorstCase(const I: TPFInput; const R: TPFResult; const S: TWCSettings;
  out Vars: TWCVarArray): TWCResult;

  { X = (R, L, C) }
  function F(const X: TDoubleDynArray; TempC: Double): Double;
  var
    f0, Q, xr: Double;
  begin
    case I.Kind of
      pfRCLP, pfRCHP: Result := 1 / (2 * Pi * X[0] * X[2]);
      pfRLLP, pfRLHP: Result := X[0] / (2 * Pi * X[1]);
    else
      begin
        f0 := 1 / (2 * Pi * Sqrt(X[1] * X[2]));
        Q := Sqrt(X[1] / X[2]) / X[0];
        xr := LC3dBRatio(Q);
        if I.Kind = pfLCLP then Result := f0 * xr else Result := f0 / xr;
      end;
    end;
  end;

  function V(const N: string; Val: Double; Kind: Integer): TWCVar;
  begin
    if not Fin(Val) then Exit(WCVar(N, 1, 0, 0));
    case Kind of
      0: Result := WCRes(N, Val, S);
      1: Result := WCInd(N, Val, S);
    else
      Result := WCCap(N, Val, S);
    end;
  end;

begin
  Vars := nil;
  Result := Default(TWCResult);
  if not R.OK then Exit;
  WCAdd(Vars, V('R', R.RE, 0));
  WCAdd(Vars, V('L', R.LE, 1));
  WCAdd(Vars, V('C', R.CE, 2));
  Result := WCAnalyze(Vars, S, @F);
end;

function ThermWorstCase(const I: TThermInput; const S: TWCSettings;
  out Vars: TWCVarArray): TWCResult;

  function F(const X: TDoubleDynArray; TempC: Double): Double;
  var
    J: TThermInput;
    RR: TThermResult;
  begin
    J := I;
    J.TA := TempC;
    J.Vin := X[0];
    RR := AnalyzeTherm(J);
    if RR.OK and not RR.Runaway then Result := RR.TJ else Result := NaN;
  end;

begin
  Vars := nil;
  if I.Kind = tkLinear then WCAdd(Vars, WCSupply('V_in', I.Vin, S))
  else WCAdd(Vars, WCVar('V_in', I.Vin, 0, 0));
  Result := WCAnalyze(Vars, S, @F);
  if not Result.OK then Result.Msg := 'Termisk løbskhed eller ugyldigt arbejdspunkt i et hjørne.';
end;

function CableWorstCase(const I: TCableInput; const S: TWCSettings;
  out Vars: TWCVarArray): TWCResult;

  function F(const X: TDoubleDynArray; TempC: Double): Double;
  var
    J: TCableInput;
    RR: TCableResult;
  begin
    J := I;
    J.TempC := TempC;
    J.VSource := X[0];
    RR := AnalyzeCable(J);
    if RR.OK then Result := RR.VLoad else Result := NaN;
  end;

begin
  Vars := nil;
  WCAdd(Vars, WCSupply('V_kilde', I.VSource, S));
  Result := WCAnalyze(Vars, S, @F);
end;

end.
