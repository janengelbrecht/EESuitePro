{ ============================================================================
  EE-Suite Pro  -  uEngine_Mod7_MixedSignal.pas
  Modul 7 motor: mixed-signal / ADC-frontend.

  ENOB-budget
  -----------
    LSB = V_FS,pp/2^N.  Signal A = V_FS,pp/2·10^(dBFS/20), P_s = A²/2.
    Støjeffekter (alle i V²):
      kvantisering   q²  = LSB²/12           (SNR_ideal = 6,02N + 1,76 dB)
      termisk        v_n²                    (input-refereret RMS)
      jitter         P_s·(2π·f_in·t_j)²      (SNR_j = -20·log(2π·f_in·t_j))
      DNL            (DNL·LSB)²/3            (overgange ligefordelt ±DNL)
      reference      P_s·(v_n,ref/V_ref)²    (referencestøj modulerer signalet)
    Forvrængning: SFDR_INL ≈ 20·log(2^(N-1)/INL) [dBc], datablad-SFDR
    med valgfri knækfrekvens f_k (-20 dB/dek over f_k).  Den værste af de
    to bruges som dominerende spur; THD ≈ -SFDR.
    SINAD = 10·log(P_s/(P_n + P_d)), ENOB = (SINAD - 1,76 - dBFS)/6,02
    (refereret til fuld skala).

  Anti-aliasing RC og S&H kickback
  --------------------------------
    V_in --R1=(R_o+R_filt)-- A --R_sw-- B
                             |          |
                           C_filt      C_SH      (begge til jord)
    Ved t = 0 er C_filt opladet til V_in og C_SH står på V_SH0.
    Fejlvektoren e = [V_A - V_in, V_B - V_in] opfylder e' = M·e med
      M = [ -1/(R1·Cf) - 1/(Rsw·Cf)    1/(Rsw·Cf) ]
          [  1/(Rsw·C_SH)             -1/(Rsw·C_SH) ]
    som løses eksakt med egenværdier (to reelle, negative poler).
    Ideelt spændingsdyk (ladningsdeling): ΔV = (V_in - V_SH0)·C_SH/(Cf + C_SH).
    Krævet antal tidskonstanter: n = ln(|V_step|/(k·LSB)), τ_krav = t_acq/n.

  Referencedrift
  --------------
    Initial [%], TC [ppm/°C] (box-metode: TC·max|T - T_kal|), langtid
    [ppm/√1000 h]·sqrt(t/1000 h), hysterese [ppm], PSRR:
    ΔV = ΔV_s·10^(-PSRR/20).  Worst case = Σ|e_i|, RSS = sqrt(Σe_i²).

  Oversampling
  ------------
    OSR = 4^w, gevinst 10·log(OSR) = 6,02·w dB, ny rate f_s/OSR.
    Gaussisk dither: middelværdi-fejlens grundharmoniske er
    (LSB/π)·exp(-2π²σ²/LSB²); kravet < LSB/2^(w+1) giver
      σ_min = LSB·sqrt( ln(2^(w+1)/π) / (2π²) ).
    Alternativt ligefordelt dither på 1 LSB p-p (eksakt middelværdi).

  Anti-aliasing-krav (Etape 12)
  -----------------------------
    Et signal ved f_s - f_max foldes ned på f_max, så stopbåndet starter
    ved f_stop = f_s - f_max (pasbåndet slutter ved f_max).  Krævet dæmpning:
      ½ LSB:      A = 20·log(2^(N+1)) = 6,02·(N + 1) dB
      støjgulv:   A = 6,02·N + 1,76 dB (kvantiseringsstøjens SNR)
    minus hvor langt under fuld skala den værste forstyrrer ligger:
      A_s = A_kriterium + L_forstyrrer [dBFS]  (L <= 0).
    Ordenen findes med Modul 1's ordensberegning (lavpas).
  ============================================================================ }
unit uEngine_Mod7_MixedSignal;

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}

interface

uses
  SysUtils, Math, Types, uEngine_Mod1_FilterOpAmp, uCore_WorstCase;

type
  { ---------------------------------------------------------------- ENOB }
  TENOBInput = record
    Bits: Integer;
    VFSpp: Double;          { fuldskala p-p [V] }
    FS: Double;             { samplerate [Hz] }
    FIn: Double;            { indgangsfrekvens [Hz] }
    LeveldBFS: Double;      { signalniveau [dBFS], <= 0 }
    JitterRMS: Double;      { [s] }
    ThermalRMS: Double;     { input-refereret [V rms] }
    INL: Double;            { [LSB] }
    DNL: Double;            { [LSB] }
    VRef: Double;           { [V] }
    RefNoiseRMS: Double;    { [V rms] i signalbåndet }
    SFDRDatasheet: Double;  { [dBc], 0 = ikke angivet }
    SFDRCorner: Double;     { [Hz], 0 = konstant }
    FSweepMin, FSweepMax: Double;
  end;

  TENOBContrib = record
    Name: string;
    PowerV2: Double;
    SNRdB: Double;
    SharePct: Double;
  end;

  TENOBResult = record
    OK: Boolean;
    Msg: string;
    LSB: Double;
    PSig: Double;
    SNRIdeal: Double;
    Contribs: array[0..4] of TENOBContrib;  { kvant, termisk, jitter, DNL, ref }
    NoiseRMS: Double;
    SNR: Double;
    SFDRINL: Double;
    SFDR: Double;
    THD: Double;
    SINAD: Double;
    ENOB: Double;
    ENOBAtLevel: Double;
    FJitter1LSB: Double;    { f_in hvor jitter-SNR = SNR_ideal }
    Freq, SINADCurve, SFDRCurve, ENOBCurve, SNRJitCurve: TDoubleDynArray;
  end;

  { ---------------------------------------------------------------- S&H }
  TSettleInput = record
    Bits: Integer;
    VFS: Double;            { fuldskala [V] (til LSB) }
    VIn: Double;            { indgang (sat før acquisition) }
    VSH0: Double;           { C_SH's startspænding }
    ROut: Double;           { driverens udgangsmodstand }
    RFilt: Double;
    CFilt: Double;
    CSH: Double;
    RSw: Double;
    TAcq: Double;
    TargetLSB: Double;      { 0,25 eller 0,5 }
  end;

  TSettleResult = record
    OK: Boolean;
    Msg: string;
    LSB: Double;
    Lambda1, Lambda2: Double;   { poler [1/s], negative }
    TauSlow, TauFast: Double;
    DipIdeal: Double;           { ladningsdelings-dyk [V] }
    DipActual: Double;          { største dyk i V_A [V] }
    TSettle: Double;            { tid til |V_B - V_in| < k·LSB }
    ErrAtTAcqLSB: Double;
    NTauReq: Double;
    TauReq: Double;
    Pass: Boolean;
    FCutoff: Double;            { 1/(2π·R1·Cf) }
    CFiltMin20: Double;         { tommelfingerregel C_f >= 20·C_SH }
    RFiltMax: Double;           { største R_filt der netop klarer kravet (0 = umuligt) }
    T, VA, VB, ErrLSB: TDoubleDynArray;
  end;

  { ---------------------------------------------------------- reference }
  TRefInput = record
    VRef: Double;
    Bits: Integer;
    InitialPct: Double;
    CalInitial: Boolean;
    TCppm: Double;
    TMinC, TMaxC, TCalC: Double;
    LongTermPpm: Double;    { ppm/√1000 h }
    Hours: Double;
    HystPpm: Double;
    PSRRdB: Double;
    DeltaVSupply: Double;
  end;

  TRefContrib = record
    Name: string;
    Ppm: Double;
  end;

  TRefResult = record
    OK: Boolean;
    Msg: string;
    Contribs: array[0..4] of TRefContrib;   { initial, temp, langtid, hyst, PSRR }
    WCppm, RSSppm: Double;
    WCmV, RSSmV: Double;
    WCLSB, RSSLSB: Double;
    WCBits, RSSBits: Double;  { log2(1e6/ppm): ækvivalent nøjagtighed }
    Temp, WCCurve, RSSCurve: TDoubleDynArray;   { fejl [ppm] vs T }
  end;

  { -------------------------------------------------------- oversampling }
  TOSInput = record
    Bits: Integer;
    VFSpp: Double;
    FS: Double;
    ExtraBits: Integer;
    NoiseLSB: Double;       { eksisterende støj [LSB rms] }
  end;

  TOSResult = record
    OK: Boolean;
    Msg: string;
    LSB: Double;
    OSR: Double;
    GaindB: Double;
    FSNew: Double;
    BWNew: Double;
    SNRBefore, SNRAfter: Double;
    ENOBBefore, ENOBAfter: Double;
    DitherSigmaLSB: Double;     { krævet total gaussisk støj [LSB rms] }
    DitherAddLSB: Double;       { ekstra dither ud over eksisterende støj }
    DitherVRMS: Double;         { total σ_min i volt }
    DitherAddVRMS: Double;
    UniformVpp: Double;         { 1 LSB p-p }
    W, ENOBIdeal, ENOBWithDither: TDoubleDynArray;
  end;

function DefaultENOB: TENOBInput;
function AnalyzeENOB(const I: TENOBInput): TENOBResult;
function SINADAt(const I: TENOBInput; F: Double; out SFDRdB: Double): Double;

function DefaultSettle: TSettleInput;
function AnalyzeSettle(const I: TSettleInput): TSettleResult;
function SettleTime(const I: TSettleInput; RFilt: Double): Double;
{ fælles worst-case (Etape 15): restfejlen ved t_acq [LSB] med R_filt og C_filt (tolerance + TK) }
function SettleWorstCase(const I: TSettleInput; const S: TWCSettings; out Vars: TWCVarArray): TWCResult;

function DefaultRef: TRefInput;
function AnalyzeRef(const I: TRefInput): TRefResult;

function DefaultOS: TOSInput;
function AnalyzeOS(const I: TOSInput): TOSResult;
function DitherSigmaMin(W: Integer): Double;   { [LSB] }

type
  { ------------------------------------------------- anti-aliasing-krav }
  TAACriterion = (aaHalfLSB, aaNoiseFloor, aaOwn);

  TAAInput = record
    FMax: Double;            { højeste nyttige signalfrekvens [Hz] }
    FS: Double;              { samplefrekvens [Hz] }
    Bits: Integer;
    Criterion: TAACriterion;
    OwnDB: Double;           { egen krævet dæmpning af fuldskala-forstyrrer [dB] }
    InterfDBFS: Double;      { forstyrrerens niveau [dBFS] (<= 0) }
    ApDB: Double;            { tilladt dæmpning ved f_max [dB] }
  end;

  TAAResult = record
    OK: Boolean;
    Msg: string;
    FStop: Double;           { f_s - f_max }
    CritDB: Double;          { kriteriets dæmpning for fuldskala }
    AsDB: Double;            { krævet stopbåndsdæmpning }
    Selectivity: Double;     { f_stop / f_max }
    Req: TOrderReq;          { lavpas-tolerance-skema til Modul 1 }
    Orders: TOrderResultArray;
  end;

const
  AACriterionNames: array[TAACriterion] of string =
    ('½ LSB: 6,02·(N+1) dB', 'Støjgulv: 6,02·N + 1,76 dB', 'Egen værdi');

function DefaultAA: TAAInput;
function AACriterionDB(C: TAACriterion; Bits: Integer; const OwnDB: Double): Double;
function AnalyzeAA(const I: TAAInput): TAAResult;

implementation

{ ============================================================ ENOB }

function DefaultENOB: TENOBInput;
begin
  Result.Bits := 16;
  Result.VFSpp := 8.192;
  Result.FS := 1e6;
  Result.FIn := 10e3;
  Result.LeveldBFS := -1;
  Result.JitterRMS := 5e-12;
  Result.ThermalRMS := 30e-6;
  Result.INL := 1.0;
  Result.DNL := 0.5;
  Result.VRef := 4.096;
  Result.RefNoiseRMS := 5e-6;
  Result.SFDRDatasheet := 110;
  Result.SFDRCorner := 0;
  Result.FSweepMin := 100;
  Result.FSweepMax := 10e6;
end;

function ENOBValid(const I: TENOBInput; out Msg: string): Boolean;
begin
  Result := (I.Bits >= 4) and (I.Bits <= 32) and (I.VFSpp > 0) and (I.FS > 0) and
    (I.FIn > 0) and (I.LeveldBFS <= 0) and (I.LeveldBFS > -200) and (I.JitterRMS >= 0) and
    (I.ThermalRMS >= 0) and (I.INL >= 0) and (I.DNL >= 0) and (I.VRef > 0) and
    (I.RefNoiseRMS >= 0) and (I.SFDRDatasheet >= 0) and (I.SFDRCorner >= 0) and
    (I.FSweepMin > 0) and (I.FSweepMax > I.FSweepMin);
  if Result then Msg := ''
  else
    Msg := 'Kræver 4-32 bit, V_FS > 0, f_s > 0, f_in > 0, niveau <= 0 dBFS, ikke-negative ' +
      'fejl og f_max > f_min > 0.';
end;

procedure NoiseParts(const I: TENOBInput; F: Double; out PS, Q, Th, Jit, DN, Rf: Double);
var
  A, LSB: Double;
begin
  LSB := I.VFSpp / Power(2, I.Bits);
  A := I.VFSpp / 2 * Power(10, I.LeveldBFS / 20);
  PS := Sqr(A) / 2;
  Q := Sqr(LSB) / 12;
  Th := Sqr(I.ThermalRMS);
  Jit := PS * Sqr(2 * Pi * F * I.JitterRMS);
  DN := Sqr(I.DNL * LSB) / 3;
  Rf := PS * Sqr(I.RefNoiseRMS / I.VRef);
end;

function SFDRAt(const I: TENOBInput; F: Double): Double;
var
  S: Double;
begin
  if I.INL > 0 then Result := 20 * Log10(Power(2, I.Bits - 1) / I.INL)
  else Result := Infinity;
  if I.SFDRDatasheet > 0 then
  begin
    S := I.SFDRDatasheet;
    if (I.SFDRCorner > 0) and (F > I.SFDRCorner) then S := S - 20 * Log10(F / I.SFDRCorner);
    if S < Result then Result := S;
  end;
end;

function SINADAt(const I: TENOBInput; F: Double; out SFDRdB: Double): Double;
var
  PS, Q, Th, Jit, DN, Rf, PD: Double;
begin
  NoiseParts(I, F, PS, Q, Th, Jit, DN, Rf);
  SFDRdB := SFDRAt(I, F);
  if IsInfinite(SFDRdB) then PD := 0 else PD := PS * Power(10, -SFDRdB / 10);
  Result := 10 * Log10(PS / (Q + Th + Jit + DN + Rf + PD));
end;

function AnalyzeENOB(const I: TENOBInput): TENOBResult;
var
  PS, Q, Th, Jit, DN, Rf, PN, PD, F, S: Double;
  k, n: Integer;
const
  Names: array[0..4] of string = ('Kvantisering', 'Termisk støj', 'Clock-jitter',
    'DNL', 'Referencestøj');
begin
  Result := Default(TENOBResult);
  if not ENOBValid(I, Result.Msg) then Exit;
  Result.LSB := I.VFSpp / Power(2, I.Bits);
  NoiseParts(I, I.FIn, PS, Q, Th, Jit, DN, Rf);
  Result.PSig := PS;
  Result.SNRIdeal := 6.02 * I.Bits + 1.76;
  Result.Contribs[0].PowerV2 := Q;
  Result.Contribs[1].PowerV2 := Th;
  Result.Contribs[2].PowerV2 := Jit;
  Result.Contribs[3].PowerV2 := DN;
  Result.Contribs[4].PowerV2 := Rf;
  PN := Q + Th + Jit + DN + Rf;
  for k := 0 to 4 do
  begin
    Result.Contribs[k].Name := Names[k];
    if Result.Contribs[k].PowerV2 > 0 then
      Result.Contribs[k].SNRdB := 10 * Log10(PS / Result.Contribs[k].PowerV2)
    else
      Result.Contribs[k].SNRdB := Infinity;
    Result.Contribs[k].SharePct := 100 * Result.Contribs[k].PowerV2 / PN;
  end;
  { jitter-SNR angives som -20·log(2π·f·t_j) (fuld skala, uafhængigt af niveau) }
  if I.JitterRMS > 0 then
    Result.Contribs[2].SNRdB := -20 * Log10(2 * Pi * I.FIn * I.JitterRMS);
  Result.NoiseRMS := Sqrt(PN);
  Result.SNR := 10 * Log10(PS / PN);
  if I.INL > 0 then Result.SFDRINL := 20 * Log10(Power(2, I.Bits - 1) / I.INL)
  else Result.SFDRINL := Infinity;
  Result.SFDR := SFDRAt(I, I.FIn);
  if IsInfinite(Result.SFDR) then
  begin
    PD := 0;
    Result.THD := -Infinity;
  end
  else
  begin
    PD := PS * Power(10, -Result.SFDR / 10);
    Result.THD := -Result.SFDR;
  end;
  Result.SINAD := 10 * Log10(PS / (PN + PD));
  Result.ENOB := (Result.SINAD - 1.76 - I.LeveldBFS) / 6.02;
  Result.ENOBAtLevel := (Result.SINAD - 1.76) / 6.02;
  if I.JitterRMS > 0 then
    Result.FJitter1LSB := Power(10, -Result.SNRIdeal / 20) / (2 * Pi * I.JitterRMS)
  else
    Result.FJitter1LSB := Infinity;
  n := 121;
  SetLength(Result.Freq, n);
  SetLength(Result.SINADCurve, n);
  SetLength(Result.SFDRCurve, n);
  SetLength(Result.ENOBCurve, n);
  SetLength(Result.SNRJitCurve, n);
  for k := 0 to n - 1 do
  begin
    F := I.FSweepMin * Power(I.FSweepMax / I.FSweepMin, k / (n - 1));
    Result.Freq[k] := F;
    Result.SINADCurve[k] := SINADAt(I, F, S);
    if IsInfinite(S) then Result.SFDRCurve[k] := NaN else Result.SFDRCurve[k] := S;
    Result.ENOBCurve[k] := (Result.SINADCurve[k] - 1.76 - I.LeveldBFS) / 6.02;
    if I.JitterRMS > 0 then
      Result.SNRJitCurve[k] := -20 * Log10(2 * Pi * F * I.JitterRMS)
    else
      Result.SNRJitCurve[k] := NaN;
  end;
  Result.OK := True;
end;

{ ============================================================ S&H }

function DefaultSettle: TSettleInput;
begin
  Result.Bits := 16;
  Result.VFS := 4.096;
  Result.VIn := 4.096;
  Result.VSH0 := 0;
  Result.ROut := 5;
  Result.RFilt := 10;
  Result.CFilt := 1.5e-9;
  Result.CSH := 30e-12;
  Result.RSw := 50;
  Result.TAcq := 500e-9;
  Result.TargetLSB := 0.5;
end;

type
  TSettleModel = record
    Single: Boolean;      { C_filt = 0: én pol }
    L1, L2: Double;       { egenværdier }
    { e_A(t) = a1·exp(L1 t) + a2·exp(L2 t);  e_B(t) = b1·exp(L1 t) + b2·exp(L2 t) }
    a1, a2, b1, b2: Double;
  end;

function BuildModel(const I: TSettleInput; RFilt: Double; out M: TSettleModel): Boolean;
var
  R1, m11, m12, m21, m22, Tr, Det, Disc, eB0, v1a, v1b, v2a, v2b, c1, c2, D: Double;
begin
  M := Default(TSettleModel);
  R1 := I.ROut + RFilt;
  eB0 := I.VSH0 - I.VIn;
  if I.CFilt <= 0 then
  begin
    M.Single := True;
    if not (R1 + I.RSw > 0) then Exit(False);
    M.L1 := -1 / ((R1 + I.RSw) * I.CSH);
    if IsInfinite(M.L1) or (M.L1 >= 0) then Exit(False);
    M.L2 := M.L1;
    M.b1 := eB0;
    { V_A ligger på spændingsdeleren mellem V_in og V_B }
    M.a1 := eB0 * R1 / (R1 + I.RSw);
    Exit(True);
  end;
  if not (R1 > 0) then
  begin
    { ideel kilde direkte på C_filt: C_filt er uden betydning }
    M.Single := True;
    M.L1 := -1 / (I.RSw * I.CSH);
    if IsInfinite(M.L1) or (M.L1 >= 0) then Exit(False);
    M.L2 := M.L1;
    M.b1 := eB0;
    M.a1 := 0;
    Exit(True);
  end;
  m11 := -1 / (R1 * I.CFilt) - 1 / (I.RSw * I.CFilt);
  m12 := 1 / (I.RSw * I.CFilt);
  m21 := 1 / (I.RSw * I.CSH);
  m22 := -1 / (I.RSw * I.CSH);
  Tr := m11 + m22;
  Det := m11 * m22 - m12 * m21;
  Disc := Sqr(Tr) / 4 - Det;
  if Disc < 0 then Disc := 0;  { kan ikke ske for et RC-net, men numerisk sikkerhed }
  { numerisk stabil rodberegning }
  M.L1 := Tr / 2 + Sqrt(Disc);         { langsom (mindst negativ) }
  M.L2 := Tr / 2 - Sqrt(Disc);         { hurtig }
  if M.L2 <> 0 then M.L1 := Det / M.L2;
  if IsNan(M.L1) or IsNan(M.L2) or (M.L1 >= 0) or (M.L2 >= 0) or IsInfinite(M.L2) then
    Exit(False);
  { egenvektorer: (M - λ)v = 0 -> v = [m12, λ - m11] }
  v1a := m12; v1b := M.L1 - m11;
  v2a := m12; v2b := M.L2 - m11;
  { e0 = [0, eB0] = c1·v1 + c2·v2 }
  D := v1a * v2b - v2a * v1b;
  if D = 0 then Exit(False);
  c1 := (0 * v2b - v2a * eB0) / D;
  c2 := (v1a * eB0 - 0 * v1b) / D;
  M.a1 := c1 * v1a; M.b1 := c1 * v1b;
  M.a2 := c2 * v2a; M.b2 := c2 * v2b;
  Result := not (IsNan(M.a1) or IsNan(M.a2) or IsNan(M.b1) or IsNan(M.b2) or
    IsInfinite(M.a1) or IsInfinite(M.a2) or IsInfinite(M.b1) or IsInfinite(M.b2));
end;

procedure EvalModel(const M: TSettleModel; T: Double; out eA, eB: Double);
var
  x1, x2: Double;
begin
  x1 := Exp(Max(M.L1 * T, -700));
  if M.Single then
  begin
    eA := M.a1 * x1;
    eB := M.b1 * x1;
    Exit;
  end;
  x2 := Exp(Max(M.L2 * T, -700));
  eA := M.a1 * x1 + M.a2 * x2;
  eB := M.b1 * x1 + M.b2 * x2;
end;

function ModelSettle(const M: TSettleModel; Tol: Double): Double;
var
  TMax, Lo, Hi, Mid, eA, eB, dt, tt: Double;
  k, LastOut: Integer;
const
  NScan = 4000;
begin
  EvalModel(M, 0, eA, eB);
  if Abs(eB) <= Tol then Exit(0);
  { 60 langsomme tidskonstanter dækker > 2^80 }
  TMax := 60 / Abs(M.L1);
  dt := TMax / NScan;
  LastOut := 0;
  for k := 1 to NScan do
  begin
    tt := k * dt;
    EvalModel(M, tt, eA, eB);
    if Abs(eB) > Tol then LastOut := k;
  end;
  if LastOut >= NScan then Exit(Infinity);
  Lo := LastOut * dt;
  Hi := (LastOut + 1) * dt;
  for k := 1 to 80 do
  begin
    Mid := (Lo + Hi) / 2;
    EvalModel(M, Mid, eA, eB);
    if Abs(eB) > Tol then Lo := Mid else Hi := Mid;
  end;
  Result := Hi;
end;

function SettleValid(const I: TSettleInput; out Msg: string): Boolean;
begin
  Result := (I.Bits >= 4) and (I.Bits <= 32) and (I.VFS > 0) and (I.VFS <= 1e4) and
    (Abs(I.VIn) <= 1e4) and (Abs(I.VSH0) <= 1e4) and
    (I.ROut >= 0) and (I.ROut <= 1e9) and (I.RFilt >= 0) and (I.RFilt <= 1e9) and
    (I.CFilt >= 0) and (I.CFilt <= 1) and (I.CSH >= 1e-16) and (I.CSH <= 1e-3) and
    (I.RSw >= 1e-3) and (I.RSw <= 1e9) and (I.TAcq >= 1e-12) and (I.TAcq <= 10) and
    (I.TargetLSB > 0) and (I.TargetLSB <= 100);
  if Result then Msg := ''
  else
    Msg := 'Kræver 4-32 bit, 0 < V_FS <= 10 kV, C_SH 0,1 fF-1 mF, R_sw 1 mΩ-1 GΩ, ' +
      't_acq 1 ps-10 s og R_o, R_filt, C_filt >= 0 (inden for fysiske grænser).';
end;

function SettleTime(const I: TSettleInput; RFilt: Double): Double;
var
  M: TSettleModel;
  LSB: Double;
begin
  LSB := I.VFS / Power(2, I.Bits);
  if not BuildModel(I, RFilt, M) then Exit(NaN);
  Result := ModelSettle(M, I.TargetLSB * LSB);
end;

function AnalyzeSettle(const I: TSettleInput): TSettleResult;
var
  M: TSettleModel;
  LSB, Tol, TEnd, eA, eB, Step, Lo, Hi, Mid, MinVA: Double;
  k, n: Integer;
begin
  Result := Default(TSettleResult);
  if not SettleValid(I, Result.Msg) then Exit;
  if not BuildModel(I, I.RFilt, M) then
  begin
    Result.Msg := 'Netværket kunne ikke løses.';
    Exit;
  end;
  LSB := I.VFS / Power(2, I.Bits);
  Tol := I.TargetLSB * LSB;
  Result.LSB := LSB;
  Result.Lambda1 := M.L1;
  Result.Lambda2 := M.L2;
  Result.TauSlow := -1 / M.L1;
  if M.Single then Result.TauFast := NaN else Result.TauFast := -1 / M.L2;
  Result.DipIdeal := (I.VIn - I.VSH0) * I.CSH / (I.CFilt + I.CSH);
  Result.TSettle := ModelSettle(M, Tol);
  EvalModel(M, I.TAcq, eA, eB);
  Result.ErrAtTAcqLSB := Abs(eB) / LSB;
  Result.Pass := Result.TSettle <= I.TAcq;
  Step := Abs(I.VIn - I.VSH0);
  if Step > Tol then Result.NTauReq := Ln(Step / Tol) else Result.NTauReq := 0;
  if Result.NTauReq > 0 then Result.TauReq := I.TAcq / Result.NTauReq
  else Result.TauReq := Infinity;
  if (I.ROut + I.RFilt > 0) and (I.CFilt > 0) then
    Result.FCutoff := 1 / (2 * Pi * (I.ROut + I.RFilt) * I.CFilt)
  else
    Result.FCutoff := Infinity;
  Result.CFiltMin20 := 20 * I.CSH;
  { største R_filt der klarer t_acq (settle-tiden stiger monotont med R_filt) }
  if SettleTime(I, 0) > I.TAcq then Result.RFiltMax := 0
  else
  begin
    Lo := 0;
    Hi := 1;
    while (SettleTime(I, Hi) <= I.TAcq) and (Hi < 1e9) do Hi := Hi * 2;
    if Hi >= 1e9 then Result.RFiltMax := 1e9
    else
    begin
      for k := 1 to 60 do
      begin
        Mid := (Lo + Hi) / 2;
        if SettleTime(I, Mid) <= I.TAcq then Lo := Mid else Hi := Mid;
      end;
      Result.RFiltMax := Lo;
    end;
  end;
  { kurver }
  if IsInfinite(Result.TSettle) then TEnd := 1.5 * I.TAcq
  else TEnd := Max(1.5 * I.TAcq, 1.2 * Result.TSettle);
  n := 401;
  SetLength(Result.T, n);
  SetLength(Result.VA, n);
  SetLength(Result.VB, n);
  SetLength(Result.ErrLSB, n);
  MinVA := 0;
  for k := 0 to n - 1 do
  begin
    Result.T[k] := TEnd * k / (n - 1);
    { første punkt lige efter switch-lukning (V_A ændrer sig ikke momentant) }
    EvalModel(M, Result.T[k], eA, eB);
    Result.VA[k] := I.VIn + eA;
    Result.VB[k] := I.VIn + eB;
    Result.ErrLSB[k] := Max(Abs(eB) / LSB, 1e-4);
    if Abs(eA) > Abs(MinVA) then MinVA := eA;
  end;
  { finere søgning efter dykket i V_A (det hurtige forløb kan ligge mellem punkter) }
  if not M.Single then
  begin
    Step := Result.TauFast * 20 / 400;
    for k := 0 to 400 do
    begin
      EvalModel(M, k * Step, eA, eB);
      if Abs(eA) > Abs(MinVA) then MinVA := eA;
    end;
  end;
  Result.DipActual := -MinVA;
  Result.OK := True;
end;

{ ============================================================ reference }

function DefaultRef: TRefInput;
begin
  Result.VRef := 4.096;
  Result.Bits := 16;
  Result.InitialPct := 0.05;
  Result.CalInitial := False;
  Result.TCppm := 3;
  Result.TMinC := -40;
  Result.TMaxC := 85;
  Result.TCalC := 25;
  Result.LongTermPpm := 25;
  Result.Hours := 8760;
  Result.HystPpm := 40;
  Result.PSRRdB := 90;
  Result.DeltaVSupply := 0.5;
end;

function AnalyzeRef(const I: TRefInput): TRefResult;
var
  Sum, Sq, PPMtoLSB, T, eT: Double;
  k, n: Integer;
const
  Names: array[0..4] of string = ('Initial tolerance', 'Temperaturdrift (TC)',
    'Langtidsdrift', 'Termisk hysterese', 'PSRR (forsyningsændring)');
begin
  Result := Default(TRefResult);
  if not ((I.VRef > 0) and (I.Bits >= 4) and (I.Bits <= 32) and (I.InitialPct >= 0) and
     (I.TCppm >= 0) and (I.TMaxC > I.TMinC) and (I.LongTermPpm >= 0) and (I.Hours >= 0) and
     (I.HystPpm >= 0) and (I.PSRRdB >= 0) and (I.DeltaVSupply >= 0)) then
  begin
    Result.Msg := 'Kræver V_ref > 0, 4-32 bit, T_max > T_min og ikke-negative fejlbidrag.';
    Exit;
  end;
  for k := 0 to 4 do Result.Contribs[k].Name := Names[k];
  if I.CalInitial then Result.Contribs[0].Ppm := 0
  else Result.Contribs[0].Ppm := I.InitialPct * 1e4;
  Result.Contribs[1].Ppm := I.TCppm * Max(Abs(I.TMaxC - I.TCalC), Abs(I.TMinC - I.TCalC));
  Result.Contribs[2].Ppm := I.LongTermPpm * Sqrt(I.Hours / 1000);
  Result.Contribs[3].Ppm := I.HystPpm;
  Result.Contribs[4].Ppm := I.DeltaVSupply * Power(10, -I.PSRRdB / 20) / I.VRef * 1e6;
  Sum := 0; Sq := 0;
  for k := 0 to 4 do
  begin
    Sum := Sum + Abs(Result.Contribs[k].Ppm);
    Sq := Sq + Sqr(Result.Contribs[k].Ppm);
  end;
  Result.WCppm := Sum;
  Result.RSSppm := Sqrt(Sq);
  Result.WCmV := Sum * 1e-6 * I.VRef * 1e3;
  Result.RSSmV := Result.RSSppm * 1e-6 * I.VRef * 1e3;
  PPMtoLSB := 1e-6 * Power(2, I.Bits);
  Result.WCLSB := Sum * PPMtoLSB;
  Result.RSSLSB := Result.RSSppm * PPMtoLSB;
  if Sum > 0 then Result.WCBits := Log2(1e6 / Sum) else Result.WCBits := Infinity;
  if Result.RSSppm > 0 then Result.RSSBits := Log2(1e6 / Result.RSSppm)
  else Result.RSSBits := Infinity;
  n := 101;
  SetLength(Result.Temp, n);
  SetLength(Result.WCCurve, n);
  SetLength(Result.RSSCurve, n);
  for k := 0 to n - 1 do
  begin
    T := I.TMinC + (I.TMaxC - I.TMinC) * k / (n - 1);
    eT := I.TCppm * Abs(T - I.TCalC);
    Result.Temp[k] := T;
    Result.WCCurve[k] := Sum - Result.Contribs[1].Ppm + eT;
    Result.RSSCurve[k] := Sqrt(Sq - Sqr(Result.Contribs[1].Ppm) + Sqr(eT));
  end;
  Result.OK := True;
end;

{ ============================================================ oversampling }

function DefaultOS: TOSInput;
begin
  Result.Bits := 12;
  Result.VFSpp := 3.3;
  Result.FS := 1e6;
  Result.ExtraBits := 4;
  Result.NoiseLSB := 0.2;
end;

function DitherSigmaMin(W: Integer): Double;
var
  X: Double;
begin
  X := Ln(Power(2, W + 1) / Pi);
  if X <= 0 then Result := 0 else Result := Sqrt(X / (2 * Sqr(Pi)));
end;

function AnalyzeOS(const I: TOSInput): TOSResult;
var
  SigTot2, PS, LSB: Double;
  k: Integer;
begin
  Result := Default(TOSResult);
  if not ((I.Bits >= 4) and (I.Bits <= 32) and (I.VFSpp > 0) and (I.FS > 0) and
     (I.ExtraBits >= 0) and (I.ExtraBits <= 12) and (I.NoiseLSB >= 0)) then
  begin
    Result.Msg := 'Kræver 4-32 bit, V_FS > 0, f_s > 0, 0-12 ekstra bit og støj >= 0.';
    Exit;
  end;
  LSB := I.VFSpp / Power(2, I.Bits);
  Result.LSB := LSB;
  Result.OSR := Power(4, I.ExtraBits);
  Result.GaindB := 10 * Log10(Result.OSR);
  Result.FSNew := I.FS / Result.OSR;
  Result.BWNew := Result.FSNew / 2;
  Result.DitherSigmaLSB := DitherSigmaMin(I.ExtraBits);
  Result.DitherAddLSB := Sqrt(Max(0, Sqr(Result.DitherSigmaLSB) - Sqr(I.NoiseLSB)));
  Result.DitherVRMS := Result.DitherSigmaLSB * LSB;
  Result.DitherAddVRMS := Result.DitherAddLSB * LSB;
  Result.UniformVpp := LSB;
  { SNR med fuldskala-sinus; støj = kvantisering + eksisterende + evt. tilført dither }
  PS := Sqr(I.VFSpp / 2) / 2;
  SigTot2 := Sqr(LSB) / 12 + Sqr(I.NoiseLSB * LSB);
  Result.SNRBefore := 10 * Log10(PS / SigTot2);
  SigTot2 := Sqr(LSB) / 12 + Sqr(Max(I.NoiseLSB, Result.DitherSigmaLSB) * LSB);
  Result.SNRAfter := 10 * Log10(PS / (SigTot2 / Result.OSR));
  Result.ENOBBefore := (Result.SNRBefore - 1.76) / 6.02;
  Result.ENOBAfter := (Result.SNRAfter - 1.76) / 6.02;
  SetLength(Result.W, 13);
  SetLength(Result.ENOBIdeal, 13);
  SetLength(Result.ENOBWithDither, 13);
  for k := 0 to 12 do
  begin
    Result.W[k] := Power(4, k);
    Result.ENOBIdeal[k] := I.Bits + k;
    SigTot2 := Sqr(LSB) / 12 + Sqr(Max(I.NoiseLSB, DitherSigmaMin(k)) * LSB);
    Result.ENOBWithDither[k] := (10 * Log10(PS / (SigTot2 / Power(4, k))) - 1.76) / 6.02;
  end;
  Result.OK := True;
end;

{ ==================================================== anti-aliasing-krav }

function DefaultAA: TAAInput;
begin
  Result := Default(TAAInput);
  Result.FMax := 20e3;
  Result.FS := 100e3;
  Result.Bits := 12;
  Result.Criterion := aaHalfLSB;
  Result.OwnDB := 60;
  Result.InterfDBFS := -20;
  Result.ApDB := 1;
end;

function AACriterionDB(C: TAACriterion; Bits: Integer; const OwnDB: Double): Double;
begin
  case C of
    aaHalfLSB: Result := 20 * Log10(2) * (Bits + 1);
    aaNoiseFloor: Result := 20 * Log10(2) * Bits + 1.76;
  else
    Result := OwnDB;
  end;
end;

function AnalyzeAA(const I: TAAInput): TAAResult;
var
  Msg: string;
begin
  Result := Default(TAAResult);
  if not ((I.FMax > 0) and (I.FS > 0) and not IsNan(I.FMax) and not IsNan(I.FS)) then
  begin
    Result.Msg := 'f_max og f_s skal være > 0';
    Exit;
  end;
  if (I.Bits < 1) or (I.Bits > 32) then
  begin
    Result.Msg := 'Opløsningen skal være 1–32 bit';
    Exit;
  end;
  if I.FMax >= I.FS / 2 then
  begin
    Result.Msg := 'f_max skal være under Nyquist (f_s/2) – hæv f_s';
    Exit;
  end;
  if IsNan(I.ApDB) or (I.ApDB <= 0) then
  begin
    Result.Msg := 'A_p skal være > 0 dB';
    Exit;
  end;
  if IsNan(I.InterfDBFS) or (I.InterfDBFS > 20) then
  begin
    Result.Msg := 'Ugyldigt forstyrrerniveau';
    Exit;
  end;
  Result.FStop := I.FS - I.FMax;
  Result.Selectivity := Result.FStop / I.FMax;
  Result.CritDB := AACriterionDB(I.Criterion, I.Bits, I.OwnDB);
  if IsNan(Result.CritDB) then
  begin
    Result.Msg := 'Ugyldig egen dæmpning';
    Exit;
  end;
  Result.AsDB := Result.CritDB + I.InterfDBFS;
  if Result.AsDB <= I.ApDB then
  begin
    Result.Msg := Format('Krævet dæmpning (%.1f dB) er ikke større end A_p – intet ' +
      'anti-aliasing-filter nødvendigt ud over evt. RC', [Result.AsDB]);
    Exit;
  end;
  Result.Req := DefaultOrderReq;
  Result.Req.Response := frLowPass;
  Result.Req.ApDB := I.ApDB;
  Result.Req.AsDB := Result.AsDB;
  Result.Req.Fp := I.FMax;
  Result.Req.Fs := Result.FStop;
  Result.Req.Margin := omPassExact;
  if not ValidateOrderReq(Result.Req, Msg) then
  begin
    Result.Msg := Msg;
    Exit;
  end;
  Result.Orders := EstimateAllOrders(Result.Req);
  Result.OK := True;
end;

{ ======================================================================== }
{                       Fælles worst-case (Etape 15)                        }
{ ======================================================================== }

function SettleWorstCase(const I: TSettleInput; const S: TWCSettings; out Vars: TWCVarArray): TWCResult;

  { X = (R_filt, C_filt) }
  function F(const X: TDoubleDynArray; TempC: Double): Double;
  var
    J: TSettleInput;
    R: TSettleResult;
  begin
    J := I;
    J.RFilt := X[0];
    J.CFilt := X[1];
    R := AnalyzeSettle(J);
    if R.OK then Result := R.ErrAtTAcqLSB else Result := NaN;
  end;

begin
  Vars := nil;
  WCAdd(Vars, WCRes('R_filt', I.RFilt, S));
  if IsNan(I.CFilt) or (I.CFilt <= 0) then WCAdd(Vars, WCVar('C_filt', I.CFilt, 0, 0))
  else WCAdd(Vars, WCCap('C_filt', I.CFilt, S));
  Result := WCAnalyze(Vars, S, @F);
end;

end.
