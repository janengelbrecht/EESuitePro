{ ============================================================================
  EE-Suite Pro  -  uEngine_Mod11_Battery.pas
  Modul 11 motor: batteri, energy harvesting og lavenergi-budget.
  Ingen LCL-afhængighed.

  Strømprofil og batterilevetid
  -----------------------------
    Hver driftstilstand k har strøm I_k, varighed t_k og interval T_k
    (tilstanden udføres én gang pr. T_k). Ledetid d_k = t_k/T_k.
    Én tilstand må have interval 0: grundtilstanden (typisk deep sleep),
    som fylder den resterende tid: d_0 = 1 - Σ d_k.
      I_last,avg = Σ I_k·d_k
    Batteristrøm:  lineær regulator   I_bat = I_last + I_Q
                   switch-regulator   I_bat = I_last·V_last/(η·V_bat) + I_Q
    Kapacitet:  Q_0 = C_nom·N_p·k_T(T)·(1 - reserve)
      k_T = temperaturfaktor (stykvis lineær tabel pr. kemi, typiske
      datablad-værdier ved lav belastning, C/20 - C/5).
    Selvafladning proportional med restladningen (Arrhenius: fordobling
    pr. 10 K over 20 °C):
      dQ/dt = -I_bat - λ·Q,  λ = -ln(1 - s_md)/730 h · 2^((T-20)/10)
      Q(t) = (Q_0 + I/λ)·e^(-λt) - I/λ
      t_liv = ln(1 + λ·Q_0/I)/λ    (λ → 0:  t_liv = Q_0/I)

  Pulslast og peak-shaving
  ------------------------
    Batteri V_oc med R_int, kondensator C med ESR parallelt med lasten.
    Lasttrin ΔI fra hvile (V_0 = V_oc - I_hvile·R_int):
      ΔV(t) = ΔI·[R_p + (R_int - R_p)·(1 - e^(-t/τ))],
      R_p = R_int ∥ ESR,  τ = C·(R_int + ESR)
    Krav ΔV(t_puls) ≤ V_0 - V_brownout giver
      ESR_max (hvis t → 0) og C_min = τ_min/(R_int + ESR),
      τ_min = -t_puls/ln(1 - x),  x = (M/ΔI - R_p)/(R_int - R_p)
    Kondensatorens tolerance lægges til: C_nom ≥ C_min/(1 - tol).
    Periodisk stationær tilstand findes ved eksakt stykvis-eksponentiel
    simulering over flere perioder.

  Opladning, NTC (JEITA) og UVLO
  ------------------------------
    R_prog = K/I_lad (K fra ladeIC'ens datablad, f.eks. MCP73831: 1000 V).
    TS-deler: R_T1 fra V_ref til TS, R_T2 ∥ NTC fra TS til GND.
      a = 1/k - 1 (k = V_TS/V_ref);  R_T1 = (a_k - a_v)/(1/R_k - 1/R_v)
      1/R_T2 = a_k/R_T1 - 1/R_k     (k = kold grænse, v = varm grænse)
    UVLO, komparator med feedback-modstand R3 fra udgangen (push-pull V_OH):
      G3 = (V_start - V_stop)·G1/V_OH,  G2 = (V_start - V_ref)·G1/V_ref - G3
    UVLO, EN-ben med hysterese-strøm I_hys:
      R1 = (V_start - V_stop)/I_hys
      kilde når aktiv:  R2 = R1·V_th/(V_start - V_th)
      dræn når inaktiv: R2 = R1·V_th/(V_stop - V_th)
  ============================================================================ }
unit uEngine_Mod11_Battery;

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}

interface

uses
  SysUtils, Math, Types, uCore_ESeries, uCore_WorstCase;

const
  MaxProfileModes = 10;
  ChemistryCount = 5;

type
  TChemistry = (chLiIon, chLiFePO4, chLiSOCl2, chNiMH, chAlkaline);
  TRegKind = (rkLinear, rkSwitch);

  TChemData = record
    Name: string;
    VNom: Double;            { pr. celle [V] }
    VCut: Double;            { afladet [V] }
    SelfPctMonth: Double;    { selvafladning ved 20 °C [%/måned] }
    TMin, TMax: Double;      { driftsområde [°C] }
  end;

  TProfileMode = record
    Name: string;
    I: Double;               { [A] ved V_last }
    T: Double;               { varighed [s] }
    Interval: Double;        { [s], 0 = grundtilstand }
  end;

  TProfileInput = record
    Modes: array of TProfileMode;
    Chem: TChemistry;
    CNom: Double;            { [Ah] pr. celle }
    NSeries, NParallel: Integer;
    TempC: Double;
    SelfPctMonth: Double;    { [%/måned] ved 20 °C }
    ReservePct: Double;      { ældning/reserve [%] }
    Reg: TRegKind;
    VLoad: Double;           { lastens forsyning [V] }
    Eff: Double;             { switch-regulatorens η (0..1) }
    IQ: Double;              { regulatorens hvilestrøm [A] }
  end;

  TProfileResult = record
    OK: Boolean;
    Msg: string;
    N: Integer;
    Duty: TDoubleDynArray;         { ledetid pr. tilstand }
    IAvgMode: TDoubleDynArray;     { bidrag til I_last,avg [A] }
    Share: TDoubleDynArray;        { andel af ladningen [%] }
    EEvent: TDoubleDynArray;       { energi pr. udførelse (batteriside) [J] }
    BaseIndex: Integer;            { -1 = ingen grundtilstand }
    BaseDuty: Double;
    ILoadAvg: Double;
    IBatAvg: Double;
    VBat: Double;
    TCycle: Double;                { længste interval [s] }
    ECycle: Double;                { energi pr. cyklus [J] }
    PAvg: Double;                  { gennemsnitseffekt fra batteriet [W] }
    KTemp: Double;
    TempOK: Boolean;
    Q0: Double;                    { brugbar ladning [Ah] }
    Lambda: Double;                { selvafladning [1/h] }
    LifeH: Double;
    LifeNoSelfH: Double;
    SelfLossAh: Double;
    ShelfLifeH: Double;            { tid til 80 % ved hvile (kun selvafladning) }
    TPlot, QPlot: TDoubleDynArray; { restladning [Ah] over tid [h] }
  end;

  TPulseInput = record
    VOC: Double;
    RInt: Double;
    IBase: Double;           { hvilestrøm inkl. kondensatorens læk [A] }
    IPeak: Double;           { ekstra strøm i pulsen [A] }
    TPulse: Double;
    Period: Double;
    VBrownout: Double;
    ESR: Double;             { kondensatorens ESR [Ω] }
    TolPct: Double;          { kapacitets-tolerance (minus) [%] }
    CUser: Double;           { valgt C, 0 = anbefalet }
    Series: TESeries;        { E-serie til anbefalet C }
  end;

  TPulseResult = record
    OK: Boolean;
    Msg: string;
    V0: Double;
    DropNoCap: Double;
    VMinNoCap: Double;
    NeedCap: Boolean;
    ESRMax: Double;
    CMin: Double;
    CRec: Double;            { anbefalet nominel værdi (E-serie) }
    CUsed: Double;           { nominel værdi i simuleringen }
    CSim: Double;            { minimumsværdi (tolerance) i simuleringen }
    Tau: Double;
    VMin: Double;            { stationær minimumsspænding med kondensator }
    Margin: Double;          { V_min - V_brownout }
    IBatPeak: Double;        { batteriets spidsstrøm med kondensator }
    IBatPeakNoCap: Double;
    RecoveryOK: Boolean;     { (T - t_puls) ≥ 5τ }
    ECapPulse: Double;       { energi leveret af kondensatoren pr. puls [J] }
    TView: Double;           { relevant tidsvindue til plot (puls + genopladning) [s] }
    T, V, VNoCap, IBat: TDoubleDynArray;
  end;

  TChargerKind = (ckMCP73831, ckTP4056, ckLTC4054, ckBQ2407x, ckCustom);
  TUVLOMethod = (umComparator, umHystSource, umHystSink);

  TChargeInput = record
    Charger: TChargerKind;
    K: Double;               { I = K/R_prog [V eller A·Ω] }
    ICharge: Double;         { ønsket ladestrøm [A] }
    VIn: Double;             { ladeIC'ens forsyning [V] }
    VBatLow: Double;         { batterispænding ved CC-start [V] }
    RthJA: Double;
    TAmb: Double;
    RSeries: TESeries;
    { NTC }
    R25: Double;
    Beta: Double;
    TJ: array[0..3] of Double;      { JEITA-temperaturer [°C] }
    KJ: array[0..3] of Double;      { ladeIC'ens tærskler V_TS/V_ref [0..1] }
    { UVLO }
    Method: TUVLOMethod;
    VStart, VStop: Double;
    VRef: Double;            { komparatorens reference / EN-tærskel [V] }
    VOH: Double;             { komparatorens høje udgang [V] }
    IHyst: Double;           { [A] }
    R1Target: Double;        { komparator: ønsket R1 [Ω] }
    RTolPct: Double;
    VRefTolPct: Double;
    IHystTolPct: Double;     { EN-benets hysteresestrøm [%] }
    WC: TWCSettings;         { fælles TK og temperaturområde }
  end;

  TChargeResult = record
    OK: Boolean;
    Msg: string;
    RProgIdeal, RProg, IActual: Double;
    PCharger, TJCharger: Double;
    NTCOK: Boolean;
    NTCMsg: string;
    RT1Ideal, RT2Ideal: Double;     { RT2 = +∞ hvis ikke nødvendig }
    RT1, RT2: Double;
    RNTC: array[0..3] of Double;    { NTC ved JEITA-temperaturerne }
    KIdeal: array[0..3] of Double;  { V_TS/V_ref ved de valgte R_T ved TJ[i] }
    TTrip: array[0..3] of Double;   { faktiske skiftetemperaturer [°C] }
    UVOK: Boolean;
    UVMsg: string;
    R1Ideal, R2Ideal, R3Ideal: Double;
    R1, R2, R3: Double;             { R3 = NaN for EN-metoden }
    VStartAct, VStopAct: Double;
    VStartMin, VStartMax, VStopMin, VStopMax: Double;
    IDiv: Double;                   { delerstrøm ved V_start }
    UVVars: TWCVarArray;            { worst-case-variabler (R, V_ref, I_hys) }
    UVWStart, UVWStop: TWCResult;
    TSweep, KSweep: TDoubleDynArray;
  end;

const
  Chemistries: array[TChemistry] of TChemData = (
    (Name: 'Li-ion (NMC/LCO)'; VNom: 3.7; VCut: 3.0; SelfPctMonth: 2.0; TMin: -20; TMax: 60),
    (Name: 'LiFePO4'; VNom: 3.2; VCut: 2.5; SelfPctMonth: 2.5; TMin: -20; TMax: 60),
    (Name: 'Li-SOCl2 (bobbin)'; VNom: 3.6; VCut: 3.0; SelfPctMonth: 0.083; TMin: -55; TMax: 85),
    (Name: 'NiMH (standard)'; VNom: 1.2; VCut: 1.0; SelfPctMonth: 20.0; TMin: -20; TMax: 50),
    (Name: 'Alkaline (Zn-MnO2)'; VNom: 1.5; VCut: 0.9; SelfPctMonth: 0.25; TMin: -20; TMax: 55)
  );
  ChargerNames: array[TChargerKind] of string = ('MCP73831/2 (K = 1000 V)',
    'TP4056 (K = 1200 V)', 'LTC4054 (K = 1000 V)', 'bq2407x (K_ISET = 890 AΩ)',
    'Brugerdefineret K');
  ChargerK: array[TChargerKind] of Double = (1000, 1200, 1000, 890, 1000);
  UVLOMethodNames: array[TUVLOMethod] of string = ('Komparator + feedback-R (3 R)',
    'EN-ben, I_hys kilde når aktiv', 'EN-ben, I_hys dræn når inaktiv');

function TempFactor(C: TChemistry; TempC: Double): Double;
function DefaultProfile: TProfileInput;
function AnalyzeProfile(const I: TProfileInput): TProfileResult;
function DefaultPulse: TPulseInput;
function AnalyzePulse(const I: TPulseInput): TPulseResult;
function DefaultCharge: TChargeInput;
function AnalyzeCharge(const I: TChargeInput): TChargeResult;
function NTCRes(R25, Beta, TempC: Double): Double;
function NTCTemp(R25, Beta, R: Double): Double;

implementation

const
  HoursPerMonth = 730.0;
  { temperaturtabeller: kapacitetsfaktor ved lav belastning (typiske datablade) }
  TPts: array[0..6] of Double = (-40, -20, 0, 25, 45, 60, 85);
  KPts: array[TChemistry, 0..6] of Double = (
    (0.30, 0.60, 0.85, 1.00, 1.00, 0.95, 0.85),   { Li-ion }
    (0.25, 0.55, 0.85, 1.00, 1.00, 0.97, 0.90),   { LiFePO4 }
    (0.55, 0.80, 0.93, 1.00, 1.00, 0.95, 0.85),   { Li-SOCl2 }
    (0.20, 0.50, 0.80, 1.00, 0.95, 0.85, 0.70),   { NiMH }
    (0.05, 0.25, 0.65, 1.00, 1.00, 0.95, 0.80)    { Alkaline }
  );

function Fin(const X: Double): Boolean; inline;
begin
  Result := not (IsNan(X) or IsInfinite(X));
end;

function SafeExp(X: Double): Double;
begin
  if X > 600 then X := 600;
  if X < -600 then X := -600;
  Result := Exp(X);
end;

function Par(A, B: Double): Double;
begin
  if IsInfinite(A) then Exit(B);
  if IsInfinite(B) then Exit(A);
  if A + B <= 0 then Exit(0);
  Result := A * B / (A + B);
end;

function TempFactor(C: TChemistry; TempC: Double): Double;
var
  k: Integer;
  f: Double;
begin
  if TempC <= TPts[0] then Exit(KPts[C, 0]);
  if TempC >= TPts[High(TPts)] then Exit(KPts[C, High(TPts)]);
  k := 0;
  while (k < High(TPts) - 1) and (TempC > TPts[k + 1]) do Inc(k);
  f := (TempC - TPts[k]) / (TPts[k + 1] - TPts[k]);
  Result := KPts[C, k] + f * (KPts[C, k + 1] - KPts[C, k]);
end;

{ ============================================================ profil == }

function DefaultProfile: TProfileInput;

  procedure Add(const N: string; Cur, Dur, Intv: Double);
  begin
    SetLength(Result.Modes, Length(Result.Modes) + 1);
    Result.Modes[High(Result.Modes)].Name := N;
    Result.Modes[High(Result.Modes)].I := Cur;
    Result.Modes[High(Result.Modes)].T := Dur;
    Result.Modes[High(Result.Modes)].Interval := Intv;
  end;

begin
  Result := Default(TProfileInput);
  Result.Modes := nil;
  Add('Deep sleep', 2.5e-6, 0, 0);
  Add('Sensor-måling', 1.2e-3, 50e-3, 60);
  Add('MCU-behandling', 4e-3, 20e-3, 60);
  Add('BLE-advertising', 8e-3, 3e-3, 1);
  Add('LoRa TX (14 dBm)', 45e-3, 400e-3, 900);
  Result.Chem := chLiSOCl2;
  Result.CNom := 2.6;
  Result.NSeries := 1;
  Result.NParallel := 1;
  Result.TempC := 0;
  Result.SelfPctMonth := Chemistries[chLiSOCl2].SelfPctMonth;
  Result.ReservePct := 10;
  Result.Reg := rkLinear;
  Result.VLoad := 3.3;
  Result.Eff := 0.9;
  Result.IQ := 1e-6;
end;

function AnalyzeProfile(const I: TProfileInput): TProfileResult;
var
  R: TProfileResult;
  k, NBase, M: Integer;
  SumD, IL, s, Ib, Q, t, TEnd: Double;
begin
  R := Default(TProfileResult);
  R.OK := False;
  R.BaseIndex := -1;
  R.N := Length(I.Modes);
  if (R.N < 1) or (R.N > MaxProfileModes) then
  begin
    R.Msg := Format('Profilen skal have 1 til %d tilstande.', [MaxProfileModes]);
    Exit(R);
  end;
  if not (Fin(I.CNom) and Fin(I.TempC) and Fin(I.SelfPctMonth) and Fin(I.ReservePct) and
    Fin(I.VLoad) and Fin(I.Eff) and Fin(I.IQ)) then
  begin
    R.Msg := 'Ugyldigt tal i indtastningen.';
    Exit(R);
  end;
  if (I.CNom <= 0) or (I.NSeries < 1) or (I.NParallel < 1) or (I.NSeries > 100) or
    (I.NParallel > 100) or (I.SelfPctMonth < 0) or (I.SelfPctMonth >= 100) or
    (I.ReservePct < 0) or (I.ReservePct >= 100) or (I.IQ < 0) or (I.TempC < -60) or
    (I.TempC > 125) then
  begin
    R.Msg := 'Kræver C_nom > 0, 1-100 celler i serie/parallel, 0 ≤ selvafladning < 100 %/md., ' +
      '0 ≤ reserve < 100 %, I_Q ≥ 0 og -60 °C ≤ T ≤ 125 °C.';
    Exit(R);
  end;
  if (I.Reg = rkSwitch) and ((I.Eff <= 0) or (I.Eff > 1) or (I.VLoad <= 0)) then
  begin
    R.Msg := 'Switch-regulator kræver 0 < η ≤ 1 og V_last > 0.';
    Exit(R);
  end;
  SetLength(R.Duty, R.N);
  SetLength(R.IAvgMode, R.N);
  SetLength(R.Share, R.N);
  SetLength(R.EEvent, R.N);
  NBase := 0;
  SumD := 0;
  R.TCycle := 0;
  for k := 0 to R.N - 1 do
  begin
    if not (Fin(I.Modes[k].I) and Fin(I.Modes[k].T) and Fin(I.Modes[k].Interval)) or
      (I.Modes[k].I < 0) or (I.Modes[k].T < 0) or (I.Modes[k].Interval < 0) then
    begin
      R.Msg := Format('Tilstand %d (%s): strøm, varighed og interval skal være ≥ 0.',
        [k + 1, I.Modes[k].Name]);
      Exit(R);
    end;
    if I.Modes[k].Interval = 0 then
    begin
      Inc(NBase);
      R.BaseIndex := k;
    end
    else
    begin
      if I.Modes[k].T > I.Modes[k].Interval then
      begin
        R.Msg := Format('Tilstand %d (%s): varigheden er længere end intervallet.',
          [k + 1, I.Modes[k].Name]);
        Exit(R);
      end;
      R.Duty[k] := I.Modes[k].T / I.Modes[k].Interval;
      SumD := SumD + R.Duty[k];
      R.TCycle := Max(R.TCycle, I.Modes[k].Interval);
    end;
  end;
  if NBase > 1 then
  begin
    R.Msg := 'Kun én tilstand må have interval 0 (grundtilstanden, f.eks. deep sleep).';
    Exit(R);
  end;
  if SumD > 1 + 1e-12 then
  begin
    R.Msg := Format('Tilstandene fylder %.1f %% af tiden (> 100 %%).', [SumD * 100]);
    Exit(R);
  end;
  R.BaseDuty := Max(0, 1 - SumD);
  if R.BaseIndex >= 0 then R.Duty[R.BaseIndex] := R.BaseDuty;
  if R.TCycle = 0 then R.TCycle := 1;
  R.VBat := Chemistries[I.Chem].VNom * I.NSeries;
  IL := 0;
  for k := 0 to R.N - 1 do
  begin
    R.IAvgMode[k] := I.Modes[k].I * R.Duty[k];
    IL := IL + R.IAvgMode[k];
  end;
  R.ILoadAvg := IL;
  { batteriside: regulatorens omsætning }
  if I.Reg = rkSwitch then s := I.VLoad / (I.Eff * R.VBat) else s := 1;
  R.IBatAvg := IL * s + I.IQ;
  for k := 0 to R.N - 1 do
  begin
    if R.IBatAvg > 0 then R.Share[k] := 100 * R.IAvgMode[k] * s / R.IBatAvg
    else R.Share[k] := 0;
    if k = R.BaseIndex then
      R.EEvent[k] := R.VBat * I.Modes[k].I * s * R.BaseDuty * R.TCycle
    else
      R.EEvent[k] := R.VBat * I.Modes[k].I * s * I.Modes[k].T;
  end;
  R.ECycle := R.VBat * R.IBatAvg * R.TCycle;
  R.PAvg := R.VBat * R.IBatAvg;
  R.KTemp := TempFactor(I.Chem, I.TempC);
  R.TempOK := (I.TempC >= Chemistries[I.Chem].TMin) and (I.TempC <= Chemistries[I.Chem].TMax);
  R.Q0 := I.CNom * I.NParallel * R.KTemp * (1 - I.ReservePct / 100);
  R.Lambda := -Ln(1 - I.SelfPctMonth / 100) / HoursPerMonth * Power(2, (I.TempC - 20) / 10);
  Ib := R.IBatAvg;
  if Ib > 0 then R.LifeNoSelfH := R.Q0 / Ib else R.LifeNoSelfH := Infinity;
  if R.Lambda > 0 then
  begin
    R.ShelfLifeH := Ln(1 / 0.8) / R.Lambda;
    if Ib > 0 then R.LifeH := LnXP1(R.Lambda * R.Q0 / Ib) / R.Lambda
    else R.LifeH := Infinity;
  end
  else
  begin
    R.ShelfLifeH := Infinity;
    R.LifeH := R.LifeNoSelfH;
  end;
  if Fin(R.LifeH) then R.SelfLossAh := Max(0, R.Q0 - Ib * R.LifeH) else R.SelfLossAh := NaN;
  { restladning over tid }
  if Fin(R.LifeH) then TEnd := R.LifeH * 1.05
  else if Fin(R.ShelfLifeH) then TEnd := R.ShelfLifeH * 3
  else TEnd := 10 * 8760;
  M := 200;
  SetLength(R.TPlot, M + 1);
  SetLength(R.QPlot, M + 1);
  for k := 0 to M do
  begin
    t := TEnd * k / M;
    if R.Lambda > 0 then
      Q := (R.Q0 + Ib / R.Lambda) * SafeExp(-R.Lambda * t) - Ib / R.Lambda
    else
      Q := R.Q0 - Ib * t;
    R.TPlot[k] := t;
    R.QPlot[k] := Max(Q, 0);
  end;
  R.OK := True;
  Result := R;
end;

{ ============================================================== puls == }

function DefaultPulse: TPulseInput;
begin
  Result := Default(TPulseInput);
  Result.VOC := 3.3;
  Result.RInt := 15;
  Result.IBase := 50e-6;
  Result.IPeak := 120e-3;
  Result.TPulse := 2e-3;
  Result.Period := 1;
  Result.VBrownout := 2.4;
  Result.ESR := 0.1;
  Result.TolPct := 20;
  Result.CUser := 0;
  Result.Series := esE6;
end;

{ eksakt stykvis-eksponentiel simulering; returnerer V_min i sidste periode }
procedure SimPulse(const I: TPulseInput; C: Double; NPer, NPts: Integer;
  out VMin, IBatMax, ECap: Double; var T, V, IB: TDoubleDynArray; Store: Boolean);
var
  p, k, Idx: Integer;
  Vc, Tau, dt, Cur, Vinf, Vn, tt, Rb, Rc, TOff, VcStart: Double;
  Last: Boolean;

  procedure Step(Len, ICur: Double; Pts: Integer);
  var
    j: Integer;
    h: Double;
  begin
    h := Len / Pts;
    for j := 1 to Pts do
    begin
      Vinf := I.VOC - ICur * Rb;
      if C > 0 then Vc := Vinf + (Vc - Vinf) * SafeExp(-h / Tau) else Vc := Vinf;
      tt := tt + h;
      if C > 0 then Vn := (I.VOC * Rc + Vc * Rb - ICur * Rb * Rc) / (Rb + Rc)
      else Vn := I.VOC - ICur * Rb;
      if Last then
      begin
        VMin := Min(VMin, Vn);
        IBatMax := Max(IBatMax, (I.VOC - Vn) / Rb);
        if Store and (Idx < Length(T)) then
        begin
          T[Idx] := tt;
          V[Idx] := Vn;
          IB[Idx] := (I.VOC - Vn) / Rb;
          Inc(Idx);
        end;
      end;
    end;
  end;

begin
  Rb := I.RInt;
  Rc := Max(I.ESR, 1e-9);
  Tau := C * (Rb + Rc);
  Vc := I.VOC - I.IBase * Rb;
  if Store then
  begin
    SetLength(T, 2 * Max(NPts div 2, 1) + 24);
    SetLength(V, Length(T));
    SetLength(IB, Length(T));
  end;
  VMin := Infinity;
  IBatMax := 0;
  ECap := 0;
  Idx := 0;
  tt := 0;
  TOff := I.Period - I.TPulse;
  for p := 1 to NPer do
  begin
    Last := p = NPer;
    if Last then
    begin
      tt := 0;
      if Store and (Length(T) > 0) then
      begin
        Vn := Vc;
        if C <= 0 then Vn := I.VOC - I.IBase * Rb;
        T[0] := 0;
        V[0] := Vn;
        IB[0] := (I.VOC - Vn) / Rb;
        Idx := 1;
      end;
    end;
    VcStart := Vc;
    Cur := I.IBase + I.IPeak;
    { pulsen: fin opløsning; pausen: grov (eksponentiel opdatering er eksakt) }
    Step(I.TPulse, Cur, Max(NPts div 2, 1));
    if Last and (C > 0) then ECap := 0.5 * C * (Sqr(VcStart) - Sqr(Vc));
    { pausen: fin opløsning over genopladningen, grov for resten }
    dt := Min(TOff, Max(5 * I.TPulse, 6 * Tau));
    if dt > 0 then Step(dt, I.IBase, Max(NPts div 2, 1));
    if TOff - dt > 0 then Step(TOff - dt, I.IBase, 20);
  end;
  if not Store then Exit;
  k := Idx;
  SetLength(T, k);
  SetLength(V, k);
  SetLength(IB, k);
end;

function AnalyzePulse(const I: TPulseInput): TPulseResult;
var
  R: TPulseResult;
  M, Rp, x, dI, TauMin, d1, d2, d3: Double;
  NPer, j: Integer;
  Dummy1, Dummy2, Dummy3: TDoubleDynArray;
begin
  R := Default(TPulseResult);
  R.OK := False;
  if not (Fin(I.VOC) and Fin(I.RInt) and Fin(I.IBase) and Fin(I.IPeak) and Fin(I.TPulse) and
    Fin(I.Period) and Fin(I.VBrownout) and Fin(I.ESR) and Fin(I.TolPct) and Fin(I.CUser)) then
  begin
    R.Msg := 'Ugyldigt tal i indtastningen.';
    Exit(R);
  end;
  if (I.VOC <= 0) or (I.RInt <= 0) or (I.IBase < 0) or (I.IPeak <= 0) or (I.TPulse <= 0) or
    (I.Period <= I.TPulse) or (I.VBrownout <= 0) or (I.ESR < 0) or (I.TolPct < 0) or
    (I.TolPct >= 100) or (I.CUser < 0) or (I.Period / I.TPulse > 1e9) then
  begin
    R.Msg := 'Kræver V_oc, R_int, I_puls, t_puls og V_brownout > 0, periode > t_puls, ' +
      'ESR ≥ 0 og 0 ≤ tolerance < 100 %.';
    Exit(R);
  end;
  R.V0 := I.VOC - I.IBase * I.RInt;
  M := R.V0 - I.VBrownout;
  if M <= 0 then
  begin
    R.Msg := 'Spændingen er under brown-out allerede i hvile (V_oc - I_hvile·R_int ≤ V_brownout).';
    Exit(R);
  end;
  dI := I.IPeak;
  R.DropNoCap := dI * I.RInt;
  R.VMinNoCap := R.V0 - R.DropNoCap;
  R.IBatPeakNoCap := I.IBase + I.IPeak;
  R.NeedCap := R.DropNoCap > M;
  { ESR_max: R_int ∥ ESR ≤ M/ΔI }
  if M / dI >= I.RInt then R.ESRMax := Infinity
  else R.ESRMax := 1 / (dI / M - 1 / I.RInt);
  if not R.NeedCap then
  begin
    R.CMin := 0;
    R.CRec := 0;
  end
  else if I.ESR >= R.ESRMax then
  begin
    R.CMin := Infinity;
    R.CRec := NaN;
  end
  else
  begin
    Rp := Par(I.RInt, Max(I.ESR, 1e-12));
    x := (M / dI - Rp) / (I.RInt - Rp);
    x := EnsureRange(x, 1e-12, 1 - 1e-15);
    TauMin := -I.TPulse / Ln(1 - x);
    R.CMin := TauMin / (I.RInt + I.ESR);
    R.CRec := ENextUp(R.CMin / (1 - I.TolPct / 100) * (1 - 1e-9), I.Series);
  end;
  if I.CUser > 0 then R.CUsed := I.CUser
  else if Fin(R.CRec) then R.CUsed := R.CRec
  else R.CUsed := 0;
  R.CSim := R.CUsed * (1 - I.TolPct / 100);
  R.Tau := R.CSim * (I.RInt + I.ESR);
  R.RecoveryOK := (R.CSim = 0) or (I.Period - I.TPulse >= 5 * R.Tau);
  { stationær tilstand: nok perioder til at pausen har genopladet kondensatoren }
  if (R.Tau > 0) and (I.Period - I.TPulse < 5 * R.Tau) then
    NPer := Ceil(EnsureRange(10 * R.Tau / I.Period + 2, 3, 400))
  else
    NPer := 3;
  SimPulse(I, R.CSim, NPer, 600, R.VMin, R.IBatPeak, R.ECapPulse, R.T, R.V, R.IBat, True);
  Dummy1 := nil; Dummy2 := nil; Dummy3 := nil;
  SimPulse(I, 0, 1, 600, d1, d2, d3, Dummy1, Dummy2, Dummy3, True);
  SetLength(R.VNoCap, Length(R.T));
  for j := 0 to High(R.T) do
    if j <= High(Dummy2) then R.VNoCap[j] := Dummy2[j]
    else R.VNoCap[j] := R.V0;
  R.Margin := R.VMin - I.VBrownout;
  R.TView := I.TPulse + Min(I.Period - I.TPulse, Max(5 * I.TPulse, 6 * R.Tau));
  R.OK := True;
  Result := R;
end;

{ ============================================================ ladning == }

function NTCRes(R25, Beta, TempC: Double): Double;
begin
  Result := R25 * SafeExp(Beta * (1 / (TempC + 273.15) - 1 / 298.15));
end;

function NTCTemp(R25, Beta, R: Double): Double;
begin
  if (R <= 0) or (R25 <= 0) or (Beta <= 0) then Exit(NaN);
  Result := 1 / (1 / 298.15 + Ln(R / R25) / Beta) - 273.15;
end;

function DefaultCharge: TChargeInput;
begin
  Result := Default(TChargeInput);
  Result.Charger := ckMCP73831;
  Result.K := ChargerK[ckMCP73831];
  Result.ICharge := 0.15;
  Result.VIn := 5.0;
  Result.VBatLow := 3.0;
  Result.RthJA := 230;
  Result.TAmb := 40;
  Result.RSeries := esE96;
  Result.R25 := 10e3;
  Result.Beta := 3435;
  Result.TJ[0] := 0; Result.TJ[1] := 10; Result.TJ[2] := 45; Result.TJ[3] := 60;
  Result.KJ[0] := 0.735; Result.KJ[1] := 0.68; Result.KJ[2] := 0.445; Result.KJ[3] := 0.344;
  Result.Method := umComparator;
  Result.VStart := 3.3;
  Result.VStop := 3.0;
  Result.VRef := 1.2;
  Result.VOH := 3.0;
  Result.IHyst := 10e-6;
  Result.R1Target := 1e6;
  Result.RTolPct := 1;
  Result.VRefTolPct := 1;
  Result.IHystTolPct := 10;
  Result.WC := DefaultWCSettings;
end;

{ UVLO-tærskler for givne modstande og reference }
procedure UVLOThresholds(M: TUVLOMethod; R1, R2, R3, Vr, Voh, Ih: Double;
  out VStart, VStop: Double);
var
  G1, G2, G3: Double;
begin
  G1 := 1 / R1;
  G2 := 1 / R2;
  case M of
    umComparator:
      begin
        G3 := 1 / R3;
        VStart := Vr * (G1 + G2 + G3) / G1;
        VStop := (Vr * (G1 + G2 + G3) - Voh * G3) / G1;
      end;
    umHystSource:
      begin
        VStart := Vr * (R1 + R2) / R2;
        VStop := (Vr - Ih * Par(R1, R2)) * (R1 + R2) / R2;
      end;
  else
    begin
      VStart := (Vr + Ih * Par(R1, R2)) * (R1 + R2) / R2;
      VStop := Vr * (R1 + R2) / R2;
    end;
  end;
end;

{ UVLO-worst-case: R1, R2, (R3) med modulets tolerance og den fælles TK, V_ref med
  modulets tolerance og reference-TK'en, I_hys (EN-metoderne) med sin tolerance }
procedure UVLOWorstCase(const I: TChargeInput; R1, R2, R3: Double; out Vars: TWCVarArray;
  out WStart, WStop: TWCResult);
var
  Comp: Boolean;

  procedure Th(const X: TDoubleDynArray; out Vs, Vp: Double);
  begin
    if Comp then UVLOThresholds(I.Method, X[0], X[1], X[3], X[2], I.VOH, I.IHyst, Vs, Vp)
    else UVLOThresholds(I.Method, X[0], X[1], NaN, X[2], I.VOH, X[3], Vs, Vp);
  end;

  function FStart(const X: TDoubleDynArray; TempC: Double): Double;
  var
    Vp: Double;
  begin
    Th(X, Result, Vp);
  end;

  function FStop(const X: TDoubleDynArray; TempC: Double): Double;
  var
    Vs: Double;
  begin
    Th(X, Vs, Result);
  end;

begin
  Vars := nil;
  Comp := I.Method = umComparator;
  WCAdd(Vars, WCVar('R1', R1, I.RTolPct, I.WC.RTCppm));
  WCAdd(Vars, WCVar('R2', R2, I.RTolPct, I.WC.RTCppm));
  WCAdd(Vars, WCVar('V_ref', I.VRef, I.VRefTolPct, I.WC.RefTCppm));
  if Comp then WCAdd(Vars, WCVar('R3', R3, I.RTolPct, I.WC.RTCppm))
  else WCAdd(Vars, WCVar('I_hys', I.IHyst, I.IHystTolPct, 0));
  WStart := WCAnalyze(Vars, I.WC, @FStart);
  WStop := WCAnalyze(Vars, I.WC, @FStop);
end;

function AnalyzeCharge(const I: TChargeInput): TChargeResult;
var
  R: TChargeResult;
  k: Integer;
  ac, ah, Rc, Rh, G1, G2, G3, Rlow, Rn: Double;
begin
  R := Default(TChargeResult);
  R.OK := False;
  if not (Fin(I.K) and Fin(I.ICharge) and Fin(I.VIn) and Fin(I.VBatLow) and Fin(I.RthJA) and
    Fin(I.TAmb) and Fin(I.R25) and Fin(I.Beta) and Fin(I.VStart) and Fin(I.VStop) and
    Fin(I.VRef) and Fin(I.VOH) and Fin(I.IHyst) and Fin(I.R1Target) and Fin(I.RTolPct) and
    Fin(I.VRefTolPct)) then
  begin
    R.Msg := 'Ugyldigt tal i indtastningen.';
    Exit(R);
  end;
  for k := 0 to 3 do
    if not (Fin(I.TJ[k]) and Fin(I.KJ[k])) then
    begin
      R.Msg := 'Ugyldigt tal i JEITA-tabellen.';
      Exit(R);
    end;
  if (I.K <= 0) or (I.ICharge <= 0) or (I.VIn <= 0) or (I.VBatLow < 0) or (I.RthJA < 0) then
  begin
    R.Msg := 'Kræver K, I_lad og V_in > 0 samt V_bat ≥ 0 og R_thJA ≥ 0.';
    Exit(R);
  end;
  { ---- ladestrøm }
  R.RProgIdeal := I.K / I.ICharge;
  R.RProg := ENextUp(R.RProgIdeal * (1 - 1e-9), I.RSeries);
  if not (R.RProg > 0) then
  begin
    R.Msg := 'R_prog er uden for E-seriens område.';
    Exit(R);
  end;
  R.IActual := I.K / R.RProg;
  R.PCharger := Max(0, I.VIn - I.VBatLow) * R.IActual;
  R.TJCharger := I.TAmb + R.PCharger * I.RthJA;
  { ---- NTC / JEITA }
  R.NTCOK := False;
  for k := 0 to 3 do R.TTrip[k] := NaN;
  if (I.R25 <= 0) or (I.Beta <= 0) then R.NTCMsg := 'NTC: R25 og β skal være > 0.'
  else if not ((I.TJ[0] < I.TJ[1]) and (I.TJ[1] < I.TJ[2]) and (I.TJ[2] < I.TJ[3]) and
    (I.TJ[0] > -100) and (I.TJ[3] < 200)) then
    R.NTCMsg := 'NTC: temperaturerne skal stige (T1 < T2 < T3 < T4) inden for -100 til 200 °C.'
  else if not ((I.KJ[0] > I.KJ[1]) and (I.KJ[1] > I.KJ[2]) and (I.KJ[2] > I.KJ[3]) and
    (I.KJ[3] > 0) and (I.KJ[0] < 1)) then
    R.NTCMsg := 'NTC: tærsklerne skal falde (k1 > k2 > k3 > k4) og ligge mellem 0 og 100 %.'
  else
  begin
    for k := 0 to 3 do R.RNTC[k] := NTCRes(I.R25, I.Beta, I.TJ[k]);
    Rc := R.RNTC[0];
    Rh := R.RNTC[3];
    ac := 1 / I.KJ[0] - 1;
    ah := 1 / I.KJ[3] - 1;
    R.RT1Ideal := (ac - ah) / (1 / Rc - 1 / Rh);
    G2 := ac / R.RT1Ideal - 1 / Rc;
    if (R.RT1Ideal <= 0) or not Fin(R.RT1Ideal) then
      R.NTCMsg := 'NTC: tærsklerne kan ikke opnås med denne NTC (R_T1 ≤ 0).'
    else
    begin
      if G2 <= 1e-12 / R.RT1Ideal then
      begin
        { ingen parallel-modstand nødvendig/mulig: R_T1 fra den kolde grænse alene }
        R.RT2Ideal := Infinity;
        R.RT1Ideal := ac * Rc;
        R.RT2 := Infinity;
      end
      else
      begin
        R.RT2Ideal := 1 / G2;
        R.RT2 := ENearest(R.RT2Ideal, I.RSeries);
      end;
      R.RT1 := ENearest(R.RT1Ideal, I.RSeries);
      if not ((R.RT1 > 0) and ((R.RT2 > 0) or IsInfinite(R.RT2))) then
        R.NTCMsg := 'NTC: modstandene er uden for E-seriens område.'
      else
      begin
        for k := 0 to 3 do
        begin
          Rlow := Par(R.RT2, R.RNTC[k]);
          R.KIdeal[k] := Rlow / (R.RT1 + Rlow);
          { faktisk skiftetemperatur for ladeIC'ens tærskel KJ[k] }
          Rlow := R.RT1 / (1 / I.KJ[k] - 1);
          if IsInfinite(R.RT2) then Rn := Rlow
          else if Rlow < R.RT2 then Rn := 1 / (1 / Rlow - 1 / R.RT2)
          else Rn := -1;
          if Rn > 0 then R.TTrip[k] := NTCTemp(I.R25, I.Beta, Rn) else R.TTrip[k] := NaN;
        end;
        R.NTCOK := True;
        SetLength(R.TSweep, 141);
        SetLength(R.KSweep, 141);
        for k := 0 to 140 do
        begin
          R.TSweep[k] := -30 + k;
          Rlow := Par(R.RT2, NTCRes(I.R25, I.Beta, R.TSweep[k]));
          R.KSweep[k] := Rlow / (R.RT1 + Rlow);
        end;
      end;
    end;
  end;
  { ---- UVLO }
  R.UVOK := False;
  R.R3Ideal := NaN;
  R.R3 := NaN;
  if (I.VStart <= I.VStop) or (I.VStop <= I.VRef) or (I.VRef <= 0) or (I.RTolPct < 0) or
    (I.RTolPct > 20) or (I.VRefTolPct < 0) or (I.VRefTolPct > 20) or IsNan(I.IHystTolPct) or
    (I.IHystTolPct < 0) or (I.IHystTolPct > 50) then
    R.UVMsg := 'UVLO: kræver V_start > V_stop > V_ref > 0, R- og V_ref-tolerance 0-20 % og ' +
      'I_hys-tolerance 0-50 %.'
  else if (I.Method = umComparator) and ((I.VOH <= I.VRef) or (I.R1Target <= 0)) then
    R.UVMsg := 'UVLO: komparatoren kræver V_OH > V_ref og R1 > 0.'
  else if (I.Method <> umComparator) and (I.IHyst <= 0) then
    R.UVMsg := 'UVLO: I_hys skal være > 0.'
  else
  begin
    case I.Method of
      umComparator:
        begin
          G1 := 1 / I.R1Target;
          G3 := (I.VStart - I.VStop) * G1 / I.VOH;
          G2 := (I.VStart - I.VRef) * G1 / I.VRef - G3;
          R.R1Ideal := I.R1Target;
          R.R3Ideal := 1 / G3;
          if G2 > 0 then R.R2Ideal := 1 / G2 else R.R2Ideal := NaN;
        end;
      umHystSource:
        begin
          R.R1Ideal := (I.VStart - I.VStop) / I.IHyst;
          R.R2Ideal := R.R1Ideal * I.VRef / (I.VStart - I.VRef);
        end;
    else
      begin
        R.R1Ideal := (I.VStart - I.VStop) / I.IHyst;
        R.R2Ideal := R.R1Ideal * I.VRef / (I.VStop - I.VRef);
      end;
    end;
    if not ((R.R2Ideal > 0) and Fin(R.R2Ideal)) then
      R.UVMsg := 'UVLO: hysteresen er for stor til V_OH (R2 bliver negativ). Hæv V_OH eller ' +
        'mindsk hysteresen.'
    else
    begin
      R.R1 := ENearest(R.R1Ideal, I.RSeries);
      R.R2 := ENearest(R.R2Ideal, I.RSeries);
      if I.Method = umComparator then R.R3 := ENearest(R.R3Ideal, I.RSeries);
      if not ((R.R1 > 0) and (R.R2 > 0) and ((I.Method <> umComparator) or (R.R3 > 0))) then
        R.UVMsg := 'UVLO: modstandene er uden for E-seriens område.'
      else
      begin
        UVLOThresholds(I.Method, R.R1, R.R2, R.R3, I.VRef, I.VOH, I.IHyst, R.VStartAct,
          R.VStopAct);
        { worst case: alle hjørner af R1, R2, (R3), V_ref og I_hys ved T_min, 25 °C og T_max }
        UVLOWorstCase(I, R.R1, R.R2, R.R3, R.UVVars, R.UVWStart, R.UVWStop);
        R.VStartMin := R.UVWStart.Min; R.VStartMax := R.UVWStart.Max;
        R.VStopMin := R.UVWStop.Min; R.VStopMax := R.UVWStop.Max;
        R.IDiv := R.VStartAct / (R.R1 + R.R2);
        R.UVOK := True;
      end;
    end;
  end;
  R.OK := True;
  Result := R;
end;

end.
