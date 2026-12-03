{ ============================================================================
  EE-Suite Pro  -  uEngine_Mod4_CondEMI.pas
  Modul 4 motor (Etape 16): ledningsbåren differential-mode-støj fra en
  switch-mode konverter, målt med LISN mod CISPR 32, design af indgangsfilter
  og Middlebrook-stabilitet.

  Støjkilde
  ---------
  Konverterens indgangsstrøm (strøm ind i kontakten) beskrives som en
  stykvis lineær periodisk bølgeform:
    pulserende (buck, buck-boost, flyback): 0 -> I_dal på t_r, rampe til I_top
        ved D*T, fald til 0 på t_r
    kontinuert (boost): I_dal -> I_top over D*T, ned til I_dal over D2*T,
        derefter konstant (D + D2 < 1 er DCM)
  Fourierkoefficienten for harmonisk n (w = n*2*pi*f_sw) er eksakt:
    c_n = 1/T * sum over segmenter af
          [ y*e^(-jwt)/(-jw) ]_a^b + m/w^2 * [ e^(-jwt) ]_a^b
  hvor m er segmentets hældning.  Harmonisk n har RMS-værdien sqrt(2)*|c_n|.

  Netværk (DM-sløjfen, Norton-kilde I_n ved konverterens indgang)
  ------------------------------------------------------------------
    knude A: C_in (C, ESR, ESL) || dæmpning R_d + C_d (valgfri)
    serie:   L_f med DCR (filter L eller pi)
    knude B: C_f (C, ESR, ESL) (kun pi-filter)
    LISN:    to linjer i serie, hver Z_line = 50 Ohm || (5 Ohm + j*w*50 uH)
  Måleren aflæser V = I_LISN * Z_line (spændingen over 50 Ohm-indgangen).
  Uden filter: I_LISN = I_n * Z_A/(Z_A + 2 Z_line).

  Grænser CISPR 32 (AC-netport, ledningsbåren, 150 kHz - 30 MHz)
    klasse B: QP 66-56 dBuV (log-lineært 0,15-0,5 MHz), 56 til 5 MHz, 60 til 30 MHz
              AV 56-46 dBuV,                            46 til 5 MHz, 50 til 30 MHz
    klasse A: QP 79 / AV 66 dBuV til 0,5 MHz, derefter QP 73 / AV 60 dBuV
  En stabil switchfrekvens giver rene sinustoner, så QP- og AV-detektoren
  aflæser samme værdi (RMS).  Kravet sættes derfor mod AV-grænsen.

  Automatisk L_f: den mindste L_f (logaritmisk søgning + bisektion), der giver
  den ønskede margin til AV-grænsen ved alle harmoniske i båndet.

  Dæmpning (Erickson & Maksimovic, parallel R_d-C_d over C_in):
    R0 = sqrt(L_f/C_in), n = C_d/C_in
    R_d = R0 * sqrt( (2+n)(4+3n) / (2 n^2 (4+n)) )
    |Z_o|max = R0 * sqrt( 2(2+n) ) / n   (begge kontrolleret numerisk)

  Middlebrook: en konverter med konstant effekt har negativ indgangsimpedans
  |Z_in| = V_in,min^2 * eta / P_out ved lave frekvenser.  Filterets
  udgangsimpedans Z_o (set fra konverteren, kilde ideel 0 Ohm som værste
  tilfælde) skal ligge et godt stykke under: margin = 20 log(|Z_in|/|Z_o|max).
  ============================================================================ }
unit uEngine_Mod4_CondEMI;

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}

interface

uses
  SysUtils, Math, Types, uComplex, uCore_WorstCase;

type
  TEMIWave = (ewPulsed, ewContinuous);
  TEMIFilter = (efNone, efL, efPi);
  TCEClass = (ceClassA, ceClassB);

const
  EMIWaveNames: array[TEMIWave] of string = (
    'Pulserende (buck, flyback)', 'Kontinuert (boost)');
  EMIFilterNames: array[TEMIFilter] of string = (
    'Intet filter', 'L-filter', 'Pi-filter');
  CEClassNames: array[TCEClass] of string = ('CISPR 32 klasse A', 'CISPR 32 klasse B');
  EMIFMin = 150e3;
  EMIFMax = 30e6;
  EMIMaxHarm = 4000;
  LISNL = 50e-6;
  LISNR = 50;
  LISNRs = 5;

type
  TEMIInput = record
    Wave: TEMIWave;
    Fsw: Double;
    D, D2: Double;            { D2 kun for kontinuert; 0 = 1 - D (CCM) }
    IValley, IPeak: Double;
    TRise: Double;            { kun pulserende }
    Cin, CinESR, CinESL: Double;
    Filter: TEMIFilter;
    LAuto: Boolean;
    Lf, LfDCR: Double;        { Lf bruges når LAuto = False }
    Cf, CfESR, CfESL: Double;
    DampOn: Boolean;
    DampAuto: Boolean;
    DampN: Double;            { C_d/C_in ved automatisk dæmpning }
    Rd, Cd: Double;           { manuel dæmpning }
    EMIClass: TCEClass;
    MarginDB: Double;         { ønsket margin til AV-grænsen }
    VinMin, POut, Eff: Double;
    StabMarginDB: Double;
  end;

  TEMIResult = record
    OK: Boolean;
    Msg: string;
    NHarm: Integer;
    HFreq, HIrms, HUnf, HFilt, HLimQP, HLimAV: TDoubleDynArray;   { dBuV }
    WorstIdx: Integer;        { mindste margin (filtreret) til AV }
    WorstMargin: Double;      { dB, negativ = dumper }
    UnfWorstIdx: Integer;
    UnfWorstMargin: Double;
    ReqAttDB: Double;         { nødvendig dæmpning ud over C_in alene (inkl. margin) }
    Pass: Boolean;
    LfUsed, RdUsed, CdUsed: Double;
    LAutoFailed: Boolean;
    F0: Double;               { L_f-C_in-resonans }
    R0: Double;
    ZoMax, FZoMax: Double;    { filterets udgangsimpedans (kilde 0 Ohm) }
    ZoMaxErickson: Double;    { formelværdi ved automatisk dæmpning (NaN ellers) }
    ZinMag: Double;           { |Z_in| = Vin_min^2*eta/P_out }
    StabMargin: Double;       { dB }
    StabOK: Boolean;
    I1Rms: Double;            { grundtonen (RMS) }
    IinAvg, IinRms: Double;   { indgangsstrømmens DC- og RMS-værdi }
    ICinRms: Double;          { vekselstrømmen, som C_in skal klare }
    ZFreq, ZoDB, ZinDB: TDoubleDynArray;   { dB Ohm }
    LimF, LimQP, LimAV: TDoubleDynArray;   { grænselinjer til plot }
  end;

function DefaultEMI: TEMIInput;
function CISPR32Limit(const F: Double; Cls: TCEClass; QP: Boolean): Double;
{ Fourierkoefficient c_n (kompleks) af indgangsstrømmen }
function EMIHarmonic(const E: TEMIInput; N: Integer): Complex;
{ I_LISN/I_n for filtrets konfiguration ved frekvens F }
function EMITransfer(const E: TEMIInput; const Lf, Rd, Cd: Double; Filt: TEMIFilter;
  DampOn: Boolean; const F: Double): Complex;
function LISNLine(const F: Double): Complex;
{ filterets udgangsimpedans set fra konverteren (ideel kilde) }
function EMIZout(const E: TEMIInput; const Lf, Rd, Cd: Double; const F: Double): Complex;
procedure EricksonDamping(const Lf, Cin, N: Double; out Rd, Cd, ZoMax: Double);
function AnalyzeEMI(const E: TEMIInput): TEMIResult;
{ fælles worst-case: margin til AV-grænsen (værste harmoniske) og Middlebrook-margin
  med L_f (spole-tolerance), C_in, C_f og C_d (kondensator-tolerance) og R_d }
procedure EMIWorstCase(const E: TEMIInput; const R: TEMIResult; const WS: TWCSettings;
  out Vars: TWCVarArray; out WMargin, WStab: TWCResult);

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

function Par(const A, B: Complex): Complex; inline;
begin
  Result := (A * B) / (A + B);
end;

function DefaultEMI: TEMIInput;
begin
  Result := Default(TEMIInput);
  Result.Wave := ewPulsed;
  Result.Fsw := 400e3;
  Result.D := 0.33;
  Result.D2 := 0;
  Result.IValley := 2.6;
  Result.IPeak := 3.4;
  Result.TRise := 10e-9;
  Result.Cin := 10e-6;
  Result.CinESR := 5e-3;
  Result.CinESL := 1e-9;
  Result.Filter := efPi;
  Result.LAuto := True;
  Result.Lf := 2.2e-6;
  Result.LfDCR := 10e-3;
  Result.Cf := 2.2e-6;
  Result.CfESR := 10e-3;
  Result.CfESL := 1e-9;
  Result.DampOn := True;
  Result.DampAuto := True;
  Result.DampN := 4;
  Result.Rd := 1;
  Result.Cd := 47e-6;
  Result.EMIClass := ceClassB;
  Result.MarginDB := 6;
  Result.VinMin := 10;
  Result.POut := 10;
  Result.Eff := 0.9;
  Result.StabMarginDB := 6;
end;

function CISPR32Limit(const F: Double; Cls: TCEClass; QP: Boolean): Double;
begin
  if Cls = ceClassA then
  begin
    if F < 0.5e6 then
    begin
      if QP then Result := 79 else Result := 66;
    end
    else if QP then Result := 73
    else Result := 60;
  end
  else
  begin
    if F < 0.5e6 then
    begin
      { log-lineært fra 66/56 ved 150 kHz til 56/46 ved 500 kHz }
      Result := 66 - 10 * Log10(Max(F, EMIFMin) / EMIFMin) / Log10(0.5e6 / EMIFMin);
      if not QP then Result := Result - 10;
    end
    else if F <= 5e6 then
    begin
      if QP then Result := 56 else Result := 46;
    end
    else if QP then Result := 60
    else Result := 50;
  end;
end;

{ stykvis lineær bølgeform for én periode (T normeret til 1/fsw) }
procedure WavePoints(const E: TEMIInput; out T, Y: TDoubleDynArray);
var
  Ts, Tr, Ton, D2: Double;

  procedure Add(const Ti, Yi: Double);
  begin
    SetLength(T, Length(T) + 1);
    SetLength(Y, Length(Y) + 1);
    T[High(T)] := Ti;
    Y[High(Y)] := Yi;
  end;

begin
  T := nil;
  Y := nil;
  Ts := 1 / E.Fsw;
  Ton := E.D * Ts;
  if E.Wave = ewPulsed then
  begin
    Tr := Max(E.TRise, 0);
    Tr := Min(Tr, 0.5 * Min(Ton, Ts - Ton));
    Add(0, 0);
    if Tr > 0 then Add(Tr, E.IValley);
    Add(Ton, E.IPeak);
    Add(Ton + Tr, 0);
    if Ton + Tr < Ts then Add(Ts, 0);
  end
  else
  begin
    D2 := E.D2;
    if D2 <= 0 then D2 := 1 - E.D;
    if E.D + D2 > 1 then D2 := 1 - E.D;
    Add(0, E.IValley);
    Add(Ton, E.IPeak);
    Add(Ton + D2 * Ts, E.IValley);
    if Ton + D2 * Ts < Ts * (1 - 1e-12) then Add(Ts, E.IValley);
  end;
end;

function EMIHarmonic(const E: TEMIInput; N: Integer): Complex;
var
  T, Y: TDoubleDynArray;
  i: Integer;
  W, Ts, M, Dt: Double;
  Ea, Eb, Acc: Complex;
begin
  WavePoints(E, T, Y);
  Ts := 1 / E.Fsw;
  W := 2 * Pi * E.Fsw * N;
  Acc := Cx(0, 0);
  for i := 0 to High(T) - 1 do
  begin
    Dt := T[i + 1] - T[i];
    if Dt <= 0 then Continue;
    M := (Y[i + 1] - Y[i]) / Dt;
    Ea := Cx(Cos(W * T[i]), -Sin(W * T[i]));
    Eb := Cx(Cos(W * T[i + 1]), -Sin(W * T[i + 1]));
    { [y e^(-jwt)/(-jw)]_a^b = j/w (y_b e_b - y_a e_a) }
    Acc := Acc + (Eb * Y[i + 1] - Ea * Y[i]) * Cx(0, 1 / W) + (Eb - Ea) * (M / Sqr(W));
  end;
  Result := Acc / Ts;
end;

function LISNLine(const F: Double): Complex;
var
  W: Double;
begin
  W := 2 * Pi * F;
  Result := Par(Cx(LISNR, 0), Cx(LISNRs, W * LISNL));
end;

function ZCap(const C, ESR, ESL, W: Double): Complex; inline;
begin
  Result := Cx(ESR, W * ESL - 1 / (W * C));
end;

function NodeA(const E: TEMIInput; const Rd, Cd, W: Double; DampOn: Boolean): Complex;
begin
  Result := ZCap(E.Cin, E.CinESR, E.CinESL, W);
  if DampOn and (Cd > 0) and (Rd >= 0) then
    Result := Par(Result, Cx(Rd, -1 / (W * Cd)));
end;

function EMITransfer(const E: TEMIInput; const Lf, Rd, Cd: Double; Filt: TEMIFilter;
  DampOn: Boolean; const F: Double): Complex;
var
  W: Double;
  ZA, ZL, ZLoop, ZCf, ZB, IL: Complex;
begin
  W := 2 * Pi * F;
  ZA := NodeA(E, Rd, Cd, W, DampOn);
  ZLoop := LISNLine(F) * 2;
  case Filt of
    efNone:
      Result := ZA / (ZA + ZLoop);
    efL:
      begin
        ZL := Cx(E.LfDCR, W * Lf);
        Result := ZA / (ZA + ZL + ZLoop);
      end;
  else
    begin
      ZL := Cx(E.LfDCR, W * Lf);
      ZCf := ZCap(E.Cf, E.CfESR, E.CfESL, W);
      ZB := Par(ZCf, ZLoop);
      IL := ZA / (ZA + ZL + ZB);
      Result := IL * (ZCf / (ZCf + ZLoop));
    end;
  end;
end;

function EMIZout(const E: TEMIInput; const Lf, Rd, Cd: Double; const F: Double): Complex;
var
  W: Double;
  ZA: Complex;
begin
  W := 2 * Pi * F;
  ZA := NodeA(E, Rd, Cd, W, E.DampOn and (E.Filter <> efNone));
  if E.Filter = efNone then
    Result := ZA          { ideel kilde direkte på C_in }
  else
    Result := Par(ZA, Cx(E.LfDCR, W * Lf));   { C_f kortsluttes af den ideelle kilde }
end;

procedure EricksonDamping(const Lf, Cin, N: Double; out Rd, Cd, ZoMax: Double);
var
  R0: Double;
begin
  R0 := Sqrt(Lf / Cin);
  Cd := N * Cin;
  Rd := R0 * Sqrt((2 + N) * (4 + 3 * N) / (2 * N * N * (4 + N)));
  ZoMax := R0 * Sqrt(2 * (2 + N)) / N;
end;

function DBuV(const Irms: Double; const H: Complex; const F: Double): Double;
var
  V: Double;
begin
  V := Irms * CAbsX(H) * CAbsX(LISNLine(F));
  if V < 1e-12 then V := 1e-12;
  Result := 20 * Log10(V / 1e-6);
end;

procedure DampFor(const E: TEMIInput; const L: Double; out ARd, ACd, AZ: Double);
begin
  AZ := NaN;
  ARd := 0;
  ACd := 0;
  if E.DampOn and (E.Filter <> efNone) then
  begin
    if E.DampAuto then
    begin
      if L > 0 then EricksonDamping(L, E.Cin, E.DampN, ARd, ACd, AZ)
      else
      begin
        ARd := 0;
        ACd := E.DampN * E.Cin;
      end;
    end
    else
    begin
      ARd := E.Rd;
      ACd := E.Cd;
    end;
  end;
end;

{ mindste margin (dB) til AV-grænsen over alle harmoniske }
function MarginFor(const E: TEMIInput; const HF, HI, HL: TDoubleDynArray;
  const L, Rd, Cd: Double; Store: PDouble): Double;
var
  j: Integer;
  V: Double;
begin
  Result := Infinity;
  for j := 0 to High(HF) do
  begin
    V := DBuV(HI[j], EMITransfer(E, L, Rd, Cd, E.Filter, E.DampOn, HF[j]), HF[j]);
    if Store <> nil then Store[j] := V;
    if HL[j] - V < Result then Result := HL[j] - V;
  end;
end;

{ største |Z_o| over 100 Hz .. 10 MHz }
function ZoPeak(const E: TEMIInput; const L, Rd, Cd: Double; NPts: Integer;
  out FPk: Double): Double;
var
  i: Integer;
  F, Z: Double;
begin
  Result := 0;
  FPk := NaN;
  for i := 0 to NPts - 1 do
  begin
    F := 100 * Power(1e5, i / (NPts - 1));
    Z := CAbsX(EMIZout(E, L, Rd, Cd, F));
    if Z > Result then
    begin
      Result := Z;
      FPk := F;
    end;
  end;
end;

function AnalyzeEMI(const E: TEMIInput): TEMIResult;
const
  NZ = 400;
var
  Res: TEMIResult;
  N1, N2, i, NH: Integer;
  Lf, Rd, Cd, ZE, F, LoL, HiL, MidL, Mg: Double;
  T, Y: TDoubleDynArray;
  Ts, Dt, Acc0, Acc2: Double;
  Found: Boolean;

  function G(const L: Double): Double;
  var
    aRd, aCd, aZ: Double;
  begin
    DampFor(E, L, aRd, aCd, aZ);
    Result := MarginFor(E, Res.HFreq, Res.HIrms, Res.HLimAV, L, aRd, aCd, nil) - E.MarginDB;
  end;

  procedure LimPt(const AF, AQ, AA: Double);
  begin
    SetLength(Res.LimF, Length(Res.LimF) + 1);
    SetLength(Res.LimQP, Length(Res.LimQP) + 1);
    SetLength(Res.LimAV, Length(Res.LimAV) + 1);
    Res.LimF[High(Res.LimF)] := AF;
    Res.LimQP[High(Res.LimQP)] := AQ;
    Res.LimAV[High(Res.LimAV)] := AA;
  end;

begin
  Res := Default(TEMIResult);
  Res.F0 := NaN;
  Res.R0 := NaN;
  Res.StabMargin := NaN;
  Res.ZoMaxErickson := NaN;
  Res.FZoMax := NaN;
  Res.WorstIdx := -1;
  Res.UnfWorstIdx := -1;
  Result := Res;
  if (E.Fsw <= 0) or (E.D <= 0) or (E.D >= 1) then
  begin
    Result.Msg := 'Kræver f_sw > 0 og 0 < D < 1';
    Exit;
  end;
  if (E.IValley < 0) or (E.IPeak < E.IValley) or (E.IPeak <= 0) then
  begin
    Result.Msg := 'Kræver 0 <= I_dal <= I_top og I_top > 0';
    Exit;
  end;
  if (E.Wave = ewContinuous) and ((E.D2 < 0) or (E.D2 >= 1)) then
  begin
    Result.Msg := 'D2 skal ligge i [0; 1) (0 = CCM)';
    Exit;
  end;
  if (E.TRise < 0) or (E.Cin <= 0) or (E.CinESR < 0) or (E.CinESL < 0) then
  begin
    Result.Msg := 'Kræver C_in > 0 og t_r, ESR, ESL >= 0';
    Exit;
  end;
  if (E.Filter <> efNone) and ((E.LfDCR < 0) or ((not E.LAuto) and (E.Lf <= 0))) then
  begin
    Result.Msg := 'Kræver L_f > 0 og DCR >= 0';
    Exit;
  end;
  if (E.Filter = efPi) and ((E.Cf <= 0) or (E.CfESR < 0) or (E.CfESL < 0)) then
  begin
    Result.Msg := 'Pi-filter kræver C_f > 0 og ESR, ESL >= 0';
    Exit;
  end;
  if E.DampOn and (E.Filter <> efNone) then
    if (E.DampAuto and (E.DampN <= 0)) or ((not E.DampAuto) and ((E.Rd < 0) or (E.Cd <= 0))) then
    begin
      Result.Msg := 'Dæmpning kræver n > 0 (automatisk) eller R_d >= 0 og C_d > 0';
      Exit;
    end;
  if (E.VinMin <= 0) or (E.POut <= 0) or (E.Eff <= 0) or (E.Eff > 1) then
  begin
    Result.Msg := 'Kræver V_in,min > 0, P_out > 0 og 0 < η <= 1';
    Exit;
  end;
  N1 := Ceil(EMIFMin / E.Fsw - 1e-9);
  if N1 < 1 then N1 := 1;
  if E.Fsw * N1 > EMIFMax then
  begin
    Result.Msg := 'Ingen harmoniske mellem 150 kHz og 30 MHz';
    Exit;
  end;
  N2 := Floor(EMIFMax / E.Fsw + 1e-9);
  if N2 - N1 + 1 > EMIMaxHarm then N2 := N1 + EMIMaxHarm - 1;
  NH := N2 - N1 + 1;
  Res.NHarm := NH;
  SetLength(Res.HFreq, NH);
  SetLength(Res.HIrms, NH);
  SetLength(Res.HUnf, NH);
  SetLength(Res.HFilt, NH);
  SetLength(Res.HLimQP, NH);
  SetLength(Res.HLimAV, NH);
  Res.UnfWorstMargin := Infinity;
  for i := 0 to NH - 1 do
  begin
    F := E.Fsw * (N1 + i);
    Res.HFreq[i] := F;
    Res.HIrms[i] := Sqrt(2) * CAbsX(EMIHarmonic(E, N1 + i));
    Res.HUnf[i] := DBuV(Res.HIrms[i], EMITransfer(E, 0, 0, 0, efNone, False, F), F);
    Res.HLimQP[i] := CISPR32Limit(F, E.EMIClass, True);
    Res.HLimAV[i] := CISPR32Limit(F, E.EMIClass, False);
    if Res.HLimAV[i] - Res.HUnf[i] < Res.UnfWorstMargin then
    begin
      Res.UnfWorstMargin := Res.HLimAV[i] - Res.HUnf[i];
      Res.UnfWorstIdx := i;
    end;
  end;
  Res.ReqAttDB := Max(0, E.MarginDB - Res.UnfWorstMargin);
  { L_f }
  Lf := 0;
  if E.Filter <> efNone then
  begin
    if not E.LAuto then
      Lf := E.Lf
    else if G(0) >= 0 then
    begin
      Lf := 0;
      Res.Msg := 'Kravet er opfyldt uden L_f';
    end
    else
    begin
      Found := False;
      LoL := 1e-9;
      HiL := LoL;
      for i := 0 to 140 do
      begin
        HiL := 1e-9 * Power(10, i / 20);      { 1 nH .. 10 mH }
        if G(HiL) >= 0 then
        begin
          Found := True;
          Break;
        end;
        LoL := HiL;
      end;
      if Found then
      begin
        for i := 1 to 50 do
        begin
          MidL := Sqrt(LoL * HiL);
          if G(MidL) >= 0 then HiL := MidL else LoL := MidL;
        end;
        Lf := HiL;
      end
      else
      begin
        Lf := 10e-3;
        Res.LAutoFailed := True;
        Res.Msg := 'Ingen L_f op til 10 mH opfylder kravet; brug pi-filter, større C_in eller ' +
          'lavere f_sw';
      end;
    end;
  end;
  if (E.Filter = efL) and (Lf > 100e-6) and (Res.Msg = '') then
    Res.Msg := 'L-filteret kræver en stor L_f; et pi-filter (C_f på linjesiden) er normalt bedre';
  DampFor(E, Lf, Rd, Cd, ZE);
  Res.LfUsed := Lf;
  Res.RdUsed := Rd;
  Res.CdUsed := Cd;
  Res.ZoMaxErickson := ZE;
  Mg := MarginFor(E, Res.HFreq, Res.HIrms, Res.HLimAV, Lf, Rd, Cd, @Res.HFilt[0]);
  Res.WorstMargin := Infinity;
  for i := 0 to NH - 1 do
    if Res.HLimAV[i] - Res.HFilt[i] < Res.WorstMargin then
    begin
      Res.WorstMargin := Res.HLimAV[i] - Res.HFilt[i];
      Res.WorstIdx := i;
    end;
  if IsInfinite(Mg) then Res.WorstMargin := Mg;
  Res.Pass := Res.WorstMargin >= 0;
  if Lf > 0 then
  begin
    Res.F0 := 1 / (2 * Pi * Sqrt(Lf * E.Cin));
    Res.R0 := Sqrt(Lf / E.Cin);
  end;
  { indgangsstrømmens middel og RMS }
  WavePoints(E, T, Y);
  Ts := 1 / E.Fsw;
  Acc0 := 0;
  Acc2 := 0;
  for i := 0 to High(T) - 1 do
  begin
    Dt := T[i + 1] - T[i];
    if Dt <= 0 then Continue;
    Acc0 := Acc0 + Dt * (Y[i] + Y[i + 1]) / 2;
    Acc2 := Acc2 + Dt * (Sqr(Y[i]) + Y[i] * Y[i + 1] + Sqr(Y[i + 1])) / 3;
  end;
  Res.IinAvg := Acc0 / Ts;
  Res.IinRms := Sqrt(Acc2 / Ts);
  Res.ICinRms := Sqrt(Max(Sqr(Res.IinRms) - Sqr(Res.IinAvg), 0));
  Res.I1Rms := Sqrt(2) * CAbsX(EMIHarmonic(E, 1));
  { Middlebrook }
  Res.ZinMag := Sqr(E.VinMin) * E.Eff / E.POut;
  SetLength(Res.ZFreq, NZ);
  SetLength(Res.ZoDB, NZ);
  SetLength(Res.ZinDB, NZ);
  for i := 0 to NZ - 1 do
  begin
    F := 100 * Power(1e5, i / (NZ - 1));
    Res.ZFreq[i] := F;
    Res.ZoDB[i] := 20 * Log10(Max(CAbsX(EMIZout(E, Lf, Rd, Cd, F)), 1e-9));
    Res.ZinDB[i] := 20 * Log10(Res.ZinMag);
  end;
  if (E.Filter <> efNone) and (Lf > 0) then
  begin
    Res.ZoMax := ZoPeak(E, Lf, Rd, Cd, 2000, Res.FZoMax);
    Res.StabMargin := 20 * Log10(Res.ZinMag / Res.ZoMax);
    Res.StabOK := Res.StabMargin >= E.StabMarginDB;
  end
  else
    Res.StabOK := True;
  { grænselinjer }
  for i := 0 to 20 do
  begin
    F := EMIFMin * Power(0.5e6 / EMIFMin, i / 20);
    if i = 20 then F := 0.5e6 * (1 - 1e-9);
    LimPt(F, CISPR32Limit(F, E.EMIClass, True), CISPR32Limit(F, E.EMIClass, False));
  end;
  LimPt(0.5e6, CISPR32Limit(0.5e6, E.EMIClass, True), CISPR32Limit(0.5e6, E.EMIClass, False));
  LimPt(5e6, CISPR32Limit(5e6, E.EMIClass, True), CISPR32Limit(5e6, E.EMIClass, False));
  LimPt(5e6 * (1 + 1e-9), CISPR32Limit(5.1e6, E.EMIClass, True), CISPR32Limit(5.1e6, E.EMIClass, False));
  LimPt(EMIFMax, CISPR32Limit(EMIFMax, E.EMIClass, True), CISPR32Limit(EMIFMax, E.EMIClass, False));
  Res.OK := True;
  if (Res.Msg = '') and (E.Fsw < 9e3) then
    Res.Msg := 'f_sw under 9 kHz: måleren (RBW 9 kHz) adderer flere harmoniske';
  Result := Res;
end;

procedure EMIWorstCase(const E: TEMIInput; const R: TEMIResult; const WS: TWCSettings;
  out Vars: TWCVarArray; out WMargin, WStab: TWCResult);
var
  ILf, ICin, ICf, ICd, IRd: Integer;

  procedure Apply(const X: TDoubleDynArray; out E2: TEMIInput; out L, Rd, Cd: Double);
  begin
    E2 := E;
    L := R.LfUsed;
    Rd := R.RdUsed;
    Cd := R.CdUsed;
    if ILf >= 0 then L := X[ILf];
    if ICin >= 0 then E2.Cin := X[ICin];
    if ICf >= 0 then E2.Cf := X[ICf];
    if ICd >= 0 then Cd := X[ICd];
    if IRd >= 0 then Rd := X[IRd];
  end;

  function FMargin(const X: TDoubleDynArray; TempC: Double): Double;
  var
    E2: TEMIInput;
    L, Rd, Cd: Double;
  begin
    Apply(X, E2, L, Rd, Cd);
    Result := MarginFor(E2, R.HFreq, R.HIrms, R.HLimAV, L, Rd, Cd, nil);
  end;

  function FStab(const X: TDoubleDynArray; TempC: Double): Double;
  var
    E2: TEMIInput;
    L, Rd, Cd, FP: Double;
  begin
    Apply(X, E2, L, Rd, Cd);
    Result := 20 * Log10(R.ZinMag / ZoPeak(E2, L, Rd, Cd, 600, FP));
  end;

begin
  Vars := nil;
  WMargin := Default(TWCResult);
  WStab := Default(TWCResult);
  ILf := -1; ICin := -1; ICf := -1; ICd := -1; IRd := -1;
  if not R.OK then Exit;
  if (E.Filter <> efNone) and (R.LfUsed > 0) then
  begin
    WCAdd(Vars, WCInd('L_f', R.LfUsed, WS));
    ILf := High(Vars);
  end;
  WCAdd(Vars, WCCap('C_in', E.Cin, WS));
  ICin := High(Vars);
  if E.Filter = efPi then
  begin
    WCAdd(Vars, WCCap('C_f', E.Cf, WS));
    ICf := High(Vars);
  end;
  if E.DampOn and (E.Filter <> efNone) and (R.CdUsed > 0) then
  begin
    WCAdd(Vars, WCCap('C_d', R.CdUsed, WS));
    ICd := High(Vars);
    if R.RdUsed > 0 then
    begin
      WCAdd(Vars, WCRes('R_d', R.RdUsed, WS));
      IRd := High(Vars);
    end;
  end;
  WMargin := WCAnalyze(Vars, WS, @FMargin);
  if ILf >= 0 then
    WStab := WCAnalyze(Vars, WS, @FStab);
end;

end.
