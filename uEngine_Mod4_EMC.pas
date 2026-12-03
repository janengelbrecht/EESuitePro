{ ============================================================================
  EE-Suite Pro  -  uEngine_Mod4_EMC.pas
  Modul 4 motor: EMC og EMI (frekvensdomæne).

  Knæfrekvens og kritisk længde
  -----------------------------
      f_knee = 0.5 / t_r          (Johnson & Graham)
      f_3dB  = 0.35 / t_r
      t_pd   = sqrt(eps_eff) / c
      L_crit = t_r / (2 t_pd)     (linjen skal termineres når 2 TD > t_r)
      L_crit,kons = t_r / (6 t_pd)
  Trapez-spektrum (amplitude A, periode T, duty D, t_r = t_f):
      c_n = 2 A D |sinc(n pi D)| |sinc(n pi t_r / T)|,  sinc(x) = sin(x)/x
      knæk:  f1 = 1/(pi D T),  f2 = 1/(pi t_r)

  Udstrålet emission (Ott, "Electromagnetic Compatibility Engineering")
  -------------------------------------------------------------------
  Differential mode, lille strømsløjfe, med refleksion fra jordplan:
      E_DM = 263e-16 f^2 A I / r      [V/m; f Hz, A m^2, I A, r m]
  Common mode, kabel som monopol (L_eff = min(L, lambda/4)):
      E_CM = 1.257e-6 f L_eff I_cm / r
  CM-strømmen drives af spændingsfaldet over jordinduktansen:
      V_cm = 2 pi f L_gnd I_n,   I_cm = V_cm / Z_ant
  Grænseværdier (kvasi-peak 30-1000 MHz, middelværdi > 1 GHz):
      CISPR 32 klasse B @ 10 m: 30 / 37 dBuV/m, 1-3 / 3-6 GHz @ 3 m: 50 / 54
      CISPR 32 klasse A @ 10 m: 40 / 47 dBuV/m, 1-3 / 3-6 GHz @ 3 m: 56 / 60
      FCC 15.109 klasse B @ 3 m: 40 / 43.5 / 46 / 54 dBuV/m
      FCC 15.109 klasse A @ 10 m: 39.1 / 43.5 / 46.4 / 49.5 dBuV/m
      Afstandsomregning: L(d2) = L(d1) + 20 log10(d1/d2)

  Crosstalk (koblede linjer, begge ender termineret)
  --------------------------------------------------
  Fra Z0e, Z0o, eps_e, eps_o (Modul 2's koblede-linje-motor):
      L11, Lm = (Z0e sqrt(eps_e) +/- Z0o sqrt(eps_o)) / 2c
      C11, Cm = (sqrt(eps_o)/Z0o +/- sqrt(eps_e)/Z0e) / 2c
      K_b = 1/4 (Lm/L11 + Cm/C11)
      NEXT = K_b V_a              (2 TD >= t_r, mættet)
      NEXT = K_b V_a 2 TD / t_r   (2 TD < t_r)
      FEXT = 1/2 (Cm/C11 - Lm/L11) TD V_a / t_r
  3W-reglen: center-center >= 3 W  (dvs. gap >= 2 W).
  20H-reglen: kraftplanet trækkes 20 H tilbage fra jordplanets kant.

  Skærmning (eksakt plan-plade-transmission)
  -----------------------------------------
      T = 4 Zw Zm / (Zw + Zm)^2 * e^(-gamma t) / (1 - Gamma^2 e^(-2 gamma t))
      Gamma = (Zm - Zw)/(Zm + Zw),  gamma = sqrt(j w mu (sigma + j w eps))
      Zm = sqrt(j w mu / (sigma + j w eps))
      Zw = eta0 (fjernfelt, r > lambda/2pi)
           eta0 lambda/(2 pi r)  (E-kilde),  eta0 2 pi r/lambda  (H-kilde)
      SE = -20 log|T| = A + R + B
  Åbninger:  SE_a = 20 log(lambda / 2L) - 10 log(n) + 27.3 d / L
  Samlet: SE = -20 log(10^(-SE_m/20) + 10^(-SE_a/20))
  lambda/20-regel: maks. åbning og via-afstand c / (20 f sqrt(eps_r))

  Ferritperle og common-mode drossel
  ----------------------------------
  Perle: Z = R_dc + (j w L || R || 1/(j w C)) med DC-forspænding
      k(I) = 1 / (1 + (I/I_50)^2),  L(I) = k L0,  R(I) = k R0
  Indsættelsestab med shunt-C (ESR, ESL) mod R_s / R_L.
  CM-drossel: L = A_L N^2,  Z_cm = j w L || R_p || 1/(j w C_w)
      IL = 20 log|1 + Z_cm / (Z_s + Z_l)|
      B_cm = L_cm I_cm / (N A_e),  B_dm = L_lk I_dm / (N A_e)
  ============================================================================ }
unit uEngine_Mod4_EMC;

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}

interface

uses
  SysUtils, Math, Types, uComplex, uEngine_Mod2_PCBSI, uCore_WorstCase;

type
  { ---------- knæfrekvens / spektrum ---------- }
  TKneeInput = record
    Tr: Double;          { s }
    EpsEff: Double;
    TraceLen: Double;    { m }
    Freq: Double;        { Hz, klokfrekvens }
    Duty: Double;        { 0..1 }
    Amp: Double;         { V eller A }
  end;

  TKneeResult = record
    OK: Boolean;
    Msg: string;
    FKnee, F3dB, Tpd, LCrit, LCritCons, TD: Double;
    IsLong: Boolean;
    F1, F2: Double;
    F, Env: TDoubleDynArray;            { dB re. 1 (V eller A) }
    HF, HAmp: TDoubleDynArray;          { harmoniske, dB }
  end;

  { ---------- udstråling ---------- }
  TEmiStd = (esCISPR32, esFCC15);
  TEmiClass = (ecA, ecB);

  TRadInput = record
    IPk: Double;         { A, trapezstrømmens amplitude }
    Freq: Double;        { Hz }
    Duty: Double;
    Tr: Double;          { s }
    LoopArea: Double;    { m^2 }
    CableLen: Double;    { m }
    LGnd: Double;        { H, jordinduktans der driver CM }
    ZAnt: Double;        { ohm, kablets antenneimpedans }
    Dist: Double;        { m, målestand }
    Std: TEmiStd;
    Cls: TEmiClass;
    FMin, FMax: Double;
  end;

  TRadResult = record
    OK: Boolean;
    Msg: string;
    NHarm: Integer;
    HF, EDM, ECM, ETot: TDoubleDynArray;  { harmoniske; dBuV/m }
    LimF, LimV: TDoubleDynArray;          { trappekurve }
    EnvF, EnvDM, EnvCM, ICmMax: TDoubleDynArray; { indhylning; ICmMax i dBuA }
    WorstMargin: Double;                  { dB (limit - E), negativ = fejl }
    WorstF: Double;
    WorstIsCM: Boolean;
  end;

  { ---------- crosstalk ---------- }
  TXtalkInput = record
    Geom: TLineGeom;     { koblet struktur (edge microstrip/stripline) }
    Len: Double;         { m, koblet længde }
    Va: Double;          { V, aggressor-sving }
    Tr: Double;          { s }
    PlaneH: Double;      { m, afstand kraft-jordplan (20H) }
  end;

  TXtalkResult = record
    OK: Boolean;
    Msg: string;
    Z0e, Z0o, EffE, EffO: Double;
    L11, Lm, C11, Cm: Double;
    Kb, Kf: Double;      { Kf i s/m: 1/2 (Cm/C - Lm/L) sqrt(eps)/c }
    TD: Double;
    Saturated: Boolean;
    LSat: Double;        { m, længde hvor NEXT mættes }
    VNext, VFext: Double;
    NextDB, FextDB: Double;
    Rule3W, Rule3WOK: Boolean;
    GapFor3W: Double;
    Pullback20H: Double;
    SweepS, SweepNext, SweepFext: TDoubleDynArray;  { gap/W, mV }
  end;

  { ---------- skærmning ---------- }
  TShieldMat = (smCopper, smAluminium, smSteel, smStainless, smMuMetal, smCustom);
  TFieldType = (ftFar, ftElectric, ftMagnetic);

  TShieldInput = record
    Mat: TShieldMat;
    SigmaR, MuR: Double; { kun custom: rel. til Cu }
    Thick: Double;       { m }
    Field: TFieldType;
    Dist: Double;        { m, kildeafstand (nærfelt) }
    SlotLen: Double;     { m, største åbning; 0 = ingen }
    NHoles: Integer;
    SlotDepth: Double;   { m, materialetykkelse / skorsten }
    FMax: Double;        { Hz, højeste relevante frekvens }
    EpsR: Double;        { for via-stitching }
    TargetSE: Double;    { dB }
    FMin, FMaxSweep: Double;
  end;

  TShieldResult = record
    OK: Boolean;
    Msg: string;
    Sigma, Mu: Double;
    Skin: Double;        { m @ FMax }
    SEAtFMax, AAtFMax, RAtFMax, BAtFMax, SlotAtFMax, TotAtFMax: Double;
    Lambda20, ViaPitch, SlotForTarget: Double;
    F, SE, A, R, B, SlotSE, Total: TDoubleDynArray;
  end;

  { ---------- ferrit / drossel ---------- }
  TBeadInput = record
    Z100: Double;        { ohm @ 100 MHz }
    ZMax: Double;        { ohm, top }
    FPeak: Double;       { Hz }
    Rdc: Double;
    I50: Double;         { A, strøm hvor L halveres }
    IDC: Double;         { A, driftsstrøm }
    IRated: Double;
    CShunt, CESR, CESL: Double;
    Rs, RL: Double;
    FMin, FMax: Double;
  end;

  TBeadResult = record
    OK: Boolean;
    Msg: string;
    L0, R0, C0: Double;
    KBias: Double;
    Z100Bias: Double;
    FRes, QRes, PeakGainDB: Double;   { LC-resonans med shunt-C }
    PLoss: Double;                    { W i R_dc }
    F, Z0, ZBias, IL0, ILBias: TDoubleDynArray;
  end;

  TChokeInput = record
    AL: Double;          { H/N^2 }
    N: Integer;
    LLeakFrac: Double;   { lækinduktans som andel af L }
    Cw: Double;          { F, viklingskapacitans }
    Rp: Double;          { ohm, kernetab (parallel) }
    Ae: Double;          { m^2 }
    Bsat: Double;        { T }
    ICM, IDM: Double;    { A peak }
    Zs, Zl: Double;      { ohm, CM-kilde/last }
    FMin, FMax: Double;
  end;

  TChokeResult = record
    OK: Boolean;
    Msg: string;
    L, LLeak, SRF: Double;
    BCM, BDM, BTot, Margin: Double;
    Saturates: Boolean;
    F, ZCM, IL: TDoubleDynArray;
  end;

const
  EmiStdNames: array[TEmiStd] of string = ('CISPR 32 / EN 55032', 'FCC Part 15 (15.109)');
  EmiClassNames: array[TEmiClass] of string = ('Klasse A', 'Klasse B');
  ShieldMatNames: array[TShieldMat] of string =
    ('Kobber', 'Aluminium', 'Stål (blødt)', 'Rustfrit stål 304', 'Mu-metal',
     'Brugerdefineret');
  FieldTypeNames: array[TFieldType] of string =
    ('Fjernfelt (plan bølge)', 'Nærfelt, E-kilde (høj impedans)',
     'Nærfelt, H-kilde (lav impedans)');

function Sinc(X: Double): Double;
function TrapezoidHarmonic(Amp, Duty, TrOverT: Double; N: Integer): Double;
function DefaultKnee: TKneeInput;
function AnalyzeKnee(const I: TKneeInput): TKneeResult;

function LimitAt(Std: TEmiStd; Cls: TEmiClass; F, Dist: Double): Double;  { dBuV/m }
function LimitRefDist(Std: TEmiStd; Cls: TEmiClass; F: Double): Double;
function EDiffMode(F, Area, I, R: Double): Double;   { V/m }
function ECommonMode(F, L, I, R: Double): Double;    { V/m }
function DefaultRad: TRadInput;
function AnalyzeRadiation(const I: TRadInput): TRadResult;

function DefaultXtalk: TXtalkInput;
function AnalyzeXtalk(const I: TXtalkInput): TXtalkResult;

procedure ShieldMatProps(M: TShieldMat; out SigmaR, MuR: Double);
function SlabSE(F, Sigma, MuR, T, Zw: Double; out A, R, B: Double): Double;
function WaveImpedance(Field: TFieldType; F, Dist: Double): Double;
function ApertureSE(F, L: Double; N: Integer; Depth: Double): Double;
function DefaultShield: TShieldInput;
function AnalyzeShield(const I: TShieldInput): TShieldResult;

function BeadZ(F, L, R, C, Rdc: Double): Complex;
function DefaultBead: TBeadInput;
function AnalyzeBead(const I: TBeadInput): TBeadResult;
function DefaultChoke: TChokeInput;
function AnalyzeChoke(const I: TChokeInput): TChokeResult;
{ fælles worst-case (Etape 15). Perle: shunt-C (C-tolerance) og perlens impedans (Z_100 og
  Z_max skaleret med L-tolerancen) -> LC-resonans og største forstærkning.
  Drossel: A_L (L-tolerance) og C_w (C-tolerance) -> L, SRF og mætningsmargin. }
procedure BeadWorstCase(const I: TBeadInput; const S: TWCSettings; out Vars: TWCVarArray;
  out WF, WPk: TWCResult);
procedure ChokeWorstCase(const I: TChokeInput; const S: TWCSettings; out Vars: TWCVarArray;
  out WL, WSRF, WMargin: TWCResult);

function LogSpace(A, B: Double; N: Integer): TDoubleDynArray;
function DBuV(EVperM: Double): Double;

implementation

function LogSpace(A, B: Double; N: Integer): TDoubleDynArray;
var
  k: Integer;
  la, lb: Double;
begin
  Result := nil;
  SetLength(Result, N);
  if N < 1 then Exit;
  la := Log10(A);
  lb := Log10(B);
  for k := 0 to N - 1 do
    if N = 1 then Result[k] := A
    else Result[k] := Power(10, la + (lb - la) * k / (N - 1));
end;

function DBuV(EVperM: Double): Double;
begin
  if EVperM > 0 then Result := 20 * Log10(EVperM * 1e6)
  else Result := NaN;
end;

function Sinc(X: Double): Double;
begin
  if Abs(X) < 1e-12 then Result := 1 else Result := Sin(X) / X;
end;

function TrapezoidHarmonic(Amp, Duty, TrOverT: Double; N: Integer): Double;
begin
  Result := 2 * Amp * Duty * Abs(Sinc(N * Pi * Duty)) * Abs(Sinc(N * Pi * TrOverT));
  { numerisk nul (fx lige harmoniske ved D = 0.5) }
  if Result < 1e-12 * Abs(Amp) then Result := 0;
end;

{ ------------------------------------------------------------ knæfrekvens }

function DefaultKnee: TKneeInput;
begin
  Result.Tr := 1e-9;
  Result.EpsEff := 3.3;
  Result.TraceLen := 0.1;
  Result.Freq := 25e6;
  Result.Duty := 0.5;
  Result.Amp := 3.3;
end;

function EnvelopeDB(Amp, Duty, Tr, Freq, F: Double): Double;
var
  F1, F2, V: Double;
begin
  { øvre indhylning af trapez-spektret (asymptotisk, Paul) }
  F1 := 1 / (Pi * Duty / Freq);
  F2 := 1 / (Pi * Tr);
  V := 2 * Amp * Duty;
  if F > F1 then V := V * F1 / F;
  if F > F2 then V := V * F2 / F;
  Result := 20 * Log10(V);
end;

function AnalyzeKnee(const I: TKneeInput): TKneeResult;
const
  NP = 300;
var
  k, NH: Integer;
  T, FTop: Double;
begin
  Result := Default(TKneeResult);
  if not ((I.Tr > 0) and (I.EpsEff >= 1) and (I.TraceLen >= 0) and (I.Freq > 0) and
    (I.Duty > 0) and (I.Duty < 1) and (I.Amp > 0)) then
  begin
    Result.Msg := 'Ugyldige inddata (t_r > 0, eps_eff >= 1, 0 < D < 1)';
    Exit;
  end;
  T := 1 / I.Freq;
  if 2 * I.Tr > T * Min(I.Duty, 1 - I.Duty) * 2 then
  begin
    Result.Msg := 'Stigetiden er for lang til pulsbredden (t_r > D T)';
    Exit;
  end;
  Result.FKnee := 0.5 / I.Tr;
  Result.F3dB := 0.35 / I.Tr;
  Result.Tpd := Sqrt(I.EpsEff) / C0;
  Result.LCrit := I.Tr / (2 * Result.Tpd);
  Result.LCritCons := I.Tr / (6 * Result.Tpd);
  Result.TD := I.TraceLen * Result.Tpd;
  Result.IsLong := I.TraceLen > Result.LCrit;
  Result.F1 := I.Freq / (Pi * I.Duty);
  Result.F2 := 1 / (Pi * I.Tr);
  FTop := Max(10 * Result.FKnee, 20 * I.Freq);
  Result.F := LogSpace(I.Freq, FTop, NP);
  SetLength(Result.Env, NP);
  for k := 0 to NP - 1 do
    Result.Env[k] := EnvelopeDB(I.Amp, I.Duty, I.Tr, I.Freq, Result.F[k]);
  NH := Min(2000, Floor(FTop / I.Freq));
  SetLength(Result.HF, NH);
  SetLength(Result.HAmp, NH);
  for k := 1 to NH do
  begin
    Result.HF[k - 1] := k * I.Freq;
    Result.HAmp[k - 1] := TrapezoidHarmonic(I.Amp, I.Duty, I.Tr * I.Freq, k);
    if Result.HAmp[k - 1] > 0 then
      Result.HAmp[k - 1] := 20 * Log10(Result.HAmp[k - 1])
    else
      Result.HAmp[k - 1] := NaN;
  end;
  Result.OK := True;
end;

{ ------------------------------------------------------------ grænser }

function LimitRefDist(Std: TEmiStd; Cls: TEmiClass; F: Double): Double;
begin
  if Std = esCISPR32 then
  begin
    if F <= 1e9 then Result := 10 else Result := 3;
  end
  else
  begin
    if Cls = ecB then Result := 3 else Result := 10;
  end;
end;

function LimitRaw(Std: TEmiStd; Cls: TEmiClass; F: Double): Double;
begin
  Result := NaN;
  if (F < 30e6) or (F > 6e9) then Exit;
  if Std = esCISPR32 then
  begin
    if Cls = ecB then
    begin
      if F <= 230e6 then Result := 30
      else if F <= 1e9 then Result := 37
      else if F <= 3e9 then Result := 50
      else Result := 54;
    end
    else
    begin
      if F <= 230e6 then Result := 40
      else if F <= 1e9 then Result := 47
      else if F <= 3e9 then Result := 56
      else Result := 60;
    end;
  end
  else
  begin
    if Cls = ecB then
    begin
      if F <= 88e6 then Result := 40
      else if F <= 216e6 then Result := 43.5
      else if F <= 960e6 then Result := 46
      else Result := 54;
    end
    else
    begin
      if F <= 88e6 then Result := 39.1
      else if F <= 216e6 then Result := 43.5
      else if F <= 960e6 then Result := 46.4
      else Result := 49.5;
    end;
  end;
end;

function LimitAt(Std: TEmiStd; Cls: TEmiClass; F, Dist: Double): Double;
begin
  Result := LimitRaw(Std, Cls, F);
  if not IsNan(Result) and (Dist > 0) then
    Result := Result + 20 * Log10(LimitRefDist(Std, Cls, F) / Dist);
end;

function EDiffMode(F, Area, I, R: Double): Double;
begin
  Result := 263e-16 * F * F * Area * I / R;
end;

function ECommonMode(F, L, I, R: Double): Double;
var
  Leff: Double;
begin
  Leff := Min(L, C0 / F / 4);
  Result := 1.257e-6 * F * Leff * I / R;
end;

function DefaultRad: TRadInput;
begin
  Result.IPk := 0.02;
  Result.Freq := 25e6;
  Result.Duty := 0.5;
  Result.Tr := 2e-9;
  Result.LoopArea := 2e-4;    { 2 cm^2 }
  Result.CableLen := 1.0;
  Result.LGnd := 1e-9;
  Result.ZAnt := 150;
  Result.Dist := 3;
  Result.Std := esCISPR32;
  Result.Cls := ecB;
  Result.FMin := 30e6;
  Result.FMax := 6e9;
end;

function AnalyzeRadiation(const I: TRadInput): TRadResult;
const
  NE = 400;
  MaxHarm = 20000;
var
  k, n0, n1, n, idx: Integer;
  F, In_, Icm, Ed, Ec, Lim, M, Bands: Double;
  Edges: array of Double;
begin
  Result := Default(TRadResult);
  Result.WorstMargin := Infinity;
  Result.WorstF := NaN;
  if not ((I.IPk > 0) and (I.Freq > 0) and (I.Duty > 0) and (I.Duty < 1) and
    (I.Tr > 0) and (I.LoopArea >= 0) and (I.CableLen >= 0) and (I.LGnd >= 0) and
    (I.ZAnt > 0) and (I.Dist > 0) and (I.FMin > 0) and (I.FMax > I.FMin)) then
  begin
    Result.Msg := 'Ugyldige inddata';
    Exit;
  end;
  if I.Tr * I.Freq > Min(I.Duty, 1 - I.Duty) then
  begin
    Result.Msg := 'Stigetiden er for lang til pulsbredden';
    Exit;
  end;
  { grænsekurve som trappe }
  if I.Std = esCISPR32 then
    Edges := [30e6, 230e6, 1e9, 3e9, 6e9]
  else
    Edges := [30e6, 88e6, 216e6, 960e6, 6e9];
  SetLength(Result.LimF, 2 * (Length(Edges) - 1));
  SetLength(Result.LimV, 2 * (Length(Edges) - 1));
  for k := 0 to High(Edges) - 1 do
  begin
    Result.LimF[2 * k] := Edges[k];
    Result.LimF[2 * k + 1] := Edges[k + 1];
    Bands := Sqrt(Edges[k] * Edges[k + 1]);
    Result.LimV[2 * k] := LimitAt(I.Std, I.Cls, Bands, I.Dist);
    Result.LimV[2 * k + 1] := Result.LimV[2 * k];
  end;
  { indhylning }
  Result.EnvF := LogSpace(I.FMin, I.FMax, NE);
  SetLength(Result.EnvDM, NE);
  SetLength(Result.EnvCM, NE);
  SetLength(Result.ICmMax, NE);
  for k := 0 to NE - 1 do
  begin
    F := Result.EnvF[k];
    In_ := Power(10, EnvelopeDB(I.IPk, I.Duty, I.Tr, I.Freq, F) / 20);
    Result.EnvDM[k] := DBuV(EDiffMode(F, I.LoopArea, In_, I.Dist));
    Icm := 2 * Pi * F * I.LGnd * In_ / I.ZAnt;
    Result.EnvCM[k] := DBuV(ECommonMode(F, I.CableLen, Icm, I.Dist));
    Lim := LimitAt(I.Std, I.Cls, F, I.Dist);
    if (I.CableLen > 0) and not IsNan(Lim) then
      Result.ICmMax[k] := 20 * Log10(Power(10, Lim / 20) * 1e-6 * I.Dist /
        (1.257e-6 * F * Min(I.CableLen, C0 / F / 4)) * 1e6)
    else
      Result.ICmMax[k] := NaN;
  end;
  { harmoniske }
  n0 := Max(1, Ceil(I.FMin / I.Freq - 1e-9));
  n1 := Floor(I.FMax / I.Freq + 1e-9);
  if n1 < n0 then
  begin
    Result.NHarm := 0;
    Result.Msg := 'Ingen harmoniske i frekvensområdet';
    Result.OK := True;
    Exit;
  end;
  Result.NHarm := n1 - n0 + 1;
  if Result.NHarm > MaxHarm then
  begin
    { for mange - brug indhylningen til margin }
    for k := 0 to NE - 1 do
    begin
      Lim := LimitAt(I.Std, I.Cls, Result.EnvF[k], I.Dist);
      if IsNan(Lim) then Continue;
      Ed := Result.EnvDM[k];
      Ec := Result.EnvCM[k];
      M := Lim - 20 * Log10(Power(10, IfThen(IsNan(Ed), -999, Ed) / 20) +
        Power(10, IfThen(IsNan(Ec), -999, Ec) / 20));
      if M < Result.WorstMargin then
      begin
        Result.WorstMargin := M;
        Result.WorstF := Result.EnvF[k];
        Result.WorstIsCM := (not IsNan(Ec)) and (IsNan(Ed) or (Ec > Ed));
      end;
    end;
    Result.Msg := Format('%d harmoniske - margin beregnet fra indhylningen', [Result.NHarm]);
    Result.NHarm := 0;
    Result.OK := True;
    Exit;
  end;
  SetLength(Result.HF, Result.NHarm);
  SetLength(Result.EDM, Result.NHarm);
  SetLength(Result.ECM, Result.NHarm);
  SetLength(Result.ETot, Result.NHarm);
  idx := 0;
  for n := n0 to n1 do
  begin
    F := n * I.Freq;
    In_ := TrapezoidHarmonic(I.IPk, I.Duty, I.Tr * I.Freq, n);
    Ed := EDiffMode(F, I.LoopArea, In_, I.Dist);
    Icm := 2 * Pi * F * I.LGnd * In_ / I.ZAnt;
    Ec := ECommonMode(F, I.CableLen, Icm, I.Dist);
    Result.HF[idx] := F;
    Result.EDM[idx] := DBuV(Ed);
    Result.ECM[idx] := DBuV(Ec);
    Result.ETot[idx] := DBuV(Ed + Ec);
    Lim := LimitAt(I.Std, I.Cls, F, I.Dist);
    if not IsNan(Lim) and not IsNan(Result.ETot[idx]) then
    begin
      M := Lim - Result.ETot[idx];
      if M < Result.WorstMargin then
      begin
        Result.WorstMargin := M;
        Result.WorstF := F;
        Result.WorstIsCM := Ec > Ed;
      end;
    end;
    Inc(idx);
  end;
  if IsInfinite(Result.WorstMargin) then Result.WorstMargin := NaN;
  Result.OK := True;
end;

{ ------------------------------------------------------------ crosstalk }

function DefaultXtalk: TXtalkInput;
begin
  Result.Geom := DefaultLineGeom;
  Result.Geom.Structure := lsEdgeMicrostrip;
  Result.Geom.W := 0.2e-3;
  Result.Geom.S := 0.2e-3;
  Result.Geom.H := 0.12e-3;
  Result.Len := 0.1;
  Result.Va := 3.3;
  Result.Tr := 0.5e-9;
  Result.PlaneH := 0.1e-3;
end;

procedure XtalkCore(const G: TLineGeom; Len, Va, Tr: Double; out R: TXtalkResult);
var
  LR: TLineResult;
  se, so, EpsAvg: Double;
begin
  R := Default(TXtalkResult);
  LR := LineAnalyze(G);
  if not LR.OK then
  begin
    R.Msg := LR.Msg;
    if R.Msg = '' then R.Msg := 'Linjeanalysen fejlede';
    Exit;
  end;
  R.Z0e := LR.Z0e;
  R.Z0o := LR.Z0o;
  R.EffE := LR.EpsEffE;
  R.EffO := LR.EpsEffO;
  se := Sqrt(R.EffE);
  so := Sqrt(R.EffO);
  R.L11 := (R.Z0e * se + R.Z0o * so) / (2 * C0);
  R.Lm := (R.Z0e * se - R.Z0o * so) / (2 * C0);
  R.C11 := (se / R.Z0e + so / R.Z0o) / (2 * C0);
  R.Cm := (so / R.Z0o - se / R.Z0e) / (2 * C0);
  R.Kb := 0.25 * (R.Lm / R.L11 + R.Cm / R.C11);
  EpsAvg := Sqr(0.5 * (se + so));
  R.Kf := 0.5 * (R.Cm / R.C11 - R.Lm / R.L11) * Sqrt(EpsAvg) / C0;
  R.TD := Len * Sqrt(EpsAvg) / C0;
  R.LSat := Tr / (2 * Sqrt(EpsAvg) / C0);
  R.Saturated := 2 * R.TD >= Tr;
  if R.Saturated then R.VNext := R.Kb * Va
  else R.VNext := R.Kb * Va * 2 * R.TD / Tr;
  R.VFext := 0.5 * (R.Cm / R.C11 - R.Lm / R.L11) * R.TD * Va / Tr;
  if Abs(R.VNext) > 0 then R.NextDB := 20 * Log10(Abs(R.VNext) / Va) else R.NextDB := -Infinity;
  if Abs(R.VFext) > 1e-15 * Va then R.FextDB := 20 * Log10(Abs(R.VFext) / Va)
  else R.FextDB := -Infinity;
  R.OK := True;
end;

function AnalyzeXtalk(const I: TXtalkInput): TXtalkResult;
const
  NS = 40;
var
  k: Integer;
  G: TLineGeom;
  RS: TXtalkResult;
  r: Double;
begin
  if not (I.Geom.Structure in [lsEdgeMicrostrip, lsEdgeStripline]) then
  begin
    Result := Default(TXtalkResult);
    Result.Msg := 'Crosstalk kræver kantkoblet microstrip eller stripline';
    Exit;
  end;
  if not ((I.Len > 0) and (I.Va > 0) and (I.Tr > 0) and (I.PlaneH >= 0)) then
  begin
    Result := Default(TXtalkResult);
    Result.Msg := 'Længde, sving og stigetid skal være positive';
    Exit;
  end;
  XtalkCore(I.Geom, I.Len, I.Va, I.Tr, Result);
  if not Result.OK then Exit;
  Result.GapFor3W := 2 * I.Geom.W;
  Result.Rule3W := True;
  Result.Rule3WOK := I.Geom.S >= Result.GapFor3W * (1 - 1e-9);
  Result.Pullback20H := 20 * I.PlaneH;
  SetLength(Result.SweepS, NS);
  SetLength(Result.SweepNext, NS);
  SetLength(Result.SweepFext, NS);
  G := I.Geom;
  for k := 0 to NS - 1 do
  begin
    r := 0.25 * Power(6.0 / 0.25, k / (NS - 1));   { gap/W fra 0.25 til 6 }
    G.S := r * I.Geom.W;
    XtalkCore(G, I.Len, I.Va, I.Tr, RS);
    Result.SweepS[k] := r;
    if RS.OK then
    begin
      Result.SweepNext[k] := Abs(RS.VNext) * 1e3;
      Result.SweepFext[k] := Abs(RS.VFext) * 1e3;
    end
    else
    begin
      Result.SweepNext[k] := NaN;
      Result.SweepFext[k] := NaN;
    end;
  end;
end;

{ ------------------------------------------------------------ skærmning }

procedure ShieldMatProps(M: TShieldMat; out SigmaR, MuR: Double);
begin
  case M of
    smCopper: begin SigmaR := 1.0; MuR := 1; end;
    smAluminium: begin SigmaR := 0.61; MuR := 1; end;
    smSteel: begin SigmaR := 0.17; MuR := 1000; end;
    smStainless: begin SigmaR := 0.024; MuR := 1; end;
    smMuMetal: begin SigmaR := 0.029; MuR := 20000; end;
  else
    begin SigmaR := NaN; MuR := NaN; end;
  end;
end;

function WaveImpedance(Field: TFieldType; F, Dist: Double): Double;
var
  Lam, X: Double;
begin
  Lam := C0 / F;
  X := 2 * Pi * Dist / Lam;     { kr }
  case Field of
    ftElectric: if X < 1 then Result := ETA0 / X else Result := ETA0;
    ftMagnetic: if X < 1 then Result := ETA0 * X else Result := ETA0;
  else
    Result := ETA0;
  end;
end;

function SlabSE(F, Sigma, MuR, T, Zw: Double; out A, R, B: Double): Double;
var
  w: Double;
  jwmu, Yc, Gam, Zm, Gm, e1, e2, Num, Den, Mult: Complex;
begin
  w := 2 * Pi * F;
  jwmu := cinit(0, w * MU0 * MuR);
  Yc := cinit(Sigma, w * EPS0);
  Gam := csqrt(jwmu * Yc);
  Zm := csqrt(jwmu / Yc);
  Gm := (Zm - Zw) / (Zm + Zw);
  Num := 4 * Zw * Zm;
  Den := (Zw + Zm) * (Zw + Zm);
  A := 8.685889638 * Gam.re * T;
  { e^(-2 gamma t) bidrager kun når absorptionen er lille (undgår underløb) }
  if Gam.re * T < 40 then
  begin
    e1 := cexp(-(Gam * T));
    e2 := e1 * e1;
    Mult := 1 - Gm * Gm * e2;
  end
  else
    Mult := cinit(1, 0);
  R := -20 * Log10(cmod(Num / Den));
  B := 20 * Log10(cmod(Mult));
  { SE = -20 log|T| = A + R + B }
  Result := A + R + B;
end;

function ApertureSE(F, L: Double; N: Integer; Depth: Double): Double;
var
  Lam: Double;
begin
  if not (L > 0) then Exit(Infinity);
  Lam := C0 / F;
  if L >= Lam / 2 then Exit(0);
  Result := 20 * Log10(Lam / (2 * L));
  if N > 1 then Result := Result - 10 * Log10(N);
  if Depth > 0 then Result := Result + 27.3 * Depth / L;
  if Result < 0 then Result := 0;
end;

function DefaultShield: TShieldInput;
begin
  Result.Mat := smAluminium;
  Result.SigmaR := 0.61;
  Result.MuR := 1;
  Result.Thick := 0.5e-3;
  Result.Field := ftFar;
  Result.Dist := 0.05;
  Result.SlotLen := 0.02;
  Result.NHoles := 1;
  Result.SlotDepth := 0.5e-3;
  Result.FMax := 1e9;
  Result.EpsR := 4.2;
  Result.TargetSE := 40;
  Result.FMin := 1e4;
  Result.FMaxSweep := 10e9;
end;

function CombineSE(A, B: Double): Double;
var
  s: Double;
begin
  s := 0;
  if not IsInfinite(A) then s := s + Power(10, -A / 20);
  if not IsInfinite(B) then s := s + Power(10, -B / 20);
  if s <= 0 then Result := Infinity else Result := -20 * Log10(s);
end;

function AnalyzeShield(const I: TShieldInput): TShieldResult;
const
  NP = 300;
var
  k: Integer;
  sr, mr, Zw, a, r, b: Double;
begin
  Result := Default(TShieldResult);
  if I.Mat = smCustom then
  begin
    sr := I.SigmaR;
    mr := I.MuR;
  end
  else
    ShieldMatProps(I.Mat, sr, mr);
  if not ((sr > 0) and (mr >= 1) and (I.Thick > 0) and (I.Dist > 0) and
    (I.SlotLen >= 0) and (I.NHoles >= 1) and (I.SlotDepth >= 0) and (I.FMax > 0) and
    (I.EpsR >= 1) and (I.FMin > 0) and (I.FMaxSweep > I.FMin)) then
  begin
    Result.Msg := 'Ugyldige inddata';
    Exit;
  end;
  Result.Sigma := sr * SigmaCopper;
  Result.Mu := mr;
  Result.Skin := 1 / Sqrt(Pi * I.FMax * MU0 * mr * Result.Sigma);
  Zw := WaveImpedance(I.Field, I.FMax, I.Dist);
  Result.SEAtFMax := SlabSE(I.FMax, Result.Sigma, mr, I.Thick, Zw, a, r, b);
  Result.AAtFMax := a;
  Result.RAtFMax := r;
  Result.BAtFMax := b;
  Result.SlotAtFMax := ApertureSE(I.FMax, I.SlotLen, I.NHoles, I.SlotDepth);
  Result.TotAtFMax := CombineSE(Result.SEAtFMax, Result.SlotAtFMax);
  Result.Lambda20 := C0 / I.FMax / 20;
  Result.ViaPitch := C0 / (I.FMax * Sqrt(I.EpsR)) / 20;
  Result.SlotForTarget := (C0 / I.FMax) / (2 * Power(10, I.TargetSE / 20));
  Result.F := LogSpace(I.FMin, I.FMaxSweep, NP);
  SetLength(Result.SE, NP);
  SetLength(Result.A, NP);
  SetLength(Result.R, NP);
  SetLength(Result.B, NP);
  SetLength(Result.SlotSE, NP);
  SetLength(Result.Total, NP);
  for k := 0 to NP - 1 do
  begin
    Zw := WaveImpedance(I.Field, Result.F[k], I.Dist);
    Result.SE[k] := SlabSE(Result.F[k], Result.Sigma, mr, I.Thick, Zw, a, r, b);
    Result.A[k] := a;
    Result.R[k] := r;
    Result.B[k] := b;
    Result.SlotSE[k] := ApertureSE(Result.F[k], I.SlotLen, I.NHoles, I.SlotDepth);
    Result.Total[k] := CombineSE(Result.SE[k], Result.SlotSE[k]);
    if IsInfinite(Result.SlotSE[k]) then Result.SlotSE[k] := NaN;
  end;
  Result.OK := True;
end;

{ ------------------------------------------------------------ ferrit }

function BeadZ(F, L, R, C, Rdc: Double): Complex;
var
  w: Double;
  Y: Complex;
begin
  w := 2 * Pi * F;
  Y := cinit(1 / R, w * C - 1 / (w * L));
  Result := Rdc + 1 / Y;
end;

function DefaultBead: TBeadInput;
begin
  Result.Z100 := 220;
  Result.ZMax := 300;
  Result.FPeak := 250e6;
  Result.Rdc := 0.1;
  Result.I50 := 0.6;
  Result.IDC := 0.3;
  Result.IRated := 1.4;
  Result.CShunt := 100e-9;
  Result.CESR := 0.02;
  Result.CESL := 0.6e-9;
  Result.Rs := 0.05;
  Result.RL := 10;
  Result.FMin := 1e5;
  Result.FMax := 3e9;
end;

function BeadIL(F, L, R, C, Rdc: Double; const I: TBeadInput): Double;
var
  w: Double;
  Zb, Zc, Zp: Complex;
  V0, V1: Double;
begin
  w := 2 * Pi * F;
  Zb := BeadZ(F, L, R, C, Rdc);
  V0 := I.RL / (I.Rs + I.RL);
  if I.CShunt > 0 then
  begin
    Zc := cinit(I.CESR, w * I.CESL - 1 / (w * I.CShunt));
    Zp := (Zc * I.RL) / (Zc + I.RL);
  end
  else
    Zp := cinit(I.RL, 0);
  V1 := cmod(Zp / (Zb + I.Rs + Zp));
  Result := 20 * Log10(V0 / V1);
end;

function AnalyzeBead(const I: TBeadInput): TBeadResult;
const
  NP = 300;
var
  k, it: Integer;
  w100, wp, Lo, Hi, Lm, Zm: Double;
  L, R, C: Double;
begin
  Result := Default(TBeadResult);
  if not ((I.Z100 > 0) and (I.ZMax > I.Z100 * 0.999) and (I.FPeak > 0) and
    (I.Rdc >= 0) and (I.I50 > 0) and (I.IDC >= 0) and (I.IRated > 0) and
    (I.CShunt >= 0) and (I.CESR >= 0) and (I.CESL >= 0) and (I.Rs >= 0) and
    (I.RL > 0) and (I.FMin > 0) and (I.FMax > I.FMin)) then
  begin
    Result.Msg := 'Ugyldige inddata (Z_max >= Z(100 MHz) > 0)';
    Exit;
  end;
  { fit: R = Zmax, LC = 1/wp^2, L bestemt af |Z(100 MHz)| }
  R := I.ZMax;
  wp := 2 * Pi * I.FPeak;
  w100 := 2 * Pi * 100e6;
  if Abs(I.FPeak - 100e6) < 1e3 then
  begin
    Result.Msg := 'Topfrekvensen må ikke være 100 MHz (fit er ubestemt)';
    Exit;
  end;
  if I.Z100 >= I.ZMax * 0.999 then
  begin
    Result.Msg := 'Z(100 MHz) skal være mindre end Z_max';
    Exit;
  end;
  { |Z| = 1/sqrt(1/R^2 + (wC - 1/(wL))^2) med C = 1/(wp^2 L):
    wC - 1/wL = (w/wp^2 - 1/w)/L  =>  L = |w/wp^2 - 1/w| / sqrt(1/Z^2 - 1/R^2) }
  L := Abs(w100 / Sqr(wp) - 1 / w100) / Sqrt(1 / Sqr(I.Z100) - 1 / Sqr(R));
  C := 1 / (Sqr(wp) * L);
  Result.L0 := L;
  Result.R0 := R;
  Result.C0 := C;
  Result.KBias := 1 / (1 + Sqr(I.IDC / I.I50));
  Result.Z100Bias := cmod(BeadZ(100e6, L * Result.KBias, R * Result.KBias, C, I.Rdc));
  Result.PLoss := Sqr(I.IDC) * I.Rdc;
  { LC-resonans mellem perlens lavfrekvente L og shunt-C }
  if I.CShunt > 0 then
  begin
    Result.FRes := 1 / (2 * Pi * Sqrt(L * Result.KBias * I.CShunt));
    { serie-tab (R_s, R_dc, ESR) og parallel-last R_L dæmper resonansen }
    Result.QRes := 1 / ((I.Rs + I.Rdc + I.CESR) / Sqrt(L * Result.KBias / I.CShunt) +
      Sqrt(L * Result.KBias / I.CShunt) / I.RL);
  end
  else
  begin
    Result.FRes := NaN;
    Result.QRes := NaN;
  end;
  Result.F := LogSpace(I.FMin, I.FMax, NP);
  SetLength(Result.Z0, NP);
  SetLength(Result.ZBias, NP);
  SetLength(Result.IL0, NP);
  SetLength(Result.ILBias, NP);
  Result.PeakGainDB := -Infinity;
  for k := 0 to NP - 1 do
  begin
    Result.Z0[k] := cmod(BeadZ(Result.F[k], L, R, C, I.Rdc));
    Result.ZBias[k] := cmod(BeadZ(Result.F[k], L * Result.KBias, R * Result.KBias, C, I.Rdc));
    Result.IL0[k] := BeadIL(Result.F[k], L, R, C, I.Rdc, I);
    Result.ILBias[k] := BeadIL(Result.F[k], L * Result.KBias, R * Result.KBias, C, I.Rdc, I);
    if -Result.ILBias[k] > Result.PeakGainDB then Result.PeakGainDB := -Result.ILBias[k];
  end;
  { finere søgning efter resonanstop i lastspændingen }
  if (I.CShunt > 0) and not IsNan(Result.FRes) then
  begin
    Lo := Result.FRes / 3;
    Hi := Result.FRes * 3;
    for it := 0 to 400 do
    begin
      Lm := Lo * Power(Hi / Lo, it / 400);
      Zm := -BeadIL(Lm, L * Result.KBias, R * Result.KBias, C, I.Rdc, I);
      if Zm > Result.PeakGainDB then Result.PeakGainDB := Zm;
    end;
  end;
  Result.OK := True;
end;

{ ------------------------------------------------------------ CM-drossel }

function DefaultChoke: TChokeInput;
begin
  Result.AL := 3e-6;        { 3 uH/N^2 (nanokrystallinsk / høj-mu ferrit) }
  Result.N := 10;
  Result.LLeakFrac := 0.01;
  Result.Cw := 10e-12;
  Result.Rp := 5e3;
  Result.Ae := 20e-6;
  Result.Bsat := 0.35;
  Result.ICM := 0.05;
  Result.IDM := 2.0;
  Result.Zs := 25;
  Result.Zl := 25;
  Result.FMin := 1e4;
  Result.FMax := 1e9;
end;

function AnalyzeChoke(const I: TChokeInput): TChokeResult;
const
  NP = 300;
var
  k: Integer;
  w: Double;
  Y, Z: Complex;
begin
  Result := Default(TChokeResult);
  if not ((I.AL > 0) and (I.N >= 1) and (I.LLeakFrac >= 0) and (I.Cw >= 0) and
    (I.Rp > 0) and (I.Ae > 0) and (I.Bsat > 0) and (I.ICM >= 0) and (I.IDM >= 0) and
    (I.Zs >= 0) and (I.Zl >= 0) and (I.Zs + I.Zl > 0) and (I.FMin > 0) and
    (I.FMax > I.FMin)) then
  begin
    Result.Msg := 'Ugyldige inddata';
    Exit;
  end;
  Result.L := I.AL * Sqr(I.N);
  Result.LLeak := Result.L * I.LLeakFrac;
  if I.Cw > 0 then Result.SRF := 1 / (2 * Pi * Sqrt(Result.L * I.Cw))
  else Result.SRF := Infinity;
  Result.BCM := Result.L * I.ICM / (I.N * I.Ae);
  Result.BDM := Result.LLeak * I.IDM / (I.N * I.Ae);
  Result.BTot := Result.BCM + Result.BDM;
  Result.Margin := I.Bsat / Result.BTot;
  Result.Saturates := Result.BTot >= I.Bsat;
  Result.F := LogSpace(I.FMin, I.FMax, NP);
  SetLength(Result.ZCM, NP);
  SetLength(Result.IL, NP);
  for k := 0 to NP - 1 do
  begin
    w := 2 * Pi * Result.F[k];
    Y := cinit(1 / I.Rp, w * I.Cw - 1 / (w * Result.L));
    Z := 1 / Y;
    Result.ZCM[k] := cmod(Z);
    Result.IL[k] := 20 * Log10(cmod(1 + Z / (I.Zs + I.Zl)));
  end;
  Result.OK := True;
end;

{ ======================================================================== }
{                       Fælles worst-case (Etape 15)                        }
{ ======================================================================== }

procedure BeadWorstCase(const I: TBeadInput; const S: TWCSettings; out Vars: TWCVarArray;
  out WF, WPk: TWCResult);

  { X = (k_Z, C_shunt) }
  function Eval(const X: TDoubleDynArray; Which: Integer): Double;
  var
    J: TBeadInput;
    R: TBeadResult;
  begin
    J := I;
    J.Z100 := I.Z100 * X[0];
    J.ZMax := I.ZMax * X[0];
    J.CShunt := X[1];
    R := AnalyzeBead(J);
    if not R.OK then Exit(NaN);
    if Which = 0 then Result := R.FRes else Result := R.PeakGainDB;
  end;

  function FF(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := Eval(X, 0);
  end;

  function FP(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := Eval(X, 1);
  end;

begin
  Vars := nil;
  WF := Default(TWCResult);
  WPk := Default(TWCResult);
  if IsNan(I.CShunt) or (I.CShunt <= 0) then Exit;
  WCAdd(Vars, WCInd('Perle (Z)', 1, S));
  WCAdd(Vars, WCCap('C_shunt', I.CShunt, S));
  WF := WCAnalyze(Vars, S, @FF);
  WPk := WCAnalyze(Vars, S, @FP);
end;

procedure ChokeWorstCase(const I: TChokeInput; const S: TWCSettings; out Vars: TWCVarArray;
  out WL, WSRF, WMargin: TWCResult);

  { X = (A_L, C_w) }
  function Eval(const X: TDoubleDynArray; Which: Integer): Double;
  var
    J: TChokeInput;
    R: TChokeResult;
  begin
    J := I;
    J.AL := X[0];
    J.Cw := X[1];
    R := AnalyzeChoke(J);
    if not R.OK then Exit(NaN);
    case Which of
      0: Result := R.L;
      1: Result := R.SRF;
    else
      Result := R.Margin;
    end;
  end;

  function FL(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := Eval(X, 0);
  end;

  function FS(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := Eval(X, 1);
  end;

  function FM(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := Eval(X, 2);
  end;

begin
  Vars := nil;
  WCAdd(Vars, WCInd('A_L', I.AL, S));
  WCAdd(Vars, WCCap('C_w', I.Cw, S));
  WL := WCAnalyze(Vars, S, @FL);
  WSRF := WCAnalyze(Vars, S, @FS);
  WMargin := WCAnalyze(Vars, S, @FM);
end;

end.
