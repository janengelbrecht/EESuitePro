{ ============================================================================
  EE-Suite Pro  -  uEngine_Mod12_ControlPLL.pas
  Modul 12 motor: kontrolteori, PID-regulator og PLL-loopfilter.
  Ingen LCL-afhængighed.

  PID-regulator
  -------------
    Parallel form:  C(s) = K_p + K_i/s + K_d·s/(T_f·s + 1)
    Standardform:   K_i = K_p/T_i,  K_d = K_p·T_d,   T_f = T_d/N
    Som rationel funktion:
      C(s) = [(K_p·T_f + K_d)s² + (K_p + K_i·T_f)s + K_i] / [T_f·s² + s]
    Proces: G(s) = K/(τs + 1)·e^(-θs)   eller   K·ω_n²/(s² + 2ζω_n·s + ω_n²)·e^(-θs)
    Diskretisering (z⁻¹ = q):  Tustin  s = (2/T)(1 - q)/(1 + q)
                               Backward Euler  s = (1 - q)/T
      C(z) = (b0 + b1·q + b2·q²)/(1 + a1·q + a2·q²)
      u[k] = b0·e[k] + b1·e[k-1] + b2·e[k-2] - a1·u[k-1] - a2·u[k-2]
    Analog realisering (én inverterende op-amp + inverter):
      Z_in = R1 ∥ (R_d + 1/(sC1)),  Z_f = R2 + 1/(sC2)
      C_r(s) = (1 + sR2C2)(1 + s(R1 + R_d)C1) / (sR1C2·(1 + sR_dC1))
      Eksakt match: C2 = 1/(K_i·R1),  T_f = R_d·C1,  X = (R1 + R_d)C1 og Y = R2C2
      er rødder i z² - S·z + P = 0 med S = (K_p + K_i·T_f)/K_i,
      P = (K_p·T_f + K_d)/K_i  (kræver reelle nulpunkter: S² ≥ 4P).
    Marginer: L(jω) = C(jω)·G(jω); fasemargin ved |L| = 1, forstærknings-
    margin ved ∠L = -180°. Digital sløjfe: C(e^(jωT))·ZOH(jω)·G(jω),
    ZOH = (1 - e^(-jωT))/(jωT).
    Step-respons: RK4 af proces + regulator (analog) og proces med
    sample-and-hold af differensligningen (digital).

  PLL-loopfilter (charge pump, passivt, D. Banerjee: "PLL Performance,
  Simulation and Design", 5. udg., kap. 22-23)
  ------------------------------------------------------------------------
    Z(s) = (1 + sT2)/(s·(A2s² + A1s + A0)),  T2 = R2·C2
    A0 = C1 + C2 + C3,  A1 = C1(T2 + T3) + C2·T3 + C3·T2,  A2 = C1·T2·T3,  T3 = R3·C3
    Åben sløjfe: L(s) = K_φ·K_VCO·Z(s)/(N·s),  K_VCO i rad/s/V
    2. orden: T1 = (sec φ - tan φ)/ω_c,  T2 = 1/(ω_c²·T1),
              A0 = K_φK_VCO/(Nω_c²)·√((1 + ω_c²T2²)/(1 + ω_c²T1²))
              C1 = A0·T1/T2,  C2 = A0 - C1,  R2 = T2/C2
    3. orden: T3 = T31·T1,  T2 = γ/(ω_c²(T1 + T3)) (γ = 1); T1 løses numerisk af
              φ = atan(ω_cT2) - atan(ω_cT1) - atan(ω_cT3)
              A0 = K_φK_VCO/(Nω_c²)·√((1 + ω_c²T2²)/((1 + ω_c²T1²)(1 + ω_c²T3²)))
              A1 = A0(T1 + T3),  A2 = A0·T1·T3.
              Fire komponenter (C1, C2, C3, R3) og tre ligninger: for givet C1 er
              T3,net = A2/(C1·T2), C3 = (A1 - C1·T2 - T3,net·A0)/(T2 - T3,net),
              C2 = A0 - C1 - C3. Programmet vælger det C1, der giver største C3
              (mindste R3 og dermed mindst termisk støj fra R3).
    Reference-spur fra charge-pump-læk (smalbåndet FM):
      V_rip = 2·I_læk·|Z(jω_PFD)|,  spur = 20·log10(K_VCO·I_læk·|Z(jω_PFD)|/f_PFD) dBc
    Låsetid: frekvensspring Δf på udgangen, lineær model
      T(s) = L(s)/(1 + L(s)), tid til |Δf·(1 - y(t))| < tolerance (RK4).
  ============================================================================ }
unit uEngine_Mod12_ControlPLL;

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}

interface

uses
  SysUtils, Math, Types, uComplex, uCore_ESeries, uCore_WorstCase;

type
  TPIDForm = (pfParallel, pfStandard);
  TPIDType = (ptP, ptPI, ptPID);
  TPlantKind = (pkFirst, pkSecond);
  TDiscMethod = (dmTustin, dmBackward);

  TPoly3 = array[0..2] of Double;     { stigende potenser af s eller q }

  TPIDInput = record
    Form: TPIDForm;
    Kind: TPIDType;
    Kp, Ki, Kd: Double;      { parallel form }
    Ti, Td: Double;          { standardform [s] }
    NFilt: Double;           { T_f = T_d/N }
    Plant: TPlantKind;
    K: Double;
    Tau: Double;             { [s] }
    Fn: Double;              { [Hz] }
    Zeta: Double;
    Theta: Double;           { dødtid [s] }
    Fs: Double;              { samplingfrekvens [Hz] }
    Disc: TDiscMethod;
    R1: Double;              { analog: indgangsmodstand [Ω] }
    RSeries, CSeries: TESeries;
    TSim: Double;            { 0 = automatisk }
    Saturate: Boolean;       { aktuatorbegrænsning i den digitale simulering }
    UMin, UMax: Double;      { aktuatorens grænser (samme enhed som u) }
  end;

  TPIDResult = record
    OK: Boolean;
    Msg: string;
    Kp, Ki, Kd, Tf, Ti, Td: Double;
    NumC, DenC: TPoly3;              { ideel C(s) }
    B, A: TPoly3;                    { digital: b0..b2, 1, a1, a2 }
    DigitalStable: Boolean;
    { analog realisering }
    AnalogOK: Boolean;
    AnalogMsg: string;
    R1I, R2I, RdI, C1I, C2I: Double;
    R1, R2, Rd, C1, C2: Double;      { E-serie, NaN = ikke brugt }
    KpA, KiA, KdA, TfA: Double;      { realiseret }
    NumA, DenA: TPoly3;
    { marginer }
    Wc, PM, W180, GM: Double;        { ideel analog sløjfe }
    WcD, PMD: Double;                { digital sløjfe }
    WcA, PMA: Double;                { realiseret analog }
    { step-respons }
    YFinal: Double;
    OvershootPct, TRise, TSettle: Double;
    OvershootD, TRiseD, TSettleD: Double;
    Unstable, UnstableD: Boolean;
    T, Y, U, YD, UD, YA: TDoubleDynArray;
    YW, UW: TDoubleDynArray;         { digital, begrænset UDEN anti-windup (nil hvis ingen grænser) }
    OvershootW, TSettleW: Double;
    SatActive: Boolean;              { udgangen ramte grænserne i simuleringen }
    { Bode }
    F, MagC, PhC, MagCD, PhCD, MagCA, MagL, PhL, MagLD, PhLD: TDoubleDynArray;
  end;

  TPLLInput = record
    Order: Integer;          { 2 eller 3 }
    ICP: Double;             { [A] }
    KVCO: Double;            { [Hz/V] }
    FPFD: Double;
    FVCO: Double;
    Fc: Double;              { ønsket sløjfebåndbredde [Hz] }
    PM: Double;              { [°] }
    T31: Double;             { T3/T1 (3. orden) }
    ILeak: Double;           { charge-pump-læk [A] }
    DeltaF: Double;          { frekvensspring på udgangen [Hz] }
    FTol: Double;            { låsetolerance [Hz] }
    RSeries, CSeries: TESeries;
  end;

  TPLLResult = record
    OK: Boolean;
    Msg: string;
    N: Double;
    Frac: Double;
    T1, T2, T3: Double;
    A0, A1, A2: Double;
    C1I, C2I, C3I, R2I, R3I: Double;
    C1, C2, C3, R2, R3: Double;      { E-serie (C3/R3 = 0 for 2. orden) }
    FcAct, PMAct: Double;
    FcIdeal, PMIdeal: Double;
    LPFDdB: Double;                  { |L(jω_PFD)| [dB] }
    ZPFD: Double;                    { |Z(jω_PFD)| [Ω] }
    SpurdBc: Double;
    FFrac, FracGaindB: Double;       { fraktional-N: offset og |T| der }
    PeakingdB: Double;               { største |T| [dB] }
    F3dB: Double;                    { lukket sløjfes -3 dB-frekvens }
    TLock: Double;
    OvershootHz: Double;
    F, MagL, PhL, MagT, MagLI: TDoubleDynArray;
    T, Fout: TDoubleDynArray;        { frekvensspring [s], [Hz] }
  end;

const
  PIDFormNames: array[TPIDForm] of string = ('Parallel (K_p, K_i, K_d)',
    'Standard (K_p, T_i, T_d)');
  PIDTypeNames: array[TPIDType] of string = ('P', 'PI', 'PID');
  PlantNames: array[TPlantKind] of string = ('1. orden: K/(τs+1)·e^(-θs)',
    '2. orden: Kω_n²/(s²+2ζω_ns+ω_n²)·e^(-θs)');
  DiscNames: array[TDiscMethod] of string = ('Tustin (bilineær)', 'Backward Euler');

function DefaultPID: TPIDInput;
function AnalyzePID(const I: TPIDInput): TPIDResult;
procedure PIDStepCoefs(Ki, Kd, Tf, T: Double; Disc: TDiscMethod; out c0, c1, da, db: Double);
procedure SIMCTune(const I: TPIDInput; out Kp, Ti, Td: Double);
function DefaultPLL: TPLLInput;
function AnalyzePLL(const I: TPLLInput): TPLLResult;
{ fælles worst-case (Etape 15). PID: realiserede K_p, K_i, K_d og fasemargin med E-serie-R/C
  (tolerance + TK). PLL: f_c og fasemargin med sløjfefiltrets R/C. }
procedure PIDWorstCase(const I: TPIDInput; const R: TPIDResult; const S: TWCSettings;
  out Vars: TWCVarArray; out WKp, WKi, WKd, WPM: TWCResult);
procedure PLLWorstCase(const I: TPLLInput; const R: TPLLResult; const S: TWCSettings;
  out Vars: TWCVarArray; out WFc, WPM: TWCResult);
{ hjælp }
function PolyEvalC(const P: TPoly3; const S: Complex): Complex;
function DiscretizeTF(const Num, Den: TPoly3; T: Double; M: TDiscMethod;
  out B, A: TPoly3): Boolean;
function PLLZ(C1, C2, C3, R2, R3: Double; W: Double): Complex;

implementation

const
  BodePts = 400;

function Fin(const X: Double): Boolean; inline;
begin
  Result := not (IsNan(X) or IsInfinite(X));
end;

function PolyEvalC(const P: TPoly3; const S: Complex): Complex;
begin
  Result := (P[2] * S + P[1]) * S + P[0];
end;

function PolyDeg(const P: TPoly3): Integer;
begin
  if P[2] <> 0 then Result := 2
  else if P[1] <> 0 then Result := 1
  else Result := 0;
end;

{ (1 - q)^a·(1 + q)^b som polynomium i q (a + b ≤ 2) }
procedure Binom(a, b: Integer; out P: TPoly3);
var
  i: Integer;
  Q: TPoly3;
begin
  P[0] := 1; P[1] := 0; P[2] := 0;
  for i := 1 to a do
  begin
    Q[0] := P[0]; Q[1] := P[1] - P[0]; Q[2] := P[2] - P[1];
    P := Q;
  end;
  for i := 1 to b do
  begin
    Q[0] := P[0]; Q[1] := P[1] + P[0]; Q[2] := P[2] + P[1];
    P := Q;
  end;
end;

function DiscretizeTF(const Num, Den: TPoly3; T: Double; M: TDiscMethod;
  out B, A: TPoly3): Boolean;
var
  deg, j, i: Integer;
  c, cj: Double;
  P: TPoly3;
  Bq, Aq: TPoly3;
begin
  Result := False;
  for i := 0 to 2 do begin B[i] := 0; A[i] := 0; Bq[i] := 0; Aq[i] := 0; end;
  if T <= 0 then Exit;
  deg := Max(PolyDeg(Num), PolyDeg(Den));
  if M = dmTustin then c := 2 / T else c := 1 / T;
  { s^j → c^j·(1-q)^j/(1+q)^j; gang med (1+q)^deg (Tustin) }
  for j := 0 to deg do
  begin
    cj := Power(c, j);
    if M = dmTustin then Binom(j, deg - j, P) else Binom(j, 0, P);
    for i := 0 to 2 do
    begin
      Bq[i] := Bq[i] + Num[j] * cj * P[i];
      Aq[i] := Aq[i] + Den[j] * cj * P[i];
    end;
  end;
  if Aq[0] = 0 then Exit;
  for i := 0 to 2 do
  begin
    B[i] := Bq[i] / Aq[0];
    A[i] := Aq[i] / Aq[0];
  end;
  Result := True;
end;

function PolyEvalR(const P: TPoly3; X: Double): Double;
begin
  Result := (P[2] * X + P[1]) * X + P[0];
end;

{ ----------------------------------------------------- tilstandsmodel ---- }

type
  { x' = A·x + B·u,  y = C·x + D·u   (op til 4 tilstande) }
  TSS = record
    N: Integer;
    A: array[0..3, 0..3] of Double;
    B, C: array[0..3] of Double;
    D: Double;
  end;

{ kontrollerbar kanonisk form af Num/Den (stigende potenser, deg ≤ 4) }
function TFToSS(const Num, Den: array of Double; out S: TSS): Boolean;
var
  n, i, j: Integer;
  an: Double;
  b, a: array[0..4] of Double;
begin
  Result := False;
  S := Default(TSS);
  n := High(Den);
  while (n > 0) and (Den[n] = 0) do Dec(n);
  if (n > 4) or (Den[n] = 0) then Exit;
  for i := 0 to 4 do begin b[i] := 0; a[i] := 0; end;
  for i := 0 to Min(High(Num), 4) do
    if Num[i] <> 0 then
    begin
      if i > n then Exit;      { ikke proper }
      b[i] := Num[i];
    end;
  an := Den[n];
  for i := 0 to n do a[i] := Den[i] / an;
  for i := 0 to n do b[i] := b[i] / an;
  S.N := n;
  S.D := b[n];
  for i := 0 to n - 1 do b[i] := b[i] - S.D * a[i];
  for i := 0 to n - 2 do S.A[i, i + 1] := 1;
  for j := 0 to n - 1 do S.A[n - 1, j] := -a[j];
  if n > 0 then S.B[n - 1] := 1;
  for j := 0 to n - 1 do S.C[j] := b[j];
  Result := True;
end;

{ ============================================================== PID == }

function DefaultPID: TPIDInput;
begin
  Result := Default(TPIDInput);
  Result.Form := pfParallel;
  Result.Kind := ptPID;
  Result.Kp := 2.0;
  Result.Ki := 4.0;
  Result.Kd := 0.1;
  Result.Ti := 0.5;
  Result.Td := 0.05;
  Result.NFilt := 10;
  Result.Plant := pkFirst;
  Result.K := 1.0;
  Result.Tau := 0.5;
  Result.Fn := 2.0;
  Result.Zeta := 0.5;
  Result.Theta := 0.05;
  Result.Fs := 200;
  Result.Disc := dmTustin;
  Result.R1 := 100e3;
  Result.RSeries := esE96;
  Result.CSeries := esE12;
  Result.TSim := 0;
  Result.Saturate := False;
  Result.UMin := 0;
  Result.UMax := 1.5;
end;

procedure SIMCTune(const I: TPIDInput; out Kp, Ti, Td: Double);
var
  TauC, Th, T1, T2, wv, Kc, TI_, TD_: Double;
begin
  { Skogestad SIMC (2003), τ_c = θ (dog mindst 0,1·τ1). Serieform
    K_c(1 + 1/(τ_I·s))(1 + τ_D·s) omregnes til standardform. }
  Th := Max(I.Theta, 0);
  if I.Plant = pkFirst then
  begin
    T1 := I.Tau;
    T2 := 0;
  end
  else
  begin
    wv := 2 * Pi * I.Fn;
    if I.Zeta >= 1 then
    begin
      T1 := (I.Zeta + Sqrt(Sqr(I.Zeta) - 1)) / wv;
      T2 := 1 / (Sqr(wv) * T1);
    end
    else
    begin
      { underdæmpet proces: tilnærmes med τ1 = τ2 = 1/ω_n }
      T1 := 1 / wv;
      T2 := 1 / wv;
    end;
  end;
  TauC := Max(Th, 0.1 * T1);
  Kc := T1 / (I.K * (TauC + Th));
  TI_ := Min(T1, 4 * (TauC + Th));
  TD_ := T2;
  Kp := Kc * (1 + TD_ / TI_);
  Ti := TI_ + TD_;
  Td := TI_ * TD_ / (TI_ + TD_);
end;

function PlantResp(const I: TPIDInput; W: Double): Complex;
var
  s: Complex;
  wn: Double;
begin
  s := cinit(0, W);
  if I.Plant = pkFirst then
    Result := I.K / (I.Tau * s + 1)
  else
  begin
    wn := 2 * Pi * I.Fn;
    Result := I.K * Sqr(wn) / (s * s + 2 * I.Zeta * wn * s + Sqr(wn));
  end;
  if I.Theta > 0 then Result := Result * cexp(cinit(0, -W * I.Theta));
end;

{ fasemargin: højeste krydsning af |L| = 1 }
procedure Margins(const W, Mag, Ph: array of Double; out Wc, PM, W180, GM: Double);
var
  k: Integer;
  f, p: Double;
begin
  Wc := NaN; PM := NaN; W180 := NaN; GM := Infinity;
  for k := High(Mag) downto 1 do
    if (Mag[k - 1] >= 1) and (Mag[k] < 1) then
    begin
      f := Ln(Mag[k - 1]) / (Ln(Mag[k - 1]) - Ln(Mag[k]));
      Wc := Exp(Ln(W[k - 1]) + f * (Ln(W[k]) - Ln(W[k - 1])));
      p := Ph[k - 1] + f * (Ph[k] - Ph[k - 1]);
      PM := 180 + p;
      Break;
    end;
  for k := 1 to High(Ph) do
    if (Ph[k - 1] > -180) and (Ph[k] <= -180) then
    begin
      f := (Ph[k - 1] + 180) / (Ph[k - 1] - Ph[k]);
      W180 := Exp(Ln(W[k - 1]) + f * (Ln(W[k]) - Ln(W[k - 1])));
      GM := -20 * Log10(Max(Mag[k - 1] * Power(Mag[k] / Mag[k - 1], f), 1e-300));
      Break;
    end;
end;

procedure Unwrap(var Ph: TDoubleDynArray);
var
  k: Integer;
  d: Double;
begin
  for k := 1 to High(Ph) do
  begin
    d := Ph[k] - Ph[k - 1];
    while d > 180 do begin Ph[k] := Ph[k] - 360; d := d - 360; end;
    while d < -180 do begin Ph[k] := Ph[k] + 360; d := d + 360; end;
  end;
end;

{ step-respons af lukket sløjfe; Digital = True: regulatoren er en
  differensligning (B, A) med periode TS; ellers kontinuert Num/Den }
{ Koefficienter til den strukturerede digitale PID (samme diskretisering
  som B/A): Tustin: c0 = c1 = K_i·T/2, da = (2T_f - T)/(2T_f + T), db = 2K_d/(2T_f + T);
  Backward Euler: c0 = K_i·T, c1 = 0, da = T_f/(T_f + T), db = K_d/(T_f + T). }
procedure PIDStepCoefs(Ki, Kd, Tf, T: Double; Disc: TDiscMethod; out c0, c1, da, db: Double);
begin
  if Disc = dmTustin then
  begin
    c0 := Ki * T / 2; c1 := c0;
    if Kd > 0 then
    begin
      da := (2 * Tf - T) / (2 * Tf + T);
      db := 2 * Kd / (2 * Tf + T);
    end
    else
    begin
      da := 0; db := 0;
    end;
  end
  else
  begin
    c0 := Ki * T; c1 := 0;
    if Kd > 0 then
    begin
      da := Tf / (Tf + T);
      db := Kd / (Tf + T);
    end
    else
    begin
      da := 0; db := 0;
    end;
  end;
end;

{ SatMode (kun digital): 0 = ingen begrænsning (differensligningen B/A),
  1 = begrænsning med anti-windup, 2 = begrænsning uden anti-windup.
  Ved 1 og 2 køres regulatoren på struktureret form med separate tilstande,
  præcis som ee_ctrl_step() i C-headeren (se PIDStepCoefs):
    i[k] = i[k-1] + c0·e[k] + c1·e[k-1]
    d[k] = da·d[k-1] + db·(e[k] - e[k-1])
    u    = Kp·e[k] + i[k] + d[k]
  Anti-windup (betinget integration): hvis u ligger uden for grænserne, og
  integraltrinnet skubber længere ud, beholdes i[k-1]. Til sidst klippes u. }
procedure SimLoop(const I: TPIDInput; const Num, Den, B, A: TPoly3; Digital: Boolean;
  TS, TEnd: Double; NOut: Integer; out T, Y, U: TDoubleDynArray; out Unstable: Boolean;
  SatMode: Integer = 0; PKp: Double = 0; PKi: Double = 0; PKd: Double = 0; PTf: Double = 0);
var
  Pss, Css: TSS;
  NP, NC, NS, k, j, q, Steps, Every, DelaySteps, Out, M: Integer;
  h, tm, ud, uk, e1, e2, u1, u2, ek, wn, FracD: Double;
  si, sd, inew, pp, c0, c1, da, db: Double;
  X, K1, K2, K3, K4, Xt: array[0..7] of Double;
  UHist: TDoubleDynArray;
  PNum, PDen: array of Double;

  function UDelayed(tt: Double): Double;
  var
    p: Double;
    n: Integer;
  begin
    p := (tt - I.Theta) / h;
    if p < 0 then Exit(0);
    n := Floor(p);
    if n >= High(UHist) then Exit(UHist[High(UHist)]);
    FracD := p - n;
    Result := UHist[n] + FracD * (UHist[n + 1] - UHist[n]);
  end;

  procedure Deriv(const S: array of Double; tt: Double; UHold: Double; var Dx: array of Double);
  var
    a, b: Integer;
    yp, e, uc, up: Double;
  begin
    yp := 0;
    for a := 0 to NP - 1 do yp := yp + Pss.C[a] * S[a];
    e := 1 - yp;
    if Digital then uc := UHold
    else
    begin
      uc := Css.D * e;
      for a := 0 to NC - 1 do uc := uc + Css.C[a] * S[NP + a];
    end;
    if I.Theta > 0 then up := UDelayed(tt) else up := uc;
    for a := 0 to NP - 1 do
    begin
      Dx[a] := Pss.B[a] * up;
      for b := 0 to NP - 1 do Dx[a] := Dx[a] + Pss.A[a, b] * S[b];
    end;
    if not Digital then
      for a := 0 to NC - 1 do
      begin
        Dx[NP + a] := Css.B[a] * e;
        for b := 0 to NC - 1 do Dx[NP + a] := Dx[NP + a] + Css.A[a, b] * S[NP + b];
      end;
  end;

  function OutY(const S: array of Double): Double;
  var
    a: Integer;
  begin
    Result := 0;
    for a := 0 to NP - 1 do Result := Result + Pss.C[a] * S[a];
  end;

  function CtrlU(const S: array of Double): Double;
  var
    a: Integer;
  begin
    Result := Css.D * (1 - OutY(S));
    for a := 0 to NC - 1 do Result := Result + Css.C[a] * S[NP + a];
  end;

begin
  T := nil; Y := nil; U := nil;
  Unstable := False;
  if I.Plant = pkFirst then
  begin
    SetLength(PNum, 1); PNum[0] := I.K;
    SetLength(PDen, 2); PDen[0] := 1; PDen[1] := I.Tau;
  end
  else
  begin
    wn := 2 * Pi * I.Fn;
    SetLength(PNum, 1); PNum[0] := I.K * Sqr(wn);
    SetLength(PDen, 3); PDen[0] := Sqr(wn); PDen[1] := 2 * I.Zeta * wn; PDen[2] := 1;
  end;
  TFToSS(PNum, PDen, Pss);
  NP := Pss.N;
  if Digital then NC := 0
  else
  begin
    TFToSS([Num[0], Num[1], Num[2]], [Den[0], Den[1], Den[2]], Css);
    NC := Css.N;
  end;
  NS := NP + NC;
  { skridt: fint q forhold til alle tidskonstanter og dødtiden }
  Steps := 20000;
  h := TEnd / Steps;
  if Digital then
  begin
    M := Round(EnsureRange(TS / h, 1, 1e6));
    h := TS / M;
  end
  else
    M := 1;
  if (I.Theta > 0) and (h > I.Theta / 4) then
  begin
    if Digital then
    begin
      M := Round(Min(1e7, M * EnsureRange(Ceil(Min(h / (I.Theta / 4), 1e7)), 1, 1e7)));
      h := TS / M;
    end
    else
      h := I.Theta / 4;
  end;
  Steps := Ceil(EnsureRange(TEnd / h, 1, 2000000));
  SetLength(UHist, Steps + 2);
  for j := 0 to 7 do X[j] := 0;
  Every := Max(1, Steps div NOut);
  SetLength(T, Steps div Every + 2);
  SetLength(Y, Length(T));
  SetLength(U, Length(T));
  e1 := 0; e2 := 0; u1 := 0; u2 := 0;
  uk := 0;
  si := 0; sd := 0;
  PIDStepCoefs(PKi, PKd, PTf, TS, I.Disc, c0, c1, da, db);
  Out := 0;
  tm := 0;
  try
  for k := 0 to Steps do
  begin
    { regulatorens udgang nu }
    if Digital then
    begin
      if k mod M = 0 then
      begin
        ek := 1 - OutY(X);
        if SatMode = 0 then
        begin
          uk := B[0] * ek + B[1] * e1 + B[2] * e2 - A[1] * u1 - A[2] * u2;
          e2 := e1; e1 := ek; u2 := u1; u1 := uk;
        end
        else
        begin
          inew := si + c0 * ek + c1 * e1;
          sd := da * sd + db * (ek - e1);
          pp := PKp * ek;
          uk := pp + inew + sd;
          if (SatMode = 1) and (((uk > I.UMax) and (inew > si)) or ((uk < I.UMin) and (inew < si))) then
          begin
            inew := si;
            uk := pp + inew + sd;
          end;
          uk := EnsureRange(uk, I.UMin, I.UMax);
          si := inew;
          e1 := ek;
        end;
      end;
      ud := uk;
    end
    else
      ud := CtrlU(X);
    UHist[k] := ud;
    if k mod Every = 0 then
    begin
      if Out < Length(T) then
      begin
        T[Out] := tm;
        Y[Out] := OutY(X);
        U[Out] := ud;
        Inc(Out);
      end;
    end;
    if k = Steps then Break;
    if IsNan(OutY(X)) or (Abs(OutY(X)) > 1e6) then
    begin
      Unstable := True;
      Break;
    end;
    for q := 0 to NS - 1 do
      if IsNan(X[q]) or (Abs(X[q]) > 1e100) then Unstable := True;
    if Unstable then Break;
    { RK4 }
    Deriv(X, tm, ud, K1);
    for q := 0 to NS - 1 do Xt[q] := X[q] + 0.5 * h * K1[q];
    Deriv(Xt, tm + 0.5 * h, ud, K2);
    for q := 0 to NS - 1 do Xt[q] := X[q] + 0.5 * h * K2[q];
    Deriv(Xt, tm + 0.5 * h, ud, K3);
    for q := 0 to NS - 1 do Xt[q] := X[q] + h * K3[q];
    Deriv(Xt, tm + h, ud, K4);
    for q := 0 to NS - 1 do
      X[q] := X[q] + h / 6 * (K1[q] + 2 * K2[q] + 2 * K3[q] + K4[q]);
    tm := tm + h;
  end;
  except
    { numerisk overløb ved ekstreme indtastninger behandles som ustabil sløjfe }
    on EMathError do Unstable := True;
  end;
  SetLength(T, Out);
  SetLength(Y, Out);
  SetLength(U, Out);
end;

procedure StepMetrics(const T, Y: TDoubleDynArray; YF: Double; out Ov, Tr, Ts: Double);
var
  k: Integer;
  t10, t90, YMax: Double;
begin
  Ov := NaN; Tr := NaN; Ts := NaN;
  if (Length(T) < 3) or (YF = 0) then Exit;
  YMax := -Infinity;
  t10 := NaN; t90 := NaN;
  for k := 0 to High(Y) do
  begin
    YMax := Max(YMax, Y[k] / YF);
    if IsNan(t10) and (Y[k] / YF >= 0.1) then t10 := T[k];
    if IsNan(t90) and (Y[k] / YF >= 0.9) then t90 := T[k];
  end;
  Ov := Max(0, (YMax - 1) * 100);
  if Fin(t10) and Fin(t90) then Tr := t90 - t10;
  Ts := 0;
  for k := High(Y) downto 0 do
    if Abs(Y[k] / YF - 1) > 0.02 then
    begin
      if k = High(Y) then Ts := Infinity else Ts := T[k + 1];
      Break;
    end;
end;

function AnalyzePID(const I: TPIDInput): TPIDResult;
var
  R: TPIDResult;
  k: Integer;
  wlo, whi, wv, wnyq, TS, TEnd, S, P, Disc, X1, X2, Xs, Ys, wn, Ws, Dummy: Double;
  Cj, Gj, Lj, z, Zoh, CDj, CAj: Complex;
  W, ML, PL: TDoubleDynArray;
  Roots: array[0..1] of Double;
  Best: Integer;
  Dum1, Dum2: TDoubleDynArray;
  UA: TDoubleDynArray;
  UnstA, UnstW: Boolean;
  SatMode: Integer;
  TrW, Eps: Double;

  function ToGrid(const Src: TDoubleDynArray): TDoubleDynArray;
  var
    q, b: Integer;
  begin
    if Length(Src) = Length(R.T) then Exit(Copy(Src, 0, Length(Src)));
    SetLength(Result, Length(R.T));
    for q := 0 to High(R.T) do
    begin
      b := Min(High(Src), Round(R.T[q] / Max(R.T[High(R.T)], 1e-300) * High(Src)));
      if b >= 0 then Result[q] := Src[b] else Result[q] := NaN;
    end;
  end;

begin
  R := Default(TPIDResult);
  R.OK := False;
  if not (Fin(I.Kp) and Fin(I.Ki) and Fin(I.Kd) and Fin(I.Ti) and Fin(I.Td) and
    Fin(I.NFilt) and Fin(I.K) and Fin(I.Tau) and Fin(I.Fn) and Fin(I.Zeta) and
    Fin(I.Theta) and Fin(I.Fs) and Fin(I.R1) and Fin(I.TSim)) then
  begin
    R.Msg := 'Ugyldigt tal i indtastningen.';
    Exit(R);
  end;
  { ---- parametre }
  R.Kp := I.Kp;
  if I.Form = pfParallel then
  begin
    R.Ki := I.Ki;
    R.Kd := I.Kd;
  end
  else
  begin
    if (I.Kind <> ptP) and (I.Ti <= 0) then
    begin
      R.Msg := 'T_i skal være > 0.';
      Exit(R);
    end;
    if I.Kind <> ptP then R.Ki := I.Kp / I.Ti else R.Ki := 0;
    R.Kd := I.Kp * I.Td;
  end;
  if I.Kind = ptP then begin R.Ki := 0; R.Kd := 0; end;
  if I.Kind = ptPI then R.Kd := 0;
  if (R.Kp <= 0) or (R.Ki < 0) or (R.Kd < 0) or ((I.Kind <> ptP) and (R.Ki <= 0)) or
    ((I.Kind = ptPID) and (R.Kd <= 0)) then
  begin
    R.Msg := 'Kræver K_p > 0, K_i > 0 (PI/PID) og K_d > 0 (PID).';
    Exit(R);
  end;
  if (I.Kind = ptPID) and ((I.NFilt < 1) or (I.NFilt > 1000)) then
  begin
    R.Msg := 'Derivatfilterets N skal ligge mellem 1 og 1000.';
    Exit(R);
  end;
  if (I.K = 0) or (I.Theta < 0) or (I.Fs <= 0) or (I.TSim < 0) or (I.R1 <= 0) then
  begin
    R.Msg := 'Kræver K ≠ 0, θ ≥ 0, f_s > 0, R1 > 0 og t_sim ≥ 0.';
    Exit(R);
  end;
  if ((I.Plant = pkFirst) and (I.Tau <= 0)) or ((I.Plant = pkSecond) and
    ((I.Fn <= 0) or (I.Zeta <= 0))) then
  begin
    R.Msg := 'Processen kræver τ > 0 (1. orden) eller f_n > 0 og ζ > 0 (2. orden).';
    Exit(R);
  end;
  if I.Saturate and not (Fin(I.UMin) and Fin(I.UMax) and (I.UMin < I.UMax)) then
  begin
    R.Msg := 'Aktuatorgrænser: kræver U_min < U_max.';
    Exit(R);
  end;
  if R.Ki > 0 then R.Ti := R.Kp / R.Ki else R.Ti := Infinity;
  R.Td := R.Kd / R.Kp;
  if I.Kind = ptPID then R.Tf := R.Td / I.NFilt else R.Tf := 0;
  { ---- ideel C(s) }
  case I.Kind of
    ptP:
      begin
        R.NumC[0] := R.Kp; R.NumC[1] := 0; R.NumC[2] := 0;
        R.DenC[0] := 1; R.DenC[1] := 0; R.DenC[2] := 0;
      end;
    ptPI:
      begin
        R.NumC[0] := R.Ki; R.NumC[1] := R.Kp; R.NumC[2] := 0;
        R.DenC[0] := 0; R.DenC[1] := 1; R.DenC[2] := 0;
      end;
  else
    begin
      R.NumC[0] := R.Ki; R.NumC[1] := R.Kp + R.Ki * R.Tf; R.NumC[2] := R.Kp * R.Tf + R.Kd;
      R.DenC[0] := 0; R.DenC[1] := 1; R.DenC[2] := R.Tf;
    end;
  end;
  TS := 1 / I.Fs;
  if I.Plant = pkFirst then Ws := 1 / I.Tau else Ws := 2 * Pi * I.Fn;
  if not DiscretizeTF(R.NumC, R.DenC, TS, I.Disc, R.B, R.A) then
  begin
    R.Msg := 'Diskretiseringen mislykkedes.';
    Exit(R);
  end;
  { differensligningens poler: z² + a1·z + a2 = 0. Integratorpolen z = 1 er
    tilladt; en pol nær z = -1 (T_f < T/2 med Tustin) giver ringning ved Nyquist. }
  Disc := Sqr(R.A[1]) - 4 * R.A[2];
  if Disc >= 0 then
  begin
    Roots[0] := (-R.A[1] + Sqrt(Disc)) / 2;
    Roots[1] := (-R.A[1] - Sqrt(Disc)) / 2;
    R.DigitalStable := (Abs(Roots[0]) <= 1 + 1e-9) and (Abs(Roots[1]) <= 1 + 1e-9) and
      (Roots[0] > -0.9) and (Roots[1] > -0.9);
  end
  else
    R.DigitalStable := (Sqrt(Abs(R.A[2])) < 1) and (-R.A[1] / 2 > -0.9);
  { ---- analog realisering }
  R.AnalogOK := False;
  R.R1 := NaN; R.R2 := NaN; R.Rd := NaN; R.C1 := NaN; R.C2 := NaN;
  R.R1I := NaN; R.R2I := NaN; R.RdI := NaN; R.C1I := NaN; R.C2I := NaN;
  R.R1I := I.R1;
  R.R1 := ENearest(I.R1, I.RSeries);
  case I.Kind of
    ptP:
      begin
        R.R2I := R.Kp * R.R1;
        R.R2 := ENearest(R.R2I, I.RSeries);
        R.AnalogOK := (R.R1 > 0) and (R.R2 > 0);
      end;
    ptPI:
      begin
        R.R2I := R.Kp * R.R1;
        R.C2I := 1 / (R.Ki * R.R1);
        R.R2 := ENearest(R.R2I, I.RSeries);
        R.C2 := ENearest(R.C2I, I.CSeries);
        R.AnalogOK := (R.R1 > 0) and (R.R2 > 0) and (R.C2 > 0);
      end;
  else
    begin
      R.C2I := 1 / (R.Ki * R.R1);
      S := (R.Kp + R.Ki * R.Tf) / R.Ki;
      P := (R.Kp * R.Tf + R.Kd) / R.Ki;
      Disc := Sqr(S) - 4 * P;
      if Disc < 0 then
        R.AnalogMsg := 'Regulatoren har komplekse nulpunkter (K_p² < 4·K_i·K_d med filter); ' +
          'den kan ikke laves med én op-amp. Hæv K_p, sænk K_i·K_d, eller brug en ' +
          'parallel-kobling med tre op-amps.'
      else
      begin
        X1 := (S + Sqrt(Disc)) / 2;
        X2 := (S - Sqrt(Disc)) / 2;
        { X = (R1 + R_d)C1 skal være > T_f; vælg den løsning, hvor R2 ligger nærmest R1 }
        Best := -1;
        Dummy := Infinity;
        for k := 0 to 1 do
        begin
          if k = 0 then begin Xs := X1; Ys := X2; end else begin Xs := X2; Ys := X1; end;
          if (Xs > R.Tf * (1 + 1e-9)) and (Ys > 0) then
            if Abs(Ln(Ys / R.C2I / R.R1)) < Dummy then
            begin
              Dummy := Abs(Ln(Ys / R.C2I / R.R1));
              Best := k;
            end;
        end;
        if Best < 0 then
          R.AnalogMsg := 'Ingen gyldig løsning med positive komponenter (T_f for stor).'
        else
        begin
          if Best = 0 then begin Xs := X1; Ys := X2; end else begin Xs := X2; Ys := X1; end;
          R.C1I := (Xs - R.Tf) / R.R1;
          R.RdI := R.Tf / R.C1I;
          R.R2I := Ys / R.C2I;
          R.R2 := ENearest(R.R2I, I.RSeries);
          R.Rd := ENearest(R.RdI, I.RSeries);
          R.C1 := ENearest(R.C1I, I.CSeries);
          R.C2 := ENearest(R.C2I, I.CSeries);
          R.AnalogOK := (R.R1 > 0) and (R.R2 > 0) and (R.Rd > 0) and (R.C1 > 0) and (R.C2 > 0);
        end;
      end;
    end;
  end;
  if R.AnalogOK then
  begin
    case I.Kind of
      ptP:
        begin
          R.NumA[0] := R.R2 / R.R1; R.NumA[1] := 0; R.NumA[2] := 0;
          R.DenA[0] := 1; R.DenA[1] := 0; R.DenA[2] := 0;
          R.KpA := R.R2 / R.R1; R.KiA := 0; R.KdA := 0; R.TfA := 0;
        end;
      ptPI:
        begin
          R.NumA[0] := 1; R.NumA[1] := R.R2 * R.C2; R.NumA[2] := 0;
          R.DenA[0] := 0; R.DenA[1] := R.R1 * R.C2; R.DenA[2] := 0;
          R.KpA := R.R2 / R.R1; R.KiA := 1 / (R.R1 * R.C2); R.KdA := 0; R.TfA := 0;
        end;
    else
      begin
        Xs := (R.R1 + R.Rd) * R.C1;
        Ys := R.R2 * R.C2;
        R.NumA[0] := 1; R.NumA[1] := Xs + Ys; R.NumA[2] := Xs * Ys;
        R.DenA[0] := 0; R.DenA[1] := R.R1 * R.C2; R.DenA[2] := R.R1 * R.C2 * R.Rd * R.C1;
        R.TfA := R.Rd * R.C1;
        R.KiA := 1 / (R.R1 * R.C2);
        R.KpA := (Xs + Ys) / (R.R1 * R.C2) - R.KiA * R.TfA;
        R.KdA := Xs * Ys / (R.R1 * R.C2) - R.KpA * R.TfA;
      end;
    end;
  end
  else if R.AnalogMsg = '' then
    R.AnalogMsg := 'Komponenterne er uden for E-seriens område.';
  { ---- Bode og marginer }
  wnyq := Pi / TS;
  wlo := Ws * 1e-2;
  if R.Ki > 0 then wlo := Min(wlo, R.Ki / R.Kp * 0.1);
  whi := Max(Ws * 1e3, wnyq * 0.999);
  if I.Theta > 0 then whi := Min(Max(whi, 1), Max(Ws * 1e3, 50 / I.Theta));
  whi := Max(whi, wlo * 100);
  SetLength(R.F, BodePts);
  SetLength(W, BodePts);
  SetLength(ML, BodePts);
  SetLength(PL, BodePts);
  SetLength(R.MagC, BodePts); SetLength(R.PhC, BodePts);
  SetLength(R.MagCD, BodePts); SetLength(R.PhCD, BodePts);
  SetLength(R.MagCA, BodePts);
  SetLength(R.MagL, BodePts); SetLength(R.PhL, BodePts);
  SetLength(R.MagLD, BodePts); SetLength(R.PhLD, BodePts);
  for k := 0 to BodePts - 1 do
  begin
    wv := wlo * Power(whi / wlo, k / (BodePts - 1));
    W[k] := wv;
    R.F[k] := wv / (2 * Pi);
    Cj := PolyEvalC(R.NumC, cinit(0, wv)) / PolyEvalC(R.DenC, cinit(0, wv));
    Gj := PlantResp(I, wv);
    Lj := Cj * Gj;
    R.MagC[k] := 20 * Log10(Max(cmod(Cj), 1e-300));
    R.PhC[k] := carg(Cj) * 180 / Pi;
    R.MagL[k] := 20 * Log10(Max(cmod(Lj), 1e-300));
    ML[k] := cmod(Lj);
    { fase: summen af regulatorens, procesens og dødtidens fase (unwrappes nedenfor) }
    R.PhL[k] := carg(Lj) * 180 / Pi;
    if R.AnalogOK then
    begin
      CAj := PolyEvalC(R.NumA, cinit(0, wv)) / PolyEvalC(R.DenA, cinit(0, wv));
      R.MagCA[k] := 20 * Log10(Max(cmod(CAj), 1e-300));
    end
    else
      R.MagCA[k] := NaN;
    if wv < wnyq then
    begin
      try
        z := cexp(cinit(0, -wv * TS));       { q = z⁻¹ }
        CDj := PolyEvalC(R.B, z) / PolyEvalC(R.A, z);
        Zoh := (1 - cexp(cinit(0, -wv * TS))) / cinit(0, wv * TS);
        R.MagCD[k] := 20 * Log10(Max(cmod(CDj), 1e-300));
        R.PhCD[k] := carg(CDj) * 180 / Pi;
        R.MagLD[k] := 20 * Log10(Max(cmod(CDj * Zoh * Gj), 1e-300));
        R.PhLD[k] := carg(CDj * Zoh * Gj) * 180 / Pi;
      except
        { pol præcis på enhedscirklen (ekstreme indtastninger): punktet udelades }
        on EMathError do
        begin
          R.MagCD[k] := NaN; R.PhCD[k] := NaN; R.MagLD[k] := NaN; R.PhLD[k] := NaN;
        end;
      end;
    end
    else
    begin
      R.MagCD[k] := NaN; R.PhCD[k] := NaN; R.MagLD[k] := NaN; R.PhLD[k] := NaN;
    end;
  end;
  Unwrap(R.PhC);
  Unwrap(R.PhL);
  for k := 0 to BodePts - 1 do PL[k] := R.PhL[k];
  Margins(W, ML, PL, R.Wc, R.PM, R.W180, R.GM);
  { digital: kun frekvenser under Nyquist }
  k := 0;
  while (k < BodePts) and not IsNan(R.MagLD[k]) do Inc(k);
  if k > 2 then
  begin
    SetLength(Dum1, k);
    SetLength(Dum2, k);
    for Best := 0 to k - 1 do
    begin
      Dum1[Best] := Power(10, R.MagLD[Best] / 20);
      Dum2[Best] := R.PhLD[Best];
    end;
    Unwrap(Dum2);
    for Best := 0 to k - 1 do R.PhLD[Best] := Dum2[Best];
    SetLength(W, k);
    Margins(W, Dum1, Dum2, R.WcD, R.PMD, Dummy, Disc);
    SetLength(W, BodePts);
    for Best := 0 to BodePts - 1 do W[Best] := 2 * Pi * R.F[Best];
  end
  else
  begin
    R.WcD := NaN; R.PMD := NaN;
  end;
  if R.AnalogOK then
  begin
    for k := 0 to BodePts - 1 do
    begin
      Lj := PolyEvalC(R.NumA, cinit(0, W[k])) / PolyEvalC(R.DenA, cinit(0, W[k])) *
        PlantResp(I, W[k]);
      ML[k] := cmod(Lj);
      PL[k] := carg(Lj) * 180 / Pi;
    end;
    Unwrap(PL);
    Margins(W, ML, PL, R.WcA, R.PMA, Dummy, Disc);
  end
  else
  begin
    R.WcA := NaN; R.PMA := NaN;
  end;
  { ---- step-respons }
  if R.Ki > 0 then R.YFinal := 1
  else R.YFinal := R.Kp * I.K / (1 + R.Kp * I.K);
  if I.TSim > 0 then TEnd := I.TSim
  else
  begin
    if I.Plant = pkFirst then wn := 1 / I.Tau else wn := I.Zeta * 2 * Pi * I.Fn;
    if Fin(R.Wc) and (R.Wc > 0) then TEnd := 12 / R.Wc else TEnd := 10 / wn;
    TEnd := Max(TEnd, Max(6 / wn, 10 * I.Theta));
    if R.Ki > 0 then TEnd := Max(TEnd, 4 * R.Ti);
    TEnd := Min(TEnd, 200 / wn + 50 * I.Theta);
    TEnd := Max(TEnd, 20 * TS);
  end;
  if TEnd / TS > 1e6 then
  begin
    R.Msg := 'Simuleringstiden er over 10⁶ samples. Hæv t_sim-grænsen eller sænk f_s.';
    Exit(R);
  end;
  SimLoop(I, R.NumC, R.DenC, R.B, R.A, False, TS, TEnd, 1000, R.T, R.Y, R.U, R.Unstable);
  if I.Saturate then SatMode := 1 else SatMode := 0;
  SimLoop(I, R.NumC, R.DenC, R.B, R.A, True, TS, TEnd, 1000, Dum1, R.YD, R.UD, R.UnstableD,
    SatMode, R.Kp, R.Ki, R.Kd, R.Tf);
  R.YW := nil; R.UW := nil;
  R.OvershootW := NaN; R.TSettleW := NaN;
  if I.Saturate then
  begin
    SimLoop(I, R.NumC, R.DenC, R.B, R.A, True, TS, TEnd, 1000, Dum1, R.YW, R.UW, UnstW, 2,
      R.Kp, R.Ki, R.Kd, R.Tf);
    R.YW := ToGrid(R.YW);
    R.UW := ToGrid(R.UW);
    if not UnstW then StepMetrics(R.T, R.YW, R.YFinal, R.OvershootW, TrW, R.TSettleW);
  end;
  if R.AnalogOK then
    SimLoop(I, R.NumA, R.DenA, R.B, R.A, False, TS, TEnd, 1000, Dum2, R.YA, UA, UnstA)
  else
    R.YA := nil;
  { justér længder (digital og realiseret skal følge R.T) }
  if Length(R.YD) <> Length(R.T) then
  begin
    SetLength(Dum2, Length(R.T));
    for k := 0 to High(R.T) do
    begin
      Best := Min(High(R.YD), Round(R.T[k] / Max(R.T[High(R.T)], 1e-300) * High(R.YD)));
      if Best >= 0 then Dum2[k] := R.YD[Best] else Dum2[k] := NaN;
    end;
    R.YD := Copy(Dum2, 0, Length(Dum2));
    SetLength(Dum2, Length(R.T));
    for k := 0 to High(R.T) do
    begin
      Best := Min(High(R.UD), Round(R.T[k] / Max(R.T[High(R.T)], 1e-300) * High(R.UD)));
      if Best >= 0 then Dum2[k] := R.UD[Best] else Dum2[k] := NaN;
    end;
    R.UD := Copy(Dum2, 0, Length(Dum2));
  end;
  if (R.YA <> nil) and (Length(R.YA) <> Length(R.T)) then
  begin
    SetLength(Dum2, Length(R.T));
    for k := 0 to High(R.T) do
    begin
      Best := Min(High(R.YA), Round(R.T[k] / Max(R.T[High(R.T)], 1e-300) * High(R.YA)));
      if Best >= 0 then Dum2[k] := R.YA[Best] else Dum2[k] := NaN;
    end;
    R.YA := Copy(Dum2, 0, Length(Dum2));
  end;
  if R.Unstable then
  begin
    R.OvershootPct := NaN; R.TRise := NaN; R.TSettle := NaN;
  end
  else
    StepMetrics(R.T, R.Y, R.YFinal, R.OvershootPct, R.TRise, R.TSettle);
  if R.UnstableD then
  begin
    R.OvershootD := NaN; R.TRiseD := NaN; R.TSettleD := NaN;
  end
  else
    StepMetrics(R.T, R.YD, R.YFinal, R.OvershootD, R.TRiseD, R.TSettleD);
  R.SatActive := False;
  if I.Saturate then
  begin
    Eps := 1e-9 * (I.UMax - I.UMin);
    for k := 0 to High(R.UD) do
      if not IsNan(R.UD[k]) and ((R.UD[k] >= I.UMax - Eps) or (R.UD[k] <= I.UMin + Eps)) then
      begin
        R.SatActive := True;
        Break;
      end;
  end;
  R.OK := True;
  Result := R;
end;

{ ============================================================== PLL == }

function DefaultPLL: TPLLInput;
begin
  Result := Default(TPLLInput);
  Result.Order := 3;
  Result.ICP := 5e-3;
  Result.KVCO := 30e6;
  Result.FPFD := 10e6;
  Result.FVCO := 2.4e9;
  Result.Fc := 100e3;
  Result.PM := 50;
  Result.T31 := 0.2;
  Result.ILeak := 1e-9;
  Result.DeltaF := 10e6;
  Result.FTol := 1e3;
  Result.RSeries := esE24;
  Result.CSeries := esE12;
end;

function PLLZ(C1, C2, C3, R2, R3: Double; W: Double): Complex;
var
  s, Y: Complex;
begin
  { C1 ∥ (R2 + C2) ∥ (R3 + C3); udgangen tages over C3 }
  s := cinit(0, W);
  Y := C1 * s + C2 * s / (1 + s * R2 * C2);
  if (C3 > 0) and (R3 > 0) then
  begin
    Y := Y + C3 * s / (1 + s * R3 * C3);
    Result := 1 / (Y * (1 + s * R3 * C3));
  end
  else
    Result := 1 / Y;
end;

function AnalyzePLL(const I: TPLLInput): TPLLResult;
var
  R: TPLLResult;
  wc, phi, Kv, K0, lo, hi, m, T2, T1, T3, T3n, C1, C3, C2, BestC1, BestC3, f, wv, a, b: Double;
  k, j, NPts, Steps, Every, Out: Integer;
  Lj, Zj, Tj: Complex;
  W, ML, PL: TDoubleDynArray;
  Dummy, Dum2: Double;
  Num, Den: array[0..4] of Double;
  S: TSS;
  X, K1, K2, K3, K4, Xt: array[0..3] of Double;
  h, TEnd, y, t, A0a, A1a, A2a, T2a, T3a: Double;
  Settled, Diverged: Boolean;

  function PhaseOf(TT1: Double): Double;
  var
    TT3, TT2: Double;
  begin
    TT3 := I.T31 * TT1;
    TT2 := 1 / (Sqr(wc) * (TT1 + TT3));
    Result := ArcTan(wc * TT2) - ArcTan(wc * TT1) - ArcTan(wc * TT3);
  end;

  function C3Of(CC1: Double; out CC2, TT3n: Double): Double;
  begin
    TT3n := R.A2 / (CC1 * R.T2);
    if Abs(R.T2 - TT3n) < 1e-30 then begin CC2 := NaN; Exit(-1); end;
    Result := (R.A1 - CC1 * R.T2 - TT3n * R.A0) / (R.T2 - TT3n);
    CC2 := R.A0 - CC1 - Result;
  end;

  procedure DerivSS(const XX: array of Double; var D: array of Double);
  var
    p, q: Integer;
  begin
    for p := 0 to S.N - 1 do
    begin
      D[p] := S.B[p];
      for q := 0 to S.N - 1 do D[p] := D[p] + S.A[p, q] * XX[q];
    end;
  end;

begin
  R := Default(TPLLResult);
  R.OK := False;
  if not (Fin(I.ICP) and Fin(I.KVCO) and Fin(I.FPFD) and Fin(I.FVCO) and Fin(I.Fc) and
    Fin(I.PM) and Fin(I.T31) and Fin(I.ILeak) and Fin(I.DeltaF) and Fin(I.FTol)) then
  begin
    R.Msg := 'Ugyldigt tal i indtastningen.';
    Exit(R);
  end;
  if (I.Order < 2) or (I.Order > 3) or (I.ICP <= 0) or (I.KVCO <= 0) or (I.FPFD <= 0) or
    (I.FVCO < I.FPFD) or (I.Fc <= 0) or (I.PM <= 0) or (I.PM >= 89) or (I.ILeak < 0) or
    (I.DeltaF <= 0) or (I.FTol <= 0) then
  begin
    R.Msg := 'Kræver I_CP, K_VCO, f_PFD, f_c, Δf og tolerance > 0, f_VCO ≥ f_PFD, ' +
      '0° < φ_m < 89° og I_læk ≥ 0.';
    Exit(R);
  end;
  if I.Fc > I.FPFD / 5 then
  begin
    R.Msg := 'Sløjfebåndbredden skal være højst f_PFD/5 (tommelfingerregel f_PFD/10). ' +
      'Den lineære model gælder ikke ellers.';
    Exit(R);
  end;
  if (I.Order = 3) and ((I.T31 <= 0) or (I.T31 >= 1)) then
  begin
    R.Msg := 'T31 = T3/T1 skal ligge mellem 0 og 1 (typisk 0,1-0,5).';
    Exit(R);
  end;
  R.N := I.FVCO / I.FPFD;
  R.Frac := R.N - Floor(R.N);
  if R.Frac > 1 - 1e-9 then R.Frac := 0;
  wc := 2 * Pi * I.Fc;
  phi := I.PM * Pi / 180;
  { K_φ·K_VCO = (I_CP/2π [A/rad])·(2π·K_VCO [rad/s/V]) = I_CP·K_VCO [Hz/V] }
  Kv := I.KVCO;
  K0 := I.ICP * Kv / (R.N * Sqr(wc));
  if I.Order = 2 then
  begin
    R.T1 := (1 / Cos(phi) - Tan(phi)) / wc;
    R.T3 := 0;
    R.T2 := 1 / (Sqr(wc) * R.T1);
    R.A0 := K0 * Sqrt((1 + Sqr(wc * R.T2)) / (1 + Sqr(wc * R.T1)));
    R.A1 := R.A0 * R.T1;
    R.A2 := 0;
    R.C1I := R.A0 * R.T1 / R.T2;
    R.C2I := R.A0 - R.C1I;
    R.R2I := R.T2 / R.C2I;
    R.C3I := 0;
    R.R3I := 0;
  end
  else
  begin
    lo := 1e-6 / wc;
    hi := (1 / Cos(phi) - Tan(phi)) / wc;
    if PhaseOf(lo) < phi then
    begin
      R.Msg := 'Fasemarginen kan ikke nås med denne T31.';
      Exit(R);
    end;
    for k := 1 to 200 do
    begin
      m := Sqrt(lo * hi);
      if PhaseOf(m) > phi then lo := m else hi := m;
    end;
    T1 := Sqrt(lo * hi);
    T3 := I.T31 * T1;
    T2 := 1 / (Sqr(wc) * (T1 + T3));
    R.T1 := T1; R.T2 := T2; R.T3 := T3;
    R.A0 := K0 * Sqrt((1 + Sqr(wc * T2)) / ((1 + Sqr(wc * T1)) * (1 + Sqr(wc * T3))));
    R.A1 := R.A0 * (T1 + T3);
    R.A2 := R.A0 * T1 * T3;
    { søg det C1, der giver største positive C3 med C2 > 0 }
    BestC1 := NaN;
    BestC3 := -1;
    NPts := 4000;
    for k := 1 to NPts - 1 do
    begin
      C1 := R.A0 * k / NPts;
      C3 := C3Of(C1, C2, T3n);
      if (C3 > BestC3) and (C2 > 0) and (T3n > 0) and (C3 > 0) then
      begin
        BestC3 := C3;
        BestC1 := C1;
      end;
    end;
    if IsNan(BestC1) then
    begin
      R.Msg := 'Intet 3.-ordens filter med positive komponenter for disse krav. Sænk T31.';
      Exit(R);
    end;
    { finjustering (gyldent snit) omkring maksimum }
    a := Max(BestC1 - R.A0 / NPts, R.A0 * 1e-9);
    b := BestC1 + R.A0 / NPts;
    for k := 1 to 80 do
    begin
      m := a + (b - a) * 0.381966;
      f := b - (b - a) * 0.381966;
      if C3Of(m, Dummy, Dum2) > C3Of(f, Dummy, Dum2) then b := f else a := m;
    end;
    C1 := (a + b) / 2;
    C3 := C3Of(C1, C2, T3n);
    if not ((C3 > 0) and (C2 > 0) and (T3n > 0)) then
    begin
      C1 := BestC1;
      C3 := C3Of(C1, C2, T3n);
    end;
    R.C1I := C1;
    R.C2I := C2;
    R.C3I := C3;
    R.R2I := T2 / C2;
    R.R3I := T3n / C3;
  end;
  R.C1 := ENearest(R.C1I, I.CSeries);
  R.C2 := ENearest(R.C2I, I.CSeries);
  R.R2 := ENearest(R.R2I, I.RSeries);
  if I.Order = 3 then
  begin
    R.C3 := ENearest(R.C3I, I.CSeries);
    R.R3 := ENearest(R.R3I, I.RSeries);
  end;
  if not ((R.C1 > 0) and (R.C2 > 0) and (R.R2 > 0) and ((I.Order = 2) or
    ((R.C3 > 0) and (R.R3 > 0)))) then
  begin
    R.Msg := 'Komponenterne er uden for E-seriens område.';
    Exit(R);
  end;
  { ---- frekvensanalyse }
  NPts := BodePts;
  SetLength(W, NPts); SetLength(ML, NPts); SetLength(PL, NPts);
  SetLength(R.F, NPts); SetLength(R.MagL, NPts); SetLength(R.PhL, NPts);
  SetLength(R.MagT, NPts); SetLength(R.MagLI, NPts);
  for k := 0 to NPts - 1 do
  begin
    f := I.Fc * 1e-3 * Power(Min(I.FPFD * 2, I.Fc * 1e4) / (I.Fc * 1e-3), k / (NPts - 1));
    wv := 2 * Pi * f;
    R.F[k] := f;
    W[k] := wv;
    Zj := PLLZ(R.C1, R.C2, R.C3, R.R2, R.R3, wv);
    Lj := I.ICP * Kv * Zj / (R.N * cinit(0, wv));
    Tj := Lj / (1 + Lj);
    ML[k] := cmod(Lj);
    PL[k] := carg(Lj) * 180 / Pi;
    R.MagL[k] := 20 * Log10(Max(ML[k], 1e-300));
    R.MagT[k] := 20 * Log10(Max(cmod(Tj), 1e-300));
    Zj := PLLZ(R.C1I, R.C2I, R.C3I, R.R2I, R.R3I, wv);
    R.MagLI[k] := 20 * Log10(Max(cmod(I.ICP * Kv * Zj / (R.N * cinit(0, wv))), 1e-300));
  end;
  Unwrap(PL);
  { faser starter ved -180° (to integratorer) }
  while PL[0] > -90 do for k := 0 to NPts - 1 do PL[k] := PL[k] - 360;
  while PL[0] < -270 do for k := 0 to NPts - 1 do PL[k] := PL[k] + 360;
  for k := 0 to NPts - 1 do R.PhL[k] := PL[k];
  Margins(W, ML, PL, wv, R.PMAct, Dummy, Dum2);
  R.FcAct := wv / (2 * Pi);
  { ideel kontrol (designværdier) }
  Zj := PLLZ(R.C1I, R.C2I, R.C3I, R.R2I, R.R3I, wc);
  Lj := I.ICP * Kv * Zj / (R.N * cinit(0, wc));
  R.FcIdeal := I.Fc;
  R.PMIdeal := 180 + carg(Lj) * 180 / Pi;
  { spur ved f_PFD }
  wv := 2 * Pi * I.FPFD;
  Zj := PLLZ(R.C1, R.C2, R.C3, R.R2, R.R3, wv);
  R.ZPFD := cmod(Zj);
  Lj := I.ICP * Kv * Zj / (R.N * cinit(0, wv));
  R.LPFDdB := 20 * Log10(Max(cmod(Lj), 1e-300));
  if I.ILeak > 0 then
    R.SpurdBc := 20 * Log10(Max(I.KVCO * I.ILeak * R.ZPFD / I.FPFD, 1e-300))
  else
    R.SpurdBc := -Infinity;
  if R.Frac > 1e-9 then
  begin
    R.FFrac := Min(R.Frac, 1 - R.Frac) * I.FPFD;
    wv := 2 * Pi * R.FFrac;
    Lj := I.ICP * Kv * PLLZ(R.C1, R.C2, R.C3, R.R2, R.R3, wv) / (R.N * cinit(0, wv));
    R.FracGaindB := 20 * Log10(Max(cmod(Lj / (1 + Lj)), 1e-300));
  end
  else
  begin
    R.FFrac := NaN;
    R.FracGaindB := NaN;
  end;
  R.PeakingdB := -Infinity;
  R.F3dB := NaN;
  for k := 0 to NPts - 1 do
  begin
    R.PeakingdB := Max(R.PeakingdB, R.MagT[k]);
    if IsNan(R.F3dB) and (k > 0) and (R.MagT[k] < -3) and (R.MagT[k - 1] >= -3) then
      R.F3dB := R.F[k - 1] + (R.F[k] - R.F[k - 1]) * (R.MagT[k - 1] + 3) /
        (R.MagT[k - 1] - R.MagT[k]);
  end;
  { ---- frekvensspring: T(s) = K(1 + sT2)/(A2s⁴ + A1s³ + A0s² + K·T2·s + K) }
  T2a := R.R2 * R.C2;
  T3a := R.R3 * R.C3;
  A0a := R.C1 + R.C2 + R.C3;
  A1a := R.C1 * (T2a + T3a) + R.C2 * T3a + R.C3 * T2a;
  A2a := R.C1 * T2a * T3a;
  K0 := I.ICP * Kv / R.N;
  Num[0] := K0; Num[1] := K0 * T2a; Num[2] := 0; Num[3] := 0; Num[4] := 0;
  Den[0] := K0; Den[1] := K0 * T2a; Den[2] := A0a; Den[3] := A1a; Den[4] := A2a;
  if not TFToSS(Num, Den, S) then
  begin
    R.Msg := 'Intern fejl i tilstandsmodellen.';
    Exit(R);
  end;
  { tidsskridt fra den hurtigste pol (groft: 1/T3, 1/T1 og ω_c) }
  m := 1 / (2 * Pi * Max(R.FcAct, I.Fc));
  if T3a > 0 then m := Min(m, T3a);
  if R.C1 > 0 then m := Min(m, R.R2 * R.C1 * R.C2 / (R.C1 + R.C2));
  h := m / 20;
  TEnd := 30 / (2 * Pi * I.Fc);
  Steps := 0;
  for j := 0 to 3 do X[j] := 0;
  Settled := False;
  Diverged := False;
  try
  for k := 1 to 4 do
  begin
    if TEnd / h > 400000 then
    begin
      Steps := 400000;
      h := TEnd / Steps;
    end
    else
      Steps := Ceil(TEnd / h);
    Every := Max(1, Steps div 1000);
    SetLength(R.T, Steps div Every + 2);
    SetLength(R.Fout, Length(R.T));
    for j := 0 to 3 do X[j] := 0;
    t := 0;
    Out := 0;
    R.TLock := 0;
    R.OvershootHz := 0;
    for j := 0 to Steps do
    begin
      y := S.D;
      for NPts := 0 to S.N - 1 do y := y + S.C[NPts] * X[NPts];
      if (j mod Every = 0) and (Out < Length(R.T)) then
      begin
        R.T[Out] := t;
        R.Fout[Out] := I.DeltaF * y;
        Inc(Out);
      end;
      if Abs(I.DeltaF * (1 - y)) > I.FTol then R.TLock := t + h;
      R.OvershootHz := Max(R.OvershootHz, I.DeltaF * (y - 1));
      if j = Steps then Break;
      DerivSS(X, K1);
      for NPts := 0 to S.N - 1 do Xt[NPts] := X[NPts] + 0.5 * h * K1[NPts];
      DerivSS(Xt, K2);
      for NPts := 0 to S.N - 1 do Xt[NPts] := X[NPts] + 0.5 * h * K2[NPts];
      DerivSS(Xt, K3);
      for NPts := 0 to S.N - 1 do Xt[NPts] := X[NPts] + h * K3[NPts];
      DerivSS(Xt, K4);
      for NPts := 0 to S.N - 1 do
        X[NPts] := X[NPts] + h / 6 * (K1[NPts] + 2 * K2[NPts] + 2 * K3[NPts] + K4[NPts]);
      for NPts := 0 to S.N - 1 do
        if IsNan(X[NPts]) or (Abs(X[NPts]) > 1e100) then Diverged := True;
      if Diverged then Break;
      t := t + h;
    end;
    SetLength(R.T, Out);
    SetLength(R.Fout, Out);
    if Diverged then Break;
    if R.TLock < 0.7 * TEnd then
    begin
      Settled := True;
      Break;
    end;
    TEnd := TEnd * 4;
  end;
  except
    { numerisk overløb (ekstreme indtastninger): ingen låsetid }
    on EMathError do
    begin
      Diverged := True;
      Settled := False;
    end;
  end;
  if Diverged then
  begin
    R.T := nil;
    R.Fout := nil;
    R.OvershootHz := NaN;
  end;
  if not Settled then R.TLock := Infinity;
  R.OK := True;
  Result := R;
end;

{ ======================================================================== }
{                       Fælles worst-case (Etape 15)                        }
{ ======================================================================== }

procedure PIDAnalogCoefs(Kind: TPIDType; R1, R2, Rd, C1, C2: Double; out Num, Den: TPoly3;
  out Kp, Ki, Kd: Double);
var
  Xs, Ys, Tf: Double;
begin
  Num[0] := 0; Num[1] := 0; Num[2] := 0;
  Den[0] := 0; Den[1] := 0; Den[2] := 0;
  case Kind of
    ptP:
      begin
        Num[0] := R2 / R1;
        Den[0] := 1;
        Kp := R2 / R1; Ki := 0; Kd := 0;
      end;
    ptPI:
      begin
        Num[0] := 1; Num[1] := R2 * C2;
        Den[1] := R1 * C2;
        Kp := R2 / R1; Ki := 1 / (R1 * C2); Kd := 0;
      end;
  else
    begin
      Xs := (R1 + Rd) * C1;
      Ys := R2 * C2;
      Num[0] := 1; Num[1] := Xs + Ys; Num[2] := Xs * Ys;
      Den[1] := R1 * C2; Den[2] := R1 * C2 * Rd * C1;
      Tf := Rd * C1;
      Ki := 1 / (R1 * C2);
      Kp := (Xs + Ys) / (R1 * C2) - Ki * Tf;
      Kd := Xs * Ys / (R1 * C2) - Kp * Tf;
    end;
  end;
end;

procedure PIDWorstCase(const I: TPIDInput; const R: TPIDResult; const S: TWCSettings;
  out Vars: TWCVarArray; out WKp, WKi, WKd, WPM: TWCResult);
var
  W: TDoubleDynArray;
  k: Integer;

  { X = (R1, R2, Rd, C1, C2) }
  function Eval(const X: TDoubleDynArray; Which: Integer): Double;
  var
    Num, Den: TPoly3;
    Kp, Ki, Kd, Wc, PM, W180, GM: Double;
    ML, PL: TDoubleDynArray;
    q: Integer;
    Lj: Complex;
  begin
    PIDAnalogCoefs(I.Kind, X[0], X[1], X[2], X[3], X[4], Num, Den, Kp, Ki, Kd);
    case Which of
      0: Exit(Kp);
      1: Exit(Ki);
      2: Exit(Kd);
    end;
    SetLength(ML, Length(W));
    SetLength(PL, Length(W));
    for q := 0 to High(W) do
    begin
      Lj := PolyEvalC(Num, cinit(0, W[q])) / PolyEvalC(Den, cinit(0, W[q])) * PlantResp(I, W[q]);
      ML[q] := cmod(Lj);
      PL[q] := carg(Lj) * 180 / Pi;
    end;
    Unwrap(PL);
    Margins(W, ML, PL, Wc, PM, W180, GM);
    Result := PM;
  end;

  function FKp(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := Eval(X, 0);
  end;

  function FKi(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := Eval(X, 1);
  end;

  function FKd(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := Eval(X, 2);
  end;

  function FPM(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := Eval(X, 3);
  end;

  function V(const N: string; Val: Double; IsC: Boolean): TWCVar;
  begin
    if IsNan(Val) or (Val <= 0) then Exit(WCVar(N, 1, 0, 0));
    if IsC then Result := WCCap(N, Val, S) else Result := WCRes(N, Val, S);
  end;

begin
  Vars := nil;
  WKp := Default(TWCResult);
  WKi := Default(TWCResult);
  WKd := Default(TWCResult);
  WPM := Default(TWCResult);
  if not (R.OK and R.AnalogOK) then Exit;
  WCAdd(Vars, V('R1', R.R1, False));
  WCAdd(Vars, V('R2', R.R2, False));
  WCAdd(Vars, V('R_d', R.Rd, False));
  WCAdd(Vars, V('C1', R.C1, True));
  WCAdd(Vars, V('C2', R.C2, True));
  SetLength(W, Length(R.F));
  for k := 0 to High(W) do W[k] := 2 * Pi * R.F[k];
  WKp := WCAnalyze(Vars, S, @FKp);
  if I.Kind <> ptP then WKi := WCAnalyze(Vars, S, @FKi);
  if I.Kind = ptPID then WKd := WCAnalyze(Vars, S, @FKd);
  if (Length(W) > 1) and not IsNan(R.PMA) then WPM := WCAnalyze(Vars, S, @FPM);
end;

procedure PLLWorstCase(const I: TPLLInput; const R: TPLLResult; const S: TWCSettings;
  out Vars: TWCVarArray; out WFc, WPM: TWCResult);
var
  W: TDoubleDynArray;
  k: Integer;

  { X = (C1, C2, R2 [, C3, R3]) }
  function Eval(const X: TDoubleDynArray; Which: Integer): Double;
  var
    ML, PL: TDoubleDynArray;
    q: Integer;
    Lj: Complex;
    C3, R3, Wc, PM, W180, GM: Double;
  begin
    if I.Order = 3 then
    begin
      C3 := X[3];
      R3 := X[4];
    end
    else
    begin
      C3 := R.C3;
      R3 := R.R3;
    end;
    SetLength(ML, Length(W));
    SetLength(PL, Length(W));
    for q := 0 to High(W) do
    begin
      Lj := I.ICP * I.KVCO * PLLZ(X[0], X[1], C3, X[2], R3, W[q]) / (R.N * cinit(0, W[q]));
      ML[q] := cmod(Lj);
      PL[q] := carg(Lj) * 180 / Pi;
    end;
    Unwrap(PL);
    while PL[0] > -90 do for q := 0 to High(PL) do PL[q] := PL[q] - 360;
    while PL[0] < -270 do for q := 0 to High(PL) do PL[q] := PL[q] + 360;
    Margins(W, ML, PL, Wc, PM, W180, GM);
    if Which = 0 then Result := Wc / (2 * Pi) else Result := PM;
  end;

  function FFc(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := Eval(X, 0);
  end;

  function FPM(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := Eval(X, 1);
  end;

begin
  Vars := nil;
  WFc := Default(TWCResult);
  WPM := Default(TWCResult);
  if not R.OK or (Length(R.F) < 2) then Exit;
  WCAdd(Vars, WCCap('C1', R.C1, S));
  WCAdd(Vars, WCCap('C2', R.C2, S));
  WCAdd(Vars, WCRes('R2', R.R2, S));
  if I.Order = 3 then
  begin
    WCAdd(Vars, WCCap('C3', R.C3, S));
    WCAdd(Vars, WCRes('R3', R.R3, S));
  end;
  SetLength(W, Length(R.F));
  for k := 0 to High(W) do W[k] := 2 * Pi * R.F[k];
  WFc := WCAnalyze(Vars, S, @FFc);
  WPM := WCAnalyze(Vars, S, @FPM);
end;

end.
