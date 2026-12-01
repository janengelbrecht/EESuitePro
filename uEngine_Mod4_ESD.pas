{ ============================================================================
  EE-Suite Pro  -  uEngine_Mod4_ESD.pas
  Modul 4 motor: ESD efter IEC 61000-4-2 og PCB-gnistgab.

  Kildestrøm (IEC 61000-4-2 ed. 2, bilag B - Heidler-funktioner)
  --------------------------------------------------------------
      i(t) = I1/k1 (t/t1)^n / (1 + (t/t1)^n) e^(-t/t2)
           + I2/k2 (t/t3)^n / (1 + (t/t3)^n) e^(-t/t4)
      k1 = exp(-(t1/t2) (n t2/t1)^(1/n)),  k2 = exp(-(t3/t4) (n t4/t3)^(1/n))
      @ 4 kV: I1 = 16.6 A, t1 = 1.1 ns, t2 = 2 ns, I2 = 9.3 A, t3 = 12 ns,
              t4 = 37 ns, n = 1.8;  skaleres lineært med spændingen.
  Krav (kontakt): I_pk = 3.75 A/kV, I(30 ns) = 2 A/kV, I(60 ns) = 1 A/kV,
  t_r = 0.8 ns +/- 25 %.  Niveau 1-4: 2/4/6/8 kV kontakt, 2/4/8/15 kV luft.
  Luftudladning har ingen standardiseret bølgeform - samme form skaleret med
  spændingen bruges som konservativt worst case.

  Netværk (ODE, BDF2 med Newton - stift pga. lille R_dyn)
  ------------------------------------------------------
      knude A (stik/pad, C_A) <- i_ESD(t)
      TVS-gren:  L_tvs + R_tvs  ->  knude T: C_tvs || I_tvs(v)
                 I_tvs = (|v| - V_br)/R_dyn for |v| > V_br (bidirektionel)
                 unidirektionel: forward ved v < -0.7 V
      IC-gren:   L_trace + R_s  ->  knude P (IC-ben): C_pin || I_ic(v)
                 I_ic  = (v - V_ic)/R_ic for v > V_ic, forward ved v < -0.7 V
  Analytisk spidsværdi ved TVS'en:
      V_A,pk ~ V_br + R_dyn I_pk + L_tvs (dI/dt)_max

  Gnistgab
  --------
  Paschen (se uEngine_Mod5_HV) ved barometrisk tryk i højden; spidse
  elektroder forstærker feltet med faktoren eta:  V_fyr = V_b(d) / eta.
  ============================================================================ }
unit uEngine_Mod4_ESD;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Math, Types, uEngine_Mod5_HV;

type
  TESDMode = (emContact, emAir);

  TESDInput = record
    Mode: TESDMode;
    Volt: Double;        { V }
    CA: Double;          { F, stik/pad }
    HasTVS: Boolean;
    LTvs, RTvs: Double;  { H, ohm - forbindelse til TVS }
    CTvs: Double;        { F }
    VBr: Double;         { V, TVS gennembrud (V_BR / clamp-knæ) }
    RDyn: Double;        { ohm }
    BiDir: Boolean;
    LTrace, RS: Double;  { H, ohm - fra knude A til IC-ben }
    CPin: Double;        { F }
    VIc: Double;         { V, IC's interne ESD-klampe }
    RIc: Double;         { ohm }
    VAbsMax: Double;     { V, IC's absolutte maks. på benet }
    TEnd: Double;        { s }
  end;

  TESDResult = record
    OK: Boolean;
    Msg: string;
    IPk, TPk, I30, I60, TRise, DIdtMax: Double;   { kildekontrol }
    IPkReq, I30Req, I60Req: Double;
    VAPk, VPPk, ITvsPk, IIcPk: Double;
    ETvs, EIc: Double;                           { J }
    VEstimate: Double;
    VP30: Double;                                { V på benet ved 30 ns }
    PinOK: Boolean;
    T, IEsd, VA, VP, ITvs, IIc: TDoubleDynArray;
  end;

  TSparkInput = record
    Gap: Double;         { m }
    AltitudeM: Double;
    Gamma: Double;
    Eta: Double;         { feltforstærkning, >= 1 }
    VWork: Double;       { V peak, normal drift }
    Margin: Double;      { gange V_work som ikke må tænde }
    VTarget: Double;     { V, ønsket tændspænding }
  end;

  TSparkResult = record
    OK: Boolean;
    Msg: string;
    PressKPa: Double;
    VbUniform: Double;
    VFire: Double;
    GapMinForWork: Double;  { m }
    GapForTarget: Double;   { m }
    WorkOK: Boolean;
  end;

const
  ESDModeNames: array[TESDMode] of string = ('Kontaktudladning', 'Luftudladning');
  ESDContactLevels: array[1..4] of Double = (2000, 4000, 6000, 8000);
  ESDAirLevels: array[1..4] of Double = (2000, 4000, 8000, 15000);

function HeidlerESD(T, Volt: Double): Double;
function DefaultESD: TESDInput;
function SimulateESD(const I: TESDInput): TESDResult;
function DefaultSpark: TSparkInput;
function AnalyzeSpark(const I: TSparkInput): TSparkResult;

implementation

const
  HI1 = 16.6; HT1 = 1.1e-9; HT2 = 2e-9;
  HI2 = 9.3; HT3 = 12e-9; HT4 = 37e-9;
  HN = 1.8;

var
  HK1, HK2: Double;

function HeidlerESD(T, Volt: Double): Double;
var
  a, b: Double;
begin
  if T <= 0 then Exit(0);
  a := Power(T / HT1, HN);
  b := Power(T / HT3, HN);
  Result := (HI1 / HK1 * a / (1 + a) * Exp(-T / HT2) +
    HI2 / HK2 * b / (1 + b) * Exp(-T / HT4)) * Volt / 4000;
end;

function DefaultESD: TESDInput;
begin
  Result.Mode := emContact;
  Result.Volt := 8000;
  Result.CA := 2e-12;
  Result.HasTVS := True;
  Result.LTvs := 1e-9;
  Result.RTvs := 0.05;
  Result.CTvs := 0.5e-12;
  Result.VBr := 7;
  Result.RDyn := 0.35;
  Result.BiDir := False;
  Result.LTrace := 5e-9;
  Result.RS := 0;
  Result.CPin := 5e-12;
  Result.VIc := 8;
  Result.RIc := 2;
  Result.VAbsMax := 6;
  Result.TEnd := 150e-9;
end;

function DiodeI(V, VBr, R: Double; BiDir: Boolean; out G: Double): Double;
begin
  G := 0;
  Result := 0;
  if V > VBr then
  begin
    G := 1 / R;
    Result := (V - VBr) / R;
  end
  else if BiDir and (V < -VBr) then
  begin
    G := 1 / R;
    Result := (V + VBr) / R;
  end
  else if (not BiDir) and (V < -0.7) then
  begin
    G := 1 / R;
    Result := (V + 0.7) / R;
  end;
end;

type
  TVec5 = array[0..4] of Double;
  TMat5 = array[0..4, 0..4] of Double;

function Solve5(A: TMat5; B: TVec5; out X: TVec5): Boolean;
var
  i, j, k, p: Integer;
  m, t: Double;
begin
  FillChar(X, SizeOf(X), 0);
  for k := 0 to 4 do
  begin
    p := k;
    for i := k + 1 to 4 do
      if Abs(A[i, k]) > Abs(A[p, k]) then p := i;
    if Abs(A[p, k]) < 1e-300 then Exit(False);
    if p <> k then
    begin
      for j := 0 to 4 do
      begin
        t := A[k, j]; A[k, j] := A[p, j]; A[p, j] := t;
      end;
      t := B[k]; B[k] := B[p]; B[p] := t;
    end;
    for i := k + 1 to 4 do
    begin
      m := A[i, k] / A[k, k];
      if m <> 0 then
      begin
        for j := k to 4 do A[i, j] := A[i, j] - m * A[k, j];
        B[i] := B[i] - m * B[k];
      end;
    end;
  end;
  for i := 4 downto 0 do
  begin
    t := B[i];
    for j := i + 1 to 4 do t := t - A[i, j] * X[j];
    X[i] := t / A[i, i];
  end;
  Result := True;
end;

function SimulateESD(const I: TESDInput): TESDResult;
const
  NOut = 3000;
var
  h, t, beta, gT, gP, iTv, iIc, Prev, Cur, dI, tp: Double;
  x, xn, xnm1, rhs, Fx, Gx, dx: TVec5;
  J, M: TMat5;
  NSteps, s, it, r, c, k, Every, o: Integer;
  ok: Boolean;
  e: Double;

  procedure EvalF(const X: TVec5; tt: Double; out F: TVec5; out GT, GP: Double);
  var
    ie: Double;
  begin
    ie := HeidlerESD(tt, I.Volt);
    F[0] := (ie - X[1] - X[3]) / I.CA;
    if I.HasTVS then
    begin
      F[1] := (X[0] - X[2] - I.RTvs * X[1]) / I.LTvs;
      F[2] := (X[1] - DiodeI(X[2], I.VBr, I.RDyn, I.BiDir, GT)) / I.CTvs;
    end
    else
    begin
      F[1] := 0;
      F[2] := 0;
      GT := 0;
    end;
    F[3] := (X[0] - I.RS * X[3] - X[4]) / I.LTrace;
    F[4] := (X[3] - DiodeI(X[4], I.VIc, I.RIc, False, GP)) / I.CPin;
  end;

begin
  Result := Default(TESDResult);
  if not ((I.Volt > 0) and (I.CA > 0) and (I.LTrace > 0) and (I.RS >= 0) and
    (I.CPin > 0) and (I.VIc > 0) and (I.RIc > 0) and (I.VAbsMax > 0) and
    (I.TEnd > 5e-9)) then
  begin
    Result.Msg := 'Ugyldige inddata (alle L, C og R_ic > 0)';
    Exit;
  end;
  if I.HasTVS and not ((I.LTvs > 0) and (I.RTvs >= 0) and (I.CTvs > 0) and
    (I.VBr > 0) and (I.RDyn > 0)) then
  begin
    Result.Msg := 'TVS: L, C, V_br og R_dyn skal være > 0';
    Exit;
  end;
  if I.TEnd > 2e-6 then
  begin
    Result.Msg := 'Simuleringstiden er begrænset til 2 us';
    Exit;
  end;

  { kildekontrol }
  Result.IPkReq := 3.75 * I.Volt / 1000;
  Result.I30Req := 2.0 * I.Volt / 1000;
  Result.I60Req := 1.0 * I.Volt / 1000;
  Result.IPk := 0;
  Prev := 0;
  Result.DIdtMax := 0;
  for k := 1 to 20000 do
  begin
    tp := k * 1e-12 * 5;   { 5 ps opløsning op til 100 ns }
    Cur := HeidlerESD(tp, I.Volt);
    dI := (Cur - Prev) / 5e-12;
    if dI > Result.DIdtMax then Result.DIdtMax := dI;
    if Cur > Result.IPk then
    begin
      Result.IPk := Cur;
      Result.TPk := tp;
    end;
    Prev := Cur;
  end;
  { 10-90 % stigetid }
  t := 0;
  e := NaN;
  for k := 1 to Round(Result.TPk / 1e-12) do
  begin
    Cur := HeidlerESD(k * 1e-12, I.Volt);
    if IsNan(e) and (Cur >= 0.1 * Result.IPk) then e := k * 1e-12;
    if Cur >= 0.9 * Result.IPk then
    begin
      t := k * 1e-12;
      Break;
    end;
  end;
  Result.TRise := t - e;
  Result.I30 := HeidlerESD(30e-9, I.Volt);
  Result.I60 := HeidlerESD(60e-9, I.Volt);
  if I.HasTVS then
    Result.VEstimate := I.VBr + I.RDyn * Result.IPk + I.LTvs * Result.DIdtMax
  else
    Result.VEstimate := NaN;

  { tidsintegration }
  h := 1e-12;
  NSteps := Round(I.TEnd / h);
  Every := Max(1, NSteps div NOut);
  SetLength(Result.T, NSteps div Every + 1);
  SetLength(Result.IEsd, Length(Result.T));
  SetLength(Result.VA, Length(Result.T));
  SetLength(Result.VP, Length(Result.T));
  SetLength(Result.ITvs, Length(Result.T));
  SetLength(Result.IIc, Length(Result.T));
  FillChar(x, SizeOf(x), 0);
  xnm1 := x;
  xn := x;
  o := 0;
  Result.T[0] := 0;
  Inc(o);
  Result.VP30 := NaN;
  for s := 1 to NSteps do
  begin
    t := s * h;
    if s = 1 then beta := 1 else beta := 2 / 3;
    for r := 0 to 4 do
      if s = 1 then rhs[r] := xn[r]
      else rhs[r] := 4 / 3 * xn[r] - 1 / 3 * xnm1[r];
    x := xn;
    ok := False;
    for it := 1 to 30 do
    begin
      EvalF(x, t, Fx, gT, gP);
      for r := 0 to 4 do Gx[r] := x[r] - rhs[r] - beta * h * Fx[r];
      FillChar(J, SizeOf(J), 0);
      J[0, 1] := -1 / I.CA;
      J[0, 3] := -1 / I.CA;
      if I.HasTVS then
      begin
        J[1, 0] := 1 / I.LTvs;
        J[1, 1] := -I.RTvs / I.LTvs;
        J[1, 2] := -1 / I.LTvs;
        J[2, 1] := 1 / I.CTvs;
        J[2, 2] := -gT / I.CTvs;
      end;
      J[3, 0] := 1 / I.LTrace;
      J[3, 3] := -I.RS / I.LTrace;
      J[3, 4] := -1 / I.LTrace;
      J[4, 3] := 1 / I.CPin;
      J[4, 4] := -gP / I.CPin;
      for r := 0 to 4 do
        for c := 0 to 4 do
        begin
          M[r, c] := -beta * h * J[r, c];
          if r = c then M[r, c] := M[r, c] + 1;
        end;
      for r := 0 to 4 do Gx[r] := -Gx[r];
      if not Solve5(M, Gx, dx) then Break;
      for r := 0 to 4 do x[r] := x[r] + dx[r];
      if (Abs(dx[0]) + Abs(dx[2]) + Abs(dx[4]) < 1e-9 * (1 + Abs(x[0]))) and
        (Abs(dx[1]) + Abs(dx[3]) < 1e-9 * (1 + Abs(x[1]) + Abs(x[3]))) then
      begin
        ok := True;
        Break;
      end;
    end;
    if not ok then
    begin
      Result.Msg := Format('Newton konvergerede ikke ved t = %.3g ns', [t * 1e9]);
      Exit;
    end;
    xnm1 := xn;
    xn := x;
    { måleværdier }
    iIc := DiodeI(x[4], I.VIc, I.RIc, False, gP);
    if I.HasTVS then iTv := DiodeI(x[2], I.VBr, I.RDyn, I.BiDir, gT) else iTv := 0;
    if Abs(x[0]) > Abs(Result.VAPk) then Result.VAPk := x[0];
    if Abs(x[4]) > Abs(Result.VPPk) then Result.VPPk := x[4];
    if Abs(x[1]) > Abs(Result.ITvsPk) then Result.ITvsPk := x[1];
    if Abs(iIc) > Abs(Result.IIcPk) then Result.IIcPk := iIc;
    Result.EIc := Result.EIc + x[4] * iIc * h;
    Result.ETvs := Result.ETvs + x[2] * iTv * h;
    if IsNan(Result.VP30) and (t >= 30e-9) then Result.VP30 := x[4];
    if (s mod Every = 0) and (o < Length(Result.T)) then
    begin
      Result.T[o] := t;
      Result.IEsd[o] := HeidlerESD(t, I.Volt);
      Result.VA[o] := x[0];
      Result.VP[o] := x[4];
      Result.ITvs[o] := x[1];
      Result.IIc[o] := iIc;
      Inc(o);
    end;
  end;
  SetLength(Result.T, o);
  SetLength(Result.IEsd, o);
  SetLength(Result.VA, o);
  SetLength(Result.VP, o);
  SetLength(Result.ITvs, o);
  SetLength(Result.IIc, o);
  Result.PinOK := Abs(Result.VPPk) <= I.VAbsMax;
  Result.OK := True;
end;

{ ---------------- gnistgab ---------------- }

function DefaultSpark: TSparkInput;
begin
  Result.Gap := 0.25e-3;
  Result.AltitudeM := 0;
  Result.Gamma := 0.01;
  Result.Eta := 1.5;
  Result.VWork := 50;
  Result.Margin := 2;
  Result.VTarget := 1500;
end;

function AnalyzeSpark(const I: TSparkInput): TSparkResult;
var
  A, B: Double;
begin
  Result := Default(TSparkResult);
  if not ((I.Gap > 0) and (I.AltitudeM >= 0) and (I.AltitudeM <= 20000) and
    (I.Gamma > 0) and (I.Gamma < 1) and (I.Eta >= 1) and (I.VWork >= 0) and
    (I.Margin >= 1) and (I.VTarget > 0)) then
  begin
    Result.Msg := 'Ugyldige inddata (eta >= 1, margin >= 1, 0 < gamma < 1)';
    Exit;
  end;
  PaschenConstants(pgAir, A, B);
  Result.PressKPa := PressureAtAltitude(I.AltitudeM);
  Result.VbUniform := PaschenBreakdown(pgAir, Result.PressKPa, I.Gap, I.Gamma);
  Result.VFire := Result.VbUniform / I.Eta;
  if I.VWork > 0 then
    Result.GapMinForWork := PaschenGapFor(I.VWork * I.Margin * I.Eta, A, B, I.Gamma,
      Result.PressKPa)
  else
    Result.GapMinForWork := 0;
  Result.GapForTarget := PaschenGapFor(I.VTarget * I.Eta, A, B, I.Gamma, Result.PressKPa);
  Result.WorkOK := IsInfinite(Result.VFire) or (Result.VFire > I.VWork * I.Margin);
  Result.OK := True;
end;

initialization
  HK1 := Exp(-(HT1 / HT2) * Power(HN * HT2 / HT1, 1 / HN));
  HK2 := Exp(-(HT3 / HT4) * Power(HN * HT4 / HT3, 1 / HN));

end.
