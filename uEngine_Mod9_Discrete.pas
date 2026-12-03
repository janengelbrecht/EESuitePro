{ ============================================================================
  EE-Suite Pro  -  uEngine_Mod9_Discrete.pas
  Modul 9 motor: diskrete halvledere, magnetik og tidskredsløb.
  Ingen LCL-afhængighed.

  MOSFET-switch (hård kobling, klampet induktiv last)
  ---------------------------------------------------
    Gate-ladningskurven deles i tre afsnit:
      0 → V_gp      C1 = Q_gs/V_gp                  (C_iss ved høj V_DS)
      plateau       Q_gd ved konstant V_gp           (Miller)
      V_gp → V_drv  C3 = (Q_g - Q_gs - Q_gd)/(V_GS,Q - V_gp)
    hvor Q_g er databladets totale ladning ved V_GS,Q.
    Gate-kredsen er R_tot = R_drv + R_g,ext + R_g,int.  Tænding:
      V_GS(t) = V_drv·(1 - e^(-t/τ1)),  τ1 = R_tot·C1
      t_ri = τ1·ln((V_drv - V_th)/(V_drv - V_gp))         (strømstigning)
      t_fv = Q_gd·R_tot/(V_drv - V_gp)                     (Miller-plateau)
    Slukning (driveren trækker mod 0 V):
      t_rv = Q_gd·R_tot/V_gp,   t_fi = τ1·ln(V_gp/V_th)
    Ladning der skal flyttes i koblingsintervallet: Q_sw = Q_gs2 + Q_gd,
    Q_gs2 = C1·(V_gp - V_th).  Krævet gate-strøm for t_sw: I_g = Q_sw/t_sw.
    Tab:  P_cond = I_D²·D·R_DS(on)(T_J),
          P_sw   = ½·V_DS·I_D·(t_ri + t_fv + t_rv + t_fi)·f_sw + ½·C_oss·V_DS²·f_sw
          P_gate = Q_g(V_drv)·V_drv·f_sw  (afsættes i R_drv, R_g,ext, R_g,int)
    R_DS(on)(T_J) = R_DS(on),25·(1 + α/100)^(T_J - 25).
    Termisk ligevægt T_J = T_a + R_thJA·P(T_J) løses som laveste rod;
    findes ingen rod under 400 °C, eller er hældningen R_thJA·dP/dT ≥ 1,
    er der termisk runaway.

  BJT-mætning
  -----------
    I_B,krav = I_C/β_forced + V_BE(sat)/R_BE.  R_B ≤ (V_in,min - V_BE)/I_B,krav
    (E-serie ned).  Ved V_in,max: I_B = (V_in,max - V_BE)/R_B - V_BE/R_BE,
    P_RB = (V_in,max - V_BE)²/R_B.  Overstyring β_min·I_B/I_C ≥ 1 kræves.

  Magnetik
  --------
    Flux-binding: B_pk = L·I_pk/(N·A_e) (uafhængig af luftgab).
    Med luftgab: L = F·μ0·N²·A_e/(l_g + l_e/μ_r), hvor fringing-faktoren
    (McLyman) er F = 1 + l_g/sqrt(A_e)·ln(2·G/l_g); G = vindueshøjde.
    N_min = L·I_pk/(B_max·A_e) → heltal opad; l_g løses med bisektion.
    A_L-metode: N = ceil(sqrt(L/A_L)).
    Tråd: A_cu = I_rms/J, d = sqrt(4·A_cu/π), skin-dybde δ = sqrt(ρ/(π·f·μ0)),
    ρ_Cu(T) = 1,724e-8·(1 + 0,00393·(T - 20)) Ωm.
    R_ac/R_dc for en enkelt rund leder (kun skin-effekt) med Kelvin-funktioner:
      q = sqrt(2)·r/δ,
      R_ac/R_dc = (q/2)·(ber·bei' - bei·ber')/(ber'² + bei'²)
    (asymptotisk q/(2·sqrt 2) + 1/4 for q > 30).  Litz: strengdiameter ≤ δ.

  Pierce-oscillator
  -----------------
    C_L = C1·C2/(C1 + C2) + C_stray.  Negativ modstand (Vittoz):
      R_neg = -g_m·C1·C2 / ((g_m·C0)² + ω²·(C1·C2 + C0·(C1 + C2))²)
    Margin |R_neg|/ESR ≥ 5.  Kritisk g_m (AN2867):
      g_m,crit = 4·ESR·ω²·(C0 + C_L)², gain-margin = g_m/g_m,crit ≥ 5.
    Drive level: DL = ESR·(π·f·(C0 + C_L)·V_pp)²/2.
    Trækning: Δf/f = C_m/2·(1/(C0 + C_L,akt) - 1/(C0 + C_L,spec)).

  555-timer
  ---------
    Astabil:  t_H = R_H·C·ln((V_c - V_cc/3)/(V_c - 2V_cc/3)),
              V_c = V_cc (uden diode, R_H = R_A + R_B) eller V_cc - V_f
              (med diode over R_B, R_H = R_A),
              t_L = R_B·C·ln 2.
    Monostabil: T = R·C·ln 3.

  Zener-shunt og LDO
  ------------------
    Zenermodel V_Z = V_Z0 + r_z·I_Z,  V_Z0 = V_Z,nom - r_z·I_ZT.
    I_Z = ((V_in - V_Z0)/R_s - I_L)/(1 + r_z/R_s).
    R_s,max = (V_in,min - V_Z,max)/(I_L,max + I_Z,min) (r_z medregnet).
    LDO: P = (V_in - V_out)·I_out + V_in·I_q,  T_J = T_a + R_thJA·P.
  ============================================================================ }
unit uEngine_Mod9_Discrete;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Math, Types, uCore_ESeries;

const
  Mu0 = 4e-7 * Pi;
  MaxTurns = 100000;
  RhoCu20 = 1.724e-8;      { Ωm ved 20 °C }
  AlphaCu = 0.00393;       { 1/K }

type
  { ============================================================ MOSFET }
  TMOSInput = record
    VDS: Double;            { forsyning / klampespænding [V] }
    ID: Double;             { belastningsstrøm [A] }
    Duty: Double;           { D [0..1] }
    FSw: Double;            { [Hz] }
    VDrv: Double;           { gate-driverens spænding [V] }
    RDrv: Double;           { driverens udgangsmodstand [Ω] }
    RGExt: Double;          { [Ω] }
    RGInt: Double;          { [Ω] }
    Vth: Double;            { [V] }
    Vgp: Double;            { Miller-plateau [V] }
    Qg: Double;             { total [C] ved VGSQ }
    VGSQ: Double;           { [V] }
    Qgs: Double;            { [C] }
    Qgd: Double;            { [C] }
    Coss: Double;           { energiækvivalent [F] }
    RDS25: Double;          { [Ω] ved 25 °C og V_GS = V_drv }
    AlphaPct: Double;       { R_DS(on)-temperaturkoefficient [%/K] }
    RthJA: Double;          { [K/W] }
    TAmb: Double;           { [°C] }
    TJMax: Double;          { [°C] }
    TSwTarget: Double;      { ønsket koblingstid [s] }
  end;

  TMOSResult = record
    OK: Boolean;
    Msg: string;
    RTot: Double;
    C1, C3: Double;
    Qgs2, Qsw, QgDrv: Double;
    Tau1, Tau3: Double;
    TdOn, TRi, TFv, TOn: Double;     { tænd: forsinkelse, strøm, spænding, i alt }
    TdOff, TRv, TFi, TOff: Double;
    IgOn, IgOff: Double;             { plateau-strøm [A] }
    IgPeak: Double;                  { V_drv/R_tot }
    IgReq: Double;                   { Q_sw/t_sw }
    RGExtMax: Double;                { største R_g,ext for t_sw (kan være < 0) }
    PGate, PGateIC: Double;          { total gate-effekt og andel i driveren }
    PCond, PSw, PEoss, PTot: Double;
    TJ: Double;
    RDSHot: Double;
    LoopGain: Double;                { R_thJA·dP/dT_J ved ligevægt }
    Runaway: Boolean;
    OverTJ: Boolean;
    { tænd-forløb til graf }
    T, VGS, VDSw, IDw: TDoubleDynArray;
    { T_J vs f_sw }
    FSweep, TJSweep: TDoubleDynArray;
  end;

  { =============================================================== BJT }
  TBJTInput = record
    VInMin, VInMax: Double;
    IC: Double;
    BetaMin: Double;
    BetaForced: Double;
    VBESat: Double;
    VCESat: Double;
    RBE: Double;            { 0 = ingen }
    Series: TESeries;
  end;

  TBJTResult = record
    OK: Boolean;
    Msg: string;
    IBReq: Double;
    RBMax: Double;
    RBE: Double;            { valgt E-serie-værdi }
    IBMin, IBMax: Double;   { faktisk basisstrøm (efter R_BE) }
    BetaFMin, BetaFMax: Double;
    OverdriveMin: Double;   { β_min·I_B,min/I_C }
    PRBMax: Double;
    PRBEMax: Double;
    PQ: Double;             { V_CE(sat)·I_C + V_BE·I_B,max }
    ISrcMax: Double;        { strøm fra styrekilden }
    VIn, BetaF: TDoubleDynArray;
  end;

  { ========================================================== magnetik }
  TCoreMethod = (cmGeometry, cmAL);

  TMagInput = record
    L: Double;              { [H] }
    IPk: Double;            { [A] }
    IRms: Double;           { [A] }
    Freq: Double;           { ripple-/koblingsfrekvens [Hz] }
    Method: TCoreMethod;
    Ae: Double;             { [m²] }
    le: Double;             { [m] }
    MuR: Double;
    AL: Double;             { [H/N²] }
    BSat: Double;           { [T] }
    BMaxFrac: Double;       { designgrænse B_max = BMaxFrac·B_sat }
    WinH: Double;           { vindueshøjde G [m], 0 = uden fringing }
    Aw: Double;             { vinduesareal [m²] }
    MLT: Double;            { middelvindingslængde [m] }
    J: Double;              { [A/m²] }
    TWire: Double;          { [°C] }
  end;

  TMagResult = record
    OK: Boolean;
    Msg: string;
    N: Integer;
    NMin: Double;
    LActual: Double;
    BPk: Double;
    BMax: Double;
    SatOK: Boolean;
    Lg: Double;             { [m], 0 = uden luftgab }
    LgNoFringe: Double;
    Fringe: Double;
    ALNeeded: Double;       { A_L for det valgte N [H/N²] }
    ALMax: Double;          { A_L-metode: største A_L der holder B < B_max }
    ACu: Double;
    DWire: Double;
    AWG: Double;
    Rho: Double;
    Delta: Double;
    DOverDelta: Double;
    RacRdc: Double;
    UseLitz: Boolean;
    LitzStrandD: Double;
    LitzStrands: Integer;
    LitzRacRdc: Double;
    Rdc: Double;
    PCu: Double;            { I_rms²·R_dc·R_ac/R_dc (kun grundtone) }
    Fill: Double;           { kobberfyldning inkl. isolering }
    Energy: Double;         { ½LI² [J] }
    IB, B: TDoubleDynArray;
    FAc, RacSolid, RacLitz: TDoubleDynArray;
  end;

  { ============================================================ Pierce }
  TPierceInput = record
    F: Double;              { [Hz] }
    CL: Double;             { specificeret lastkapacitet [F] }
    CStray: Double;         { [F] }
    C0: Double;             { [F] }
    Cm: Double;             { motional C1 [F] }
    ESR: Double;            { [Ω] }
    Gm: Double;             { [A/V] }
    Ratio: Double;          { C2/C1 }
    VPP: Double;            { svingning på XIN [V p-p] }
    DLMax: Double;          { [W] }
    Series: TESeries;
  end;

  TPierceResult = record
    OK: Boolean;
    Msg: string;
    C1Ideal, C2Ideal: Double;
    C1, C2: Double;         { E-serie }
    CLActual: Double;
    PullPpm: Double;
    RNeg: Double;           { negativ (< 0) [Ω] }
    Margin: Double;         { |R_neg|/ESR }
    GmCrit: Double;
    GainMargin: Double;
    DL: Double;
    DLOK: Boolean;
    RExt: Double;           { start-værdi for seriemodstand [Ω] }
    RNegMaxAbs: Double;     { største |R_neg| over C (symmetrisk) }
    COpt: Double;           { C1 = C2 for største |R_neg| }
    CSweep, RNegSweep: TDoubleDynArray;
  end;

  { =============================================================== 555 }
  T555Mode = (tmAstable, tmMonostable);
  T555Type = (ttNE555, ttCMOS);

  T555Input = record
    Mode: T555Mode;
    Kind: T555Type;
    VCC: Double;
    FTarget: Double;        { astabil }
    DutyTarget: Double;     { astabil, 0..1 }
    TTarget: Double;        { monostabil [s] }
    C: Double;
    UseDiode: Boolean;
    VF: Double;
    Series: TESeries;
  end;

  T555Result = record
    OK: Boolean;
    Msg: string;
    CE: Double;
    RAIdeal, RBIdeal: Double;
    RA, RB: Double;         { E-serie }
    THigh, TLow: Double;
    Freq, Duty: Double;
    TPulse: Double;
    FErrPct, DutyErr, TErrPct: Double;
    RMaxTotal: Double;
    Warn: string;
    T, VCap, VOut: TDoubleDynArray;
  end;

  { ============================================================= Zener }
  TZenerInput = record
    VInMin, VInMax: Double;
    VZ: Double;             { nominel ved I_ZT }
    TolPct: Double;
    IZT: Double;
    RZ: Double;
    IZMin: Double;
    ILMin, ILMax: Double;
    PZMax: Double;
    Series: TESeries;
  end;

  TZenerResult = record
    OK: Boolean;
    Msg: string;
    RsMax: Double;
    Rs: Double;
    IZLow: Double;          { V_in,min, I_L,max, V_Z,max }
    IZHigh: Double;         { V_in,max, I_L,min, V_Z,min }
    PZ: Double;
    PRs: Double;
    VOutMin, VOutMax: Double;
    LineReg: Double;        { ΔV_out/ΔV_in }
    ROut: Double;           { r_z ∥ R_s }
    PZOK: Boolean;
    VIn, IZLmin, IZLmax: TDoubleDynArray;
  end;

  TLDOInput = record
    VInMin, VInMax: Double;
    VOut: Double;
    IOut: Double;
    IQ: Double;
    VDO: Double;
    RthJA: Double;
    TAmb: Double;
    TJMax: Double;
    UsePreR: Boolean;
    Series: TESeries;
  end;

  TLDOResult = record
    OK: Boolean;
    Msg: string;
    P: Double;
    TJ: Double;
    Margin: Double;          { V_in,min - V_out - V_DO }
    Eff: Double;             { ved V_in,max }
    EffMin: Double;          { ved V_in,min }
    IOutMaxThermal: Double;
    RPreMax: Double;
    RPre: Double;
    PRPre: Double;
    PLDOWithR: Double;
    TJWithR: Double;
    IOutSweep, TJSweep, TJSweepR: TDoubleDynArray;
  end;

function DefaultMOS: TMOSInput;
function AnalyzeMOS(const I: TMOSInput): TMOSResult;
function DefaultBJT: TBJTInput;
function AnalyzeBJT(const I: TBJTInput): TBJTResult;
function DefaultMag: TMagInput;
function AnalyzeMag(const I: TMagInput): TMagResult;
function DefaultPierce: TPierceInput;
function AnalyzePierce(const I: TPierceInput): TPierceResult;
function Default555: T555Input;
function Analyze555(const I: T555Input): T555Result;
function DefaultZener: TZenerInput;
function AnalyzeZener(const I: TZenerInput): TZenerResult;
function DefaultLDO: TLDOInput;
function AnalyzeLDO(const I: TLDOInput): TLDOResult;

{ Hjælpefunktioner (også brugt af test) }
function CopperRho(TC: Double): Double;
function SkinDepth(Rho, F: Double): Double;
function RacRdcRound(D, Delta: Double): Double;
function PierceRNeg(Gm, Omega, C1, C2, C0: Double): Double;
function DiameterToAWG(D: Double): Double;

implementation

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

{ ==================================================================== MOS }

function DefaultMOS: TMOSInput;
begin
  { typisk 60 V-MOSFET i 48 V-buck }
  Result.VDS := 48;
  Result.ID := 10;
  Result.Duty := 0.25;
  Result.FSw := 200e3;
  Result.VDrv := 10;
  Result.RDrv := 1.5;
  Result.RGExt := 4.7;
  Result.RGInt := 1.2;
  Result.Vth := 2.8;
  Result.Vgp := 4.6;
  Result.Qg := 32e-9;
  Result.VGSQ := 10;
  Result.Qgs := 9e-9;
  Result.Qgd := 8e-9;
  Result.Coss := 300e-12;
  Result.RDS25 := 8e-3;
  Result.AlphaPct := 0.6;
  Result.RthJA := 40;
  Result.TAmb := 50;
  Result.TJMax := 150;
  Result.TSwTarget := 20e-9;
end;

function MOSRds(const I: TMOSInput; TJ: Double): Double;
begin
  Result := I.RDS25 * Power(1 + I.AlphaPct / 100, EnsureRange(TJ, -100, 600) - 25);
end;

function MOSPower(const I: TMOSInput; TJ, PSwFixed: Double): Double;
begin
  Result := Sqr(I.ID) * I.Duty * MOSRds(I, TJ) + PSwFixed;
end;

{ laveste rod af T_a + Rth·P(T) - T = 0; NaN hvis ingen (runaway) }
function SolveTJ(const I: TMOSInput; PSwFixed: Double): Double;
var
  T, T1, Lo, Hi, Mid, F0, F1: Double;
  k: Integer;
const
  TStop = 400;
  Step = 0.5;
begin
  Result := NaN;
  T := I.TAmb;
  F0 := I.TAmb + I.RthJA * MOSPower(I, T, PSwFixed) - T;
  if F0 <= 0 then Exit(T);
  while T < TStop do
  begin
    T1 := T + Step;
    F1 := I.TAmb + I.RthJA * MOSPower(I, T1, PSwFixed) - T1;
    if F1 <= 0 then
    begin
      Lo := T; Hi := T1;
      for k := 1 to 60 do
      begin
        Mid := (Lo + Hi) / 2;
        if I.TAmb + I.RthJA * MOSPower(I, Mid, PSwFixed) - Mid > 0 then Lo := Mid
        else Hi := Mid;
      end;
      Exit((Lo + Hi) / 2);
    end;
    T := T1;
  end;
end;

function AnalyzeMOS(const I: TMOSInput): TMOSResult;
var
  R: TMOSResult;
  N, k: Integer;
  t, tEnd, dt, Vg, PSwFix, h, Pp, Pm, f, fmin, fmax, tA, tB, tC, IdNow: Double;
  QAtDrv: Double;
  J: TMOSInput;
begin
  R := Default(TMOSResult);
  R.OK := False;
  if not (Fin(I.VDS) and Fin(I.ID) and Fin(I.Duty) and Fin(I.FSw) and Fin(I.VDrv) and
    Fin(I.RDrv) and Fin(I.RGExt) and Fin(I.RGInt) and Fin(I.Vth) and Fin(I.Vgp) and
    Fin(I.Qg) and Fin(I.VGSQ) and Fin(I.Qgs) and Fin(I.Qgd) and Fin(I.Coss) and
    Fin(I.RDS25) and Fin(I.AlphaPct) and Fin(I.RthJA) and Fin(I.TAmb) and Fin(I.TJMax) and
    Fin(I.TSwTarget)) then
  begin
    R.Msg := 'Ugyldigt tal i indtastningen.';
    Exit(R);
  end;
  if (I.VDS <= 0) or (I.ID <= 0) or (I.FSw <= 0) or (I.Duty <= 0) or (I.Duty > 1) then
  begin
    R.Msg := 'V_DS, I_D og f_sw skal være > 0, og 0 < D ≤ 1.';
    Exit(R);
  end;
  if (I.Vth <= 0) or (I.Vgp <= I.Vth) or (I.VDrv <= I.Vgp) or (I.VGSQ <= I.Vgp) then
  begin
    R.Msg := 'Kræver 0 < V_th < V_gp < V_drv og V_GS(Q_g) > V_gp.';
    Exit(R);
  end;
  if (I.Qgs <= 0) or (I.Qgd <= 0) or (I.Qg <= I.Qgs + I.Qgd) then
  begin
    R.Msg := 'Kræver Q_gs > 0, Q_gd > 0 og Q_g > Q_gs + Q_gd.';
    Exit(R);
  end;
  if (I.RDrv < 0) or (I.RGExt < 0) or (I.RGInt < 0) or (I.RDrv + I.RGExt + I.RGInt <= 0) or
    (I.Coss < 0) or (I.RDS25 <= 0) or (I.AlphaPct < 0) or (I.AlphaPct > 5) or (I.RthJA <= 0) or
    (I.TSwTarget <= 0) or (I.TAmb < -60) or (I.TAmb > 200) or (I.TJMax <= I.TAmb) then
  begin
    R.Msg := 'Modstande ≥ 0 (R_tot > 0), R_DS(on) > 0, 0 ≤ α ≤ 5 %/K, R_thJA > 0, t_sw > 0 ' +
      'og T_J,max > T_a (T_a mellem -60 og 200 °C).';
    Exit(R);
  end;
  R.RTot := I.RDrv + I.RGExt + I.RGInt;
  R.C1 := I.Qgs / I.Vgp;
  R.C3 := (I.Qg - I.Qgs - I.Qgd) / (I.VGSQ - I.Vgp);
  R.Qgs2 := R.C1 * (I.Vgp - I.Vth);
  R.Qsw := R.Qgs2 + I.Qgd;
  QAtDrv := I.Qgs + I.Qgd + R.C3 * (I.VDrv - I.Vgp);
  R.QgDrv := QAtDrv;
  R.Tau1 := R.RTot * R.C1;
  R.Tau3 := R.RTot * R.C3;
  { tænding }
  R.TdOn := R.Tau1 * Ln(I.VDrv / (I.VDrv - I.Vth));
  R.TRi := R.Tau1 * Ln((I.VDrv - I.Vth) / (I.VDrv - I.Vgp));
  R.IgOn := (I.VDrv - I.Vgp) / R.RTot;
  R.TFv := I.Qgd / R.IgOn;
  R.TOn := R.TRi + R.TFv;
  { slukning }
  R.TdOff := R.Tau3 * Ln(I.VDrv / I.Vgp);
  R.IgOff := I.Vgp / R.RTot;
  R.TRv := I.Qgd / R.IgOff;
  R.TFi := R.Tau1 * Ln(I.Vgp / I.Vth);
  R.TOff := R.TRv + R.TFi;
  R.IgPeak := I.VDrv / R.RTot;
  R.IgReq := R.Qsw / I.TSwTarget;
  { R_tot så tændingens koblingstid (Q_sw) = t_sw ved konstant plateaustrøm }
  R.RGExtMax := (I.VDrv - I.Vgp) * I.TSwTarget / R.Qsw - I.RDrv - I.RGInt;
  R.PGate := QAtDrv * I.VDrv * I.FSw;
  R.PGateIC := R.PGate * I.RDrv / R.RTot;
  R.PSw := 0.5 * I.VDS * I.ID * (R.TOn + R.TOff) * I.FSw;
  R.PEoss := 0.5 * I.Coss * Sqr(I.VDS) * I.FSw;
  PSwFix := R.PSw + R.PEoss;
  R.TJ := SolveTJ(I, PSwFix);
  if IsNan(R.TJ) then
  begin
    R.Runaway := True;
    R.TJ := Infinity;
    R.RDSHot := NaN;
    R.PCond := NaN;
    R.PTot := NaN;
    R.LoopGain := NaN;
  end
  else
  begin
    R.RDSHot := MOSRds(I, R.TJ);
    R.PCond := Sqr(I.ID) * I.Duty * R.RDSHot;
    R.PTot := R.PCond + PSwFix;
    h := 0.01;
    Pp := MOSPower(I, R.TJ + h, PSwFix);
    Pm := MOSPower(I, R.TJ - h, PSwFix);
    R.LoopGain := I.RthJA * (Pp - Pm) / (2 * h);
    R.Runaway := R.LoopGain >= 1;
  end;
  R.OverTJ := R.Runaway or (R.TJ > I.TJMax);

  { tænd-forløb: V_GS, V_DS og I_D }
  tA := R.TdOn + R.TRi;           { plateau starter }
  tB := tA + R.TFv;               { plateau slutter }
  tEnd := tB + 4 * R.Tau3;
  N := 600;
  SetLength(R.T, N + 1);
  SetLength(R.VGS, N + 1);
  SetLength(R.VDSw, N + 1);
  SetLength(R.IDw, N + 1);
  dt := tEnd / N;
  for k := 0 to N do
  begin
    t := k * dt;
    if t < tA then Vg := I.VDrv * (1 - SafeExp(-t / R.Tau1))
    else if t < tB then Vg := I.Vgp
    else Vg := I.VDrv - (I.VDrv - I.Vgp) * SafeExp(-(t - tB) / R.Tau3);
    if t < R.TdOn then IdNow := 0
    else if t < tA then IdNow := I.ID * (Vg - I.Vth) / (I.Vgp - I.Vth)
    else IdNow := I.ID;
    R.T[k] := t;
    R.VGS[k] := Vg;
    R.IDw[k] := IdNow;
    if t < tA then R.VDSw[k] := I.VDS
    else if t < tB then R.VDSw[k] := I.VDS - (I.VDS - I.ID * I.RDS25) * (t - tA) / R.TFv
    else R.VDSw[k] := I.ID * I.RDS25;
  end;

  { T_J som funktion af f_sw (log, 1/10 til 10 gange) }
  N := 80;
  SetLength(R.FSweep, N + 1);
  SetLength(R.TJSweep, N + 1);
  fmin := I.FSw / 10;
  fmax := I.FSw * 10;
  J := I;
  for k := 0 to N do
  begin
    f := fmin * Power(fmax / fmin, k / N);
    J.FSw := f;
    tC := SolveTJ(J, (0.5 * I.VDS * I.ID * (R.TOn + R.TOff) + 0.5 * I.Coss * Sqr(I.VDS)) * f);
    R.FSweep[k] := f;
    R.TJSweep[k] := tC;          { NaN = runaway (vises ikke) }
  end;
  R.OK := True;
  Result := R;
end;

{ ==================================================================== BJT }

function DefaultBJT: TBJTInput;
begin
  { MCU-ben (3,3 V ± 10 %) styrer relæ/LED-streng via NPN }
  Result.VInMin := 2.97;
  Result.VInMax := 3.63;
  Result.IC := 0.2;
  Result.BetaMin := 100;
  Result.BetaForced := 15;
  Result.VBESat := 0.9;
  Result.VCESat := 0.25;
  Result.RBE := 10e3;
  Result.Series := esE24;
end;

function AnalyzeBJT(const I: TBJTInput): TBJTResult;
var
  R: TBJTResult;
  IRBE, RB: Double;
  k, N: Integer;
  V, Ib: Double;
begin
  R := Default(TBJTResult);
  R.OK := False;
  if not (Fin(I.VInMin) and Fin(I.VInMax) and Fin(I.IC) and Fin(I.BetaMin) and
    Fin(I.BetaForced) and Fin(I.VBESat) and Fin(I.VCESat) and Fin(I.RBE)) then
  begin
    R.Msg := 'Ugyldigt tal i indtastningen.';
    Exit(R);
  end;
  if (I.IC <= 0) or (I.VBESat <= 0) or (I.VCESat < 0) or (I.BetaForced <= 0) or
    (I.BetaMin <= 0) or (I.RBE < 0) then
  begin
    R.Msg := 'I_C, V_BE(sat), β_forced og β_min skal være > 0; V_CE(sat) og R_BE ≥ 0.';
    Exit(R);
  end;
  if (I.VInMin <= I.VBESat) or (I.VInMax < I.VInMin) then
  begin
    R.Msg := 'Kræver V_BE(sat) < V_in,min ≤ V_in,max.';
    Exit(R);
  end;
  if I.BetaForced >= I.BetaMin then
  begin
    R.Msg := 'β_forced skal være mindre end β_min (typisk β_min/5 til β_min/10, ofte 10-20).';
    Exit(R);
  end;
  if I.RBE > 0 then IRBE := I.VBESat / I.RBE else IRBE := 0;
  R.IBReq := I.IC / I.BetaForced;
  R.RBMax := (I.VInMin - I.VBESat) / (R.IBReq + IRBE);
  RB := ENextDown(R.RBMax, I.Series);
  if RB <= 0 then RB := R.RBMax;
  R.RBE := RB;
  R.IBMin := (I.VInMin - I.VBESat) / RB - IRBE;
  R.IBMax := (I.VInMax - I.VBESat) / RB - IRBE;
  R.BetaFMax := I.IC / R.IBMin;
  R.BetaFMin := I.IC / R.IBMax;
  R.OverdriveMin := I.BetaMin * R.IBMin / I.IC;
  R.PRBMax := Sqr(I.VInMax - I.VBESat) / RB;
  if I.RBE > 0 then R.PRBEMax := Sqr(I.VBESat) / I.RBE else R.PRBEMax := 0;
  R.PQ := I.VCESat * I.IC + I.VBESat * R.IBMax;
  R.ISrcMax := (I.VInMax - I.VBESat) / RB;
  N := 40;
  SetLength(R.VIn, N + 1);
  SetLength(R.BetaF, N + 1);
  for k := 0 to N do
  begin
    V := I.VInMin + (I.VInMax - I.VInMin) * k / N;
    Ib := (V - I.VBESat) / RB - IRBE;
    R.VIn[k] := V;
    if Ib > 0 then R.BetaF[k] := I.IC / Ib else R.BetaF[k] := I.BetaMin;
  end;
  R.OK := True;
  Result := R;
end;

{ =============================================================== magnetik }

function CopperRho(TC: Double): Double;
begin
  Result := RhoCu20 * (1 + AlphaCu * (TC - 20));
end;

function SkinDepth(Rho, F: Double): Double;
begin
  if F <= 0 then Exit(Infinity);
  Result := Sqrt(Rho / (Pi * F * Mu0));
end;

{ Kelvin-funktioner ber, bei og afledte via potensrækker }
procedure Kelvin(X: Double; out Ber, Bei, DBer, DBei: Double);
var
  k: Integer;
  Y, Term: Double;
begin
  { ber(x) = Σ (-1)^k (x/2)^(4k) / ((2k)!)²
    bei(x) = Σ (-1)^k (x/2)^(4k+2) / ((2k+1)!)² }
  Ber := 0; Bei := 0; DBer := 0; DBei := 0;
  Y := X / 2;
  { ber og ber' }
  Term := 1;              { k = 0 }
  for k := 0 to 80 do
  begin
    if k > 0 then
      Term := -Term * Power(Y, 4) / (Sqr(2.0 * k) * Sqr(2.0 * k - 1));
    Ber := Ber + Term;
    if k > 0 then DBer := DBer + Term * 4 * k / X;
    if (k > 4) and (Abs(Term) < 1e-18 * Max(1, Abs(Ber))) then Break;
  end;
  Term := Sqr(Y);         { k = 0: (x/2)² / (1!)² }
  for k := 0 to 80 do
  begin
    if k > 0 then
      Term := -Term * Power(Y, 4) / (Sqr(2.0 * k + 1) * Sqr(2.0 * k));
    Bei := Bei + Term;
    DBei := DBei + Term * (4 * k + 2) / X;
    if (k > 4) and (Abs(Term) < 1e-18 * Max(1, Abs(Bei))) then Break;
  end;
end;

function RacRdcRound(D, Delta: Double): Double;
var
  q, Ber, Bei, DBer, DBei, Den: Double;
begin
  if (D <= 0) or IsInfinite(Delta) or (Delta <= 0) then Exit(1);
  q := Sqrt(2) * (D / 2) / Delta;
  if q < 1e-3 then Exit(1);
  if q > 30 then Exit(q / (2 * Sqrt(2)) + 0.25);
  Kelvin(q, Ber, Bei, DBer, DBei);
  Den := Sqr(DBer) + Sqr(DBei);
  if Den <= 0 then Exit(1);
  Result := (q / 2) * (Ber * DBei - Bei * DBer) / Den;
  if Result < 1 then Result := 1;
end;

function DiameterToAWG(D: Double): Double;
begin
  { d_n = 0,127 mm · 92^((36 - n)/39) }
  if D <= 0 then Exit(NaN);
  Result := 36 - 39 * Ln(D / 0.127e-3) / Ln(92);
end;

function DefaultMag: TMagInput;
begin
  { 47 µH buck-spole på ferrit-E-kerne (E25/13/7-klasse, N87) }
  Result.L := 47e-6;
  Result.IPk := 6;
  Result.IRms := 5;
  Result.Freq := 200e3;
  Result.Method := cmGeometry;
  Result.Ae := 52e-6;
  Result.le := 57.5e-3;
  Result.MuR := 1900;
  Result.AL := 2000e-9;
  Result.BSat := 0.39;
  Result.BMaxFrac := 0.8;
  Result.WinH := 8.7e-3;
  Result.Aw := 61e-6;
  Result.MLT := 50e-3;
  Result.J := 6e6;
  Result.TWire := 100;
end;

function GapL(N: Integer; const I: TMagInput; Lg: Double; out F: Double): Double;
begin
  F := 1;
  if (Lg > 0) and (I.WinH > 0) and (2 * I.WinH > Lg) then
    F := 1 + Lg / Sqrt(I.Ae) * Ln(2 * I.WinH / Lg);
  Result := F * Mu0 * Sqr(N) * I.Ae / (Lg + I.le / I.MuR);
end;

function AnalyzeMag(const I: TMagInput): TMagResult;
var
  R: TMagResult;
  Lo, Hi, Mid, F, L0: Double;
  k, NPts: Integer;
  fq, dl, x: Double;
  ADiam: Double;
begin
  R := Default(TMagResult);
  R.OK := False;
  if not (Fin(I.L) and Fin(I.IPk) and Fin(I.IRms) and Fin(I.Freq) and Fin(I.Ae) and
    Fin(I.le) and Fin(I.MuR) and Fin(I.AL) and Fin(I.BSat) and Fin(I.BMaxFrac) and
    Fin(I.WinH) and Fin(I.Aw) and Fin(I.MLT) and Fin(I.J) and Fin(I.TWire)) then
  begin
    R.Msg := 'Ugyldigt tal i indtastningen.';
    Exit(R);
  end;
  if (I.L <= 0) or (I.IPk <= 0) or (I.IRms <= 0) or (I.Freq < 0) or (I.Ae <= 0) or
    (I.BSat <= 0) or (I.BMaxFrac <= 0) or (I.BMaxFrac > 1) or (I.J <= 0) or (I.MLT <= 0) or
    (I.Aw < 0) or (I.WinH < 0) or (I.TWire < -60) or (I.TWire > 250) then
  begin
    R.Msg := 'L, I_pk, I_rms, A_e, B_sat, J og MLT skal være > 0; 0 < B_max/B_sat ≤ 1; ' +
      'f, A_w og G ≥ 0; tråd-temperatur mellem -60 og 250 °C.';
    Exit(R);
  end;
  if I.IRms > I.IPk * 1.0000001 then
  begin
    R.Msg := 'I_rms kan ikke være større end I_pk.';
    Exit(R);
  end;
  R.BMax := I.BMaxFrac * I.BSat;
  R.NMin := I.L * I.IPk / (R.BMax * I.Ae);
  R.Energy := 0.5 * I.L * Sqr(I.IPk);
  if not (R.NMin < MaxTurns) then
  begin
    R.Msg := Format('Kræver over %d vindinger - vælg en større kerne.', [MaxTurns]);
    Exit(R);
  end;
  if I.Method = cmAL then
  begin
    if I.AL <= 0 then
    begin
      R.Msg := 'A_L skal være > 0.';
      Exit(R);
    end;
    if not (I.L / I.AL < Sqr(Double(MaxTurns))) then
    begin
      R.Msg := Format('Kræver over %d vindinger - vælg en kerne med større A_L.', [MaxTurns]);
      Exit(R);
    end;
    R.N := Max(1, Ceil(Sqrt(I.L / I.AL) - 1e-9));
    R.LActual := I.AL * Sqr(R.N);
    R.BPk := R.LActual * I.IPk / (R.N * I.Ae);
    R.ALNeeded := I.L / Sqr(R.N);
    R.ALMax := I.L / Sqr(Max(1, Ceil(R.NMin - 1e-9)));
    R.Lg := 0;
    R.Fringe := 1;
  end
  else
  begin
    if (I.le <= 0) or (I.MuR < 1) then
    begin
      R.Msg := 'l_e skal være > 0 og μ_r ≥ 1.';
      Exit(R);
    end;
    { uden luftgab: N fra kernen alene }
    L0 := Mu0 * I.Ae * I.MuR / I.le;          { H/N² uden gab }
    if not (I.L / L0 < Sqr(Double(MaxTurns))) then
    begin
      R.Msg := Format('Kræver over %d vindinger - vælg en større kerne.', [MaxTurns]);
      Exit(R);
    end;
    R.N := Max(1, Ceil(Sqrt(I.L / L0) - 1e-9));
    if R.N < R.NMin then
    begin
      { luftgab nødvendigt: N = N_min (opad), løs l_g }
      R.N := Max(1, Ceil(R.NMin - 1e-9));
      R.LgNoFringe := Mu0 * Sqr(R.N) * I.Ae / I.L - I.le / I.MuR;
      if R.LgNoFringe < 0 then R.LgNoFringe := 0;
      Lo := 0;
      Hi := Max(R.LgNoFringe * 4, 1e-6);
      while GapL(R.N, I, Hi, F) > I.L do Hi := Hi * 2;
      for k := 1 to 100 do
      begin
        Mid := (Lo + Hi) / 2;
        if GapL(R.N, I, Mid, F) > I.L then Lo := Mid else Hi := Mid;
      end;
      R.Lg := (Lo + Hi) / 2;
      R.LActual := GapL(R.N, I, R.Lg, F);
      R.Fringe := F;
    end
    else
    begin
      R.Lg := 0;
      R.LgNoFringe := 0;
      R.Fringe := 1;
      R.LActual := L0 * Sqr(R.N);
    end;
    R.ALNeeded := R.LActual / Sqr(R.N);
    R.ALMax := NaN;
    R.BPk := R.LActual * I.IPk / (R.N * I.Ae);
  end;
  R.SatOK := R.BPk <= R.BMax * (1 + 1e-9);

  { tråd }
  R.ACu := I.IRms / I.J;
  R.DWire := Sqrt(4 * R.ACu / Pi);
  R.AWG := DiameterToAWG(R.DWire);
  R.Rho := CopperRho(I.TWire);
  R.Delta := SkinDepth(R.Rho, I.Freq);
  if IsInfinite(R.Delta) then R.DOverDelta := 0 else R.DOverDelta := R.DWire / R.Delta;
  R.RacRdc := RacRdcRound(R.DWire, R.Delta);
  R.UseLitz := R.DOverDelta > 2;
  if R.UseLitz then
  begin
    R.LitzStrandD := R.Delta;
    x := R.ACu / (Pi * Sqr(R.LitzStrandD) / 4);
    if x > 1e9 then x := 1e9;
    R.LitzStrands := Ceil(x - 1e-9);
    R.LitzRacRdc := RacRdcRound(R.LitzStrandD, R.Delta);
  end
  else
  begin
    R.LitzStrandD := NaN;
    R.LitzStrands := 0;
    R.LitzRacRdc := NaN;
  end;
  R.Rdc := R.Rho * R.N * I.MLT / R.ACu;
  if R.UseLitz then R.PCu := Sqr(I.IRms) * R.Rdc * R.LitzRacRdc
  else R.PCu := Sqr(I.IRms) * R.Rdc * R.RacRdc;
  { fyldfaktor: isoleret diameter ≈ 1,1·d, kvadratisk pakning d² pr. leder }
  ADiam := Sqr(1.1 * R.DWire);
  if I.Aw > 0 then R.Fill := R.N * ADiam / I.Aw else R.Fill := NaN;

  { B(I) 0..1,5·I_pk (lineær kerne; mætning markeres af B_sat-linjen) }
  NPts := 30;
  SetLength(R.IB, NPts + 1);
  SetLength(R.B, NPts + 1);
  for k := 0 to NPts do
  begin
    x := 1.5 * I.IPk * k / NPts;
    R.IB[k] := x;
    R.B[k] := R.LActual * x / (R.N * I.Ae);
  end;
  { R_ac/R_dc vs frekvens 1 kHz .. 10 MHz }
  NPts := 80;
  SetLength(R.FAc, NPts + 1);
  SetLength(R.RacSolid, NPts + 1);
  SetLength(R.RacLitz, NPts + 1);
  for k := 0 to NPts do
  begin
    fq := 1e3 * Power(1e4, k / NPts);
    dl := SkinDepth(R.Rho, fq);
    R.FAc[k] := fq;
    R.RacSolid[k] := RacRdcRound(R.DWire, dl);
    if R.UseLitz then R.RacLitz[k] := RacRdcRound(R.LitzStrandD, dl)
    else R.RacLitz[k] := NaN;
  end;
  R.OK := True;
  Result := R;
end;

{ ================================================================= Pierce }

function PierceRNeg(Gm, Omega, C1, C2, C0: Double): Double;
var
  Den: Double;
begin
  Den := Sqr(Gm * C0) + Sqr(Omega) * Sqr(C1 * C2 + C0 * (C1 + C2));
  if Den <= 0 then Exit(NaN);
  Result := -Gm * C1 * C2 / Den;
end;

function DefaultPierce: TPierceInput;
begin
  { 16 MHz SMD-krystal, MCU-oscillator }
  Result.F := 16e6;
  Result.CL := 10e-12;
  Result.CStray := 3e-12;
  Result.C0 := 2e-12;
  Result.Cm := 4e-15;
  Result.ESR := 60;
  Result.Gm := 10e-3;
  Result.Ratio := 1;
  Result.VPP := 1.0;
  Result.DLMax := 200e-6;
  Result.Series := esE12;
end;

function AnalyzePierce(const I: TPierceInput): TPierceResult;
var
  R: TPierceResult;
  W, Cs, C, Best, V: Double;
  k, N: Integer;
begin
  R := Default(TPierceResult);
  R.OK := False;
  if not (Fin(I.F) and Fin(I.CL) and Fin(I.CStray) and Fin(I.C0) and Fin(I.Cm) and
    Fin(I.ESR) and Fin(I.Gm) and Fin(I.Ratio) and Fin(I.VPP) and Fin(I.DLMax)) then
  begin
    R.Msg := 'Ugyldigt tal i indtastningen.';
    Exit(R);
  end;
  if (I.F <= 0) or (I.CL <= 0) or (I.CStray < 0) or (I.C0 < 0) or (I.Cm < 0) or
    (I.ESR <= 0) or (I.Gm <= 0) or (I.Ratio <= 0) or (I.VPP <= 0) or (I.DLMax <= 0) then
  begin
    R.Msg := 'f, C_L, ESR, g_m, C2/C1, V_pp og DL_max skal være > 0; C_stray, C0 og C_m ≥ 0.';
    Exit(R);
  end;
  if I.CStray >= I.CL then
  begin
    R.Msg := 'C_stray skal være mindre end krystallets C_L.';
    Exit(R);
  end;
  W := 2 * Pi * I.F;
  Cs := I.CL - I.CStray;              { krævet seriekombination C1·C2/(C1+C2) }
  R.C1Ideal := Cs * (1 + I.Ratio) / I.Ratio;
  R.C2Ideal := I.Ratio * R.C1Ideal;
  R.C1 := ENearest(R.C1Ideal, I.Series);
  R.C2 := ENearest(R.C2Ideal, I.Series);
  R.CLActual := R.C1 * R.C2 / (R.C1 + R.C2) + I.CStray;
  R.PullPpm := I.Cm / 2 * (1 / (I.C0 + R.CLActual) - 1 / (I.C0 + I.CL)) * 1e6;
  { C_stray (ben + print) ligger over krystallet, dvs. parallelt med C0 }
  R.RNeg := PierceRNeg(I.Gm, W, R.C1, R.C2, I.C0 + I.CStray);
  R.Margin := Abs(R.RNeg) / I.ESR;
  R.GmCrit := 4 * I.ESR * Sqr(W) * Sqr(I.C0 + R.CLActual);
  R.GainMargin := I.Gm / R.GmCrit;
  R.DL := I.ESR * Sqr(Pi * I.F * (I.C0 + R.CLActual) * I.VPP) / 2;
  R.DLOK := R.DL <= I.DLMax;
  R.RExt := 1 / (W * R.C2);
  { |R_neg| vs C (C1 = C2 = C) }
  N := 100;
  SetLength(R.CSweep, N + 1);
  SetLength(R.RNegSweep, N + 1);
  Best := 0;
  R.COpt := NaN;
  for k := 0 to N do
  begin
    C := 1e-12 * Power(200, k / N);       { 1 pF .. 200 pF }
    V := Abs(PierceRNeg(I.Gm, W, C, C, I.C0 + I.CStray));
    R.CSweep[k] := C;
    R.RNegSweep[k] := V;
    if V > Best then
    begin
      Best := V;
      R.COpt := C;
    end;
  end;
  R.RNegMaxAbs := Best;
  R.OK := True;
  Result := R;
end;

{ ==================================================================== 555 }

function Default555: T555Input;
begin
  Result.Mode := tmAstable;
  Result.Kind := ttNE555;
  Result.VCC := 5;
  Result.FTarget := 1e3;
  Result.DutyTarget := 0.6;
  Result.TTarget := 10e-3;
  Result.C := 10e-9;
  Result.UseDiode := False;
  Result.VF := 0.6;
  Result.Series := esE24;
end;

function ChargeTime(R, C, VC, VCC: Double): Double;
var
  Num, Den: Double;
begin
  { fra V_cc/3 til 2V_cc/3 mod asymptote VC }
  Num := VC - VCC / 3;
  Den := VC - 2 * VCC / 3;
  if (Den <= 0) or (Num <= 0) then Exit(Infinity);
  Result := R * C * Ln(Num / Den);
end;

function Analyze555(const I: T555Input): T555Result;
var
  R: T555Result;
  VC, KH, T, dt, Per, V, tEnd, Ith: Double;
  k, N: Integer;
  Charging: Boolean;
begin
  R := Default(T555Result);
  R.OK := False;
  if not (Fin(I.VCC) and Fin(I.FTarget) and Fin(I.DutyTarget) and Fin(I.TTarget) and
    Fin(I.C) and Fin(I.VF)) then
  begin
    R.Msg := 'Ugyldigt tal i indtastningen.';
    Exit(R);
  end;
  if (I.VCC <= 0) or (I.C <= 0) then
  begin
    R.Msg := 'V_CC og C skal være > 0.';
    Exit(R);
  end;
  if (I.Kind = ttNE555) and ((I.VCC < 4.5) or (I.VCC > 16)) then
  begin
    R.Msg := 'NE555 kræver 4,5 V ≤ V_CC ≤ 16 V (brug CMOS-typen, fx TLC555, ved lavere spænding).';
    Exit(R);
  end;
  if (I.Kind = ttCMOS) and ((I.VCC < 1.5) or (I.VCC > 18)) then
  begin
    R.Msg := 'CMOS-555 (TLC555/ICM7555) kræver 1,5 V ≤ V_CC ≤ 18 V.';
    Exit(R);
  end;
  R.CE := ENearest(I.C, I.Series);
  { tærskelstrøm: NE555 ~ 0,25 µA, CMOS ~ 10 pA (praktisk grænse 20 MΩ) }
  if I.Kind = ttNE555 then
  begin
    Ith := 0.25e-6;
    R.RMaxTotal := I.VCC / (3 * Ith);
  end
  else
    R.RMaxTotal := 20e6;
  R.Warn := '';
  if I.Mode = tmAstable then
  begin
    if (I.FTarget <= 0) or (I.DutyTarget <= 0) or (I.DutyTarget >= 1) then
    begin
      R.Msg := 'f > 0 og 0 < duty < 1.';
      Exit(R);
    end;
    if I.UseDiode then
    begin
      if (I.VF < 0) or (I.VF >= I.VCC / 3) then
      begin
        R.Msg := 'Diodens V_f skal være mellem 0 og V_CC/3.';
        Exit(R);
      end;
      VC := I.VCC - I.VF;
    end
    else
    begin
      if I.DutyTarget <= 0.5 then
      begin
        R.Msg := 'Uden diode over R_B er duty > 50 %. Vælg diode for duty ≤ 50 %.';
        Exit(R);
      end;
      VC := I.VCC;
    end;
    KH := Ln((VC - I.VCC / 3) / (VC - 2 * I.VCC / 3));
    { ideelle værdier med den valgte C (E-serie) }
    R.RBIdeal := (1 - I.DutyTarget) / I.FTarget / (R.CE * Ln(2));
    if I.UseDiode then
      R.RAIdeal := I.DutyTarget / I.FTarget / (R.CE * KH)
    else
      R.RAIdeal := I.DutyTarget / I.FTarget / (R.CE * KH) - R.RBIdeal;
    if R.RAIdeal <= 0 then
    begin
      R.Msg := 'Duty-cyklen kan ikke nås med disse værdier.';
      Exit(R);
    end;
    R.RA := ENearest(R.RAIdeal, I.Series);
    R.RB := ENearest(R.RBIdeal, I.Series);
    if I.UseDiode then R.THigh := ChargeTime(R.RA, R.CE, VC, I.VCC)
    else R.THigh := ChargeTime(R.RA + R.RB, R.CE, VC, I.VCC);
    R.TLow := R.RB * R.CE * Ln(2);
    R.Freq := 1 / (R.THigh + R.TLow);
    R.Duty := R.THigh / (R.THigh + R.TLow);
    R.FErrPct := (R.Freq / I.FTarget - 1) * 100;
    R.DutyErr := (R.Duty - I.DutyTarget) * 100;
    R.TPulse := NaN;
    R.TErrPct := NaN;
    if (I.Kind = ttNE555) and (R.RA < 1e3) then
      R.Warn := 'R_A < 1 kΩ: afladningstransistoren (NE555) belastes med V_CC/R_A. ';
    if R.RA + R.RB > R.RMaxTotal then
      R.Warn := R.Warn + 'R_A + R_B over grænsen for tærskelstrømmen. ';
    { bølgeform: 2,5 perioder, start i første opladning fra V_cc/3 }
    Per := R.THigh + R.TLow;
    tEnd := 2.5 * Per;
    N := 800;
    SetLength(R.T, N + 1);
    SetLength(R.VCap, N + 1);
    SetLength(R.VOut, N + 1);
    dt := tEnd / N;
    for k := 0 to N do
    begin
      T := k * dt;
      T := T - Per * Floor(T / Per);
      Charging := T < R.THigh;
      if Charging then
      begin
        if I.UseDiode then
          V := VC - (VC - I.VCC / 3) * SafeExp(-T / (R.RA * R.CE))
        else
          V := VC - (VC - I.VCC / 3) * SafeExp(-T / ((R.RA + R.RB) * R.CE));
      end
      else
        V := 2 * I.VCC / 3 * SafeExp(-(T - R.THigh) / (R.RB * R.CE));
      R.T[k] := k * dt;
      R.VCap[k] := V;
      if Charging then R.VOut[k] := I.VCC else R.VOut[k] := 0;
    end;
  end
  else
  begin
    if I.TTarget <= 0 then
    begin
      R.Msg := 'Pulsvarigheden skal være > 0.';
      Exit(R);
    end;
    R.RAIdeal := I.TTarget / (R.CE * Ln(3));
    R.RA := ENearest(R.RAIdeal, I.Series);
    R.RBIdeal := NaN;
    R.RB := NaN;
    R.TPulse := R.RA * R.CE * Ln(3);
    R.TErrPct := (R.TPulse / I.TTarget - 1) * 100;
    R.Freq := NaN;
    R.Duty := NaN;
    R.THigh := R.TPulse;
    R.TLow := NaN;
    if (I.Kind = ttNE555) and (R.RA < 1e3) then
      R.Warn := 'R < 1 kΩ: afladningstransistoren (NE555) belastes med V_CC/R. ';
    if R.RA > R.RMaxTotal then
      R.Warn := R.Warn + 'R over grænsen for tærskelstrømmen. ';
    tEnd := 1.6 * R.TPulse;
    N := 600;
    SetLength(R.T, N + 1);
    SetLength(R.VCap, N + 1);
    SetLength(R.VOut, N + 1);
    dt := tEnd / N;
    for k := 0 to N do
    begin
      T := k * dt;
      if T < R.TPulse then
      begin
        V := I.VCC * (1 - SafeExp(-T / (R.RA * R.CE)));
        R.VOut[k] := I.VCC;
      end
      else
      begin
        V := 0;
        R.VOut[k] := 0;
      end;
      R.T[k] := T;
      R.VCap[k] := V;
    end;
  end;
  R.OK := True;
  Result := R;
end;

{ ================================================================== Zener }

function DefaultZener: TZenerInput;
begin
  { 5,1 V/500 mW-zener (BZX55-klasse) fra 12 V ± 10 % }
  Result.VInMin := 10.8;
  Result.VInMax := 13.2;
  Result.VZ := 5.1;
  Result.TolPct := 5;
  Result.IZT := 5e-3;
  Result.RZ := 60;
  Result.IZMin := 1e-3;
  Result.ILMin := 0;
  Result.ILMax := 10e-3;
  Result.PZMax := 0.5;
  Result.Series := esE24;
end;

function ZenerIZ(VIn, VZ0, RZ, Rs, IL: Double): Double;
begin
  Result := ((VIn - VZ0) / Rs - IL) / (1 + RZ / Rs);
end;

function AnalyzeZener(const I: TZenerInput): TZenerResult;
var
  R: TZenerResult;
  VZ0Max, VZ0Min, VZMax, VZMin, Iz2, V: Double;
  k, N: Integer;
begin
  R := Default(TZenerResult);
  R.OK := False;
  if not (Fin(I.VInMin) and Fin(I.VInMax) and Fin(I.VZ) and Fin(I.TolPct) and Fin(I.IZT) and
    Fin(I.RZ) and Fin(I.IZMin) and Fin(I.ILMin) and Fin(I.ILMax) and Fin(I.PZMax)) then
  begin
    R.Msg := 'Ugyldigt tal i indtastningen.';
    Exit(R);
  end;
  if (I.VZ <= 0) or (I.TolPct < 0) or (I.TolPct >= 50) or (I.IZT <= 0) or (I.RZ < 0) or
    (I.IZMin <= 0) or (I.ILMin < 0) or (I.ILMax < I.ILMin) or (I.PZMax <= 0) then
  begin
    R.Msg := 'V_Z, I_ZT, I_Z,min og P_Z,max skal være > 0; 0 ≤ tolerance < 50 %; r_z ≥ 0; ' +
      '0 ≤ I_L,min ≤ I_L,max.';
    Exit(R);
  end;
  VZMax := I.VZ * (1 + I.TolPct / 100);
  VZMin := I.VZ * (1 - I.TolPct / 100);
  VZ0Max := VZMax - I.RZ * I.IZT;
  VZ0Min := VZMin - I.RZ * I.IZT;
  if (I.VInMax < I.VInMin) or (I.VInMin <= VZMax + I.RZ * I.IZMin) then
  begin
    R.Msg := 'Kræver V_in,min > V_Z,max (inkl. tolerance og r_z·I_Z,min) og V_in,max ≥ V_in,min.';
    Exit(R);
  end;
  { R_s,max: ved V_in,min, I_L,max og V_Z,max skal I_Z ≥ I_Z,min }
  R.RsMax := (I.VInMin - VZ0Max - I.RZ * I.IZMin) / (I.ILMax + I.IZMin);
  R.Rs := ENextDown(R.RsMax, I.Series);
  if R.Rs <= 0 then R.Rs := R.RsMax;
  R.IZLow := ZenerIZ(I.VInMin, VZ0Max, I.RZ, R.Rs, I.ILMax);
  R.IZHigh := ZenerIZ(I.VInMax, VZ0Min, I.RZ, R.Rs, I.ILMin);
  Iz2 := ZenerIZ(I.VInMax, VZ0Max, I.RZ, R.Rs, I.ILMin);
  R.PZ := Max(R.IZHigh * (VZ0Min + I.RZ * R.IZHigh), Iz2 * (VZ0Max + I.RZ * Iz2));
  R.VOutMin := VZ0Min + I.RZ * ZenerIZ(I.VInMin, VZ0Min, I.RZ, R.Rs, I.ILMax);
  R.VOutMax := VZ0Max + I.RZ * Iz2;
  R.PRs := Sqr(I.VInMax - (VZ0Min + I.RZ * R.IZHigh)) / R.Rs;
  if I.RZ > 0 then
  begin
    R.LineReg := I.RZ / (R.Rs + I.RZ);
    R.ROut := I.RZ * R.Rs / (I.RZ + R.Rs);
  end
  else
  begin
    R.LineReg := 0;
    R.ROut := 0;
  end;
  R.PZOK := R.PZ <= I.PZMax;
  N := 40;
  SetLength(R.VIn, N + 1);
  SetLength(R.IZLmin, N + 1);
  SetLength(R.IZLmax, N + 1);
  for k := 0 to N do
  begin
    V := I.VInMin + (I.VInMax - I.VInMin) * k / N;
    R.VIn[k] := V;
    R.IZLmin[k] := Max(0, ZenerIZ(V, I.VZ - I.RZ * I.IZT, I.RZ, R.Rs, I.ILMin));
    R.IZLmax[k] := Max(0, ZenerIZ(V, I.VZ - I.RZ * I.IZT, I.RZ, R.Rs, I.ILMax));
  end;
  R.OK := True;
  Result := R;
end;

{ ==================================================================== LDO }

function DefaultLDO: TLDOInput;
begin
  Result.VInMin := 4.5;
  Result.VInMax := 5.5;
  Result.VOut := 3.3;
  Result.IOut := 0.5;
  Result.IQ := 1e-3;
  Result.VDO := 0.35;
  Result.RthJA := 60;
  Result.TAmb := 60;
  Result.TJMax := 125;
  Result.UsePreR := False;
  Result.Series := esE24;
end;

function AnalyzeLDO(const I: TLDOInput): TLDOResult;
var
  R: TLDOResult;
  k, N: Integer;
  Io, VinLdo: Double;
begin
  R := Default(TLDOResult);
  R.OK := False;
  if not (Fin(I.VInMin) and Fin(I.VInMax) and Fin(I.VOut) and Fin(I.IOut) and Fin(I.IQ) and
    Fin(I.VDO) and Fin(I.RthJA) and Fin(I.TAmb) and Fin(I.TJMax)) then
  begin
    R.Msg := 'Ugyldigt tal i indtastningen.';
    Exit(R);
  end;
  if (I.VOut <= 0) or (I.IOut <= 0) or (I.IQ < 0) or (I.VDO < 0) or (I.RthJA <= 0) or
    (I.VInMax < I.VInMin) or (I.VInMin <= 0) or (I.TJMax <= I.TAmb) then
  begin
    R.Msg := 'V_out, I_out og R_thJA > 0; I_q, V_DO ≥ 0; 0 < V_in,min ≤ V_in,max; T_J,max > T_a.';
    Exit(R);
  end;
  R.Margin := I.VInMin - I.VOut - I.VDO;
  R.P := (I.VInMax - I.VOut) * I.IOut + I.VInMax * I.IQ;
  R.TJ := I.TAmb + I.RthJA * R.P;
  R.Eff := I.VOut * I.IOut / (I.VInMax * (I.IOut + I.IQ));
  R.EffMin := I.VOut * I.IOut / (I.VInMin * (I.IOut + I.IQ));
  if I.VInMax > I.VOut then
    R.IOutMaxThermal := ((I.TJMax - I.TAmb) / I.RthJA - I.VInMax * I.IQ) / (I.VInMax - I.VOut)
  else
    R.IOutMaxThermal := Infinity;
  { formodstand: tager spænding fra LDO'en, men bevarer dropout ved V_in,min }
  if R.Margin > 0 then
  begin
    R.RPreMax := R.Margin / (I.IOut + I.IQ);
    R.RPre := ENextDown(R.RPreMax, I.Series);
    if R.RPre <= 0 then R.RPre := R.RPreMax;
    R.PRPre := Sqr(I.IOut + I.IQ) * R.RPre;
    VinLdo := I.VInMax - (I.IOut + I.IQ) * R.RPre;
    R.PLDOWithR := (VinLdo - I.VOut) * I.IOut + VinLdo * I.IQ;
    R.TJWithR := I.TAmb + I.RthJA * R.PLDOWithR;
  end
  else
  begin
    R.RPreMax := NaN;
    R.RPre := NaN;
    R.PRPre := NaN;
    R.PLDOWithR := NaN;
    R.TJWithR := NaN;
  end;
  N := 40;
  SetLength(R.IOutSweep, N + 1);
  SetLength(R.TJSweep, N + 1);
  SetLength(R.TJSweepR, N + 1);
  for k := 0 to N do
  begin
    Io := 1.5 * I.IOut * k / N;
    R.IOutSweep[k] := Io;
    R.TJSweep[k] := I.TAmb + I.RthJA * ((I.VInMax - I.VOut) * Io + I.VInMax * I.IQ);
    if I.UsePreR and (R.Margin > 0) then
    begin
      VinLdo := Max(I.VOut, I.VInMax - (Io + I.IQ) * R.RPre);
      R.TJSweepR[k] := I.TAmb + I.RthJA * ((VinLdo - I.VOut) * Io + VinLdo * I.IQ);
    end
    else
      R.TJSweepR[k] := NaN;
  end;
  R.OK := True;
  Result := R;
end;

end.
