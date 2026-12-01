{ ============================================================================
  EE-Suite Pro  -  uEngine_Mod2_PCBSI.pas
  Modul 2 motor: kontrolleret impedans, transmissionslinjetab og timing.

  Impedansmodeller (lukkede formler, SI-enheder):
  * Microstrip ........... Hammerstad & Jensen (1980) inkl. tykkelseskorrektion
                           og Kirschning & Jansen (1982) dispersion eps_eff(f)
  * Embedded microstrip .. H&J microstrip + eksponentiel dækningskorrektion
                           (Brooks/Wadell):  eps' = eps_eff*e^(-k*c/h) + eps_r*(1-e^(-k*c/h))
  * Stripline ............ Wheeler (1978) inkl. tykkelse
  * Asymmetrisk stripline  Cohn/IPC-2141: parallelkobling af to symmetriske
                           striplines (kapacitans-gennemsnit)
  * Edge-coupled microstrip Kirschning & Jansen (1984) even/odd + tykkelse
  * Edge-coupled stripline  Cohn (1955) eksakt elliptisk (t = 0) + Cohns
                           tykkelseskorrektion via kantkapacitans
  * Broadside-coupled stripline: 2D feltløseren (ingen pålidelig lukket formel)
  * GCPW ................. Konform afbildning (Wadell 1991) + Gupta-tykkelse
  * Solder mask .......... fyldfaktor-korrektion af luftdelen af feltet
  Alle strukturer kan desuden løses med den 2D feltløser
  (uEngine_Mod2_FieldSolver) via LineToFieldProblem.

  Tab:
  * Lederetab: Wheelers incremental inductance rule på den lukkede formel
    (R' = Rs/eta0 * dZ0_luft/dn), skin-effekt, DC-grænse, kobberruhed
    (Hammerstad-Morgan, Groisse, Huray snowball).
  * Dielektrisk tab: fyldfaktor-formel, valgfri Djordjevic-Sarkar bredbånds-
    model (kausal eps_r(f), tan d(f)).
  * S21/S11: RLGC-linje (komplekse Zc og gamma) -> ABCD -> S mod Zref.

  Timing: ps/mm, fiber weave skew (Lichtenecker-blanding glas/harpiks),
  serpentine/meander-tuning med koblingsestimat.
  ============================================================================ }
unit uEngine_Mod2_PCBSI;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Math, Types, uComplex, uEngine_Mod2_FieldSolver;

type
  TLineStructure = (lsMicrostrip, lsEmbeddedMicrostrip, lsStripline, lsAsymStripline,
    lsEdgeMicrostrip, lsEdgeStripline, lsBroadsideStripline, lsGCPW);

  TRoughModel = (rmSmooth, rmHammerstad, rmGroisse, rmHuray);

  TLineGeom = record
    Structure: TLineStructure;
    W: Double;        { banebredde (m) }
    S: Double;        { gap: mellem par (coupled) / til sideplan (GCPW) (m) }
    H: Double;        { dielektrikum under banen (afstand til nærmeste plan) (m) }
    H2: Double;       { stripline: dielektrikum over banen til topplan (m);
                        broadside: afstand mellem de to baner (m) }
    H3: Double;       { broadside: fra øverste bane til topplan (m) }
    T: Double;        { kobbertykkelse (m) }
    Er: Double;       { relativ permittivitet ved FRef }
    TanD: Double;     { tabsvinkel ved FRef }
    FRef: Double;     { referencefrekvens for Er/TanD (Hz) }
    UseDS: Boolean;   { Djordjevic-Sarkar bredbåndsmodel }
    Cover: Double;    { embedded: dielektrikum over banens top (m) }
    MaskOn: Boolean;
    MaskT: Double;    { solder mask tykkelse (m) }
    MaskEr: Double;
    Sigma: Double;    { ledningsevne (S/m), kobber 5.8e7 }
    Rough: TRoughModel;
    Rq: Double;       { RMS ruhed (m) – Hammerstad/Groisse }
    HurayR: Double;   { snowball-radius (m) }
    HuraySR: Double;  { overfladeforhold sum(N*4*pi*a^2)/A_flad }
  end;

  TLineResult = record
    OK: Boolean;
    Msg: string;
    Differential: Boolean;
    Z0, EpsEff: Double;           { single-ended (eller geometrisk middel) }
    Tpd: Double;                  { s/m }
    Lpul, Cpul: Double;           { H/m, F/m }
    Z0e, Z0o, Zdiff, Zcm: Double;
    EpsEffE, EpsEffO: Double;
    TpdE, TpdO: Double;
    Kb: Double;                   { bagudrettet koblingskoefficient }
    FromSolver: Boolean;
  end;

  TLossPoint = record
    F: Double;
    AlphaC, AlphaD: Double;       { dB/m }
    EpsEff: Double;
    Zc: Complex;
    Rough: Double;                { ruhedsfaktor K }
    S21dB, S11dB, S21Phase: Double;
  end;
  TLossArray = array of TLossPoint;

  TWeaveResult = record
    ErMin, ErMax: Double;
    EffMin, EffMax: Double;
    TpdMin, TpdMax: Double;       { s/m }
    SkewFull: Double;             { s over længden (værste fald, 0 grader) }
    SkewRotated: Double;          { s med vinklet routing }
    PeriodAlong: Double;          { m, glasbundt-periode langs banen }
    Z0Min, Z0Max: Double;
  end;

  TMeanderResult = record
    NumU: Integer;
    AddedLength: Double;          { m }
    AddedDelay: Double;           { s }
    Footprint: Double;            { m langs routingretningen }
    CoupledLength: Double;        { m }
    Kb: Double;
    DelayErrorMax: Double;        { s, øvre estimat for koblingsfejl }
    SpacingRatio: Double;         { s/h }
  end;

const
  C0 = 299792458.0;
  MU0 = 4e-7 * Pi;
  EPS0 = 1.0 / (MU0 * C0 * C0);
  ETA0 = MU0 * C0;
  SigmaCopper = 5.8e7;
  OzToMeter = 34.79e-6;           { 1 oz/ft^2 kobber }
  MilToMeter = 25.4e-6;

  LineStructureNames: array[TLineStructure] of string = (
    'Microstrip', 'Embedded microstrip', 'Stripline (symmetrisk)',
    'Stripline (asymmetrisk)', 'Edge-coupled microstrip (diff)',
    'Edge-coupled stripline (diff)', 'Broadside-coupled stripline (diff)',
    'GCPW (coplanar m. jord)');
  LineStructureIDs: array[TLineStructure] of string = (
    'microstrip', 'embedded', 'stripline', 'asym_stripline', 'edge_microstrip',
    'edge_stripline', 'broadside', 'gcpw');
  RoughModelNames: array[TRoughModel] of string = (
    'Glat', 'Hammerstad-Morgan', 'Groisse', 'Huray (snowball)');
  RoughModelIDs: array[TRoughModel] of string = ('smooth', 'hammerstad', 'groisse', 'huray');

function DefaultLineGeom: TLineGeom;
function IsDifferential(S: TLineStructure): Boolean;
function IsMicrostripType(S: TLineStructure): Boolean;
function UsesH2(S: TLineStructure): Boolean;
function ValidateGeom(const G: TLineGeom; out Msg: string): Boolean;

{ Elliptisk integral-forhold K(k)/K(k') og K(k) via AGM }
function EllipK(k: Double): Double;
function EllipKRatio(k: Double): Double;   { K(k)/K(k') }

{ Enkeltformler }
procedure MicrostripHJ(W, H, T, Er: Double; out Z0, EpsEff: Double);
function MicrostripDispersionKJ(W, H, Er, EpsEff0, F: Double): Double;
function StriplineWheeler(W, B, T, Er: Double): Double;
function StriplineAsym(W, H1, H2, T, Er: Double): Double;
procedure CoupledMicrostripKJ(W, S, H, T, Er, GapEr: Double; out Z0e, Z0o, EffE, EffO: Double);
procedure CoupledStriplineCohn(W, S, H1, H2, T, Er: Double; out Z0e, Z0o: Double);
procedure GCPWConformal(W, S, H, T, Er: Double; out Z0, EpsEff: Double);

{ Hovedberegning: lukket formel (broadside -> feltløser automatisk) }
function LineAnalyze(const G: TLineGeom): TLineResult;
{ Med eksplicit Er (bruges af dispersion/fiber weave) }
function LineAnalyzeEr(const G: TLineGeom; Er: Double): TLineResult;
{ 2D feltløser for samme geometri }
function LineToFieldProblem(const G: TLineGeom; ErOverride: Double; out NumLines: Integer): TFSProblem;
function LineAnalyzeSolver(const G: TLineGeom): TLineResult;

{ Syntese: find bredde for mål-impedans (Z0 eller Zdiff for diff-par) }
function SynthesizeWidth(const G: TLineGeom; TargetZ: Double; out W: Double): Boolean;

{ Materiale/frekvens }
function SkinDepth(F, Sigma: Double): Double;
function SurfaceResistance(F, Sigma: Double): Double;
function RoughnessFactor(const G: TLineGeom; F: Double): Double;
procedure DielectricAt(const G: TLineGeom; F: Double; out Er, TanD: Double);

{ Wheeler-faktor dZ0_luft/dn [ohm/m] for strukturen (odd mode for diff) }
function WheelerGeomFactor(const G: TLineGeom): Double;

{ Frekvenssweep af tab og S-parametre }
function LineLossSweep(const G: TLineGeom; Len, FMin, FMax: Double; NPts: Integer;
  Zref: Double): TLossArray;

{ Fiber weave skew }
function LichteneckerEr(ErGlass, ErResin, VGlass: Double): Double;
function FiberWeaveSkew(const G: TLineGeom; Len, ErGlass, ErResin, VgBundle, VgGap,
  Pitch, AngleDeg: Double): TWeaveResult;

{ Serpentine }
function MeanderDesign(const G: TLineGeom; AddedLen, Amplitude, Gap: Double): TMeanderResult;

{ RLGC ved én frekvens (pr. meter) – til SPICE-eksport }
procedure LineRLGC(const G: TLineGeom; F: Double; out R, L, Gc, C: Double);

implementation

{ Kalibreringskonstanter. Alle er fundet ved mindste maks-fejl mod den
  indbyggede 2D-feltløser over w/h = 0.5..4, t/h = 0.05..0.2, s/h = 0.25..2.5,
  eps_r = 4.2 (se README for resultat). }
const
  KGapMS = 1.0;     { gap-vægkapacitans, coupled microstrip (fysisk værdi 1) }
  KGapSL = 0.6;     { gap-vægkapacitans, coupled stripline (ud over Cohn) }
  KGapCPW = 1.2;    { gap-vægkapacitans, GCPW }
  PBlend = 20;      { p-norm mellem koplanar og microstrip-grænse (GCPW) }
  KCoverMS = 1.5;   { solder mask over microstrip }
  KCoverCMS = 1.3;  { solder mask over coupled microstrip }
  KCoverCPW = 2.1;  { solder mask over GCPW }
  KEmbed = 1.7;     { dækning af embedded microstrip }


{ =================================================================== util }

function Coth(X: Double): Double; inline;
begin
  Result := Cosh(X) / Sinh(X);
end;

function DefaultLineGeom: TLineGeom;
begin
  Result := Default(TLineGeom);
  Result.Structure := lsMicrostrip;
  Result.W := 0.30e-3;
  Result.S := 0.20e-3;
  Result.H := 0.17e-3;
  Result.H2 := 0.17e-3;
  Result.H3 := 0.17e-3;
  Result.T := OzToMeter;
  Result.Er := 4.2;
  Result.TanD := 0.017;
  Result.FRef := 1e9;
  Result.UseDS := True;
  Result.Cover := 0.10e-3;
  Result.MaskOn := False;
  Result.MaskT := 20e-6;
  Result.MaskEr := 3.5;
  Result.Sigma := SigmaCopper;
  Result.Rough := rmHuray;
  Result.Rq := 1.0e-6;
  Result.HurayR := 0.5e-6;
  Result.HuraySR := 2.0;
end;

function IsDifferential(S: TLineStructure): Boolean;
begin
  Result := S in [lsEdgeMicrostrip, lsEdgeStripline, lsBroadsideStripline];
end;

function IsMicrostripType(S: TLineStructure): Boolean;
begin
  Result := S in [lsMicrostrip, lsEmbeddedMicrostrip, lsEdgeMicrostrip, lsGCPW];
end;

function UsesH2(S: TLineStructure): Boolean;
begin
  Result := S in [lsAsymStripline, lsEdgeStripline, lsBroadsideStripline];
end;

function ValidateGeom(const G: TLineGeom; out Msg: string): Boolean;
begin
  Msg := '';
  if G.W <= 0 then Msg := 'Banebredden skal være > 0'
  else if G.H <= 0 then Msg := 'Dielektrikumhøjden skal være > 0'
  else if G.T <= 0 then Msg := 'Kobbertykkelsen skal være > 0'
  else if (G.Er < 1) or (G.Er > 100) then Msg := 'eps_r skal være mellem 1 og 100'
  else if (G.TanD < 0) or (G.TanD > 0.5) then Msg := 'tan d skal være mellem 0 og 0.5'
  else if G.Sigma <= 0 then Msg := 'Ledningsevnen skal være > 0'
  else if (G.Structure in [lsEdgeMicrostrip, lsEdgeStripline, lsGCPW]) and (G.S <= 0) then
    Msg := 'Gap skal være > 0'
  else if UsesH2(G.Structure) and (G.H2 <= 0) then Msg := 'H2 skal være > 0'
  else if (G.Structure = lsBroadsideStripline) and (G.H3 <= 0) then Msg := 'H3 skal være > 0'
  else if (G.Structure = lsEmbeddedMicrostrip) and (G.Cover <= 0) then
    Msg := 'Dækningstykkelsen skal være > 0'
  else if G.MaskOn and ((G.MaskT <= 0) or (G.MaskEr < 1)) then
    Msg := 'Solder mask: tykkelse > 0 og eps_r >= 1'
  else if G.UseDS and (G.FRef <= 0) then Msg := 'Referencefrekvensen skal være > 0'
  else if (G.Rough = rmHuray) and ((G.HurayR <= 0) or (G.HuraySR < 0)) then
    Msg := 'Huray: radius > 0 og overfladeforhold >= 0'
  else if (G.Rough in [rmHammerstad, rmGroisse]) and (G.Rq <= 0) then
    Msg := 'RMS-ruhed skal være > 0';
  Result := Msg = '';
end;

{ ------------------------------------------------- elliptiske integraler }

function EllipK(k: Double): Double;
var
  a, b, an: Double;
  i: Integer;
begin
  if k >= 1 then Exit(Infinity);
  a := 1.0;
  b := Sqrt(1 - k * k);
  for i := 1 to 60 do
  begin
    an := 0.5 * (a + b);
    b := Sqrt(a * b);
    a := an;
    if Abs(a - b) < 1e-15 * a then Break;
  end;
  Result := Pi / (2 * a);
end;

function EllipKRatio(k: Double): Double;
begin
  k := EnsureRange(k, 1e-300, 1 - 1e-16);
  Result := EllipK(k) / EllipK(Sqrt(1 - k * k));
end;

{ ============================================================ microstrip }

function HJ_F(u: Double): Double; inline;
begin
  Result := 6 + (2 * Pi - 6) * Exp(-Power(30.666 / u, 0.7528));
end;

function HJ_Z01(u: Double): Double;
begin
  Result := ETA0 / (2 * Pi) * Ln(HJ_F(u) / u + Sqrt(1 + Sqr(2 / u)));
end;

function HJ_Eps(u, Er: Double): Double;
var
  a, b: Double;
begin
  a := 1 + Ln((Power(u, 4) + Sqr(u / 52)) / (Power(u, 4) + 0.432)) / 49 +
    Ln(1 + Power(u / 18.1, 3)) / 18.7;
  b := 0.564 * Power((Er - 0.9) / (Er + 3), 0.053);
  Result := (Er + 1) / 2 + (Er - 1) / 2 * Power(1 + 10 / u, -a * b);
end;

procedure HJ_ThickU(u, tn, Er: Double; out u1, ur: Double);
var
  du1, dur: Double;
begin
  if tn <= 0 then
  begin
    u1 := u;
    ur := u;
    Exit;
  end;
  du1 := tn / Pi * Ln(1 + 4 * Exp(1) / (tn * Sqr(Coth(Sqrt(6.517 * u)))));
  dur := 0.5 * (1 + 1 / Cosh(Sqrt(Max(Er - 1, 0)))) * du1;
  u1 := u + du1;
  ur := u + dur;
end;

procedure MicrostripHJ(W, H, T, Er: Double; out Z0, EpsEff: Double);
var
  u, u1, ur, Effr: Double;
begin
  u := W / H;
  HJ_ThickU(u, T / H, Er, u1, ur);
  Effr := HJ_Eps(ur, Er);
  Z0 := HJ_Z01(ur) / Sqrt(Effr);
  EpsEff := Effr * Sqr(HJ_Z01(u1) / HJ_Z01(ur));
end;

function MicrostripDispersionKJ(W, H, Er, EpsEff0, F: Double): Double;
var
  u, fn, P1, P2, P3, P4, P: Double;
begin
  { Kirschning & Jansen 1982; fn = f[GHz]*h[mm] }
  u := W / H;
  fn := F * 1e-9 * H * 1e3;
  P1 := 0.27488 + (0.6315 + 0.525 / Power(1 + 0.0157 * fn, 20)) * u -
    0.065683 * Exp(-8.7513 * u);
  P2 := 0.33622 * (1 - Exp(-0.03442 * Er));
  P3 := 0.0363 * Exp(-4.6 * u) * (1 - Exp(-Power(fn / 38.7, 4.97)));
  P4 := 1 + 2.751 * (1 - Exp(-Power(Er / 15.916, 8)));
  P := P1 * P2 * Power((0.1844 + P3 * P4) * fn, 1.5763);
  Result := Er - (Er - EpsEff0) / (1 + P);
end;

{ Air-fraktions-korrektion for solder mask / dækning:
  eps_eff = 1 + q (er-1)  ->  luftdel (1-q). Dækket af materiale med eps_c i
  en lagtykkelse c giver tillæg (1-q)(eps_c-1)(1-exp(-k c/h)). }
{ Tillæg til eps_eff fra et dækkende lag mellem højderne C1 og C2 over
  banen (luftdelen af feltet aftager ~exp(-K*c/h)). }
function LayerAdd(EpsBare, Er, EpsLayer, C1, C2, H, K: Double): Double;
var
  q: Double;
begin
  if (Er <= 1.0000001) then q := 1 else q := EnsureRange((EpsBare - 1) / (Er - 1), 0, 1);
  Result := (1 - q) * (EpsLayer - 1) * (Exp(-K * C1 / H) - Exp(-K * C2 / H));
end;

function CoverCorrection(EpsEff, Er, EpsCover, C, H, K: Double): Double;
begin
  Result := EpsEff + LayerAdd(EpsEff, Er, EpsCover, 0, C, H, K);
end;

{ ============================================================ stripline }

function StriplineWheeler(W, B, T, Er: Double): Double;
var
  x, m, dW, Wp, bt, A: Double;
begin
  { Wheeler 1978, b = afstand mellem planer }
  x := T / B;
  bt := B - T;
  if x > 0 then
  begin
    m := 2 / (1 + 2 / 3 * x / (1 - x));
    dW := x / (Pi * (1 - x)) * (1 - 0.5 * Ln(Sqr(x / (2 - x)) +
      Power(0.0796 * x / (W / B + 1.1 * x), m)));
    Wp := W / bt + dW;
  end
  else
    Wp := W / bt;
  { Wp er nu W'/(b-t) }
  A := 4 / (Pi * Wp);
  Result := 30 / Sqrt(Er) * Ln(1 + A * (2 * A + Sqrt(Sqr(2 * A) + 6.27)));
end;

function StriplineAsym(W, H1, H2, T, Er: Double): Double;
var
  Z1, Z2: Double;
begin
  { parallelkobling af to symmetriske striplines (b = 2h + t) }
  Z1 := StriplineWheeler(W, 2 * H1 + T, T, Er);
  Z2 := StriplineWheeler(W, 2 * H2 + T, T, Er);
  Result := 2 * Z1 * Z2 / (Z1 + Z2);
end;

{ ====================================================== koblede linjer }

procedure CoupledMicrostripStatic(u, g, Er: Double; out Z0e, Z0o, EffE, EffO: Double);
var
  v, ae, be, ao, bo, co, dd, Eff, Z0, Q1, Q2, Q3, Q4, Q5, Q6, Q7, Q8, Q9, Q10: Double;
begin
  Eff := HJ_Eps(u, Er);
  Z0 := HJ_Z01(u) / Sqrt(Eff);
  { even mode eps }
  v := u * (20 + g * g) / (10 + g * g) + g * Exp(-g);
  ae := 1 + Ln((Power(v, 4) + Sqr(v / 52)) / (Power(v, 4) + 0.432)) / 49 +
    Ln(1 + Power(v / 18.1, 3)) / 18.7;
  be := 0.564 * Power((Er - 0.9) / (Er + 3), 0.053);
  EffE := (Er + 1) / 2 + (Er - 1) / 2 * Power(1 + 10 / v, -ae * be);
  { odd mode eps }
  ao := 0.7287 * (Eff - (Er + 1) / 2) * (1 - Exp(-0.179 * u));
  bo := 0.747 * Er / (0.15 + Er);
  co := bo - (bo - 0.207) * Exp(-0.414 * u);
  dd := 0.593 + 0.694 * Exp(-0.562 * u);
  EffO := ((Er + 1) / 2 + ao - Eff) * Exp(-co * Power(g, dd)) + Eff;
  { impedanser }
  Q1 := 0.8695 * Power(u, 0.194);
  Q2 := 1 + 0.7519 * g + 0.189 * Power(g, 2.31);
  Q3 := 0.1975 + Power(16.6 + Power(8.4 / g, 6), -0.387) +
    Ln(Power(g, 10) / (1 + Power(g / 3.4, 10))) / 241;
  Q4 := 2 * Q1 / Q2 / (Power(u, Q3) * Exp(-g) + (2 - Exp(-g)) * Power(u, -Q3));
  Q5 := 1.794 + 1.14 * Ln(1 + 0.638 / (g + 0.517 * Power(g, 2.43)));
  Q6 := 0.2305 + Ln(Power(g, 10) / (1 + Power(g / 5.8, 10))) / 281.3 +
    Ln(1 + 0.598 * Power(g, 1.154)) / 5.1;
  Q7 := (10 + 190 * g * g) / (1 + 82.3 * g * g * g);
  Q8 := Exp(-6.5 - 0.95 * Ln(g) - Power(g / 0.15, 5));
  Q9 := Ln(Q7) * (Q8 + 1 / 16.5);
  Q10 := Q4 - Q5 / Q2 * Exp(Q6 * Ln(u) / Power(u, Q9));
  Z0e := Z0 * Sqrt(Eff / EffE) / (1 - Z0 / ETA0 * Sqrt(Eff) * Q4);
  Z0o := Z0 * Sqrt(Eff / EffO) / (1 - Z0 / ETA0 * Sqrt(Eff) * Q10);
end;

{ Tilføjer kapacitans pr. længde (dC med dielektrikum, dCa i luft) til en
  linje beskrevet ved (Z0, eps_eff) }
procedure AddCap(var Z0, Eff: Double; dC, dCa: Double);
var
  Ca, C: Double;
begin
  Ca := 1 / (C0 * Z0 * Sqrt(Eff));
  C := Eff * Ca;
  C := C + dC;
  Ca := Ca + dCa;
  Z0 := 1 / (C0 * Sqrt(C * Ca));
  Eff := C / Ca;
end;

procedure CoupledMicrostripKJ(W, S, H, T, Er, GapEr: Double; out Z0e, Z0o, EffE, EffO: Double);
var
  u, g, tn, u1, ur, du, dt, ue, Z0o1: Double;
begin
  u := W / H;
  g := S / H;
  tn := T / H;
  if tn > 0 then
  begin
    { tykkelse (Jansen/Hammerstad): effektiv bredde for even mode }
    HJ_ThickU(u, tn, Er, u1, ur);
    du := ur - u;
    dt := tn / (g * Er);
    ue := u + du * (1 - 0.5 * Exp(-0.69 * du / dt));
  end
  else
  begin
    ue := u;
  end;
  CoupledMicrostripStatic(ue, g, Er, Z0e, Z0o1, EffE, EffO);
  Z0o := Z0o1;
  { odd mode: parallelplade-kapacitans mellem de lodrette kantvægge i gap
    (det tynde K&J-udtryk dækker kun kantfelterne) }
  AddCap(Z0o, EffO, KGapMS * 2 * EPS0 * GapEr * T / S, KGapMS * 2 * EPS0 * T / S);
end;

{ Kantkapacitans-funktion for tyk stripline (Cohn), normaliseret med eps }
function CohnCf(T, B: Double): Double;
var
  x: Double;
begin
  if T <= 0 then Exit(2 * Ln(2));
  x := T / B;
  Result := 2 * Ln((2 - x) / (1 - x)) - x * Ln(x * (2 - x) / Sqr(1 - x));
end;

procedure CoupledStriplineSym(W, S, B, T, Er: Double; out Z0e, Z0o: Double);
var
  ke, ko, Z0e0, Z0o0, Zw0, ZwT, R, E: Double;
begin
  ke := Tanh(Pi * W / (2 * B)) * Tanh(Pi * (W + S) / (2 * B));
  ko := Tanh(Pi * W / (2 * B)) * Coth(Pi * (W + S) / (2 * B));
  Z0e0 := 30 * Pi / Sqrt(Er) / EllipKRatio(ke);
  Z0o0 := 30 * Pi / Sqrt(Er) / EllipKRatio(ko);
  if T <= 0 then
  begin
    Z0e := Z0e0;
    Z0o := Z0o0;
    Exit;
  end;
  { Cohns korrektion: enkeltlinjens tykkelseseffekt overføres til modes }
  Zw0 := 30 * Pi / Sqrt(Er) / EllipKRatio(Tanh(Pi * W / (2 * B)));
  ZwT := StriplineWheeler(W, B, T, Er);
  R := CohnCf(T, B) / CohnCf(0, B);
  Z0e := 1 / (1 / ZwT - R * (1 / Zw0 - 1 / Z0e0));
  { odd mode: Cohns tykkelseskorrektion + vægkapacitans i gap }
  Z0o := 1 / (1 / ZwT + R * (1 / Z0o0 - 1 / Zw0));
  E := Er;
  AddCap(Z0o, E, KGapSL * 2 * EPS0 * Er * T / S, KGapSL * 2 * EPS0 * T / S);
end;

procedure CoupledStriplineCohn(W, S, H1, H2, T, Er: Double; out Z0e, Z0o: Double);
var
  Ze1, Zo1, Ze2, Zo2: Double;
begin
  if Abs(H1 - H2) < 1e-12 then
    CoupledStriplineSym(W, S, H1 + H2 + T, T, Er, Z0e, Z0o)
  else
  begin
    CoupledStriplineSym(W, S, 2 * H1 + T, T, Er, Ze1, Zo1);
    CoupledStriplineSym(W, S, 2 * H2 + T, T, Er, Ze2, Zo2);
    Z0e := 2 * Ze1 * Ze2 / (Ze1 + Ze2);
    Z0o := 2 * Zo1 * Zo2 / (Zo1 + Zo2);
  end;
end;

{ ================================================================= GCPW }

{ Konform afbildning, nul tykkelse: kapacitanser pr. længde (C, Cluft) }
procedure GCPWCapsT0(W, S, H, Er: Double; out C, Ca: Double);
var
  k, k3, Rk, Rk3: Double;
begin
  k := W / (W + 2 * S);
  k3 := Tanh(Pi * W / (4 * H)) / Tanh(Pi * (W + 2 * S) / (4 * H));
  Rk := EllipKRatio(k);         { K(k)/K(k') }
  Rk3 := EllipKRatio(k3);
  { C = 2 eps0 eps_r K(k3)/K(k3') (substrat) + 2 eps0 K(k)/K(k') (luft over) }
  C := 2 * EPS0 * (Er * Rk3 + Rk);
  Ca := 2 * EPS0 * (Rk3 + Rk);
end;

procedure GCPWConformal(W, S, H, T, Er: Double; out Z0, EpsEff: Double);
var
  Cs, Cas, Cm, Cam, Zm, Em, Cw: Double;
begin
  { Konform afbildning (t = 0) + parallelplade-kapacitans mellem de lodrette
    kobbervægge i gap. For brede gap nærmer GCPW sig en tyk microstrip
    (Hammerstad-Jensen); de to grænser forenes med en p-norm af
    kapacitanserne. Valideret mod 2D-feltløseren. }
  GCPWCapsT0(W, S, H, Er, Cs, Cas);
  Cw := KGapCPW * 2 * EPS0 * T / S;
  Cs := Cs + Cw;
  Cas := Cas + Cw;
  MicrostripHJ(W, H, T, Er, Zm, Em);
  Cam := 1 / (C0 * Zm * Sqrt(Em));
  Cm := Em * Cam;
  Cs := Power(Power(Cs, PBlend) + Power(Cm, PBlend), 1 / PBlend);
  Cas := Power(Power(Cas, PBlend) + Power(Cam, PBlend), 1 / PBlend);
  Z0 := 1 / (C0 * Sqrt(Cs * Cas));
  EpsEff := Cs / Cas;
end;

{ ====================================================== hovedberegning }

procedure FinishSingle(var R: TLineResult);
begin
  R.Tpd := Sqrt(R.EpsEff) / C0;
  R.Lpul := R.Z0 * Sqrt(R.EpsEff) / C0;
  R.Cpul := Sqrt(R.EpsEff) / (R.Z0 * C0);
  R.OK := (R.Z0 > 0) and (R.EpsEff >= 1) and not IsNan(R.Z0);
end;

procedure FinishDiff(var R: TLineResult);
begin
  R.Zdiff := 2 * R.Z0o;
  R.Zcm := R.Z0e / 2;
  R.Z0 := Sqrt(R.Z0e * R.Z0o);
  R.EpsEff := Sqr(0.5 * (Sqrt(R.EpsEffE) + Sqrt(R.EpsEffO)));
  R.TpdE := Sqrt(R.EpsEffE) / C0;
  R.TpdO := Sqrt(R.EpsEffO) / C0;
  R.Kb := (R.Z0e - R.Z0o) / (R.Z0e + R.Z0o);
  R.Differential := True;
  { linjeparametre for odd mode (differentiel signalering) }
  R.Tpd := R.TpdO;
  R.Lpul := R.Z0o * Sqrt(R.EpsEffO) / C0;
  R.Cpul := Sqrt(R.EpsEffO) / (R.Z0o * C0);
  R.OK := (R.Z0e > 0) and (R.Z0o > 0) and not IsNan(R.Z0e) and not IsNan(R.Z0o);
end;

function LineAnalyzeEr(const G: TLineGeom; Er: Double): TLineResult;
var
  Z, E, E0, ZA, EA, GapEr: Double;
  GG: TLineGeom;
begin
  Result := Default(TLineResult);
  if not ValidateGeom(G, Result.Msg) then Exit;
  case G.Structure of
    lsMicrostrip, lsEmbeddedMicrostrip:
      begin
        MicrostripHJ(G.W, G.H, G.T, Er, Result.Z0, Result.EpsEff);
        E0 := Result.EpsEff;
        if G.Structure = lsEmbeddedMicrostrip then
        begin
          { dækning med samme materiale over banens top (Brooks/Wadell-form) }
          Result.EpsEff := E0 + LayerAdd(E0, Er, Er, 0, G.Cover + G.T, G.H, KEmbed);
          if G.MaskOn then
            Result.EpsEff := Result.EpsEff + LayerAdd(E0, Er, G.MaskEr, G.Cover + G.T,
              G.Cover + G.T + G.MaskT, G.H, KEmbed);
        end
        else if G.MaskOn then
          Result.EpsEff := CoverCorrection(E0, Er, G.MaskEr, G.MaskT + G.T, G.H, KCoverMS);
        { Z0 skaleres med eps-forholdet (samme luft-kapacitans) }
        Result.Z0 := Result.Z0 * Sqrt(E0 / Result.EpsEff);
        FinishSingle(Result);
      end;
    lsStripline:
      begin
        Result.Z0 := StriplineWheeler(G.W, 2 * G.H + G.T, G.T, Er);
        Result.EpsEff := Er;
        FinishSingle(Result);
      end;
    lsAsymStripline:
      begin
        Result.Z0 := StriplineAsym(G.W, G.H, G.H2, G.T, Er);
        Result.EpsEff := Er;
        FinishSingle(Result);
      end;
    lsEdgeMicrostrip:
      begin
        if G.MaskOn then
          GapEr := 1 + (G.MaskEr - 1) * Min(1, 2 * G.MaskT / G.S)
        else
          GapEr := 1;
        CoupledMicrostripKJ(G.W, G.S, G.H, G.T, Er, GapEr, Result.Z0e, Result.Z0o,
          Result.EpsEffE, Result.EpsEffO);
        if G.MaskOn then
        begin
          ZA := Result.EpsEffE;
          EA := Result.EpsEffO;
          Result.EpsEffE := CoverCorrection(ZA, Er, G.MaskEr, G.MaskT + G.T, G.H, KCoverCMS);
          { odd mode: feltet er koncentreret i gap -> dækningen virker over gap-bredden }
          Result.EpsEffO := CoverCorrection(EA, Er, G.MaskEr, G.MaskT + G.T, G.H, KCoverCMS);
          Result.Z0e := Result.Z0e * Sqrt(ZA / Result.EpsEffE);
          Result.Z0o := Result.Z0o * Sqrt(EA / Result.EpsEffO);
        end;
        FinishDiff(Result);
      end;
    lsEdgeStripline:
      begin
        CoupledStriplineCohn(G.W, G.S, G.H, G.H2, G.T, Er, Result.Z0e, Result.Z0o);
        Result.EpsEffE := Er;
        Result.EpsEffO := Er;
        FinishDiff(Result);
      end;
    lsBroadsideStripline:
      begin
        GG := G;
        GG.Er := Er;
        Result := LineAnalyzeSolver(GG);
      end;
    lsGCPW:
      begin
        GCPWConformal(G.W, G.S, G.H, G.T, Er, Z, E);
        Result.Z0 := Z;
        Result.EpsEff := E;
        if G.MaskOn then
        begin
          Result.EpsEff := CoverCorrection(E, Er, G.MaskEr, G.MaskT + G.T, G.H, KCoverCPW);
          Result.Z0 := Z * Sqrt(E / Result.EpsEff);
        end;
        FinishSingle(Result);
      end;
  end;
  if not Result.OK and (Result.Msg = '') then
    Result.Msg := 'Geometrien ligger uden for formlens gyldighedsområde';
end;

function LineAnalyze(const G: TLineGeom): TLineResult;
begin
  Result := LineAnalyzeEr(G, G.Er);
end;

{ ================================================== feltløser-geometri }

function LineToFieldProblem(const G: TLineGeom; ErOverride: Double; out NumLines: Integer): TFSProblem;
var
  Er, Wd, Ht, Xc, Y0, Scale, X1, X2, SideW, Top: Double;

  procedure AddMaskAround(const XA, XB, YB, YT: Double);
  begin
    { konform maske: over banen og på siderne }
    FSAddDielectric(Result, FSRect(XA - G.MaskT, YB, XB + G.MaskT, YT + G.MaskT), G.MaskEr);
  end;

begin
  if ErOverride > 0 then Er := ErOverride else Er := G.Er;
  NumLines := 1;
  Scale := Max(G.W, G.H);
  case G.Structure of
    lsMicrostrip, lsEmbeddedMicrostrip, lsGCPW, lsEdgeMicrostrip:
      begin
        if G.Structure = lsEdgeMicrostrip then
          Wd := 2 * G.W + G.S
        else if G.Structure = lsGCPW then
          Wd := G.W + 2 * G.S
        else
          Wd := G.W;
        Wd := Wd + 2 * Max(25 * G.H, 6 * Wd);
        Ht := G.H + G.T + Max(25 * G.H, 6 * (Wd / 13));
        FSInit(Result, Wd, Ht, False);
        Xc := Wd / 2;
        Y0 := G.H;
        { substrat }
        if G.Structure = lsEmbeddedMicrostrip then
          FSAddDielectric(Result, FSRect(0, 0, Wd, G.H + G.T + G.Cover), Er)
        else
          FSAddDielectric(Result, FSRect(0, 0, Wd, G.H), Er);
        case G.Structure of
          lsEdgeMicrostrip:
            begin
              NumLines := 2;
              X1 := Xc - G.S / 2 - G.W;
              X2 := Xc + G.S / 2;
              if G.MaskOn then
              begin
                FSAddDielectric(Result, FSRect(0, Y0, Wd, Y0 + G.MaskT), G.MaskEr);
                AddMaskAround(X1, X1 + G.W, Y0, Y0 + G.T);
                AddMaskAround(X2, X2 + G.W, Y0, Y0 + G.T);
                { gap fyldes når masken fra begge baner mødes }
                if G.S <= 2 * G.MaskT then
                  FSAddDielectric(Result, FSRect(X1 + G.W, Y0, X2, Y0 + G.T + G.MaskT), G.MaskEr);
              end;
              FSAddConductor(Result, FSRect(X1, Y0, X1 + G.W, Y0 + G.T), 1);
              FSAddConductor(Result, FSRect(X2, Y0, X2 + G.W, Y0 + G.T), 2);
            end;
          lsGCPW:
            begin
              X1 := Xc - G.W / 2;
              SideW := Max(10 * G.H, 5 * G.W);
              if G.MaskOn then
              begin
                FSAddDielectric(Result, FSRect(0, Y0, Wd, Y0 + G.MaskT), G.MaskEr);
                AddMaskAround(X1, X1 + G.W, Y0, Y0 + G.T);
                AddMaskAround(X1 - G.S - SideW, X1 - G.S, Y0, Y0 + G.T);
                AddMaskAround(X1 + G.W + G.S, X1 + G.W + G.S + SideW, Y0, Y0 + G.T);
              end;
              FSAddConductor(Result, FSRect(X1, Y0, X1 + G.W, Y0 + G.T), 1);
              FSAddConductor(Result, FSRect(Max(0, X1 - G.S - SideW), Y0, X1 - G.S, Y0 + G.T), 0);
              FSAddConductor(Result, FSRect(X1 + G.W + G.S, Y0,
                Min(Wd, X1 + G.W + G.S + SideW), Y0 + G.T), 0);
            end;
        else
          begin
            X1 := Xc - G.W / 2;
            if G.MaskOn then
            begin
              if G.Structure = lsEmbeddedMicrostrip then
                FSAddDielectric(Result, FSRect(0, G.H + G.T + G.Cover, Wd,
                  G.H + G.T + G.Cover + G.MaskT), G.MaskEr)
              else
              begin
                FSAddDielectric(Result, FSRect(0, Y0, Wd, Y0 + G.MaskT), G.MaskEr);
                AddMaskAround(X1, X1 + G.W, Y0, Y0 + G.T);
              end;
            end;
            FSAddConductor(Result, FSRect(X1, Y0, X1 + G.W, Y0 + G.T), 1);
          end;
        end;
      end;
    lsStripline, lsAsymStripline, lsEdgeStripline:
      begin
        if G.Structure = lsStripline then Top := G.H else Top := G.H2;
        if G.Structure = lsEdgeStripline then Wd := 2 * G.W + G.S else Wd := G.W;
        Ht := G.H + G.T + Top;
        Wd := Wd + 2 * Max(8 * Ht, 3 * Wd);
        FSInit(Result, Wd, Ht, True);
        FSAddDielectric(Result, FSRect(0, 0, Wd, Ht), Er);
        Xc := Wd / 2;
        if G.Structure = lsEdgeStripline then
        begin
          NumLines := 2;
          FSAddConductor(Result, FSRect(Xc - G.S / 2 - G.W, G.H, Xc - G.S / 2, G.H + G.T), 1);
          FSAddConductor(Result, FSRect(Xc + G.S / 2, G.H, Xc + G.S / 2 + G.W, G.H + G.T), 2);
        end
        else
          FSAddConductor(Result, FSRect(Xc - G.W / 2, G.H, Xc + G.W / 2, G.H + G.T), 1);
      end;
    lsBroadsideStripline:
      begin
        NumLines := 2;
        Ht := G.H + G.T + G.H2 + G.T + G.H3;
        Wd := G.W + 2 * Max(8 * Ht, 3 * G.W);
        FSInit(Result, Wd, Ht, True);
        FSAddDielectric(Result, FSRect(0, 0, Wd, Ht), Er);
        Xc := Wd / 2;
        FSAddConductor(Result, FSRect(Xc - G.W / 2, G.H, Xc + G.W / 2, G.H + G.T), 1);
        FSAddConductor(Result, FSRect(Xc - G.W / 2, G.H + G.T + G.H2, Xc + G.W / 2,
          G.H + 2 * G.T + G.H2), 2);
      end;
  end;
  if Scale <= 0 then Exit;
end;

function LineAnalyzeSolver(const G: TLineGeom): TLineResult;
var
  P: TFSProblem;
  NL: Integer;
  FR: TFSResult;
begin
  Result := Default(TLineResult);
  if not ValidateGeom(G, Result.Msg) then Exit;
  P := LineToFieldProblem(G, G.Er, NL);
  FR := FSSolve(P, NL);
  Result.Msg := FR.Msg;
  Result.FromSolver := True;
  if not FR.OK then Exit;
  if NL = 1 then
  begin
    Result.Z0 := FR.Z0;
    Result.EpsEff := FR.EpsEff;
    FinishSingle(Result);
  end
  else
  begin
    Result.Z0e := FR.Z0e;
    Result.Z0o := FR.Z0o;
    Result.EpsEffE := FR.EpsEffE;
    Result.EpsEffO := FR.EpsEffO;
    FinishDiff(Result);
  end;
end;

{ ============================================================== syntese }

function SynthesizeWidth(const G: TLineGeom; TargetZ: Double; out W: Double): Boolean;
var
  Lo, Hi, Mid, ZLo, ZHi, ZM: Double;
  GG: TLineGeom;
  i: Integer;
  R: TLineResult;

  function ZOf(AW: Double): Double;
  begin
    GG.W := AW;
    R := LineAnalyze(GG);
    if not R.OK then Exit(NaN);
    if R.Differential then Result := R.Zdiff else Result := R.Z0;
  end;

begin
  Result := False;
  W := G.W;
  GG := G;
  Lo := Max(G.H, 1e-5) * 0.01;
  Hi := Max(G.H, 1e-5) * 40;
  if G.Structure = lsBroadsideStripline then Hi := Max(G.H, G.H2) * 10;
  ZLo := ZOf(Lo);
  ZHi := ZOf(Hi);
  if IsNan(ZLo) or IsNan(ZHi) then Exit;
  { Z falder med bredden }
  if (TargetZ > ZLo) or (TargetZ < ZHi) then Exit;
  for i := 1 to 60 do
  begin
    Mid := Sqrt(Lo * Hi);
    ZM := ZOf(Mid);
    if IsNan(ZM) then Exit;
    if ZM > TargetZ then Lo := Mid else Hi := Mid;
    if Hi / Lo < 1 + 1e-7 then Break;
    if G.Structure = lsBroadsideStripline then
      if Hi / Lo < 1 + 1e-4 then Break;
  end;
  W := Sqrt(Lo * Hi);
  Result := True;
end;

{ ============================================================ materiale }

function SkinDepth(F, Sigma: Double): Double;
begin
  if F <= 0 then Exit(Infinity);
  Result := 1 / Sqrt(Pi * F * MU0 * Sigma);
end;

function SurfaceResistance(F, Sigma: Double): Double;
begin
  Result := Sqrt(Pi * F * MU0 / Sigma);
end;

function RoughnessFactor(const G: TLineGeom; F: Double): Double;
var
  d, a: Double;
begin
  d := SkinDepth(F, G.Sigma);
  case G.Rough of
    rmHammerstad: Result := 1 + 2 / Pi * ArcTan(1.4 * Sqr(G.Rq / d));
    rmGroisse: Result := 1 + Exp(-Power(d / (2 * G.Rq), 1.6));
    rmHuray:
      begin
        a := G.HurayR;
        Result := 1 + G.HuraySR / (1 + d / a + d * d / (2 * a * a));
      end;
  else
    Result := 1;
  end;
end;

{ Djordjevic-Sarkar: eps(w) = eps_inf + d_eps/((m2-m1) ln10) * ln((w2 + jw)/(w1 + jw))
  med w1 = 2pi*1e3, w2 = 2pi*1e12 (m1 = 3, m2 = 12). Kalibreres så Er og TanD
  passer ved FRef. }
procedure DielectricAt(const G: TLineGeom; F: Double; out Er, TanD: Double);
const
  W1 = 2 * Pi * 1e3;
  W2 = 2 * Pi * 1e12;
  MDiff = 9.0;
var
  WR, W, Kd, DEps, EInf, Re, Im: Double;
begin
  if (not G.UseDS) or (G.TanD <= 0) then
  begin
    Er := G.Er;
    TanD := G.TanD;
    Exit;
  end;
  WR := 2 * Pi * G.FRef;
  W := 2 * Pi * Max(F, 1.0);
  Kd := 1 / (MDiff * Ln(10));
  { Im(ln((w2+jw)/(w1+jw))) = atan(w/w2) - atan(w/w1) (negativ) }
  DEps := G.TanD * G.Er / (Kd * (ArcTan(WR / W1) - ArcTan(WR / W2)));
  EInf := G.Er - DEps * Kd * 0.5 * Ln((W2 * W2 + WR * WR) / (W1 * W1 + WR * WR));
  Re := EInf + DEps * Kd * 0.5 * Ln((W2 * W2 + W * W) / (W1 * W1 + W * W));
  Im := DEps * Kd * (ArcTan(W / W1) - ArcTan(W / W2));
  Er := Re;
  TanD := Im / Re;
end;

{ ============================================================ Wheeler }

function AirZ(const G: TLineGeom): Double;
var
  GG: TLineGeom;
  R: TLineResult;
  P: TFSProblem;
  NL: Integer;
begin
  GG := G;
  GG.MaskOn := False;
  GG.UseDS := False;
  if G.Structure = lsBroadsideStripline then
  begin
    GG.Er := 1;
    P := LineToFieldProblem(GG, 1.0, NL);
    Exit(FSSolveAirZ0(P, NL, True));
  end;
  R := LineAnalyzeEr(GG, 1.0);
  if not R.OK then Exit(NaN);
  if R.Differential then Result := R.Z0o else Result := R.Z0;
end;

function WheelerGeomFactor(const G: TLineGeom): Double;
var
  GP, GM: TLineGeom;
  dn, Zp, Zm: Double;

  procedure Recede(var X: TLineGeom; n: Double);
  begin
    { alle ledervægge trækkes n tilbage ind i lederne }
    X.W := G.W - 2 * n;
    X.T := G.T - 2 * n;
    X.H := G.H + 2 * n;
    case G.Structure of
      lsStripline, lsAsymStripline, lsEdgeStripline:
        X.H2 := G.H2 + 2 * n;
      lsBroadsideStripline:
        begin
          X.H2 := G.H2 + 2 * n;
          X.H3 := G.H3 + 2 * n;
        end;
    end;
    if G.Structure in [lsEdgeMicrostrip, lsEdgeStripline, lsGCPW] then
      X.S := G.S + 2 * n;
    if G.Structure = lsEmbeddedMicrostrip then
      X.Cover := G.Cover + n;
  end;

begin
  if G.Structure = lsBroadsideStripline then
    dn := 0.02 * Min(G.T, G.W)
  else
    dn := 1e-3 * Min(G.T, G.W);
  GP := G;
  GM := G;
  Recede(GP, dn);
  Recede(GM, -dn);
  Zp := AirZ(GP);
  Zm := AirZ(GM);
  Result := (Zp - Zm) / (2 * dn);
  if IsNan(Result) or (Result < 0) then Result := 0;
end;

{ ============================================================ tab/sweep }

function CCoshX(const Z: Complex): Complex;
begin
  Result := (cexp(Z) + cexp(-Z)) / 2;
end;

function CSinhX(const Z: Complex): Complex;
begin
  Result := (cexp(Z) - cexp(-Z)) / 2;
end;

procedure EvalLineAt(const G: TLineGeom; const Base: TLineResult; GeomF, F: Double;
  out RPul, LPul, GPul, CPul, EpsF, Z0F, AlphaC, AlphaD, KRough: Double);
var
  ErF, TanF, Rs, Rdc, Rac, Q: Double;
  RF: TLineResult;
  Z0x: Double;
begin
  DielectricAt(G, F, ErF, TanF);
  if Abs(ErF - G.Er) > 1e-9 then
  begin
    if G.Structure = lsBroadsideStripline then
    begin
      RF := Base;
      { homogen stripline: eps_eff = eps_r(f), Z0 ~ 1/sqrt(eps_r) }
      RF.EpsEffO := ErF;
      RF.EpsEffE := ErF;
      RF.Z0o := Base.Z0o * Sqrt(G.Er / ErF);
      RF.Z0e := Base.Z0e * Sqrt(G.Er / ErF);
      RF.EpsEff := ErF;
      RF.Z0 := Base.Z0 * Sqrt(G.Er / ErF);
    end
    else
      RF := LineAnalyzeEr(G, ErF);
  end
  else
    RF := Base;
  if RF.Differential then
  begin
    EpsF := RF.EpsEffO;
    Z0x := RF.Z0o;
  end
  else
  begin
    EpsF := RF.EpsEff;
    Z0x := RF.Z0;
  end;
  { microstrip-dispersion }
  if G.Structure in [lsMicrostrip, lsEdgeMicrostrip] then
    EpsF := MicrostripDispersionKJ(G.W, G.H, ErF, EpsF, F);
  Z0F := Z0x;
  { leder }
  Rs := SurfaceResistance(Max(F, 1), G.Sigma);
  KRough := RoughnessFactor(G, Max(F, 1));
  Rac := Rs * KRough * GeomF / ETA0;
  Rdc := 1 / (G.Sigma * G.W * G.T);
  RPul := Sqrt(Rdc * Rdc + Rac * Rac);
  { dielektrikum: fyldfaktor q = (eps_eff-1)/(eps_r-1) }
  if ErF > 1.000001 then
    Q := EnsureRange((EpsF - 1) / (ErF - 1), 0, 1)
  else
    Q := 1;
  AlphaD := Pi * Max(F, 0) / C0 * Q * ErF * TanF / Sqrt(EpsF);
  AlphaC := RPul / (2 * Z0F);
  LPul := Z0F * Sqrt(EpsF) / C0;
  CPul := Sqrt(EpsF) / (Z0F * C0);
  GPul := 2 * AlphaD / Z0F;
end;

function LineLossSweep(const G: TLineGeom; Len, FMin, FMax: Double; NPts: Integer;
  Zref: Double): TLossArray;
var
  Base: TLineResult;
  GeomF, F, RPul, LPul, GPul, CPul, EpsF, Z0F, AC, AD, KR, W, Rdc, Rac, XInt: Double;
  i: Integer;
  Zs, Yp, Zc, Gam, ChG, ShG, A, B, Cc, D, Den, S21, S11: Complex;
  Zr: Double;
begin
  Result := nil;
  Base := LineAnalyze(G);
  if not Base.OK then Exit;
  if (NPts < 2) or (FMax <= FMin) or (FMin <= 0) or (Len <= 0) then Exit;
  GeomF := WheelerGeomFactor(G);
  SetLength(Result, NPts);
  Zr := Zref;
  if Base.Differential then Zr := Zref / 2;   { odd mode mod Zdiff/2 }
  for i := 0 to NPts - 1 do
  begin
    F := FMin * Power(FMax / FMin, i / (NPts - 1));
    EvalLineAt(G, Base, GeomF, F, RPul, LPul, GPul, CPul, EpsF, Z0F, AC, AD, KR);
    W := 2 * Pi * F;
    { intern induktans fra skin-effekt: X_int = R_ac (overfladeimpedans (1+j)Rs) }
    Rdc := 1 / (G.Sigma * G.W * G.T);
    Rac := Sqrt(Max(Sqr(RPul) - Sqr(Rdc), 0));
    XInt := Rac;
    Zs := Cinit(RPul, W * LPul + XInt);
    Yp := Cinit(GPul, W * CPul);
    Zc := csqrt(Zs / Yp);
    Gam := csqrt(Zs * Yp) * Len;
    ChG := CCoshX(Gam);
    ShG := CSinhX(Gam);
    A := ChG;
    B := Zc * ShG;
    Cc := ShG / Zc;
    D := ChG;
    Den := A + B / Zr + Cc * Zr + D;
    S21 := 2 / Den;
    S11 := (A + B / Zr - Cc * Zr - D) / Den;
    Result[i].F := F;
    Result[i].AlphaC := AC * 20 / Ln(10);
    Result[i].AlphaD := AD * 20 / Ln(10);
    Result[i].EpsEff := EpsF;
    Result[i].Zc := Zc;
    Result[i].Rough := KR;
    Result[i].S21dB := 20 * Log10(Max(cmod(S21), 1e-30));
    Result[i].S11dB := 20 * Log10(Max(cmod(S11), 1e-30));
    Result[i].S21Phase := carg(S21) * 180 / Pi;
  end;
end;

procedure LineRLGC(const G: TLineGeom; F: Double; out R, L, Gc, C: Double);
var
  Base: TLineResult;
  GeomF, EpsF, Z0F, AC, AD, KR, Rdc, Rac: Double;
begin
  Base := LineAnalyze(G);
  R := 0; L := 0; Gc := 0; C := 0;
  if not Base.OK then Exit;
  GeomF := WheelerGeomFactor(G);
  EvalLineAt(G, Base, GeomF, F, R, L, Gc, C, EpsF, Z0F, AC, AD, KR);
  { L inkluderer intern induktans fra skin-effekt (X_int = R_ac), så
    værdierne svarer til LineLossSweep ved frekvensen F }
  Rdc := 1 / (G.Sigma * G.W * G.T);
  Rac := Sqrt(Max(Sqr(R) - Sqr(Rdc), 0));
  if F > 0 then L := L + Rac / (2 * Pi * F);
end;

{ ============================================================ fiber weave }

function LichteneckerEr(ErGlass, ErResin, VGlass: Double): Double;
begin
  VGlass := EnsureRange(VGlass, 0, 1);
  Result := Exp(VGlass * Ln(ErGlass) + (1 - VGlass) * Ln(ErResin));
end;

function FiberWeaveSkew(const G: TLineGeom; Len, ErGlass, ErResin, VgBundle, VgGap,
  Pitch, AngleDeg: Double): TWeaveResult;
var
  RMin, RMax: TLineResult;
  Dt: Double;
begin
  Result := Default(TWeaveResult);
  Result.ErMax := LichteneckerEr(ErGlass, ErResin, Max(VgBundle, VgGap));
  Result.ErMin := LichteneckerEr(ErGlass, ErResin, Min(VgBundle, VgGap));
  RMin := LineAnalyzeEr(G, Result.ErMin);
  RMax := LineAnalyzeEr(G, Result.ErMax);
  if not (RMin.OK and RMax.OK) then Exit;
  if RMin.Differential then
  begin
    { hver bane i parret ligger over hhv. bundt og vindue -> odd mode delay
      for hver linje tilnærmes med single-ended-forholdet }
    Result.EffMin := RMin.EpsEffO;
    Result.EffMax := RMax.EpsEffO;
    Result.Z0Min := RMin.Zdiff;
    Result.Z0Max := RMax.Zdiff;
  end
  else
  begin
    Result.EffMin := RMin.EpsEff;
    Result.EffMax := RMax.EpsEff;
    Result.Z0Min := RMin.Z0;
    Result.Z0Max := RMax.Z0;
  end;
  Result.TpdMin := Sqrt(Result.EffMin) / C0;
  Result.TpdMax := Sqrt(Result.EffMax) / C0;
  Dt := Result.TpdMax - Result.TpdMin;
  Result.SkewFull := Dt * Len;
  if (AngleDeg > 0.01) and (Pitch > 0) then
  begin
    { banen krydser glasbundter med perioden pitch/sin(theta); begge baner i
      parret ser samme gennemsnit bortset fra højst en halv periode }
    Result.PeriodAlong := Pitch / Sin(DegToRad(AngleDeg));
    Result.SkewRotated := Min(Result.SkewFull, Dt * Result.PeriodAlong / 2);
  end
  else
  begin
    Result.PeriodAlong := Infinity;
    Result.SkewRotated := Result.SkewFull;
  end;
end;

{ ============================================================ serpentine }

function MeanderDesign(const G: TLineGeom; AddedLen, Amplitude, Gap: Double): TMeanderResult;
var
  GC: TLineGeom;
  RC, RS: TLineResult;
begin
  Result := Default(TMeanderResult);
  if (AddedLen <= 0) or (Amplitude <= 0) or (Gap <= 0) then Exit;
  { hvert "U" (frem og tilbage) tilføjer 2*A ekstra længde }
  Result.NumU := Ceil(AddedLen / (2 * Amplitude) - 1e-9);
  Result.AddedLength := Result.NumU * 2 * Amplitude;
  RS := LineAnalyze(G);
  if RS.OK then Result.AddedDelay := Result.AddedLength * RS.Tpd;
  Result.Footprint := Result.NumU * 2 * (G.W + Gap);
  Result.CoupledLength := Result.AddedLength;
  Result.SpacingRatio := Gap / G.H;
  { koblingsgeometri: samme bane koblet til sig selv med gap }
  GC := G;
  GC.S := Gap;
  case G.Structure of
    lsMicrostrip, lsEmbeddedMicrostrip, lsGCPW, lsEdgeMicrostrip: GC.Structure := lsEdgeMicrostrip;
  else
    GC.Structure := lsEdgeStripline;
    if G.Structure = lsStripline then GC.H2 := G.H;
  end;
  RC := LineAnalyze(GC);
  if RC.OK then
  begin
    Result.Kb := RC.Kb;
    { øvre estimat: på de koblede segmenter udbreder signalet sig med en
      blanding af even- og odd-mode hastighed; fejlen er højst halvdelen af
      forskellen over den koblede længde }
    Result.DelayErrorMax := 0.5 * Abs(RC.TpdE - RC.TpdO) * Result.CoupledLength;
  end;
end;

end.
