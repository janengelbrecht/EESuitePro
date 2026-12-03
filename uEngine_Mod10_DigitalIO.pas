{ ============================================================================
  EE-Suite Pro  -  uEngine_Mod10_DigitalIO.pas
  Modul 10 motor: digitale interfaces, timing og logikniveauer.
  Ingen LCL-afhængighed.

  I²C pull-up (NXP UM10204, rev. 7)
  ---------------------------------
    R_p,min = (V_DD - V_OL,max)/I_OL
    R_p,max = t_r/(0,8473·C_b)        (0,8473 = ln(0,7/0,3): 30 % → 70 % V_DD)
    Tilstande: Standard 100 kHz (t_r ≤ 1000 ns, I_OL 3 mA),
               Fast 400 kHz (t_r ≤ 300 ns, I_OL 3 mA),
               Fast-mode Plus 1 MHz (t_r ≤ 120 ns, I_OL 20 mA).
    V_OL,max = 0,4 V (V_DD > 2 V) ellers 0,2·V_DD.  C_b,max = 400 pF (550 pF Fm+).
    Anbefaling: største E-serie-værdi ≤ 0,8·R_p,max (20 % reserve på
    stigetiden), dog ≥ R_p,min.

  RS-485 (TIA/EIA-485-A, TSB-89) og CAN (ISO 11898-2)
  --------------------------------------------------
    Fail-safe: R_pu fra A til V_CC og R_pd fra B til GND (R_b hver).
    Med tilpasset terminering i den forspændte ende:
      R_T1 ∥ 2R_b = Z0  →  R_T1 = Z0·2R_b/(2R_b - Z0)
    Tomgangsspænding (Thevenin): V_AB = V_CC·R_L/(2R_b + R_L),
      R_L = R_T1 ∥ R_T2 ∥ R_rx,  R_rx = 24 kΩ/UL_total (differentielt).
    2R_b løses med bisektion, så V_AB = krævet fail-safe-spænding.
    Driverens differentielle last skal være ≥ 54 Ω (TIA-485 testlast).
    Længde: RS-485 L ≤ min(1200 m, 10^8 bit·m/s / baud) (TSB-89-tommelfinger).
    CAN: SP·t_bit ≥ 2·(L·t_p + t_loop) → L_max = (SP·t_bit/2 - t_loop)/t_p.
    Stub: L_stub ≤ t_r·v/10 (v = v_f·c).
    Delt CAN-terminering: 2 × Z0/2 med C_split; f_c = 1/(2π·Z0/4·C_split).

  Logikniveauer (JEDEC JESD8-x, 74HC/HCT/LS-datablade)
  ----------------------------------------------------
    NM_H = V_OH,min(driver) - V_IH,min(modtager)
    NM_L = V_IL,max(modtager) - V_OL,max(driver)
    Kompatibel når begge > 0 og V_OH,max ≤ modtagerens maks. indgang.
    Bidirektionel N-MOSFET-niveauskifter (gate på V_DD,L):
      kræver V_DD,L ≥ V_th,max + 0,4 V for lav R_DS(on),
      R ≤ t_r/(0,8473·C) på hver side, I_sink = V_DD,L/R_L + V_DD,H/R_H ≤ I_OL,
      V_OL på modsatte side = V_OL + I_sink·R_DS(on).

  RC-reset og debounce med Schmitt-trigger
  ----------------------------------------
    Debounce (kontakt til GND, R1 pull-up, R2 i serie med C til indgangen):
      tryk:   V_C(t) = V_DD·e^(-t/(R2·C))       → t_tryk = R2·C·ln(V_DD/V_T-)
      slip:   V_C(t) = V_DD·(1 - e^(-t/((R1+R2)·C)))
                                               → t_slip = (R1+R2)·C·ln(V_DD/(V_DD - V_T+))
      Worst case: t_tryk bruger V_T-,max og t_slip bruger V_T+,min; begge ≥ t_prel.
    RC-reset: t_reset = R·C·ln(V_DD/(V_DD - V_th)), R = R_ext ∥ R_pu,int.
  ============================================================================ }
unit uEngine_Mod10_DigitalIO;

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}

interface

uses
  SysUtils, Math, Types, uCore_ESeries, uCore_WorstCase;

const
  I2CRiseK = 0.8473;
  CLight = 299792458.0;

type
  { =============================================================== I²C }
  TI2CMode = (imStandard, imFast, imFastPlus);

  TI2CInput = record
    Mode: TI2CMode;
    VDD: Double;
    CBus: Double;
    VOL: Double;            { 0 = automatisk efter V_DD }
    IOL: Double;            { 0 = standardværdi for tilstanden }
    TRise: Double;          { 0 = standardværdi for tilstanden }
    Series: TESeries;
  end;

  TI2CResult = record
    OK: Boolean;
    Msg: string;
    VOL, IOL, TRise, CMax: Double;
    RpMin, RpMax: Double;
    Rp: Double;             { anbefalet E-serie-værdi }
    TRiseActual: Double;
    ILow: Double;           { strøm pr. linje i lav tilstand }
    PLow: Double;           { effekt pr. linje i lav tilstand }
    WindowOK: Boolean;
    CapOK: Boolean;
    CMaxForRp: Double;      { største C_b for den valgte R_p }
    { R_p,max(C_b) for de tre tilstande + R_p,min }
    CSweep: TDoubleDynArray;
    RMaxSm, RMaxFm, RMaxFmp: TDoubleDynArray;
  end;

  { ========================================================== RS-485/CAN }
  TBusKind = (bkRS485, bkCAN);

  TBusInput = record
    Kind: TBusKind;
    Z0: Double;
    VCC: Double;
    VFailSafe: Double;      { krævet tomgangs-V_AB [V] }
    Nodes: Integer;
    ULPerNode: Double;      { 1, 1/2, 1/4, 1/8 }
    Baud: Double;
    Length: Double;         { [m] }
    VF: Double;             { hastighedsfaktor (0,66-0,8) }
    TRiseDrv: Double;       { driverens stigetid [s] }
    TLoop: Double;          { CAN: transceiver+controller loop-forsinkelse [s] }
    SamplePoint: Double;    { CAN: 0..1 }
    RDiffNode: Double;      { CAN: differentiel indgangsmodstand pr. node [Ω] }
    CSplit: Double;         { CAN: delt terminering [F] }
    Series: TESeries;
  end;

  TBusResult = record
    OK: Boolean;
    Msg: string;
    RT: Double;             { terminering i den ikke-forspændte ende }
    { RS-485 fail-safe }
    RbIdeal, Rb, RT1Ideal, RT1: Double;
    VAB: Double;            { med E-serie-værdier }
    ZEnd: Double;           { R_T1 ∥ 2R_b (skal ≈ Z0) }
    IBias: Double;
    PBias: Double;
    RLoadDiff: Double;      { driverens differentielle last }
    DriverLoadOK: Boolean;
    ULTotal: Double;
    ULOK: Boolean;
    { længde }
    LMax: Double;
    LengthOK: Boolean;
    TProp: Double;          { [s/m] }
    StubMax: Double;
    { CAN }
    RSplit: Double;
    FSplit: Double;
    NMaxCAN: Integer;
    { V_AB vs R_b til graf }
    RbSweep, VABSweep: TDoubleDynArray;
    BaudSweep, LSweep: TDoubleDynArray;
  end;

  { ======================================================= logikniveauer }
  TLogicFamily = record
    Name: string;
    VDD: Double;
    VOH, VOL, VIH, VIL: Double;
    VInMax: Double;         { højeste tilladte indgangsspænding }
  end;

  TLevelInput = record
    Drv: TLogicFamily;
    Rx: TLogicFamily;
    { N-MOSFET niveauskifter }
    VDDL, VDDH: Double;
    VthMax: Double;
    RDSon: Double;
    CL, CH: Double;         { kapacitet på lav/høj side }
    BitRate: Double;
    RiseFrac: Double;       { tilladt stigetid som andel af bittid }
    IOLDrv: Double;         { driverens sænkestrøm }
    VOLDrv: Double;
    Series: TESeries;
  end;

  TLevelResult = record
    OK: Boolean;
    Msg: string;
    NMH, NML: Double;
    Compatible: Boolean;
    OverVoltage: Boolean;
    Verdict: string;
    { niveauskifter }
    ShiftOK: Boolean;
    ShiftMsg: string;
    TRReq: Double;
    RLMax, RHMax: Double;
    RL, RH: Double;
    TRL, TRH: Double;
    ISink: Double;
    VOLFar: Double;
    VGSMargin: Double;
    BitRateMax: Double;
  end;

  { ==================================================== debounce/reset }
  TRCMode = (rcDebounce, rcReset);

  TRCInput = record
    Mode: TRCMode;
    VDD: Double;
    VTPMin, VTPMax: Double; { V_T+ }
    VTNMin, VTNMax: Double; { V_T- }
    C: Double;
    TBounce: Double;        { debounce: prelletid }
    TReset: Double;         { reset: ønsket forsinkelse }
    VThReset: Double;       { reset: tærskel [V] }
    RPuInt: Double;         { reset: intern pull-up, 0 = ingen }
    Series: TESeries;
  end;

  TRCResult = record
    OK: Boolean;
    Msg: string;
    CE: Double;
    R1Ideal, R2Ideal: Double;
    R1, R2: Double;
    TPressMin, TPressMax: Double;
    TReleaseMin, TReleaseMax: Double;
    IPress: Double;         { strøm gennem kontakten (V_DD/R1) }
    { reset }
    RIdeal, R, REff: Double;
    TResetAct: Double;
    { tidsforløb (debounce med prel-mønster, eller reset) }
    T, VIn, VC, VOut: TDoubleDynArray;
    OutEdges: Integer;
    { prelmønster (debounce): skiftetider og kontakttilstand efter skiftet }
    THold: Double;
    BounceT: TDoubleDynArray;
    BounceClosed: array of Boolean;
  end;

const
  I2CModeNames: array[TI2CMode] of string = ('Standard-mode (100 kHz)', 'Fast-mode (400 kHz)',
    'Fast-mode Plus (1 MHz)');
  I2CModeShort: array[TI2CMode] of string = ('Sm', 'Fm', 'Fm+');
  I2CTRise: array[TI2CMode] of Double = (1000e-9, 300e-9, 120e-9);
  I2CIOL: array[TI2CMode] of Double = (3e-3, 3e-3, 20e-3);
  I2CCMax: array[TI2CMode] of Double = (400e-12, 400e-12, 550e-12);
  I2CFreq: array[TI2CMode] of Double = (100e3, 400e3, 1e6);
  BusKindNames: array[TBusKind] of string = ('RS-485', 'CAN (ISO 11898-2)');

  LogicFamilyCount = 9;
  LogicFamilies: array[0..LogicFamilyCount - 1] of TLogicFamily = (
    (Name: '1,2 V CMOS (JESD8-12)'; VDD: 1.2; VOH: 0.9; VOL: 0.3; VIH: 0.78; VIL: 0.42; VInMax: 1.5),
    (Name: '1,8 V LVCMOS (JESD8-7)'; VDD: 1.8; VOH: 1.35; VOL: 0.45; VIH: 1.17; VIL: 0.63; VInMax: 2.1),
    (Name: '2,5 V LVCMOS (JESD8-5)'; VDD: 2.5; VOH: 2.0; VOL: 0.4; VIH: 1.7; VIL: 0.7; VInMax: 2.8),
    (Name: '3,3 V LVCMOS (JESD8C)'; VDD: 3.3; VOH: 3.1; VOL: 0.2; VIH: 2.0; VIL: 0.8; VInMax: 3.6),
    (Name: '3,3 V LVTTL (JESD8C)'; VDD: 3.3; VOH: 2.4; VOL: 0.4; VIH: 2.0; VIL: 0.8; VInMax: 3.6),
    (Name: '3,3 V 5V-tolerant (74LVC)'; VDD: 3.3; VOH: 2.4; VOL: 0.4; VIH: 2.0; VIL: 0.8; VInMax: 5.5),
    (Name: '5,0 V CMOS (74HC)'; VDD: 5.0; VOH: 4.4; VOL: 0.1; VIH: 3.5; VIL: 1.5; VInMax: 5.5),
    (Name: '5,0 V HCT/ACT (TTL-indgange)'; VDD: 5.0; VOH: 4.4; VOL: 0.1; VIH: 2.0; VIL: 0.8; VInMax: 5.5),
    (Name: '5,0 V TTL (74LS)'; VDD: 5.0; VOH: 2.7; VOL: 0.5; VIH: 2.0; VIL: 0.8; VInMax: 5.5));

function DefaultI2C: TI2CInput;
function AnalyzeI2C(const I: TI2CInput): TI2CResult;
function I2CVOLDefault(VDD: Double): Double;
{ worst-case af stigetiden 0,8473·R_p·C_b og strømmen i lav (V_DD - V_OL)/R_p med
  V_DD (forsyning), R_p (tolerance + TK) og C_b (kondensator-tolerance som usikkerhed) }
procedure I2CWorstCase(const I: TI2CInput; const R: TI2CResult; const S: TWCSettings;
  out Vars: TWCVarArray; out WRise, WLow: TWCResult);
function DefaultBus: TBusInput;
function AnalyzeBus(const I: TBusInput): TBusResult;
function BusVAB(VCC, TwoRb, RT1, RT2, RRx: Double): Double;
function DefaultLevel: TLevelInput;
function AnalyzeLevel(const I: TLevelInput): TLevelResult;
function LevelCompatible(const D, R: TLogicFamily; out NMH, NML: Double): Boolean;
function DefaultRC: TRCInput;
function AnalyzeRC(const I: TRCInput): TRCResult;
{ fælles worst-case (Etape 15). RS-485: tomgangs-V_AB med V_CC (forsyning) og de fem
  modstande (R-tolerance + TK). RC: korteste tryk-/sliptid (debounce) eller reset-tid med
  R, C, V_DD og reset-tærsklen (reference). }
function BusFailSafeWorstCase(const I: TBusInput; const R: TBusResult; const S: TWCSettings;
  out Vars: TWCVarArray): TWCResult;
procedure RCWorstCase(const I: TRCInput; const R: TRCResult; const S: TWCSettings;
  out Vars: TWCVarArray; out WPress, WRelease, WReset: TWCResult);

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

function Par(A, B: Double): Double;
begin
  if IsInfinite(A) then Exit(B);
  if IsInfinite(B) then Exit(A);
  if A + B <= 0 then Exit(0);
  Result := A * B / (A + B);
end;

{ ==================================================================== I²C }

function I2CVOLDefault(VDD: Double): Double;
begin
  if VDD > 2 then Result := 0.4 else Result := 0.2 * VDD;
end;

function DefaultI2C: TI2CInput;
begin
  Result.Mode := imFast;
  Result.VDD := 3.3;
  Result.CBus := 150e-12;
  Result.VOL := 0;
  Result.IOL := 0;
  Result.TRise := 0;
  Result.Series := esE24;
end;

function AnalyzeI2C(const I: TI2CInput): TI2CResult;
var
  R: TI2CResult;
  k, N: Integer;
  C, Cand: Double;
begin
  R := Default(TI2CResult);
  R.OK := False;
  if not (Fin(I.VDD) and Fin(I.CBus) and Fin(I.VOL) and Fin(I.IOL) and Fin(I.TRise)) then
  begin
    R.Msg := 'Ugyldigt tal i indtastningen.';
    Exit(R);
  end;
  if (I.VDD <= 0) or (I.VDD > 6) or (I.CBus <= 0) or (I.VOL < 0) or (I.IOL < 0) or
    (I.TRise < 0) then
  begin
    R.Msg := '0 < V_DD ≤ 6 V og C_b > 0; V_OL, I_OL og t_r ≥ 0 (0 = standardværdi).';
    Exit(R);
  end;
  if I.VOL > 0 then R.VOL := I.VOL else R.VOL := I2CVOLDefault(I.VDD);
  if I.IOL > 0 then R.IOL := I.IOL else R.IOL := I2CIOL[I.Mode];
  if I.TRise > 0 then R.TRise := I.TRise else R.TRise := I2CTRise[I.Mode];
  R.CMax := I2CCMax[I.Mode];
  if R.VOL >= I.VDD then
  begin
    R.Msg := 'V_OL skal være mindre end V_DD.';
    Exit(R);
  end;
  R.RpMin := (I.VDD - R.VOL) / R.IOL;
  R.RpMax := R.TRise / (I2CRiseK * I.CBus);
  R.WindowOK := R.RpMax >= R.RpMin;
  R.CapOK := I.CBus <= R.CMax;
  if R.WindowOK then
  begin
    Cand := ENextDown(0.8 * R.RpMax * (1 + 1e-9), I.Series);
    if Cand < R.RpMin then
    begin
      Cand := ENextUp(R.RpMin * (1 - 1e-9), I.Series);
      if Cand > R.RpMax then Cand := Sqrt(R.RpMin * R.RpMax);
    end;
    R.Rp := Cand;
  end
  else
    R.Rp := ENextUp(R.RpMin * (1 - 1e-9), I.Series);
  R.TRiseActual := I2CRiseK * R.Rp * I.CBus;
  R.ILow := (I.VDD - R.VOL) / R.Rp;
  R.PLow := I.VDD * I.VDD / R.Rp;
  R.CMaxForRp := R.TRise / (I2CRiseK * R.Rp);
  N := 60;
  SetLength(R.CSweep, N + 1);
  SetLength(R.RMaxSm, N + 1);
  SetLength(R.RMaxFm, N + 1);
  SetLength(R.RMaxFmp, N + 1);
  for k := 0 to N do
  begin
    C := 10e-12 * Power(50, k / N);
    R.CSweep[k] := C;
    R.RMaxSm[k] := I2CTRise[imStandard] / (I2CRiseK * C);
    R.RMaxFm[k] := I2CTRise[imFast] / (I2CRiseK * C);
    R.RMaxFmp[k] := I2CTRise[imFastPlus] / (I2CRiseK * C);
  end;
  R.OK := True;
  Result := R;
end;

{ ================================================================ RS-485 }

function DefaultBus: TBusInput;
begin
  Result.Kind := bkRS485;
  Result.Z0 := 120;
  Result.VCC := 5;
  Result.VFailSafe := 0.25;
  Result.Nodes := 16;
  Result.ULPerNode := 1;
  Result.Baud := 115200;
  Result.Length := 300;
  Result.VF := 0.7;
  Result.TRiseDrv := 50e-9;
  Result.TLoop := 210e-9;
  Result.SamplePoint := 0.875;
  Result.RDiffNode := 25e3;
  Result.CSplit := 4.7e-9;
  Result.Series := esE24;
end;

function BusVAB(VCC, TwoRb, RT1, RT2, RRx: Double): Double;
var
  RL: Double;
begin
  RL := Par(Par(RT1, RT2), RRx);
  Result := VCC * RL / (TwoRb + RL);
end;

function MatchedRT1(Z0, TwoRb: Double): Double;
begin
  if TwoRb <= Z0 then Exit(Infinity);
  Result := Z0 * TwoRb / (TwoRb - Z0);
end;

function AnalyzeBus(const I: TBusInput): TBusResult;
var
  R: TBusResult;
  RRx, Lo, Hi, Mid, V, x, TBit: Double;
  k, N: Integer;
begin
  R := Default(TBusResult);
  R.OK := False;
  if not (Fin(I.Z0) and Fin(I.VCC) and Fin(I.VFailSafe) and Fin(I.ULPerNode) and
    Fin(I.Baud) and Fin(I.Length) and Fin(I.VF) and Fin(I.TRiseDrv) and Fin(I.TLoop) and
    Fin(I.SamplePoint) and Fin(I.RDiffNode) and Fin(I.CSplit)) then
  begin
    R.Msg := 'Ugyldigt tal i indtastningen.';
    Exit(R);
  end;
  if (I.Z0 <= 0) or (I.Baud <= 0) or (I.Length < 0) or (I.VF <= 0) or (I.VF > 1) or
    (I.TRiseDrv <= 0) or (I.Nodes < 1) or (I.Nodes > 512) then
  begin
    R.Msg := 'Z0, baudrate og t_r > 0; 0 < v_f ≤ 1; længde ≥ 0; 1-512 noder.';
    Exit(R);
  end;
  R.RT := I.Z0;
  R.TProp := 1 / (I.VF * CLight);
  R.StubMax := I.TRiseDrv / 10 / R.TProp;
  if I.Kind = bkRS485 then
  begin
    if (I.VCC <= 0) or (I.VFailSafe <= 0) or (I.ULPerNode <= 0) then
    begin
      R.Msg := 'V_CC, krævet V_AB og UL pr. node skal være > 0.';
      Exit(R);
    end;
    R.ULTotal := I.Nodes * I.ULPerNode;
    R.ULOK := R.ULTotal <= 32;
    RRx := 24e3 / R.ULTotal;
    { 2R_b ved ideel tilpasning: V_AB(2R_b) falder monotont med 2R_b }
    Lo := I.Z0 * 1.0001;
    Hi := 1e7;
    if BusVAB(I.VCC, Lo, MatchedRT1(I.Z0, Lo), I.Z0, RRx) < I.VFailSafe then
    begin
      R.Msg := Format('Krævet V_AB = %.3g V kan ikke nås med V_CC = %.3g V og Z0 = %.4g Ω.',
        [I.VFailSafe, I.VCC, I.Z0]);
      Exit(R);
    end;
    for k := 1 to 200 do
    begin
      Mid := Sqrt(Lo * Hi);
      if BusVAB(I.VCC, Mid, MatchedRT1(I.Z0, Mid), I.Z0, RRx) >= I.VFailSafe then Lo := Mid
      else Hi := Mid;
    end;
    R.RbIdeal := Lo / 2;
    { E-serie: R_b næste ned; R_T1 det nabotal (ned/op), der holder kravet og
      giver R_T1 ∥ 2R_b nærmest Z0. Klarer ingen af dem kravet, tages R_b et trin ned. }
    R.Rb := ENextDown(R.RbIdeal, I.Series);
    for k := 1 to 8 do
    begin
      if 2 * R.Rb <= I.Z0 then
      begin
        R.Rb := R.RbIdeal;
        R.RT1 := MatchedRT1(I.Z0, 2 * R.Rb);
        Break;
      end;
      R.RT1Ideal := MatchedRT1(I.Z0, 2 * R.Rb);
      Lo := ENextDown(R.RT1Ideal, I.Series);
      Hi := ENextUp(R.RT1Ideal, I.Series);
      V := BusVAB(I.VCC, 2 * R.Rb, Lo, I.Z0, RRx);
      x := BusVAB(I.VCC, 2 * R.Rb, Hi, I.Z0, RRx);
      if (V >= I.VFailSafe) and (x >= I.VFailSafe) then
      begin
        if Abs(Par(Lo, 2 * R.Rb) - I.Z0) <= Abs(Par(Hi, 2 * R.Rb) - I.Z0) then R.RT1 := Lo
        else R.RT1 := Hi;
        Break;
      end
      else if V >= I.VFailSafe then begin R.RT1 := Lo; Break; end
      else if x >= I.VFailSafe then begin R.RT1 := Hi; Break; end;
      R.RT1 := Hi;
      R.Rb := ENextDown(R.Rb * (1 - 1e-6), I.Series);
    end;
    R.RT1Ideal := MatchedRT1(I.Z0, 2 * R.RbIdeal);
    R.VAB := BusVAB(I.VCC, 2 * R.Rb, R.RT1, I.Z0, RRx);
    R.ZEnd := Par(R.RT1, 2 * R.Rb);
    R.IBias := I.VCC / (2 * R.Rb + Par(Par(R.RT1, I.Z0), RRx));
    R.PBias := I.VCC * R.IBias;
    { driverlast: R_T1 ∥ R_T2 ∥ 2R_b ∥ R_rx }
    R.RLoadDiff := Par(Par(Par(R.RT1, I.Z0), 2 * R.Rb), RRx);
    R.DriverLoadOK := R.RLoadDiff >= 54 * 0.999;
    R.LMax := Min(1200, 1e8 / I.Baud);
    N := 60;
    SetLength(R.RbSweep, N + 1);
    SetLength(R.VABSweep, N + 1);
    for k := 0 to N do
    begin
      x := I.Z0 * 0.51 * Power(200, k / N);     { R_b fra ~Z0/2 til 100·Z0 }
      R.RbSweep[k] := x;
      V := BusVAB(I.VCC, 2 * x, MatchedRT1(I.Z0, 2 * x), I.Z0, RRx);
      R.VABSweep[k] := V;
    end;
    R.RSplit := NaN;
    R.FSplit := NaN;
    R.NMaxCAN := 0;
  end
  else
  begin
    if (I.SamplePoint <= 0.5) or (I.SamplePoint >= 1) or (I.TLoop < 0) or
      (I.RDiffNode <= 0) or (I.CSplit <= 0) then
    begin
      R.Msg := 'CAN: 0,5 < samplepunkt < 1, t_loop ≥ 0, R_diff pr. node > 0 og C_split > 0.';
      Exit(R);
    end;
    TBit := 1 / I.Baud;
    R.LMax := (I.SamplePoint * TBit / 2 - I.TLoop) / R.TProp;
    if R.LMax < 0 then R.LMax := 0;
    R.RSplit := I.Z0 / 2;
    R.FSplit := 1 / (2 * Pi * (I.Z0 / 4) * I.CSplit);
    { driverlast skal være ≥ 45 Ω (ISO 11898-2): 1/(2/Z0 + n/R_diff) ≥ 45 }
    x := 1 / 45 - 2 / I.Z0;
    if x <= 0 then R.NMaxCAN := 0
    else R.NMaxCAN := Floor(x * I.RDiffNode + 1e-9);
    R.RLoadDiff := 1 / (2 / I.Z0 + I.Nodes / I.RDiffNode);
    R.DriverLoadOK := R.RLoadDiff >= 45 * 0.999;
    R.ULTotal := I.Nodes;
    R.ULOK := I.Nodes <= R.NMaxCAN;
    R.RbIdeal := NaN; R.Rb := NaN; R.RT1Ideal := NaN; R.RT1 := I.Z0;
    R.VAB := NaN; R.ZEnd := I.Z0; R.IBias := 0; R.PBias := 0;
  end;
  R.LengthOK := I.Length <= R.LMax;
  { L_max vs baud (log) }
  N := 60;
  SetLength(R.BaudSweep, N + 1);
  SetLength(R.LSweep, N + 1);
  for k := 0 to N do
  begin
    x := 1e3 * Power(1e4, k / N);                 { 1 kbit/s .. 10 Mbit/s }
    R.BaudSweep[k] := x;
    if I.Kind = bkRS485 then R.LSweep[k] := Min(1200, 1e8 / x)
    else R.LSweep[k] := Max(0.1, (I.SamplePoint / x / 2 - I.TLoop) / R.TProp);
  end;
  R.OK := True;
  Result := R;
end;

{ ========================================================== logikniveauer }

function LevelCompatible(const D, R: TLogicFamily; out NMH, NML: Double): Boolean;
begin
  NMH := D.VOH - R.VIH;
  NML := R.VIL - D.VOL;
  Result := (NMH > 0) and (NML > 0) and (D.VDD <= R.VInMax + 1e-9);
end;

function DefaultLevel: TLevelInput;
begin
  Result.Drv := LogicFamilies[3];
  Result.Rx := LogicFamilies[6];
  Result.VDDL := 3.3;
  Result.VDDH := 5.0;
  Result.VthMax := 1.5;          { BSS138 }
  Result.RDSon := 6;             { BSS138 ved V_GS = 2,5-3,3 V (maks.) }
  Result.CL := 30e-12;
  Result.CH := 50e-12;
  Result.BitRate := 400e3;
  Result.RiseFrac := 0.3;
  Result.IOLDrv := 3e-3;
  Result.VOLDrv := 0.4;
  Result.Series := esE24;
end;

function AnalyzeLevel(const I: TLevelInput): TLevelResult;
var
  R: TLevelResult;
  D, X: TLogicFamily;
begin
  R := Default(TLevelResult);
  R.OK := False;
  D := I.Drv;
  X := I.Rx;
  if not (Fin(D.VDD) and Fin(D.VOH) and Fin(D.VOL) and Fin(D.VIH) and Fin(D.VIL) and
    Fin(X.VDD) and Fin(X.VOH) and Fin(X.VOL) and Fin(X.VIH) and Fin(X.VIL) and Fin(X.VInMax) and
    Fin(I.VDDL) and Fin(I.VDDH) and Fin(I.VthMax) and Fin(I.RDSon) and Fin(I.CL) and
    Fin(I.CH) and Fin(I.BitRate) and Fin(I.RiseFrac) and Fin(I.IOLDrv) and Fin(I.VOLDrv)) then
  begin
    R.Msg := 'Ugyldigt tal i indtastningen.';
    Exit(R);
  end;
  if (D.VDD <= 0) or (D.VOH <= D.VOL) or (D.VOH > D.VDD) or (D.VOL < 0) or
    (X.VDD <= 0) or (X.VIH <= X.VIL) or (X.VIL < 0) or (X.VInMax <= 0) then
  begin
    R.Msg := 'Kræver 0 ≤ V_OL < V_OH ≤ V_DD for driveren og 0 ≤ V_IL < V_IH for modtageren.';
    Exit(R);
  end;
  R.Compatible := LevelCompatible(D, X, R.NMH, R.NML);
  R.OverVoltage := D.VDD > X.VInMax + 1e-9;
  if R.Compatible then R.Verdict := 'Direkte kompatibel'
  else if R.OverVoltage then R.Verdict := 'IKKE kompatibel: driverens V_OH overskrider modtagerens maks. indgang'
  else if R.NMH <= 0 then R.Verdict := 'IKKE kompatibel: V_OH,min < V_IH,min (høj-niveau)'
  else R.Verdict := 'IKKE kompatibel: V_OL,max > V_IL,max (lav-niveau)';

  { niveauskifter }
  R.ShiftOK := False;
  R.ShiftMsg := '';
  if (I.VDDL <= 0) or (I.VDDH < I.VDDL) or (I.VthMax <= 0) or (I.RDSon < 0) or (I.CL <= 0) or
    (I.CH <= 0) or (I.BitRate <= 0) or (I.RiseFrac <= 0) or (I.RiseFrac > 0.5) or
    (I.IOLDrv <= 0) or (I.VOLDrv < 0) or (I.VOLDrv >= I.VDDL) then
  begin
    R.ShiftMsg := 'Niveauskifter: 0 < V_DD,L ≤ V_DD,H, V_th > 0, C > 0, bitrate > 0, ' +
      '0 < t_r-andel ≤ 0,5, I_OL > 0, 0 ≤ V_OL < V_DD,L.';
    R.TRReq := NaN; R.RLMax := NaN; R.RHMax := NaN; R.RL := NaN; R.RH := NaN;
    R.TRL := NaN; R.TRH := NaN; R.ISink := NaN; R.VOLFar := NaN; R.VGSMargin := NaN;
    R.BitRateMax := NaN;
    R.OK := True;
    Exit(R);
  end;
  R.VGSMargin := I.VDDL - I.VthMax;
  R.TRReq := I.RiseFrac / I.BitRate;
  R.RLMax := R.TRReq / (0.8473 * I.CL);
  R.RHMax := R.TRReq / (0.8473 * I.CH);
  R.RL := ENextDown(R.RLMax, I.Series);
  R.RH := ENextDown(R.RHMax, I.Series);
  R.TRL := 0.8473 * R.RL * I.CL;
  R.TRH := 0.8473 * R.RH * I.CH;
  R.ISink := (I.VDDL - I.VOLDrv) / R.RL + (I.VDDH - I.VOLDrv) / R.RH;
  if R.ISink > I.IOLDrv then
  begin
    { pull-ups for små: sæt dem efter sænkestrømmen og nedsæt bitraten }
    R.RL := ENextUp(2 * (I.VDDL - I.VOLDrv) / I.IOLDrv, I.Series);
    R.RH := ENextUp(2 * (I.VDDH - I.VOLDrv) / I.IOLDrv, I.Series);
    R.TRL := 0.8473 * R.RL * I.CL;
    R.TRH := 0.8473 * R.RH * I.CH;
    R.ISink := (I.VDDL - I.VOLDrv) / R.RL + (I.VDDH - I.VOLDrv) / R.RH;
  end;
  R.VOLFar := I.VOLDrv + R.ISink * I.RDSon;
  R.BitRateMax := I.RiseFrac / Max(R.TRL, R.TRH);
  R.ShiftOK := (R.VGSMargin >= 0.4) and (R.ISink <= I.IOLDrv * 1.000001) and
    (R.BitRateMax >= I.BitRate * 0.999);
  if R.VGSMargin < 0.4 then
    R.ShiftMsg := 'V_DD,L - V_th,max < 0,4 V: MOSFET''en tænder ikke sikkert. Vælg lavere V_th.'
  else if R.BitRateMax < I.BitRate * 0.999 then
    R.ShiftMsg := 'Pull-ups begrænset af driverens I_OL; bitraten kan ikke nås.'
  else
    R.ShiftMsg := 'OK';
  R.OK := True;
  Result := R;
end;

{ ============================================================= debounce }

function DefaultRC: TRCInput;
begin
  { 74HC14 ved V_CC = 4,5 V (NXP-datablad, min/maks) }
  Result.Mode := rcDebounce;
  Result.VDD := 5;
  Result.VTPMin := 1.7;
  Result.VTPMax := 3.15;
  Result.VTNMin := 0.9;
  Result.VTNMax := 2.0;
  Result.C := 100e-9;
  Result.TBounce := 10e-3;
  Result.TReset := 50e-3;
  Result.VThReset := 0.7 * 5;
  Result.RPuInt := 0;
  Result.Series := esE24;
end;

{ deterministisk prelmønster: (tid, lukket) - lukker ved 0, åbner ved t_hold }
procedure BuildBounce(TB, THold: Double; out ST: TDoubleDynArray; out SClosed: array of Boolean;
  out Count: Integer);
const
  { andele af prelletiden, aftagende intervaller }
  Fr: array[0..7] of Double = (0, 0.08, 0.22, 0.34, 0.52, 0.62, 0.78, 0.86);
var
  k: Integer;
begin
  ST := nil;
  SetLength(ST, 18);
  Count := 0;
  for k := 0 to 7 do
  begin
    ST[Count] := Fr[k] * TB;
    SClosed[Count] := (k mod 2) = 0;
    Inc(Count);
  end;
  { fast lukket fra 0,92·t_b; slip ved THold med prel }
  ST[Count] := 0.92 * TB; SClosed[Count] := True; Inc(Count);
  for k := 0 to 7 do
  begin
    ST[Count] := THold + Fr[k] * TB;
    SClosed[Count] := (k mod 2) = 1;
    Inc(Count);
  end;
  ST[Count] := THold + 0.92 * TB; SClosed[Count] := False; Inc(Count);
end;

function AnalyzeRC(const I: TRCInput): TRCResult;
var
  R: TRCResult;
  VTPtyp, VTNtyp, THold, TEnd, dt, t, V, Vc, Tau, Vinf: Double;
  ST: TDoubleDynArray;
  SC: array[0..17] of Boolean;
  Cnt, k, Seg, N: Integer;
  Closed, OutHigh, PrevOut: Boolean;
begin
  R := Default(TRCResult);
  R.OK := False;
  if not (Fin(I.VDD) and Fin(I.VTPMin) and Fin(I.VTPMax) and Fin(I.VTNMin) and
    Fin(I.VTNMax) and Fin(I.C) and Fin(I.TBounce) and Fin(I.TReset) and Fin(I.VThReset) and
    Fin(I.RPuInt)) then
  begin
    R.Msg := 'Ugyldigt tal i indtastningen.';
    Exit(R);
  end;
  if (I.VDD <= 0) or (I.C <= 0) then
  begin
    R.Msg := 'V_DD og C skal være > 0.';
    Exit(R);
  end;
  R.CE := ENearest(I.C, I.Series);
  if not (R.CE > 0) then
  begin
    R.Msg := 'C er uden for E-seriens område.';
    Exit(R);
  end;
  if I.Mode = rcDebounce then
  begin
    if (I.TBounce <= 0) or (I.VTNMin <= 0) or (I.VTNMax < I.VTNMin) or (I.VTPMin <= 0) or
      (I.VTPMax < I.VTPMin) or (I.VTPMax >= I.VDD) or (I.VTNMax >= I.VDD) or
      (I.VTPMin <= I.VTNMin) or (I.VTPMin < 1e-6 * I.VDD) or (I.VTNMax > 0.999999 * I.VDD) then
    begin
      R.Msg := 'Kræver t_prel > 0, 0 < V_T-,min ≤ V_T-,max < V_DD, V_T+,min ≤ V_T+,max < V_DD ' +
        'og V_T+,min > V_T-,min.';
      Exit(R);
    end;
    { tryk: afladning gennem R2 fra V_DD til V_T-,max skal tage ≥ t_prel }
    R.R2Ideal := I.TBounce / (R.CE * Ln(I.VDD / I.VTNMax));
    R.R2 := ENextUp(R.R2Ideal * (1 - 1e-9), I.Series);
    { slip: opladning gennem R1 + R2 fra 0 til V_T+,min skal tage ≥ t_prel }
    R.R1Ideal := I.TBounce / (R.CE * Ln(I.VDD / (I.VDD - I.VTPMin))) - R.R2;
    if R.R1Ideal < R.R2 * 0.1 then R.R1Ideal := R.R2 * 0.1;
    R.R1 := ENextUp(R.R1Ideal * (1 - 1e-9), I.Series);
    R.TPressMin := R.R2 * R.CE * Ln(I.VDD / I.VTNMax);
    R.TPressMax := R.R2 * R.CE * Ln(I.VDD / I.VTNMin);
    R.TReleaseMin := (R.R1 + R.R2) * R.CE * Ln(I.VDD / (I.VDD - I.VTPMin));
    R.TReleaseMax := (R.R1 + R.R2) * R.CE * Ln(I.VDD / (I.VDD - I.VTPMax));
    R.IPress := I.VDD / R.R1;
    R.RIdeal := NaN; R.R := NaN; R.REff := NaN; R.TResetAct := NaN;
    { simulering med prelmønster og typiske tærskler }
    VTPtyp := (I.VTPMin + I.VTPMax) / 2;
    VTNtyp := (I.VTNMin + I.VTNMax) / 2;
    THold := Max(3 * I.TBounce, 1.5 * R.TPressMax + I.TBounce);
    TEnd := THold + Max(3 * I.TBounce, 1.5 * R.TReleaseMax + I.TBounce);
    BuildBounce(I.TBounce, THold, ST, SC, Cnt);
    R.THold := THold;
    SetLength(R.BounceT, Cnt);
    SetLength(R.BounceClosed, Cnt);
    for k := 0 to Cnt - 1 do
    begin
      R.BounceT[k] := ST[k];
      R.BounceClosed[k] := SC[k];
    end;
    N := 2000;
    SetLength(R.T, N + 1);
    SetLength(R.VIn, N + 1);
    SetLength(R.VC, N + 1);
    SetLength(R.VOut, N + 1);
    dt := TEnd / N;
    Vc := I.VDD;
    OutHigh := False;             { Schmitt-inverter: indgang høj → udgang lav }
    PrevOut := OutHigh;
    R.OutEdges := 0;
    Seg := -1;
    for k := 0 to N do
    begin
      t := k * dt;
      while (Seg + 1 < Cnt) and (ST[Seg + 1] <= t) do Inc(Seg);
      if Seg < 0 then Closed := False else Closed := SC[Seg];
      if k > 0 then
      begin
        if Closed then
        begin
          Tau := R.R2 * R.CE;
          Vinf := 0;
        end
        else
        begin
          Tau := (R.R1 + R.R2) * R.CE;
          Vinf := I.VDD;
        end;
        Vc := Vinf + (Vc - Vinf) * SafeExp(-dt / Tau);
      end;
      if Closed then V := 0 else V := I.VDD - (I.VDD - Vc) * R.R1 / (R.R1 + R.R2);
      if (not OutHigh) and (Vc < VTNtyp) then OutHigh := True
      else if OutHigh and (Vc > VTPtyp) then OutHigh := False;
      if OutHigh <> PrevOut then Inc(R.OutEdges);
      PrevOut := OutHigh;
      R.T[k] := t;
      R.VIn[k] := V;
      R.VC[k] := Vc;
      if OutHigh then R.VOut[k] := I.VDD else R.VOut[k] := 0;
    end;
  end
  else
  begin
    if (I.TReset <= 0) or (I.VThReset <= 0) or (I.VThReset >= I.VDD) or (I.RPuInt < 0) then
    begin
      R.Msg := 'Kræver t_reset > 0, 0 < V_th < V_DD og R_pu,int ≥ 0.';
      Exit(R);
    end;
    if (I.VThReset < 1e-6 * I.VDD) or (I.VThReset > 0.999999 * I.VDD) then
    begin
      R.Msg := 'V_th skal ligge mellem 1 ppm og 99,9999 % af V_DD.';
      Exit(R);
    end;
    R.RIdeal := I.TReset / (R.CE * Ln(I.VDD / (I.VDD - I.VThReset)));
    { med intern pull-up parallelt: R_ext = R·R_int/(R_int - R) }
    if I.RPuInt > 0 then
    begin
      if I.RPuInt <= R.RIdeal then
      begin
        R.Msg := 'Den interne pull-up er alene for lille til den ønskede forsinkelse. ' +
          'Brug større C.';
        Exit(R);
      end;
      R.R := ENearest(R.RIdeal * I.RPuInt / (I.RPuInt - R.RIdeal), I.Series);
      R.REff := Par(R.R, I.RPuInt);
    end
    else
    begin
      R.R := ENearest(R.RIdeal, I.Series);
      R.REff := R.R;
    end;
    R.TResetAct := R.REff * R.CE * Ln(I.VDD / (I.VDD - I.VThReset));
    R.R1 := R.R; R.R2 := NaN; R.R1Ideal := R.RIdeal; R.R2Ideal := NaN;
    R.TPressMin := NaN; R.TPressMax := NaN; R.TReleaseMin := NaN; R.TReleaseMax := NaN;
    R.IPress := NaN;
    TEnd := 2.5 * R.TResetAct;
    N := 600;
    SetLength(R.T, N + 1);
    SetLength(R.VIn, N + 1);
    SetLength(R.VC, N + 1);
    SetLength(R.VOut, N + 1);
    dt := TEnd / N;
    for k := 0 to N do
    begin
      t := k * dt;
      Vc := I.VDD * (1 - SafeExp(-t / (R.REff * R.CE)));
      R.T[k] := t;
      R.VIn[k] := I.VDD;
      R.VC[k] := Vc;
      if Vc >= I.VThReset then R.VOut[k] := I.VDD else R.VOut[k] := 0;
    end;
    R.OutEdges := 1;
  end;
  R.OK := True;
  Result := R;
end;

{ ---------------------------------------------------------- worst-case: I²C }

procedure I2CWorstCase(const I: TI2CInput; const R: TI2CResult; const S: TWCSettings;
  out Vars: TWCVarArray; out WRise, WLow: TWCResult);

  { X = (V_DD, R_p, C_b) }
  function FRise(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := I2CRiseK * X[1] * X[2];
  end;

  function FLow(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := (X[0] - R.VOL) / X[1];
  end;

begin
  Vars := nil;
  WRise := Default(TWCResult);
  WLow := Default(TWCResult);
  if not (R.OK and (R.Rp > 0)) then Exit;
  WCAdd(Vars, WCSupply('V_DD', I.VDD, S));
  WCAdd(Vars, WCRes('R_p', R.Rp, S));
  WCAdd(Vars, WCCap('C_b', I.CBus, S));
  WRise := WCAnalyze(Vars, S, @FRise);
  WLow := WCAnalyze(Vars, S, @FLow);
end;

{ ======================================================================== }
{                       Fælles worst-case (Etape 15)                        }
{ ======================================================================== }

function BusFailSafeWorstCase(const I: TBusInput; const R: TBusResult; const S: TWCSettings;
  out Vars: TWCVarArray): TWCResult;
var
  RRx: Double;

  { X = (V_CC, R_b op, R_b ned, R_T1, R_T2) }
  function F(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    Result := BusVAB(X[0], X[1] + X[2], X[3], X[4], RRx);
  end;

begin
  Vars := nil;
  Result := Default(TWCResult);
  if (I.Kind <> bkRS485) or not R.OK or not (R.ULTotal > 0) then Exit;
  RRx := 24e3 / R.ULTotal;
  WCAdd(Vars, WCSupply('V_CC', I.VCC, S));
  WCAdd(Vars, WCRes('R1011', R.Rb, S));
  WCAdd(Vars, WCRes('R1012', R.Rb, S));
  WCAdd(Vars, WCRes('R1013', R.RT1, S));
  WCAdd(Vars, WCRes('R1014', I.Z0, S));
  Result := WCAnalyze(Vars, S, @F);
end;

procedure RCWorstCase(const I: TRCInput; const R: TRCResult; const S: TWCSettings;
  out Vars: TWCVarArray; out WPress, WRelease, WReset: TWCResult);

  { debounce: X = (R1, R2, C, V_DD); korteste tider (V_T- = max, V_T+ = min) }
  function FPress(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    if not (X[3] > I.VTNMax) then Exit(NaN);
    Result := X[1] * X[2] * Ln(X[3] / I.VTNMax);
  end;

  function FRel(const X: TDoubleDynArray; TempC: Double): Double;
  begin
    if not (X[3] > I.VTPMin) then Exit(NaN);
    Result := (X[0] + X[1]) * X[2] * Ln(X[3] / (X[3] - I.VTPMin));
  end;

  { reset: X = (R, C, V_DD, V_th) }
  function FReset(const X: TDoubleDynArray; TempC: Double): Double;
  var
    RE: Double;
  begin
    if not ((X[3] > 0) and (X[3] < X[2])) then Exit(NaN);
    if I.RPuInt > 0 then RE := Par(X[0], I.RPuInt) else RE := X[0];
    Result := RE * X[1] * Ln(X[2] / (X[2] - X[3]));
  end;

begin
  Vars := nil;
  WPress := Default(TWCResult);
  WRelease := Default(TWCResult);
  WReset := Default(TWCResult);
  if not R.OK then Exit;
  if I.Mode = rcDebounce then
  begin
    WCAdd(Vars, WCRes('R1031', R.R1, S));
    WCAdd(Vars, WCRes('R1032', R.R2, S));
    WCAdd(Vars, WCCap('C', R.CE, S));
    WCAdd(Vars, WCSupply('V_DD', I.VDD, S));
    WPress := WCAnalyze(Vars, S, @FPress);
    WRelease := WCAnalyze(Vars, S, @FRel);
  end
  else
  begin
    WCAdd(Vars, WCRes('R1033', R.R, S));
    WCAdd(Vars, WCCap('C', R.CE, S));
    WCAdd(Vars, WCSupply('V_DD', I.VDD, S));
    WCAdd(Vars, WCRef('V_th', I.VThReset, S));
    WReset := WCAnalyze(Vars, S, @FReset);
  end;
end;

end.
