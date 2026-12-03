{ ============================================================================
  EE-Suite Pro  -  uEngine_Mod3_SMPS.pas
  Modul 3 motor: switch-mode effekttrin og kontrolsløjfe-kompensation.

  Topologier: synkron buck, boost, inverterende buck-boost og flyback.

  Effekttrin (CCM, med tab)
  -------------------------
  D findes ved bisektion af spolens volt-sekund-balance
        V_on(D)*D + V_off(D)*(1-D) = 0
  hvor V_on/V_off indeholder R_DS(on), DCR og diodens V_f (eller synkron
  ensretters R_DS(on)) med spolens middelstrøm I_L(D):
        buck:   I_L = I_o            V_on = Vin - I_L(Rh+DCR) - Vo
                                     V_off = -(Vo + I_L(DCR+Rl))
        boost:  I_L = I_o/(1-D)      V_on = Vin - I_L(Rh+DCR)
                                     V_off = Vin - I_L*DCR - Vd - Vo
        inv. buck-boost: I_L = I_o/(1-D)
                                     V_on = Vin - I_L(Rh+DCR)
                                     V_off = -(|Vo| + I_L*DCR + Vd)
        flyback (primærhenført, n = Np/Ns): I_Lm = I_o/(n(1-D))
                                     V_on = Vin - I_Lm(Rh+DCR)
                                     V_off = -(n(Vo + Vd) + I_Lm*DCR)
  Ripple dI = V_on*D/(L*fsw).  RMS af trapez:  I*sqrt(D*(1 + r^2/12)).

  DCM (tabsfri på nær Vd), ladnings-/energibalance:
        buck:  D = sqrt( 2*Io*L*f*Vo / ((Vin-Vo)*Vin) )
        boost: Ipk = sqrt( 2*Io*(Vo+Vd-Vin)/(L*f) ),  D = Ipk*L*f/Vin
        buck-boost/flyback: Ipk = sqrt( 2*Io*(Vo+Vd)/(L*f) ) (primær),
                            D = Ipk*L*f/Vin
  CCM/DCM-grænsen: dI/2 = I_L.  L_krit = den L hvor dI = 2*I_L.

  Udgangsripple
        buck:   dV_C = dI/(8 f C),  dV_ESR = dI*ESR,  dV_ESL = ESL*Vin/L
        pulserende udgang (boost, buck-boost, flyback):
                dV_C = Io*D/(f C),  dV_ESR = I_pk,sek*ESR,  dV_ESL = ESL*I_pk,sek/t_r

  Små-signal-model (spænding fra duty, Gvd)
        buck CCM (eksakt gennemsnitsmodel):
            Gvd = Vin * Zp / (Zp + DCR + sL),  Zp = R || (ESR + 1/sC)
        boost / buck-boost / flyback CCM (kanonisk model, L_e = L_s/(1-D)^2):
            Gvd = Gd0 (1 - s/w_rhp)(1 + s*ESR*C) / (1 + s/(Q w0) + s^2/w0^2)
            boost:  Gd0 = Vo/(1-D),          w_rhp = (1-D)^2 R / L
            bb:     Gd0 = |Vo|/(D(1-D)),     w_rhp = (1-D)^2 R / (D L)
            flyback: som bb med L_s = Lp/n^2
            w0 = 1/sqrt(L_e C),  1/Q = sqrt(L_e/C)/R + (DCR_e)*sqrt(C/L_e)
        DCM (Erickson & Maksimovic, reduceret orden):
            buck:  Gd0 = 2Vo/D (1-M)/(2-M),  w_p = (2-M)/((1-M) R C)
            boost: Gd0 = 2Vo/D (M-1)/(2M-1), w_p = (2M-1)/((M-1) R C)
            bb/flyback: Gd0 = Vo/D,          w_p = 2/(R C)
        PWM-modulator: 1/V_ramp.

  Kompensation (K-faktor, Venable 1983) med inverterende fejlforstærker,
  R1 fra udgangen til minus-indgangen:
        Boost = PM - P_plant(fc) - 90
        Type II:  K = tan(Boost/2 + 45)
                  C2 = 1/(2 pi fc G K R1), C1 = C2(K^2-1), R2 = K/(2 pi fc C1)
        Type III: K = tan^2(Boost/4 + 45)
                  C2 = 1/(2 pi fc G R1), C1 = C2(K-1), R2 = sqrt(K)/(2 pi fc C1)
                  R3 = R1/(K-1),        C3 = 1/(2 pi fc sqrt(K) R3)
        G = 1/|Gvd(fc)/Vramp|.  R_bias = R1*Vref/(Vo - Vref).

  Peak current mode (Etape 16, Ridley 1991, kontrolleret mod en cyklus-for-
  cyklus switching-simulering): gennemsnitsmodellen (i_L, v_C) lukkes med
        d = Fm*(v_c - Ri*He(s)*i_L + kf*v_on + kr*v_off)
        Fm = 1/((Sn + Se)*Ts),  Sn = Ri*V_on/L,  mc = 1 + Se/Sn
        He(s) = 1 + s/(wn*Qz) + s^2/wn^2,  wn = pi*fsw,  Qz = -2/pi
        kf = -D*Ts*Ri/L*(1 - D/2),  kr = D'^2*Ts*Ri/(2L)
  v_on/v_off er spolespændingen i on/off-tid (buck: Vin-Vo og Vo; boost: Vin og
  Vo-Vin; buck-boost og flyback (primærhenført): Vin og n*Vo).  Plantens
  dobbeltpol ved fsw/2 har Qp = 1/(pi*(mc*D' - 0.5)); subharmonisk stabilitet
  kræver mc*D' > 0.5.  Automatisk slope compensation vælger Se, så Qp <= Qp,mål
  ved alle tre Vin.  Kompensatoren dimensioneres med samme K-faktor-metode.
  Kompensatoren evalueres derefter eksakt ud fra komponentværdierne
  (evt. afrundet til E-serie), og fc, fasemargin og forstærkningsmargin
  aflæses af det beregnede sløjfeforstærkningsplot.
  ============================================================================ }
unit uEngine_Mod3_SMPS;

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}

interface

uses
  SysUtils, Math, Types, uComplex, uCore_ESeries, uCore_WorstCase;

type
  TSMPSTopology = (stBuck, stBoost, stBuckBoost, stFlyback);
  TSMPSMode = (smCCM, smDCM);
  TCompType = (ctTypeII, ctTypeIII);
  TCtlMode = (cmVoltage, cmPeakCurrent);

const
  SMPSTopologyNames: array[TSMPSTopology] of string = (
    'Synkron buck', 'Boost', 'Inverterende buck-boost', 'Flyback');
  SMPSModeNames: array[TSMPSMode] of string = ('CCM', 'DCM');
  CompTypeNames: array[TCompType] of string = ('Type II', 'Type III');
  CtlModeNames: array[TCtlMode] of string = ('Voltage mode (PWM-rampe)', 'Peak current mode');

type
  TSMPSInput = record
    Topology: TSMPSTopology;
    DesignMode: TSMPSMode;     { tilstand L dimensioneres til }
    VinMin, VinNom, VinMax: Double;
    Vout: Double;              { størrelse (positiv), også for inverterende }
    Iout: Double;
    Fsw: Double;
    RippleRatio: Double;       { dI/I_L i CCM ved værste Vin }
    DCMFactor: Double;         { L = faktor * L_krit,min i DCM }
    LOverride: Double;         { > 0: brug denne L (primær for flyback) }
    RdsHigh: Double;           { hovedkontakt }
    RdsLow: Double;            { synkron ensretter }
    Synchronous: Boolean;      { boost/bb/flyback: synkron ensretning }
    Vf: Double;                { diode-fald }
    DCR: Double;               { spolens DCR (flyback: primærhenført samlet) }
    NRatio: Double;            { flyback Np/Ns; 0 = automatisk fra DMax }
    DMax: Double;              { flyback: duty ved VinMin til automatisk n }
    Cout: Double;
    ESR: Double;
    ESL: Double;
    DeltaVTarget: Double;      { ønsket udgangsripple pk-pk }
    TTrans: Double;            { kontaktens skiftetid (stige- = faldtid) }
  end;

  TOperatingPoint = record
    OK: Boolean;
    Vin: Double;
    Mode: TSMPSMode;
    D: Double;
    D2: Double;                { afmagnetiseringsandel (DCM), 1-D i CCM }
    IL: Double;                { middelstrøm i spolen (primær) }
    DeltaI: Double;
    IPk: Double;               { primær/spole top }
    IPkSec: Double;            { sekundær/udgangsdiode top }
    ILRms: Double;
    ISwRms: Double;
    ISwAvg: Double;
    IRectRms: Double;
    IRectAvg: Double;
    ICoutRms: Double;
    ICinRms: Double;
    IinAvg: Double;
    VSwStress: Double;
    VRectStress: Double;
    LCrit: Double;
    DVCap, DVESR, DVESL, DVTotal: Double;
    PCondSw, PCondRect, PDCR, PSwitching, PLoss: Double;
    Efficiency: Double;
  end;

  TSMPSResult = record
    OK: Boolean;
    Msg: string;
    L: Double;                 { valgt L (primær) }
    LCritMin: Double;
    N: Double;                 { flyback Np/Ns (1 ellers) }
    OP: array[0..2] of TOperatingPoint;   { VinMin, VinNom, VinMax }
    CoutMin: Double;           { kun kapacitiv ripple = mål }
    ESRMax: Double;            { kun ESR-ripple = mål }
    ESLMax: Double;
    FRHP: Double;              { højreplan-nul ved VinMin (NaN hvis ingen) }
    F0: Double;                { LC-dobbeltpol ved VinNom (CCM) }
    FESR: Double;
  end;

  TCompInput = record
    CType: TCompType;
    VRamp: Double;
    VRef: Double;
    R1: Double;
    Fc: Double;                { 0 = automatisk }
    PMTarget: Double;          { grader }
    RoundE: Boolean;
    ESeriesR: TESeries;
    ESeriesC: TESeries;
    { peak current mode (Etape 16) }
    Control: TCtlMode;
    Ri: Double;                { strømmålingens forstærkning R_sense*A_cs [V/A] }
    SlopeAuto: Boolean;        { True: Se vælges ud fra QpTarget }
    VSlope: Double;            { fast rampe: amplitude pr. periode [V] }
    QpTarget: Double;          { største Qp ved fsw/2 (automatisk Se) }
  end;

  TCompResult = record
    OK: Boolean;
    Msg: string;
    FcTarget: Double;
    PlantGainDB: Double;
    PlantPhase: Double;
    Boost: Double;
    K: Double;
    BoostClamped: Boolean;
    R1, R2, R3, C1, C2, C3, RBias: Double;      { anvendte (evt. afrundede) }
    R2i, R3i, C1i, C2i, C3i: Double;            { ideelle }
    Fz1, Fz2, Fp1, Fp2: Double;
    Fc: Double;                { opnået krydsningsfrekvens }
    PM: Double;
    GM: Double;                { dB, NaN hvis fasen ikke krydser -180 }
    F180: Double;
    Freq: TDoubleDynArray;
    PlantDB, PlantPh, CompDB, CompPh, LoopDB, LoopPh: TDoubleDynArray;
    { peak current mode }
    Se: Double;                { ekstern rampe [V/s] (målt side) }
    VSlope: Double;            { Se/fsw [V] }
    Sn, Sf: array[0..2] of Double;  { on/off-hældning af Ri*i_L ved VinMin/Nom/Max [V/s] }
    Mc, Qp: array[0..2] of Double;  { NaN hvis driftspunktet ikke er CCM }
    SubOK: Boolean;            { mc*D' > 0.5 i alle CCM-driftspunkter }
    VcPk: Double;              { fejlforstærkerens udgang ved fuld last, Vin nom [V] }
    GvcDC: Double;             { |Gvc(0)| [V/V] }
  end;

function DefaultSMPS: TSMPSInput;
function DefaultComp: TCompInput;
function AnalyzeSMPS(const S: TSMPSInput): TSMPSResult;
function EvalOperatingPoint(const S: TSMPSInput; const Vin, L, N: Double): TOperatingPoint;
{ Gvd(j*2*pi*f) ved VinNom (inkl. 1/V_ramp ikke medregnet) }
function PlantGvd(const S: TSMPSInput; const R: TSMPSResult; const F: Double): Complex;
function CompZfOverZin(const CT: TCompType; const R1, R2, R3, C1, C2, C3, F: Double): Complex;
function DesignCompensation(const S: TSMPSInput; const R: TSMPSResult;
  const CI: TCompInput): TCompResult;
{ kontrol-til-udgang: voltage mode Gvd/V_ramp, peak current mode Gvc (Ridley) med rampen Se }
function PlantCtl(const S: TSMPSInput; const R: TSMPSResult; const CI: TCompInput;
  const Se, F: Double): Complex;
{ peak current mode: hældninger (målt side) i et driftspunkt; False uden CCM }
function PCMSlopes(const S: TSMPSInput; const R: TSMPSResult; const OP: TOperatingPoint;
  const Ri: Double; out Sn, Sf: Double): Boolean;
{ automatisk eller fast Se [V/s] }
function PCMSe(const S: TSMPSInput; const R: TSMPSResult; const CI: TCompInput): Double;
{ sløjfens krydsningsfrekvens og fasemargin for givne komponentværdier (samme sweep som
  DesignCompensation); False hvis 0 dB ikke krydses }
function EvalLoop(const S: TSMPSInput; const R: TSMPSResult; const CI: TCompInput; Se,
  R1, R2, R3, C1, C2, C3, FStart: Double; out Fc, PM: Double): Boolean;
{ fælles worst-case (Etape 15): udgangsripple og spolens topstrøm over V_in,min..V_in,max
  med L- og C_out-tolerance; sløjfens f_c og PM med L, C_out og kompensationens R/C }
procedure SMPSRippleWorstCase(const S: TSMPSInput; const R: TSMPSResult; const WS: TWCSettings;
  out Vars: TWCVarArray; out WDV, WIPk: TWCResult);
procedure CompWorstCase(const S: TSMPSInput; const R: TSMPSResult; const CI: TCompInput;
  const C: TCompResult; const WS: TWCSettings; out Vars: TWCVarArray; out WFc, WPM: TWCResult);
{ Tidsforløb af spolestrøm (primær), kontakt- og ensretterstrøm over 2 perioder }
procedure Waveforms(const S: TSMPSInput; const R: TSMPSResult; const OP: TOperatingPoint;
  NPts: Integer; out T, IL, ISw, IRect: TDoubleDynArray);

implementation

function Cx(const Re, Im: Double): Complex; inline;
begin
  Result.re := Re;
  Result.im := Im;
end;

function CAbsX(const Z: Complex): Double; inline;
begin
  Result := Hypot(Z.re, Z.im);
end;

function CArgDeg(const Z: Complex): Double; inline;
begin
  Result := ArcTan2(Z.im, Z.re) * 180 / Pi;
end;

function DefaultSMPS: TSMPSInput;
begin
  Result := Default(TSMPSInput);
  Result.Topology := stBuck;
  Result.DesignMode := smCCM;
  Result.VinMin := 10;
  Result.VinNom := 12;
  Result.VinMax := 14;
  Result.Vout := 3.3;
  Result.Iout := 5;
  Result.Fsw := 500e3;
  Result.RippleRatio := 0.3;
  Result.DCMFactor := 0.7;
  Result.LOverride := 0;
  Result.RdsHigh := 10e-3;
  Result.RdsLow := 5e-3;
  Result.Synchronous := False;
  Result.Vf := 0.45;
  Result.DCR := 8e-3;
  Result.NRatio := 0;
  Result.DMax := 0.45;
  Result.Cout := 100e-6;
  Result.ESR := 5e-3;
  Result.ESL := 1e-9;
  Result.DeltaVTarget := 33e-3;
  Result.TTrans := 10e-9;
end;

function DefaultComp: TCompInput;
begin
  Result := Default(TCompInput);
  Result.CType := ctTypeIII;
  Result.VRamp := 1.0;
  Result.VRef := 0.8;
  Result.R1 := 10e3;
  Result.Fc := 0;
  Result.PMTarget := 55;
  Result.RoundE := True;
  Result.ESeriesR := esE96;
  Result.ESeriesC := esE12;
  Result.Control := cmVoltage;
  Result.Ri := 0.1;
  Result.SlopeAuto := True;
  Result.VSlope := 0.2;
  Result.QpTarget := 1.0;
end;

{ --------------------------------------------------------- effekttrin }

function IsBuck(const S: TSMPSInput): Boolean; inline;
begin
  Result := S.Topology = stBuck;
end;

{ ensretterfald ved strømmen I (sekundær side for flyback) }
function RectDrop(const S: TSMPSInput; const I: Double): Double;
begin
  if S.Synchronous then Result := I * S.RdsLow else Result := S.Vf;
end;

{ Volt-sekund-ubalance (CCM) som funktion af D }
function VSBalance(const S: TSMPSInput; const Vin, N, D: Double;
  out Von, IL: Double): Double;
var
  Voff, ISec: Double;
begin
  case S.Topology of
    stBuck:
      begin
        IL := S.Iout;
        Von := Vin - IL * (S.RdsHigh + S.DCR) - S.Vout;
        Voff := -(S.Vout + IL * (S.DCR + S.RdsLow));
      end;
    stBoost:
      begin
        IL := S.Iout / (1 - D);
        Von := Vin - IL * (S.RdsHigh + S.DCR);
        Voff := Vin - IL * S.DCR - RectDrop(S, IL) - S.Vout;
      end;
    stBuckBoost:
      begin
        IL := S.Iout / (1 - D);
        Von := Vin - IL * (S.RdsHigh + S.DCR);
        Voff := -(S.Vout + IL * S.DCR + RectDrop(S, IL));
      end;
  else { flyback }
    begin
      IL := S.Iout / (N * (1 - D));
      ISec := IL * N;
      Von := Vin - IL * (S.RdsHigh + S.DCR);
      Voff := -(N * (S.Vout + RectDrop(S, ISec)) + IL * S.DCR);
    end;
  end;
  Result := Von * D + Voff * (1 - D);
end;

function SolveDutyCCM(const S: TSMPSInput; const Vin, N: Double; out D, Von, IL: Double): Boolean;
var
  Lo, Hi, Mid, FLo, FMid: Double;
  i: Integer;
begin
  Lo := 1e-6;
  Hi := 0.98;
  FLo := VSBalance(S, Vin, N, Lo, Von, IL);
  if VSBalance(S, Vin, N, Hi, Von, IL) * FLo > 0 then
  begin
    D := NaN;
    Exit(False);
  end;
  for i := 1 to 80 do
  begin
    Mid := 0.5 * (Lo + Hi);
    FMid := VSBalance(S, Vin, N, Mid, Von, IL);
    if FMid * FLo > 0 then
    begin
      Lo := Mid;
      FLo := FMid;
    end
    else
      Hi := Mid;
  end;
  D := 0.5 * (Lo + Hi);
  VSBalance(S, Vin, N, D, Von, IL);
  Result := True;
end;

function TrapRms(const IAvg, DI, Frac: Double): Double; inline;
begin
  { RMS af trapez (middel IAvg, pk-pk DI) til stede i andel Frac af perioden }
  Result := Sqrt(Max(Frac, 0) * (IAvg * IAvg + DI * DI / 12));
end;

function EvalOperatingPoint(const S: TSMPSInput; const Vin, L, N: Double): TOperatingPoint;
var
  D, Von, IL, Vd, Ipk, D2, ISec, M, Po: Double;
  CCMok: Boolean;
begin
  Result := Default(TOperatingPoint);
  Result.Vin := Vin;
  Result.OK := False;
  CCMok := SolveDutyCCM(S, Vin, N, D, Von, IL);
  if not CCMok then Exit;
  Result.DeltaI := Von * D / (L * S.Fsw);
  Result.LCrit := Von * D / (2 * IL * S.Fsw);
  Po := S.Vout * S.Iout;
  if Result.DeltaI / 2 <= IL then
  begin
    { ---------------- CCM ---------------- }
    Result.Mode := smCCM;
    Result.D := D;
    Result.D2 := 1 - D;
    Result.IL := IL;
    Result.IPk := IL + Result.DeltaI / 2;
    Result.ILRms := TrapRms(IL, Result.DeltaI, 1);
    Result.ISwRms := TrapRms(IL, Result.DeltaI, D);
    Result.ISwAvg := IL * D;
    case S.Topology of
      stFlyback:
        begin
          Result.IPkSec := Result.IPk * N;
          Result.IRectRms := TrapRms(IL * N, Result.DeltaI * N, 1 - D);
          Result.IRectAvg := IL * N * (1 - D);
        end;
    else
      begin
        Result.IPkSec := Result.IPk;
        Result.IRectRms := TrapRms(IL, Result.DeltaI, 1 - D);
        Result.IRectAvg := IL * (1 - D);
      end;
    end;
  end
  else
  begin
    { ---------------- DCM ---------------- }
    Result.Mode := smDCM;
    Vd := S.Vf;
    if S.Synchronous then Vd := 0;
    case S.Topology of
      stBuck:
        begin
          if Vin <= S.Vout then Exit;
          D := Sqrt(2 * S.Iout * L * S.Fsw * S.Vout / ((Vin - S.Vout) * Vin));
          Ipk := (Vin - S.Vout) * D / (L * S.Fsw);
          D2 := Ipk * L * S.Fsw / S.Vout;
          ISec := Ipk;
        end;
      stBoost:
        begin
          if S.Vout + Vd <= Vin then Exit;
          Ipk := Sqrt(2 * S.Iout * (S.Vout + Vd - Vin) / (L * S.Fsw));
          D := Ipk * L * S.Fsw / Vin;
          D2 := Ipk * L * S.Fsw / (S.Vout + Vd - Vin);
          ISec := Ipk;
        end;
      stBuckBoost:
        begin
          Ipk := Sqrt(2 * S.Iout * (S.Vout + Vd) / (L * S.Fsw));
          D := Ipk * L * S.Fsw / Vin;
          D2 := Ipk * L * S.Fsw / (S.Vout + Vd);
          ISec := Ipk;
        end;
    else
      begin
        Ipk := Sqrt(2 * S.Iout * (S.Vout + Vd) / (L * S.Fsw));
        D := Ipk * L * S.Fsw / Vin;
        D2 := Ipk * L * S.Fsw / (N * (S.Vout + Vd));
        ISec := Ipk * N;
      end;
    end;
    Result.D := D;
    Result.D2 := D2;
    Result.IPk := Ipk;
    Result.DeltaI := Ipk;
    Result.IPkSec := ISec;
    Result.IL := Ipk * (D + D2) / 2;
    Result.ILRms := Ipk * Sqrt((D + D2) / 3);
    Result.ISwRms := Ipk * Sqrt(D / 3);
    Result.ISwAvg := Ipk * D / 2;
    Result.IRectRms := ISec * Sqrt(D2 / 3);
    Result.IRectAvg := ISec * D2 / 2;
    if S.Topology = stFlyback then
      Result.ILRms := Ipk * Sqrt(D / 3)   { primærvikling }
  end;
  { indgangsstrøm og kondensatorer }
  case S.Topology of
    stBuck:
      begin
        Result.IinAvg := Result.ISwAvg;
        Result.ICinRms := Sqrt(Max(Sqr(Result.ISwRms) - Sqr(Result.IinAvg), 0));
        if Result.Mode = smCCM then
          Result.ICoutRms := Result.DeltaI / Sqrt(12)
        else
          Result.ICoutRms := Sqrt(Max(Sqr(Result.ILRms) - Sqr(S.Iout), 0));
        Result.VSwStress := Vin;
        Result.VRectStress := Vin;
      end;
    stBoost:
      begin
        Result.IinAvg := Result.IL;
        Result.ICinRms := Sqrt(Max(Sqr(Result.ILRms) - Sqr(Result.IL), 0));
        Result.ICoutRms := Sqrt(Max(Sqr(Result.IRectRms) - Sqr(S.Iout), 0));
        Result.VSwStress := S.Vout + RectDrop(S, Result.IPk);
        Result.VRectStress := S.Vout;
      end;
    stBuckBoost:
      begin
        Result.IinAvg := Result.ISwAvg;
        Result.ICinRms := Sqrt(Max(Sqr(Result.ISwRms) - Sqr(Result.IinAvg), 0));
        Result.ICoutRms := Sqrt(Max(Sqr(Result.IRectRms) - Sqr(S.Iout), 0));
        Result.VSwStress := Vin + S.Vout;
        Result.VRectStress := Vin + S.Vout;
      end;
  else
    begin
      Result.IinAvg := Result.ISwAvg;
      Result.ICinRms := Sqrt(Max(Sqr(Result.ISwRms) - Sqr(Result.IinAvg), 0));
      Result.ICoutRms := Sqrt(Max(Sqr(Result.IRectRms) - Sqr(S.Iout), 0));
      Result.VSwStress := Vin + N * (S.Vout + S.Vf);   { uden lækage-spids }
      Result.VRectStress := S.Vout + Vin / N;
    end;
  end;
  { udgangsripple }
  if (S.Topology = stBuck) and (Result.Mode = smCCM) then
  begin
    Result.DVCap := Result.DeltaI / (8 * S.Fsw * S.Cout);
    Result.DVESR := Result.DeltaI * S.ESR;
    Result.DVESL := S.ESL * Vin / L;
  end
  else if S.Topology = stBuck then
  begin
    { DCM buck: ladning over Io i trekantstrøm, tilnærmet som CCM med Ipk }
    M := Sqr(Max(Result.IPk - S.Iout, 0)) / (2 * Result.IPk) *
      (Result.D + Result.D2) / S.Fsw;
    Result.DVCap := M / S.Cout;
    Result.DVESR := Result.IPk * S.ESR;
    Result.DVESL := S.ESL * Vin / L;
  end
  else
  begin
    { pulserende udgangsstrøm: kondensatoren leverer Io i (1 - D2) af perioden }
    Result.DVCap := S.Iout * (1 - Result.D2) / (S.Fsw * S.Cout);
    Result.DVESR := Result.IPkSec * S.ESR;
    if S.TTrans > 0 then
      Result.DVESL := S.ESL * Result.IPkSec / S.TTrans
    else
      Result.DVESL := 0;
  end;
  Result.DVTotal := Result.DVCap + Result.DVESR + Result.DVESL;
  { tab }
  Result.PCondSw := Sqr(Result.ISwRms) * S.RdsHigh;
  if (S.Topology = stBuck) or S.Synchronous then
    Result.PCondRect := Sqr(Result.IRectRms) * S.RdsLow
  else
    Result.PCondRect := Result.IRectAvg * S.Vf;
  Result.PDCR := Sqr(Result.ILRms) * S.DCR;
  if Result.Mode = smCCM then
    Result.PSwitching := 0.5 * Result.VSwStress * ((Result.IL - Result.DeltaI / 2) +
      (Result.IL + Result.DeltaI / 2)) * S.TTrans * S.Fsw
  else
    Result.PSwitching := 0.5 * Result.VSwStress * Result.IPk * S.TTrans * S.Fsw;
  Result.PLoss := Result.PCondSw + Result.PCondRect + Result.PDCR + Result.PSwitching;
  Result.Efficiency := Po / (Po + Result.PLoss);
  Result.OK := True;
end;

function AnalyzeSMPS(const S: TSMPSInput): TSMPSResult;
var
  Vins: array[0..2] of Double;
  i: Integer;
  N, D, Von, IL, LReq, LC, DVt, Dn, Le, R: Double;
begin
  Result := Default(TSMPSResult);
  Result.FRHP := NaN;
  Result.F0 := NaN;
  Result.FESR := NaN;
  if (S.VinMin <= 0) or (S.VinNom < S.VinMin) or (S.VinMax < S.VinNom) then
  begin
    Result.Msg := 'Kræver 0 < Vin,min <= Vin,nom <= Vin,max';
    Exit;
  end;
  if (S.Vout <= 0) or (S.Iout <= 0) or (S.Fsw <= 0) then
  begin
    Result.Msg := 'Vout, Iout og fsw skal være > 0';
    Exit;
  end;
  if (S.Cout <= 0) or (S.ESR < 0) or (S.ESL < 0) then
  begin
    Result.Msg := 'Cout skal være > 0, ESR og ESL >= 0';
    Exit;
  end;
  if (S.RdsHigh < 0) or (S.RdsLow < 0) or (S.DCR < 0) or (S.Vf < 0) then
  begin
    Result.Msg := 'Modstande og V_f må ikke være negative';
    Exit;
  end;
  if (S.Topology = stBuck) and (S.VinMin <= S.Vout) then
  begin
    Result.Msg := 'Buck kræver Vin,min > Vout';
    Exit;
  end;
  if (S.Topology = stBoost) and (S.VinMax >= S.Vout) then
  begin
    Result.Msg := 'Boost kræver Vin,max < Vout';
    Exit;
  end;
  if (S.RippleRatio <= 0) or (S.RippleRatio >= 2) then
  begin
    Result.Msg := 'Ripple-forhold r skal ligge i (0; 2)';
    Exit;
  end;
  Vins[0] := S.VinMin;
  Vins[1] := S.VinNom;
  Vins[2] := S.VinMax;
  { flyback-omsætning }
  N := 1;
  if S.Topology = stFlyback then
  begin
    if S.NRatio > 0 then
      N := S.NRatio
    else
    begin
      if (S.DMax <= 0.05) or (S.DMax >= 0.95) then
      begin
        Result.Msg := 'Flyback: D_max skal ligge i (0.05; 0.95)';
        Exit;
      end;
      N := S.DMax * S.VinMin / ((1 - S.DMax) * (S.Vout + S.Vf));
    end;
  end;
  Result.N := N;
  { L_krit over Vin-området og CCM-krav fra ripple-forhold }
  Result.LCritMin := Infinity;
  LReq := 0;
  for i := 0 to 2 do
  begin
    if not SolveDutyCCM(S, Vins[i], N, D, Von, IL) then
    begin
      Result.Msg := Format('Ingen gyldig duty cycle ved Vin = %g V (tab for store?)', [Vins[i]]);
      Exit;
    end;
    LC := Von * D / (2 * IL * S.Fsw);
    Result.LCritMin := Min(Result.LCritMin, LC);
    LReq := Max(LReq, Von * D / (S.RippleRatio * IL * S.Fsw));
  end;
  { boost: ripple max ved D = 0.5 hvis Vin = Vout/2 ligger i området }
  if (S.Topology = stBoost) and (S.Vout / 2 > S.VinMin) and (S.Vout / 2 < S.VinMax) then
    if SolveDutyCCM(S, S.Vout / 2, N, D, Von, IL) then
      LReq := Max(LReq, Von * D / (S.RippleRatio * IL * S.Fsw));
  if S.LOverride > 0 then
    Result.L := S.LOverride
  else if S.DesignMode = smCCM then
    Result.L := LReq
  else
    Result.L := S.DCMFactor * Result.LCritMin;
  if Result.L <= 0 then
  begin
    Result.Msg := 'Kunne ikke bestemme L';
    Exit;
  end;
  for i := 0 to 2 do
  begin
    Result.OP[i] := EvalOperatingPoint(S, Vins[i], Result.L, N);
    if not Result.OP[i].OK then
    begin
      Result.Msg := Format('Driftspunkt ved Vin = %g V kunne ikke løses', [Vins[i]]);
      Exit;
    end;
  end;
  { krav til udgangskondensator ud fra værste driftspunkt }
  Result.CoutMin := 0;
  Result.ESRMax := Infinity;
  Result.ESLMax := Infinity;
  DVt := S.DeltaVTarget;
  if DVt > 0 then
    for i := 0 to 2 do
      with Result.OP[i] do
        if (S.Topology = stBuck) and (Mode = smCCM) then
        begin
          Result.CoutMin := Max(Result.CoutMin, DeltaI / (8 * S.Fsw * DVt));
          Result.ESRMax := Min(Result.ESRMax, DVt / DeltaI);
          Result.ESLMax := Min(Result.ESLMax, DVt * Result.L / Vin);
        end
        else
        begin
          Result.CoutMin := Max(Result.CoutMin, S.Iout * (1 - D2) / (S.Fsw * DVt));
          Result.ESRMax := Min(Result.ESRMax, DVt / IPkSec);
          if S.Topology = stBuck then
            Result.ESLMax := Min(Result.ESLMax, DVt * Result.L / Vin)
          else
            Result.ESLMax := Min(Result.ESLMax, DVt * S.TTrans / IPkSec);
        end;
  { karakteristiske frekvenser }
  R := S.Vout / S.Iout;
  if S.ESR > 0 then Result.FESR := 1 / (2 * Pi * S.ESR * S.Cout);
  with Result.OP[1] do
    if Mode = smCCM then
    begin
      Dn := D;
      case S.Topology of
        stBuck: Le := Result.L;
        stFlyback: Le := Result.L / Sqr(N) / Sqr(1 - Dn);
      else
        Le := Result.L / Sqr(1 - Dn);
      end;
      Result.F0 := 1 / (2 * Pi * Sqrt(Le * S.Cout));
    end;
  with Result.OP[0] do
    if Mode = smCCM then
      case S.Topology of
        stBoost: Result.FRHP := Sqr(1 - D) * R / (2 * Pi * Result.L);
        stBuckBoost: Result.FRHP := Sqr(1 - D) * R / (2 * Pi * D * Result.L);
        stFlyback: Result.FRHP := Sqr(1 - D) * R / (2 * Pi * D * Result.L / Sqr(N));
      end;
  Result.OK := True;
end;

{ ------------------------------------------------------- små-signal }

function PlantGvd(const S: TSMPSInput; const R: TSMPSResult; const F: Double): Complex;
var
  OP: TOperatingPoint;
  Zc, Zp, Num, Den: Complex;
  Rl, W, D, Le, De, Ls, Gd0, Wrhp, W0, Q, M, Wp, DCRe, Vo: Double;
begin
  OP := R.OP[1];
  W := 2 * Pi * F;
  Rl := S.Vout / S.Iout;
  D := OP.D;
  Vo := S.Vout;
  if OP.Mode = smCCM then
  begin
    if S.Topology = stBuck then
    begin
      { Zp = R || (ESR + 1/sC) }
      Zc := Cx(S.ESR, -1 / (W * S.Cout));
      Zp := (Zc * Rl) / (Zc + Rl);
      Den := Zp + Cx(S.DCR + (S.RdsHigh * D + S.RdsLow * (1 - D)), W * R.L);
      Result := (Zp / Den) * OP.Vin;
      Exit;
    end;
    De := 1 - D;
    if S.Topology = stFlyback then Ls := R.L / Sqr(R.N) else Ls := R.L;
    Le := Ls / Sqr(De);
    if S.Topology = stFlyback then DCRe := S.DCR / Sqr(R.N) / Sqr(De)
    else DCRe := S.DCR / Sqr(De);
    case S.Topology of
      stBoost:
        begin
          Gd0 := Vo / De;
          Wrhp := Sqr(De) * Rl / Ls;
        end;
    else
      begin
        Gd0 := Vo / (D * De);
        Wrhp := Sqr(De) * Rl / (D * Ls);
      end;
    end;
    W0 := 1 / Sqrt(Le * S.Cout);
    Q := 1 / (Sqrt(Le / S.Cout) / Rl + DCRe * Sqrt(S.Cout / Le));
    Num := Cx(1, -W / Wrhp) * Cx(1, W * S.ESR * S.Cout);
    Den := Cx(1 - Sqr(W / W0), W / (Q * W0));
    Result := (Num / Den) * Gd0;
  end
  else
  begin
    case S.Topology of
      stBuck:
        begin
          M := Vo / OP.Vin;
          Gd0 := 2 * Vo / D * (1 - M) / (2 - M);
          Wp := (2 - M) / ((1 - M) * Rl * S.Cout);
        end;
      stBoost:
        begin
          M := Vo / OP.Vin;
          Gd0 := 2 * Vo / D * (M - 1) / (2 * M - 1);
          Wp := (2 * M - 1) / ((M - 1) * Rl * S.Cout);
        end;
    else
      begin
        Gd0 := Vo / D;
        Wp := 2 / (Rl * S.Cout);
      end;
    end;
    Num := Cx(1, W * S.ESR * S.Cout);
    Den := Cx(1, W / Wp);
    Result := (Num / Den) * Gd0;
  end;
end;

{ ------------------------------------------------ peak current mode }

function PCMSlopes(const S: TSMPSInput; const R: TSMPSResult; const OP: TOperatingPoint;
  const Ri: Double; out Sn, Sf: Double): Boolean;
var
  Von: Double;
begin
  Sn := NaN;
  Sf := NaN;
  Result := False;
  if (not OP.OK) or (OP.Mode <> smCCM) or (R.L <= 0) or (Ri <= 0) then Exit;
  if (OP.D <= 0) or (OP.D >= 1) then Exit;
  if S.Topology = stBuck then Von := OP.Vin - S.Vout else Von := OP.Vin;
  if Von <= 0 then Exit;
  Sn := Ri * Von / R.L;
  Sf := Sn * OP.D / (1 - OP.D);   { volt-sekund-balance }
  Result := True;
end;

function PCMSe(const S: TSMPSInput; const R: TSMPSResult; const CI: TCompInput): Double;
var
  i: Integer;
  Sn, Sf, Qt, Mc, Need: Double;
begin
  if not CI.SlopeAuto then
  begin
    Result := Max(CI.VSlope, 0) * S.Fsw;
    Exit;
  end;
  Qt := CI.QpTarget;
  if Qt <= 0 then Qt := 1;
  Result := 0;
  for i := 0 to 2 do
    if PCMSlopes(S, R, R.OP[i], CI.Ri, Sn, Sf) then
    begin
      Mc := (1 / (Pi * Qt) + 0.5) / (1 - R.OP[i].D);
      Need := (Mc - 1) * Sn;
      if Need > Result then Result := Need;
    end;
end;

{ Ridley-modellen løst som 2x2-system i (i_L, d) ved driftspunktet Vin nom }
function PCMGvc(const S: TSMPSInput; const R: TSMPSResult; const CI: TCompInput;
  const Se, F: Double): Complex;
var
  OP: TOperatingPoint;
  Ts, D, Dp, Rl, Cc, Rc, Vo, Io, N, RLs, IL, Von, Kd, A, Alpha, Beta, Con, Sn, Fm,
    Kf, Kr, G, Wn, Qz, W: Double;
  Sc, He, Zo, A11, A12, A21, A22, Det, Ii, Dd: Complex;
begin
  Result := Cx(NaN, NaN);
  OP := R.OP[1];
  if (not OP.OK) or (OP.Mode <> smCCM) or (CI.Ri <= 0) or (R.L <= 0) then Exit;
  Ts := 1 / S.Fsw;
  D := OP.D;
  Dp := 1 - D;
  Rl := S.Vout / S.Iout;
  Cc := S.Cout;
  Rc := S.ESR;
  Vo := S.Vout;
  Io := S.Iout;
  N := 1;
  if S.Topology = stFlyback then
  begin
    { primærhenført }
    N := R.N;
    Rl := Rl * N * N;
    Cc := Cc / (N * N);
    Rc := Rc * N * N;
    Vo := Vo * N;
    Io := Io / N;
  end;
  RLs := S.DCR;
  case S.Topology of
    stBuck:
      begin
        RLs := S.DCR + S.RdsHigh * D + S.RdsLow * Dp;
        IL := Io;
        Von := OP.Vin - Vo;
        Kd := OP.Vin;
        A := 1; Alpha := 1; Beta := 0; Con := -1;
      end;
    stBoost:
      begin
        IL := Io / Dp;
        Von := OP.Vin;
        Kd := (OP.Vin - IL * RLs) / Dp;
        A := Dp; Alpha := Dp; Beta := -IL; Con := 0;
      end;
  else
    begin
      IL := Io / Dp;
      Von := OP.Vin;
      Kd := OP.Vin + (D * OP.Vin - RLs * IL) / Dp;
      A := Dp; Alpha := Dp; Beta := -IL; Con := 0;
    end;
  end;
  if Von <= 0 then Exit;
  Sn := CI.Ri * Von / R.L;
  Fm := 1 / ((Sn + Se) * Ts);
  Kf := -D * Ts * CI.Ri / R.L * (1 - D / 2);
  Kr := Dp * Dp * Ts * CI.Ri / (2 * R.L);
  G := Kf * Con + Kr;
  Wn := Pi * S.Fsw;
  Qz := -2 / Pi;
  W := 2 * Pi * F;
  Sc := Cx(0, W);
  He := Cx(1 - Sqr(W / Wn), W / (Wn * Qz));
  Zo := (Cx(1, W * Rc * Cc) / Cx(1, W * (Rl + Rc) * Cc)) * Rl;
  A11 := Sc * R.L + RLs + Zo * (A * Alpha);
  A12 := Zo * (A * Beta) - Kd;
  A21 := He * (Fm * CI.Ri) - Zo * (Fm * G * Alpha);
  A22 := Cx(1, 0) - Zo * (Fm * G * Beta);
  Det := A11 * A22 - A12 * A21;
  if CAbsX(Det) = 0 then Exit;
  Ii := -(A12 * Fm) / Det;
  Dd := (A11 * Fm) / Det;
  Result := (Zo * (Ii * Alpha + Dd * Beta)) / N;
end;

function PlantCtl(const S: TSMPSInput; const R: TSMPSResult; const CI: TCompInput;
  const Se, F: Double): Complex;
begin
  if CI.Control = cmPeakCurrent then
    Result := PCMGvc(S, R, CI, Se, F)
  else
    Result := PlantGvd(S, R, F) / CI.VRamp;
end;

{ Plantens fase ved F, udfoldet kontinuert fra lav frekvens (fase 0 ved DC),
  så f.eks. -188° ikke rapporteres som +172° }
function PlantPhaseUnwrapped(const S: TSMPSInput; const R: TSMPSResult;
  const CI: TCompInput; const Se, F: Double): Double;
var
  i: Integer;
  F0, Fi, Ph, Prev: Double;
begin
  F0 := F * 1e-4;
  Prev := CArgDeg(PlantCtl(S, R, CI, Se, F0));
  for i := 1 to 400 do
  begin
    Fi := F0 * Power(F / F0, i / 400);
    Ph := CArgDeg(PlantCtl(S, R, CI, Se, Fi));
    while Ph - Prev > 180 do Ph := Ph - 360;
    while Ph - Prev < -180 do Ph := Ph + 360;
    Prev := Ph;
  end;
  Result := Prev;
end;

function CompZfOverZin(const CT: TCompType; const R1, R2, R3, C1, C2, C3, F: Double): Complex;
var
  W: Double;
  Z1, Zc2, Zf, Zin, Za: Complex;
begin
  W := 2 * Pi * F;
  { Zf = (R2 + 1/(sC1)) || 1/(sC2) }
  Z1 := Cx(R2, -1 / (W * C1));
  Zc2 := Cx(0, -1 / (W * C2));
  Zf := (Z1 * Zc2) / (Z1 + Zc2);
  if CT = ctTypeII then
    Zin := Cx(R1, 0)
  else
  begin
    Za := Cx(R3, -1 / (W * C3));
    Zin := (Za * R1) / (Za + R1);
  end;
  Result := Zf / Zin;
end;

function DesignCompensation(const S: TSMPSInput; const R: TSMPSResult;
  const CI: TCompInput): TCompResult;
const
  NPts = 400;
var
  Gp, Gc, T: Complex;
  Fc, G, Bst, K, SK, FMin, FMax, F, Ph, PrevPh, PrevDB, Ph0, Se, Sn, Sf, McD: Double;
  i: Integer;
  Freq: TDoubleDynArray;

  function RoundR(const V: Double): Double;
  begin
    if CI.RoundE then Result := ENearest(V, CI.ESeriesR) else Result := V;
  end;

  function RoundC(const V: Double): Double;
  begin
    if CI.RoundE then Result := ENearest(V, CI.ESeriesC) else Result := V;
  end;

begin
  Result := Default(TCompResult);
  Result.GM := NaN;
  Result.F180 := NaN;
  if not R.OK then
  begin
    Result.Msg := 'Effekttrinnet er ikke gyldigt';
    Exit;
  end;
  if (CI.R1 <= 0) or (CI.VRef <= 0) or (CI.VRef >= S.Vout) then
  begin
    Result.Msg := 'Kræver R1 > 0 og 0 < Vref < Vout';
    Exit;
  end;
  if (CI.Control = cmVoltage) and (CI.VRamp <= 0) then
  begin
    Result.Msg := 'Kræver V_ramp > 0';
    Exit;
  end;
  Se := 0;
  Result.SubOK := True;
  Result.VcPk := NaN;
  Result.GvcDC := NaN;
  for i := 0 to 2 do
  begin
    Result.Sn[i] := NaN;
    Result.Sf[i] := NaN;
    Result.Mc[i] := NaN;
    Result.Qp[i] := NaN;
  end;
  if CI.Control = cmPeakCurrent then
  begin
    if CI.Ri <= 0 then
    begin
      Result.Msg := 'Peak current mode kræver R_i > 0';
      Exit;
    end;
    if (not CI.SlopeAuto) and (CI.VSlope < 0) then
    begin
      Result.Msg := 'Rampens amplitude må ikke være negativ';
      Exit;
    end;
    if R.OP[1].Mode <> smCCM then
    begin
      Result.Msg := 'Peak current mode-modellen kræver CCM ved Vin nom';
      Exit;
    end;
    Se := PCMSe(S, R, CI);
    for i := 0 to 2 do
      if PCMSlopes(S, R, R.OP[i], CI.Ri, Sn, Sf) then
      begin
        Result.Sn[i] := Sn;
        Result.Sf[i] := Sf;
        Result.Mc[i] := 1 + Se / Sn;
        McD := Result.Mc[i] * (1 - R.OP[i].D);
        if McD > 0.5 then
          Result.Qp[i] := 1 / (Pi * (McD - 0.5))
        else
          Result.SubOK := False;
      end;
    Result.VcPk := CI.Ri * R.OP[1].IPk + Se * R.OP[1].D / S.Fsw;
    Result.GvcDC := CAbsX(PlantCtl(S, R, CI, Se, S.Fsw * 1e-7));
  end;
  Result.Se := Se;
  Result.VSlope := Se / S.Fsw;
  if (CI.PMTarget <= 0) or (CI.PMTarget >= 90) then
  begin
    Result.Msg := 'Fasemargin-mål skal ligge mellem 0 og 90°';
    Exit;
  end;
  { krydsningsfrekvens }
  if CI.Fc > 0 then
    Fc := CI.Fc
  else
  begin
    Fc := S.Fsw / 10;
    if not IsNan(R.FRHP) then Fc := Min(Fc, R.FRHP / 4);
  end;
  if Fc >= S.Fsw / 2 then
  begin
    Result.Msg := 'Krydsningsfrekvensen skal være under fsw/2';
    Exit;
  end;
  Result.FcTarget := Fc;
  Gp := PlantCtl(S, R, CI, Se, Fc);
  Result.PlantGainDB := 20 * Log10(CAbsX(Gp));
  Result.PlantPhase := PlantPhaseUnwrapped(S, R, CI, Se, Fc);
  G := 1 / CAbsX(Gp);
  Bst := CI.PMTarget - Result.PlantPhase - 90;
  Result.BoostClamped := False;
  if CI.CType = ctTypeII then
  begin
    if Bst > 89 then begin Bst := 89; Result.BoostClamped := True; end;
    if Bst < 1 then begin Bst := 1; Result.BoostClamped := True; end;
    K := Tan(DegToRad(Bst / 2 + 45));
    Result.C2i := 1 / (2 * Pi * Fc * G * K * CI.R1);
    Result.C1i := Result.C2i * (K * K - 1);
    Result.R2i := K / (2 * Pi * Fc * Result.C1i);
    Result.R3i := NaN;
    Result.C3i := NaN;
  end
  else
  begin
    if Bst > 179 then begin Bst := 179; Result.BoostClamped := True; end;
    if Bst < 2 then begin Bst := 2; Result.BoostClamped := True; end;
    K := Sqr(Tan(DegToRad(Bst / 4 + 45)));
    SK := Sqrt(K);
    Result.C2i := 1 / (2 * Pi * Fc * G * CI.R1);
    Result.C1i := Result.C2i * (K - 1);
    Result.R2i := SK / (2 * Pi * Fc * Result.C1i);
    Result.R3i := CI.R1 / (K - 1);
    Result.C3i := 1 / (2 * Pi * Fc * SK * Result.R3i);
  end;
  Result.Boost := Bst;
  Result.K := K;
  Result.R1 := CI.R1;
  Result.R2 := RoundR(Result.R2i);
  Result.C1 := RoundC(Result.C1i);
  Result.C2 := RoundC(Result.C2i);
  if CI.CType = ctTypeIII then
  begin
    Result.R3 := RoundR(Result.R3i);
    Result.C3 := RoundC(Result.C3i);
  end
  else
  begin
    Result.R3 := 0;
    Result.C3 := 0;
  end;
  Result.RBias := RoundR(CI.R1 * CI.VRef / (S.Vout - CI.VRef));
  { kompensatorens nuller og poler (af de anvendte værdier) }
  Result.Fz1 := 1 / (2 * Pi * Result.R2 * Result.C1);
  Result.Fp1 := 1 / (2 * Pi * Result.R2 * Result.C1 * Result.C2 / (Result.C1 + Result.C2));
  if CI.CType = ctTypeIII then
  begin
    Result.Fz2 := 1 / (2 * Pi * (CI.R1 + Result.R3) * Result.C3);
    Result.Fp2 := 1 / (2 * Pi * Result.R3 * Result.C3);
  end
  else
  begin
    Result.Fz2 := NaN;
    Result.Fp2 := NaN;
  end;
  { sweep }
  FMin := Min(Fc / 1000, 10);
  FMax := S.Fsw;
  SetLength(Freq, NPts);
  SetLength(Result.PlantDB, NPts);
  SetLength(Result.PlantPh, NPts);
  SetLength(Result.CompDB, NPts);
  SetLength(Result.CompPh, NPts);
  SetLength(Result.LoopDB, NPts);
  SetLength(Result.LoopPh, NPts);
  Ph0 := 0;
  for i := 0 to NPts - 1 do
  begin
    F := FMin * Power(FMax / FMin, i / (NPts - 1));
    Freq[i] := F;
    Gp := PlantCtl(S, R, CI, Se, F);
    Gc := CompZfOverZin(CI.CType, CI.R1, Result.R2, Result.R3, Result.C1, Result.C2,
      Result.C3, F);
    T := Gp * Gc;
    Result.PlantDB[i] := 20 * Log10(CAbsX(Gp));
    Result.CompDB[i] := 20 * Log10(CAbsX(Gc));
    Result.LoopDB[i] := 20 * Log10(CAbsX(T));
    Result.PlantPh[i] := CArgDeg(Gp);
    Result.CompPh[i] := CArgDeg(Gc);
    Ph := CArgDeg(T);
    if i = 0 then
    begin
      Result.PlantPh[0] := PlantPhaseUnwrapped(S, R, CI, Se, F);
      Ph := Result.PlantPh[0] + Result.CompPh[0];
    end;
    { udfold fasen kontinuert }
    if i > 0 then
    begin
      while Ph - Ph0 > 180 do Ph := Ph - 360;
      while Ph - Ph0 < -180 do Ph := Ph + 360;
      while Result.PlantPh[i] - Result.PlantPh[i - 1] > 180 do
        Result.PlantPh[i] := Result.PlantPh[i] - 360;
      while Result.PlantPh[i] - Result.PlantPh[i - 1] < -180 do
        Result.PlantPh[i] := Result.PlantPh[i] + 360;
      while Result.CompPh[i] - Result.CompPh[i - 1] > 180 do
        Result.CompPh[i] := Result.CompPh[i] - 360;
      while Result.CompPh[i] - Result.CompPh[i - 1] < -180 do
        Result.CompPh[i] := Result.CompPh[i] + 360;
    end;
    Result.LoopPh[i] := Ph;
    Ph0 := Ph;
  end;
  Result.Freq := Freq;
  { første 0 dB-krydsning (fra oven) og første -180°-krydsning }
  Result.Fc := NaN;
  Result.PM := NaN;
  for i := 1 to NPts - 1 do
  begin
    PrevDB := Result.LoopDB[i - 1];
    if (PrevDB > 0) and (Result.LoopDB[i] <= 0) and IsNan(Result.Fc) then
    begin
      F := Freq[i - 1] * Power(Freq[i] / Freq[i - 1], PrevDB / (PrevDB - Result.LoopDB[i]));
      Result.Fc := F;
      Ph := Result.LoopPh[i - 1] + (Result.LoopPh[i] - Result.LoopPh[i - 1]) *
        PrevDB / (PrevDB - Result.LoopDB[i]);
      Result.PM := 180 + Ph;
    end;
    PrevPh := Result.LoopPh[i - 1];
    if (PrevPh > -180) and (Result.LoopPh[i] <= -180) and IsNan(Result.F180) then
    begin
      Result.F180 := Freq[i - 1] * Power(Freq[i] / Freq[i - 1],
        (PrevPh + 180) / (PrevPh - Result.LoopPh[i]));
      Result.GM := -(Result.LoopDB[i - 1] + (Result.LoopDB[i] - Result.LoopDB[i - 1]) *
        (PrevPh + 180) / (PrevPh - Result.LoopPh[i]));
    end;
  end;
  Result.OK := True;
  if IsNan(Result.Fc) then
    Result.Msg := 'Sløjfeforstærkningen krydser ikke 0 dB i området'
  else if not Result.SubOK then
    Result.Msg := 'Subharmonisk ustabil: mc·D'' <= 0,5 i mindst ét driftspunkt; øg slope compensation'
  else if Result.BoostClamped then
    Result.Msg := 'Fase-boost begrænset; vælg Type III, lavere fc eller lavere PM-mål';
end;

procedure Waveforms(const S: TSMPSInput; const R: TSMPSResult; const OP: TOperatingPoint;
  NPts: Integer; out T, IL, ISw, IRect: TDoubleDynArray);
var
  i: Integer;
  Tp, Ph, IMin, Nn: Double;
begin
  SetLength(T, NPts);
  SetLength(IL, NPts);
  SetLength(ISw, NPts);
  SetLength(IRect, NPts);
  Tp := 1 / S.Fsw;
  if S.Topology = stFlyback then Nn := R.N else Nn := 1;
  if OP.Mode = smCCM then IMin := OP.IL - OP.DeltaI / 2 else IMin := 0;
  for i := 0 to NPts - 1 do
  begin
    T[i] := 2 * Tp * i / (NPts - 1);
    Ph := Frac(T[i] / Tp);
    if (i = NPts - 1) then Ph := 1;
    if Ph < OP.D then
    begin
      IL[i] := IMin + (OP.IPk - IMin) * Ph / OP.D;
      ISw[i] := IL[i];
      IRect[i] := 0;
    end
    else if Ph < OP.D + OP.D2 then
    begin
      IL[i] := OP.IPk - (OP.IPk - IMin) * (Ph - OP.D) / OP.D2;
      ISw[i] := 0;
      IRect[i] := IL[i] * Nn;
    end
    else
    begin
      IL[i] := 0;
      ISw[i] := 0;
      IRect[i] := 0;
    end;
  end;
end;

{ ======================================================================== }
{                       Fælles worst-case (Etape 15)                        }
{ ======================================================================== }

function EvalLoop(const S: TSMPSInput; const R: TSMPSResult; const CI: TCompInput; Se,
  R1, R2, R3, C1, C2, C3, FStart: Double; out Fc, PM: Double): Boolean;
const
  NPts = 400;
var
  i: Integer;
  F, FPrev, FMin, FMax, DB, DBPrev, Ph, PhPrev, Fr: Double;
  T: Complex;
  CT: TCompType;
begin
  Fc := NaN;
  PM := NaN;
  Result := False;
  CT := CI.CType;
  if IsNan(R1) or IsNan(R2) or IsNan(C1) or IsNan(C2) or IsNan(CI.VRamp) or IsNan(FStart) or
    IsNan(Se) then Exit;
  if FStart <= 0 then Exit;
  if (R1 <= 0) or (R2 <= 0) or (C1 <= 0) or (C2 <= 0) then Exit;
  if (CI.Control = cmVoltage) and (CI.VRamp = 0) then Exit;
  if (CI.Control = cmPeakCurrent) and ((not R.OP[1].OK) or (R.OP[1].Mode <> smCCM)) then Exit;
  FMin := FStart;
  FMax := S.Fsw;
  if FMax <= FMin then Exit;
  DBPrev := 0;
  PhPrev := 0;
  FPrev := FMin;
  for i := 0 to NPts - 1 do
  begin
    F := FMin * Power(FMax / FMin, i / (NPts - 1));
    T := PlantCtl(S, R, CI, Se, F) * CompZfOverZin(CT, R1, R2, R3, C1, C2, C3, F);
    if IsNan(T.re) or IsNan(T.im) then Exit;
    DB := 20 * Log10(CAbsX(T));
    if i = 0 then
      Ph := PlantPhaseUnwrapped(S, R, CI, Se, F) + CArgDeg(CompZfOverZin(CT, R1, R2, R3, C1, C2, C3, F))
    else
    begin
      Ph := CArgDeg(T);
      while Ph - PhPrev > 180 do Ph := Ph - 360;
      while Ph - PhPrev < -180 do Ph := Ph + 360;
      if (DBPrev > 0) and (DB <= 0) then
      begin
        Fr := DBPrev / (DBPrev - DB);
        Fc := FPrev * Power(F / FPrev, Fr);
        PM := 180 + PhPrev + (Ph - PhPrev) * Fr;
        Exit(True);
      end;
    end;
    DBPrev := DB;
    PhPrev := Ph;
    FPrev := F;
  end;
end;

procedure SMPSRippleWorstCase(const S: TSMPSInput; const R: TSMPSResult; const WS: TWCSettings;
  out Vars: TWCVarArray; out WDV, WIPk: TWCResult);
var
  Vins: array[0..2] of Double;

  { X = (L, C_out); største værdi over V_in,min/nom/max }
  function Eval(const X: TDoubleDynArray; Which: Integer): Double;
  var
    S2: TSMPSInput;
    OP: TOperatingPoint;
    q: Integer;
    V: Double;
  begin
    S2 := S;
    S2.Cout := X[1];
    Result := -Infinity;
    for q := 0 to 2 do
    begin
      OP := EvalOperatingPoint(S2, Vins[q], X[0], R.N);
      if not OP.OK then Exit(NaN);
      if Which = 0 then V := OP.DVTotal else V := OP.IPk;
      if V > Result then Result := V;
    end;
  end;

  function FDV(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := Eval(X, 0);
  end;

  function FIPk(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := Eval(X, 1);
  end;

begin
  Vars := nil;
  WDV := Default(TWCResult);
  WIPk := Default(TWCResult);
  if not R.OK then Exit;
  Vins[0] := S.VinMin;
  Vins[1] := S.VinNom;
  Vins[2] := S.VinMax;
  WCAdd(Vars, WCInd('L', R.L, WS));
  WCAdd(Vars, WCCap('C_out', S.Cout, WS));
  WDV := WCAnalyze(Vars, WS, @FDV);
  WIPk := WCAnalyze(Vars, WS, @FIPk);
end;

procedure CompWorstCase(const S: TSMPSInput; const R: TSMPSResult; const CI: TCompInput;
  const C: TCompResult; const WS: TWCSettings; out Vars: TWCVarArray; out WFc, WPM: TWCResult);

  { X = (L, C_out, R1, R2, C1, C2 [, R3, C3]) }
  function Loop(const X: TDoubleDynArray; Which: Integer): Double;
  var
    S2: TSMPSInput;
    R2r: TSMPSResult;
    CI2: TCompInput;
    Fc, PM, R3, C3: Double;
  begin
    S2 := S;
    CI2 := CI;
    if CI.Control = cmPeakCurrent then CI2.Ri := X[High(X)];
    S2.Cout := X[1];
    R2r := R;
    R2r.L := X[0];
    R2r.OP[1] := EvalOperatingPoint(S2, S.VinNom, X[0], R.N);
    if not R2r.OP[1].OK then Exit(NaN);
    if CI.CType = ctTypeIII then
    begin
      R3 := X[6];
      C3 := X[7];
    end
    else
    begin
      R3 := C.R3;
      C3 := C.C3;
    end;
    if not EvalLoop(S2, R2r, CI2, C.Se, X[2], X[3], R3, X[4], X[5], C3,
      Min(C.FcTarget / 1000, 10), Fc, PM) then
      Exit(NaN);
    if Which = 0 then Result := Fc else Result := PM;
  end;

  function FFc(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := Loop(X, 0);
  end;

  function FPM(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := Loop(X, 1);
  end;

begin
  Vars := nil;
  WFc := Default(TWCResult);
  WPM := Default(TWCResult);
  if not (R.OK and C.OK) or IsNan(C.Fc) then Exit;
  WCAdd(Vars, WCInd('L', R.L, WS));
  WCAdd(Vars, WCCap('C_out', S.Cout, WS));
  WCAdd(Vars, WCRes('R1', CI.R1, WS));
  WCAdd(Vars, WCRes('R2', C.R2, WS));
  WCAdd(Vars, WCCap('C1', C.C1, WS));
  WCAdd(Vars, WCCap('C2', C.C2, WS));
  if CI.CType = ctTypeIII then
  begin
    WCAdd(Vars, WCRes('R3', C.R3, WS));
    WCAdd(Vars, WCCap('C3', C.C3, WS));
  end;
  if CI.Control = cmPeakCurrent then
    WCAdd(Vars, WCRes('R_i', CI.Ri, WS));    { strømmålingen (R_sense) }
  WFc := WCAnalyze(Vars, WS, @FFc);
  WPM := WCAnalyze(Vars, WS, @FPM);
end;

end.
