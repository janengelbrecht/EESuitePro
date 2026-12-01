{ ============================================================================
  EE-Suite Pro  -  uEngine_Mod3_Power.pas
  Modul 3 motor: RC-snubber og termisk modstandskæde.

  RC-snubber (parasitisk LC-ringning ved switch-knuden)
  ------------------------------------------------------
  * Måling (Ridley-metoden): ringefrekvens f0 uden ekstra kondensator og f1
    med en kendt ekstra kapacitans C_add parallelt:
        C_p = C_add / ((f0/f1)^2 - 1),   L_p = 1/((2 pi f0)^2 C_p)
  * Eller L_p og C_p angives direkte.
  * Z0 = sqrt(L_p/C_p),  R_s = k_R * Z0,  C_s = k_C * C_p  (typisk k_C = 3..4)
  * Tab i R_s pr. periode (opladning + afladning):  P = C_s * V^2 * f_sw
  * Tidssimulering (RK4) af et spændingsspring V gennem L_p (med serie-
    modstand r_p) ind i knuden C_p || (R_s + C_s), med og uden snubber.

  Termisk kæde
  ------------
  * Kontinuert:  T_J = T_A + P (R_JC + R_CS + R_SA)
  * Transient: Foster-netværk  Z_th(t) = SUM R_i (1 - exp(-t/tau_i))
    J-C som 4 RC-led, C-S som rent R (tau = 0), S-A med tidskonstant tau_SA.
  * Periodiske pulser (P_pk, t_p, periode T), stationær topværdi (eksakt
    for Foster-netværk):
        dT_J,pk = P_pk * SUM R_i (1 - e^(-t_p/tau_i)) / (1 - e^(-T/tau_i))
    Enkeltpuls:  dT = P_pk * SUM R_i (1 - e^(-t_p/tau_i))
  ============================================================================ }
unit uEngine_Mod3_Power;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Math, Types;

type
  TSnubberMethod = (snMeasured, snKnownLC);

  TSnubberInput = record
    Method: TSnubberMethod;
    F0, F1, CAdd: Double;      { måling }
    Lp, Cp: Double;            { direkte }
    V: Double;                 { omskiftet spænding }
    Fsw: Double;
    KR: Double;                { R_s = KR * Z0 }
    KC: Double;                { C_s = KC * C_p }
    RPar: Double;              { parasitisk serie-modstand i ringekredsen }
  end;

  TSnubberResult = record
    OK: Boolean;
    Msg: string;
    Lp, Cp, Z0, F0, Rs, Cs: Double;
    PRs: Double;               { W i snubber-modstanden }
    EPerEdge: Double;          { J pr. flanke }
    IPeak: Double;             { V/Rs }
    ZetaNo, ZetaWith: Double;  { dæmpning uden og med snubber (fra poler) }
    OvershootNo, OvershootWith: Double;   { % over V }
    T, VNo, VWith: TDoubleDynArray;
  end;

  TFosterPair = record
    R, Tau: Double;
  end;

  TThermalInput = record
    P: Double;                 { kontinuert effekt }
    TA: Double;
    TJMax: Double;
    RJC, RCS, RSA: Double;
    JC: array[0..3] of TFosterPair;   { R summeres til R_JC (normaliseres) }
    TauSA: Double;
    PPk: Double;               { pulseffekt }
    Tp: Double;                { pulsbredde }
    TPer: Double;              { periode }
  end;

  TThermalResult = record
    OK: Boolean;
    Msg: string;
    TJ, TC, TS: Double;
    RTot: Double;
    RSAReq: Double;            { krævet R_SA for T_J = T_J,max }
    PMax: Double;              { maks. kontinuert effekt }
    Duty: Double;
    PAvg: Double;
    TJPkPulse: Double;         { stationær top ved pulstog }
    TJMinPulse: Double;        { stationær bund }
    TJSingle: Double;          { enkeltpuls fra T_A }
    ZthPulse: Double;          { effektiv Z_th,JA ved pulstog }
    PPkMax: Double;            { maks. pulseffekt for T_J,max }
    Net: array of TFosterPair; { samlet J-A Foster-netværk }
  end;

const
  SnubberMethodNames: array[TSnubberMethod] of string = (
    'Måling: f0, f1 og C_add', 'Kendt L_p og C_p');

function DefaultSnubber: TSnubberInput;
function AnalyzeSnubber(const S: TSnubberInput): TSnubberResult;
function DefaultThermal: TThermalInput;
function AnalyzeThermal(const T: TThermalInput): TThermalResult;
{ Z_th(t) af netværket (enkeltpuls) }
function FosterZth(const Net: array of TFosterPair; const t: Double): Double;
{ effektiv Z_th for pulstog: Z(tp, D) = SUM R_i (1-e^-tp/tau)/(1-e^-T/tau) }
function FosterZthPulse(const Net: array of TFosterPair; const tp, D: Double): Double;
{ stationært T_J(t) over NPer perioder af pulstoget }
procedure ThermalPulseWave(const T: TThermalInput; const R: TThermalResult; NPer, NPts: Integer;
  out Time, TJ: TDoubleDynArray);

implementation

function DefaultSnubber: TSnubberInput;
begin
  Result := Default(TSnubberInput);
  Result.Method := snMeasured;
  Result.F0 := 120e6;
  Result.F1 := 60e6;
  Result.CAdd := 300e-12;
  Result.Lp := 5e-9;
  Result.Cp := 300e-12;
  Result.V := 48;
  Result.Fsw := 300e3;
  Result.KR := 1.0;
  Result.KC := 4.0;
  Result.RPar := 0.05;
end;

{ Tilstande: iL, vCp, vCs.  L di/dt = V - r i - vCp
  Cp dvCp/dt = i - (vCp - vCs)/Rs ;  Cs dvCs/dt = (vCp - vCs)/Rs }
procedure Deriv(const X: array of Double; V, L, r, Cp, Rs, Cs: Double;
  WithSnub: Boolean; var Dx: array of Double);
var
  ISn: Double;
begin
  if WithSnub then ISn := (X[1] - X[2]) / Rs else ISn := 0;
  Dx[0] := (V - r * X[0] - X[1]) / L;
  Dx[1] := (X[0] - ISn) / Cp;
  if WithSnub then Dx[2] := ISn / Cs else Dx[2] := 0;
end;

procedure Simulate(const S: TSnubberResult; V, r: Double; WithSnub: Boolean;
  const Dt: Double; N: Integer; var Wave: TDoubleDynArray);
var
  X, K1, K2, K3, K4, Tmp: array[0..2] of Double;
  i, j: Integer;
begin
  FillChar(X, SizeOf(X), 0);
  SetLength(Wave, N);
  for i := 0 to N - 1 do
  begin
    Wave[i] := X[1];
    Deriv(X, V, S.Lp, r, S.Cp, S.Rs, S.Cs, WithSnub, K1);
    for j := 0 to 2 do Tmp[j] := X[j] + 0.5 * Dt * K1[j];
    Deriv(Tmp, V, S.Lp, r, S.Cp, S.Rs, S.Cs, WithSnub, K2);
    for j := 0 to 2 do Tmp[j] := X[j] + 0.5 * Dt * K2[j];
    Deriv(Tmp, V, S.Lp, r, S.Cp, S.Rs, S.Cs, WithSnub, K3);
    for j := 0 to 2 do Tmp[j] := X[j] + Dt * K3[j];
    Deriv(Tmp, V, S.Lp, r, S.Cp, S.Rs, S.Cs, WithSnub, K4);
    for j := 0 to 2 do
      X[j] := X[j] + Dt / 6 * (K1[j] + 2 * K2[j] + 2 * K3[j] + K4[j]);
  end;
end;

{ Mindste dæmpningsforhold blandt de komplekse poler af snubber-kredsen.
  Karakteristisk polynomium (V kortsluttet):
    uden: L Cp s^2 + r Cp s + 1
    med:  L Cp Rs Cs s^3 + (L Cp + L Cs + r Cp Rs Cs) s^2 + (r Cp + r Cs + Rs Cs) s + 1
          (afledt af nodeligningerne ovenfor) }
function MinZeta(const P: array of Double): Double;
var
  a, b, c, d, x, fx, dfx, re, w2, wn: Double;
  i: Integer;
  qa, qb, qc, disc: Double;
begin
  { P = koefficienter fra højeste potens; grad 2 eller 3 }
  if Length(P) = 3 then
  begin
    a := P[0]; b := P[1]; c := P[2];
    disc := b * b - 4 * a * c;
    if disc >= 0 then Exit(1);
    Result := b / (2 * Sqrt(a * c));
    Exit;
  end;
  a := P[0]; b := P[1]; c := P[2]; d := P[3];
  { reel rod med Newton fra et negativt startpunkt (alle koefficienter > 0) }
  x := -d / c;
  for i := 1 to 200 do
  begin
    fx := ((a * x + b) * x + c) * x + d;
    dfx := (3 * a * x + 2 * b) * x + c;
    if dfx = 0 then Break;
    x := x - fx / dfx;
  end;
  { deflation: a s^2 + (b + a x) s + (c + (b + a x) x) }
  qa := a;
  qb := b + a * x;
  qc := c + qb * x;
  disc := qb * qb - 4 * qa * qc;
  if (disc >= 0) or (qc <= 0) then Exit(1);
  re := -qb / (2 * qa);
  w2 := qc / qa;
  wn := Sqrt(w2);
  Result := -re / wn;
end;

function AnalyzeSnubber(const S: TSnubberInput): TSnubberResult;
var
  Ratio, Dt, TEnd, Mx: Double;
  N, i: Integer;
begin
  Result := Default(TSnubberResult);
  if S.Method = snMeasured then
  begin
    if (S.F0 <= 0) or (S.F1 <= 0) or (S.CAdd <= 0) then
    begin
      Result.Msg := 'f0, f1 og C_add skal være > 0';
      Exit;
    end;
    if S.F1 >= S.F0 then
    begin
      Result.Msg := 'f1 (med C_add) skal være lavere end f0';
      Exit;
    end;
    Ratio := Sqr(S.F0 / S.F1);
    Result.Cp := S.CAdd / (Ratio - 1);
    Result.Lp := 1 / (Sqr(2 * Pi * S.F0) * Result.Cp);
  end
  else
  begin
    if (S.Lp <= 0) or (S.Cp <= 0) then
    begin
      Result.Msg := 'L_p og C_p skal være > 0';
      Exit;
    end;
    Result.Lp := S.Lp;
    Result.Cp := S.Cp;
  end;
  if (S.KR <= 0) or (S.KC <= 0) or (S.V <= 0) or (S.Fsw <= 0) or (S.RPar < 0) then
  begin
    Result.Msg := 'V, f_sw, k_R og k_C skal være > 0 og r_p >= 0';
    Exit;
  end;
  Result.Z0 := Sqrt(Result.Lp / Result.Cp);
  Result.F0 := 1 / (2 * Pi * Sqrt(Result.Lp * Result.Cp));
  Result.Rs := S.KR * Result.Z0;
  Result.Cs := S.KC * Result.Cp;
  Result.PRs := Result.Cs * Sqr(S.V) * S.Fsw;
  Result.EPerEdge := 0.5 * Result.Cs * Sqr(S.V);
  Result.IPeak := S.V / Result.Rs;
  with Result do
  begin
    ZetaNo := MinZeta([Lp * Cp, S.RPar * Cp, 1]);
    ZetaWith := MinZeta([Lp * Cp * Rs * Cs, Lp * Cp + Lp * Cs + S.RPar * Cp * Rs * Cs,
      S.RPar * Cp + S.RPar * Cs + Rs * Cs, 1]);
  end;
  { tidssimulering: 12 ringeperioder, 200 skridt pr. periode }
  TEnd := 12 / Result.F0;
  N := 2400;
  Dt := TEnd / N;
  { stabilitet: tidskonstant Rs*Cs*Cp/(Cs+Cp) skal opløses }
  Dt := Min(Dt, 0.2 * Result.Rs * Result.Cs * Result.Cp / (Result.Cs + Result.Cp));
  N := Min(Ceil(TEnd / Dt), 200000);
  SetLength(Result.T, N);
  for i := 0 to N - 1 do Result.T[i] := i * Dt;
  Simulate(Result, S.V, S.RPar, False, Dt, N, Result.VNo);
  Simulate(Result, S.V, S.RPar, True, Dt, N, Result.VWith);
  Mx := 0;
  for i := 0 to N - 1 do Mx := Max(Mx, Result.VNo[i]);
  Result.OvershootNo := 100 * (Mx / S.V - 1);
  Mx := 0;
  for i := 0 to N - 1 do Mx := Max(Mx, Result.VWith[i]);
  Result.OvershootWith := 100 * Max(Mx / S.V - 1, 0);
  Result.OK := True;
end;

{ ------------------------------------------------------------- termik }

function DefaultThermal: TThermalInput;
const
  Fr: array[0..3] of Double = (0.10, 0.20, 0.30, 0.40);
  Ta: array[0..3] of Double = (20e-6, 300e-6, 3e-3, 30e-3);
var
  i: Integer;
begin
  Result := Default(TThermalInput);
  Result.P := 8;
  Result.TA := 50;
  Result.TJMax := 150;
  Result.RJC := 0.8;
  Result.RCS := 0.5;
  Result.RSA := 6;
  for i := 0 to 3 do
  begin
    Result.JC[i].R := Fr[i];
    Result.JC[i].Tau := Ta[i];
  end;
  Result.TauSA := 60;
  Result.PPk := 60;
  Result.Tp := 1e-3;
  Result.TPer := 10e-3;
end;

function FosterZth(const Net: array of TFosterPair; const t: Double): Double;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to High(Net) do
    if Net[i].Tau <= 0 then
      Result := Result + Net[i].R
    else
      Result := Result + Net[i].R * (1 - Exp(-t / Net[i].Tau));
end;

function FosterZthPulse(const Net: array of TFosterPair; const tp, D: Double): Double;
var
  i: Integer;
  T: Double;
begin
  if D <= 0 then Exit(FosterZth(Net, tp));
  if D >= 1 then
  begin
    Result := 0;
    for i := 0 to High(Net) do Result := Result + Net[i].R;
    Exit;
  end;
  T := tp / D;
  Result := 0;
  for i := 0 to High(Net) do
    if Net[i].Tau <= 0 then
      Result := Result + Net[i].R
    else
      Result := Result + Net[i].R * (1 - Exp(-tp / Net[i].Tau)) / (1 - Exp(-T / Net[i].Tau));
end;

function AnalyzeThermal(const T: TThermalInput): TThermalResult;
var
  i: Integer;
  SumF, Zmin: Double;
begin
  Result := Default(TThermalResult);
  if (T.RJC < 0) or (T.RCS < 0) or (T.RSA < 0) or (T.P < 0) then
  begin
    Result.Msg := 'Termiske modstande og effekt må ikke være negative';
    Exit;
  end;
  if T.TJMax <= T.TA then
  begin
    Result.Msg := 'T_J,max skal være højere end T_A';
    Exit;
  end;
  SumF := 0;
  for i := 0 to 3 do
  begin
    if (T.JC[i].R < 0) or (T.JC[i].Tau <= 0) then
    begin
      Result.Msg := 'Foster-led: R >= 0 og tau > 0 kræves';
      Exit;
    end;
    SumF := SumF + T.JC[i].R;
  end;
  if SumF <= 0 then
  begin
    Result.Msg := 'Mindst ét Foster-led skal have R > 0';
    Exit;
  end;
  if (T.Tp <= 0) or (T.TPer < T.Tp) or (T.TauSA < 0) or (T.PPk < 0) then
  begin
    Result.Msg := 'Puls: 0 < t_p <= T, P_pk >= 0, tau_SA >= 0';
    Exit;
  end;
  { samlet netværk: J-C (normaliseret til R_JC), C-S, S-A }
  SetLength(Result.Net, 6);
  for i := 0 to 3 do
  begin
    Result.Net[i].R := T.JC[i].R / SumF * T.RJC;
    Result.Net[i].Tau := T.JC[i].Tau;
  end;
  Result.Net[4].R := T.RCS;
  Result.Net[4].Tau := 0;
  Result.Net[5].R := T.RSA;
  Result.Net[5].Tau := T.TauSA;
  Result.RTot := T.RJC + T.RCS + T.RSA;
  Result.TJ := T.TA + T.P * Result.RTot;
  Result.TS := T.TA + T.P * T.RSA;
  Result.TC := Result.TS + T.P * T.RCS;
  if T.P > 0 then
    Result.RSAReq := (T.TJMax - T.TA) / T.P - T.RJC - T.RCS
  else
    Result.RSAReq := Infinity;
  if Result.RTot > 0 then Result.PMax := (T.TJMax - T.TA) / Result.RTot
  else Result.PMax := Infinity;
  Result.Duty := T.Tp / T.TPer;
  Result.PAvg := T.PPk * Result.Duty;
  Result.ZthPulse := FosterZthPulse(Result.Net, T.Tp, Result.Duty);
  Result.TJPkPulse := T.TA + T.PPk * Result.ZthPulse;
  { bund = top minus afkøling: hvert led falder med e^(-(T-tp)/tau) }
  Zmin := 0;
  for i := 0 to High(Result.Net) do
    if Result.Net[i].Tau <= 0 then
      Zmin := Zmin + 0   { rent R: nul i pausen }
    else
      Zmin := Zmin + Result.Net[i].R * (1 - Exp(-T.Tp / Result.Net[i].Tau)) /
        (1 - Exp(-T.TPer / Result.Net[i].Tau)) * Exp(-(T.TPer - T.Tp) / Result.Net[i].Tau);
  Result.TJMinPulse := T.TA + T.PPk * Zmin;
  Result.TJSingle := T.TA + T.PPk * FosterZth(Result.Net, T.Tp);
  if Result.ZthPulse > 0 then
    Result.PPkMax := (T.TJMax - T.TA) / Result.ZthPulse
  else
    Result.PPkMax := Infinity;
  Result.OK := True;
end;

procedure ThermalPulseWave(const T: TThermalInput; const R: TThermalResult; NPer, NPts: Integer;
  out Time, TJ: TDoubleDynArray);
var
  i, k: Integer;
  Tm, Ph, Sum, T0, TPk, Tau, Rk: Double;
begin
  SetLength(Time, NPts);
  SetLength(TJ, NPts);
  for i := 0 to NPts - 1 do
  begin
    Tm := NPer * T.TPer * i / (NPts - 1);
    Ph := Tm - Floor(Tm / T.TPer) * T.TPer;
    if i = NPts - 1 then Ph := T.TPer;
    Sum := 0;
    for k := 0 to High(R.Net) do
    begin
      Rk := R.Net[k].R * T.PPk;
      Tau := R.Net[k].Tau;
      if Tau <= 0 then
      begin
        if Ph < T.Tp then Sum := Sum + Rk;
        Continue;
      end;
      { stationær periodisk løsning for ét RC-led }
      TPk := Rk * (1 - Exp(-T.Tp / Tau)) / (1 - Exp(-T.TPer / Tau));
      T0 := TPk * Exp(-(T.TPer - T.Tp) / Tau);
      if Ph < T.Tp then
        Sum := Sum + Rk + (T0 - Rk) * Exp(-Ph / Tau)
      else
        Sum := Sum + TPk * Exp(-(Ph - T.Tp) / Tau);
    end;
    Time[i] := Tm;
    TJ[i] := T.TA + Sum;
  end;
end;

end.
