{ ============================================================================
  EE-Suite Pro  -  uEngine_Mod1_FilterOpAmp.pas
  Modul 1 (motor): Aktiv filtersyntese og op-amp applikationsbibliotek.

  Ingen afhængighed af LCL – kan bruges fra konsolprogrammer og tests.

  FILTERSYNTESE
  -------------
  1. Normaliseret lavpas-prototype (wc = 1 rad/s):
       Butterworth, Chebyshev I, Bessel (rødder af omvendt Bessel-polynomium,
       -3 dB-normaliseret), Inverse Chebyshev (Chebyshev II, -3 dB-norm.),
       Elliptic/Cauer (Orfanidis' Landen-metode med Jacobi-funktioner).
  2. Frekvenstransformation  LP->LP, LP->HP, LP->BP, LP->BS (analog).
  3. Opdeling i 1./2.-ordens sektioner (pol/nul-parring), valgfri Q-sortering.
  4. Forstærkningsfordeling (lige i dB) så samlet gain i referencepunktet
     svarer til ønsket gain.
  5. Komponentsyntese pr. trin i valgt topologi:
       Sallen-Key (LP1/HP1/LP2/HP2, gain via Rf/Rg, gain<1 via indgangsdeler)
       MFB (LP1/HP1/LP2/HP2/BP2, Deliyannis-Friend BP)
       State-Variable KHN (LP2/HP2/BP2/Notch med udgangssummer)
       Tow-Thomas (LP2/BP2 direkte, HP2/Notch via udgangssummer)
       Twin-T notch med bootstrap-Q (BS-sektioner hvor wz = w0)
  6. Analyse af det realiserede kredsløb via kompleks MNA (Modified Nodal
     Analysis) – med ideelle eller E-serie værdier, ideel eller GBW-begrænset
     op-amp. Samme netliste bruges til SPICE-eksport og BOM.
  7. Monte Carlo toleranceanalyse (uniform eller Gauss 3-sigma).

  OP-AMP BIBLIOTEK
  ----------------
  13 applikationer med fysiske formler (se OAAppCompute).
  ============================================================================ }
unit uEngine_Mod1_FilterOpAmp;

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}

interface

uses
  Classes, SysUtils, Math, Types, uComplex, fpjson,
  uCore_UnitParser, uCore_ESeries, uCore_DSP, uCore_Export, uCore_WorstCase;

type
  TFilterResponse = (frLowPass, frHighPass, frBandPass, frBandStop);
  TFilterApprox = (faButterworth, faChebyshev, faBessel, faInvChebyshev, faElliptic);
  TFilterTopology = (ftSallenKey, ftMFB, ftStateVariable, ftTowThomas);
  TNotchRealization = (nrTwinT, nrBiquad);
  TLockMode = (lmLockC, lmLockR);

  TSectionType = (stLP1, stHP1, stLP2, stHP2, stBP2, stNotch);

  TCircuitKind = (ckSK_LP1, ckSK_HP1, ckSK_LP2, ckSK_HP2,
    ckINV_LP1, ckINV_HP1, ckMFB_LP2, ckMFB_HP2, ckMFB_BP2,
    ckKHN, ckTowThomas, ckTwinT);

  TPartKind = (pkR, pkC, pkOpAmp);

  { En komponent i et trins netliste. Noder er heltal: 0 = GND,
    1 = trinindgang, 2 = trinudgang, >2 interne. }
  TPart = record
    Name: string;       { lokalt navn, fx 'R1' }
    Kind: TPartKind;
    N1, N2, N3: Integer; { R/C: N1-N2.  Op-amp: N1=+in, N2=-in, N3=out }
    Ideal: Double;      { eksakt beregnet værdi }
    Value: Double;      { realiseret (E-serie) værdi }
    Role: string;       { funktion, fx 'f0-bestemmende' }
  end;
  TPartArray = array of TPart;

  TFilterSection = record
    SType: TSectionType;
    W0: Double;         { pol-vinkelfrekvens [rad/s] }
    Q: Double;          { pol-Q (1.-orden: -1) }
    Wz: Double;         { nul-vinkelfrekvens for notch [rad/s] }
    K: Double;          { naturlig forstærkning (se SectionIdealSOS) }
    Circuit: TCircuitKind;
    Parts: TPartArray;
    NodeCount: Integer; { antal noder inkl. GND }
    NodeNames: array of string;
    OpAmps: Integer;
    Sign: Integer;      { +1 / -1 polaritet af realiseret kredsløb }
    Ideal: TSOSection;  { ideel overføringsfunktion inkl. polaritet }
    Realized: TSOSection; { tilpasset fra MNA med E-serie værdier }
    SynthErrDB: Double; { max |ideel netliste - ideel TF| i dB (selvtest) }
    PeakGainDB: Double; { kumuleret maks. gain ved trinets udgang }
    GBWRequired: Double;{ anbefalet min. GBW [Hz] }
    Notes: string;
  end;
  TFilterSectionArray = array of TFilterSection;

  TSupplyMode = (smDual, smSingle);
  TVRefMode = (vrHalf, vrMidSwing, vrOwn);

  TFilterSpec = record
    Response: TFilterResponse;
    Approx: TFilterApprox;
    Order: Integer;          { samlet orden (BP/BS: lige, 2..10) }
    Fc: Double;              { LP/HP: knækfrekvens [Hz] }
    F0: Double;              { BP/BS: centerfrekvens [Hz] }
    BW: Double;              { BP/BS: båndbredde [Hz] }
    RippleDB: Double;        { Chebyshev / Elliptic pasbånd-ripple }
    StopAttenDB: Double;     { Inv. Chebyshev / Elliptic stopbånd-dæmpning }
    GainDB: Double;          { ønsket pasbåndsforstærkning }
    Topology: TFilterTopology;
    NotchReal: TNotchRealization;
    LockMode: TLockMode;
    CBase: Double;           { låst C-værdi [F] }
    RBase: Double;           { låst R-værdi / gain-R [ohm] }
    RSeries: TESeries;
    CSeries: TESeries;
    RTolPct: Double;
    CTolPct: Double;
    QSort: Boolean;          { sortér trin efter stigende Q }
    GBW: Double;             { op-amp GBW [Hz] }
    AolDB: Double;           { op-amp DC open-loop gain [dB] }
    SlewRate: Double;        { [V/s] }
    SignalVpk: Double;       { forventet signalamplitude til SR-tjek [V] }
    UseGBW: Boolean;         { medtag GBW i realiseret kurve }
    MCIterations: Integer;
    MCGaussian: Boolean;
    FStart, FStop: Double;
    NPoints: Integer;
    SampleRate: Double;      { til digitale biquad-koefficienter i C-header }
    { --- forsyning, udgangssving og støj (Etape 13) --- }
    SupplyMode: TSupplyMode;
    VPos, VNeg: Double;      { forsyningsskinner [V]; enkelt forsyning: VNeg = 0 }
    VRefMode: TVRefMode;     { signalreference ved enkelt forsyning }
    VRefOwn: Double;
    OutHeadLo, OutHeadHi: Double; { udgangssving: afstand til nedre/øvre skinne [V] }
    CMHeadLo, CMHeadHi: Double;   { indgangs-CM: afstand til skinne [V], negativ = ud over }
    EnV: Double;             { op-amp spændingsstøj [V/rtHz] (hvid) }
    InA: Double;             { op-amp strømstøj [A/rtHz] (hvid) }
    FcEn, FcIn: Double;      { 1/f-hjørnefrekvenser [Hz] }
    TempC: Double;           { modstandstemperatur [°C] }
    NoiseAuto: Boolean;      { støjbånd = plotområdet }
    NoiseF1, NoiseF2: Double;
    RBias: Double;           { deler-/bias-modstand ved enkelt forsyning [ohm] }
    FLow: Double;            { laveste signalfrekvens (koblings-/afkoblings-C) [Hz] }
  end;

  TMCStats = record
    Count: Integer;
    RefGainMean, RefGainStd, RefGainMin, RefGainMax: Double; { dB }
    FcMean, FcStd, FcMin, FcMax: Double;                     { Hz (-3 dB / center) }
  end;

  TFilterDesign = record
    Spec: TFilterSpec;
    Valid: Boolean;
    ErrorText: string;
    Sections: TFilterSectionArray;
    ProtoPoles: TComplexArray;   { normaliserede prototype-poler (Im>=0) }
    ProtoZeros: TDoubleDynArray; { normaliserede nul-frekvenser (par ±j) }
    Freq: TDoubleDynArray;
    IdealResp: TFreqResponse;
    RealResp: TFreqResponse;
    StepT, StepIdeal, StepReal: TDoubleDynArray;
    MCFreq: TDoubleDynArray;              { frekvensgitter for MC }
    MCCurves: array of TDoubleDynArray;   { op til MCMaxCurves kurver }
    MCMinDB, MCMaxDB: TDoubleDynArray;    { envelope }
    MCStats: TMCStats;
    Warnings: TStringDynArray;
    TotalOpAmps: Integer;
  end;

const
  MCMaxCurves = 60;
  ResponseNames: array[TFilterResponse] of string =
    ('Lavpas (LP)', 'Højpas (HP)', 'Båndpas (BP)', 'Båndstop / Notch (BS)');
  ApproxNames: array[TFilterApprox] of string =
    ('Butterworth', 'Chebyshev I', 'Bessel', 'Inverse Chebyshev', 'Elliptic (Cauer)');
  TopologyNames: array[TFilterTopology] of string =
    ('Sallen-Key', 'Multiple Feedback (MFB)', 'State Variable (KHN)', 'Tow-Thomas Biquad');
  NotchRealNames: array[TNotchRealization] of string =
    ('Twin-T (bootstrap-Q)', 'Biquad (SVF/Tow-Thomas summer)');
  SectionTypeNames: array[TSectionType] of string =
    ('LP 1.o', 'HP 1.o', 'LP 2.o', 'HP 2.o', 'BP 2.o', 'Notch 2.o');
  CircuitNames: array[TCircuitKind] of string =
    ('Sallen-Key LP1 (RC + ikke-inv.)', 'Sallen-Key HP1 (CR + ikke-inv.)',
     'Sallen-Key LP2', 'Sallen-Key HP2',
     'Inverterende LP1', 'Inverterende HP1',
     'MFB LP2', 'MFB HP2', 'MFB BP2 (Deliyannis)',
     'State Variable KHN + summer', 'Tow-Thomas', 'Twin-T notch m. bootstrap');
  RippleChoices: array[0..4] of Double = (0.1, 0.5, 1.0, 2.0, 3.0);

{ ---- Spec & design ---- }
function DefaultFilterSpec: TFilterSpec;
function ValidateSpec(const S: TFilterSpec; out Msg: string): Boolean;
function DesignFilter(const Spec: TFilterSpec): TFilterDesign;
{ Kører Monte Carlo på et eksisterende design (fylder MC-felterne). }
procedure RunMonteCarlo(var D: TFilterDesign; Seed: LongInt = 12345);

{ ---- Prototyper (eksponeret for test) ---- }
procedure PrototypeLP(Approx: TFilterApprox; N: Integer; RippleDB, StopDB: Double;
  out Poles: TComplexArray; out Zeros: TDoubleDynArray);

{ ---- Analyse ---- }
function SectionIdealSOS(const Sec: TFilterSection): TSOSection;
function SectionEvalMNA(const Sec: TFilterSection; const Values: TDoubleDynArray;
  const SV: Complex; const OpAmpGain: Complex): Complex;
function OpAmpGainAt(const SV: Complex; const GBW, AolDB: Double; UseGBW: Boolean): Complex;
function SectionPartValues(const Sec: TFilterSection; UseIdeal: Boolean): TDoubleDynArray;

{ ---- Eksport ---- }
{ Global komponentreference (R101, C203, U301 ...) og SPICE-nodenavn }
function FilterPartRef(const D: TFilterDesign; SecIdx, PartIdx: Integer): string;
function FilterNodeName(const D: TFilterDesign; SecIdx, Node: Integer): string;
procedure FilterBuildBOM(const D: TFilterDesign; var L: TBOMList);
procedure FilterBuildSpice(const D: TFilterDesign; N: TSpiceNetlist);
procedure FilterBuildCHeader(const D: TFilterDesign; H: TCHeaderWriter);
function FilterSummaryText(const D: TFilterDesign): string;

{ ---- Forsyning, udgangssving og støj (Etape 13) ---- }
type
  TFRNode = record
    Sec: Integer;
    Ref: string;        { fx 'U101' }
    What: string;       { 'udgang' eller '+indgang' }
    IsCM: Boolean;
    MaxGain: Double;    { maks. |V_node / V_in| over plotområdet }
    FMax: Double;       { frekvens for maks. }
    DCGain: Double;     { |V_node / V_in| ved DC }
    LimitVpk: Double;   { maks. indgangsamplitude før klipning i noden }
  end;
  TFRContrib = record
    Ref: string;
    Kind: string;
    Rms: Double;        { bidrag til udgangsstøj i støjbåndet [Vrms] }
  end;
  TFilterRobust = record
    Valid: Boolean;
    Msg: string;
    VRef, OutLo, OutHi, CMLo, CMHi: Double;
    Nodes: array of TFRNode;
    MaxInVpk: Double;   { maks. indgangsamplitude uden klipning }
    LimitIdx: Integer;  { begrænsende node }
    GRef: Double;       { pasbåndsgain (lineær) }
    MaxOutVpk: Double;  { tilsvarende udgangsamplitude i pasbåndet }
    InputDCCoupled: Boolean;
    PSDFreq, PSDTot, PSDR, PSDEn, PSDIn: TDoubleDynArray; { udgang [V/rtHz] }
    F1, F2: Double;
    NoiseRms, NoiseRmsR, NoiseRmsEn, NoiseRmsIn: Double;
    Contribs: array of TFRContrib;
    SigOutVpk, SNRdB, DRdB: Double;
    CDec, CIn, CDecE, CInE: Double;
    Warnings: TStringDynArray;
  end;

const
  SupplyModeNames: array[TSupplyMode] of string = ('Dobbelt (±)', 'Enkelt (V+ og GND)');
  VRefModeNames: array[TVRefMode] of string =
    ('V+/2', 'Midt i udgangssvinget', 'Egen værdi');

function ValidateRobustSpec(const S: TFilterSpec; out Msg: string): Boolean;
function FilterVRef(const S: TFilterSpec): Double;
function AnalyzeFilterRobust(const D: TFilterDesign): TFilterRobust;
function FilterRobustText(const D: TFilterDesign; const R: TFilterRobust): string;

{ ---- Fælles worst-case (Etape 15) ---- }
type
  TFilterWC = record
    OK: Boolean;
    Msg: string;
    RefF: Double;
    Vars: TWCVarArray;            { alle R og C (E-serie-værdier), FilterPartRef-navne }
    Gain: TWCResult;              { |H| ved referencefrekvensen [dB] }
    Fc: TWCResult;                { -3 dB-frekvens / centerfrekvens [Hz] }
  end;

{ worst-case over R- og C-tolerance + TK (T_min..T_max). Gain: alle hjørner op til
  WCMaxFull dele; f_c: fortegnsmetoden (gitter på ~200 punkter, log-interpoleret). }
function FilterWorstCase(const D: TFilterDesign; const S: TWCSettings): TFilterWC;
function FilterWorstCaseText(const D: TFilterDesign; const W: TFilterWC; const S: TWCSettings): string;

{ ---- JSON ---- }
procedure SpecToJSON(const S: TFilterSpec; Obj: TJSONObject);
function SpecFromJSON(Obj: TJSONObject): TFilterSpec;

{ ======================== ORDENSBEREGNING (tolerance-skema) ============== }
type
  { Hvor den overskydende margin lægges, når N er rundet op til et heltal }
  TOrderMargin = (omPassExact, omStopExact, omMiddle);

  TOrderReq = record
    Response: TFilterResponse;
    ApDB: Double;            { maks. dæmpning i pasbåndet (ripple) [dB] }
    AsDB: Double;            { min. dæmpning i stopbåndet [dB] }
    Fp, Fs: Double;          { LP/HP: pasbånds- og stopbåndskant [Hz] }
    Fp1, Fp2: Double;        { BP/BS: pasbåndskanter [Hz] (BS: ydre) }
    Fs1, Fs2: Double;        { BP/BS: stopbåndskanter [Hz] (BS: indre) }
    Margin: TOrderMargin;
  end;

  TOrderResult = record
    Approx: TFilterApprox;
    Feasible: Boolean;       { kan opfyldes med orden <= 10 }
    NExact: Double;          { analytisk (ikke-afrundet) prototypeorden; NaN for Bessel }
    NProto: Integer;         { prototype-orden (LP-ækvivalent) }
    Order: Integer;          { orden i designfeltet (BP/BS: 2*NProto) }
    Selectivity: Double;     { Omega_s = normaliseret stopbånd/pasbånd-forhold }
    Fc, F0, BW: Double;      { værdier i programmets egen konvention }
    AttFp, AttFs: Double;    { opnået dæmpning ved værste pas-/stopkant [dB] }
    Msg: string;
  end;
  TOrderResultArray = array[TFilterApprox] of TOrderResult;

const
  OrderMarginNames: array[TOrderMargin] of string =
    ('Pasbånd præcist', 'Stopbånd præcist', 'Midt imellem');
  OrderMaxLP = 10;   { LP/HP: maks. orden }
  OrderMaxProtoBPBS = 5; { BP/BS: maks. prototype-orden (samlet 10) }

function DefaultOrderReq: TOrderReq;
function ValidateOrderReq(const R: TOrderReq; out Msg: string): Boolean;
{ Normaliseret selektivitet Omega_s (>1). For BP/BS findes også den
  centerfrekvens F0, der giver størst Omega_s (geometrisk optimum). }
function OrderSelectivity(const R: TOrderReq; out F0: Double): Double;
{ Lærebogsformlerne (reel N før oprunding). Bessel: NaN (ingen lukket form). }
function OrderAnalytic(Approx: TFilterApprox; ApDB, AsDB, OmegaS: Double): Double;
{ Mindste orden for én approksimation, verificeret numerisk på programmets
  egne prototyper, inkl. fc/f0/BW der skal stå i designfelterne. }
function EstimateOrder(const R: TOrderReq; Approx: TFilterApprox): TOrderResult;
function EstimateAllOrders(const R: TOrderReq): TOrderResultArray;
{ Dæmpning [dB] af en LP-prototype ved normaliseret frekvens w, relativt
  til maksimum i pasbåndet. }
function ProtoAttenDB(Approx: TFilterApprox; N: Integer; ApDB, AsDB, W: Double): Double;
function OrderReportText(const R: TOrderReq; const Res: TOrderResultArray): string;
procedure OrderReqToJSON(const R: TOrderReq; Obj: TJSONObject);
function OrderReqFromJSON(Obj: TJSONObject): TOrderReq;

{ ============================ OP-AMP BIBLIOTEK ============================ }
type
  TOAApp = (oaInverting, oaNonInverting, oaSumming, oaDifference, oaInAmp,
    oaTIA, oaCurrentSense, oaHowland, oaRectifier, oaPeakDetector,
    oaComparator, oaNoise, oaRiso);

  TOAParam = record
    Key: string;
    Caption: string;
    UnitStr: string;
    Value: Double;
  end;
  TOAParamArray = array of TOAParam;

  TOAResult = record
    Caption: string;
    Value: Double;
    UnitStr: string;
    Note: string;
  end;
  TOAResultArray = array of TOAResult;

  TOAOutput = record
    Results: TOAResultArray;
    Notes: string;
    CurveTitle: string;
    CurveYLabel: string;
    CurveF: TDoubleDynArray;   { Hz }
    CurveY: TDoubleDynArray;   { dB eller anden enhed }
    Curve2Title: string;
    Curve2Y: TDoubleDynArray;
  end;

const
  OAAppNames: array[TOAApp] of string = (
    'Inverterende forstærker',
    'Ikke-inverterende forstærker',
    'Summationsforstærker (3 indgange)',
    'Differensforstærker (CMRR ved tolerance)',
    '3-op-amp instrumenteringsforstærker',
    'Transimpedans (TIA) – fotodiode, Cf & fasemargin',
    'Strømmåling – low-side / high-side',
    'Howland strømpumpe',
    'Præcisionsensretter (halv/hel-bølge)',
    'Peak detector / Sample & Hold',
    'Asymmetrisk komparator m. hysterese',
    'Integreret støj (µV RMS)',
    'Kapacitiv last – R_iso kompensation');

function OAAppDefaultParams(App: TOAApp): TOAParamArray;
function OAAppDescription(App: TOAApp): string;
function OAAppCompute(App: TOAApp; const P: TOAParamArray; RSeries: TESeries): TOAOutput;
function OAParam(const P: TOAParamArray; const Key: string; const Default: Double = 0): Double;

implementation

const
  BoltzmannK = 1.380649e-23;
  OpAmpIdealGain = 1e8;

{ ======================================================================== }
{                        Kompleks hjælp og elliptiske funktioner           }
{ ======================================================================== }

function CAsin(const Z: Complex): Complex;
{ asin(z) = -j * ln( j z + sqrt(1 - z^2) ) }
var
  JZ: Complex;
begin
  JZ := cinit(-Z.im, Z.re);
  Result := cln(JZ + csqrt(1.0 - Z * Z));
  Result := cinit(Result.im, -Result.re);
end;

function LandenSeq(K: Double; KC: Double = -1): TDoubleDynArray;
{ Faldende Landen-sekvens: v(n) = ( k(n-1) / (1 + k_komplement(n-1)) )^2.
  Komplementet føres med eksakt: k(n) = (1 - k'(n-1))/(1 + k'(n-1)) og
  k'(n) = 2·sqrt(k'(n-1))/(1 + k'(n-1)). KC >= 0 giver k' direkte; det er
  nødvendigt, når k ligger meget tæt på 1 (k' < 1e-6, fx elliptiske filtre
  med over ca. 100 dB stopbåndsdæmpning), hvor sqrt(1 - k²) mister cifre. }
var
  N: Integer;
begin
  Result := nil;
  N := 0;
  if KC < 0 then KC := Sqrt((1.0 - K) * (1.0 + K));
  while (K > 1e-16) and (N < 20) do
  begin
    K := (1.0 - KC) / (1.0 + KC);
    KC := 2.0 * Sqrt(KC) / (1.0 + KC);
    SetLength(Result, N + 1);
    Result[N] := K;
    Inc(N);
  end;
end;

{ cd(u*K(k), k) med u i enheder af kvart-perioden }
function CDE(const U: Complex; K: Double): Complex;
var
  V: TDoubleDynArray;
  N: Integer;
begin
  V := LandenSeq(K);
  Result := ccos(U * (Pi / 2));
  for N := High(V) downto 0 do
    Result := (1.0 + V[N]) * Result / (1.0 + V[N] * Result * Result);
end;

{ sn(u*K(k), k); KC = k' hvis kendt præcist (ellers -1) }
function SNE(const U: Complex; K: Double; KC: Double = -1): Complex;
var
  V: TDoubleDynArray;
  N: Integer;
begin
  V := LandenSeq(K, KC);
  Result := csin(U * (Pi / 2));
  for N := High(V) downto 0 do
    Result := (1.0 + V[N]) * Result / (1.0 + V[N] * Result * Result);
end;

{ invers af SNE: u så sne(u,k) = w }
function ASNE(const W: Complex; K: Double): Complex;
var
  V: TDoubleDynArray;
  N: Integer;
  V1: Double;
  X: Complex;
begin
  V := LandenSeq(K);
  X := W;
  for N := 0 to High(V) do
  begin
    if N = 0 then V1 := K else V1 := V[N - 1];
    X := X / (1.0 + csqrt(1.0 - X * X * (V1 * V1))) * (2.0 / (1.0 + V[N]));
  end;
  Result := CAsin(X) * (2.0 / Pi);
end;

{ Løs gradligningen for elliptiske filtre: givet N og k1 = ep/es, find k. }
function EllipDeg(N: Integer; K1: Double): Double;
var
  L, i: Integer;
  K1p, Kp, Prod, Ui: Double;
begin
  L := N div 2;
  K1p := Sqrt(1.0 - K1 * K1);
  Prod := 1.0;
  for i := 1 to L do
  begin
    Ui := (2.0 * i - 1.0) / N;
    Prod := Prod * SNE(cinit(Ui, 0), K1p, K1).re;
  end;
  Kp := IntPower(K1p, N) * IntPower(Prod, 4);
  Result := Sqrt(1.0 - Kp * Kp);
end;

{ ======================================================================== }
{                              Prototyper                                   }
{ ======================================================================== }

procedure AddPole(var P: TComplexArray; const Z: Complex);
var
  N: Integer;
  Q: Complex;
begin
  Q := Z;
  if Q.im < 0 then Q := cong(Q);
  if Abs(Q.im) < 1e-12 * Max(1.0, cmod(Q)) then Q.im := 0;
  N := Length(P);
  SetLength(P, N + 1);
  P[N] := Q;
end;

procedure AddZero(var Z: TDoubleDynArray; W: Double);
var
  N: Integer;
begin
  N := Length(Z);
  SetLength(Z, N + 1);
  Z[N] := Abs(W);
end;

{ |H(jw)|^2 for normaliseret LP-prototype (DC-gain 1) }
function ProtoMag2(const Poles: TComplexArray; const Zeros: TDoubleDynArray; W: Double): Double;
var
  i: Integer;
  H: Complex;
  S: Complex;
begin
  S := cinit(0, W);
  H := 1.0;
  for i := 0 to High(Poles) do
  begin
    if Poles[i].im = 0 then
      H := H * ((-Poles[i].re) / (S - Poles[i]))
    else
      H := H * ((Poles[i] * cong(Poles[i])) / ((S - Poles[i]) * (S - cong(Poles[i]))));
  end;
  for i := 0 to High(Zeros) do
    H := H * ((S * S + Zeros[i] * Zeros[i]) / (Zeros[i] * Zeros[i]));
  Result := Sqr(cmod(H));
end;

{ Skalerer prototype så |H| = -3.0103 dB ved w = 1 }
procedure NormalizeTo3dB(var Poles: TComplexArray; var Zeros: TDoubleDynArray);
var
  Lo, Hi, Mid: Double;
  i, It: Integer;
begin
  Lo := 1e-3;
  Hi := 1e-3;
  { find første w med |H|^2 < 0.5 }
  while (ProtoMag2(Poles, Zeros, Hi) > 0.5) and (Hi < 1e4) do
  begin
    Lo := Hi;
    Hi := Hi * 1.05;
  end;
  for It := 1 to 200 do
  begin
    Mid := Sqrt(Lo * Hi);
    if ProtoMag2(Poles, Zeros, Mid) > 0.5 then Lo := Mid else Hi := Mid;
  end;
  Mid := Sqrt(Lo * Hi);
  for i := 0 to High(Poles) do Poles[i] := Poles[i] / Mid;
  for i := 0 to High(Zeros) do Zeros[i] := Zeros[i] / Mid;
end;

procedure PrototypeLP(Approx: TFilterApprox; N: Integer; RippleDB, StopDB: Double;
  out Poles: TComplexArray; out Zeros: TDoubleDynArray);
var
  k, L, i: Integer;
  Theta, Eps, A, EpsP, EpsS, K1, KK, Ui: Double;
  P: Complex;
  BP: TPoly;
  R: TComplexArray;
  V0, Zeta: Complex;
  Fact: Double;
begin
  Poles := nil;
  Zeros := nil;
  case Approx of
    faButterworth:
      for k := 1 to N do
      begin
        Theta := Pi * (2 * k + N - 1) / (2 * N);
        P := cinit(Cos(Theta), Sin(Theta));
        if P.im >= -1e-12 then AddPole(Poles, P);
      end;

    faChebyshev:
      begin
        Eps := Sqrt(Power(10, RippleDB / 10) - 1);
        A := ArcSinH(1 / Eps) / N;
        for k := 1 to N do
        begin
          Theta := Pi * (2 * k - 1) / (2 * N);
          P := cinit(-Sinh(A) * Sin(Theta), Cosh(A) * Cos(Theta));
          if P.im >= -1e-12 then AddPole(Poles, P);
        end;
      end;

    faBessel:
      begin
        { Omvendt Bessel-polynomium: a_k = (2N-k)! / (2^(N-k) k! (N-k)!) }
        SetLength(BP, N + 1);
        for k := 0 to N do
        begin
          Fact := 1.0;
          for i := N - k + 1 to 2 * N - k do Fact := Fact * i;   { (2N-k)!/(N-k)! }
          for i := 2 to k do Fact := Fact / i;                    { /k! }
          BP[k] := Fact / IntPower(2, N - k);
        end;
        R := PolyRoots(BP);
        for i := 0 to High(R) do
          if R[i].im >= -1e-9 then AddPole(Poles, R[i]);
        NormalizeTo3dB(Poles, Zeros);
      end;

    faInvChebyshev:
      begin
        Eps := 1.0 / Sqrt(Power(10, StopDB / 10) - 1);
        A := ArcSinH(1 / Eps) / N;
        for k := 1 to N do
        begin
          Theta := Pi * (2 * k - 1) / (2 * N);
          P := cinit(-Sinh(A) * Sin(Theta), Cosh(A) * Cos(Theta));
          if P.im >= -1e-12 then
            AddPole(Poles, 1.0 / P);
          if (P.im > 1e-12) and (Abs(Cos(Theta)) > 1e-12) then
            AddZero(Zeros, 1.0 / Cos(Theta));
        end;
        NormalizeTo3dB(Poles, Zeros);
      end;

    faElliptic:
      begin
        EpsP := Sqrt(Power(10, RippleDB / 10) - 1);
        EpsS := Sqrt(Power(10, StopDB / 10) - 1);
        K1 := EpsP / EpsS;
        KK := EllipDeg(N, K1);
        L := N div 2;
        { v0 = -j * asne(j/ep, k1) / N  (reel værdi) }
        V0 := ASNE(cinit(0, 1 / EpsP), K1);
        V0 := cinit(V0.im, -V0.re) / N;
        for i := 1 to L do
        begin
          Ui := (2.0 * i - 1.0) / N;
          Zeta := CDE(cinit(Ui, 0), KK);
          AddZero(Zeros, 1.0 / (KK * Zeta.re));
          { p = j * cde(ui - j v0, k) }
          P := CDE(cinit(Ui, 0) - cinit(-V0.im, V0.re), KK);
          P := cinit(-P.im, P.re);
          if P.re > 0 then P := -cong(P);
          AddPole(Poles, P);
        end;
        if Odd(N) then
        begin
          { p0 = j * sne(j v0, k) }
          P := SNE(cinit(-V0.im, V0.re), KK);
          P := cinit(-P.im, P.re);
          P.im := 0;
          if P.re > 0 then P.re := -P.re;
          AddPole(Poles, P);
        end;
      end;
  end;
end;

{ ======================================================================== }
{                       Transformation og sektionering                      }
{ ======================================================================== }

type
  TRawSection = record
    SType: TSectionType;
    W0, Q, Wz: Double;
  end;
  TRawSectionArray = array of TRawSection;

procedure AddRaw(var A: TRawSectionArray; ST: TSectionType; W0, Q, Wz: Double);
var
  N: Integer;
begin
  N := Length(A);
  SetLength(A, N + 1);
  A[N].SType := ST;
  A[N].W0 := W0;
  A[N].Q := Q;
  A[N].Wz := Wz;
end;

function PairW0Q(const P: Complex; out W0, Q: Double): Boolean;
begin
  W0 := cmod(P);
  if P.re < 0 then Q := W0 / (-2.0 * P.re) else Q := 1e6;
  Result := True;
end;

{ Fordeler nul-frekvenser på pol-par: hvert nul tildeles det resterende
  pol-par med nærmeste w0 (log-afstand), startende med højeste Q-pol. }
procedure AssignZeros(var Secs: TRawSectionArray; const ZList: TDoubleDynArray);
var
  Used: array of Boolean;
  Order: array of Integer;
  i, j, Best, Tmp: Integer;
  BestD, Dd: Double;
  ZUsed: array of Boolean;
begin
  SetLength(Used, Length(Secs));
  SetLength(ZUsed, Length(ZList));
  for i := 0 to High(Used) do Used[i] := False;
  for i := 0 to High(ZUsed) do ZUsed[i] := False;
  { sorter sektioner efter faldende Q }
  SetLength(Order, Length(Secs));
  for i := 0 to High(Order) do Order[i] := i;
  for i := 0 to High(Order) - 1 do
    for j := i + 1 to High(Order) do
      if Secs[Order[j]].Q > Secs[Order[i]].Q then
      begin
        Tmp := Order[i]; Order[i] := Order[j]; Order[j] := Tmp;
      end;
  for i := 0 to High(Order) do
  begin
    if Secs[Order[i]].SType in [stLP1, stHP1] then Continue;
    Best := -1;
    BestD := MaxDouble;
    for j := 0 to High(ZList) do
      if not ZUsed[j] then
      begin
        Dd := Abs(Ln(ZList[j] / Secs[Order[i]].W0));
        if Dd < BestD then
        begin
          BestD := Dd;
          Best := j;
        end;
      end;
    if Best >= 0 then
    begin
      ZUsed[Best] := True;
      Secs[Order[i]].SType := stNotch;
      Secs[Order[i]].Wz := ZList[Best];
    end;
  end;
end;

function BuildRawSections(const Spec: TFilterSpec; const Poles: TComplexArray;
  const Zeros: TDoubleDynArray): TRawSectionArray;
var
  Wc, W0c, B, W0, Q: Double;
  i: Integer;
  P, Disc, R1, R2: Complex;
  ZList: TDoubleDynArray;
  RealPend: array of Double;
  Za, Zb, Dz: Double;

  procedure AddRealPole(const RP: Double);
  begin
    SetLength(RealPend, Length(RealPend) + 1);
    RealPend[High(RealPend)] := RP;
  end;

  procedure FlushRealPoles(ST1, ST2: TSectionType);
  { Reelle poler: parvis til 2.-ordens sektion (Q<0.5), rest som 1.-orden }
  var
    j: Integer;
    a, b: Double;
  begin
    j := 0;
    while j + 1 <= High(RealPend) do
    begin
      a := -RealPend[j];
      b := -RealPend[j + 1];
      AddRaw(Result, ST2, Sqrt(a * b), Sqrt(a * b) / (a + b), 0);
      Inc(j, 2);
    end;
    if j = High(RealPend) then
      AddRaw(Result, ST1, -RealPend[j], -1, 0);
    RealPend := nil;
  end;

begin
  Result := nil;
  RealPend := nil;
  ZList := nil;
  case Spec.Response of
    frLowPass:
      begin
        Wc := TwoPi * Spec.Fc;
        for i := 0 to High(Poles) do
          if Poles[i].im = 0 then
            AddRaw(Result, stLP1, -Poles[i].re * Wc, -1, 0)
          else
          begin
            PairW0Q(Poles[i], W0, Q);
            AddRaw(Result, stLP2, W0 * Wc, Q, 0);
          end;
        SetLength(ZList, Length(Zeros));
        for i := 0 to High(Zeros) do ZList[i] := Zeros[i] * Wc;
        AssignZeros(Result, ZList);
      end;

    frHighPass:
      begin
        Wc := TwoPi * Spec.Fc;
        for i := 0 to High(Poles) do
          if Poles[i].im = 0 then
            AddRaw(Result, stHP1, Wc / (-Poles[i].re), -1, 0)
          else
          begin
            P := Wc / Poles[i];
            PairW0Q(P, W0, Q);
            AddRaw(Result, stHP2, W0, Q, 0);
          end;
        SetLength(ZList, Length(Zeros));
        for i := 0 to High(Zeros) do ZList[i] := Wc / Zeros[i];
        AssignZeros(Result, ZList);
      end;

    frBandPass:
      begin
        W0c := TwoPi * Spec.F0;
        B := TwoPi * Spec.BW;
        for i := 0 to High(Poles) do
        begin
          P := Poles[i];
          Disc := csqrt(P * P * (B * B) - 4.0 * W0c * W0c);
          R1 := (P * B + Disc) / 2.0;
          R2 := (P * B - Disc) / 2.0;
          if P.im = 0 then
          begin
            if Abs(R1.im) > 1e-9 * cmod(R1) then
            begin
              PairW0Q(R1, W0, Q);
              AddRaw(Result, stBP2, W0, Q, 0);
            end
            else
            begin
              AddRealPole(R1.re);
              AddRealPole(R2.re);
            end;
          end
          else
          begin
            PairW0Q(R1, W0, Q);
            AddRaw(Result, stBP2, W0, Q, 0);
            PairW0Q(R2, W0, Q);
            AddRaw(Result, stBP2, W0, Q, 0);
          end;
        end;
        FlushRealPoles(stLP1, stBP2);
        for i := 0 to High(Zeros) do
        begin
          Dz := Sqrt(Sqr(Zeros[i] * B) + 4 * W0c * W0c);
          Za := (Zeros[i] * B + Dz) / 2;
          Zb := (Dz - Zeros[i] * B) / 2;
          SetLength(ZList, Length(ZList) + 2);
          ZList[High(ZList) - 1] := Za;
          ZList[High(ZList)] := Zb;
        end;
        AssignZeros(Result, ZList);
      end;

    frBandStop:
      begin
        W0c := TwoPi * Spec.F0;
        B := TwoPi * Spec.BW;
        for i := 0 to High(Poles) do
        begin
          P := Poles[i];
          Disc := csqrt(B * B - 4.0 * P * P * (W0c * W0c));
          R1 := (B + Disc) / (2.0 * P);
          R2 := (B - Disc) / (2.0 * P);
          if P.im = 0 then
          begin
            if Abs(R1.im) > 1e-9 * cmod(R1) then
            begin
              PairW0Q(R1, W0, Q);
              AddRaw(Result, stNotch, W0, Q, W0c);
            end
            else
            begin
              AddRealPole(R1.re);
              AddRealPole(R2.re);
            end;
          end
          else
          begin
            PairW0Q(R1, W0, Q);
            AddRaw(Result, stNotch, W0, Q, W0c);
            PairW0Q(R2, W0, Q);
            AddRaw(Result, stNotch, W0, Q, W0c);
          end;
        end;
        FlushRealPoles(stLP1, stNotch);
        for i := 0 to High(Result) do
          if (Result[i].SType = stNotch) and (Result[i].Wz = 0) then
            Result[i].Wz := W0c;
        { Sektioner er allerede notch med wz = w0c. Prototype-nuller
          (InvCheb/Elliptic) giver nye par, som erstatter w0c-nuller. }
        if Length(Zeros) > 0 then
        begin
          for i := 0 to High(Zeros) do
          begin
            Dz := Sqrt(B * B + 4 * Sqr(Zeros[i] * W0c));
            Za := (Dz + B) / (2 * Zeros[i]);
            Zb := (Dz - B) / (2 * Zeros[i]);
            SetLength(ZList, Length(ZList) + 2);
            ZList[High(ZList) - 1] := Za;
            ZList[High(ZList)] := Zb;
          end;
          { Resterende (N - 2L) nul-par ligger ved w0c }
          while Length(ZList) < Length(Result) do
          begin
            SetLength(ZList, Length(ZList) + 1);
            ZList[High(ZList)] := W0c;
          end;
          for i := 0 to High(Result) do
            Result[i].SType := stBP2;  { midlertidigt: tildel nuller igen }
          AssignZeros(Result, ZList);
        end;
      end;
  end;
end;

{ ======================================================================== }
{                       Ideelle sektions-overføringsfunktioner              }
{ ======================================================================== }

function NotchNorm(const Sec: TFilterSection): Double;
begin
  if (Sec.Wz > 0) and (Sec.Wz >= Sec.W0) then
    Result := Sqr(Sec.W0 / Sec.Wz)
  else
    Result := 1.0;
end;

function UnsignedSOS(const Sec: TFilterSection): TSOSection;
var
  W0, Q, K, Nf: Double;
begin
  W0 := Sec.W0;
  Q := Sec.Q;
  K := Sec.K;
  case Sec.SType of
    stLP1: Result := MakeSOS(0, 0, K * W0, 0, 1, W0);
    stHP1: Result := MakeSOS(0, K, 0, 0, 1, W0);
    stLP2: Result := MakeSOS(0, 0, K * W0 * W0, 1, W0 / Q, W0 * W0);
    stHP2: Result := MakeSOS(K, 0, 0, 1, W0 / Q, W0 * W0);
    stBP2: Result := MakeSOS(0, K * W0 / Q, 0, 1, W0 / Q, W0 * W0);
    stNotch:
      begin
        Nf := NotchNorm(Sec);
        Result := MakeSOS(K * Nf, 0, K * Nf * Sec.Wz * Sec.Wz, 1, W0 / Q, W0 * W0);
      end;
  end;
end;

function SectionIdealSOS(const Sec: TFilterSection): TSOSection;
begin
  Result := UnsignedSOS(Sec);
  if Sec.Sign < 0 then
  begin
    Result.b0 := -Result.b0;
    Result.b1 := -Result.b1;
    Result.b2 := -Result.b2;
  end;
end;

function SOSGainDC(const S: TSOSection): Double;
begin
  if S.a0 <> 0 then Result := S.b0 / S.a0 else Result := 0;
end;

function SOSGainInf(const S: TSOSection): Double;
begin
  if S.a2 <> 0 then Result := S.b2 / S.a2
  else if S.a1 <> 0 then Result := S.b1 / S.a1
  else Result := 0;
end;

{ Samlet |H| i filterets referencepunkt }
function ReferenceGain(const Spec: TFilterSpec; const Sec: TSOSArray): Double;
var
  i: Integer;
begin
  Result := 1.0;
  case Spec.Response of
    frLowPass, frBandStop:
      for i := 0 to High(Sec) do Result := Result * SOSGainDC(Sec[i]);
    frHighPass:
      for i := 0 to High(Sec) do Result := Result * SOSGainInf(Sec[i]);
    frBandPass:
      Result := cmod(CascadeEvalF(Sec, Spec.F0));
  end;
  Result := Abs(Result);
end;

function ReferenceFreq(const Spec: TFilterSpec): Double;
begin
  case Spec.Response of
    frLowPass: Result := Spec.Fc * 1e-3;
    frHighPass: Result := Spec.Fc * 1e3;
    frBandPass: Result := Spec.F0;
    frBandStop: Result := Spec.F0 * 1e-3;
  end;
end;

{ ======================================================================== }
{                                   MNA                                     }
{ ======================================================================== }

type
  TCMatrix = array of array of Complex;
  TCVector = array of Complex;

function SolveComplex(var A: TCMatrix; var B: TCVector; N: Integer): Boolean;
{ Gauss-elimination med delvis pivotering. Løsning i B. }
var
  i, j, k, P: Integer;
  MaxV, V: Double;
  F, T: Complex;
  RowT: array of Complex;
begin
  Result := False;
  for k := 0 to N - 1 do
  begin
    P := k;
    MaxV := cmod(A[k][k]);
    for i := k + 1 to N - 1 do
    begin
      V := cmod(A[i][k]);
      if V > MaxV then
      begin
        MaxV := V;
        P := i;
      end;
    end;
    if MaxV < 1e-300 then Exit;
    if P <> k then
    begin
      RowT := A[k]; A[k] := A[P]; A[P] := RowT;
      T := B[k]; B[k] := B[P]; B[P] := T;
    end;
    for i := k + 1 to N - 1 do
    begin
      if (A[i][k].re = 0) and (A[i][k].im = 0) then Continue;
      F := A[i][k] / A[k][k];
      for j := k + 1 to N - 1 do
        if (A[k][j].re <> 0) or (A[k][j].im <> 0) then
          A[i][j] := A[i][j] - F * A[k][j];
      A[i][k] := 0.0;
      B[i] := B[i] - F * B[k];
    end;
  end;
  for i := N - 1 downto 0 do
  begin
    T := B[i];
    for j := i + 1 to N - 1 do
      T := T - A[i][j] * B[j];
    B[i] := T / A[i][i];
  end;
  Result := True;
end;

function OpAmpGainAt(const SV: Complex; const GBW, AolDB: Double; UseGBW: Boolean): Complex;
var
  A0, Wp: Double;
begin
  if not UseGBW then
    Exit(cinit(OpAmpIdealGain, 0));
  A0 := Power(10, AolDB / 20);
  Wp := TwoPi * GBW / A0;
  Result := A0 / (1.0 + SV / Wp);
end;

function SectionPartValues(const Sec: TFilterSection; UseIdeal: Boolean): TDoubleDynArray;
var
  i: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Sec.Parts));
  for i := 0 to High(Sec.Parts) do
    if UseIdeal then Result[i] := Sec.Parts[i].Ideal else Result[i] := Sec.Parts[i].Value;
end;

function SectionEvalMNA(const Sec: TFilterSection; const Values: TDoubleDynArray;
  const SV: Complex; const OpAmpGain: Complex): Complex;
var
  NN, N, i, j, OAIdx, VinRow: Integer;
  A: TCMatrix;
  B: TCVector;
  a1, a2, a3: Integer;

  procedure StampY(n1, n2: Integer; const Yv: Complex);
  begin
    { noder 1.. -> indeks n-1; 0 = GND }
    if n1 > 0 then A[n1 - 1][n1 - 1] := A[n1 - 1][n1 - 1] + Yv;
    if n2 > 0 then A[n2 - 1][n2 - 1] := A[n2 - 1][n2 - 1] + Yv;
    if (n1 > 0) and (n2 > 0) then
    begin
      A[n1 - 1][n2 - 1] := A[n1 - 1][n2 - 1] - Yv;
      A[n2 - 1][n1 - 1] := A[n2 - 1][n1 - 1] - Yv;
    end;
  end;

begin
  NN := Sec.NodeCount - 1;
  N := NN + 1 + Sec.OpAmps;
  SetLength(A, N);
  for i := 0 to N - 1 do
  begin
    SetLength(A[i], N);
    for j := 0 to N - 1 do A[i][j] := 0.0;
  end;
  SetLength(B, N);
  for i := 0 to N - 1 do B[i] := 0.0;

  for i := 0 to High(Sec.Parts) do
    case Sec.Parts[i].Kind of
      pkR:
        if Values[i] > 0 then
          StampY(Sec.Parts[i].N1, Sec.Parts[i].N2, cinit(1.0 / Values[i], 0));
      pkC:
        StampY(Sec.Parts[i].N1, Sec.Parts[i].N2, SV * Values[i]);
    end;

  { Indgangsspændingskilde på node 1 (= 'in'), strøm-variabel NN }
  VinRow := NN;
  A[0][VinRow] := A[0][VinRow] + 1.0;
  A[VinRow][0] := 1.0;
  B[VinRow] := 1.0;

  OAIdx := NN + 1;
  for i := 0 to High(Sec.Parts) do
    if Sec.Parts[i].Kind = pkOpAmp then
    begin
      a1 := Sec.Parts[i].N1; a2 := Sec.Parts[i].N2; a3 := Sec.Parts[i].N3;
      { strøm ud af op-amp ind i udgangsnoden }
      if a3 > 0 then A[a3 - 1][OAIdx] := A[a3 - 1][OAIdx] - 1.0;
      { V(out) - A (V+ - V-) = 0 }
      if a3 > 0 then A[OAIdx][a3 - 1] := A[OAIdx][a3 - 1] + 1.0;
      if a1 > 0 then A[OAIdx][a1 - 1] := A[OAIdx][a1 - 1] - OpAmpGain;
      if a2 > 0 then A[OAIdx][a2 - 1] := A[OAIdx][a2 - 1] + OpAmpGain;
      Inc(OAIdx);
    end;

  if SolveComplex(A, B, N) then
    Result := B[1]   { node 2 = 'out' -> indeks 1 }
  else
    Result := 0.0;
end;

{ Løser lineært mindste-kvadraters problem M x = r (Rows x Cols) via
  normalligninger og Gauss. }
function SolveLSQ(const M: array of TDoubleDynArray; const R: TDoubleDynArray;
  Cols: Integer; out X: TDoubleDynArray): Boolean;
var
  NtN: TCMatrix;
  NtR: TCVector;
  i, j, k: Integer;
  Sum: Double;
begin
  X := nil;
  SetLength(NtN, Cols);
  SetLength(NtR, Cols);
  for i := 0 to Cols - 1 do
  begin
    SetLength(NtN[i], Cols);
    for j := 0 to Cols - 1 do
    begin
      Sum := 0;
      for k := 0 to High(R) do Sum := Sum + M[k][i] * M[k][j];
      NtN[i][j] := Sum;
    end;
    Sum := 0;
    for k := 0 to High(R) do Sum := Sum + M[k][i] * R[k];
    NtR[i] := Sum;
  end;
  Result := SolveComplex(NtN, NtR, Cols);
  if Result then
  begin
    SetLength(X, Cols);
    for i := 0 to Cols - 1 do X[i] := NtR[i].re;
  end;
end;

{ Tilpasser en 1./2.-ordens SOS til MNA-responsen (ideel op-amp). }
function FitSectionSOS(const Sec: TFilterSection; const Values: TDoubleDynArray): TSOSection;
const
  PtsW: array[0..4] of Double = (0.21, 0.63, 1.07, 1.9, 4.3);
var
  i, Row: Integer;
  M: array of TDoubleDynArray;
  R, X: TDoubleDynArray;
  P, H, Hp, HP2: Complex;
  W0: Double;
  Gain: Complex;
begin
  W0 := Sec.W0;
  Gain := cinit(OpAmpIdealGain, 0);
  if Sec.SType in [stLP1, stHP1] then
  begin
    { (b1 p + b0) / (p + a0):  b1 p + b0 - H a0 = H p }
    SetLength(M, 2 * Length(PtsW));
    SetLength(R, 2 * Length(PtsW));
    Row := 0;
    for i := 0 to High(PtsW) do
    begin
      P := cinit(0, PtsW[i]);
      H := SectionEvalMNA(Sec, Values, P * W0, Gain);
      Hp := H * P;
      SetLength(M[Row], 3); SetLength(M[Row + 1], 3);
      M[Row][0] := P.re;  M[Row + 1][0] := P.im;
      M[Row][1] := 1;     M[Row + 1][1] := 0;
      M[Row][2] := -H.re; M[Row + 1][2] := -H.im;
      R[Row] := Hp.re;    R[Row + 1] := Hp.im;
      Inc(Row, 2);
    end;
    if SolveLSQ(M, R, 3, X) then
      Result := MakeSOS(0, X[0], X[1] * W0, 0, 1, X[2] * W0)
    else
      Result := UnsignedSOS(Sec);
  end
  else
  begin
    { (b2 p^2 + b1 p + b0) / (p^2 + a1 p + a0) }
    SetLength(M, 2 * Length(PtsW));
    SetLength(R, 2 * Length(PtsW));
    Row := 0;
    for i := 0 to High(PtsW) do
    begin
      P := cinit(0, PtsW[i]);
      H := SectionEvalMNA(Sec, Values, P * W0, Gain);
      HP2 := H * P * P;
      Hp := H * P;
      SetLength(M[Row], 5); SetLength(M[Row + 1], 5);
      M[Row][0] := (P * P).re; M[Row + 1][0] := (P * P).im;
      M[Row][1] := P.re;       M[Row + 1][1] := P.im;
      M[Row][2] := 1;          M[Row + 1][2] := 0;
      M[Row][3] := -Hp.re;     M[Row + 1][3] := -Hp.im;
      M[Row][4] := -H.re;      M[Row + 1][4] := -H.im;
      R[Row] := HP2.re;        R[Row + 1] := HP2.im;
      Inc(Row, 2);
    end;
    if SolveLSQ(M, R, 5, X) then
      Result := MakeSOS(X[0], X[1] * W0, X[2] * W0 * W0, 1, X[3] * W0, X[4] * W0 * W0)
    else
      Result := UnsignedSOS(Sec);
  end;
end;

{ ======================================================================== }
{                          Kredsløbssyntese pr. trin                        }
{ ======================================================================== }

function NewNode(var Sec: TFilterSection; const Name: string): Integer;
begin
  Result := Length(Sec.NodeNames);
  SetLength(Sec.NodeNames, Result + 1);
  Sec.NodeNames[Result] := Name;
  Sec.NodeCount := Result + 1;
end;

procedure AddPart(var Sec: TFilterSection; Kind: TPartKind; const Name: string;
  N1, N2, N3: Integer; const Value: Double; const Role: string);
var
  i: Integer;
begin
  i := Length(Sec.Parts);
  SetLength(Sec.Parts, i + 1);
  Sec.Parts[i].Name := Name;
  Sec.Parts[i].Kind := Kind;
  Sec.Parts[i].N1 := N1;
  Sec.Parts[i].N2 := N2;
  Sec.Parts[i].N3 := N3;
  Sec.Parts[i].Ideal := Value;
  Sec.Parts[i].Value := Value;
  Sec.Parts[i].Role := Role;
  if Kind = pkOpAmp then Inc(Sec.OpAmps);
end;

procedure AddR(var Sec: TFilterSection; const Name: string; N1, N2: Integer;
  const V: Double; const Role: string);
begin
  AddPart(Sec, pkR, Name, N1, N2, -1, V, Role);
end;

procedure AddC(var Sec: TFilterSection; const Name: string; N1, N2: Integer;
  const V: Double; const Role: string);
begin
  AddPart(Sec, pkC, Name, N1, N2, -1, V, Role);
end;

procedure AddOA(var Sec: TFilterSection; const Name: string; NP, NN, NO: Integer);
begin
  AddPart(Sec, pkOpAmp, Name, NP, NN, NO, 0, 'op-amp');
end;

procedure InitCircuit(var Sec: TFilterSection; CK: TCircuitKind);
begin
  Sec.Circuit := CK;
  Sec.Parts := nil;
  Sec.OpAmps := 0;
  SetLength(Sec.NodeNames, 3);
  Sec.NodeNames[0] := '0';
  Sec.NodeNames[1] := 'in';
  Sec.NodeNames[2] := 'out';
  Sec.NodeCount := 3;
end;

{ Ikke-inverterende forstærker U fra node NP til OUT=2 med gain K (>=1). }
procedure AddNonInvGain(var Sec: TFilterSection; const OAName: string; NP: Integer;
  const K, RB: Double; const Suffix: string);
var
  M: Integer;
begin
  if K > 1.000001 then
  begin
    M := NewNode(Sec, 'fb' + Suffix);
    AddOA(Sec, OAName, NP, M, 2);
    AddR(Sec, 'Rg' + Suffix, M, 0, RB, 'gain');
    AddR(Sec, 'Rf' + Suffix, 2, M, (K - 1) * RB, 'gain');
  end
  else
    AddOA(Sec, OAName, NP, 2, 2);
end;

procedure SynthSK_LP1(var Sec: TFilterSection; const C, RB: Double);
var
  B: Integer;
  R, K: Double;
begin
  InitCircuit(Sec, ckSK_LP1);
  K := Sec.K;
  R := 1.0 / (Sec.W0 * C);
  B := NewNode(Sec, 'b');
  if K >= 0.999999 then
    AddR(Sec, 'R1', 1, B, R, 'f')
  else
  begin
    AddR(Sec, 'R1a', 1, B, R / K, 'f');
    AddR(Sec, 'R1b', B, 0, R / (1 - K), 'f');
  end;
  AddC(Sec, 'C1', B, 0, C, 'f');
  AddNonInvGain(Sec, 'U1', B, Max(K, 1.0), RB, '');
end;

procedure SynthSK_HP1(var Sec: TFilterSection; const C, RB: Double);
var
  B: Integer;
  R, K: Double;
begin
  InitCircuit(Sec, ckSK_HP1);
  K := Sec.K;
  R := 1.0 / (Sec.W0 * C);
  B := NewNode(Sec, 'b');
  if K >= 0.999999 then
    AddC(Sec, 'C1', 1, B, C, 'f')
  else
  begin
    AddC(Sec, 'C1a', 1, B, C * K, 'f');
    AddC(Sec, 'C1b', B, 0, C * (1 - K), 'f');
  end;
  AddR(Sec, 'R1', B, 0, R, 'f');
  AddNonInvGain(Sec, 'U1', B, Max(K, 1.0), RB, '');
end;

procedure SynthSK_LP2(var Sec: TFilterSection; const C, RB: Double; CSer: TESeries);
var
  NA, NB: Integer;
  K, Keff, W0, Q, NMin, C1, C2, A, Disc, X, R1, R2: Double;
begin
  InitCircuit(Sec, ckSK_LP2);
  W0 := Sec.W0; Q := Sec.Q; K := Sec.K;
  Keff := Max(K, 1.0);
  C2 := C;
  NMin := 4 * Q * Q / (1 + 4 * Q * Q * (Keff - 1));
  if NMin <= 1.0 then C1 := C2
  else
  begin
    C1 := NMin * C2 * 1.0001;
    if CSer <> esExact then C1 := ENextUp(C1, CSer);
  end;
  A := C2 + C1 * (1 - Keff);
  if Abs(A) < 1e-30 then
    X := Q / (W0 * C1)
  else
  begin
    Disc := Sqr(1 / (W0 * Q)) - 4 * A / (W0 * W0 * C1);
    if Disc < 0 then Disc := 0;
    if A > 0 then
      X := (1 / (W0 * Q) + Sqrt(Disc)) / (2 * A)
    else
      X := (1 / (W0 * Q) - Sqrt(Disc)) / (2 * A);
  end;
  R1 := X;
  R2 := 1 / (W0 * W0 * C1 * C2 * R1);
  NA := NewNode(Sec, 'a');
  NB := NewNode(Sec, 'b');
  if K >= 0.999999 then
    AddR(Sec, 'R1', 1, NA, R1, 'f')
  else
  begin
    AddR(Sec, 'R1a', 1, NA, R1 / K, 'f');
    AddR(Sec, 'R1b', NA, 0, R1 / (1 - K), 'f');
  end;
  AddR(Sec, 'R2', NA, NB, R2, 'f');
  AddC(Sec, 'C1', NA, 2, C1, 'f');
  AddC(Sec, 'C2', NB, 0, C2, 'f');
  AddNonInvGain(Sec, 'U1', NB, Keff, RB, '');
end;

procedure SynthSK_HP2(var Sec: TFilterSection; const C, RB: Double);
var
  NA, NB: Integer;
  K, Keff, W0, Q, R1, R2, Disc: Double;
begin
  InitCircuit(Sec, ckSK_HP2);
  W0 := Sec.W0; Q := Sec.Q; K := Sec.K;
  Keff := Max(K, 1.0);
  Disc := Sqr(W0 * C / Q) - 8 * W0 * W0 * C * C * (1 - Keff);
  if Disc < 0 then Disc := 0;
  R1 := (W0 * C / Q + Sqrt(Disc)) / (4 * W0 * W0 * C * C);
  R2 := 1 / (W0 * W0 * C * C * R1);
  NA := NewNode(Sec, 'a');
  NB := NewNode(Sec, 'b');
  if K >= 0.999999 then
    AddC(Sec, 'C1', 1, NA, C, 'f')
  else
  begin
    AddC(Sec, 'C1a', 1, NA, C * K, 'f');
    AddC(Sec, 'C1b', NA, 0, C * (1 - K), 'f');
  end;
  AddC(Sec, 'C2', NA, NB, C, 'f');
  AddR(Sec, 'R1', NA, 2, R1, 'f');
  AddR(Sec, 'R2', NB, 0, R2, 'f');
  AddNonInvGain(Sec, 'U1', NB, Keff, RB, '');
end;

procedure SynthINV_LP1(var Sec: TFilterSection; const C: Double);
var
  N: Integer;
  R2: Double;
begin
  InitCircuit(Sec, ckINV_LP1);
  R2 := 1 / (Sec.W0 * C);
  N := NewNode(Sec, 'n');
  AddR(Sec, 'R1', 1, N, R2 / Sec.K, 'f');
  AddR(Sec, 'R2', N, 2, R2, 'f');
  AddC(Sec, 'C1', N, 2, C, 'f');
  AddOA(Sec, 'U1', 0, N, 2);
end;

procedure SynthINV_HP1(var Sec: TFilterSection; const C: Double);
var
  N, M: Integer;
  R1: Double;
begin
  InitCircuit(Sec, ckINV_HP1);
  R1 := 1 / (Sec.W0 * C);
  M := NewNode(Sec, 'm');
  N := NewNode(Sec, 'n');
  AddC(Sec, 'C1', 1, M, C, 'f');
  AddR(Sec, 'R1', M, N, R1, 'f');
  AddR(Sec, 'R2', N, 2, R1 * Sec.K, 'f');
  AddOA(Sec, 'U1', 0, N, 2);
end;

procedure SynthMFB_LP2(var Sec: TFilterSection; const C: Double; CSer: TESeries);
var
  N1, N2: Integer;
  W0, Q, K, C1, C2, A, B, Disc, R1, R2, R3: Double;
begin
  InitCircuit(Sec, ckMFB_LP2);
  W0 := Sec.W0; Q := Sec.Q; K := Sec.K;
  C2 := C;
  C1 := 4 * Q * Q * (1 + K) * C2 * 1.0001;
  if CSer <> esExact then C1 := ENextUp(C1, CSer);
  A := 1 / (W0 * Q);
  B := 1 / (W0 * W0);
  Disc := A * A - 4 * C2 * (1 + K) * B / C1;
  if Disc < 0 then Disc := 0;
  R2 := (A - Sqrt(Disc)) / (2 * C2);
  if R2 <= 0 then R2 := A / (2 * C2);
  R3 := B / (C1 * C2 * R2);
  R1 := R2 / K;
  N1 := NewNode(Sec, 'n1');
  N2 := NewNode(Sec, 'n2');
  AddR(Sec, 'R1', 1, N1, R1, 'f');
  AddR(Sec, 'R2', N1, 2, R2, 'f');
  AddR(Sec, 'R3', N1, N2, R3, 'f');
  AddC(Sec, 'C1', N1, 0, C1, 'f');
  AddC(Sec, 'C2', N2, 2, C2, 'f');
  AddOA(Sec, 'U1', 0, N2, 2);
end;

procedure SynthMFB_HP2(var Sec: TFilterSection; const C: Double);
var
  N1, N2: Integer;
  W0, Q, K, R1, R2: Double;
begin
  InitCircuit(Sec, ckMFB_HP2);
  W0 := Sec.W0; Q := Sec.Q; K := Sec.K;
  R2 := Q * (2 + K) / (W0 * C);
  R1 := 1 / (W0 * C * Q * (2 + K));
  N1 := NewNode(Sec, 'n1');
  N2 := NewNode(Sec, 'n2');
  AddC(Sec, 'C1', 1, N1, K * C, 'f');
  AddC(Sec, 'C2', N1, N2, C, 'f');
  AddC(Sec, 'C3', N1, 2, C, 'f');
  AddR(Sec, 'R1', N1, 0, R1, 'f');
  AddR(Sec, 'R2', N2, 2, R2, 'f');
  AddOA(Sec, 'U1', 0, N2, 2);
end;

procedure SynthMFB_BP2(var Sec: TFilterSection; const C: Double);
var
  N1, N2: Integer;
  W0, Q, K, R1, R2, R3, G3: Double;
begin
  InitCircuit(Sec, ckMFB_BP2);
  W0 := Sec.W0; Q := Sec.Q; K := Sec.K;
  if K >= 2 * Q * Q * 0.98 then
  begin
    Sec.Notes := Sec.Notes + Format('MFB-BP: gain %.3g > 2Q² (%.3g) kan ikke realiseres – trin-gain sat til Q² = %.3g. ',
      [K, 2 * Q * Q, Q * Q], DotFormat);
    K := Q * Q;
    Sec.K := K;
  end;
  R2 := 2 * Q / (W0 * C);
  R1 := Q / (W0 * C * K);
  G3 := W0 * C * (2 * Q - K / Q);
  R3 := 1 / G3;
  N1 := NewNode(Sec, 'n1');
  N2 := NewNode(Sec, 'n2');
  AddR(Sec, 'R1', 1, N1, R1, 'f');
  AddR(Sec, 'R3', N1, 0, R3, 'f');
  AddC(Sec, 'C1', N1, N2, C, 'f');
  AddC(Sec, 'C2', N1, 2, C, 'f');
  AddR(Sec, 'R2', N2, 2, R2, 'f');
  AddOA(Sec, 'U1', 0, N2, 2);
end;

procedure SynthKHN(var Sec: TFilterSection; const C, RB: Double);
var
  NP, NM, NHP, NBP, NLP, NI1, NI2, NS: Integer;
  W0, Q, K, Ri, G0, Nf: Double;
begin
  InitCircuit(Sec, ckKHN);
  W0 := Sec.W0; Q := Sec.Q; K := Sec.K;
  Ri := 1 / (W0 * C);
  G0 := 2 - 1 / Q;
  NP := NewNode(Sec, 'p');
  NM := NewNode(Sec, 'm');
  NHP := NewNode(Sec, 'hp');
  NI1 := NewNode(Sec, 'i1');
  NBP := NewNode(Sec, 'bp');
  NI2 := NewNode(Sec, 'i2');
  NLP := NewNode(Sec, 'lp');
  NS := NewNode(Sec, 's');
  { U1: differens-summer }
  AddR(Sec, 'R1', 1, NP, RB, 'g');
  AddR(Sec, 'R2', NBP, NP, (2 * Q - 1) * RB, 'g');
  AddR(Sec, 'R3', NLP, NM, RB, 'g');
  AddR(Sec, 'R4', NHP, NM, RB, 'g');
  AddOA(Sec, 'U1', NP, NM, NHP);
  { U2, U3: integratorer }
  AddR(Sec, 'R5', NHP, NI1, Ri, 'f');
  AddC(Sec, 'C1', NI1, NBP, C, 'f');
  AddOA(Sec, 'U2', 0, NI1, NBP);
  AddR(Sec, 'R6', NBP, NI2, Ri, 'f');
  AddC(Sec, 'C2', NI2, NLP, C, 'f');
  AddOA(Sec, 'U3', 0, NI2, NLP);
  { U4: udgangssummer }
  AddR(Sec, 'R7', NS, 2, RB, 'g');
  case Sec.SType of
    stLP2: AddR(Sec, 'R8', NLP, NS, RB * G0 / K, 'g');
    stHP2: AddR(Sec, 'R8', NHP, NS, RB * G0 / K, 'g');
    stBP2: AddR(Sec, 'R8', NBP, NS, RB * Q * G0 / K, 'g');
    stNotch:
      begin
        Nf := NotchNorm(Sec);
        AddR(Sec, 'R8', NHP, NS, RB * G0 / (K * Nf), 'g');
        AddR(Sec, 'R9', NLP, NS, RB * G0 * W0 * W0 / (K * Nf * Sec.Wz * Sec.Wz), 'g');
      end;
  end;
  AddOA(Sec, 'U4', 0, NS, 2);
end;

procedure SynthTowThomas(var Sec: TFilterSection; const C, RB: Double);
var
  NA, NV1, NB, NV2, NC, NV3, NS: Integer;
  W0, Q, K, Rw, Rq, Nf, Cc: Double;
  OutV1, OutV2: Boolean;
begin
  InitCircuit(Sec, ckTowThomas);
  W0 := Sec.W0; Q := Sec.Q; K := Sec.K;
  Rw := 1 / (W0 * C);
  Rq := Q * Rw;
  OutV1 := Sec.SType = stBP2;
  OutV2 := Sec.SType = stLP2;
  NA := NewNode(Sec, 'a');
  if OutV1 then NV1 := 2 else NV1 := NewNode(Sec, 'v1');
  NB := NewNode(Sec, 'b');
  if OutV2 then NV2 := 2 else NV2 := NewNode(Sec, 'v2');
  NC := NewNode(Sec, 'c');
  NV3 := NewNode(Sec, 'v3');
  case Sec.SType of
    stLP2: AddR(Sec, 'R1', 1, NA, Rw / K, 'f');
    stBP2: AddR(Sec, 'R1', 1, NA, Rq / K, 'f');
  else
    AddR(Sec, 'R1', 1, NA, Rq, 'f');
  end;
  AddR(Sec, 'Rq', NA, NV1, Rq, 'f');
  AddC(Sec, 'C1', NA, NV1, C, 'f');
  AddR(Sec, 'R2', NV3, NA, Rw, 'f');
  AddOA(Sec, 'U1', 0, NA, NV1);
  AddR(Sec, 'R3', NV1, NB, Rw, 'f');
  AddC(Sec, 'C2', NB, NV2, C, 'f');
  AddOA(Sec, 'U2', 0, NB, NV2);
  AddR(Sec, 'R4', NV2, NC, RB, 'g');
  AddR(Sec, 'R5', NC, NV3, RB, 'g');
  AddOA(Sec, 'U3', 0, NC, NV3);
  if Sec.SType in [stHP2, stNotch] then
  begin
    if Sec.SType = stNotch then Nf := NotchNorm(Sec) else Nf := 1;
    NS := NewNode(Sec, 's');
    AddR(Sec, 'R6', 1, NS, RB / (K * Nf), 'g');
    AddR(Sec, 'R7', NV1, NS, RB / (K * Nf), 'g');
    if Sec.SType = stHP2 then
      Cc := Q * K * Nf
    else
      Cc := Q * Abs(Sqr(Sec.Wz / W0) - 1) * K * Nf;
    if Cc > 1e-9 then
    begin
      if (Sec.SType = stNotch) and (Sec.Wz > W0) then
        AddR(Sec, 'R8', NV2, NS, RB / Cc, 'g')
      else
        AddR(Sec, 'R8', NV3, NS, RB / Cc, 'g');
    end;
    AddR(Sec, 'R9', NS, 2, RB, 'g');
    AddOA(Sec, 'U4', 0, NS, 2);
  end;
end;

procedure SynthTwinT(var Sec: TFilterSection; const C, RB: Double);
var
  T1, T2, X, G, D: Integer;
  R, Q, K, Keff, Kp, Rt: Double;
begin
  InitCircuit(Sec, ckTwinT);
  Q := Sec.Q;
  K := Sec.K;
  R := 1 / (Sec.W0 * C);
  if Q < 0.25 then
  begin
    Sec.Notes := Sec.Notes + 'Twin-T: Q < 0.25 er ikke mulig – Q = 0.25 (passiv). ';
    Q := 0.25;
  end;
  Keff := 1 - 1 / (4 * Q);
  T1 := NewNode(Sec, 't1');
  T2 := NewNode(Sec, 't2');
  X := NewNode(Sec, 'x');
  G := NewNode(Sec, 'g');
  AddR(Sec, 'R1', 1, T1, R, 'f');
  AddR(Sec, 'R2', T1, X, R, 'f');
  AddC(Sec, 'C3', T1, G, 2 * C, 'f');
  AddC(Sec, 'C1', 1, T2, C, 'f');
  AddC(Sec, 'C2', T2, X, C, 'f');
  AddR(Sec, 'R3', T2, G, R / 2, 'f');
  AddNonInvGain(Sec, 'U1', X, Max(K, 1.0), RB, '');
  Kp := Keff / Max(K, 1.0);
  if Kp > 1e-6 then
  begin
    Rt := 2 * RB;
    D := NewNode(Sec, 'd');
    AddR(Sec, 'R4', 2, D, (1 - Kp) * Rt, 'g');
    AddR(Sec, 'R5', D, 0, Kp * Rt, 'g');
    AddOA(Sec, 'U2', D, G, G);
  end
  else
    AddR(Sec, 'R4', G, 0, 1e-3, 'g');
end;

{ ======================================================================== }
{                                Design-flow                                }
{ ======================================================================== }

function DefaultFilterSpec: TFilterSpec;
begin
  Result := Default(TFilterSpec);
  Result.Response := frLowPass;
  Result.Approx := faButterworth;
  Result.Order := 4;
  Result.Fc := 1000;
  Result.F0 := 1000;
  Result.BW := 200;
  Result.RippleDB := 1.0;
  Result.StopAttenDB := 40;
  Result.GainDB := 0;
  Result.Topology := ftSallenKey;
  Result.NotchReal := nrTwinT;
  Result.LockMode := lmLockC;
  Result.CBase := 10e-9;
  Result.RBase := 10e3;
  Result.RSeries := esE96;
  Result.CSeries := esE12;
  Result.RTolPct := 1.0;
  Result.CTolPct := 5.0;
  Result.QSort := True;
  Result.GBW := 10e6;
  Result.AolDB := 110;
  Result.SlewRate := 10e6;
  Result.SignalVpk := 1.0;
  Result.UseGBW := False;
  Result.MCIterations := 200;
  Result.MCGaussian := False;
  Result.FStart := 10;
  Result.FStop := 100e3;
  Result.NPoints := 400;
  Result.SampleRate := 48000;
  Result.SupplyMode := smSingle;
  Result.VPos := 5.0;
  Result.VNeg := 0.0;
  Result.VRefMode := vrHalf;
  Result.VRefOwn := 2.5;
  Result.OutHeadLo := 0.1;
  Result.OutHeadHi := 0.1;
  Result.CMHeadLo := 0.0;
  Result.CMHeadHi := 1.2;
  Result.EnV := 10e-9;
  Result.InA := 1e-12;
  Result.FcEn := 100;
  Result.FcIn := 100;
  Result.TempC := 25;
  Result.NoiseAuto := True;
  Result.NoiseF1 := 10;
  Result.NoiseF2 := 100e3;
  Result.RBias := 100e3;
  Result.FLow := 10;
end;

function ValidateSpec(const S: TFilterSpec; out Msg: string): Boolean;
begin
  Result := False;
  Msg := '';
  if S.Response in [frLowPass, frHighPass] then
  begin
    if (S.Order < 1) or (S.Order > 10) then
    begin
      Msg := 'Orden skal være 1..10';
      Exit;
    end;
    if S.Fc <= 0 then
    begin
      Msg := 'Knækfrekvens skal være > 0';
      Exit;
    end;
  end
  else
  begin
    if (S.Order < 2) or (S.Order > 10) or Odd(S.Order) then
    begin
      Msg := 'BP/BS: orden skal være lige (2, 4, 6, 8, 10)';
      Exit;
    end;
    if (S.F0 <= 0) or (S.BW <= 0) then
    begin
      Msg := 'Centerfrekvens og båndbredde skal være > 0';
      Exit;
    end;
  end;
  if (S.Approx in [faChebyshev, faElliptic]) and ((S.RippleDB <= 0) or (S.RippleDB > 10)) then
  begin
    Msg := 'Ripple skal være mellem 0 og 10 dB';
    Exit;
  end;
  if (S.Approx in [faInvChebyshev, faElliptic]) and (S.StopAttenDB <= S.RippleDB + 1) then
  begin
    Msg := 'Stopbåndsdæmpning skal være større end ripple';
    Exit;
  end;
  if (S.CBase <= 0) or (S.RBase <= 0) then
  begin
    Msg := 'Basisværdier for R og C skal være > 0';
    Exit;
  end;
  if (S.FStart <= 0) or (S.FStop <= S.FStart) then
  begin
    Msg := 'Ugyldigt frekvensområde for plot';
    Exit;
  end;
  if (S.GBW <= 0) then
  begin
    Msg := 'GBW skal være > 0';
    Exit;
  end;
  Result := True;
end;

procedure AddWarning(var D: TFilterDesign; const S: string);
begin
  SetLength(D.Warnings, Length(D.Warnings) + 1);
  D.Warnings[High(D.Warnings)] := S;
end;

function ChooseCircuit(const Spec: TFilterSpec; var Sec: TFilterSection): TCircuitKind;
var
  IsBSNotch: Boolean;
begin
  IsBSNotch := (Sec.SType = stNotch) and (Abs(Sec.Wz / Sec.W0 - 1) < 1e-6);
  case Sec.SType of
    stLP1:
      if Spec.Topology = ftSallenKey then Result := ckSK_LP1 else Result := ckINV_LP1;
    stHP1:
      if Spec.Topology = ftSallenKey then Result := ckSK_HP1 else Result := ckINV_HP1;
    stLP2, stHP2:
      case Spec.Topology of
        ftSallenKey: if Sec.SType = stLP2 then Result := ckSK_LP2 else Result := ckSK_HP2;
        ftMFB: if Sec.SType = stLP2 then Result := ckMFB_LP2 else Result := ckMFB_HP2;
        ftStateVariable: Result := ckKHN;
        ftTowThomas: Result := ckTowThomas;
      end;
    stBP2:
      case Spec.Topology of
        ftSallenKey:
          begin
            Result := ckMFB_BP2;
            Sec.Notes := Sec.Notes + 'Sallen-Key BP ikke valgt (Q-følsom) – MFB BP anvendt. ';
          end;
        ftMFB: Result := ckMFB_BP2;
        ftStateVariable: Result := ckKHN;
        ftTowThomas: Result := ckTowThomas;
      end;
    stNotch:
      begin
        if IsBSNotch and (Spec.NotchReal = nrTwinT) and (Sec.K >= 0.999999) then
          Result := ckTwinT
        else
        begin
          if IsBSNotch and (Spec.NotchReal = nrTwinT) then
            Sec.Notes := Sec.Notes + 'Twin-T kræver trin-gain >= 1 – biquad-notch anvendt. ';
          if Spec.Topology = ftStateVariable then Result := ckKHN else Result := ckTowThomas;
          if not (Spec.Topology in [ftStateVariable, ftTowThomas]) then
            Sec.Notes := Sec.Notes + 'Notch med wz<>w0 realiseres som Tow-Thomas + summer. ';
        end;
      end;
  end;
  if (Result = ckKHN) and (Sec.Q < 0.5) then
  begin
    Result := ckTowThomas;
    Sec.Notes := Sec.Notes + 'KHN kræver Q >= 0.5 – Tow-Thomas anvendt. ';
  end;
end;

procedure SynthesizeSection(const Spec: TFilterSpec; var Sec: TFilterSection);
var
  CK: TCircuitKind;
  C, Alpha, RRef: Double;
  i: Integer;
  Ser: TESeries;
begin
  CK := ChooseCircuit(Spec, Sec);
  if Spec.LockMode = lmLockC then
    C := Spec.CBase
  else
    C := 1.0 / (Sec.W0 * Spec.RBase);
  case CK of
    ckSK_LP1: SynthSK_LP1(Sec, C, Spec.RBase);
    ckSK_HP1: SynthSK_HP1(Sec, C, Spec.RBase);
    ckSK_LP2:
      if Spec.LockMode = lmLockC then SynthSK_LP2(Sec, C, Spec.RBase, Spec.CSeries)
      else SynthSK_LP2(Sec, C, Spec.RBase, esExact);
    ckSK_HP2: SynthSK_HP2(Sec, C, Spec.RBase);
    ckINV_LP1: SynthINV_LP1(Sec, C);
    ckINV_HP1: SynthINV_HP1(Sec, C);
    ckMFB_LP2:
      if Spec.LockMode = lmLockC then SynthMFB_LP2(Sec, C, Spec.CSeries)
      else SynthMFB_LP2(Sec, C, esExact);
    ckMFB_HP2: SynthMFB_HP2(Sec, C);
    ckMFB_BP2: SynthMFB_BP2(Sec, C);
    ckKHN: SynthKHN(Sec, C, Spec.RBase);
    ckTowThomas: SynthTowThomas(Sec, C, Spec.RBase);
    ckTwinT: SynthTwinT(Sec, C, Spec.RBase);
  end;

  { Lås R: impedansskalering så første frekvensbestemmende R = RBase }
  if Spec.LockMode = lmLockR then
  begin
    RRef := 0;
    for i := 0 to High(Sec.Parts) do
      if (Sec.Parts[i].Kind = pkR) and (Sec.Parts[i].Role = 'f') then
      begin
        RRef := Sec.Parts[i].Ideal;
        Break;
      end;
    if RRef > 0 then
    begin
      Alpha := Spec.RBase / RRef;
      for i := 0 to High(Sec.Parts) do
        if Sec.Parts[i].Role = 'f' then
          case Sec.Parts[i].Kind of
            pkR: Sec.Parts[i].Ideal := Sec.Parts[i].Ideal * Alpha;
            pkC: Sec.Parts[i].Ideal := Sec.Parts[i].Ideal / Alpha;
          end;
    end;
  end;

  { E-serie afrunding }
  for i := 0 to High(Sec.Parts) do
  begin
    case Sec.Parts[i].Kind of
      pkR: Ser := Spec.RSeries;
      pkC: Ser := Spec.CSeries;
    else
      Ser := esExact;
    end;
    if Sec.Parts[i].Kind = pkOpAmp then
      Sec.Parts[i].Value := 0
    else
      Sec.Parts[i].Value := ENearest(Sec.Parts[i].Ideal, Ser);
  end;
end;

{ Polaritet: sammenlign MNA (ideelle værdier) med usigneret ideel TF }
function DetermineSign(const Sec: TFilterSection): Integer;
var
  SV: Complex;
  Hm, Hi: Complex;
  V: TDoubleDynArray;
  W: Double;
begin
  case Sec.SType of
    stLP1, stLP2: W := Sec.W0 * 0.01;
    stHP1, stHP2: W := Sec.W0 * 100;
    stBP2: W := Sec.W0;
  else
    if Sec.Wz >= Sec.W0 then W := Sec.W0 * 0.01 else W := Sec.W0 * 100;
  end;
  SV := cinit(0, W);
  V := SectionPartValues(Sec, True);
  Hm := SectionEvalMNA(Sec, V, SV, cinit(OpAmpIdealGain, 0));
  Hi := SOSEval(UnsignedSOS(Sec), SV);
  if (Hm / Hi).re >= 0 then Result := 1 else Result := -1;
end;

{ Max afvigelse (dB) mellem netliste med ideelle værdier og ideel TF }
function SynthesisError(const Sec: TFilterSection): Double;
var
  i: Integer;
  W, E: Double;
  V: TDoubleDynArray;
  Hm, Hi: Complex;
  S: TSOSection;
begin
  Result := 0;
  V := SectionPartValues(Sec, True);
  S := SectionIdealSOS(Sec);
  for i := 0 to 40 do
  begin
    W := Sec.W0 * Power(10, -2 + 4 * i / 40);
    Hm := SectionEvalMNA(Sec, V, cinit(0, W), cinit(OpAmpIdealGain, 0));
    Hi := SOSEval(S, cinit(0, W));
    { kun hvor responsen er over -80 dB (notch-dyk er numerisk følsomme) }
    if CMagDB(Hi) > -80 then
    begin
      E := Abs(CMagDB(Hm) - CMagDB(Hi));
      if E > Result then Result := E;
    end;
  end;
end;

function DesignFilter(const Spec: TFilterSpec): TFilterDesign;
var
  Msg: string;
  N, i, j, NS: Integer;
  Raw: TRawSectionArray;
  Tmp: TRawSection;
  SOSu, SOSi, SOSr: TSOSArray;
  G, Gref, Corr, PerSec, Tend, CumPeak, Pk, F0s, Need: Double;
  H: TComplexArray;
  V: TDoubleDynArray;
  SV, OAG: Complex;
  QKey: array of Double;
  Partial: TSOSArray;
begin
  Result := Default(TFilterDesign);
  Result.Spec := Spec;
  Result.Valid := False;
  if not ValidateSpec(Spec, Msg) then
  begin
    Result.ErrorText := Msg;
    Exit;
  end;
  if Spec.Response in [frLowPass, frHighPass] then N := Spec.Order else N := Spec.Order div 2;
  if (Spec.Response in [frBandPass, frBandStop]) and (Spec.BW >= 2 * Spec.F0 * 0.999) then
    AddWarning(Result, 'Meget bred båndbredde i forhold til f0 – overvej separate LP + HP.');

  PrototypeLP(Spec.Approx, N, Spec.RippleDB, Spec.StopAttenDB, Result.ProtoPoles, Result.ProtoZeros);
  Raw := BuildRawSections(Spec, Result.ProtoPoles, Result.ProtoZeros);
  NS := Length(Raw);
  if NS = 0 then
  begin
    Result.ErrorText := 'Ingen sektioner genereret';
    Exit;
  end;

  { Q-sortering: 1.-ordens først, derefter stigende Q (minimerer klipning) }
  if Spec.QSort then
  begin
    SetLength(QKey, NS);
    for i := 0 to NS - 1 do
      if Raw[i].SType in [stLP1, stHP1] then QKey[i] := -1 else QKey[i] := Raw[i].Q;
    for i := 0 to NS - 2 do
      for j := i + 1 to NS - 1 do
        if QKey[j] < QKey[i] then
        begin
          Tmp := Raw[i]; Raw[i] := Raw[j]; Raw[j] := Tmp;
          G := QKey[i]; QKey[i] := QKey[j]; QKey[j] := G;
        end;
  end;

  SetLength(Result.Sections, NS);
  SetLength(SOSu, NS);
  for i := 0 to NS - 1 do
  begin
    Result.Sections[i] := Default(TFilterSection);
    Result.Sections[i].SType := Raw[i].SType;
    Result.Sections[i].W0 := Raw[i].W0;
    Result.Sections[i].Q := Raw[i].Q;
    Result.Sections[i].Wz := Raw[i].Wz;
    Result.Sections[i].K := 1.0;
    Result.Sections[i].Sign := 1;
    SOSu[i] := UnsignedSOS(Result.Sections[i]);
  end;

  { Gain-fordeling (lige i dB over alle trin) }
  Gref := ReferenceGain(Spec, SOSu);
  G := Power(10, Spec.GainDB / 20);
  if Gref > 0 then Corr := G / Gref else Corr := 1;
  PerSec := Power(Corr, 1.0 / NS);
  for i := 0 to NS - 1 do
    Result.Sections[i].K := PerSec;

  { Syntese }
  SetLength(SOSi, NS);
  SetLength(SOSr, NS);
  Result.TotalOpAmps := 0;
  for i := 0 to NS - 1 do
  begin
    SynthesizeSection(Spec, Result.Sections[i]);
    Result.Sections[i].Sign := DetermineSign(Result.Sections[i]);
    Result.Sections[i].Ideal := SectionIdealSOS(Result.Sections[i]);
    Result.Sections[i].SynthErrDB := SynthesisError(Result.Sections[i]);
    Result.Sections[i].Realized := FitSectionSOS(Result.Sections[i],
      SectionPartValues(Result.Sections[i], False));
    SOSi[i] := Result.Sections[i].Ideal;
    SOSr[i] := Result.Sections[i].Realized;
    Inc(Result.TotalOpAmps, Result.Sections[i].OpAmps);
    if Result.Sections[i].SynthErrDB > 0.05 then
      AddWarning(Result, Format('Trin %d: syntese-afvigelse %.3f dB (kontrollér grænsetilfælde)',
        [i + 1, Result.Sections[i].SynthErrDB], DotFormat));
  end;
  { MFB-BP kan have ændret K – genberegn ideel kaskade }
  for i := 0 to NS - 1 do SOSi[i] := Result.Sections[i].Ideal;

  { Frekvensrespons }
  Result.Freq := LogSpace(Spec.FStart, Spec.FStop, Max(50, Spec.NPoints));
  Result.IdealResp := SweepCascade(SOSi, Result.Freq);
  SetLength(H, Length(Result.Freq));
  for j := 0 to High(Result.Freq) do H[j] := 1.0;
  for i := 0 to NS - 1 do
  begin
    V := SectionPartValues(Result.Sections[i], False);
    for j := 0 to High(Result.Freq) do
    begin
      SV := cinit(0, TwoPi * Result.Freq[j]);
      OAG := OpAmpGainAt(SV, Spec.GBW, Spec.AolDB, Spec.UseGBW);
      H[j] := H[j] * SectionEvalMNA(Result.Sections[i], V, SV, OAG);
    end;
  end;
  Result.RealResp := SweepComplex(Result.Freq, H);

  { Step-respons }
  Tend := SuggestStepTime(SOSi);
  StepResponse(SOSi, Tend, 600, Result.StepT, Result.StepIdeal);
  StepResponse(SOSr, Tend, 600, V, Result.StepReal);

  { Kumuleret peak-gain og GBW/SR-krav pr. trin }
  Partial := nil;
  for i := 0 to NS - 1 do
  begin
    SetLength(Partial, i + 1);
    Partial[i] := SOSi[i];
    CumPeak := -1e9;
    for j := 0 to High(Result.Freq) do
    begin
      Pk := CMagDB(CascadeEvalF(Partial, Result.Freq[j]));
      if Pk > CumPeak then CumPeak := Pk;
    end;
    Result.Sections[i].PeakGainDB := CumPeak;
    F0s := Result.Sections[i].W0 / TwoPi;
    if Result.Sections[i].Q > 0 then
      Need := 100 * Max(Abs(Result.Sections[i].K), 1.0) * Max(Result.Sections[i].Q, 0.5) * F0s
    else
      Need := 100 * Max(Abs(Result.Sections[i].K), 1.0) * F0s;
    if Result.Sections[i].Circuit in [ckKHN, ckTowThomas] then
      Need := Need * 0.5;   { integrator-baserede: mindre GBW-følsomme }
    Result.Sections[i].GBWRequired := Need;
    if Spec.GBW < Need then
      AddWarning(Result, Format('Trin %d: GBW %s < anbefalet %s (100·K·Q·f0)',
        [i + 1, FormatEng(Spec.GBW, 'Hz'), FormatEng(Need, 'Hz')]));
    Need := TwoPi * F0s * Spec.SignalVpk * Power(10, CumPeak / 20);
    if Spec.SlewRate < Need then
      AddWarning(Result, Format('Trin %d: slew rate %s < krævet %s ved %s Vpk',
        [i + 1, FormatEng(Spec.SlewRate, 'V/s'), FormatEng(Need, 'V/s'),
         FloatToStrDot(Spec.SignalVpk, 3)]));
  end;
  Result.Valid := True;
end;

{ ---------------------------------------------------------- Monte Carlo -- }

function GaussRand: Double;
var
  U1, U2: Double;
begin
  repeat
    U1 := Random;
  until U1 > 1e-12;
  U2 := Random;
  Result := Sqrt(-2 * Ln(U1)) * Cos(TwoPi * U2);
end;

function MeasureCutoff(const Spec: TFilterSpec; const F, M: TDoubleDynArray; const RefDB: Double): Double;
var
  i, iExt: Integer;
  Ext, FL, FH: Double;
begin
  Result := NaN;
  case Spec.Response of
    frLowPass:
      Result := FindLevelCrossing(F, M, RefDB - 3.0103, 0, 1);
    frHighPass:
      Result := FindLevelCrossing(F, M, RefDB - 3.0103, High(F), -1);
    frBandPass, frBandStop:
      begin
        iExt := 0;
        Ext := M[0];
        for i := 1 to High(M) do
          if ((Spec.Response = frBandPass) and (M[i] > Ext)) or
             ((Spec.Response = frBandStop) and (M[i] < Ext)) then
          begin
            Ext := M[i];
            iExt := i;
          end;
        if Spec.Response = frBandPass then
        begin
          FL := FindLevelCrossing(F, M, Ext - 3.0103, iExt, -1);
          FH := FindLevelCrossing(F, M, Ext - 3.0103, iExt, 1);
        end
        else
        begin
          FL := FindLevelCrossing(F, M, RefDB - 3.0103, iExt, -1);
          FH := FindLevelCrossing(F, M, RefDB - 3.0103, iExt, 1);
        end;
        if not (IsNan(FL) or IsNan(FH)) then
          Result := Sqrt(FL * FH)
        else
          Result := F[iExt];
      end;
  end;
end;

procedure RunMonteCarlo(var D: TFilterDesign; Seed: LongInt);
var
  Spec: TFilterSpec;
  NF, Step, i, j, k, It, Cnt: Integer;
  Vals: array of TDoubleDynArray;
  Pert: TDoubleDynArray;
  H: TComplexArray;
  M: TDoubleDynArray;
  Tol, RefF, RefDB, Fc: Double;
  SumG, SumG2, SumF, SumF2: Double;
  NFc: Integer;
  SV, OAG: Complex;
  OAGs: TComplexArray;
begin
  if not D.Valid then Exit;
  Spec := D.Spec;
  RandSeed := Seed;
  { MC-gitter: maks ~200 punkter }
  Step := Max(1, Length(D.Freq) div 200);
  NF := (Length(D.Freq) + Step - 1) div Step;
  SetLength(D.MCFreq, NF);
  for i := 0 to NF - 1 do D.MCFreq[i] := D.Freq[Min(i * Step, High(D.Freq))];
  SetLength(D.MCMinDB, NF);
  SetLength(D.MCMaxDB, NF);
  for i := 0 to NF - 1 do
  begin
    D.MCMinDB[i] := 1e9;
    D.MCMaxDB[i] := -1e9;
  end;
  D.MCCurves := nil;
  SetLength(Vals, Length(D.Sections));
  for k := 0 to High(D.Sections) do
    Vals[k] := SectionPartValues(D.Sections[k], False);
  SetLength(OAGs, NF);
  for j := 0 to NF - 1 do
    OAGs[j] := OpAmpGainAt(cinit(0, TwoPi * D.MCFreq[j]), Spec.GBW, Spec.AolDB, Spec.UseGBW);
  SetLength(H, NF);
  SetLength(M, NF);
  RefF := ReferenceFreq(Spec);
  SumG := 0; SumG2 := 0; SumF := 0; SumF2 := 0; NFc := 0;
  D.MCStats := Default(TMCStats);
  D.MCStats.RefGainMin := 1e9; D.MCStats.RefGainMax := -1e9;
  D.MCStats.FcMin := 1e30; D.MCStats.FcMax := -1e30;
  Cnt := Max(1, Spec.MCIterations);
  for It := 1 to Cnt do
  begin
    for j := 0 to NF - 1 do H[j] := 1.0;
    RefDB := 0;
    SV := 1.0;
    for k := 0 to High(D.Sections) do
    begin
      Pert := Copy(Vals[k]);
      for i := 0 to High(Pert) do
      begin
        case D.Sections[k].Parts[i].Kind of
          pkR: Tol := Spec.RTolPct / 100;
          pkC: Tol := Spec.CTolPct / 100;
        else
          Tol := 0;
        end;
        if Tol > 0 then
        begin
          if Spec.MCGaussian then
            Pert[i] := Pert[i] * (1 + EnsureRange(GaussRand / 3, -1, 1) * Tol)
          else
            Pert[i] := Pert[i] * (1 + (2 * Random - 1) * Tol);
        end;
      end;
      for j := 0 to NF - 1 do
        H[j] := H[j] * SectionEvalMNA(D.Sections[k], Pert, cinit(0, TwoPi * D.MCFreq[j]), OAGs[j]);
      OAG := OpAmpGainAt(cinit(0, TwoPi * RefF), Spec.GBW, Spec.AolDB, Spec.UseGBW);
      SV := SV * SectionEvalMNA(D.Sections[k], Pert, cinit(0, TwoPi * RefF), OAG);
    end;
    RefDB := CMagDB(SV);
    for j := 0 to NF - 1 do
    begin
      M[j] := CMagDB(H[j]);
      if M[j] < D.MCMinDB[j] then D.MCMinDB[j] := M[j];
      if M[j] > D.MCMaxDB[j] then D.MCMaxDB[j] := M[j];
    end;
    if Length(D.MCCurves) < MCMaxCurves then
    begin
      SetLength(D.MCCurves, Length(D.MCCurves) + 1);
      D.MCCurves[High(D.MCCurves)] := Copy(M);
    end;
    SumG := SumG + RefDB;
    SumG2 := SumG2 + RefDB * RefDB;
    D.MCStats.RefGainMin := Min(D.MCStats.RefGainMin, RefDB);
    D.MCStats.RefGainMax := Max(D.MCStats.RefGainMax, RefDB);
    Fc := MeasureCutoff(Spec, D.MCFreq, M, RefDB);
    if not IsNan(Fc) then
    begin
      Inc(NFc);
      SumF := SumF + Fc;
      SumF2 := SumF2 + Fc * Fc;
      D.MCStats.FcMin := Min(D.MCStats.FcMin, Fc);
      D.MCStats.FcMax := Max(D.MCStats.FcMax, Fc);
    end;
  end;
  D.MCStats.Count := Cnt;
  D.MCStats.RefGainMean := SumG / Cnt;
  D.MCStats.RefGainStd := Sqrt(Max(0, SumG2 / Cnt - Sqr(SumG / Cnt)));
  if NFc > 0 then
  begin
    D.MCStats.FcMean := SumF / NFc;
    D.MCStats.FcStd := Sqrt(Max(0, SumF2 / NFc - Sqr(SumF / NFc)));
  end
  else
  begin
    D.MCStats.FcMean := NaN;
    D.MCStats.FcStd := NaN;
    D.MCStats.FcMin := NaN;
    D.MCStats.FcMax := NaN;
  end;
end;

{ ======================================================================== }
{                                  Eksport                                  }
{ ======================================================================== }

function PartPrefix(K: TPartKind): string;
begin
  case K of
    pkR: Result := 'R';
    pkC: Result := 'C';
    pkOpAmp: Result := 'U';
  end;
end;

{ Global reference: R101, R102 ... for trin 1, R201 ... for trin 2 }
function GlobalRef(const D: TFilterDesign; SecIdx, PartIdx: Integer): string;
var
  i, n: Integer;
  K: TPartKind;
begin
  K := D.Sections[SecIdx].Parts[PartIdx].Kind;
  n := 0;
  for i := 0 to PartIdx do
    if D.Sections[SecIdx].Parts[i].Kind = K then Inc(n);
  Result := Format('%s%d%.2d', [PartPrefix(K), SecIdx + 1, n]);
end;

function RoleText(const R: string): string;
begin
  if R = 'f' then Result := 'frekvens/Q-bestemmende'
  else if R = 'g' then Result := 'gain/summering'
  else if R = 'gain' then Result := 'gain-indstilling'
  else Result := R;
end;

procedure FilterBuildBOM(const D: TFilterDesign; var L: TBOMList);
var
  i, j: Integer;
  P: TPart;
  Grp, Tol: string;
begin
  if not D.Valid then Exit;
  for i := 0 to High(D.Sections) do
  begin
    Grp := Format('Filter trin %d (%s)', [i + 1, CircuitNames[D.Sections[i].Circuit]]);
    for j := 0 to High(D.Sections[i].Parts) do
    begin
      P := D.Sections[i].Parts[j];
      case P.Kind of
        pkR:
          begin
            Tol := FloatToStrDot(D.Spec.RTolPct, 3) + '% ' + ESeriesNames[D.Spec.RSeries];
            BOMAdd(L, GlobalRef(D, i, j), 'Modstand', FormatEng(P.Value, #$CE#$A9, 4), P.Value,
              Tol, '0603', 'Tyndfilm, ' + RoleText(P.Role) + ' (ideel ' +
              FormatEng(P.Ideal, #$CE#$A9, 5) + ')', Grp);
          end;
        pkC:
          begin
            Tol := FloatToStrDot(D.Spec.CTolPct, 3) + '% ' + ESeriesNames[D.Spec.CSeries];
            BOMAdd(L, GlobalRef(D, i, j), 'Kondensator', FormatEng(P.Value, 'F', 4), P.Value,
              Tol, '0805', 'C0G/NP0, ' + RoleText(P.Role) + ' (ideel ' +
              FormatEng(P.Ideal, 'F', 5) + ')', Grp);
          end;
        pkOpAmp:
          BOMAdd(L, GlobalRef(D, i, j), 'Op-amp', 'GBW >= ' +
            FormatEng(D.Sections[i].GBWRequired, 'Hz', 3), 0, '-', 'SOIC-8/SOT-23-5',
            'Op-amp, GBW valgt ' + FormatEng(D.Spec.GBW, 'Hz') + ', SR ' +
            FloatToStrDot(D.Spec.SlewRate * 1e-6, 4) + ' V/µs', Grp);
      end;
    end;
  end;
end;

function SpiceNode(const D: TFilterDesign; SecIdx, Node: Integer): string;
begin
  case Node of
    0: Result := '0';
    1: if SecIdx = 0 then Result := 'in' else Result := 'n' + IntToStr(SecIdx);
    2: if SecIdx = High(D.Sections) then Result := 'out' else Result := 'n' + IntToStr(SecIdx + 1);
  else
    Result := 's' + IntToStr(SecIdx + 1) + '_' + D.Sections[SecIdx].NodeNames[Node];
  end;
end;

function FilterPartRef(const D: TFilterDesign; SecIdx, PartIdx: Integer): string;
begin
  Result := GlobalRef(D, SecIdx, PartIdx);
end;

function FilterNodeName(const D: TFilterDesign; SecIdx, Node: Integer): string;
begin
  Result := SpiceNode(D, SecIdx, Node);
end;

procedure FilterBuildSpice(const D: TFilterDesign; N: TSpiceNetlist);
var
  i, j: Integer;
  P: TPart;
  S: TFilterSection;
  Ref: string;
begin
  if not D.Valid then Exit;
  N.Comment(Format('Aktivt filter: %s %s, orden %d, %d trin, %d op-amps',
    [ApproxNames[D.Spec.Approx], ResponseNames[D.Spec.Response], D.Spec.Order,
     Length(D.Sections), D.TotalOpAmps]));
  if D.Spec.Response in [frLowPass, frHighPass] then
    N.Comment('fc = ' + FormatSpice(D.Spec.Fc) + 'Hz')
  else
    N.Comment('f0 = ' + FormatSpice(D.Spec.F0) + 'Hz, BW = ' + FormatSpice(D.Spec.BW) + 'Hz');
  N.Comment('Komponentværdier: E-serie (R ' + ESeriesNames[D.Spec.RSeries] + ', C ' +
    ESeriesNames[D.Spec.CSeries] + ')');
  N.Blank;
  N.InputSource('VIN', 'in', '0', 0, D.StepT[High(D.StepT)]);
  for i := 0 to High(D.Sections) do
  begin
    S := D.Sections[i];
    N.Blank;
    N.Comment(Format('Trin %d: %s, %s, f0=%sHz, Q=%s, K=%s',
      [i + 1, SectionTypeNames[S.SType], CircuitNames[S.Circuit], FormatSpice(S.W0 / TwoPi),
       FloatToStrDot(S.Q, 5), FloatToStrDot(S.K * S.Sign, 5)]));
    for j := 0 to High(S.Parts) do
    begin
      P := S.Parts[j];
      Ref := GlobalRef(D, i, j);
      case P.Kind of
        pkR: N.Resistor(Ref, SpiceNode(D, i, P.N1), SpiceNode(D, i, P.N2), P.Value);
        pkC: N.Capacitor(Ref, SpiceNode(D, i, P.N1), SpiceNode(D, i, P.N2), P.Value);
        pkOpAmp: N.OpAmp(Ref, SpiceNode(D, i, P.N1), SpiceNode(D, i, P.N2),
          SpiceNode(D, i, P.N3), 'OPAMP_EE');
      end;
    end;
  end;
  N.Blank;
  N.DefineOpAmpModel('OPAMP_EE', Power(10, D.Spec.AolDB / 20), D.Spec.GBW, 10);
  N.ACAnalysis(100, D.Spec.FStart, D.Spec.FStop);
  N.TranAnalysisCommented(D.StepT[High(D.StepT)] / 2000, D.StepT[High(D.StepT)]);
end;

procedure FilterBuildCHeader(const D: TFilterDesign; H: TCHeaderWriter);
var
  i, j, NS: Integer;
  S: TFilterSection;
  P: TPart;
  Pre: string;
  FMax, FWarp: Double;
  Dg: TDigitalBiquad;
  Arr, ArrC: array of Double;
  AnalogArr: array of Double;
begin
  if not D.Valid then Exit;
  NS := Length(D.Sections);
  H.Section('Modul 1: Aktivt filter – overordnede parametre');
  H.DefineStr('FILTER_APPROX', ApproxNames[D.Spec.Approx]);
  H.DefineStr('FILTER_RESPONSE', ResponseNames[D.Spec.Response]);
  H.DefineInt('FILTER_ORDER', D.Spec.Order);
  H.DefineInt('FILTER_NUM_STAGES', NS);
  if D.Spec.Response in [frLowPass, frHighPass] then
    H.DefineFloat('FILTER_FC_HZ', D.Spec.Fc, 'knækfrekvens')
  else
  begin
    H.DefineFloat('FILTER_F0_HZ', D.Spec.F0, 'centerfrekvens');
    H.DefineFloat('FILTER_BW_HZ', D.Spec.BW, 'båndbredde');
  end;
  H.DefineFloat('FILTER_GAIN_DB', D.Spec.GainDB);
  if D.Spec.Approx in [faChebyshev, faElliptic] then
    H.DefineFloat('FILTER_RIPPLE_DB', D.Spec.RippleDB);
  if D.Spec.Approx in [faInvChebyshev, faElliptic] then
    H.DefineFloat('FILTER_STOPBAND_DB', D.Spec.StopAttenDB);

  SetLength(AnalogArr, NS * 6);
  for i := 0 to NS - 1 do
  begin
    S := D.Sections[i];
    Pre := Format('FILTER_STAGE%d_', [i + 1]);
    H.Section(Format('Trin %d: %s – %s', [i + 1, SectionTypeNames[S.SType], CircuitNames[S.Circuit]]));
    H.DefineFloat(Pre + 'F0_HZ', S.W0 / TwoPi, 'pol-frekvens');
    if S.Q > 0 then H.DefineFloat(Pre + 'Q', S.Q);
    if S.SType = stNotch then H.DefineFloat(Pre + 'FZ_HZ', S.Wz / TwoPi, 'nul-frekvens');
    H.DefineFloat(Pre + 'GAIN', S.K * S.Sign, 'naturlig forstærkning inkl. polaritet');
    for j := 0 to High(S.Parts) do
    begin
      P := S.Parts[j];
      case P.Kind of
        pkR: H.DefineFloat(Pre + GlobalRef(D, i, j) + '_OHM', P.Value, 'ideel ' + FloatToStrDot(P.Ideal, 6));
        pkC: H.DefineFloat(Pre + GlobalRef(D, i, j) + '_F', P.Value, 'ideel ' + FloatToStrDot(P.Ideal, 6));
      end;
    end;
    AnalogArr[i * 6 + 0] := S.Ideal.b2;
    AnalogArr[i * 6 + 1] := S.Ideal.b1;
    AnalogArr[i * 6 + 2] := S.Ideal.b0;
    AnalogArr[i * 6 + 3] := S.Ideal.a2;
    AnalogArr[i * 6 + 4] := S.Ideal.a1;
    AnalogArr[i * 6 + 5] := S.Ideal.a0;
  end;
  H.Section('Analoge sektioner H(s) = (b2 s^2 + b1 s + b0)/(a2 s^2 + a1 s + a0)');
  H.FloatArray('FILTER_ANALOG_SOS', AnalogArr,
    'Pr. trin: {b2, b1, b0, a2, a1, a0}  (s i rad/s)', 6);

  { Digitale biquads via bilineær transformation med prewarp }
  FMax := 0;
  for i := 0 to NS - 1 do
    FMax := Max(FMax, Max(D.Sections[i].W0, D.Sections[i].Wz) / TwoPi);
  if D.Spec.Response in [frLowPass, frHighPass] then FWarp := D.Spec.Fc else FWarp := D.Spec.F0;
  H.Section('Digital tvilling (bilineær transformation, prewarp ved ' +
    FormatEng(FWarp, 'Hz') + ')');
  H.DefineFloat('FILTER_SAMPLE_RATE_HZ', D.Spec.SampleRate);
  if (D.Spec.SampleRate > 2 * FMax) and (D.Spec.SampleRate > 2 * FWarp) then
  begin
    SetLength(Arr, NS * 5);
    SetLength(ArrC, NS * 5);
    for i := 0 to NS - 1 do
    begin
      Dg := BilinearSOS(D.Sections[i].Ideal, D.Spec.SampleRate, FWarp);
      Arr[i * 5 + 0] := Dg.b0; Arr[i * 5 + 1] := Dg.b1; Arr[i * 5 + 2] := Dg.b2;
      Arr[i * 5 + 3] := Dg.a1; Arr[i * 5 + 4] := Dg.a2;
      ArrC[i * 5 + 0] := Dg.b0; ArrC[i * 5 + 1] := Dg.b1; ArrC[i * 5 + 2] := Dg.b2;
      ArrC[i * 5 + 3] := -Dg.a1; ArrC[i * 5 + 4] := -Dg.a2;
    end;
    H.FloatArray('FILTER_SOS', Arr,
      'Direkte form I: y = b0 x + b1 x1 + b2 x2 - a1 y1 - a2 y2. Pr. trin {b0,b1,b2,a1,a2}', 5);
    H.FloatArray('FILTER_SOS_CMSIS', ArrC,
      'CMSIS-DSP arm_biquad_cascade_df1 format {b0,b1,b2,-a1,-a2}', 5);
  end
  else
    H.RawLine('/* Samplerate for lav i forhold til filterets poler/nuller (fs <= 2*fmax) – ' +
      'digitale koefficienter udeladt. Hæv FILTER_SAMPLE_RATE_HZ i modulet. */');
end;

function MCDistName(G: Boolean): string;
begin
  if G then Result := 'Gauss 3σ' else Result := 'uniform';
end;

function FilterSummaryText(const D: TFilterDesign): string;
var
  SL: TStringList;
  i, j: Integer;
  S: TFilterSection;
  Line: string;
begin
  SL := TStringList.Create;
  try
    if not D.Valid then
    begin
      SL.Add('FEJL: ' + D.ErrorText);
      Exit(SL.Text);
    end;
    SL.Add(Format('%s %s, orden %d – %d trin, %d op-amps i alt',
      [ApproxNames[D.Spec.Approx], ResponseNames[D.Spec.Response], D.Spec.Order,
       Length(D.Sections), D.TotalOpAmps]));
    SL.Add('');
    for i := 0 to High(D.Sections) do
    begin
      S := D.Sections[i];
      Line := Format('Trin %d: %s | %s | f0 = %s | Q = %s | K = %s',
        [i + 1, SectionTypeNames[S.SType], CircuitNames[S.Circuit],
         FormatEng(S.W0 / TwoPi, 'Hz', 5), FloatToStrDot(S.Q, 4), FloatToStrDot(S.K * S.Sign, 4)]);
      if S.SType = stNotch then
        Line := Line + ' | fz = ' + FormatEng(S.Wz / TwoPi, 'Hz', 5);
      SL.Add(Line);
      SL.Add(Format('   Peak (kumuleret) %s dB, GBW-krav %s, syntese-selvtest %s dB',
        [FloatToFixDot(S.PeakGainDB, 2), FormatEng(S.GBWRequired, 'Hz', 3),
         FloatToStrDot(S.SynthErrDB, 2)]));
      Line := '   ';
      for j := 0 to High(S.Parts) do
        if S.Parts[j].Kind = pkR then
          Line := Line + GlobalRef(D, i, j) + '=' + FormatEng(S.Parts[j].Value, #$CE#$A9, 4) + '  '
        else if S.Parts[j].Kind = pkC then
          Line := Line + GlobalRef(D, i, j) + '=' + FormatEng(S.Parts[j].Value, 'F', 4) + '  ';
      SL.Add(Line);
      if S.Notes <> '' then SL.Add('   Note: ' + S.Notes);
    end;
    if Length(D.Warnings) > 0 then
    begin
      SL.Add('');
      SL.Add('ADVARSLER:');
      for i := 0 to High(D.Warnings) do SL.Add(' • ' + D.Warnings[i]);
    end;
    if D.MCStats.Count > 0 then
    begin
      SL.Add('');
      SL.Add(Format('MONTE CARLO (%d iterationer, R %s%%, C %s%%, %s):',
        [D.MCStats.Count, FloatToStrDot(D.Spec.RTolPct, 3), FloatToStrDot(D.Spec.CTolPct, 3),
         MCDistName(D.Spec.MCGaussian)]));
      SL.Add(Format('  Ref.-gain: middel %s dB, σ %s dB, min %s, max %s dB',
        [FloatToFixDot(D.MCStats.RefGainMean, 3), FloatToFixDot(D.MCStats.RefGainStd, 3),
         FloatToFixDot(D.MCStats.RefGainMin, 3), FloatToFixDot(D.MCStats.RefGainMax, 3)]));
      if not IsNan(D.MCStats.FcMean) then
        SL.Add(Format('  fc/f0: middel %s, σ %s (%s %%), min %s, max %s',
          [FormatEng(D.MCStats.FcMean, 'Hz', 5), FormatEng(D.MCStats.FcStd, 'Hz', 3),
           FloatToStrDot(100 * D.MCStats.FcStd / D.MCStats.FcMean, 3),
           FormatEng(D.MCStats.FcMin, 'Hz', 5), FormatEng(D.MCStats.FcMax, 'Hz', 5)]));
    end;
    Result := SL.Text;
  finally
    SL.Free;
  end;
end;

{ ======================================================================== }
{                 ORDENSBEREGNING UD FRA TOLERANCE-SKEMA                    }
{ ======================================================================== }
{ Klassiske formler (fx Williams & Taylor, "Electronic Filter Design
  Handbook", kap. 2; Antoniou, "Digital Signal Processing", kap. 10):
    D = (10^(As/10) - 1) / (10^(Ap/10) - 1)
    Butterworth:        N >= log10(D) / (2 log10 Ws)
    Chebyshev I og II:  N >= acosh(sqrt D) / acosh(Ws)
    Elliptic:           N >= K(k) K'(k1) / (K'(k) K(k1)),  k = 1/Ws, k1 = 1/sqrt(D)
  Ws er den normaliserede selektivitet (stopkant/pasbåndskant efter
  LP-transformation). Bessel har ingen lukket form og findes numerisk.
  Hver orden kontrolleres desuden numerisk på programmets egne prototyper,
  så den overførte orden og fc/f0/BW garanteret opfylder skemaet. }

const
  OrdTolDB = 2e-4;   { numerisk tolerance (elliptiske ripple-toppe) }

function DefaultOrderReq: TOrderReq;
begin
  Result := Default(TOrderReq);
  Result.Response := frLowPass;
  Result.ApDB := 1.0;
  Result.AsDB := 40.0;
  Result.Fp := 1000;
  Result.Fs := 3000;
  Result.Fp1 := 900;
  Result.Fp2 := 1100;
  Result.Fs1 := 600;
  Result.Fs2 := 1600;
  Result.Margin := omPassExact;
end;

function ValidateOrderReq(const R: TOrderReq; out Msg: string): Boolean;
begin
  Result := False;
  Msg := '';
  if IsNan(R.ApDB) or IsNan(R.AsDB) or (R.ApDB <= 0) or (R.ApDB > 10) then
  begin
    Msg := 'A_p (pasbånd) skal ligge i ]0; 10] dB';
    Exit;
  end;
  if R.AsDB <= R.ApDB + 1 then
  begin
    Msg := 'A_s (stopbånd) skal være mindst 1 dB større end A_p';
    Exit;
  end;
  if R.AsDB > 200 then
  begin
    Msg := 'A_s over 200 dB er ikke meningsfuldt';
    Exit;
  end;
  case R.Response of
    frLowPass:
      if not ((R.Fp > 0) and (R.Fs > R.Fp)) then
      begin
        Msg := 'Lavpas kræver 0 < f_p < f_s';
        Exit;
      end;
    frHighPass:
      if not ((R.Fs > 0) and (R.Fp > R.Fs)) then
      begin
        Msg := 'Højpas kræver 0 < f_s < f_p';
        Exit;
      end;
    frBandPass:
      if not ((R.Fs1 > 0) and (R.Fs1 < R.Fp1) and (R.Fp1 < R.Fp2) and (R.Fp2 < R.Fs2)) then
      begin
        Msg := 'Båndpas kræver 0 < f_s1 < f_p1 < f_p2 < f_s2';
        Exit;
      end;
    frBandStop:
      if not ((R.Fp1 > 0) and (R.Fp1 < R.Fs1) and (R.Fs1 < R.Fs2) and (R.Fs2 < R.Fp2)) then
      begin
        Msg := 'Båndstop kræver 0 < f_p1 < f_s1 < f_s2 < f_p2';
        Exit;
      end;
  end;
  Result := True;
end;

{ |f^2 - F0^2| / f  (afstand i BP/BS-transformationen) }
function BPDist(const F, F0: Double): Double;
begin
  Result := Abs(F * F - F0 * F0) / F;
end;

function BandRatio(const R: TOrderReq; const F0: Double): Double;
begin
  if R.Response = frBandPass then
    Result := Min(BPDist(R.Fs1, F0), BPDist(R.Fs2, F0)) /
      Max(Max(BPDist(R.Fp1, F0), BPDist(R.Fp2, F0)), 1e-300)
  else
    Result := Min(BPDist(R.Fp1, F0), BPDist(R.Fp2, F0)) /
      Max(Max(BPDist(R.Fs1, F0), BPDist(R.Fs2, F0)), 1e-300);
end;

function OrderSelectivity(const R: TOrderReq; out F0: Double): Double;
const
  NScan = 2000;
var
  Lo, Hi, F, Best, BestF, A, B, C1, C2, R1, R2: Double;
  i, It: Integer;
begin
  F0 := 0;
  case R.Response of
    frLowPass:  Result := R.Fs / R.Fp;
    frHighPass: Result := R.Fp / R.Fs;
  else
    begin
      if R.Response = frBandPass then
      begin
        Lo := R.Fp1; Hi := R.Fp2;
      end
      else
      begin
        Lo := R.Fs1; Hi := R.Fs2;
      end;
      Best := -1;
      BestF := Sqrt(Lo * Hi);
      for i := 0 to NScan do
      begin
        F := Lo * Power(Hi / Lo, i / NScan);
        A := BandRatio(R, F);
        if A > Best then
        begin
          Best := A;
          BestF := F;
        end;
      end;
      { gylden-snit forfining i nabointervallet }
      A := Max(Lo, BestF * Power(Hi / Lo, -1 / NScan));
      B := Min(Hi, BestF * Power(Hi / Lo, 1 / NScan));
      for It := 1 to 80 do
      begin
        C1 := B - (B - A) * 0.6180339887498949;
        C2 := A + (B - A) * 0.6180339887498949;
        R1 := BandRatio(R, C1);
        R2 := BandRatio(R, C2);
        if R1 > R2 then B := C2 else A := C1;
      end;
      F := 0.5 * (A + B);
      if BandRatio(R, F) >= Best then BestF := F;
      F0 := BestF;
      Result := BandRatio(R, F0);
    end;
  end;
end;

{ Fuldstændigt elliptisk integral af 1. art via AGM }
function EllipK(const K: Double): Double;
var
  A, B, T: Double;
  i: Integer;
begin
  if K >= 1 then Exit(Infinity);
  A := 1.0;
  B := Sqrt((1 - K) * (1 + K));
  for i := 1 to 60 do
  begin
    T := 0.5 * (A + B);
    B := Sqrt(A * B);
    A := T;
    if Abs(A - B) <= 1e-16 * A then Break;
  end;
  Result := Pi / (2 * A);
end;

function OrderAnalytic(Approx: TFilterApprox; ApDB, AsDB, OmegaS: Double): Double;
var
  D, K, K1: Double;
begin
  Result := NaN;
  if (OmegaS <= 1) or (ApDB <= 0) or (AsDB <= ApDB) then Exit;
  D := (Power(10, AsDB / 10) - 1) / (Power(10, ApDB / 10) - 1);
  case Approx of
    faButterworth:
      Result := Log10(D) / (2 * Log10(OmegaS));
    faChebyshev, faInvChebyshev:
      Result := ArcCosH(Sqrt(D)) / ArcCosH(OmegaS);
    faElliptic:
      begin
        K := 1 / OmegaS;
        K1 := 1 / Sqrt(D);
        Result := EllipK(K) * EllipK(Sqrt((1 - K1) * (1 + K1))) /
          (EllipK(Sqrt((1 - K) * (1 + K))) * EllipK(K1));
      end;
    faBessel:
      Result := NaN;
  end;
end;

{ Reference (maks. i pasbåndet) relativt til DC for prototypen: lige ordens
  Chebyshev I/Elliptic er DC-normaliseret, så ripple-toppene ligger Ap over. }
function ProtoRefDB(Approx: TFilterApprox; N: Integer; ApDB: Double): Double;
begin
  if (Approx in [faChebyshev, faElliptic]) and not Odd(N) then
    Result := ApDB
  else
    Result := 0;
end;

function AttFromProto(const P: TComplexArray; const Z: TDoubleDynArray;
  RefDB, W: Double): Double;
begin
  Result := RefDB - 10 * Log10(Max(ProtoMag2(P, Z, W), 1e-300));
end;

function ProtoAttenDB(Approx: TFilterApprox; N: Integer; ApDB, AsDB, W: Double): Double;
var
  P: TComplexArray;
  Z: TDoubleDynArray;
begin
  PrototypeLP(Approx, N, ApDB, AsDB, P, Z);
  Result := AttFromProto(P, Z, ProtoRefDB(Approx, N, ApDB), W);
end;

{ Højeste w hvor dæmpningen stadig er <= Ap (pasbåndskant). Grovsøgningen
  tolererer OrdTolDB, så elliptiske ripple-toppe (= Ap +/- afrunding) ikke
  opfattes som kanten; selve kanten findes med eksakt Ap ved bisektion. }
function FindWp(const P: TComplexArray; const Z: TDoubleDynArray; RefDB, ApDB: Double): Double;
var
  Lo, Hi, Mid: Double;
  i: Integer;
begin
  Lo := 1e-4;
  if AttFromProto(P, Z, RefDB, Lo) > ApDB + OrdTolDB then Exit(Lo);
  Hi := Lo;
  while Hi < 1e7 do
  begin
    Hi := Hi * 1.004;
    if AttFromProto(P, Z, RefDB, Hi) > ApDB + OrdTolDB then Break;
    Lo := Hi;
  end;
  for i := 1 to 80 do
  begin
    Mid := Sqrt(Lo * Hi);
    if AttFromProto(P, Z, RefDB, Mid) > ApDB then Hi := Mid else Lo := Mid;
  end;
  Result := Lo;
end;

{ Laveste w hvorfra dæmpningen altid er >= As (stopbåndskant); Inf hvis aldrig.
  Tolerancen skaleres svagt med As (1e-5·As) som sikkerhedsmargin for
  afrunding i meget dybe stopbånd. }
function FindWs(const P: TComplexArray; const Z: TDoubleDynArray; RefDB, AsDB: Double): Double;
var
  Lo, Hi, Mid, Tol: Double;
  i: Integer;
begin
  Tol := Max(OrdTolDB, 1e-5 * AsDB);
  Hi := 1e7;
  if AttFromProto(P, Z, RefDB, Hi) < AsDB - Tol then Exit(Infinity);
  Lo := Hi;
  while Lo > 1e-4 do
  begin
    Lo := Lo / 1.004;
    if AttFromProto(P, Z, RefDB, Lo) < AsDB - Tol then Break;
    Hi := Lo;
  end;
  for i := 1 to 80 do
  begin
    Mid := Sqrt(Lo * Hi);
    if AttFromProto(P, Z, RefDB, Mid) < AsDB then Lo := Mid else Hi := Mid;
  end;
  Result := Hi;
end;

function EstimateOrder(const R: TOrderReq; Approx: TFilterApprox): TOrderResult;
var
  Msg: string;
  OmS, F0, Wp, Ws, RefDB, VPass, VStop: Double;
  MFc, MF0, MBW: Double;
  N, NMax: Integer;
  P: TComplexArray;
  Z: TDoubleDynArray;
  Found: Boolean;

  function MapW(const F: Double): Double;
  begin
    case R.Response of
      frLowPass:  MapW := F / MFc;
      frHighPass: MapW := MFc / F;
      frBandPass: MapW := BPDist(F, MF0) / MBW;
    else
      MapW := MBW / Max(BPDist(F, MF0), 1e-300);
    end;
  end;

  function Att(const F: Double): Double;
  begin
    Att := AttFromProto(P, Z, RefDB, MapW(F));
  end;

begin
  Result := Default(TOrderResult);
  Result.Approx := Approx;
  Result.Feasible := False;
  Result.NExact := NaN;
  Result.AttFp := NaN;
  Result.AttFs := NaN;
  if not ValidateOrderReq(R, Msg) then
  begin
    Result.Msg := Msg;
    Exit;
  end;
  OmS := OrderSelectivity(R, F0);
  Result.Selectivity := OmS;
  Result.NExact := OrderAnalytic(Approx, R.ApDB, R.AsDB, OmS);
  if R.Response in [frLowPass, frHighPass] then NMax := OrderMaxLP else NMax := OrderMaxProtoBPBS;

  Found := False;
  Wp := 1;
  Ws := Infinity;
  RefDB := 0;
  P := nil;
  Z := nil;
  for N := 1 to NMax do
  begin
    PrototypeLP(Approx, N, R.ApDB, R.AsDB, P, Z);
    RefDB := ProtoRefDB(Approx, N, R.ApDB);
    Wp := FindWp(P, Z, RefDB, R.ApDB);
    Ws := FindWs(P, Z, RefDB, R.AsDB);
    if (not IsInfinite(Ws)) and (Ws / Wp <= OmS * (1 + 1e-9)) then
    begin
      Found := True;
      Result.NProto := N;
      Break;
    end;
  end;
  if not Found then
  begin
    if R.Response in [frLowPass, frHighPass] then
      Result.Msg := Format('Kræver orden > %d – løsn kravene', [OrderMaxLP])
    else
      Result.Msg := Format('Kræver orden > %d – løsn kravene', [2 * OrderMaxProtoBPBS]);
    Exit;
  end;
  Result.Feasible := True;
  if R.Response in [frLowPass, frHighPass] then
    Result.Order := Result.NProto
  else
    Result.Order := 2 * Result.NProto;

  { Skalering: VPass = værdi der rammer pasbåndskanten præcist,
    VStop = værdi der rammer stopbåndskanten præcist }
  MF0 := F0;
  case R.Response of
    frLowPass:
      begin
        VPass := R.Fp / Wp;
        VStop := R.Fs / Ws;
      end;
    frHighPass:
      begin
        VPass := R.Fp * Wp;
        VStop := R.Fs * Ws;
      end;
    frBandPass:
      begin
        VPass := Max(BPDist(R.Fp1, F0), BPDist(R.Fp2, F0)) / Wp;
        VStop := Min(BPDist(R.Fs1, F0), BPDist(R.Fs2, F0)) / Ws;
      end;
  else
    begin
      VPass := Wp * Min(BPDist(R.Fp1, F0), BPDist(R.Fp2, F0));
      VStop := Ws * Max(BPDist(R.Fs1, F0), BPDist(R.Fs2, F0));
    end;
  end;
  case R.Margin of
    omPassExact: MFc := VPass;
    omStopExact: MFc := VStop;
  else
    MFc := Sqrt(VPass * VStop);
  end;
  MBW := MFc;
  if R.Response in [frLowPass, frHighPass] then
  begin
    Result.Fc := MFc;
    Result.AttFp := Att(R.Fp);
    Result.AttFs := Att(R.Fs);
  end
  else
  begin
    Result.F0 := MF0;
    Result.BW := MBW;
    Result.AttFp := Max(Att(R.Fp1), Att(R.Fp2));
    Result.AttFs := Min(Att(R.Fs1), Att(R.Fs2));
  end;
  if Approx = faBessel then
    Result.Msg := 'Bessel vælges for lineær fase/ingen oversving, ikke for stejlhed'
  else if (Approx in [faChebyshev, faElliptic]) and (R.ApDB > 3) then
    Result.Msg := 'Stor ripple – kontrollér at A_p er ment som ripple'
  else
    Result.Msg := 'OK';
end;

function EstimateAllOrders(const R: TOrderReq): TOrderResultArray;
var
  A: TFilterApprox;
begin
  for A := Low(TFilterApprox) to High(TFilterApprox) do
    Result[A] := EstimateOrder(R, A);
end;

function OrderReportText(const R: TOrderReq; const Res: TOrderResultArray): string;
var
  SL: TStringList;
  A: TFilterApprox;
  Msg, NStr, FStr: string;
  F0: Double;
begin
  SL := TStringList.Create;
  try
    SL.Add('ORDENSBEREGNING UD FRA TOLERANCE-SKEMA');
    SL.Add('======================================');
    if not ValidateOrderReq(R, Msg) then
    begin
      SL.Add('Ugyldige krav: ' + Msg);
      Result := SL.Text;
      Exit;
    end;
    SL.Add('Filtertype: ' + ResponseNames[R.Response]);
    SL.Add(Format('A_p = %s dB (maks. dæmpning i pasbåndet), A_s = %s dB (min. i stopbåndet)',
      [FloatToStrDot(R.ApDB, 3), FloatToStrDot(R.AsDB, 3)]));
    case R.Response of
      frLowPass, frHighPass:
        SL.Add(Format('f_p = %s, f_s = %s', [FormatEng(R.Fp, 'Hz'), FormatEng(R.Fs, 'Hz')]));
    else
      SL.Add(Format('f_p1 = %s, f_p2 = %s, f_s1 = %s, f_s2 = %s',
        [FormatEng(R.Fp1, 'Hz'), FormatEng(R.Fp2, 'Hz'), FormatEng(R.Fs1, 'Hz'), FormatEng(R.Fs2, 'Hz')]));
    end;
    SL.Add(Format('Normaliseret selektivitet Omega_s = %s', [FloatToStrDot(OrderSelectivity(R, F0), 5)]));
    if R.Response in [frBandPass, frBandStop] then
      SL.Add(Format('Optimal (geometrisk) centerfrekvens f_0 = %s', [FormatEng(F0, 'Hz')]));
    SL.Add('Margin: ' + OrderMarginNames[R.Margin]);
    SL.Add('');
    for A := Low(TFilterApprox) to High(TFilterApprox) do
    begin
      if IsNan(Res[A].NExact) then NStr := '—'
      else if R.Response in [frBandPass, frBandStop] then NStr := FloatToStrDot(2 * Res[A].NExact, 3)
      else NStr := FloatToStrDot(Res[A].NExact, 3);
      if not Res[A].Feasible then
      begin
        SL.Add(Format('%-18s N_teori = %-7s  %s', [ApproxNames[A], NStr, Res[A].Msg]));
        Continue;
      end;
      if R.Response in [frLowPass, frHighPass] then
        FStr := 'f_c = ' + FormatEng(Res[A].Fc, 'Hz')
      else
        FStr := 'f_0 = ' + FormatEng(Res[A].F0, 'Hz') + ', BW = ' + FormatEng(Res[A].BW, 'Hz');
      SL.Add(Format('%-18s N_teori = %-7s  orden = %2d   %s', [ApproxNames[A], NStr, Res[A].Order, FStr]));
      SL.Add(Format('%-18s opnået: %s dB ved pasbåndskant, %s dB ved stopbåndskant',
        ['', FloatToStrDot(Res[A].AttFp, 3), FloatToStrDot(Res[A].AttFs, 2)]));
    end;
    SL.Add('');
    SL.Add('Dæmpning er regnet relativt til maksimum i pasbåndet. f_c/f_0/BW er i');
    SL.Add('programmets konvention (-3 dB for Butterworth/Bessel/Inv. Chebyshev,');
    SL.Add('ripple-kant for Chebyshev I/Elliptic) og kan overføres direkte.');
    if R.Response in [frBandPass, frBandStop] then
      SL.Add('BP/BS: orden og N_teori er samlet orden (2 x LP-prototypens orden).');
    SL.Add('Tip: E-serie-afrunding og tolerancer flytter kanterne. Læg et par dB');
    SL.Add('ekstra i A_s eller vælg "Midt imellem", og kontrollér med Monte Carlo.');
    Result := SL.Text;
  finally
    SL.Free;
  end;
end;

procedure OrderReqToJSON(const R: TOrderReq; Obj: TJSONObject);
begin
  Obj.Add('apDB', R.ApDB);
  Obj.Add('asDB', R.AsDB);
  Obj.Add('fp', R.Fp);
  Obj.Add('fs', R.Fs);
  Obj.Add('fp1', R.Fp1);
  Obj.Add('fp2', R.Fp2);
  Obj.Add('fs1', R.Fs1);
  Obj.Add('fs2', R.Fs2);
  Obj.Add('margin', Ord(R.Margin));
end;

function OrderReqFromJSON(Obj: TJSONObject): TOrderReq;
var
  D: TOrderReq;
begin
  D := DefaultOrderReq;
  Result := D;
  if Obj = nil then Exit;
  Result.ApDB := JSONGetFloat(Obj, 'apDB', D.ApDB);
  Result.AsDB := JSONGetFloat(Obj, 'asDB', D.AsDB);
  Result.Fp := JSONGetFloat(Obj, 'fp', D.Fp);
  Result.Fs := JSONGetFloat(Obj, 'fs', D.Fs);
  Result.Fp1 := JSONGetFloat(Obj, 'fp1', D.Fp1);
  Result.Fp2 := JSONGetFloat(Obj, 'fp2', D.Fp2);
  Result.Fs1 := JSONGetFloat(Obj, 'fs1', D.Fs1);
  Result.Fs2 := JSONGetFloat(Obj, 'fs2', D.Fs2);
  Result.Margin := TOrderMargin(EnsureRange(JSONGetInt(Obj, 'margin', Ord(D.Margin)), 0, Ord(High(TOrderMargin))));
end;

{ ======================================================================== }
{                                   JSON                                    }
{ ======================================================================== }

procedure SpecToJSON(const S: TFilterSpec; Obj: TJSONObject);
begin
  Obj.Add('response', Ord(S.Response));
  Obj.Add('approx', Ord(S.Approx));
  Obj.Add('order', S.Order);
  Obj.Add('fc', S.Fc);
  Obj.Add('f0', S.F0);
  Obj.Add('bw', S.BW);
  Obj.Add('rippleDB', S.RippleDB);
  Obj.Add('stopDB', S.StopAttenDB);
  Obj.Add('gainDB', S.GainDB);
  Obj.Add('topology', Ord(S.Topology));
  Obj.Add('notchReal', Ord(S.NotchReal));
  Obj.Add('lockMode', Ord(S.LockMode));
  Obj.Add('cBase', S.CBase);
  Obj.Add('rBase', S.RBase);
  Obj.Add('rSeries', ESeriesNames[S.RSeries]);
  Obj.Add('cSeries', ESeriesNames[S.CSeries]);
  Obj.Add('rTolPct', S.RTolPct);
  Obj.Add('cTolPct', S.CTolPct);
  Obj.Add('qSort', S.QSort);
  Obj.Add('gbw', S.GBW);
  Obj.Add('aolDB', S.AolDB);
  Obj.Add('slewRate', S.SlewRate);
  Obj.Add('signalVpk', S.SignalVpk);
  Obj.Add('useGBW', S.UseGBW);
  Obj.Add('mcIterations', S.MCIterations);
  Obj.Add('mcGaussian', S.MCGaussian);
  Obj.Add('fStart', S.FStart);
  Obj.Add('fStop', S.FStop);
  Obj.Add('nPoints', S.NPoints);
  Obj.Add('sampleRate', S.SampleRate);
  Obj.Add('supplyMode', Ord(S.SupplyMode));
  Obj.Add('vPos', S.VPos);
  Obj.Add('vNeg', S.VNeg);
  Obj.Add('vRefMode', Ord(S.VRefMode));
  Obj.Add('vRefOwn', S.VRefOwn);
  Obj.Add('outHeadLo', S.OutHeadLo);
  Obj.Add('outHeadHi', S.OutHeadHi);
  Obj.Add('cmHeadLo', S.CMHeadLo);
  Obj.Add('cmHeadHi', S.CMHeadHi);
  Obj.Add('en', S.EnV);
  Obj.Add('in', S.InA);
  Obj.Add('fcEn', S.FcEn);
  Obj.Add('fcIn', S.FcIn);
  Obj.Add('tempC', S.TempC);
  Obj.Add('noiseAuto', S.NoiseAuto);
  Obj.Add('noiseF1', S.NoiseF1);
  Obj.Add('noiseF2', S.NoiseF2);
  Obj.Add('rBias', S.RBias);
  Obj.Add('fLow', S.FLow);
end;

function SpecFromJSON(Obj: TJSONObject): TFilterSpec;
var
  D: TFilterSpec;
begin
  D := DefaultFilterSpec;
  Result := D;
  if Obj = nil then Exit;
  Result.Response := TFilterResponse(EnsureRange(JSONGetInt(Obj, 'response', Ord(D.Response)), 0, Ord(High(TFilterResponse))));
  Result.Approx := TFilterApprox(EnsureRange(JSONGetInt(Obj, 'approx', Ord(D.Approx)), 0, Ord(High(TFilterApprox))));
  Result.Order := JSONGetInt(Obj, 'order', D.Order);
  Result.Fc := JSONGetFloat(Obj, 'fc', D.Fc);
  Result.F0 := JSONGetFloat(Obj, 'f0', D.F0);
  Result.BW := JSONGetFloat(Obj, 'bw', D.BW);
  Result.RippleDB := JSONGetFloat(Obj, 'rippleDB', D.RippleDB);
  Result.StopAttenDB := JSONGetFloat(Obj, 'stopDB', D.StopAttenDB);
  Result.GainDB := JSONGetFloat(Obj, 'gainDB', D.GainDB);
  Result.Topology := TFilterTopology(EnsureRange(JSONGetInt(Obj, 'topology', Ord(D.Topology)), 0, Ord(High(TFilterTopology))));
  Result.NotchReal := TNotchRealization(EnsureRange(JSONGetInt(Obj, 'notchReal', Ord(D.NotchReal)), 0, Ord(High(TNotchRealization))));
  Result.LockMode := TLockMode(EnsureRange(JSONGetInt(Obj, 'lockMode', Ord(D.LockMode)), 0, Ord(High(TLockMode))));
  Result.CBase := JSONGetFloat(Obj, 'cBase', D.CBase);
  Result.RBase := JSONGetFloat(Obj, 'rBase', D.RBase);
  Result.RSeries := ESeriesFromName(JSONGetStr(Obj, 'rSeries', ''), D.RSeries);
  Result.CSeries := ESeriesFromName(JSONGetStr(Obj, 'cSeries', ''), D.CSeries);
  Result.RTolPct := JSONGetFloat(Obj, 'rTolPct', D.RTolPct);
  Result.CTolPct := JSONGetFloat(Obj, 'cTolPct', D.CTolPct);
  Result.QSort := JSONGetBool(Obj, 'qSort', D.QSort);
  Result.GBW := JSONGetFloat(Obj, 'gbw', D.GBW);
  Result.AolDB := JSONGetFloat(Obj, 'aolDB', D.AolDB);
  Result.SlewRate := JSONGetFloat(Obj, 'slewRate', D.SlewRate);
  Result.SignalVpk := JSONGetFloat(Obj, 'signalVpk', D.SignalVpk);
  Result.UseGBW := JSONGetBool(Obj, 'useGBW', D.UseGBW);
  Result.MCIterations := JSONGetInt(Obj, 'mcIterations', D.MCIterations);
  Result.MCGaussian := JSONGetBool(Obj, 'mcGaussian', D.MCGaussian);
  Result.FStart := JSONGetFloat(Obj, 'fStart', D.FStart);
  Result.FStop := JSONGetFloat(Obj, 'fStop', D.FStop);
  Result.NPoints := JSONGetInt(Obj, 'nPoints', D.NPoints);
  Result.SampleRate := JSONGetFloat(Obj, 'sampleRate', D.SampleRate);
  Result.SupplyMode := TSupplyMode(EnsureRange(JSONGetInt(Obj, 'supplyMode', Ord(D.SupplyMode)), 0, Ord(High(TSupplyMode))));
  Result.VPos := JSONGetFloat(Obj, 'vPos', D.VPos);
  Result.VNeg := JSONGetFloat(Obj, 'vNeg', D.VNeg);
  Result.VRefMode := TVRefMode(EnsureRange(JSONGetInt(Obj, 'vRefMode', Ord(D.VRefMode)), 0, Ord(High(TVRefMode))));
  Result.VRefOwn := JSONGetFloat(Obj, 'vRefOwn', D.VRefOwn);
  Result.OutHeadLo := JSONGetFloat(Obj, 'outHeadLo', D.OutHeadLo);
  Result.OutHeadHi := JSONGetFloat(Obj, 'outHeadHi', D.OutHeadHi);
  Result.CMHeadLo := JSONGetFloat(Obj, 'cmHeadLo', D.CMHeadLo);
  Result.CMHeadHi := JSONGetFloat(Obj, 'cmHeadHi', D.CMHeadHi);
  Result.EnV := JSONGetFloat(Obj, 'en', D.EnV);
  Result.InA := JSONGetFloat(Obj, 'in', D.InA);
  Result.FcEn := JSONGetFloat(Obj, 'fcEn', D.FcEn);
  Result.FcIn := JSONGetFloat(Obj, 'fcIn', D.FcIn);
  Result.TempC := JSONGetFloat(Obj, 'tempC', D.TempC);
  Result.NoiseAuto := JSONGetBool(Obj, 'noiseAuto', D.NoiseAuto);
  Result.NoiseF1 := JSONGetFloat(Obj, 'noiseF1', D.NoiseF1);
  Result.NoiseF2 := JSONGetFloat(Obj, 'noiseF2', D.NoiseF2);
  Result.RBias := JSONGetFloat(Obj, 'rBias', D.RBias);
  Result.FLow := JSONGetFloat(Obj, 'fLow', D.FLow);
end;

{ ======================================================================== }
{                          OP-AMP APPLIKATIONSBIBLIOTEK                     }
{ ======================================================================== }

procedure PAdd(var A: TOAParamArray; const Key, Caption, UnitStr: string; const V: Double);
var
  N: Integer;
begin
  N := Length(A);
  SetLength(A, N + 1);
  A[N].Key := Key;
  A[N].Caption := Caption;
  A[N].UnitStr := UnitStr;
  A[N].Value := V;
end;

procedure RAdd(var O: TOAOutput; const Caption: string; const V: Double; const UnitStr: string;
  const Note: string = '');
var
  N: Integer;
begin
  N := Length(O.Results);
  SetLength(O.Results, N + 1);
  O.Results[N].Caption := Caption;
  O.Results[N].Value := V;
  O.Results[N].UnitStr := UnitStr;
  O.Results[N].Note := Note;
end;

function OAParam(const P: TOAParamArray; const Key: string; const Default: Double): Double;
var
  i: Integer;
begin
  for i := 0 to High(P) do
    if SameText(P[i].Key, Key) then Exit(P[i].Value);
  Result := Default;
end;

procedure AddOpAmpParams(var A: TOAParamArray);
begin
  PAdd(A, 'GBW', 'Op-amp GBW', 'Hz', 10e6);
  PAdd(A, 'SR', 'Slew rate', 'V/s', 10e6);
  PAdd(A, 'AOL', 'Open-loop gain (DC)', 'dB', 110);
  PAdd(A, 'VOS', 'Offsetspænding V_os', 'V', 100e-6);
  PAdd(A, 'IB', 'Bias-strøm I_b', 'A', 10e-12);
  PAdd(A, 'EN', 'Spændingsstøj e_n', 'V/√Hz', 10e-9);
  PAdd(A, 'IN', 'Strømstøj i_n', 'A/√Hz', 1e-15);
end;

function OAAppDefaultParams(App: TOAApp): TOAParamArray;
begin
  Result := nil;
  case App of
    oaInverting:
      begin
        PAdd(Result, 'RIN', 'R_in', 'Ω', 10e3);
        PAdd(Result, 'RF', 'R_f', 'Ω', 100e3);
        PAdd(Result, 'VIN', 'Indgangsamplitude (peak)', 'V', 0.1);
        PAdd(Result, 'T', 'Temperatur', '°C', 25);
        AddOpAmpParams(Result);
      end;
    oaNonInverting:
      begin
        PAdd(Result, 'RG', 'R_g (til GND)', 'Ω', 1e3);
        PAdd(Result, 'RF', 'R_f', 'Ω', 9e3);
        PAdd(Result, 'VIN', 'Indgangsamplitude (peak)', 'V', 0.1);
        PAdd(Result, 'T', 'Temperatur', '°C', 25);
        AddOpAmpParams(Result);
      end;
    oaSumming:
      begin
        PAdd(Result, 'R1', 'R1', 'Ω', 10e3);
        PAdd(Result, 'R2', 'R2', 'Ω', 20e3);
        PAdd(Result, 'R3', 'R3', 'Ω', 40e3);
        PAdd(Result, 'RF', 'R_f', 'Ω', 10e3);
        PAdd(Result, 'V1', 'V1', 'V', 1);
        PAdd(Result, 'V2', 'V2', 'V', 1);
        PAdd(Result, 'V3', 'V3', 'V', 1);
        AddOpAmpParams(Result);
      end;
    oaDifference:
      begin
        PAdd(Result, 'R1', 'R1 (V1 -> inv. indgang)', 'Ω', 10e3);
        PAdd(Result, 'R2', 'R2 (feedback)', 'Ω', 100e3);
        PAdd(Result, 'R3', 'R3 (V2 -> ikke-inv.)', 'Ω', 10e3);
        PAdd(Result, 'R4', 'R4 (ikke-inv. -> GND)', 'Ω', 100e3);
        PAdd(Result, 'V1', 'V1', 'V', 1.00);
        PAdd(Result, 'V2', 'V2', 'V', 1.01);
        PAdd(Result, 'VCM', 'Common-mode spænding', 'V', 10);
        PAdd(Result, 'TOL', 'Modstandstolerance', '%', 0.1);
        AddOpAmpParams(Result);
      end;
    oaInAmp:
      begin
        PAdd(Result, 'RG', 'R_G (gain-modstand)', 'Ω', 2.2e3);
        PAdd(Result, 'R', 'R (feedback, indgangstrin, 2 stk.)', 'Ω', 24.9e3);
        PAdd(Result, 'R1', 'R1 (differenstrin)', 'Ω', 10e3);
        PAdd(Result, 'R2', 'R2 (differenstrin)', 'Ω', 10e3);
        PAdd(Result, 'TOL', 'Modstandstolerance', '%', 0.1);
        PAdd(Result, 'VCM', 'Common-mode spænding', 'V', 5);
        PAdd(Result, 'VD', 'Differensindgang', 'V', 10e-3);
        PAdd(Result, 'GTARGET', 'Ønsket samlet gain (til R_G-design)', 'V/V', 100);
        AddOpAmpParams(Result);
      end;
    oaTIA:
      begin
        PAdd(Result, 'RF', 'R_f (transimpedans)', 'Ω', 100e3);
        PAdd(Result, 'CD', 'Fotodiode-kapacitans', 'F', 20e-12);
        PAdd(Result, 'CCM', 'Op-amp indgangskapacitans (CM+diff)', 'F', 5e-12);
        PAdd(Result, 'QT', 'Mål-Q (0.707 = Butterworth)', '', 0.7071);
        PAdd(Result, 'IPH', 'Fotostrøm (fuld skala)', 'A', 10e-6);
        PAdd(Result, 'T', 'Temperatur', '°C', 25);
        AddOpAmpParams(Result);
      end;
    oaCurrentSense:
      begin
        PAdd(Result, 'MODE', 'Tilstand (0 = low-side, 1 = high-side)', '', 1);
        PAdd(Result, 'RSH', 'Shunt-modstand', 'Ω', 10e-3);
        PAdd(Result, 'IMAX', 'Maks. strøm', 'A', 5);
        PAdd(Result, 'G', 'Differensforstærkning R2/R1', 'V/V', 50);
        PAdd(Result, 'R1', 'R1 (indgangsmodstande)', 'Ω', 1e3);
        PAdd(Result, 'TOL', 'Modstandstolerance', '%', 0.1);
        PAdd(Result, 'VCM', 'Common-mode (high-side skinne)', 'V', 12);
        PAdd(Result, 'CMRR', 'Op-amp CMRR', 'dB', 100);
        PAdd(Result, 'VFS', 'ADC fuld skala', 'V', 3.3);
        AddOpAmpParams(Result);
      end;
    oaHowland:
      begin
        PAdd(Result, 'VIN', 'Styrespænding', 'V', 1);
        PAdd(Result, 'R1', 'R1 (inv. -> GND)', 'Ω', 10e3);
        PAdd(Result, 'R2', 'R2 (inv. -> udgang)', 'Ω', 10e3);
        PAdd(Result, 'R3', 'R3 (V_in -> last-node)', 'Ω', 1e3);
        PAdd(Result, 'R4', 'R4 (udgang -> last-node)', 'Ω', 1e3);
        PAdd(Result, 'RL', 'Lastmodstand', 'Ω', 1e3);
        PAdd(Result, 'TOL', 'Modstandstolerance', '%', 0.1);
        PAdd(Result, 'VSAT', 'Maks. udgangssving', 'V', 13);
        AddOpAmpParams(Result);
      end;
    oaRectifier:
      begin
        PAdd(Result, 'VIN', 'Indgangsamplitude (peak)', 'V', 1);
        PAdd(Result, 'F', 'Signalfrekvens', 'Hz', 10e3);
        PAdd(Result, 'VD', 'Diode-spændingsfald', 'V', 0.6);
        PAdd(Result, 'R', 'Modstande (alle ens)', 'Ω', 10e3);
        AddOpAmpParams(Result);
      end;
    oaPeakDetector:
      begin
        PAdd(Result, 'CH', 'Holdekondensator', 'F', 10e-9);
        PAdd(Result, 'ILEAK', 'Lækstrøm (diode/switch)', 'A', 100e-12);
        PAdd(Result, 'IOMAX', 'Op-amp maks. udgangsstrøm', 'A', 20e-3);
        PAdd(Result, 'RON', 'Switch/diode modstand', 'Ω', 50);
        PAdd(Result, 'QINJ', 'Ladningsinjektion', 'C', 5e-12);
        PAdd(Result, 'DV', 'Maks. spændingsspring', 'V', 5);
        PAdd(Result, 'NBITS', 'ADC-opløsning', 'bit', 12);
        PAdd(Result, 'VFS', 'ADC fuld skala', 'V', 5);
        PAdd(Result, 'THOLD', 'Holdetid', 's', 1e-3);
        AddOpAmpParams(Result);
      end;
    oaComparator:
      begin
        PAdd(Result, 'VREF', 'Referencespænding', 'V', 2.5);
        PAdd(Result, 'R1', 'R1 (V_ref -> +)', 'Ω', 10e3);
        PAdd(Result, 'R2', 'R2 (udgang -> +)', 'Ω', 100e3);
        PAdd(Result, 'VOH', 'Udgang høj', 'V', 5);
        PAdd(Result, 'VOL', 'Udgang lav', 'V', 0);
        PAdd(Result, 'VTHT', 'Design: øvre tærskel', 'V', 3.0);
        PAdd(Result, 'VTLT', 'Design: nedre tærskel', 'V', 2.6);
      end;
    oaNoise:
      begin
        PAdd(Result, 'RS', 'Kildemodstand R_s', 'Ω', 1e3);
        PAdd(Result, 'RG', 'R_g', 'Ω', 1e3);
        PAdd(Result, 'RF', 'R_f', 'Ω', 99e3);
        PAdd(Result, 'FCE', '1/f-hjørne for e_n', 'Hz', 10);
        PAdd(Result, 'FCI', '1/f-hjørne for i_n', 'Hz', 100);
        PAdd(Result, 'FL', 'Nedre integrationsgrænse', 'Hz', 0.1);
        PAdd(Result, 'FH', 'Øvre integrationsgrænse', 'Hz', 20e3);
        PAdd(Result, 'VSIG', 'Signal (RMS, indgang)', 'V', 10e-3);
        PAdd(Result, 'T', 'Temperatur', '°C', 25);
        PAdd(Result, 'GBW', 'Op-amp GBW', 'Hz', 10e6);
        PAdd(Result, 'EN', 'Spændingsstøj e_n (hvid)', 'V/√Hz', 5e-9);
        PAdd(Result, 'IN', 'Strømstøj i_n (hvid)', 'A/√Hz', 1e-12);
      end;
    oaRiso:
      begin
        PAdd(Result, 'CL', 'Kapacitiv last', 'F', 1e-9);
        PAdd(Result, 'RO', 'Op-amp open-loop udgangsmodstand', 'Ω', 50);
        PAdd(Result, 'NG', 'Noise gain (1/β)', 'V/V', 1);
        PAdd(Result, 'PMT', 'Mål-fasemargin', '°', 60);
        PAdd(Result, 'GBW', 'Op-amp GBW', 'Hz', 10e6);
        PAdd(Result, 'AOL', 'Open-loop gain (DC)', 'dB', 110);
      end;
  end;
end;

function OAAppDescription(App: TOAApp): string;
begin
  case App of
    oaInverting: Result := 'V_out = -(R_f/R_in)·V_in. Noise gain 1+R_f/R_in bestemmer båndbredde (GBW/NG), offset og støj.';
    oaNonInverting: Result := 'V_out = (1+R_f/R_g)·V_in. Høj indgangsimpedans; NG = signal-gain.';
    oaSumming: Result := 'V_out = -R_f·(V1/R1 + V2/R2 + V3/R3). NG = 1 + R_f/(R1||R2||R3).';
    oaDifference: Result := 'V_out = V2·R4/(R3+R4)·(1+R2/R1) - V1·R2/R1. CMRR begrænses af modstandsmatch: CMRR_wc ≈ (1+G)/(4t).';
    oaInAmp: Result := '3-op-amp in-amp: G = (1+2R/R_G)·(R2/R1). Indgangstrinets gain forbedrer CMRR med faktor G1.';
    oaTIA: Result := 'Transimpedans: V_out = -I_ph·R_f. C_f dimensioneres så lukket-sløjfe Q = mål-Q (2. ordens model med A(s) = ω_t/s).';
    oaCurrentSense: Result := 'Differensforstærker over shunt. High-side: CM-fejl fra modstandsmatch og op-amp CMRR.';
    oaHowland: Result := 'Basis-Howland: R3: V_in->P, R4: udgang->P, last P->GND, R1: inv->GND, R2: inv->udgang. I_L = V_in/R3 når R2/R1 = R4/R3.';
    oaRectifier: Result := 'Præcisionsensretter: dioder i feedback eliminerer V_D. Begrænsning: slew gennem 2·V_D ved nulgennemgang.';
    oaPeakDetector: Result := 'Peak detector / S&H: droop = (I_b+I_leak)/C_H, akkvisition = slew + RC-indsvingning til ½ LSB, pedestal = Q_inj/C_H.';
    oaComparator: Result := 'Inverterende Schmitt-trigger med reference: V+ = (V_ref·R2 + V_out·R1)/(R1+R2). Asymmetriske tærskler via V_ref.';
    oaNoise: Result := 'Ikke-inverterende trin: e_n (1/f), i_n (1/f) i R_s og R_f||R_g, termisk støj 4kTR – integreret over [f_L, f_H] med lukket-sløjfe båndbredde.';
    oaRiso: Result := 'Kapacitiv last: R_iso uden for sløjfen indfører nul f_z = 1/(2π R_iso C_L), som genvinder fasemargin.';
  end;
end;

function Par(const A, B: Double): Double;
begin
  if (A <= 0) or (B <= 0) then Result := 0 else Result := A * B / (A + B);
end;

function DBv(const X: Double): Double;
begin
  if Abs(X) < 1e-300 then Result := -6000 else Result := 20 * Log10(Abs(X));
end;

{ Fælles analyse for spændingsforstærkere }
procedure GainStageAnalysis(var O: TOAOutput; const P: TOAParamArray;
  const SigGain, NG, Rf, RBiasDC, VinPk: Double; const ThermalOut2: Double);
var
  GBW, SR, Aol, F3, VoPk, FPBW, Vos, Ib, En, InN, Dens, NoiseRMS, GainErr: Double;
  i: Integer;
  F: Double;
  A0, Fa: Double;
  H, A: Complex;
begin
  GBW := OAParam(P, 'GBW', 10e6);
  SR := OAParam(P, 'SR', 10e6);
  Aol := OAParam(P, 'AOL', 110);
  Vos := OAParam(P, 'VOS', 0);
  Ib := OAParam(P, 'IB', 0);
  En := OAParam(P, 'EN', 0);
  InN := OAParam(P, 'IN', 0);
  F3 := GBW / NG;
  VoPk := Abs(SigGain) * VinPk;
  if VoPk > 0 then FPBW := SR / (TwoPi * VoPk) else FPBW := Infinity;
  A0 := Power(10, Aol / 20);
  GainErr := 100 * NG / (A0 + NG);
  RAdd(O, 'Signalforstærkning', SigGain, 'V/V');
  RAdd(O, 'Signalforstærkning', DBv(SigGain), 'dB');
  RAdd(O, 'Noise gain (1/β)', NG, 'V/V');
  RAdd(O, 'Lukket-sløjfe båndbredde f_-3dB', F3, 'Hz', 'GBW / NG');
  RAdd(O, 'Udgangsamplitude', VoPk, 'V');
  RAdd(O, 'Full-power båndbredde', FPBW, 'Hz', 'SR / (2π V_out,pk)');
  RAdd(O, 'Maks. anvendelig frekvens', Min(F3, FPBW), 'Hz');
  RAdd(O, 'DC-gainfejl fra endelig A_OL', GainErr, '%');
  RAdd(O, 'Udgangsoffset fra V_os', Vos * NG, 'V', 'V_os · NG');
  RAdd(O, 'Udgangsoffset fra I_b (ukompenseret)', Ib * Rf, 'V', 'I_b · R_f');
  RAdd(O, 'Anbefalet bias-kompensation R_+', RBiasDC, 'Ω', 'R_f || R_in');
  Dens := Sqrt(Sqr(En * NG) + Sqr(InN * Rf) + ThermalOut2);
  NoiseRMS := Dens * Sqrt(Pi / 2 * F3);
  RAdd(O, 'Udgangsstøjtæthed (hvid)', Dens, 'V/√Hz');
  RAdd(O, 'Integreret udgangsstøj (NBW = π/2·f_-3dB)', NoiseRMS * 1e6, 'µV RMS');
  RAdd(O, 'Ækvivalent indgangsstøj', NoiseRMS / Max(Abs(SigGain), 1e-12) * 1e6, 'µV RMS');
  { Kurver: lukket-sløjfe og open-loop }
  Fa := GBW / A0;
  O.CurveTitle := 'Lukket-sløjfe gain';
  O.Curve2Title := 'Open-loop gain A_OL';
  O.CurveYLabel := 'Gain [dB]';
  O.CurveF := LogSpace(1, GBW * 10, 300);
  SetLength(O.CurveY, Length(O.CurveF));
  SetLength(O.Curve2Y, Length(O.CurveF));
  for i := 0 to High(O.CurveF) do
  begin
    F := O.CurveF[i];
    A := A0 / cinit(1, F / Fa);
    { lukket sløjfe: G_ideal · T/(1+T), T = A/NG }
    H := SigGain * (A / NG) / (1.0 + A / NG);
    O.CurveY[i] := CMagDB(H);
    O.Curve2Y[i] := CMagDB(A);
  end;
end;

function KT(const TempC: Double): Double;
begin
  Result := BoltzmannK * (TempC + 273.15);
end;

procedure CalcInverting(var O: TOAOutput; const P: TOAParamArray);
var
  Rin, Rf, T, NG, Th: Double;
begin
  Rin := OAParam(P, 'RIN', 10e3);
  Rf := OAParam(P, 'RF', 100e3);
  T := OAParam(P, 'T', 25);
  NG := 1 + Rf / Rin;
  Th := 4 * KT(T) * Rf + 4 * KT(T) * Rin * Sqr(Rf / Rin);
  GainStageAnalysis(O, P, -Rf / Rin, NG, Rf, Par(Rf, Rin), OAParam(P, 'VIN', 0.1), Th);
  RAdd(O, 'Indgangsimpedans', Rin, 'Ω');
end;

procedure CalcNonInverting(var O: TOAOutput; const P: TOAParamArray);
var
  Rg, Rf, T, G, Th: Double;
begin
  Rg := OAParam(P, 'RG', 1e3);
  Rf := OAParam(P, 'RF', 9e3);
  T := OAParam(P, 'T', 25);
  G := 1 + Rf / Rg;
  Th := 4 * KT(T) * Rf + 4 * KT(T) * Rg * Sqr(Rf / Rg);
  GainStageAnalysis(O, P, G, G, Rf, Par(Rf, Rg), OAParam(P, 'VIN', 0.1), Th);
end;

procedure CalcSumming(var O: TOAOutput; const P: TOAParamArray);
var
  R1, R2, R3, Rf, V1, V2, V3, Rp, NG, Vo, Th: Double;
begin
  R1 := OAParam(P, 'R1'); R2 := OAParam(P, 'R2'); R3 := OAParam(P, 'R3');
  Rf := OAParam(P, 'RF');
  V1 := OAParam(P, 'V1'); V2 := OAParam(P, 'V2'); V3 := OAParam(P, 'V3');
  Rp := 1 / (1 / R1 + 1 / R2 + 1 / R3);
  NG := 1 + Rf / Rp;
  Vo := -Rf * (V1 / R1 + V2 / R2 + V3 / R3);
  RAdd(O, 'V_out', Vo, 'V');
  RAdd(O, 'Vægt V1 (-R_f/R1)', -Rf / R1, 'V/V');
  RAdd(O, 'Vægt V2 (-R_f/R2)', -Rf / R2, 'V/V');
  RAdd(O, 'Vægt V3 (-R_f/R3)', -Rf / R3, 'V/V');
  Th := 4 * KT(25) * Rf + 4 * KT(25) * Rp * Sqr(Rf / Rp);
  GainStageAnalysis(O, P, -Rf / R1, NG, Rf, Par(Rf, Rp), Max(Abs(V1), Max(Abs(V2), Abs(V3))), Th);
end;

procedure CalcDifference(var O: TOAOutput; const P: TOAParamArray);
var
  R1, R2, R3, R4, V1, V2, Vcm, T, Ad, Acm, Vo, CMRRa, CMRRw, G: Double;
begin
  R1 := OAParam(P, 'R1'); R2 := OAParam(P, 'R2'); R3 := OAParam(P, 'R3'); R4 := OAParam(P, 'R4');
  V1 := OAParam(P, 'V1'); V2 := OAParam(P, 'V2'); Vcm := OAParam(P, 'VCM');
  T := OAParam(P, 'TOL') / 100;
  G := R2 / R1;
  Vo := V2 * R4 / (R3 + R4) * (1 + G) - V1 * G;
  Ad := (R4 / (R3 + R4) * (1 + G) + G) / 2;
  Acm := R4 / (R3 + R4) * (1 + G) - G;
  if Abs(Acm) > 1e-15 then CMRRa := DBv(Ad / Acm) else CMRRa := 300;
  if T > 0 then CMRRw := DBv((1 + G) / (4 * T)) else CMRRw := 300;
  RAdd(O, 'V_out', Vo, 'V');
  RAdd(O, 'Differensgain A_d', Ad, 'V/V');
  RAdd(O, 'Common-mode gain A_cm (aktuelle værdier)', Acm, 'V/V');
  RAdd(O, 'CMRR (aktuelle værdier)', CMRRa, 'dB');
  RAdd(O, 'CMRR worst-case ved tolerance', CMRRw, 'dB', '(1+R2/R1)/(4t)');
  RAdd(O, 'Udgangsfejl fra V_CM (worst-case)', Vcm * Ad / Power(10, CMRRw / 20), 'V');
  RAdd(O, 'Indgangsimpedans V1', R1, 'Ω');
  RAdd(O, 'Indgangsimpedans V2', R3 + R4, 'Ω');
  GainStageAnalysis(O, P, G, 1 + G, R2, Par(R1, R2), Abs(V2 - V1),
    4 * KT(25) * (R2 + R1 * G * G) * 2);
end;

procedure CalcInAmp(var O: TOAOutput; const P: TOAParamArray);
var
  Rg, R, R1, R2, T, Vcm, Vd, Gt, G1, G2, G, CMRRw, GBW, RgNeed, Vos, En: Double;
begin
  Rg := OAParam(P, 'RG'); R := OAParam(P, 'R'); R1 := OAParam(P, 'R1'); R2 := OAParam(P, 'R2');
  T := OAParam(P, 'TOL') / 100; Vcm := OAParam(P, 'VCM'); Vd := OAParam(P, 'VD');
  Gt := OAParam(P, 'GTARGET');
  GBW := OAParam(P, 'GBW'); Vos := OAParam(P, 'VOS'); En := OAParam(P, 'EN');
  G1 := 1 + 2 * R / Rg;
  G2 := R2 / R1;
  G := G1 * G2;
  if T > 0 then CMRRw := DBv(G1 * (1 + G2) / (4 * T)) else CMRRw := 300;
  RAdd(O, 'Indgangstrin gain G1 = 1+2R/R_G', G1, 'V/V');
  RAdd(O, 'Differenstrin gain G2 = R2/R1', G2, 'V/V');
  RAdd(O, 'Samlet gain G', G, 'V/V');
  RAdd(O, 'Samlet gain', DBv(G), 'dB');
  RAdd(O, 'V_out', G * Vd, 'V');
  RAdd(O, 'CMRR worst-case (modstandsmatch)', CMRRw, 'dB', 'G1·(1+G2)/(4t)');
  RAdd(O, 'Udgangsfejl fra V_CM', Vcm * G / Power(10, CMRRw / 20), 'V');
  RAdd(O, 'Båndbredde indgangstrin', GBW / G1, 'Hz');
  RAdd(O, 'Båndbredde differenstrin', GBW / (1 + G2), 'Hz');
  RAdd(O, 'Udgangsoffset (V_os, RTI √2)', Vos * Sqrt(2) * G, 'V');
  RAdd(O, 'Udgangsstøjtæthed (e_n, 2 indgangs-op-amps)', En * Sqrt(2) * G, 'V/√Hz');
  RAdd(O, 'Maks. CM ved udsving 13 V i indgangstrin', 13 - Vd * G1 / 2, 'V', 'V_CM + V_D·G1/2 < V_sat');
  if (Gt > G2) and (G2 > 0) then
  begin
    RgNeed := 2 * R / (Gt / G2 - 1);
    RAdd(O, 'R_G for ønsket gain (eksakt)', RgNeed, 'Ω');
    RAdd(O, 'R_G for ønsket gain (E-serie)', ENearest(RgNeed, esE96), 'Ω',
      'gain = ' + FloatToStrDot((1 + 2 * R / ENearest(RgNeed, esE96)) * G2, 5));
  end;
end;

procedure CalcTIA(var O: TOAOutput; const P: TOAParamArray);
var
  Rf, Cd, Ccm, Cin, Qt, Iph, TC, GBW, Wt, En, InN: Double;
  Lo, Hi, Mid, Cf, CfE, Qa, PM, F3, Fp, Noise2, Df, Fmax, Ztdc: Double;
  i, N: Integer;
  F, Fprev, Dprev, Dcur: Double;
  S, Zf, Beta, Zcl: Complex;

  function QOf(const C: Double): Double;
  begin
    Result := Sqrt(Wt * Rf * (Cin + C)) / (1 + Wt * Rf * C);
  end;

  function ZclAt(const Fq, CfV: Double; out NoiseG: Complex): Complex;
  var
    Sv, Zfv, Bv, Av, Tv: Complex;
  begin
    Sv := cinit(0, TwoPi * Fq);
    Zfv := Rf / (1.0 + Sv * (Rf * CfV));
    Bv := (1.0 / (Sv * Cin)) / (1.0 / (Sv * Cin) + Zfv);
    Av := Power(10, OAParam(P, 'AOL', 110) / 20) /
      (1.0 + Sv / (TwoPi * GBW / Power(10, OAParam(P, 'AOL', 110) / 20)));
    Tv := Av * Bv;
    Result := Zfv * Tv / (1.0 + Tv);
    NoiseG := (1.0 / Bv) * Tv / (1.0 + Tv);
  end;

var
  NGc: Complex;
begin
  Rf := OAParam(P, 'RF'); Cd := OAParam(P, 'CD'); Ccm := OAParam(P, 'CCM');
  Qt := OAParam(P, 'QT', 0.7071); Iph := OAParam(P, 'IPH'); TC := OAParam(P, 'T', 25);
  GBW := OAParam(P, 'GBW'); En := OAParam(P, 'EN'); InN := OAParam(P, 'IN');
  Cin := Cd + Ccm;
  Wt := TwoPi * GBW;
  if QOf(0) <= Qt then
    Cf := 0
  else
  begin
    Lo := 1e-18; Hi := 1e-3;
    for i := 1 to 200 do
    begin
      Mid := Sqrt(Lo * Hi);
      if QOf(Mid) > Qt then Lo := Mid else Hi := Mid;
    end;
    Cf := Sqrt(Lo * Hi);
  end;
  CfE := ENextUp(Max(Cf, 1e-15), esE12);
  if Cf = 0 then CfE := 0;
  Qa := QOf(CfE);
  { fasemargin for 2. ordens system: PM = acos( sqrt(1+1/(4Q^4)) - 1/(2Q^2) ) }
  PM := RadToDeg(ArcCos(EnsureRange(Sqrt(1 + 1 / (4 * Power(Qa, 4))) - 1 / (2 * Qa * Qa), -1, 1)));
  if CfE > 0 then Fp := 1 / (TwoPi * Rf * CfE) else Fp := Infinity;
  { -3 dB frekvens numerisk }
  Ztdc := cmod(ZclAt(0.01, CfE, NGc));
  F3 := NaN;
  Fprev := 0.01;
  Dprev := 0;
  for i := 0 to 4000 do
  begin
    F := Power(10, -2 + 12 * i / 4000);
    Dcur := DBv(cmod(ZclAt(F, CfE, NGc)) / Ztdc);
    if (i > 0) and (Dcur <= -3.0103) and (Dprev > -3.0103) then
    begin
      F3 := Power(10, Log10(Fprev) + (Log10(F) - Log10(Fprev)) * (-3.0103 - Dprev) / (Dcur - Dprev));
      Break;
    end;
    Fprev := F;
    Dprev := Dcur;
  end;
  { Støjintegration 0.1 Hz .. 20·f3 }
  if IsNan(F3) then Fmax := GBW else Fmax := 20 * F3;
  N := 3000;
  Noise2 := 0;
  Fprev := 0.1;
  Dprev := 0;
  for i := 0 to N do
  begin
    F := 0.1 * Power(Fmax / 0.1, i / N);
    Zcl := ZclAt(F, CfE, NGc);
    Dcur := (Sqr(InN) + 4 * KT(TC) / Rf) * Sqr(cmod(Zcl)) + Sqr(En * cmod(NGc));
    if i > 0 then
    begin
      Df := F - Fprev;
      Noise2 := Noise2 + 0.5 * (Dcur + Dprev) * Df;
    end;
    Fprev := F;
    Dprev := Dcur;
  end;
  RAdd(O, 'Samlet indgangskapacitans C_in', Cin, 'F');
  RAdd(O, 'C_f for mål-Q (eksakt)', Cf, 'F');
  RAdd(O, 'C_f valgt (E12, næste op)', CfE, 'F');
  RAdd(O, 'Opnået Q', Qa, '');
  RAdd(O, 'Fasemargin', PM, '°');
  RAdd(O, 'Feedback-pol f_p = 1/(2π R_f C_f)', Fp, 'Hz');
  RAdd(O, 'Lukket-sløjfe -3 dB båndbredde', F3, 'Hz');
  RAdd(O, 'Transimpedans (DC)', Rf, 'Ω');
  RAdd(O, 'Transimpedans', DBv(Rf), 'dBΩ');
  RAdd(O, 'V_out ved fuld fotostrøm', -Iph * Rf, 'V');
  RAdd(O, 'Integreret udgangsstøj', Sqrt(Noise2) * 1e6, 'µV RMS');
  RAdd(O, 'Ækvivalent indgangsstøjstrøm', Sqrt(Noise2) / Rf * 1e9, 'nA RMS');
  if Iph > 0 then
    RAdd(O, 'SNR ved fuld skala', DBv(Iph * Rf / Sqrt(Noise2)), 'dB');
  { Kurver }
  O.CurveTitle := '|Z_t| transimpedans';
  O.Curve2Title := 'Noise gain 1/β';
  O.CurveYLabel := 'dBΩ / dB';
  O.CurveF := LogSpace(10, GBW * 10, 300);
  SetLength(O.CurveY, Length(O.CurveF));
  SetLength(O.Curve2Y, Length(O.CurveF));
  for i := 0 to High(O.CurveF) do
  begin
    Zcl := ZclAt(O.CurveF[i], CfE, NGc);
    O.CurveY[i] := CMagDB(Zcl);
    S := cinit(0, TwoPi * O.CurveF[i]);
    Zf := Rf / (1.0 + S * (Rf * CfE));
    Beta := (1.0 / (S * Cin)) / (1.0 / (S * Cin) + Zf);
    O.Curve2Y[i] := CMagDB(1.0 / Beta);
  end;
end;

procedure CalcCurrentSense(var O: TOAOutput; const P: TOAParamArray);
var
  Mode: Integer;
  Rsh, Imax, G, R1, T, Vcm, CMRRoa, Vfs, Vos, Vs, Vo, CMRRres, CMRRtot, ErrCM, ErrOS, Ieq, IeqOS: Double;
begin
  Mode := Round(OAParam(P, 'MODE', 1));
  Rsh := OAParam(P, 'RSH'); Imax := OAParam(P, 'IMAX'); G := OAParam(P, 'G');
  R1 := OAParam(P, 'R1'); T := OAParam(P, 'TOL') / 100; Vcm := OAParam(P, 'VCM');
  CMRRoa := OAParam(P, 'CMRR'); Vfs := OAParam(P, 'VFS'); Vos := OAParam(P, 'VOS');
  if Mode = 0 then Vcm := 0;
  Vs := Imax * Rsh;
  Vo := G * Vs;
  RAdd(O, 'Shuntspænding ved I_max', Vs, 'V');
  RAdd(O, 'V_out ved I_max', Vo, 'V');
  RAdd(O, 'Udnyttelse af ADC fuld skala', 100 * Vo / Vfs, '%');
  RAdd(O, 'Effekttab i shunt', Imax * Imax * Rsh, 'W');
  RAdd(O, 'Anbefalet shunt-effektklasse (2x margin)', 2 * Imax * Imax * Rsh, 'W');
  RAdd(O, 'Følsomhed', G * Rsh, 'V/A');
  RAdd(O, 'R2 (= G·R1)', G * R1, 'Ω');
  ErrOS := Vos * (1 + G);
  IeqOS := ErrOS / (G * Rsh);
  RAdd(O, 'Udgangsfejl fra V_os', ErrOS, 'V');
  RAdd(O, 'Ækvivalent strømfejl fra V_os', IeqOS, 'A');
  if T > 0 then CMRRres := (1 + G) / (4 * T) else CMRRres := 1e15;
  CMRRtot := 1 / (1 / CMRRres + 1 / Power(10, CMRRoa / 20));
  ErrCM := Vcm * G / CMRRtot;
  Ieq := ErrCM / (G * Rsh);
  RAdd(O, 'CMRR (modstandsmatch, worst-case)', DBv(CMRRres), 'dB');
  RAdd(O, 'CMRR samlet', DBv(CMRRtot), 'dB');
  RAdd(O, 'Udgangsfejl fra V_CM', ErrCM, 'V');
  RAdd(O, 'Ækvivalent strømfejl fra V_CM', Ieq, 'A');
  RAdd(O, 'Samlet worst-case fejl i % af I_max', 100 * (Abs(Ieq) + Abs(IeqOS)) / Imax
    + 100 * 2 * T, '%', 'inkl. gain-fejl 2t');
  RAdd(O, 'Belastning af shunt (R1+R2 parallel)', 100 * Rsh / (R1 * (1 + G)), '%');
  if Mode = 0 then
    O.Notes := 'Low-side: V_CM ≈ 0, men lastens jordreference løftes I·R_sh. Brug Kelvin-tilslutning.'
  else
    O.Notes := 'High-side: op-amp skal tåle V_CM·R2/(R1+R2) på indgangene; vælg R1/R2 så indgangene ligger i CM-området.';
end;

procedure CalcHowland(var O: TOAOutput; const P: TOAParamArray);
var
  Vin, R1, R2, R3, R4, RL, T, Vsat, Iid, Den, Vp, IL, Vo, Ro, RoWC, Y, RLmax: Double;
  s1, s2, s3, s4: Integer;
begin
  Vin := OAParam(P, 'VIN'); R1 := OAParam(P, 'R1'); R2 := OAParam(P, 'R2');
  R3 := OAParam(P, 'R3'); R4 := OAParam(P, 'R4'); RL := OAParam(P, 'RL');
  T := OAParam(P, 'TOL') / 100; Vsat := OAParam(P, 'VSAT');
  Iid := Vin / R3;
  Den := 1 / R3 + 1 / RL - (R2 / R1) / R4;
  if Abs(Den) > 1e-30 then Vp := (Vin / R3) / Den else Vp := Infinity;
  IL := Vp / RL;
  Vo := Vp * (1 + R2 / R1);
  Y := 1 / R3 - R2 / (R1 * R4);
  if Abs(Y) > 1e-30 then Ro := 1 / Y else Ro := Infinity;
  RoWC := Infinity;
  for s1 := -1 to 1 do
    for s2 := -1 to 1 do
      for s3 := -1 to 1 do
        for s4 := -1 to 1 do
        begin
          if (s1 = 0) or (s2 = 0) or (s3 = 0) or (s4 = 0) then Continue;
          Y := 1 / (R3 * (1 + s3 * T)) - R2 * (1 + s2 * T) / (R1 * (1 + s1 * T) * R4 * (1 + s4 * T));
          if Abs(Y) > 1e-30 then RoWC := Min(RoWC, Abs(1 / Y));
        end;
  RLmax := Vsat / ((1 + R2 / R1) * Abs(Iid));
  RAdd(O, 'Ideel lastsstrøm V_in/R3', Iid, 'A');
  RAdd(O, 'Aktuel lastsstrøm (med R_L)', IL, 'A');
  RAdd(O, 'Afvigelse', DeviationPct(IL, Iid), '%');
  RAdd(O, 'Spænding over last', Vp, 'V');
  RAdd(O, 'Op-amp udgangsspænding', Vo, 'V');
  RAdd(O, 'Udgangsimpedans (aktuelle værdier)', Ro, 'Ω');
  RAdd(O, 'Udgangsimpedans worst-case (tolerance)', RoWC, 'Ω');
  RAdd(O, 'Maks. lastmodstand (compliance)', RLmax, 'Ω');
  RAdd(O, 'Brodens balancefejl R2·R3/(R1·R4)-1', 100 * (R2 * R3 / (R1 * R4) - 1), '%');
  if Abs(Vo) > Vsat then
    O.Notes := 'ADVARSEL: op-amp udgangen mætter – reducer R_L eller strømmen.'
  else
    O.Notes := 'Stabilitet: positiv feedback via R4; hold R4 || R3 lille ift. R_L og brug evt. lille C over R2.';
end;

procedure CalcRectifier(var O: TOAOutput; const P: TOAParamArray);
var
  Vin, F, Vd, SR, GBW, Tsw, RelErr, F1pct, Vdead: Double;
begin
  Vin := OAParam(P, 'VIN'); F := OAParam(P, 'F'); Vd := OAParam(P, 'VD');
  SR := OAParam(P, 'SR'); GBW := OAParam(P, 'GBW');
  Tsw := 2 * Vd / SR;
  RelErr := Sqr(Pi * F * Tsw);
  F1pct := Sqrt(0.01) / (Pi * Tsw);
  Vdead := Vd / Max(GBW / F, 1);
  RAdd(O, 'Halvbølge: middelværdi V_pk/π', Vin / Pi, 'V');
  RAdd(O, 'Helbølge: middelværdi 2V_pk/π', 2 * Vin / Pi, 'V');
  RAdd(O, 'Helbølge: RMS V_pk/√2', Vin / Sqrt(2), 'V');
  RAdd(O, 'Omskiftningstid ved nulgennemgang 2V_D/SR', Tsw, 's');
  RAdd(O, 'Andel af periode tabt', 2 * Tsw * F * 100, '%');
  RAdd(O, 'Relativ fejl i middelværdi', 100 * RelErr, '%', '(π f t_sw)^2');
  RAdd(O, 'Maks. frekvens for 1 % fejl', F1pct, 'Hz');
  RAdd(O, 'Dødzone (V_D / A_OL(f))', Vdead, 'V');
  RAdd(O, 'Mindste signal for 1 % dødzone-fejl', 100 * Vdead, 'V');
end;

procedure CalcPeakDetector(var O: TOAOutput; const P: TOAParamArray);
var
  Ch, Ib, Ilk, Io, Ron, Qinj, Dv, Nb, Vfs, Th, Droop, LSB, Tsl, Tset: Double;
begin
  Ch := OAParam(P, 'CH'); Ib := OAParam(P, 'IB'); Ilk := OAParam(P, 'ILEAK');
  Io := OAParam(P, 'IOMAX'); Ron := OAParam(P, 'RON'); Qinj := OAParam(P, 'QINJ');
  Dv := OAParam(P, 'DV'); Nb := OAParam(P, 'NBITS'); Vfs := OAParam(P, 'VFS');
  Th := OAParam(P, 'THOLD');
  Droop := (Ib + Ilk) / Ch;
  LSB := Vfs / IntPower(2, Round(Nb));
  Tsl := Ch * Dv / Io;
  Tset := Ron * Ch * Ln(IntPower(2, Round(Nb) + 1));
  RAdd(O, 'Droop-rate (I_b + I_leak)/C_H', Droop, 'V/s');
  RAdd(O, 'Droop over holdetid', Droop * Th, 'V');
  RAdd(O, 'Droop i LSB', Droop * Th / LSB, 'LSB');
  RAdd(O, 'Maks. holdetid for ½ LSB droop', 0.5 * LSB / Droop, 's');
  RAdd(O, '1 LSB', LSB, 'V');
  RAdd(O, 'Slew-tid (C_H·ΔV / I_out)', Tsl, 's');
  RAdd(O, 'Indsvingning til ½ LSB (R_on·C_H·ln 2^(N+1))', Tset, 's');
  RAdd(O, 'Samlet akkvisitionstid', Tsl + Tset, 's');
  RAdd(O, 'Pedestal-fejl Q_inj/C_H', Qinj / Ch, 'V');
  RAdd(O, 'Pedestal i LSB', Qinj / Ch / LSB, 'LSB');
  RAdd(O, 'Mindste C_H for pedestal <= ½ LSB', Qinj / (0.5 * LSB), 'F', 'Q_inj / (½ LSB)');
  RAdd(O, 'Største C_H for akkvisition < holdetid/10', Th / 10 / (Dv / Io + Ron * Ln(IntPower(2, Round(Nb) + 1))), 'F');
end;

procedure CalcComparator(var O: TOAOutput; const P: TOAParamArray);
var
  Vref, R1, R2, Voh, Vol, Vtht, Vtlt, Vth, Vtl, K, R2d, R2e, VrefD, Ke: Double;
begin
  Vref := OAParam(P, 'VREF'); R1 := OAParam(P, 'R1'); R2 := OAParam(P, 'R2');
  Voh := OAParam(P, 'VOH'); Vol := OAParam(P, 'VOL');
  Vtht := OAParam(P, 'VTHT'); Vtlt := OAParam(P, 'VTLT');
  Vth := (Vref * R2 + Voh * R1) / (R1 + R2);
  Vtl := (Vref * R2 + Vol * R1) / (R1 + R2);
  RAdd(O, 'Øvre tærskel V_TH (udgang høj)', Vth, 'V');
  RAdd(O, 'Nedre tærskel V_TL (udgang lav)', Vtl, 'V');
  RAdd(O, 'Hysterese', Vth - Vtl, 'V');
  RAdd(O, 'Centerspænding', (Vth + Vtl) / 2, 'V');
  RAdd(O, 'Asymmetri ift. V_ref', (Vth + Vtl) / 2 - Vref, 'V');
  if (Vtht > Vtlt) and (Voh > Vol) then
  begin
    K := (Vtht - Vtlt) / (Voh - Vol);
    if (K > 0) and (K < 1) then
    begin
      R2d := R1 * (1 - K) / K;
      VrefD := (Vtlt - Vol * K) / (1 - K);
      R2e := ENearest(R2d, esE96);
      Ke := R1 / (R1 + R2e);
      RAdd(O, 'Design: R2 (eksakt) for mål-tærskler', R2d, 'Ω');
      RAdd(O, 'Design: R2 (E96)', R2e, 'Ω');
      RAdd(O, 'Design: V_ref', VrefD, 'V');
      RAdd(O, 'Design: V_TH med E96', VrefD * (1 - Ke) + Voh * Ke, 'V');
      RAdd(O, 'Design: V_TL med E96', VrefD * (1 - Ke) + Vol * Ke, 'V');
    end
    else
      O.Notes := 'Ønsket hysterese er større end udgangssvinget – ikke realiserbar.';
  end;
end;

procedure CalcNoise(var O: TOAOutput; const P: TOAParamArray);
const
  NI = 4000;
var
  Rs, Rg, Rf, Fce, Fci, Fl, Fh, Vsig, TC, GBW, En, InN, NG, Fcl, F, Fprev, H2, Df: Double;
  Cmp: array[0..5] of Double;
  Prev: array[0..5] of Double;
  Cur: array[0..5] of Double;
  Names: array[0..5] of string;
  i, k: Integer;
  Tot, kT4: Double;
begin
  Rs := OAParam(P, 'RS'); Rg := OAParam(P, 'RG'); Rf := OAParam(P, 'RF');
  Fce := OAParam(P, 'FCE'); Fci := OAParam(P, 'FCI'); Fl := OAParam(P, 'FL'); Fh := OAParam(P, 'FH');
  Vsig := OAParam(P, 'VSIG'); TC := OAParam(P, 'T'); GBW := OAParam(P, 'GBW');
  En := OAParam(P, 'EN'); InN := OAParam(P, 'IN');
  NG := 1 + Rf / Rg;
  Fcl := GBW / NG;
  kT4 := 4 * KT(TC);
  Names[0] := 'e_n (op-amp spændingsstøj)';
  Names[1] := 'i_n · R_s';
  Names[2] := 'i_n · R_f (inv. indgang)';
  Names[3] := 'Termisk R_s';
  Names[4] := 'Termisk R_g';
  Names[5] := 'Termisk R_f';
  for k := 0 to 5 do
  begin
    Cmp[k] := 0;
    Prev[k] := 0;
  end;
  O.CurveF := LogSpace(Max(Fl, 1e-3), Max(Fh, Fl * 10), 300);
  SetLength(O.CurveY, Length(O.CurveF));
  Fprev := Fl;
  for i := 0 to NI do
  begin
    F := Fl * Power(Fh / Fl, i / NI);
    H2 := 1 / (1 + Sqr(F / Fcl));
    Cur[0] := Sqr(En) * (1 + Fce / F) * NG * NG * H2;
    Cur[1] := Sqr(InN) * (1 + Fci / F) * Rs * Rs * NG * NG * H2;
    Cur[2] := Sqr(InN) * (1 + Fci / F) * Rf * Rf * H2;
    Cur[3] := kT4 * Rs * NG * NG * H2;
    Cur[4] := kT4 * Rg * Sqr(Rf / Rg) * H2;
    Cur[5] := kT4 * Rf * H2;
    if i > 0 then
    begin
      Df := F - Fprev;
      for k := 0 to 5 do Cmp[k] := Cmp[k] + 0.5 * (Cur[k] + Prev[k]) * Df;
    end;
    for k := 0 to 5 do Prev[k] := Cur[k];
    Fprev := F;
  end;
  Tot := 0;
  for k := 0 to 5 do Tot := Tot + Cmp[k];
  RAdd(O, 'Noise gain', NG, 'V/V');
  RAdd(O, 'Lukket-sløjfe båndbredde', Fcl, 'Hz');
  RAdd(O, 'Samlet udgangsstøj', Sqrt(Tot) * 1e6, 'µV RMS');
  RAdd(O, 'Samlet udgangsstøj (peak-peak ≈ 6.6·RMS)', 6.6 * Sqrt(Tot) * 1e6, 'µV pp');
  RAdd(O, 'Indgangsrefereret støj (RTI)', Sqrt(Tot) / NG * 1e6, 'µV RMS');
  for k := 0 to 5 do
    RAdd(O, 'Bidrag: ' + Names[k], Sqrt(Cmp[k]) * 1e6, 'µV RMS',
      FloatToStrDot(100 * Cmp[k] / Max(Tot, 1e-300), 3) + ' % af effekt');
  if Vsig > 0 then
    RAdd(O, 'SNR', DBv(Vsig * NG / Sqrt(Tot)), 'dB');
  RAdd(O, 'Støjtal NF ift. R_s', 10 * Log10(Tot / Max(Cmp[3], 1e-300)), 'dB');
  O.CurveTitle := 'Udgangsstøjtæthed';
  O.CurveYLabel := 'nV/√Hz';
  for i := 0 to High(O.CurveF) do
  begin
    F := O.CurveF[i];
    H2 := 1 / (1 + Sqr(F / Fcl));
    O.CurveY[i] := 1e9 * Sqrt((Sqr(En) * (1 + Fce / F) * NG * NG + Sqr(InN) * (1 + Fci / F) *
      (Rs * Rs * NG * NG + Rf * Rf) + kT4 * (Rs * NG * NG + Rg * Sqr(Rf / Rg) + Rf)) * H2);
  end;
end;

procedure CalcRiso(var O: TOAOutput; const P: TOAParamArray);
var
  CL, Ro, NG, PMt, GBW, A0, Fa: Double;
  PM0, PMr, PMe, Fc0, Fcr, Lo, Hi, Mid, Riso, RisoE: Double;
  i: Integer;

  function LoopT(const F, Rx: Double): Complex;
  var
    A, Ld: Complex;
  begin
    A := A0 / cinit(1, F / Fa);
    if Rx <= 0 then
      Ld := 1.0 / cinit(1, TwoPi * F * Ro * CL)
    else
      Ld := cinit(1, TwoPi * F * Rx * CL) / cinit(1, TwoPi * F * (Ro + Rx) * CL);
    Result := A / NG * Ld;
  end;

  procedure Crossover(const Rx: Double; out Fc, PMv: Double);
  var
    L, H, M: Double;
    k: Integer;
  begin
    L := 1e-3; H := GBW * 100;
    for k := 1 to 200 do
    begin
      M := Sqrt(L * H);
      if cmod(LoopT(M, Rx)) > 1 then L := M else H := M;
    end;
    Fc := Sqrt(L * H);
    PMv := 180 + RadToDeg(ArcTan2(LoopT(Fc, Rx).im, LoopT(Fc, Rx).re));
    if PMv > 180 then PMv := PMv - 360;
  end;

begin
  CL := OAParam(P, 'CL'); Ro := OAParam(P, 'RO'); NG := Max(OAParam(P, 'NG', 1), 1);
  PMt := OAParam(P, 'PMT', 60); GBW := OAParam(P, 'GBW');
  A0 := Power(10, OAParam(P, 'AOL', 110) / 20);
  Fa := GBW / A0;
  Crossover(0, Fc0, PM0);
  RAdd(O, 'Last-pol uden R_iso 1/(2π R_o C_L)', 1 / (TwoPi * Ro * CL), 'Hz');
  RAdd(O, 'Crossover uden R_iso', Fc0, 'Hz');
  RAdd(O, 'Fasemargin uden R_iso', PM0, '°');
  if PM0 >= PMt then
  begin
    O.Notes := 'Fasemargin er allerede over målet – R_iso er ikke nødvendig.';
    Riso := 0;
  end
  else
  begin
    Lo := 1e-3; Hi := 1e6;
    for i := 1 to 200 do
    begin
      Mid := Sqrt(Lo * Hi);
      Crossover(Mid, Fcr, PMr);
      if PMr < PMt then Lo := Mid else Hi := Mid;
    end;
    Riso := Sqrt(Lo * Hi);
  end;
  if Riso > 0 then
  begin
    RisoE := ENextUp(Riso, esE24);
    Crossover(RisoE, Fcr, PMe);
    RAdd(O, 'Nødvendig R_iso (eksakt)', Riso, 'Ω');
    RAdd(O, 'R_iso valgt (E24, næste op)', RisoE, 'Ω');
    RAdd(O, 'Fasemargin med R_iso', PMe, '°');
    RAdd(O, 'Crossover med R_iso', Fcr, 'Hz');
    RAdd(O, 'Nul f_z = 1/(2π R_iso C_L)', 1 / (TwoPi * RisoE * CL), 'Hz');
    RAdd(O, 'Signalbåndbredde ved lasten (R_iso·C_L)', 1 / (TwoPi * RisoE * CL), 'Hz');
    if O.Notes = '' then
      O.Notes := 'R_iso ligger uden for sløjfen: DC-laststrøm giver spændingsfald I_L·R_iso. ' +
        'Brug evt. dobbelt-feedback (R_f efter R_iso + C_f) for præcis DC.';
  end
  else
    RisoE := 0;
  O.CurveTitle := 'Sløjfegain uden R_iso';
  O.Curve2Title := 'Sløjfegain med R_iso';
  O.CurveYLabel := '|T| [dB]';
  O.CurveF := LogSpace(1, GBW * 10, 300);
  SetLength(O.CurveY, Length(O.CurveF));
  SetLength(O.Curve2Y, Length(O.CurveF));
  for i := 0 to High(O.CurveF) do
  begin
    O.CurveY[i] := CMagDB(LoopT(O.CurveF[i], 0));
    O.Curve2Y[i] := CMagDB(LoopT(O.CurveF[i], RisoE));
  end;
end;

function OAAppCompute(App: TOAApp; const P: TOAParamArray; RSeries: TESeries): TOAOutput;
begin
  Result := Default(TOAOutput);
  try
    case App of
      oaInverting: CalcInverting(Result, P);
      oaNonInverting: CalcNonInverting(Result, P);
      oaSumming: CalcSumming(Result, P);
      oaDifference: CalcDifference(Result, P);
      oaInAmp: CalcInAmp(Result, P);
      oaTIA: CalcTIA(Result, P);
      oaCurrentSense: CalcCurrentSense(Result, P);
      oaHowland: CalcHowland(Result, P);
      oaRectifier: CalcRectifier(Result, P);
      oaPeakDetector: CalcPeakDetector(Result, P);
      oaComparator: CalcComparator(Result, P);
      oaNoise: CalcNoise(Result, P);
      oaRiso: CalcRiso(Result, P);
    end;
  except
    on E: Exception do
      Result.Notes := 'Beregningsfejl: ' + E.Message + ' (kontrollér at værdier er > 0)';
  end;
  if RSeries = esExact then ;
end;

{ ======================================================================== }
{          FORSYNING, UDGANGSSVING OG STØJ I AKTIVE FILTRE (Etape 13)       }
{ ======================================================================== }

function FilterVRef(const S: TFilterSpec): Double;
begin
  if S.SupplyMode = smDual then Exit(0.0);
  case S.VRefMode of
    vrHalf: Result := S.VPos / 2;
    vrMidSwing: Result := ((S.VPos - S.OutHeadHi) + (0.0 + S.OutHeadLo)) / 2;
  else
    Result := S.VRefOwn;
  end;
end;

function ValidateRobustSpec(const S: TFilterSpec; out Msg: string): Boolean;
var
  VN, VR: Double;
begin
  Result := False;
  if S.SupplyMode = smSingle then VN := 0 else VN := S.VNeg;
  if S.VPos <= VN then
  begin
    Msg := 'V+ skal være større end V-';
    Exit;
  end;
  if (S.SupplyMode = smDual) and (S.VNeg >= 0) then
  begin
    Msg := 'Dobbelt forsyning: V- skal være negativ';
    Exit;
  end;
  if (S.OutHeadLo < 0) or (S.OutHeadHi < 0) then
  begin
    Msg := 'Udgangens afstand til skinnerne kan ikke være negativ';
    Exit;
  end;
  if S.VPos - S.OutHeadHi <= VN + S.OutHeadLo then
  begin
    Msg := 'Intet udgangssving tilbage (skinner minus afstande)';
    Exit;
  end;
  VR := FilterVRef(S);
  if (VR <= VN + S.OutHeadLo) or (VR >= S.VPos - S.OutHeadHi) then
  begin
    Msg := 'V_ref ligger uden for udgangssvinget';
    Exit;
  end;
  if (S.EnV < 0) or (S.InA < 0) or (S.FcEn < 0) or (S.FcIn < 0) then
  begin
    Msg := 'Støjdata kan ikke være negative';
    Exit;
  end;
  if S.TempC < -273 then
  begin
    Msg := 'Ugyldig temperatur';
    Exit;
  end;
  if (not S.NoiseAuto) and ((S.NoiseF1 <= 0) or (S.NoiseF2 <= S.NoiseF1)) then
  begin
    Msg := 'Støjbånd: 0 < f_min < f_max';
    Exit;
  end;
  if (S.SupplyMode = smSingle) and ((S.RBias <= 0) or (S.FLow <= 0)) then
  begin
    Msg := 'Bias-R og laveste signalfrekvens skal være > 0';
    Exit;
  end;
  Msg := '';
  Result := True;
end;

{ Stempler et trins MNA-matrix (samme konvention som SectionEvalMNA):
  ukendte = nodespændinger 1..NN, indgangskildens strøm (række NN) og én
  udgangsstrøm pr. op-amp (række NN+1+k). }
procedure StampSectionMNA(const Sec: TFilterSection; const Values: TDoubleDynArray;
  const SV, OAG: Complex; out A: TCMatrix; out N: Integer);
var
  NN, i, j, OAIdx, a1, a2, a3: Integer;

  procedure StampY(n1, n2: Integer; const Yv: Complex);
  begin
    if n1 > 0 then A[n1 - 1][n1 - 1] := A[n1 - 1][n1 - 1] + Yv;
    if n2 > 0 then A[n2 - 1][n2 - 1] := A[n2 - 1][n2 - 1] + Yv;
    if (n1 > 0) and (n2 > 0) then
    begin
      A[n1 - 1][n2 - 1] := A[n1 - 1][n2 - 1] - Yv;
      A[n2 - 1][n1 - 1] := A[n2 - 1][n1 - 1] - Yv;
    end;
  end;

begin
  NN := Sec.NodeCount - 1;
  N := NN + 1 + Sec.OpAmps;
  A := nil;
  SetLength(A, N);
  for i := 0 to N - 1 do
  begin
    SetLength(A[i], N);
    for j := 0 to N - 1 do A[i][j] := 0.0;
  end;
  for i := 0 to High(Sec.Parts) do
    case Sec.Parts[i].Kind of
      pkR:
        if Values[i] > 0 then
          StampY(Sec.Parts[i].N1, Sec.Parts[i].N2, cinit(1.0 / Values[i], 0));
      pkC:
        StampY(Sec.Parts[i].N1, Sec.Parts[i].N2, SV * Values[i]);
    end;
  A[0][NN] := A[0][NN] + 1.0;
  A[NN][0] := 1.0;
  OAIdx := NN + 1;
  for i := 0 to High(Sec.Parts) do
    if Sec.Parts[i].Kind = pkOpAmp then
    begin
      a1 := Sec.Parts[i].N1; a2 := Sec.Parts[i].N2; a3 := Sec.Parts[i].N3;
      if a3 > 0 then A[a3 - 1][OAIdx] := A[a3 - 1][OAIdx] - 1.0;
      if a3 > 0 then A[OAIdx][a3 - 1] := A[OAIdx][a3 - 1] + 1.0;
      if a1 > 0 then A[OAIdx][a1 - 1] := A[OAIdx][a1 - 1] - OAG;
      if a2 > 0 then A[OAIdx][a2 - 1] := A[OAIdx][a2 - 1] + OAG;
      Inc(OAIdx);
    end;
end;

function CopyCMatrix(const A: TCMatrix; N: Integer; Transpose: Boolean): TCMatrix;
var
  i, j: Integer;
begin
  Result := nil;
  SetLength(Result, N);
  for i := 0 to N - 1 do
  begin
    SetLength(Result[i], N);
    for j := 0 to N - 1 do
      if Transpose then Result[i][j] := A[j][i] else Result[i][j] := A[i][j];
  end;
end;

type
  { Én støjkilde: komponent + type + overføringsindeks }
  TNoiseSrc = record
    Sec, Part: Integer;
    Kind: Integer;     { 0 = R (strøm 4kT/R), 1 = e_n, 2 = i_n+, 3 = i_n- }
    Ref, KindName: string;
    PSD: TDoubleDynArray; { på integrationsgitteret [V²/Hz] ved udgangen }
  end;

{ Evaluerer i én frekvens: knudeforstærkninger (forward) og udgangsstøj pr.
  kilde (adjungeret system, A^T y = e_out). Op-amp-modellen har altid
  endelig GBW og A_OL (fysisk op-amp). }
procedure RobustEvalAt(const D: TFilterDesign; const F: Double;
  const NodeSec, NodeNum: array of Integer; out Gains: TDoubleDynArray;
  const Srcs: array of TNoiseSrc; out PSD: TDoubleDynArray);
var
  NS, k, i, n, NN, ni, si, ri, OAk: Integer;
  SV, OAG: Complex;
  A, M: TCMatrix;
  X, Y: array of TCVector;
  H: array of Complex;
  Up, Dn: array of Complex;
  B: TCVector;
  V: TDoubleDynArray;
  TK, En2, In2, RVal, G2: Double;
  T: Complex;
begin
  NS := Length(D.Sections);
  SV := cinit(0, TwoPi * F);
  OAG := OpAmpGainAt(SV, D.Spec.GBW, D.Spec.AolDB, True);
  X := nil; Y := nil; H := nil; Up := nil; Dn := nil;
  SetLength(X, NS); SetLength(Y, NS); SetLength(H, NS);
  SetLength(Up, NS); SetLength(Dn, NS);
  for k := 0 to NS - 1 do
  begin
    V := SectionPartValues(D.Sections[k], False);
    StampSectionMNA(D.Sections[k], V, SV, OAG, A, n);
    NN := D.Sections[k].NodeCount - 1;
    { forward: V_in = 1 }
    M := CopyCMatrix(A, n, False);
    B := nil;
    SetLength(B, n);
    for i := 0 to n - 1 do B[i] := 0.0;
    B[NN] := 1.0;
    if not SolveComplex(M, B, n) then for i := 0 to n - 1 do B[i] := 0.0;
    X[k] := B;
    H[k] := B[1];
    { adjungeret: A^T y = e_out (udgang = node 2 -> indeks 1) }
    M := CopyCMatrix(A, n, True);
    B := nil;
    SetLength(B, n);
    for i := 0 to n - 1 do B[i] := 0.0;
    B[1] := 1.0;
    if not SolveComplex(M, B, n) then for i := 0 to n - 1 do B[i] := 0.0;
    Y[k] := B;
  end;
  T := 1.0;
  for k := 0 to NS - 1 do
  begin
    Up[k] := T;
    T := T * H[k];
  end;
  T := 1.0;
  for k := NS - 1 downto 0 do
  begin
    Dn[k] := T;
    T := T * H[k];
  end;

  { støj }
  TK := D.Spec.TempC + 273.15;
  En2 := Sqr(D.Spec.EnV) * (1 + D.Spec.FcEn / F);
  In2 := Sqr(D.Spec.InA) * (1 + D.Spec.FcIn / F);
  PSD := nil;
  SetLength(PSD, Length(Srcs));
  for si := 0 to High(Srcs) do
  begin
    k := Srcs[si].Sec;
    i := Srcs[si].Part;
    NN := D.Sections[k].NodeCount - 1;
    case Srcs[si].Kind of
      0:
        begin
          RVal := D.Sections[k].Parts[i].Value;
          T := 0.0;
          if D.Sections[k].Parts[i].N1 > 0 then T := T + Y[k][D.Sections[k].Parts[i].N1 - 1];
          if D.Sections[k].Parts[i].N2 > 0 then T := T - Y[k][D.Sections[k].Parts[i].N2 - 1];
          G2 := Sqr(cmod(T * Dn[k]));
          PSD[si] := G2 * 4 * BoltzmannK * TK / RVal;
        end;
      1:
        begin
          { op-amp nr. OAk i trinnet -> række NN+1+OAk }
          OAk := 0;
          for ri := 0 to i - 1 do
            if D.Sections[k].Parts[ri].Kind = pkOpAmp then Inc(OAk);
          T := Y[k][NN + 1 + OAk] * OAG * Dn[k];
          PSD[si] := Sqr(cmod(T)) * En2;
        end;
      2, 3:
        begin
          if Srcs[si].Kind = 2 then n := D.Sections[k].Parts[i].N1
          else n := D.Sections[k].Parts[i].N2;
          if n > 0 then
            PSD[si] := Sqr(cmod(Y[k][n - 1] * Dn[k])) * In2
          else
            PSD[si] := 0;
        end;
    end;
  end;

  Gains := nil;
  SetLength(Gains, Length(NodeNum));
  for ni := 0 to High(NodeNum) do
  begin
    k := NodeSec[ni];
    n := NodeNum[ni];
    if n > 0 then Gains[ni] := cmod(Up[k] * X[k][n - 1]) else Gains[ni] := 0;
  end;
end;

function AnalyzeFilterRobust(const D: TFilterDesign): TFilterRobust;
var
  S: TFilterSpec;
  Msg: string;
  Srcs: array of TNoiseSrc;
  NodeNo, NodeSecs, NoInt: array of Integer;
  k, i, j, ns, nn, best: Integer;
  VN, Aout, Acm, G, F, PT, PR, PE, PI, dF, Sum, CDecCalc, CInCalc: Double;
  FG, PSD: TDoubleDynArray;
  Tot: array of Double;
  Ref: string;
  Tmp: TFRContrib;

  procedure AddSrc(Sec, Part, Kind: Integer; const R, KN: string);
  begin
    SetLength(Srcs, Length(Srcs) + 1);
    Srcs[High(Srcs)].Sec := Sec;
    Srcs[High(Srcs)].Part := Part;
    Srcs[High(Srcs)].Kind := Kind;
    Srcs[High(Srcs)].Ref := R;
    Srcs[High(Srcs)].KindName := KN;
  end;

  procedure AddNode(Sec, NodeNum: Integer; const R, W: string; CM: Boolean);
  begin
    SetLength(Result.Nodes, Length(Result.Nodes) + 1);
    Result.Nodes[High(Result.Nodes)].Sec := Sec;
    Result.Nodes[High(Result.Nodes)].Ref := R;
    Result.Nodes[High(Result.Nodes)].What := W;
    Result.Nodes[High(Result.Nodes)].IsCM := CM;
    Result.Nodes[High(Result.Nodes)].MaxGain := 0;
    Result.Nodes[High(Result.Nodes)].FMax := 0;
    SetLength(NodeNo, Length(NodeNo) + 1);
    NodeNo[High(NodeNo)] := NodeNum;
  end;

  procedure Warn(const W: string);
  begin
    SetLength(Result.Warnings, Length(Result.Warnings) + 1);
    Result.Warnings[High(Result.Warnings)] := W;
  end;

  procedure EvalNodes(const Fr: Double; out Gains: TDoubleDynArray);
  var
    q: Integer;
    Dummy: TDoubleDynArray;
    NoSrc: array of TNoiseSrc;
  begin
    SetLength(NodeSecs, Length(Result.Nodes));
    for q := 0 to High(Result.Nodes) do NodeSecs[q] := Result.Nodes[q].Sec;
    NoSrc := nil;
    RobustEvalAt(D, Fr, NodeSecs, NodeNo, Gains, NoSrc, Dummy);
  end;

var
  Gains: TDoubleDynArray;
begin
  Result := Default(TFilterRobust);
  Result.Valid := False;
  Result.LimitIdx := -1;
  S := D.Spec;
  if not D.Valid then
  begin
    Result.Msg := 'Intet gyldigt design';
    Exit;
  end;
  if not ValidateRobustSpec(S, Msg) then
  begin
    Result.Msg := Msg;
    Exit;
  end;
  if S.SupplyMode = smSingle then VN := 0 else VN := S.VNeg;
  Result.VRef := FilterVRef(S);
  Result.OutLo := VN + S.OutHeadLo;
  Result.OutHi := S.VPos - S.OutHeadHi;
  Result.CMLo := VN + S.CMHeadLo;
  Result.CMHi := S.VPos - S.CMHeadHi;
  Aout := Min(Result.OutHi - Result.VRef, Result.VRef - Result.OutLo);
  Acm := Min(Result.CMHi - Result.VRef, Result.VRef - Result.CMLo);
  Result.GRef := Power(10, S.GainDB / 20);

  { noder og støjkilder }
  Srcs := nil;
  NodeNo := nil;
  NodeSecs := nil;
  for k := 0 to High(D.Sections) do
    for i := 0 to High(D.Sections[k].Parts) do
    begin
      Ref := GlobalRef(D, k, i);
      case D.Sections[k].Parts[i].Kind of
        pkR:
          if D.Sections[k].Parts[i].Value > 0 then AddSrc(k, i, 0, Ref, 'termisk 4kTR');
        pkOpAmp:
          begin
            AddNode(k, D.Sections[k].Parts[i].N3, Ref, 'udgang', False);
            if D.Sections[k].Parts[i].N1 > 0 then
              AddNode(k, D.Sections[k].Parts[i].N1, Ref, '+indgang (CM)', True);
            AddSrc(k, i, 1, Ref, 'e_n');
            if D.Sections[k].Parts[i].N1 > 0 then AddSrc(k, i, 2, Ref, 'i_n+');
            if D.Sections[k].Parts[i].N2 > 0 then AddSrc(k, i, 3, Ref, 'i_n-');
          end;
      end;
    end;

  { --- sving: maks. knudeforstærkning over plotgitteret --- }
  for j := 0 to High(D.Freq) do
  begin
    EvalNodes(D.Freq[j], Gains);
    for i := 0 to High(Result.Nodes) do
      if Gains[i] > Result.Nodes[i].MaxGain then
      begin
        Result.Nodes[i].MaxGain := Gains[i];
        Result.Nodes[i].FMax := D.Freq[j];
      end;
  end;
  { forfin maksimum mellem nabopunkterne (høj-Q toppe ligger mellem gitterpunkter) }
  for i := 0 to High(Result.Nodes) do
  begin
    j := 0;
    while (j < High(D.Freq)) and (D.Freq[j] < Result.Nodes[i].FMax) do Inc(j);
    F := D.Freq[Max(0, j - 1)];
    G := D.Freq[Min(High(D.Freq), j + 1)];
    for k := 0 to 60 do
    begin
      EvalNodes(F * Power(G / F, k / 60), Gains);
      if Gains[i] > Result.Nodes[i].MaxGain then
      begin
        Result.Nodes[i].MaxGain := Gains[i];
        Result.Nodes[i].FMax := F * Power(G / F, k / 60);
      end;
    end;
  end;
  EvalNodes(1e-6, Gains);
  Result.InputDCCoupled := False;
  for i := 0 to High(Result.Nodes) do
  begin
    Result.Nodes[i].DCGain := Gains[i];
    if (not Result.Nodes[i].IsCM) and (Gains[i] > 1e-3) then Result.InputDCCoupled := True;
  end;
  Result.MaxInVpk := Infinity;
  for i := 0 to High(Result.Nodes) do
  begin
    if Result.Nodes[i].IsCM then G := Acm else G := Aout;
    if Result.Nodes[i].MaxGain > 1e-12 then
      Result.Nodes[i].LimitVpk := G / Result.Nodes[i].MaxGain
    else
      Result.Nodes[i].LimitVpk := Infinity;
    if Result.Nodes[i].LimitVpk < Result.MaxInVpk then
    begin
      Result.MaxInVpk := Result.Nodes[i].LimitVpk;
      Result.LimitIdx := i;
    end;
  end;
  if Acm <= 0 then
  begin
    Result.MaxInVpk := 0;
    Warn(Format('V_ref = %s V ligger uden for indgangens CM-område (%s ... %s V). ' +
      'Vælg en rail-to-rail-indgang eller flyt V_ref.',
      [FloatToFixDot(Result.VRef, 3), FloatToFixDot(Result.CMLo, 3), FloatToFixDot(Result.CMHi, 3)]));
  end;
  Result.MaxOutVpk := Result.MaxInVpk * Result.GRef;

  { --- støj: integrationsgitter og plotgitter --- }
  if S.NoiseAuto then
  begin
    Result.F1 := S.FStart;
    Result.F2 := S.FStop;
  end
  else
  begin
    Result.F1 := S.NoiseF1;
    Result.F2 := S.NoiseF2;
  end;
  FG := LogSpace(Result.F1, Result.F2, 600);
  ns := Length(Srcs);
  Tot := nil;
  SetLength(Tot, ns);
  for i := 0 to ns - 1 do SetLength(Srcs[i].PSD, Length(FG));
  NoInt := nil;
  for j := 0 to High(FG) do
  begin
    RobustEvalAt(D, FG[j], NoInt, NoInt, Gains, Srcs, PSD);
    for i := 0 to ns - 1 do Srcs[i].PSD[j] := PSD[i];
  end;
  Result.NoiseRmsR := 0; Result.NoiseRmsEn := 0; Result.NoiseRmsIn := 0;
  SetLength(Result.Contribs, ns);
  for i := 0 to ns - 1 do
  begin
    Sum := 0;
    for j := 0 to High(FG) - 1 do
    begin
      dF := FG[j + 1] - FG[j];
      Sum := Sum + dF * (Srcs[i].PSD[j] + Srcs[i].PSD[j + 1]) / 2;
    end;
    Tot[i] := Sum;
    Result.Contribs[i].Ref := Srcs[i].Ref;
    Result.Contribs[i].Kind := Srcs[i].KindName;
    Result.Contribs[i].Rms := Sqrt(Sum);
    case Srcs[i].Kind of
      0: Result.NoiseRmsR := Result.NoiseRmsR + Sum;
      1: Result.NoiseRmsEn := Result.NoiseRmsEn + Sum;
    else
      Result.NoiseRmsIn := Result.NoiseRmsIn + Sum;
    end;
  end;
  Result.NoiseRms := Sqrt(Result.NoiseRmsR + Result.NoiseRmsEn + Result.NoiseRmsIn);
  Result.NoiseRmsR := Sqrt(Result.NoiseRmsR);
  Result.NoiseRmsEn := Sqrt(Result.NoiseRmsEn);
  Result.NoiseRmsIn := Sqrt(Result.NoiseRmsIn);
  { sortér bidrag faldende }
  for i := 1 to High(Result.Contribs) do
  begin
    Tmp := Result.Contribs[i];
    j := i - 1;
    while (j >= 0) and (Result.Contribs[j].Rms < Tmp.Rms) do
    begin
      Result.Contribs[j + 1] := Result.Contribs[j];
      Dec(j);
    end;
    Result.Contribs[j + 1] := Tmp;
  end;

  { spektraltæthed til plot over plotgitteret }
  nn := Length(D.Freq);
  SetLength(Result.PSDFreq, nn);
  SetLength(Result.PSDTot, nn);
  SetLength(Result.PSDR, nn);
  SetLength(Result.PSDEn, nn);
  SetLength(Result.PSDIn, nn);
  for j := 0 to nn - 1 do
  begin
    F := D.Freq[j];
    RobustEvalAt(D, F, NoInt, NoInt, Gains, Srcs, PSD);
    PR := 0; PE := 0; PI := 0;
    for i := 0 to ns - 1 do
      case Srcs[i].Kind of
        0: PR := PR + PSD[i];
        1: PE := PE + PSD[i];
      else
        PI := PI + PSD[i];
      end;
    PT := PR + PE + PI;
    Result.PSDFreq[j] := F;
    Result.PSDTot[j] := Sqrt(PT);
    Result.PSDR[j] := Sqrt(PR);
    Result.PSDEn[j] := Sqrt(PE);
    Result.PSDIn[j] := Sqrt(PI);
  end;

  Result.SigOutVpk := S.SignalVpk * Result.GRef;
  if Result.NoiseRms > 0 then
  begin
    Result.SNRdB := 20 * Log10((Result.SigOutVpk / Sqrt(2)) / Result.NoiseRms);
    if Result.MaxOutVpk > 0 then
      Result.DRdB := 20 * Log10((Result.MaxOutVpk / Sqrt(2)) / Result.NoiseRms)
    else
      Result.DRdB := NaN;
  end
  else
  begin
    Result.SNRdB := NaN;
    Result.DRdB := NaN;
  end;

  { --- bias ved enkelt forsyning --- }
  if S.SupplyMode = smSingle then
  begin
    CDecCalc := 1 / (TwoPi * (S.RBias / 2) * (S.FLow / 10));
    CInCalc := 1 / (TwoPi * S.RBias * (S.FLow / 10));
    Result.CDec := CDecCalc;
    Result.CIn := CInCalc;
    Result.CDecE := ENextUp(CDecCalc, esE6);
    Result.CInE := ENextUp(CInCalc, esE6);
  end;

  { --- advarsler --- }
  if (Result.LimitIdx >= 0) and (S.SignalVpk > Result.MaxInVpk) then
    Warn(Format('Signalamplituden %s Vpk klipper: maks. %s Vpk (begrænset af %s %s i trin %d).',
      [FloatToStrDot(S.SignalVpk, 3), FloatToStrDot(Result.MaxInVpk, 3),
       Result.Nodes[Result.LimitIdx].Ref, Result.Nodes[Result.LimitIdx].What,
       Result.Nodes[Result.LimitIdx].Sec + 1]));
  best := -1;
  for i := 0 to High(Result.Nodes) do
    if (not Result.Nodes[i].IsCM) and (Result.Nodes[i].MaxGain > Result.GRef * 1.41) then
      if (best < 0) or (Result.Nodes[i].MaxGain > Result.Nodes[best].MaxGain) then best := i;
  if best >= 0 then
    Warn(Format('%s (trin %d) har en intern top på %s dB over pasbåndsgain ved %s. ' +
      'Den begrænser svinget – Q-sortering eller lavere trin-gain hjælper.',
      [Result.Nodes[best].Ref, Result.Nodes[best].Sec + 1,
       FloatToFixDot(20 * Log10(Result.Nodes[best].MaxGain / Result.GRef), 1),
       FormatEng(Result.Nodes[best].FMax, 'Hz', 3)]));
  if (S.SupplyMode = smSingle) and Result.InputDCCoupled then
    Warn('Filteret er DC-koblet fra indgangen: indgangens DC-niveau skal være V_ref, ' +
      'ellers AC-kobles med C_in og bias-R til V_ref.');
  if S.SupplyMode = smSingle then
    Warn('V_ref skal være en lavimpedant AC-stel: brug en spændingsfølger efter deleren, ' +
      'da alle "GND"-forbundne R og C i filteret returnerer signalstrøm til V_ref.');
  Result.Valid := True;
end;

function FilterRobustText(const D: TFilterDesign; const R: TFilterRobust): string;
var
  SL: TStringList;
  i: Integer;
  S: TFilterSpec;
begin
  S := D.Spec;
  SL := TStringList.Create;
  try
    SL.Add('FORSYNING, UDGANGSSVING OG STØJ');
    SL.Add('===============================');
    if not R.Valid then
    begin
      SL.Add('Ingen analyse: ' + R.Msg);
      Exit(SL.Text);
    end;
    SL.Add('Forsyning: ' + SupplyModeNames[S.SupplyMode] + Format(', V+ = %s V',
      [FloatToStrDot(S.VPos, 4)]));
    if S.SupplyMode = smDual then SL.Add('           V- = ' + FloatToStrDot(S.VNeg, 4) + ' V');
    SL.Add(Format('V_ref = %s V, udgangssving %s ... %s V, indgangs-CM %s ... %s V',
      [FloatToFixDot(R.VRef, 3), FloatToFixDot(R.OutLo, 3), FloatToFixDot(R.OutHi, 3),
       FloatToFixDot(R.CMLo, 3), FloatToFixDot(R.CMHi, 3)]));
    SL.Add(Format('Maks. indgangsamplitude uden klipning: %s Vpk  (udgang %s Vpk i pasbåndet)',
      [FloatToStrDot(R.MaxInVpk, 4), FloatToStrDot(R.MaxOutVpk, 4)]));
    SL.Add('');
    SL.Add('Op-amp-noder (forstærkning fra filterets indgang, plotområdet):');
    for i := 0 to High(R.Nodes) do
      SL.Add(Format('  Trin %d %-5s %-14s maks %8s dB ved %-10s DC %8s  -> maks. ind %s Vpk',
        [R.Nodes[i].Sec + 1, R.Nodes[i].Ref, R.Nodes[i].What,
         FloatToFixDot(20 * Log10(Max(R.Nodes[i].MaxGain, 1e-12)), 2),
         FormatEng(R.Nodes[i].FMax, 'Hz', 3), FloatToStrDot(R.Nodes[i].DCGain, 4),
         FloatToStrDot(R.Nodes[i].LimitVpk, 4)]));
    SL.Add('');
    SL.Add(Format('Udgangsstøj %s ... %s (T = %s °C, e_n = %s, i_n = %s):',
      [FormatEng(R.F1, 'Hz', 3), FormatEng(R.F2, 'Hz', 3), FloatToStrDot(S.TempC, 4),
       FormatEng(S.EnV, 'V/rtHz', 3), FormatEng(S.InA, 'A/rtHz', 3)]));
    SL.Add('  I alt          ' + FormatEng(R.NoiseRms, 'Vrms', 4));
    SL.Add('  Modstande      ' + FormatEng(R.NoiseRmsR, 'Vrms', 4));
    SL.Add('  Op-amp e_n     ' + FormatEng(R.NoiseRmsEn, 'Vrms', 4));
    SL.Add('  Op-amp i_n     ' + FormatEng(R.NoiseRmsIn, 'Vrms', 4));
    SL.Add(Format('  SNR ved %s Vpk ind: %s dB.  Dynamisk område: %s dB',
      [FloatToStrDot(S.SignalVpk, 3), FloatToFixDot(R.SNRdB, 1), FloatToFixDot(R.DRdB, 1)]));
    SL.Add('  Største bidrag:');
    for i := 0 to Min(7, High(R.Contribs)) do
      SL.Add(Format('    %-6s %-13s %s', [R.Contribs[i].Ref, R.Contribs[i].Kind,
        FormatEng(R.Contribs[i].Rms, 'Vrms', 3)]));
    if S.SupplyMode = smSingle then
    begin
      SL.Add('');
      SL.Add(Format('Bias: deler 2 x %s til V_ref, afkobling %s (beregnet %s), ' +
        'C_in %s (beregnet %s) med %s til V_ref.',
        [FormatEng(S.RBias, 'Ohm', 3), FormatEng(R.CDecE, 'F', 3), FormatEng(R.CDec, 'F', 3),
         FormatEng(R.CInE, 'F', 3), FormatEng(R.CIn, 'F', 3), FormatEng(S.RBias, 'Ohm', 3)]));
    end;
    if Length(R.Warnings) > 0 then
    begin
      SL.Add('');
      for i := 0 to High(R.Warnings) do SL.Add('! ' + R.Warnings[i]);
    end;
    Result := SL.Text;
  finally
    SL.Free;
  end;
end;

{ ======================================================================== }
{                       Fælles worst-case (Etape 15)                        }
{ ======================================================================== }

function FilterWorstCase(const D: TFilterDesign; const S: TWCSettings): TFilterWC;
var
  W: TFilterWC;
  MapSec, MapPart: array of Integer;
  Base: array of TDoubleDynArray;
  FG: TDoubleDynArray;
  OAGs: TComplexArray;
  OARef: Complex;
  NF, Step, k, i, j: Integer;

  procedure Fill(const X: TDoubleDynArray; out V: array of TDoubleDynArray);
  var
    q: Integer;
  begin
    for q := 0 to High(Base) do V[q] := Copy(Base[q]);
    for q := 0 to High(X) do V[MapSec[q]][MapPart[q]] := X[q];
  end;

  function RefGain(const V: array of TDoubleDynArray): Complex;
  var
    q: Integer;
  begin
    Result := 1.0;
    for q := 0 to High(D.Sections) do
      Result := Result * SectionEvalMNA(D.Sections[q], V[q], cinit(0, TwoPi * W.RefF), OARef);
  end;

  function FGain(const X: TDoubleDynArray; TempC: Double): Double;
  var
    V: array of TDoubleDynArray;
  begin
    SetLength(V, Length(Base));
    Fill(X, V);
    Result := CMagDB(RefGain(V));
  end;

  function FFc(const X: TDoubleDynArray; TempC: Double): Double;
  var
    V: array of TDoubleDynArray;
    M: TDoubleDynArray;
    H: Complex;
    q, p: Integer;
  begin
    SetLength(V, Length(Base));
    Fill(X, V);
    SetLength(M, NF);
    for p := 0 to NF - 1 do
    begin
      H := 1.0;
      for q := 0 to High(D.Sections) do
        H := H * SectionEvalMNA(D.Sections[q], V[q], cinit(0, TwoPi * FG[p]), OAGs[p]);
      M[p] := CMagDB(H);
    end;
    Result := MeasureCutoff(D.Spec, FG, M, CMagDB(RefGain(V)));
  end;

begin
  W := Default(TFilterWC);
  W.Vars := nil;
  MapSec := nil;
  MapPart := nil;
  Result := W;
  if not D.Valid then
  begin
    Result.Msg := 'Intet gyldigt design.';
    Exit;
  end;
  SetLength(Base, Length(D.Sections));
  for k := 0 to High(D.Sections) do
  begin
    Base[k] := SectionPartValues(D.Sections[k], False);
    for i := 0 to High(D.Sections[k].Parts) do
      if D.Sections[k].Parts[i].Kind in [pkR, pkC] then
      begin
        j := Length(MapSec);
        SetLength(MapSec, j + 1);
        SetLength(MapPart, j + 1);
        MapSec[j] := k;
        MapPart[j] := i;
        if D.Sections[k].Parts[i].Kind = pkR then
          WCAdd(W.Vars, WCRes(FilterPartRef(D, k, i), Base[k][i], S))
        else
          WCAdd(W.Vars, WCCap(FilterPartRef(D, k, i), Base[k][i], S));
      end;
  end;
  if Length(W.Vars) = 0 then
  begin
    Result.Msg := 'Designet har ingen R eller C.';
    Exit;
  end;
  W.RefF := ReferenceFreq(D.Spec);
  OARef := OpAmpGainAt(cinit(0, TwoPi * W.RefF), D.Spec.GBW, D.Spec.AolDB, D.Spec.UseGBW);
  Step := Max(1, Length(D.Freq) div 200);
  NF := (Length(D.Freq) + Step - 1) div Step;
  SetLength(FG, NF);
  SetLength(OAGs, NF);
  for i := 0 to NF - 1 do
  begin
    FG[i] := D.Freq[Min(i * Step, High(D.Freq))];
    OAGs[i] := OpAmpGainAt(cinit(0, TwoPi * FG[i]), D.Spec.GBW, D.Spec.AolDB, D.Spec.UseGBW);
  end;
  W.Gain := WCAnalyze(W.Vars, S, @FGain);
  if NF >= 2 then W.Fc := WCAnalyzeN(W.Vars, S, @FFc, 0);
  W.OK := W.Gain.OK;
  if not W.OK then W.Msg := W.Gain.Msg;
  Result := W;
end;

function FilterWorstCaseText(const D: TFilterDesign; const W: TFilterWC; const S: TWCSettings): string;
var
  SL: TStringList;
  FcName, Meth: string;
begin
  SL := TStringList.Create;
  try
    SL.Add('FÆLLES WORST-CASE');
    SL.Add('=================');
    SL.Add(WCSettingsSummary(S));
    if not W.OK then
    begin
      SL.Add('Ingen analyse: ' + W.Msg);
      Exit(SL.Text);
    end;
    if Length(W.Vars) <= WCMaxFull then Meth := 'gain: alle hjørner'
    else Meth := 'gain: fortegnsmetoden';
    SL.Add(Format('%d komponenter (%s; frekvens: fortegnsmetoden), op-amp som i designet.',
      [Length(W.Vars), Meth]));
    SL.Add(Format('Gain ved %s: nominel %s dB, worst-case %s ... %s dB  (mest %s)',
      [FormatEng(W.RefF, 'Hz', 4), FloatToFixDot(W.Gain.Nom, 3), FloatToFixDot(W.Gain.Min, 3),
       FloatToFixDot(W.Gain.Max, 3), WCDominantText(W.Vars, W.Gain)]));
    if D.Spec.Response in [frLowPass, frHighPass] then FcName := '-3 dB-frekvens'
    else FcName := 'Centerfrekvens';
    if W.Fc.OK then
    begin
      SL.Add(Format('%s: nominel %s, worst-case %s  (%s)', [FcName, FormatEng(W.Fc.Nom, 'Hz', 5),
        WCMinMaxText(W.Fc, 'Hz', 5), WCSpreadPct(W.Fc)]));
      SL.Add('  Største bidrag: ' + WCContribText(W.Vars, W.Fc, 4));
      if D.Spec.Approx in [faChebyshev, faElliptic] then
        SL.Add('  Note: med rippel i pasbåndet kan -3 dB-punktet springe (ikke-monotont); ' +
          'kør Monte Carlo som kontrol.');
    end
    else if W.Fc.Msg <> '' then
      SL.Add(FcName + ': ' + W.Fc.Msg);
    Result := SL.Text;
  finally
    SL.Free;
  end;
end;

end.
