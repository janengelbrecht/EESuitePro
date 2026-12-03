{ ============================================================================
  EE-Suite Pro  -  uEngine_Mod8_Sensors.pas
  Modul 8 motor: sensorer, målebroer og signalkonditionering.

  Wheatstone-bro / strain gauge
  -----------------------------
    Armene: R1 (øverst venstre), R2 (nederst venstre), R3 (øverst højre),
    R4 (nederst højre).  V_out = V_b·( R2/(R1+R2) - R4/(R3+R4) ).
    Kvartbro: R2 = aktiv gauge R0(1+GF·ε).  Halvbro (bøjning): R2 = +ε,
    R1 = -ε.  Fuldbro (bøjning): R2, R3 = +ε og R1, R4 = -ε.
    Lineær tilnærmelse: V_out ≈ V_exc·GF·ε·k/4 (k = antal aktive arme).
    Ledninger (modstand R_L pr. leder):
      kvartbro 2-leder: gauge-armen får 2·R_L
      kvartbro 3-leder: gauge-armen og nabo-armen får hver R_L (kompenserer)
      halvbro: hver aktiv arm får R_L
      fuldbro uden sense: 2·R_L i serie med broen (dæmper V_b)
      4-/6-leder med sense: excitationen måles ved broen (ingen V_b-dæmpning)
    Nul-trim: parallelmodstand over en arm, R_p = R0·(R0-ΔR)/ΔR.
    Shunt-kalibrering: R_cal = R0/(GF·ε_cal) - R0 (kvartbro, simuleret -ε).

  NTC
  ---
    β-model:          R(T) = R0·exp(β·(1/T - 1/T0))
    Steinhart-Hart:   1/T = A + B·ln R + C·(ln R)³
      invers (R fra T): x = (A - 1/T)/C, y = sqrt((B/(3C))³ + x²/4),
                        R = exp( (y - x/2)^(1/3) - (y + x/2)^(1/3) )
    A, B, C kan beregnes ud fra tre (T, R)-punkter (lineært 3x3-system).
    Linearisering: R_par = R_T0·(β - 2·T0)/(β + 2·T0), T0 = midten af
    området i kelvin (vendetangent for NTC||R_par i midtpunktet), en valgt
    temperatur eller en egen værdi (Etape 12).  R-linearitetsfejlen er
    afvigelsen af R_NTC||R_par fra en ret linje gennem endepunkterne, omregnet
    til °C (relevant ved strømexcitation).
    Deler: NTC (|| R_par) fra V_ref, R_serie til GND.  Auto-R_serie er den
    E96-værdi, der minimerer V_out's afvigelse fra en ret linje; uden R_par
    lander den tæt på samme formel (deleren lineariserer selv).
    Selvopvarmning: ΔT = P_NTC/δ.

  Pt100 / Pt1000 (IEC 60751, Callendar-Van Dusen)
  ------------------------------------------------
    T >= 0 °C: R = R0·(1 + A·T + B·T²)
    T <  0 °C: R = R0·(1 + A·T + B·T² + C·(T - 100)·T³)
    A = 3.9083e-3, B = -5.775e-7, C = -4.183e-12.
    T(R): lukket løsning for R >= R0, Newton-iteration for R < R0.
    Tolerance: AA ±(0.1+0.0017|t|), A ±(0.15+0.002|t|), B ±(0.3+0.005|t|),
               C ±(0.6+0.01|t|) °C.

  Termoelementer (NIST ITS-90, NIST SRD 60)
  ------------------------------------------
    E(t) = Σ c_i·t^i  [mV]   (type K over 0 °C: + a0·exp(a1·(t - a2)²))
    T(E) findes ved Newton-iteration på referencefunktionen, så begge
    retninger er konsistente (bedre end NIST's inverse polynomier, som har
    op til ±0,05 °C afvigelse).
    Koldloddested: V_målt = E(T_varm) - E(T_kold).

  4-20 mA strømsløjfe
  -------------------
    R_sløjfe,max = (V_s,min - V_tx,min)/I_max
    R_linje = 2·L·r;  R_shunt <= R_sløjfe,max - R_linje - R_øvrige
    P_tx = (V_s - I·R_total)·I,  P_shunt = I²·R_shunt

  Støj og lock-in
  ---------------
    e_n²(f) = (4·k·T·R + e_amp² + (i_amp·R)²)·(1 + f_c/f)
    Integreret fra f_L til f_H:  V² = e_w²·((f_H - f_L) + f_c·ln(f_H/f_L))
    Lock-in ENBW (RC-filtre i kaskade, tidskonstant τ):
      1. orden 1/(4τ), 2. orden 1/(8τ), 3. orden 3/(32τ), 4. orden 5/(64τ)
    Støj i lock-in = e_n(f_m)·sqrt(ENBW).
  ============================================================================ }
unit uEngine_Mod8_Sensors;

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}

interface

uses
  SysUtils, Math, Types, uCore_WorstCase;

const
  KBoltzmann = 1.380649e-23;
  T0Kelvin = 273.15;
  CVD_A = 3.9083e-3;
  CVD_B = -5.775e-7;
  CVD_C = -4.183e-12;

type
  { ---------------------------------------------------------------- bro }
  TBridgeConfig = (bcQuarter, bcHalf, bcFull);
  TBridgeWiring = (bw2Wire, bw3Wire, bwSense);

  TBridgeInput = record
    VExc: Double;
    R0: Double;
    GF: Double;
    StrainUE: Double;       { µε }
    Config: TBridgeConfig;
    Wiring: TBridgeWiring;
    RLead: Double;          { Ω pr. leder }
    OffsetMVV: Double;      { målt nul-ubalance [mV/V] }
    CalStrainUE: Double;    { ønsket simuleret tøjning ved shunt-kalibrering }
    StrainMaxUE: Double;    { kurveområde ±µε }
  end;

  TBridgeResult = record
    OK: Boolean;
    Msg: string;
    R1, R2, R3, R4: Double;     { armmodstande inkl. ledninger }
    VBridge: Double;            { spænding over broen }
    VOut, VLin: Double;         { eksakt og lineær uden ledningsfejl }
    VOutNoLead: Double;
    NonLinPct: Double;          { (eksakt - lineær)/lineær, uden ledninger }
    SensMVV: Double;            { mV/V pr. 1000 µε (lineær) }
    LeadGainErrPct: Double;     { følsomhedstab pga. ledninger }
    LeadOffsetUE: Double;       { tilsyneladende tøjning ved ε = 0 }
    TrimDeltaR: Double;
    TrimRp, TrimRpE: Double;    { parallel nul-trim, ideel og E96 }
    TrimArm: string;
    TrimResidualMVV: Double;
    RCal, RCalE: Double;
    Strain, VCurve, VLinCurve, ErrCurve: TDoubleDynArray;
  end;

  { ---------------------------------------------------------------- NTC }
  TNTCModel = (nmBeta, nmSHCoef, nmSH3Point);

  { R_par: formel ved midttemperatur, formel ved valgt T0 eller egen værdi }
  TNTCParSource = (psMid, psT0, psOwn);

  TNTCInput = record
    Model: TNTCModel;
    R0, T0C, Beta: Double;
    A, B, C: Double;
    PT1, PR1, PT2, PR2, PT3, PR3: Double;   { tre kalibreringspunkter }
    TMinC, TMaxC: Double;
    TEvalC: Double;
    REval: Double;
    VRef: Double;
    RSeries: Double;      { 0 = automatisk (= R ved midttemperatur) }
    UsePar: Boolean;
    ParSource: TNTCParSource;
    ParT0C: Double;       { vendepunkt for R_par-formlen ved psT0 [°C] }
    ParOwn: Double;       { egen R_par ved psOwn [Ω] }
    Delta: Double;        { dissipationskonstant [W/K] }
    ADCBits: Integer;
    LUTPoints: Integer;
    NTCTolPct: Double;    { R-tolerance ved T0 [%] }
    BetaTolPct: Double;   { β-tolerance [%] }
  end;

  { worst-case for den målte temperatur }
  TNTCWorstCase = record
    OK: Boolean;
    Msg: string;
    Vars: TWCVarArray;
    AtEval: TWCResult;          { fejl [°C] ved T_eval (nominel = 0) }
    ErrMax: Double;             { største |fejl| i T_min..T_max [°C] }
    ErrMaxAt: Double;           { temperaturen hvor den optræder }
    T, ErrLo, ErrHi: TDoubleDynArray;   { fejlbånd over området }
  end;

  TNTCResult = record
    OK: Boolean;
    Msg: string;
    A, B, C: Double;      { anvendte S-H-koefficienter (også for β: tilnærmet) }
    BetaEff: Double;
    RAtT, TAtR: Double;   { °C }
    RAtTBeta, RAtTSH: Double;
    TMidK: Double;
    RPar, RParE: Double;
    RParTK: Double;       { temperatur [K] som formlen er brugt ved (NaN ved egen værdi) }
    RLinErrNone: Double;  { R-linearitetsfejl for NTC alene [°C] }
    RLinErrPar: Double;   { R-linearitetsfejl for NTC || R_par (E96/egen) [°C] }
    RParUsed: Double;     { R_par brugt i deleren (0 = ingen) }
    RSer: Double;
    LinErrMaxC: Double;   { største afvigelse fra ret linje, °C }
    SelfHeatC, PNTC: Double;
    VOutAtT: Double;
    SensMVperC: Double;
    T, RBeta, RSH, VOut, LinErr: TDoubleDynArray;
    LUTCodeMin, LUTCodeStep: Double;
    LUTTemp: TDoubleDynArray;
  end;

  { ---------------------------------------------------------------- RTD }
  TRTDClass = (rcAA, rcA, rcB, rcC);
  TRTDWiring = (rw2, rw3, rw4);

  TRTDInput = record
    R0: Double;             { 100 eller 1000 }
    TEvalC: Double;
    REval: Double;
    RLead: Double;          { Ω pr. leder }
    LeadMismatchPct: Double;
    Wiring: TRTDWiring;
    IExc: Double;           { måle-strøm }
    Delta: Double;          { W/K }
    Cls: TRTDClass;
    TMinC, TMaxC: Double;
  end;

  TRTDResult = record
    OK: Boolean;
    Msg: string;
    RAtT, TAtR, Alpha, Slope: Double;     { Slope = dR/dT [Ω/°C] }
    LeadErrOhm, LeadErrC: Double;
    SelfHeatC: Double;
    TolC, TolOhm: Double;
    T, Err2, Err3, Err4, TolBand: TDoubleDynArray;
  end;

  { ------------------------------------------------------- termoelement }
  TTCType = (ttK, ttJ, ttT, ttE, ttN);
  TTCDirection = (tdTempToEMF, tdEMFToTemp);

  TTCInput = record
    TCType: TTCType;
    Direction: TTCDirection;
    THotC: Double;
    VMeasMV: Double;
    TCJC: Double;
    CJErrC: Double;         { usikkerhed på koldloddestedet }
  end;

  TTCResult = record
    OK: Boolean;
    Msg: string;
    THotC: Double;
    EHot, ECJ, VMeas: Double;      { mV }
    SeebeckHot, SeebeckCJ: Double; { µV/°C }
    THotErrFromCJ: Double;
    LinApproxErrC: Double;         { fejl ved konstant Seebeck fra T_kold }
    RangeLo, RangeHi: Double;
    InRange: Boolean;
    T, E, LinErr: TDoubleDynArray;
  end;

  { ------------------------------------------------------------- 4-20 mA }
  TLoopInput = record
    VSupMin, VSupMax: Double;
    VTxMin: Double;
    ILow, IHigh, IFault: Double;
    LineLen: Double;          { m (en vej) }
    ROhmPerM: Double;         { pr. leder }
    ROther: Double;           { barriere, HART-modstand m.m. }
    VADCFS: Double;           { ADC'ens fulde skala }
    ADCBits: Integer;
    RShuntUser: Double;       { 0 = automatisk }
  end;

  TLoopResult = record
    OK: Boolean;
    Msg: string;
    RLoopMax, RLine, RShuntMax, RShuntIdeal, RShunt: Double;
    VLow, VHigh, VFault: Double;
    ComplianceMargin: Double;     { V ved transmitteren over minimum ved I_fault }
    PShuntMax, PTxMax: Double;
    LMax: Double;
    UALSB, PctLSB: Double;
    I, VTxAvail: TDoubleDynArray;
  end;

  { ------------------------------------------------------- støj/lock-in }
  TNoiseInput = record
    R, TempC: Double;
    EAmp, IAmp: Double;       { V/√Hz, A/√Hz }
    FCorner: Double;
    FLow, FHigh: Double;      { DC-målingens båndbredde }
    FMod: Double;
    Tau: Double;
    Order: Integer;           { 1..4 }
    VSig: Double;             { signalamplitude (rms) }
  end;

  TNoiseResult = record
    OK: Boolean;
    Msg: string;
    EJohnson, EWhite: Double;       { V/√Hz }
    VnDC, VnJohnsonDC: Double;      { V rms }
    Vn1fPart: Double;
    ENBW, VnLockIn: Double;
    SNRDC, SNRLockIn, Improvement: Double;
    Settle: Double;
    F, Dens: TDoubleDynArray;
  end;

const
  BridgeConfigNames: array[TBridgeConfig] of string = ('Kvartbro (1 aktiv)',
    'Halvbro (2 aktive, bøjning)', 'Fuldbro (4 aktive, bøjning)');
  BridgeWiringNames: array[TBridgeWiring] of string = ('2-leder', '3-leder',
    '4-/6-leder med sense');
  NTCModelNames: array[TNTCModel] of string = ('β-model', 'Steinhart-Hart (A, B, C)',
    'Steinhart-Hart fra 3 punkter');
  RTDClassNames: array[TRTDClass] of string = ('Klasse AA', 'Klasse A', 'Klasse B', 'Klasse C');
  RTDWiringNames: array[TRTDWiring] of string = ('2-leder', '3-leder', '4-leder');
  TCTypeNames: array[TTCType] of string = ('Type K', 'Type J', 'Type T', 'Type E', 'Type N');

function DefaultBridge: TBridgeInput;
function AnalyzeBridge(const I: TBridgeInput): TBridgeResult;

function DefaultNTC: TNTCInput;
function AnalyzeNTC(const I: TNTCInput): TNTCResult;
{ måleusikkerhed: NTC-tolerance (R og β), R_serie og evt. R_par (tolerance + TK over
  T_min..T_max fra de fælles indstillinger). Ratiometrisk ADC (V_ref udgår). Den
  viste temperatur beregnes med den nominelle model. }
function NTCWorstCase(const I: TNTCInput; const R: TNTCResult; const S: TWCSettings): TNTCWorstCase;
function NTCBetaR(R0, T0C, Beta, TC: Double): Double;
function SHTemp(A, B, C, R: Double): Double;        { °C }
function SHRes(A, B, C, TC: Double): Double;
function SHFrom3(T1, R1, T2, R2, T3, R3: Double; out A, B, C: Double): Boolean;

function DefaultRTD: TRTDInput;
function AnalyzeRTD(const I: TRTDInput): TRTDResult;
function CVDRes(R0, TC: Double): Double;
function CVDTemp(R0, R: Double): Double;
function RTDTolerance(Cls: TRTDClass; TC: Double): Double;

function DefaultTC: TTCInput;
function AnalyzeTC(const I: TTCInput): TTCResult;
function TCEmf(T: TTCType; TC: Double): Double;           { mV }
function TCSeebeck(T: TTCType; TC: Double): Double;       { mV/°C }
function TCTemp(T: TTCType; EmV: Double): Double;         { °C }
procedure TCRange(T: TTCType; out Lo, Hi: Double);

function DefaultLoop: TLoopInput;
function AnalyzeLoop(const I: TLoopInput): TLoopResult;
{ fælles worst-case (Etape 15). Bro: nul-ubalance [mV/V] ved ε = 0 fra de faste
  kompletteringsmodstande (R-tolerance + TK). Sløjfe: compliance-margin og ADC-spænding ved
  I_fejl med shunt (R), V_s,min (forsyningstolerance) og kablets kobber ved T_min..T_max. }
function BridgeWorstCase(const I: TBridgeInput; const S: TWCSettings; out Vars: TWCVarArray): TWCResult;
procedure LoopWorstCase(const I: TLoopInput; const R: TLoopResult; const S: TWCSettings;
  out Vars: TWCVarArray; out WMargin, WVFault: TWCResult);

function DefaultNoise: TNoiseInput;
function AnalyzeNoise(const I: TNoiseInput): TNoiseResult;
function LockInENBW(Tau: Double; Order: Integer): Double;

implementation

uses
  uCore_ESeries;

const
  { ---------------- NIST ITS-90 referencefunktioner (mV, °C), c0..cn ---- }
  { Type E, segment 1: -270.0 .. 0.0 °C }
  TC_E1: array[0..13] of Double = (
    0.000000000000E+00,
    5.866550870800E-02,
    4.541097712400E-05,
    -7.799804868600E-07,
    -2.580016084300E-08,
    -5.945258305700E-10,
    -9.321405866700E-12,
    -1.028760553400E-13,
    -8.037012362100E-16,
    -4.397949739100E-18,
    -1.641477635500E-20,
    -3.967361951600E-23,
    -5.582732872100E-26,
    -3.465784201300E-29);
  TC_E1_RANGE: array[0..1] of Double = (-270.0, 0.0);
  { Type E, segment 2: 0.0 .. 1000.0 °C }
  TC_E2: array[0..10] of Double = (
    0.000000000000E+00,
    5.866550871000E-02,
    4.503227558200E-05,
    2.890840721200E-08,
    -3.305689665200E-10,
    6.502440327000E-13,
    -1.919749550400E-16,
    -1.253660049700E-18,
    2.148921756900E-21,
    -1.438804178200E-24,
    3.596089948100E-28);
  TC_E2_RANGE: array[0..1] of Double = (0.0, 1000.0);
  { Type J, segment 1: -210.0 .. 760.0 °C }
  TC_J1: array[0..8] of Double = (
    0.000000000000E+00,
    5.038118781500E-02,
    3.047583693000E-05,
    -8.568106572000E-08,
    1.322819529500E-10,
    -1.705295833700E-13,
    2.094809069700E-16,
    -1.253839533600E-19,
    1.563172569700E-23);
  TC_J1_RANGE: array[0..1] of Double = (-210.0, 760.0);
  { Type J, segment 2: 760.0 .. 1200.0 °C }
  TC_J2: array[0..5] of Double = (
    2.964562568100E+02,
    -1.497612778600E+00,
    3.178710392400E-03,
    -3.184768670100E-06,
    1.572081900400E-09,
    -3.069136905600E-13);
  TC_J2_RANGE: array[0..1] of Double = (760.0, 1200.0);
  { Type K, segment 1: -270.0 .. 0.0 °C }
  TC_K1: array[0..10] of Double = (
    0.000000000000E+00,
    3.945012802500E-02,
    2.362237359800E-05,
    -3.285890678400E-07,
    -4.990482877700E-09,
    -6.750905917300E-11,
    -5.741032742800E-13,
    -3.108887289400E-15,
    -1.045160936500E-17,
    -1.988926687800E-20,
    -1.632269748600E-23);
  TC_K1_RANGE: array[0..1] of Double = (-270.0, 0.0);
  { Type K, segment 2: 0.0 .. 1372.0 °C }
  TC_K2: array[0..9] of Double = (
    -1.760041368600E-02,
    3.892120497500E-02,
    1.855877003200E-05,
    -9.945759287400E-08,
    3.184094571900E-10,
    -5.607284488900E-13,
    5.607505905900E-16,
    -3.202072000300E-19,
    9.715114715200E-23,
    -1.210472127500E-26);
  TC_K2_RANGE: array[0..1] of Double = (0.0, 1372.0);
  TC_K2_GAUSS: array[0..2] of Double = (1.185976000000E-01, -1.183432000000E-04, 1.269686000000E+02);
  { Type N, segment 1: -270.0 .. 0.0 °C }
  TC_N1: array[0..8] of Double = (
    0.000000000000E+00,
    2.615910596200E-02,
    1.095748422800E-05,
    -9.384111155400E-08,
    -4.641203975900E-11,
    -2.630335771600E-12,
    -2.265343800300E-14,
    -7.608930079100E-17,
    -9.341966783500E-20);
  TC_N1_RANGE: array[0..1] of Double = (-270.0, 0.0);
  { Type N, segment 2: 0.0 .. 1300.0 °C }
  TC_N2: array[0..10] of Double = (
    0.000000000000E+00,
    2.592939460100E-02,
    1.571014188000E-05,
    4.382562723700E-08,
    -2.526116979400E-10,
    6.431181933900E-13,
    -1.006347151900E-15,
    9.974533899200E-19,
    -6.086324560700E-22,
    2.084922933900E-25,
    -3.068219615100E-29);
  TC_N2_RANGE: array[0..1] of Double = (0.0, 1300.0);
  { Type T, segment 1: -270.0 .. 0.0 °C }
  TC_T1: array[0..14] of Double = (
    0.000000000000E+00,
    3.874810636400E-02,
    4.419443434700E-05,
    1.184432310500E-07,
    2.003297355400E-08,
    9.013801955900E-10,
    2.265115659300E-11,
    3.607115420500E-13,
    3.849393988300E-15,
    2.821352192500E-17,
    1.425159477900E-19,
    4.876866228600E-22,
    1.079553927000E-24,
    1.394502706200E-27,
    7.979515392700E-31);
  TC_T1_RANGE: array[0..1] of Double = (-270.0, 0.0);
  { Type T, segment 2: 0.0 .. 400.0 °C }
  TC_T2: array[0..8] of Double = (
    0.000000000000E+00,
    3.874810636400E-02,
    3.329222788000E-05,
    2.061824340400E-07,
    -2.188225684600E-09,
    1.099688092800E-11,
    -3.081575877200E-14,
    4.547913529000E-17,
    -2.751290167300E-20);
  TC_T2_RANGE: array[0..1] of Double = (0.0, 400.0);

{ ============================================================ bro }

function DefaultBridge: TBridgeInput;
begin
  Result.VExc := 5;
  Result.R0 := 350;
  Result.GF := 2.0;
  Result.StrainUE := 1000;
  Result.Config := bcQuarter;
  Result.Wiring := bw3Wire;
  Result.RLead := 0.5;
  Result.OffsetMVV := 0.4;
  Result.CalStrainUE := 1000;
  Result.StrainMaxUE := 5000;
end;

procedure BridgeArms(const I: TBridgeInput; Eps: Double; WithLeads: Boolean;
  out R1, R2, R3, R4, RSer: Double);
var
  Rp, Rm, L: Double;
begin
  Rp := I.R0 * (1 + I.GF * Eps);
  Rm := I.R0 * (1 - I.GF * Eps);
  R1 := I.R0; R2 := I.R0; R3 := I.R0; R4 := I.R0;
  RSer := 0;
  if WithLeads then L := I.RLead else L := 0;
  case I.Config of
    bcQuarter:
      begin
        R2 := Rp;
        case I.Wiring of
          bw2Wire: R2 := R2 + 2 * L;
          bw3Wire, bwSense:
            begin
              R2 := R2 + L;
              R4 := R4 + L;
            end;
        end;
      end;
    bcHalf:
      begin
        R2 := Rp + L;
        R1 := Rm + L;
      end;
    bcFull:
      begin
        R2 := Rp; R3 := Rp;
        R1 := Rm; R4 := Rm;
        if I.Wiring <> bwSense then RSer := 2 * L;
      end;
  end;
end;

function BridgeV(VExc, R1, R2, R3, R4, RSer: Double; out VB: Double): Double;
var
  Rb: Double;
begin
  Rb := 1 / (1 / (R1 + R2) + 1 / (R3 + R4));
  VB := VExc * Rb / (Rb + RSer);
  Result := VB * (R2 / (R1 + R2) - R4 / (R3 + R4));
end;

function BridgeK(C: TBridgeConfig): Integer;
begin
  case C of
    bcQuarter: Result := 1;
    bcHalf: Result := 2;
  else
    Result := 4;
  end;
end;

function AnalyzeBridge(const I: TBridgeInput): TBridgeResult;
var
  Eps, R1, R2, R3, R4, RS, VB, V0, VNL, Off, Lin, D: Double;
  k, n: Integer;
begin
  Result := Default(TBridgeResult);
  if not ((I.VExc > 0) and (I.R0 > 0) and (I.GF > 0) and (I.RLead >= 0) and
     (I.StrainMaxUE > 0)) then
  begin
    Result.Msg := 'Kræver V_exc > 0, R0 > 0, GF > 0, R_L >= 0 og et kurveområde > 0.';
    Exit;
  end;
  Eps := I.StrainUE * 1e-6;
  if Abs(I.GF * Eps) >= 1 then
  begin
    Result.Msg := 'GF·ε skal være mindre end 1.';
    Exit;
  end;
  k := BridgeK(I.Config);
  BridgeArms(I, Eps, True, R1, R2, R3, R4, RS);
  Result.R1 := R1; Result.R2 := R2; Result.R3 := R3; Result.R4 := R4;
  Result.VOut := BridgeV(I.VExc, R1, R2, R3, R4, RS, VB);
  Result.VBridge := VB;
  BridgeArms(I, Eps, False, R1, R2, R3, R4, RS);
  Result.VOutNoLead := BridgeV(I.VExc, R1, R2, R3, R4, RS, VB);
  Result.VLin := I.VExc * I.GF * Eps * k / 4;
  if Eps <> 0 then Result.NonLinPct := 100 * (Result.VOutNoLead - Result.VLin) / Result.VLin
  else Result.NonLinPct := 0;
  Result.SensMVV := I.GF * 1e-3 * k / 4 * 1e3;
  { ledningsfejl: offset ved ε = 0 og følsomhed (lille ε) }
  BridgeArms(I, 0, True, R1, R2, R3, R4, RS);
  V0 := BridgeV(I.VExc, R1, R2, R3, R4, RS, VB);
  BridgeArms(I, 1e-6, True, R1, R2, R3, R4, RS);
  VNL := BridgeV(I.VExc, R1, R2, R3, R4, RS, VB) - V0;
  Lin := I.VExc * I.GF * 1e-6 * k / 4;
  Result.LeadGainErrPct := 100 * (VNL / Lin - 1);
  Result.LeadOffsetUE := V0 / Lin;
  { nul-trim: ubalancen ΔV/V = δ ≈ ΔR/(4R0) (én arm) }
  Off := I.OffsetMVV * 1e-3;
  if Off <> 0 then
  begin
    { find ΔR i en nabo-arm, der nulstiller δ eksakt: brug R2 (+) eller R1 (-) }
    D := Abs(Off);
    { V/V = R2/(R1+R2) - 1/2 for R1 = R0 - ΔR, R2 = R0: (R0)/(2R0-ΔR) - 1/2 = D }
    Result.TrimDeltaR := I.R0 * 4 * D / (1 + 2 * D);
    if Result.TrimDeltaR < I.R0 then
    begin
      Result.TrimRp := I.R0 * (I.R0 - Result.TrimDeltaR) / Result.TrimDeltaR;
      Result.TrimRpE := ENearest(Result.TrimRp, esE96);
      if Off > 0 then Result.TrimArm := 'R2 (aktiv arm) - sænker positiv ubalance'
      else Result.TrimArm := 'R1 (øverst venstre) - hæver negativ ubalance';
      { rest med E96-værdi }
      D := I.R0 * Result.TrimRpE / (I.R0 + Result.TrimRpE);   { arm || R_p }
      Result.TrimResidualMVV := 1e3 * (Abs(Off) - (I.R0 / (I.R0 + D) - 0.5));
      if Off < 0 then Result.TrimResidualMVV := -Result.TrimResidualMVV;
    end
    else
    begin
      Result.TrimRp := NaN;
      Result.TrimRpE := NaN;
      Result.TrimResidualMVV := NaN;
      Result.TrimArm := 'ubalancen er for stor til parallel-trim';
    end;
  end
  else
  begin
    Result.TrimRp := Infinity;
    Result.TrimRpE := Infinity;
    Result.TrimArm := 'ingen trim nødvendig';
  end;
  { shunt-kalibrering }
  if I.CalStrainUE > 0 then
  begin
    Result.RCal := I.R0 / (I.GF * I.CalStrainUE * 1e-6) - I.R0;
    Result.RCalE := ENearest(Result.RCal, esE96);
  end
  else
  begin
    Result.RCal := NaN;
    Result.RCalE := NaN;
  end;
  { kurve }
  n := 201;
  SetLength(Result.Strain, n);
  SetLength(Result.VCurve, n);
  SetLength(Result.VLinCurve, n);
  SetLength(Result.ErrCurve, n);
  for k := 0 to n - 1 do
  begin
    Eps := (-I.StrainMaxUE + 2 * I.StrainMaxUE * k / (n - 1)) * 1e-6;
    Result.Strain[k] := Eps * 1e6;
    if Abs(I.GF * Eps) >= 1 then
    begin
      Result.VCurve[k] := NaN;
      Result.VLinCurve[k] := NaN;
      Result.ErrCurve[k] := NaN;
      Continue;
    end;
    BridgeArms(I, Eps, True, R1, R2, R3, R4, RS);
    Result.VCurve[k] := BridgeV(I.VExc, R1, R2, R3, R4, RS, VB);
    Result.VLinCurve[k] := I.VExc * I.GF * Eps * BridgeK(I.Config) / 4;
    { fejl i µε: (V - V_lin)/følsomhed }
    Result.ErrCurve[k] := (Result.VCurve[k] - Result.VLinCurve[k]) / Lin;
  end;
  Result.OK := True;
end;

{ ============================================================ NTC }

function DefaultNTC: TNTCInput;
begin
  Result.Model := nmBeta;
  Result.R0 := 10e3;
  Result.T0C := 25;
  Result.Beta := 3435;
  Result.A := 1.009249522e-3;
  Result.B := 2.378405444e-4;
  Result.C := 2.019202697e-7;
  Result.PT1 := 0;   Result.PR1 := 27280;
  Result.PT2 := 25;  Result.PR2 := 10000;
  Result.PT3 := 85;  Result.PR3 := 1451;
  Result.TMinC := -20;
  Result.TMaxC := 80;
  Result.TEvalC := 25;
  Result.REval := 10e3;
  Result.VRef := 3.3;
  Result.RSeries := 0;
  Result.UsePar := False;
  Result.ParSource := psMid;
  Result.ParT0C := 30;
  Result.ParOwn := 10e3;
  Result.Delta := 1.5e-3;
  Result.ADCBits := 12;
  Result.LUTPoints := 33;
  Result.NTCTolPct := 1;
  Result.BetaTolPct := 1;
end;

function SafeExp(X: Double): Double;
begin
  if IsNan(X) or (X > 600) or (X < -600) then Result := NaN
  else Result := Exp(X);
end;

function NTCBetaR(R0, T0C, Beta, TC: Double): Double;
begin
  if (TC + T0Kelvin <= 0) or (T0C + T0Kelvin <= 0) then Exit(NaN);
  Result := R0 * SafeExp(Beta * (1 / (TC + T0Kelvin) - 1 / (T0C + T0Kelvin)));
end;

function SHTemp(A, B, C, R: Double): Double;
var
  L: Double;
begin
  if IsNan(R) or (R <= 0) then Exit(NaN);
  L := Ln(R);
  L := A + B * L + C * L * L * L;
  if IsNan(L) or (L <= 0) then Exit(NaN);
  Result := 1 / L - T0Kelvin;
end;

function SHRes(A, B, C, TC: Double): Double;
var
  x, y, Tk, Lo, Hi, Mid, F: Double;
  k: Integer;
begin
  Tk := TC + T0Kelvin;
  if IsNan(Tk) or (Tk <= 0) or IsNan(A) or IsNan(B) or IsNan(C) then Exit(NaN);
  if C = 0 then
  begin
    if B = 0 then Exit(NaN);
    Exit(SafeExp((1 / Tk - A) / B));
  end;
  if (C > 0) and (B > 0) then
  begin
    { lukket løsning (Cardano) - entydig når B, C > 0 }
    x := (A - 1 / Tk) / C;
    y := Sqrt(Power(B / (3 * C), 3) + x * x / 4);
    Exit(SafeExp(Power(y - x / 2, 1 / 3) - Power(y + x / 2, 1 / 3)));
  end;
  { ellers bisektion på ln R i [-20, 40] (R fra 2 nΩ til 2e17 Ω) }
  Lo := -20;
  Hi := 40;
  F := A + B * Lo + C * Lo * Lo * Lo - 1 / Tk;
  Mid := A + B * Hi + C * Hi * Hi * Hi - 1 / Tk;
  if (F > 0) = (Mid > 0) then Exit(NaN);
  for k := 1 to 100 do
  begin
    Mid := (Lo + Hi) / 2;
    if ((A + B * Mid + C * Mid * Mid * Mid - 1 / Tk) > 0) = (F > 0) then Lo := Mid else Hi := Mid;
  end;
  Result := SafeExp((Lo + Hi) / 2);
end;

function SHFrom3(T1, R1, T2, R2, T3, R3: Double; out A, B, C: Double): Boolean;
var
  L1, L2, L3, Y1, Y2, Y3, G2, G3: Double;
begin
  A := NaN; B := NaN; C := NaN;
  Result := False;
  if not ((R1 > 0) and (R2 > 0) and (R3 > 0)) then Exit;
  if (T1 = T2) or (T2 = T3) or (T1 = T3) then Exit;
  L1 := Ln(R1); L2 := Ln(R2); L3 := Ln(R3);
  if (L1 = L2) or (L2 = L3) or (L1 = L3) then Exit;
  Y1 := 1 / (T1 + T0Kelvin); Y2 := 1 / (T2 + T0Kelvin); Y3 := 1 / (T3 + T0Kelvin);
  G2 := (Y2 - Y1) / (L2 - L1);
  G3 := (Y3 - Y1) / (L3 - L1);
  C := (G3 - G2) / (L1 + L2 + L3) / (L3 - L2);
  B := G2 - C * (L1 * L1 + L1 * L2 + L2 * L2);
  A := Y1 - (B + L1 * L1 * C) * L1;
  Result := not (IsNan(A) or IsNan(B) or IsNan(C));
end;

function AnalyzeNTC(const I: TNTCInput): TNTCResult;
var
  A, B, C, TMid, Rm, Rk, Tk, V0, V1, Ttest, Lo, Hi, Code, R, dT: Double;
  k, n: Integer;
  Result_RPar, RSerV: Double;

  function RofT(TC: Double): Double;
  begin
    if I.Model = nmBeta then Result := NTCBetaR(I.R0, I.T0C, I.Beta, TC)
    else Result := SHRes(A, B, C, TC);
  end;

  function TofR(RR: Double): Double;
  begin
    if not (RR > 0) then Exit(NaN);
    if I.Model = nmBeta then
      Result := 1 / (1 / (I.T0C + T0Kelvin) + Ln(RR / I.R0) / I.Beta) - T0Kelvin
    else Result := SHTemp(A, B, C, RR);
  end;

  function RLinErr(Rp: Double): Double;
  var
    j: Integer;
    Ra, Rb, Rj, Tj, E: Double;

    function G(TC: Double): Double;
    begin
      Result := RofT(TC);
      if Rp > 0 then Result := Result * Rp / (Result + Rp);
    end;

  begin
    { største afvigelse [°C] af R_NTC (|| R_p) fra ret linje gennem endepunkterne }
    Ra := G(I.TMinC);
    Rb := G(I.TMaxC);
    Result := NaN;
    if IsNan(Ra) or IsNan(Rb) or (Ra = Rb) then Exit;
    Result := 0;
    for j := 0 to 200 do
    begin
      Tj := I.TMinC + (I.TMaxC - I.TMinC) * j / 200;
      Rj := G(Tj);
      if IsNan(Rj) then Exit(NaN);
      E := I.TMinC + (Rj - Ra) / (Rb - Ra) * (I.TMaxC - I.TMinC) - Tj;
      if Abs(E) > Abs(Result) then Result := E;
    end;
  end;

  function VoutT(TC: Double): Double;
  var
    Re: Double;
  begin
    { NTC (evt. || R_par) fra V_ref, R_series mod jord: V stiger når T stiger }
    Re := RofT(TC);
    if Result_RPar > 0 then Re := Re * Result_RPar / (Re + Result_RPar);
    Result := I.VRef * RSerV / (RSerV + Re);
  end;

  function MaxLinErr(RS: Double): Double;
  var
    j: Integer;
    Va, Vb, Vj, Tj: Double;
  begin
    { største afvigelse [°C] fra ret linje gennem endepunkterne }
    RSerV := RS;
    Va := VoutT(I.TMinC);
    Vb := VoutT(I.TMaxC);
    Result := 0;
    if Vb = Va then Exit(Infinity);
    for j := 0 to 100 do
    begin
      Tj := I.TMinC + (I.TMaxC - I.TMinC) * j / 100;
      Vj := VoutT(Tj);
      Result := Max(Result, Abs(I.TMinC + (Vj - Va) / (Vb - Va) * (I.TMaxC - I.TMinC) - Tj));
    end;
  end;

  function BestRSer(R0: Double): Double;
  var
    a, b, c, d, fc, fd: Double;
    j: Integer;
  const
    G = 0.6180339887498949;
  begin
    { gyldent snit på log(R_serie) i [R0/100, 10·R0] (højere værdier giver
      kun et lille spændingssving) }
    a := Ln(R0) - Ln(100);
    b := Ln(R0) + Ln(10);
    c := b - G * (b - a);
    d := a + G * (b - a);
    fc := MaxLinErr(Exp(c));
    fd := MaxLinErr(Exp(d));
    for j := 1 to 80 do
    begin
      if fc < fd then
      begin
        b := d; d := c; fd := fc;
        c := b - G * (b - a);
        fc := MaxLinErr(Exp(c));
      end
      else
      begin
        a := c; c := d; fc := fd;
        d := a + G * (b - a);
        fd := MaxLinErr(Exp(d));
      end;
    end;
    Result := Exp((a + b) / 2);
  end;

begin
  Result := Default(TNTCResult);
  Result_RPar := 0;
  RSerV := 1;
  if not ((I.TMaxC > I.TMinC) and (I.TMinC >= -100) and (I.TMaxC <= 400) and (I.VRef > 0) and
     (I.Delta > 0) and (I.ADCBits >= 4) and (I.ADCBits <= 32) and (I.LUTPoints >= 2) and
     (I.RSeries >= 0)) then
  begin
    Result.Msg := 'Kræver -100 °C <= T_min < T_max <= 400 °C, V_ref > 0, δ > 0, R_serie >= 0 ' +
      'og 4-32 bit.';
    Exit;
  end;
  case I.Model of
    nmBeta:
      begin
        if not ((I.R0 > 0) and (I.Beta > 0) and (I.T0C > -T0Kelvin)) then
        begin
          Result.Msg := 'β-model kræver R0 > 0, β > 0 og T0 > -273,15 °C.';
          Exit;
        end;
        { S-H-ækvivalent af β-modellen: C = 0 }
        B := 1 / I.Beta;
        A := 1 / (I.T0C + T0Kelvin) - B * Ln(I.R0);
        C := 0;
      end;
    nmSHCoef:
      begin
        A := I.A; B := I.B; C := I.C;
      end;
  else
    if not SHFrom3(I.PT1, I.PR1, I.PT2, I.PR2, I.PT3, I.PR3, A, B, C) then
    begin
      Result.Msg := 'De tre punkter skal have forskellige temperaturer og modstande > 0.';
      Exit;
    end;
  end;
  if (I.Model <> nmBeta) and not (B > 0) then
  begin
    Result.Msg := 'Ugyldige Steinhart-Hart-koefficienter (B skal være > 0).';
    Exit;
  end;
  { modellen skal give en endelig, positiv og faldende R over hele området }
  V1 := Infinity;
  for k := 0 to 200 do
  begin
    V0 := RofT(I.TMinC + (I.TMaxC - I.TMinC) * k / 200);
    if IsNan(V0) or (V0 <= 0) or (V0 >= V1) then
    begin
      Result.Msg := 'Modellen giver ikke en gyldig, faldende R i hele området.';
      Exit;
    end;
    V1 := V0;
  end;
  Result.A := A; Result.B := B; Result.C := C;
  TMid := (I.TMinC + I.TMaxC) / 2;
  Result.TMidK := TMid + T0Kelvin;
  { effektiv β mellem T_min og T_max }
  V0 := RofT(I.TMinC);
  V1 := RofT(I.TMaxC);
  if (V0 > 0) and (V1 > 0) then
    Result.BetaEff := Ln(V0 / V1) / (1 / (I.TMinC + T0Kelvin) - 1 / (I.TMaxC + T0Kelvin))
  else
    Result.BetaEff := NaN;
  Result.RAtT := RofT(I.TEvalC);
  Result.TAtR := TofR(I.REval);
  if I.Model <> nmBeta then Result.RAtTSH := Result.RAtT else Result.RAtTSH := NaN;
  if I.Model = nmBeta then Result.RAtTBeta := Result.RAtT
  else Result.RAtTBeta := NaN;
  { linearisering: R_par-formlen ved midttemperaturen eller valgt T0, eller egen værdi }
  if I.ParSource = psOwn then
  begin
    Result.RParTK := NaN;
    if (not IsNan(I.ParOwn)) and (I.ParOwn > 0) then
    begin
      Result.RPar := I.ParOwn;
      Result.RParE := I.ParOwn;
    end
    else
    begin
      Result.RPar := NaN;
      Result.RParE := NaN;
    end;
    Rm := RofT(TMid);
  end
  else
  begin
    if (I.ParSource = psT0) and (not IsNan(I.ParT0C)) and (I.ParT0C > -T0Kelvin) then
      Tk := I.ParT0C + T0Kelvin
    else
      Tk := Result.TMidK;
    Result.RParTK := Tk;
    Rm := RofT(Tk - T0Kelvin);
    if (not IsNan(Result.BetaEff)) and (not IsNan(Rm)) and (Rm > 0) and
      (Result.BetaEff + 2 * Tk > 0) then
      Result.RPar := Rm * (Result.BetaEff - 2 * Tk) / (Result.BetaEff + 2 * Tk)
    else
      Result.RPar := NaN;
    if (not IsNan(Result.RPar)) and (Result.RPar > 0) then
      Result.RParE := ENearest(Result.RPar, esE96)
    else
      Result.RParE := NaN;
    Rm := RofT(TMid);
  end;
  if I.UsePar and (not IsNan(Result.RParE)) and (Result.RParE > 0) then
    Result_RPar := Result.RParE;
  Result.RParUsed := Result_RPar;
  Result.RLinErrNone := RLinErr(0);
  if (not IsNan(Result.RParE)) and (Result.RParE > 0) then
    Result.RLinErrPar := RLinErr(Result.RParE)
  else
    Result.RLinErrPar := NaN;
  { serie-modstand: automatisk = den E96-værdi, der giver mindst
    linearitetsfejl af V_out over T_min..T_max (uden R_par ligger den tæt på
    R_T0·(β-2T0)/(β+2T0), dvs. samme formel brugt som deler-modstand) }
  if I.RSeries > 0 then Result.RSer := I.RSeries
  else
  begin
    Rk := Rm;
    if Result_RPar > 0 then Rk := Rm * Result_RPar / (Rm + Result_RPar);
    Rk := BestRSer(Rk);
    { vælg den bedste af nabo-værdierne i E96 }
    if MaxLinErr(ENextDown(Rk, esE96)) < MaxLinErr(ENextUp(Rk, esE96)) then
      Result.RSer := ENextDown(Rk, esE96)
    else
      Result.RSer := ENextUp(Rk, esE96);
  end;
  RSerV := Result.RSer;
  { kurver }
  n := 201;
  SetLength(Result.T, n); SetLength(Result.RBeta, n); SetLength(Result.RSH, n);
  SetLength(Result.VOut, n); SetLength(Result.LinErr, n);
  for k := 0 to n - 1 do
  begin
    Ttest := I.TMinC + (I.TMaxC - I.TMinC) * k / (n - 1);
    Result.T[k] := Ttest;
    if I.Model = nmBeta then
    begin
      Result.RBeta[k] := RofT(Ttest);
      Result.RSH[k] := NaN;
    end
    else
    begin
      Result.RSH[k] := RofT(Ttest);
      Result.RBeta[k] := NTCBetaR(RofT(25), 25, Result.BetaEff, Ttest);
    end;
    Result.VOut[k] := VoutT(Ttest);
  end;
  { linearitetsfejl af V_out mod ret linje gennem endepunkterne, i °C }
  V0 := Result.VOut[0];
  V1 := Result.VOut[n - 1];
  Result.LinErrMaxC := 0;
  for k := 0 to n - 1 do
  begin
    if IsNan(V0) or IsNan(V1) or IsNan(Result.VOut[k]) or (V1 = V0) then
      Result.LinErr[k] := NaN
    else
      Result.LinErr[k] := (I.TMinC + (Result.VOut[k] - V0) / (V1 - V0) * (I.TMaxC - I.TMinC)) -
        Result.T[k];
    if (not IsNan(Result.LinErr[k])) and (Abs(Result.LinErr[k]) > Abs(Result.LinErrMaxC)) then
      Result.LinErrMaxC := Result.LinErr[k];
  end;
  { arbejdspunkt ved T_eval: selvopvarmning og følsomhed }
  Result.VOutAtT := VoutT(I.TEvalC);
  R := RofT(I.TEvalC);
  Rk := R;
  if Result_RPar > 0 then Rk := R * Result_RPar / (R + Result_RPar);
  { spænding over NTC (|| R_par) = V_ref - V_out; effekt i selve NTC = V²/R_NTC }
  Result.PNTC := Sqr(I.VRef - Result.VOutAtT) / R;
  Result.SelfHeatC := Result.PNTC / I.Delta;
  dT := 0.01;
  Result.SensMVperC := 1e3 * (VoutT(I.TEvalC + dT) - VoutT(I.TEvalC - dT)) / (2 * dT);
  { LUT: lige store ADC-trin mellem kode(T_min) og kode(T_max) }
  Lo := VoutT(I.TMinC) / I.VRef * Power(2, I.ADCBits);
  Hi := VoutT(I.TMaxC) / I.VRef * Power(2, I.ADCBits);
  Result.LUTCodeMin := Lo;
  Result.LUTCodeStep := (Hi - Lo) / (I.LUTPoints - 1);
  SetLength(Result.LUTTemp, I.LUTPoints);
  for k := 0 to I.LUTPoints - 1 do
  begin
    Code := Lo + Result.LUTCodeStep * k;
    { V = Vref·Code/2^N  ->  R_eff = R_ser·V/(Vref - V) -> R_NTC }
    V0 := Code / Power(2, I.ADCBits);           { forhold V/Vref }
    if (V0 <= 0) or (V0 >= 1) then
    begin
      Result.LUTTemp[k] := NaN;
      Continue;
    end;
    Rk := Result.RSer * (1 - V0) / V0;          { NTC (|| R_par) }
    if Result_RPar > 0 then
    begin
      if Rk >= Result_RPar then
      begin
        Result.LUTTemp[k] := NaN;
        Continue;
      end;
      Rk := Rk * Result_RPar / (Result_RPar - Rk);
    end;
    Result.LUTTemp[k] := TofR(Rk);
  end;
  Result.OK := True;
end;

{ ============================================================ RTD }

function DefaultRTD: TRTDInput;
begin
  Result.R0 := 100;
  Result.TEvalC := 100;
  Result.REval := 138.5055;
  Result.RLead := 0.5;
  Result.LeadMismatchPct := 2;
  Result.Wiring := rw3;
  Result.IExc := 1e-3;
  Result.Delta := 3e-3;
  Result.Cls := rcA;
  Result.TMinC := -200;
  Result.TMaxC := 850;
end;

function CVDRes(R0, TC: Double): Double;
begin
  if TC >= 0 then Result := R0 * (1 + CVD_A * TC + CVD_B * TC * TC)
  else Result := R0 * (1 + CVD_A * TC + CVD_B * TC * TC + CVD_C * (TC - 100) * TC * TC * TC);
end;

function CVDSlope(R0, TC: Double): Double;
begin
  if TC >= 0 then Result := R0 * (CVD_A + 2 * CVD_B * TC)
  else Result := R0 * (CVD_A + 2 * CVD_B * TC + CVD_C * (4 * TC * TC * TC - 300 * TC * TC));
end;

function CVDTemp(R0, R: Double): Double;
var
  T, F, S: Double;
  k: Integer;
begin
  if IsNan(R0) or IsNan(R) or (R0 <= 0) or (R <= 0) then Exit(NaN);
  F := CVD_A * CVD_A - 4 * CVD_B * (1 - R / R0);
  if F < 0 then Exit(NaN);    { over parablens toppunkt (ca. 3380 °C) }
  if R >= R0 then
    Exit((-CVD_A + Sqrt(F)) / (2 * CVD_B));
  { Newton fra kvadratisk startværdi }
  T := (-CVD_A + Sqrt(Max(0, CVD_A * CVD_A - 4 * CVD_B * (1 - R / R0)))) / (2 * CVD_B);
  for k := 1 to 50 do
  begin
    F := CVDRes(R0, T) - R;
    S := CVDSlope(R0, T);
    if IsNan(F) or IsNan(S) or (S <= 0) then Exit(NaN);
    T := T - F / S;
    if (T < -273.15) or (T > 0) then Exit(NaN);
    if Abs(F) < 1e-12 * R0 then Break;
  end;
  Result := T;
end;

function RTDTolerance(Cls: TRTDClass; TC: Double): Double;
begin
  case Cls of
    rcAA: Result := 0.1 + 0.0017 * Abs(TC);
    rcA: Result := 0.15 + 0.002 * Abs(TC);
    rcB: Result := 0.3 + 0.005 * Abs(TC);
  else
    Result := 0.6 + 0.01 * Abs(TC);
  end;
end;

function RTDLeadErrOhm(W: TRTDWiring; RL, MisPct: Double): Double;
begin
  case W of
    rw2: Result := 2 * RL;
    rw3: Result := RL * MisPct / 100;
  else
    Result := 0;
  end;
end;

function AnalyzeRTD(const I: TRTDInput): TRTDResult;
var
  k, n: Integer;
  T, S: Double;
begin
  Result := Default(TRTDResult);
  if not ((I.R0 > 0) and (I.RLead >= 0) and (I.IExc >= 0) and (I.Delta > 0) and
     (I.TMaxC > I.TMinC) and (I.TMinC >= -200) and (I.TMaxC <= 850) and
     (I.LeadMismatchPct >= 0) and (I.TEvalC >= -273) and (I.TEvalC <= 3000)) then
  begin
    Result.Msg := 'Kræver R0 > 0, R_L >= 0, I >= 0, δ > 0, ubalance >= 0 og ' +
      '-200 °C <= T_min < T_max <= 850 °C.';
    Exit;
  end;
  if (I.TEvalC < -200) or (I.TEvalC > 850) then
    Result.Msg := 'Temperaturen er uden for IEC 60751 (-200 .. 850 °C).';
  Result.RAtT := CVDRes(I.R0, I.TEvalC);
  Result.TAtR := CVDTemp(I.R0, I.REval);
  Result.Alpha := (CVDRes(I.R0, 100) - I.R0) / (100 * I.R0);
  Result.Slope := CVDSlope(I.R0, I.TEvalC);
  Result.LeadErrOhm := RTDLeadErrOhm(I.Wiring, I.RLead, I.LeadMismatchPct);
  Result.LeadErrC := CVDTemp(I.R0, Result.RAtT + Result.LeadErrOhm) - I.TEvalC;
  Result.SelfHeatC := Sqr(I.IExc) * Result.RAtT / I.Delta;
  Result.TolC := RTDTolerance(I.Cls, I.TEvalC);
  Result.TolOhm := Result.TolC * Result.Slope;
  n := 211;
  SetLength(Result.T, n); SetLength(Result.Err2, n); SetLength(Result.Err3, n);
  SetLength(Result.Err4, n); SetLength(Result.TolBand, n);
  for k := 0 to n - 1 do
  begin
    T := I.TMinC + (I.TMaxC - I.TMinC) * k / (n - 1);
    Result.T[k] := T;
    S := CVDRes(I.R0, T);
    Result.Err2[k] := CVDTemp(I.R0, S + RTDLeadErrOhm(rw2, I.RLead, I.LeadMismatchPct)) - T;
    Result.Err3[k] := CVDTemp(I.R0, S + RTDLeadErrOhm(rw3, I.RLead, I.LeadMismatchPct)) - T;
    Result.Err4[k] := 0;
    Result.TolBand[k] := RTDTolerance(I.Cls, T);
  end;
  Result.OK := True;
end;

{ ============================================================ termoelement }

function Poly(const C: array of Double; X: Double): Double;
var
  k: Integer;
begin
  Result := 0;
  for k := High(C) downto 0 do Result := Result * X + C[k];
end;

function DPoly(const C: array of Double; X: Double): Double;
var
  k: Integer;
begin
  Result := 0;
  for k := High(C) downto 1 do Result := Result * X + k * C[k];
end;

procedure TCRange(T: TTCType; out Lo, Hi: Double);
begin
  case T of
    ttK: begin Lo := TC_K1_RANGE[0]; Hi := TC_K2_RANGE[1]; end;
    ttJ: begin Lo := TC_J1_RANGE[0]; Hi := TC_J2_RANGE[1]; end;
    ttT: begin Lo := TC_T1_RANGE[0]; Hi := TC_T2_RANGE[1]; end;
    ttE: begin Lo := TC_E1_RANGE[0]; Hi := TC_E2_RANGE[1]; end;
  else
    begin Lo := TC_N1_RANGE[0]; Hi := TC_N2_RANGE[1]; end;
  end;
end;

function TCEmf(T: TTCType; TC: Double): Double;
begin
  case T of
    ttK:
      if TC < 0 then Result := Poly(TC_K1, TC)
      else Result := Poly(TC_K2, TC) +
        TC_K2_GAUSS[0] * Exp(TC_K2_GAUSS[1] * Sqr(TC - TC_K2_GAUSS[2]));
    ttJ:
      if TC < TC_J2_RANGE[0] then Result := Poly(TC_J1, TC) else Result := Poly(TC_J2, TC);
    ttT:
      if TC < 0 then Result := Poly(TC_T1, TC) else Result := Poly(TC_T2, TC);
    ttE:
      if TC < 0 then Result := Poly(TC_E1, TC) else Result := Poly(TC_E2, TC);
  else
    if TC < 0 then Result := Poly(TC_N1, TC) else Result := Poly(TC_N2, TC);
  end;
end;

function TCSeebeck(T: TTCType; TC: Double): Double;
begin
  case T of
    ttK:
      if TC < 0 then Result := DPoly(TC_K1, TC)
      else Result := DPoly(TC_K2, TC) + TC_K2_GAUSS[0] * Exp(TC_K2_GAUSS[1] *
        Sqr(TC - TC_K2_GAUSS[2])) * 2 * TC_K2_GAUSS[1] * (TC - TC_K2_GAUSS[2]);
    ttJ:
      if TC < TC_J2_RANGE[0] then Result := DPoly(TC_J1, TC) else Result := DPoly(TC_J2, TC);
    ttT:
      if TC < 0 then Result := DPoly(TC_T1, TC) else Result := DPoly(TC_T2, TC);
    ttE:
      if TC < 0 then Result := DPoly(TC_E1, TC) else Result := DPoly(TC_E2, TC);
  else
    if TC < 0 then Result := DPoly(TC_N1, TC) else Result := DPoly(TC_N2, TC);
  end;
end;

function TCTemp(T: TTCType; EmV: Double): Double;
var
  Lo, Hi, Mid, X, F, S: Double;
  k: Integer;
begin
  TCRange(T, Lo, Hi);
  if IsNan(EmV) then Exit(NaN);
  if (EmV < TCEmf(T, Lo)) or (EmV > TCEmf(T, Hi)) then Exit(NaN);
  { bisektion (referencefunktionen er monoton i området) + Newton-polering }
  for k := 1 to 60 do
  begin
    Mid := (Lo + Hi) / 2;
    if TCEmf(T, Mid) < EmV then Lo := Mid else Hi := Mid;
    if Hi - Lo < 1e-3 then Break;
  end;
  X := (Lo + Hi) / 2;
  for k := 1 to 8 do
  begin
    F := TCEmf(T, X) - EmV;
    S := TCSeebeck(T, X);
    if S <= 0 then Break;
    X := X - F / S;
    if Abs(F) < 1e-12 then Break;
  end;
  Result := X;
end;

function DefaultTC: TTCInput;
begin
  Result.TCType := ttK;
  Result.Direction := tdTempToEMF;
  Result.THotC := 400;
  Result.VMeasMV := 15.4;
  Result.TCJC := 25;
  Result.CJErrC := 0.5;
end;

function AnalyzeTC(const I: TTCInput): TTCResult;
var
  Lo, Hi, T, S25, E25: Double;
  k, n: Integer;
begin
  Result := Default(TTCResult);
  TCRange(I.TCType, Lo, Hi);
  Result.RangeLo := Lo;
  Result.RangeHi := Hi;
  if (I.TCJC < Lo) or (I.TCJC > Hi) or IsNan(I.TCJC) then
  begin
    Result.Msg := 'Koldloddestedets temperatur er uden for referencefunktionens område.';
    Exit;
  end;
  Result.ECJ := TCEmf(I.TCType, I.TCJC);
  if I.Direction = tdTempToEMF then
  begin
    if IsNan(I.THotC) or (I.THotC < Lo) or (I.THotC > Hi) then
    begin
      Result.Msg := Format('Temperaturen skal ligge mellem %.0f og %.0f °C.', [Lo, Hi]);
      Exit;
    end;
    Result.THotC := I.THotC;
    Result.EHot := TCEmf(I.TCType, I.THotC);
    Result.VMeas := Result.EHot - Result.ECJ;
  end
  else
  begin
    Result.VMeas := I.VMeasMV;
    Result.EHot := I.VMeasMV + Result.ECJ;
    Result.THotC := TCTemp(I.TCType, Result.EHot);
    if IsNan(Result.THotC) then
    begin
      Result.Msg := 'Spændingen svarer til en temperatur uden for referencefunktionens område.';
      Exit;
    end;
  end;
  Result.InRange := True;
  Result.SeebeckHot := 1e3 * TCSeebeck(I.TCType, Result.THotC);
  Result.SeebeckCJ := 1e3 * TCSeebeck(I.TCType, I.TCJC);
  { en fejl ΔT_cj i koldloddestedet giver ΔE = S_cj·ΔT_cj -> ΔT_varm = ΔE/S_varm }
  if Result.SeebeckHot > 0 then
    Result.THotErrFromCJ := I.CJErrC * Result.SeebeckCJ / Result.SeebeckHot
  else
    Result.THotErrFromCJ := NaN;
  { simpel lineær omregning med konstant Seebeck-koefficient ved T_kold }
  if Result.SeebeckCJ > 0 then
    Result.LinApproxErrC := (I.TCJC + Result.VMeas / (Result.SeebeckCJ * 1e-3)) - Result.THotC
  else
    Result.LinApproxErrC := NaN;
  n := 241;
  SetLength(Result.T, n); SetLength(Result.E, n); SetLength(Result.LinErr, n);
  S25 := TCSeebeck(I.TCType, I.TCJC);
  E25 := Result.ECJ;
  for k := 0 to n - 1 do
  begin
    T := Lo + (Hi - Lo) * k / (n - 1);
    Result.T[k] := T;
    Result.E[k] := TCEmf(I.TCType, T);
    if S25 > 0 then Result.LinErr[k] := I.TCJC + (Result.E[k] - E25) / S25 - T
    else Result.LinErr[k] := NaN;
  end;
  Result.OK := True;
end;

{ ============================================================ 4-20 mA }

function DefaultLoop: TLoopInput;
begin
  Result.VSupMin := 22.8;
  Result.VSupMax := 26.4;
  Result.VTxMin := 10.5;
  Result.ILow := 4e-3;
  Result.IHigh := 20e-3;
  Result.IFault := 22e-3;
  Result.LineLen := 300;
  Result.ROhmPerM := 0.0365;     { 0,5 mm² kobber ved 20 °C }
  Result.ROther := 0;
  Result.VADCFS := 2.5;
  Result.ADCBits := 16;
  Result.RShuntUser := 0;
end;

function AnalyzeLoop(const I: TLoopInput): TLoopResult;
var
  Rt, Ii, P: Double;
  k, n: Integer;
begin
  Result := Default(TLoopResult);
  if not ((I.VSupMin > 0) and (I.VSupMax >= I.VSupMin) and (I.VTxMin >= 0) and
     (I.ILow > 0) and (I.IHigh > I.ILow) and (I.IFault >= I.IHigh) and (I.LineLen >= 0) and
     (I.ROhmPerM >= 0) and (I.ROther >= 0) and (I.VADCFS > 0) and (I.ADCBits >= 4)) then
  begin
    Result.Msg := 'Kontrollér værdierne: V_s,max >= V_s,min > 0, 0 < I_lav < I_høj <= I_fejl, ' +
      'ADC fuld skala > 0.';
    Exit;
  end;
  Result.RLoopMax := (I.VSupMin - I.VTxMin) / I.IFault;
  Result.RLine := 2 * I.LineLen * I.ROhmPerM;
  Result.RShuntMax := Result.RLoopMax - Result.RLine - I.ROther;
  Result.RShuntIdeal := I.VADCFS / I.IFault;
  if I.RShuntUser > 0 then Result.RShunt := I.RShuntUser
  else Result.RShunt := ENextDown(Min(Result.RShuntIdeal, Max(Result.RShuntMax, 0)), esE96);
  if not (Result.RShunt > 0) then
  begin
    Result.Msg := 'Der er ingen spænding tilbage til en shunt: sløjfen er for lang eller ' +
      'forsyningen for lav.';
    Result.RShunt := 0;
  end;
  Result.VLow := I.ILow * Result.RShunt;
  Result.VHigh := I.IHigh * Result.RShunt;
  Result.VFault := I.IFault * Result.RShunt;
  Rt := Result.RLine + I.ROther + Result.RShunt;
  Result.ComplianceMargin := I.VSupMin - I.IFault * Rt - I.VTxMin;
  Result.PShuntMax := Sqr(I.IFault) * Result.RShunt;
  { transmitterens effekt er (V_s,max - I·R_t)·I; maksimum ved I = V/(2R_t) }
  Result.PTxMax := 0;
  n := 201;
  SetLength(Result.I, n);
  SetLength(Result.VTxAvail, n);
  for k := 0 to n - 1 do
  begin
    Ii := 3.6e-3 + (Max(I.IFault, 3.7e-3) - 3.6e-3) * k / (n - 1);
    Result.I[k] := Ii;
    Result.VTxAvail[k] := I.VSupMin - Ii * Rt;
    P := (I.VSupMax - Ii * Rt) * Ii;
    if P > Result.PTxMax then Result.PTxMax := P;
  end;
  if I.ROhmPerM > 0 then
    Result.LMax := (Result.RLoopMax - Result.RShunt - I.ROther) / (2 * I.ROhmPerM)
  else
    Result.LMax := Infinity;
  if Result.RShunt > 0 then
  begin
    Result.UALSB := 1e6 * I.VADCFS / Power(2, I.ADCBits) / Result.RShunt;
    Result.PctLSB := 100 * (Result.UALSB * 1e-6) / (I.IHigh - I.ILow);
  end
  else
  begin
    Result.UALSB := NaN;
    Result.PctLSB := NaN;
  end;
  Result.OK := Result.Msg = '';
end;

{ ============================================================ støj }

function DefaultNoise: TNoiseInput;
begin
  Result.R := 10e3;
  Result.TempC := 25;
  Result.EAmp := 8e-9;
  Result.IAmp := 0.5e-12;
  Result.FCorner := 10;
  Result.FLow := 0.1;
  Result.FHigh := 10;
  Result.FMod := 1e3;
  Result.Tau := 0.1;
  Result.Order := 2;
  Result.VSig := 1e-6;
end;

function LockInENBW(Tau: Double; Order: Integer): Double;
begin
  case Order of
    1: Result := 1 / (4 * Tau);
    2: Result := 1 / (8 * Tau);
    3: Result := 3 / (32 * Tau);
  else
    Result := 5 / (64 * Tau);
  end;
end;

function AnalyzeNoise(const I: TNoiseInput): TNoiseResult;
var
  W, Tk: Double;
  k, n: Integer;
const
  SettleFactor: array[1..4] of Double = (4.6, 6.6, 8.4, 10.0);  { til 99 % }
begin
  Result := Default(TNoiseResult);
  Tk := I.TempC + T0Kelvin;
  if not ((I.R >= 0) and (Tk > 0) and (I.EAmp >= 0) and (I.IAmp >= 0) and (I.FCorner >= 0) and
     (I.FLow > 0) and (I.FHigh > I.FLow) and (I.FMod > 0) and (I.Tau > 0) and
     (I.Order >= 1) and (I.Order <= 4)) then
  begin
    Result.Msg := 'Kræver R >= 0, 0 < f_L < f_H, f_m > 0, τ > 0 og filterorden 1-4.';
    Exit;
  end;
  Result.EJohnson := Sqrt(4 * KBoltzmann * Tk * I.R);
  W := 4 * KBoltzmann * Tk * I.R + Sqr(I.EAmp) + Sqr(I.IAmp * I.R);
  Result.EWhite := Sqrt(W);
  Result.VnJohnsonDC := Result.EJohnson * Sqrt(I.FHigh - I.FLow);
  Result.VnDC := Sqrt(W * ((I.FHigh - I.FLow) + I.FCorner * Ln(I.FHigh / I.FLow)));
  Result.Vn1fPart := Sqrt(W * I.FCorner * Ln(I.FHigh / I.FLow));
  Result.ENBW := LockInENBW(I.Tau, I.Order);
  Result.VnLockIn := Sqrt(W * (1 + I.FCorner / I.FMod) * Result.ENBW);
  if not (I.VSig > 0) then
  begin
    Result.SNRDC := NaN;
    Result.SNRLockIn := NaN;
  end
  else
  begin
    if Result.VnDC > 0 then Result.SNRDC := 20 * Log10(I.VSig / Result.VnDC)
    else Result.SNRDC := Infinity;
    if Result.VnLockIn > 0 then Result.SNRLockIn := 20 * Log10(I.VSig / Result.VnLockIn)
    else Result.SNRLockIn := Infinity;
  end;
  { forbedringen afhænger ikke af signalet }
  if (Result.VnDC > 0) and (Result.VnLockIn > 0) then
    Result.Improvement := 20 * Log10(Result.VnDC / Result.VnLockIn)
  else
    Result.Improvement := NaN;
  Result.Settle := SettleFactor[I.Order] * I.Tau;
  n := 241;
  SetLength(Result.F, n);
  SetLength(Result.Dens, n);
  for k := 0 to n - 1 do
  begin
    Result.F[k] := Power(10, Log10(Min(I.FLow, I.FMod) / 10) +
      (Log10(Max(I.FHigh, I.FMod) * 10) - Log10(Min(I.FLow, I.FMod) / 10)) * k / (n - 1));
    Result.Dens[k] := Sqrt(W * (1 + I.FCorner / Result.F[k]));
  end;
  Result.OK := True;
end;

{ --------------------------------------------------------- worst-case: NTC }

function Fin(const X: Double): Boolean; inline;
begin
  Result := not (IsNan(X) or IsInfinite(X));
end;

function NTCWorstCase(const I: TNTCInput; const R: TNTCResult; const S: TWCSettings): TNTCWorstCase;
var
  W: TNTCWorstCase;
  Tm, BetaT, T0K, RParN: Double;
  HasPar: Boolean;
  k, n: Integer;
  WR: TWCResult;

  { X = (R-faktor, β-faktor, R_serie [, R_par]); returnerer vist - sand temperatur }
  function FErr(const X: TDoubleDynArray; TempC: Double): Double;
  var
    Rn, Re, Ratio, Ri, Ti: Double;
  begin
    Rn := SHRes(R.A, R.B, R.C, Tm);
    if IsNan(Rn) or (Rn <= 0) then Exit(NaN);
    Rn := X[0] * Rn * SafeExp(BetaT * (X[1] - 1) * (1 / (Tm + T0Kelvin) - 1 / T0K));
    if IsNan(Rn) then Exit(NaN);
    Re := Rn;
    if HasPar then Re := Rn * X[3] / (Rn + X[3]);
    Ratio := X[2] / (X[2] + Re);
    { aflæsning med nominelle værdier }
    Ri := R.RSer * (1 - Ratio) / Ratio;
    if HasPar then
    begin
      if Ri >= RParN then Exit(NaN);
      Ri := Ri * RParN / (RParN - Ri);
    end;
    if IsNan(Ri) or (Ri <= 0) then Exit(NaN);
    Ti := SHTemp(R.A, R.B, R.C, Ri);
    Result := Ti - Tm;
  end;

begin
  W := Default(TNTCWorstCase);
  W.OK := False;
  if not R.OK then
  begin
    W.Msg := R.Msg;
    Exit(W);
  end;
  if not (Fin(I.NTCTolPct) and Fin(I.BetaTolPct) and (I.NTCTolPct >= 0) and
    (I.NTCTolPct < 50) and (I.BetaTolPct >= 0) and (I.BetaTolPct < 50)) then
  begin
    W.Msg := 'NTC-tolerancerne skal ligge i 0-50 %.';
    Exit(W);
  end;
  if I.Model = nmBeta then
  begin
    BetaT := I.Beta;
    T0K := I.T0C + T0Kelvin;
  end
  else
  begin
    BetaT := R.BetaEff;
    T0K := 25 + T0Kelvin;
  end;
  if not Fin(BetaT) then
  begin
    W.Msg := 'β kan ikke bestemmes.';
    Exit(W);
  end;
  RParN := R.RParUsed;
  HasPar := RParN > 0;
  WCAdd(W.Vars, WCVar('R_NTC', 1, I.NTCTolPct, 0));
  WCAdd(W.Vars, WCVar('β', 1, I.BetaTolPct, 0));
  WCAdd(W.Vars, WCRes('R_serie', R.RSer, S));
  if HasPar then WCAdd(W.Vars, WCRes('R_par', RParN, S));
  Tm := I.TEvalC;
  W.AtEval := WCAnalyze(W.Vars, S, @FErr);
  if not W.AtEval.OK then
  begin
    W.Msg := W.AtEval.Msg;
    Exit(W);
  end;
  n := 41;
  SetLength(W.T, n);
  SetLength(W.ErrLo, n);
  SetLength(W.ErrHi, n);
  W.ErrMax := 0;
  W.ErrMaxAt := I.TEvalC;
  for k := 0 to n - 1 do
  begin
    Tm := I.TMinC + (I.TMaxC - I.TMinC) * k / (n - 1);
    W.T[k] := Tm;
    WR := WCAnalyze(W.Vars, S, @FErr);
    if WR.OK then
    begin
      W.ErrLo[k] := WR.Min;
      W.ErrHi[k] := WR.Max;
      if Max(Abs(WR.Min), Abs(WR.Max)) > W.ErrMax then
      begin
        W.ErrMax := Max(Abs(WR.Min), Abs(WR.Max));
        W.ErrMaxAt := Tm;
      end;
    end
    else
    begin
      W.ErrLo[k] := NaN;
      W.ErrHi[k] := NaN;
    end;
  end;
  W.OK := True;
  Result := W;
end;

{ ======================================================================== }
{                       Fælles worst-case (Etape 15)                        }
{ ======================================================================== }

function BridgeWorstCase(const I: TBridgeInput; const S: TWCSettings; out Vars: TWCVarArray): TWCResult;
var
  Arms: array[0..3] of Boolean;   { True = fast kompletteringsmodstand }
  k: Integer;

  { X = de faste armes modstande (R0 nominelt); resultat: nul-ubalance [mV/V] ved ε = 0 }
  function F(const X: TDoubleDynArray; TempC: Double): Double;
  var
    R: array[0..3] of Double;
    RS, VB: Double;
    q, j: Integer;
  begin
    BridgeArms(I, 0, True, R[0], R[1], R[2], R[3], RS);
    j := 0;
    for q := 0 to 3 do
      if Arms[q] then
      begin
        R[q] := R[q] - I.R0 + X[j];
        Inc(j);
      end;
    Result := 1e3 * BridgeV(1, R[0], R[1], R[2], R[3], RS, VB);
  end;

begin
  Vars := nil;
  Result := Default(TWCResult);
  for k := 0 to 3 do Arms[k] := False;
  case I.Config of
    bcQuarter:
      begin
        Arms[0] := True; Arms[2] := True; Arms[3] := True;
      end;
    bcHalf:
      begin
        Arms[2] := True; Arms[3] := True;
      end;
  end;
  for k := 0 to 3 do
    if Arms[k] then WCAdd(Vars, WCRes(Format('R%d', [k + 1]), I.R0, S));
  if Length(Vars) = 0 then
  begin
    Result.Msg := 'Fuld bro: ingen faste kompletteringsmodstande.';
    Exit;
  end;
  if not ((I.R0 > 0) and (I.RLead >= 0)) then
  begin
    Result.Msg := 'Ugyldige brodata.';
    Exit;
  end;
  Result := WCAnalyze(Vars, S, @F);
end;

procedure LoopWorstCase(const I: TLoopInput; const R: TLoopResult; const S: TWCSettings;
  out Vars: TWCVarArray; out WMargin, WVFault: TWCResult);

  { X = (R_shunt, V_s,min); kablets kobber ved T (R/m angivet ved 20 °C) }
  function Eval(const X: TDoubleDynArray; TempC: Double; Which: Integer): Double;
  var
    J: TLoopInput;
    RR: TLoopResult;
  begin
    J := I;
    J.RShuntUser := X[0];
    J.VSupMin := X[1];
    if J.VSupMax < J.VSupMin then J.VSupMax := J.VSupMin;
    J.ROhmPerM := I.ROhmPerM * (1 + 0.00393 * (TempC - 20));
    RR := AnalyzeLoop(J);
    if not (RR.RShunt > 0) then Exit(NaN);
    if Which = 0 then Result := RR.ComplianceMargin else Result := RR.VFault;
  end;

  function FM(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := Eval(X, TempC, 0);
  end;

  function FV(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := Eval(X, TempC, 1);
  end;

begin
  Vars := nil;
  WMargin := Default(TWCResult);
  WVFault := Default(TWCResult);
  if not (R.RShunt > 0) then Exit;
  WCAdd(Vars, WCRes('R_shunt', R.RShunt, S));
  WCAdd(Vars, WCSupply('V_s,min', I.VSupMin, S));
  WMargin := WCAnalyze(Vars, S, @FM);
  WVFault := WCAnalyze(Vars, S, @FV);
end;

end.
