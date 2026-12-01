{ ============================================================================
  EE-Suite Pro  -  uEngine_Mod5_HV.pas
  Modul 5 motor: højspænding og isolation.

  Regelmotor for luftafstand (clearance) og krybestrækning (creepage)
  -------------------------------------------------------------------
  * IEC 62368-1 og IEC 61010-1 bygger begge på isolationskoordinering efter
    IEC 60664-1:
      - Mærkeimpulsspænding fra nominel net-spænding (fase-nul) og OVC I-IV
        (IEC 60664-1 tabel F.1).
      - Påkrævet stødholdespænding U_w = max(transient, U_peak arbejds).
        Funktionel isolation: kun U_peak.
      - Luftafstand: tabel F.2, tilfælde A (inhomogent felt), PD 1-3.
        Ingen interpolation (næste række op = konservativt).
      - Forstærket isolation: impulsspænding ét trin højere i den foretrukne
        række 330/500/800/1500/2500/4000/6000/8000/12000 V; ellers 160 %
        (IEC 60664-1 5.1.6).
      - Krybestrækning: tabel F.4 (PD, materialegruppe ud fra CTI, evt.
        printplade-kolonner for PD1/PD2), lineær interpolation tilladt.
        Forstærket = 2 x basis.  Krybestrækning >= tilhørende luftafstand.
      - Højdekorrektion af luftafstand: tabel A.2 (1.00 @ 2000 m ...
        1.48 @ 5000 m), lineær interpolation.
  * IEC 60601-1 (ed. 3.1):
      - MOPP: tabel 12 (afstande fastlagt for PD2 / materialegruppe IIIb),
        højdefaktor tabel 8, MOPP-kolonne (trinvis).
      - MOOP: luftafstand tabel 13 (net-dele) + tabel 14 (tillæg når
        arbejdsspændingens top overstiger net-toppen) eller tabel 15
        (sekundære kredse); krybestrækning tabel 16 (= IEC 60664-1 F.4-
        værdier), 2 MOOP = 2 x.  Højdefaktor tabel 8, MOOP-kolonne.
  * IPC-2221B tabel 6-1 (B1-B4, A5-A7): funktionel lederafstand; over 500 V
    ekstrapoleres med kolonnens mm/V-hældning fra 301-500 V-værdien.
    B2/A6 gælder kun op til 3050 m - derover bruges B3.

  Slids/fræsning
  --------------
  * Rille med bredde w >= X (PD1 0.25 / PD2 1.0 / PD3 1.5 mm) tæller med sin
    kontur; smallere rille anses som kortsluttet (IEC 60664-1 6.2).
  * Ikke-gennemgående rille (dybde h):  creepage = d + 2h.
  * Gennemfræset slids under to parallelle ledere med overlap L_c: vejen går
    rundt om slidsens ende, forlænget e ud over lederenderne:
        s = 2 sqrt(e^2 + ((d - w)/2)^2) + w
    =>  e = sqrt(((C_req - w)/2)^2 - ((d - w)/2)^2),  slidslængde = L_c + 2e
  * Luftafstanden ændres ikke af en slids (ret linje gennem luft = d).

  Paschens lov
  ------------
      V_b = B p d / ( ln(A p d) - ln( ln(1 + 1/gamma) ) )      [p i Torr, d i cm]
      (pd)_min = e ln(1 + 1/gamma) / A,   V_min = B (pd)_min
  Barometrisk tryk:  p = 101.325 (1 - 2.25577e-5 h)^5.25588 kPa  (h < 11 km;
  derover ICAO-standardatmosfærens lag op til 32 km)
  ============================================================================ }
unit uEngine_Mod5_HV;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Math, Types;

type
  TIsoStandard = (isIEC62368, isIEC60601, isIEC61010, isIPC2221B);
  TInsGrade = (igFunctional, igBasic, igSupplementary, igReinforced);
  TMatGroup = (mgI, mgII, mgIIIa, mgIIIb);
  TMedKind = (mkMOOP, mkMOPP);
  TIPCClass = (ipcB1, ipcB2, ipcB3, ipcB4, ipcA5, ipcA6, ipcA7);

  TIsoInput = record
    Std: TIsoStandard;
    Grade: TInsGrade;
    VRms: Double;          { arbejdsspænding, effektivværdi }
    VPeak: Double;         { arbejdsspænding, top / DC }
    VMains: Double;        { nominel net-spænding fase-nul (rms) }
    MainsConnected: Boolean; { kredsen er direkte net-forbundet }
    VTransient: Double;    { >0: brugerangivet transient (overstyrer F.1) }
    OVC: Integer;          { 1..4 }
    PD: Integer;           { 1..3 }
    CTI: Double;           { V }
    AltitudeM: Double;
    OnPCB: Boolean;        { printplade-kolonner i F.4 (PD1/PD2) }
    MedKind: TMedKind;
    IPCClass: TIPCClass;
  end;

  TIsoResult = record
    OK: Boolean;
    Msg: string;
    MatGroup: TMatGroup;
    VWithstand: Double;    { påkrævet stødholdespænding (V peak) }
    VImpulseUsed: Double;  { spænding brugt til luftafstandsopslag }
    ClearanceBase: Double; { mm @ <= 2000 m }
    AltFactor: Double;
    Clearance: Double;     { mm, inkl. højde }
    CreepageTable: Double; { mm, ren tabelværdi }
    Creepage: Double;      { mm, >= luftafstand }
    Basis: string;         { forklaring, flere linjer }
    Warnings: string;
  end;

  TSlotInput = record
    Gap: Double;           { mm, overfladeafstand kant-kant }
    CreepReq: Double;      { mm }
    ClearReq: Double;      { mm }
    PD: Integer;
    BoardT: Double;        { mm }
    Overlap: Double;       { mm, lederparallel længde }
    SlotW: Double;         { mm }
  end;

  TSlotResult = record
    OK: Boolean;
    Msg: string;
    X: Double;             { mindste rillebredde, mm }
    NeedSlot: Boolean;
    SlotCounts: Boolean;   { w >= X }
    ClearOK: Boolean;
    GrooveDepth: Double;   { mm (NaN hvis ikke mulig) }
    GrooveFits: Boolean;
    Extension: Double;     { mm ud over lederende pr. side }
    SlotLength: Double;    { mm, samlet gennemfræset slids }
    CreepWithSlot: Double; { mm, opnået med gennemfræset slids af SlotLength }
  end;

  TPaschenGas = (pgAir, pgN2, pgH2, pgHe, pgAr, pgCO2, pgSF6, pgCustom);

  TPaschenInput = record
    Gas: TPaschenGas;
    A, B: Double;          { 1/(cm Torr), V/(cm Torr) - kun Custom }
    Gamma: Double;
    PressKPa: Double;
    GapM: Double;
  end;

  TPaschenResult = record
    OK: Boolean;
    Msg: string;
    A, B: Double;
    PdTorrCm: Double;
    Vb: Double;            { V }
    Eb: Double;            { V/m, gennemsnit }
    PdMin, VMin: Double;
    OnLeftBranch: Boolean;
    PD, V: TDoubleDynArray;  { kurve, Torr cm og V }
  end;

const
  GradeNames: array[TInsGrade] of string =
    ('Funktionel', 'Basis', 'Supplerende', 'Forstærket');
  MatGroupNames: array[TMatGroup] of string = ('I', 'II', 'IIIa', 'IIIb');
  IPCClassNames: array[TIPCClass] of string =
    ('B1 indre lag', 'B2 ydre, ubelagt, <= 3050 m', 'B3 ydre, ubelagt, > 3050 m',
     'B4 ydre, permanent polymerbelægning', 'A5 ydre, konform coating, samlet',
     'A6 komponentben, ubelagt, <= 3050 m', 'A7 komponentben, konform coating');
  PaschenGasNames: array[TPaschenGas] of string =
    ('Luft', 'N2', 'H2', 'He', 'Ar', 'CO2', 'SF6', 'Brugerdefineret');

function MatGroupFromCTI(CTI: Double): TMatGroup;
function RatedImpulseF1(VMains: Double; OVC: Integer; out V: Double): Boolean;
function ClearanceF2(VImp: Double; PD: Integer; out Cl: Double): Boolean;
function ReinforcedImpulse(VBasic: Double): Double;
function CreepageF4(VRms: Double; PD: Integer; MG: TMatGroup; PCB: Boolean;
  out Cr: Double; out Note: string): Boolean;
function AltitudeFactorA2(H: Double): Double;
function AltitudeFactor60601(H: Double; Kind: TMedKind): Double;
function IPCSpacing(V: Double; C: TIPCClass): Double;
function PressureAtAltitude(H: Double): Double;   { kPa }

function DefaultIso: TIsoInput;
function AnalyzeIsolation(const I: TIsoInput): TIsoResult;
function DefaultSlot: TSlotInput;
function AnalyzeSlot(const I: TSlotInput): TSlotResult;

procedure PaschenConstants(G: TPaschenGas; out A, B: Double);
function PaschenV(A, B, Gamma, PdTorrCm: Double): Double;
function PaschenBreakdown(Gas: TPaschenGas; PressKPa, GapM, Gamma: Double): Double;
function DefaultPaschen: TPaschenInput;
function AnalyzePaschen(const I: TPaschenInput): TPaschenResult;
function PaschenGapFor(V, A, B, Gamma, PressKPa: Double): Double;  { m }

implementation

const
  KPa2Torr = 7.500617;

{ ---------------- IEC 60664-1 tabel F.1 ---------------- }
const
  F1Mains: array[0..5] of Double = (50, 100, 150, 300, 600, 1000);
  F1Imp: array[0..5, 1..4] of Double = (
    (330, 500, 800, 1500),
    (500, 800, 1500, 2500),
    (800, 1500, 2500, 4000),
    (1500, 2500, 4000, 6000),
    (2500, 4000, 6000, 8000),
    (4000, 6000, 8000, 12000));

{ ---------------- IEC 60664-1 tabel F.2, tilfælde A ---------------- }
const
  F2N = 26;
  F2kV: array[0..F2N - 1] of Double = (0.33, 0.40, 0.50, 0.60, 0.80, 1.0, 1.2,
    1.5, 2.0, 2.5, 3.0, 4.0, 5.0, 6.0, 8.0, 10, 12, 15, 20, 25, 30, 40, 50, 60,
    80, 100);
  F2PD1: array[0..F2N - 1] of Double = (0.01, 0.02, 0.04, 0.06, 0.1, 0.15, 0.25,
    0.5, 1.0, 1.5, 2.0, 3.0, 4.0, 5.5, 8.0, 11, 14, 18, 25, 33, 40, 60, 75, 90,
    130, 170);
  F2MinPD: array[1..3] of Double = (0.0, 0.2, 0.8);

{ ---------------- IEC 60664-1 tabel F.4 ---------------- }
const
  F4N = 31;
  F4V: array[0..F4N - 1] of Double = (10, 12.5, 16, 20, 25, 32, 40, 50, 63, 80,
    100, 125, 160, 200, 250, 320, 400, 500, 630, 800, 1000, 1250, 1600, 2000,
    2500, 3200, 4000, 5000, 6300, 8000, 10000);
  { printplade PD1 / PD2 (op til 1000 V) }
  F4PcbPD1: array[0..20] of Double = (0.025, 0.025, 0.025, 0.025, 0.025, 0.025,
    0.025, 0.025, 0.04, 0.063, 0.1, 0.16, 0.25, 0.4, 0.56, 0.75, 1.0, 1.3, 1.8,
    2.4, 3.2);
  F4PcbPD2: array[0..20] of Double = (0.04, 0.04, 0.04, 0.04, 0.04, 0.04, 0.04,
    0.04, 0.063, 0.1, 0.16, 0.25, 0.4, 0.63, 1.0, 1.6, 2.0, 2.5, 3.2, 4.0, 5.0);
  F4PD1: array[0..F4N - 1] of Double = (0.08, 0.09, 0.1, 0.11, 0.125, 0.14, 0.16,
    0.18, 0.2, 0.22, 0.25, 0.28, 0.32, 0.42, 0.56, 0.75, 1.0, 1.3, 1.8, 2.4, 3.2,
    4.2, 5.6, 7.5, 10, 12.5, 16, 20, 25, 32, 40);
  F4PD2: array[0..F4N - 1, 0..2] of Double = (
    (0.4, 0.4, 0.4), (0.42, 0.42, 0.42), (0.45, 0.45, 0.45), (0.48, 0.48, 0.48),
    (0.5, 0.5, 0.5), (0.53, 0.53, 0.53), (0.56, 0.8, 1.1), (0.6, 0.85, 1.2),
    (0.63, 0.9, 1.25), (0.67, 0.95, 1.3), (0.71, 1.0, 1.4), (0.75, 1.05, 1.5),
    (0.8, 1.1, 1.6), (1.0, 1.4, 2.0), (1.25, 1.8, 2.5), (1.6, 2.2, 3.2),
    (2.0, 2.8, 4.0), (2.5, 3.6, 5.0), (3.2, 4.5, 6.3), (4.0, 5.6, 8.0),
    (5.0, 7.1, 10), (6.3, 9.0, 12.5), (8.0, 11, 16), (10, 14, 20),
    (12.5, 18, 25), (16, 22, 32), (20, 28, 40), (25, 36, 50), (32, 45, 63),
    (40, 56, 80), (50, 71, 100));
  F4PD3: array[0..F4N - 1, 0..2] of Double = (
    (1.0, 1.0, 1.0), (1.05, 1.05, 1.05), (1.1, 1.1, 1.1), (1.2, 1.2, 1.2),
    (1.25, 1.25, 1.25), (1.3, 1.3, 1.3), (1.4, 1.6, 1.8), (1.5, 1.7, 1.9),
    (1.6, 1.8, 2.0), (1.7, 1.9, 2.1), (1.8, 2.0, 2.2), (1.9, 2.1, 2.4),
    (2.0, 2.2, 2.5), (2.5, 2.8, 3.2), (3.2, 3.6, 4.0), (4.0, 4.5, 5.0),
    (5.0, 5.6, 6.3), (6.3, 7.1, 8.0), (8.0, 9.0, 10), (10, 11, 12.5),
    (12.5, 14, 16), (16, 18, 20), (20, 22, 25), (25, 28, 32), (32, 36, 40),
    (40, 45, 50), (50, 56, 63), (63, 71, 80), (80, 90, 100), (100, 110, 125),
    (125, 140, 160));

{ ---------------- IEC 60664-1 tabel A.2 ---------------- }
const
  A2H: array[0..10] of Double = (2000, 3000, 4000, 5000, 6000, 7000, 8000, 9000,
    10000, 15000, 20000);
  A2K: array[0..10] of Double = (1.00, 1.14, 1.29, 1.48, 1.70, 1.95, 2.25, 2.62,
    3.02, 6.67, 14.5);

{ ---------------- IEC 60601-1 tabel 12 (MOPP) ---------------- }
const
  T12N = 20;
  T12Vdc: array[0..T12N - 1] of Double = (17, 43, 85, 177, 354, 566, 707, 934,
    1061, 1414, 1768, 2263, 2828, 3535, 4525, 5656, 7070, 8909, 11312, 14140);
  T12Vrms: array[0..T12N - 1] of Double = (12, 30, 60, 125, 250, 400, 500, 660,
    750, 1000, 1250, 1600, 2000, 2500, 3200, 4000, 5000, 6300, 8000, 10000);
  T12Cr1: array[0..T12N - 1] of Double = (1.7, 2.0, 2.3, 3.0, 4.0, 6.0, 8.0,
    10.5, 12.0, 16.0, 20.0, 25.0, 32.0, 40.0, 50.0, 63.0, 80.0, 100.0, 125.0, 160.0);
  T12Cl1: array[0..T12N - 1] of Double = (0.8, 1.0, 1.2, 1.6, 2.5, 3.5, 4.5,
    6.0, 6.5, 9.0, 11.4, 14.3, 18.3, 22.9, 28.6, 36.0, 45.7, 57.1, 71.4, 91.4);
  T12Cr2: array[0..T12N - 1] of Double = (3.4, 4.0, 4.6, 6.0, 8.0, 12.0, 16.0,
    21.0, 24.0, 32.0, 40.0, 50.0, 64.0, 80.0, 100.0, 126.0, 160.0, 200.0, 250.0, 320.0);
  T12Cl2: array[0..T12N - 1] of Double = (1.6, 2.0, 2.4, 3.2, 5.0, 7.0, 9.0,
    12.0, 13.0, 18.0, 22.8, 28.6, 36.6, 45.8, 57.2, 72.0, 91.4, 114.2, 142.8, 182.8);

{ ---------------- IEC 60601-1 tabel 13 (MOOP, net-dele) ----------------
  kolonner: 0 = net <= 150 V, PD1/PD2;  1 = net <= 150 V, PD3;
            2 = 150 < net <= 300 V;     3 = 300 < net <= 600 V }
const
  T13N = 9;
  T13Vpk: array[0..T13N - 1] of Double = (210, 420, 840, 1400, 2800, 7000, 9800,
    14000, 28000);
  T13B: array[0..T13N - 1, 0..3] of Double = (
    (1.0, 1.3, 2.0, 3.2), (2.0, 2.0, 2.0, 3.2), (3.2, 3.2, 3.2, 3.2),
    (4.2, 4.2, 4.2, 4.2), (8.4, 8.4, 8.4, 8.4), (17.5, 17.5, 17.5, 17.5),
    (25, 25, 25, 25), (37, 37, 37, 37), (80, 80, 80, 80));
  T13R: array[0..T13N - 1, 0..3] of Double = (
    (2.0, 2.6, 4.0, 6.4), (4.0, 4.0, 4.0, 6.4), (6.4, 6.4, 6.4, 6.4),
    (6.4, 6.4, 6.4, 6.4), (8.4, 8.4, 8.4, 8.4), (17.5, 17.5, 17.5, 17.5),
    (25, 25, 25, 25), (37, 37, 37, 37), (80, 80, 80, 80));

{ ---------------- IEC 60601-1 tabel 14 (tillæg) ----------------
  kolonne 0: net <= 150 V, PD1/PD2;  kolonne 1: net <= 150 V PD3 og 150-300 V }
const
  T14N = 9;
  T14Vpk: array[0..T14N - 1, 0..1] of Double = (
    (210, 420), (298, 493), (386, 567), (474, 640), (562, 713), (650, 787),
    (738, 860), (826, 933), (914, 1006));
  T14Add: array[0..T14N - 1] of Double = (0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8);

{ ---------------- IEC 60601-1 tabel 15 (MOOP, sekundære kredse) ----------
  kolonne 0: transient fra net <= 150 V;  kolonne 1: net <= 300 V }
const
  T15N = 14;
  T15Vpk: array[0..T15N - 1] of Double = (71, 140, 210, 280, 420, 700, 840, 1400,
    2800, 7000, 9800, 14000, 28000, 42000);
  T15B: array[0..T15N - 1, 0..1] of Double = (
    (0.7, 1.0), (0.7, 1.0), (0.9, 1.0), (1.4, 1.4), (1.9, 1.9), (2.5, 2.5),
    (3.2, 3.2), (4.2, 4.2), (8.4, 8.4), (17.5, 17.5), (25, 25), (37, 37),
    (80, 80), (130, 130));
  T15R: array[0..T15N - 1, 0..1] of Double = (
    (1.4, 2.0), (1.4, 2.0), (1.8, 2.0), (2.8, 2.8), (3.8, 3.8), (5.0, 5.0),
    (5.0, 5.0), (5.0, 5.0), (8.4, 8.4), (17.5, 17.5), (25, 25), (37, 37),
    (80, 80), (130, 130));

{ ---------------- IPC-2221B tabel 6-1 ---------------- }
const
  IPCV: array[0..8] of Double = (15, 30, 50, 100, 150, 170, 250, 300, 500);
  IPCTab: array[TIPCClass, 0..8] of Double = (
    (0.05, 0.05, 0.10, 0.10, 0.20, 0.20, 0.20, 0.20, 0.25),
    (0.10, 0.10, 0.60, 0.60, 0.60, 1.25, 1.25, 1.25, 2.50),
    (0.10, 0.10, 0.60, 1.50, 3.20, 3.20, 6.40, 12.50, 12.50),
    (0.05, 0.05, 0.13, 0.13, 0.40, 0.40, 0.40, 0.40, 0.80),
    (0.13, 0.13, 0.13, 0.13, 0.40, 0.40, 0.40, 0.40, 0.80),
    (0.13, 0.25, 0.40, 0.50, 0.80, 0.80, 0.80, 0.80, 1.50),
    (0.13, 0.13, 0.13, 0.13, 0.40, 0.40, 0.40, 0.40, 0.80));
  IPCSlope: array[TIPCClass] of Double = (0.0025, 0.005, 0.025, 0.00305,
    0.00305, 0.00305, 0.00305);

const
  PrefImpulse: array[0..8] of Double = (330, 500, 800, 1500, 2500, 4000, 6000,
    8000, 12000);

function MatGroupFromCTI(CTI: Double): TMatGroup;
begin
  if CTI >= 600 then Result := mgI
  else if CTI >= 400 then Result := mgII
  else if CTI >= 175 then Result := mgIIIa
  else Result := mgIIIb;
end;

function RatedImpulseF1(VMains: Double; OVC: Integer; out V: Double): Boolean;
var
  k: Integer;
begin
  V := NaN;
  Result := False;
  if (OVC < 1) or (OVC > 4) or not (VMains > 0) then Exit;
  for k := 0 to High(F1Mains) do
    if VMains <= F1Mains[k] * (1 + 1e-9) then
    begin
      V := F1Imp[k, OVC];
      Exit(True);
    end;
end;

function ClearanceF2(VImp: Double; PD: Integer; out Cl: Double): Boolean;
var
  k: Integer;
begin
  Cl := NaN;
  Result := False;
  if (PD < 1) or (PD > 3) or not (VImp > 0) then Exit;
  for k := 0 to F2N - 1 do
    if VImp <= F2kV[k] * 1000 * (1 + 1e-9) then
    begin
      Cl := Max(F2PD1[k], F2MinPD[PD]);
      Exit(True);
    end;
end;

function ReinforcedImpulse(VBasic: Double): Double;
var
  k: Integer;
begin
  for k := 0 to High(PrefImpulse) - 1 do
    if SameValue(VBasic, PrefImpulse[k], 1e-6 * PrefImpulse[k]) then
      Exit(PrefImpulse[k + 1]);
  Result := 1.6 * VBasic;
end;

function Interp(X, X0, X1, Y0, Y1: Double): Double; inline;
begin
  if X1 = X0 then Result := Y1
  else Result := Y0 + (Y1 - Y0) * (X - X0) / (X1 - X0);
end;

function CreepageF4(VRms: Double; PD: Integer; MG: TMatGroup; PCB: Boolean;
  out Cr: Double; out Note: string): Boolean;

  function ColVal(k: Integer): Double;
  var
    g: Integer;
  begin
    if MG = mgI then g := 0 else if MG = mgII then g := 1 else g := 2;
    if PCB and (PD <= 2) then
    begin
      if PD = 1 then Result := F4PcbPD1[k] else Result := F4PcbPD2[k];
    end
    else if PD = 1 then Result := F4PD1[k]
    else if PD = 2 then Result := F4PD2[k, g]
    else Result := F4PD3[k, g];
  end;

var
  k, MaxIdx: Integer;
  V: Double;
begin
  Cr := NaN;
  Note := '';
  Result := False;
  if (PD < 1) or (PD > 3) or not (VRms >= 0) then
  begin
    Note := 'Ugyldig PD eller spænding';
    Exit;
  end;
  if PCB and (PD = 2) and (MG = mgIIIb) then
  begin
    Note := 'Printplade-kolonnen PD2 gælder ikke materialegruppe IIIb - ' +
      'standardkolonnen bruges';
    PCB := False;
  end;
  if PCB and (PD <= 2) then MaxIdx := 20 else MaxIdx := F4N - 1;
  if (PD = 3) and (MG = mgIIIb) and (VRms > 630) then
  begin
    Note := 'Materialegruppe IIIb er ikke tilladt over 630 V ved PD3';
    Exit;
  end;
  if VRms > F4V[MaxIdx] * (1 + 1e-9) then
  begin
    if PCB and (PD <= 2) then
      Note := 'Printplade-kolonnen dækker kun op til 1000 V'
    else
      Note := 'Spændingen ligger over tabel F.4 (10 kV)';
    Exit;
  end;
  V := Max(VRms, F4V[0]);
  for k := 1 to MaxIdx do
    if V <= F4V[k] then
    begin
      Cr := Interp(V, F4V[k - 1], F4V[k], ColVal(k - 1), ColVal(k));
      Exit(True);
    end;
  Cr := ColVal(0);
  Result := True;
end;

function AltitudeFactorA2(H: Double): Double;
var
  k: Integer;
begin
  if not (H > A2H[0]) then Exit(1.0);
  for k := 1 to High(A2H) do
    if H <= A2H[k] then
      Exit(Interp(H, A2H[k - 1], A2H[k], A2K[k - 1], A2K[k]));
  Result := A2K[High(A2K)];
end;

function AltitudeFactor60601(H: Double; Kind: TMedKind): Double;
begin
  if H <= 2000 then Result := 1.0
  else if H <= 3000 then
  begin
    if Kind = mkMOPP then Result := 1.0 else Result := 1.14;
  end
  else if H <= 4000 then
  begin
    if Kind = mkMOPP then Result := 1.14 else Result := 1.29;
  end
  else if H <= 5000 then
  begin
    if Kind = mkMOPP then Result := 1.29 else Result := 1.48;
  end
  else
    Result := NaN;
end;

function IPCSpacing(V: Double; C: TIPCClass): Double;
var
  k: Integer;
begin
  V := Abs(V);
  for k := 0 to High(IPCV) do
    if V <= IPCV[k] then Exit(IPCTab[C, k]);
  Result := IPCTab[C, High(IPCV)] + (V - 500) * IPCSlope[C];
end;

function PressureAtAltitude(H: Double): Double;
var
  q: Double;
begin
  { ICAO-standardatmosfære: troposfære (< 11 km), isoterm lag (11-20 km),
    20-32 km med temperaturgradient +1 K/km. Over 32 km: 0 (uden for modellen). }
  if H < 11000 then
  begin
    q := 1 - 2.25577e-5 * Max(H, -500);
    Result := 101.325 * Power(q, 5.25588);
  end
  else if H <= 20000 then
    Result := 22.632 * Exp(-(H - 11000) / 6341.62)
  else if H <= 32000 then
    Result := 5.47489 * Power(216.65 / (216.65 + 0.001 * (H - 20000)), 34.1632)
  else
    Result := 0;
end;

function DefaultIso: TIsoInput;
begin
  Result.Std := isIEC62368;
  Result.Grade := igReinforced;
  Result.VRms := 250;
  Result.VPeak := 354;
  Result.VMains := 230;
  Result.MainsConnected := True;
  Result.VTransient := 0;
  Result.OVC := 2;
  Result.PD := 2;
  Result.CTI := 175;
  Result.AltitudeM := 2000;
  Result.OnPCB := True;
  Result.MedKind := mkMOPP;
  Result.IPCClass := ipcB2;
end;

procedure AddLine(var S: string; const L: string);
begin
  if S <> '' then S := S + LineEnding;
  S := S + L;
end;

function SIf(B: Boolean; const T, F: string): string;
begin
  if B then Result := T else Result := F;
end;

function F1(V: Double): string;
begin
  Result := FormatFloat('0.###', V);
end;

procedure Analyze60664Based(const I: TIsoInput; var R: TIsoResult);
var
  VTr, VImp, Cl, Cr: Double;
  Note, StdName: string;
begin
  if I.Std = isIEC62368 then StdName := 'IEC 62368-1' else StdName := 'IEC 61010-1';
  { transient }
  VTr := 0;
  if I.VTransient > 0 then
  begin
    VTr := I.VTransient;
    AddLine(R.Basis, 'Transient (angivet): ' + F1(VTr) + ' V');
  end
  else if I.MainsConnected then
  begin
    if not RatedImpulseF1(I.VMains, I.OVC, VTr) then
    begin
      R.Msg := 'Net-spændingen ligger uden for tabel F.1 (maks. 1000 V)';
      Exit;
    end;
    AddLine(R.Basis, Format('Mærkeimpuls (IEC 60664-1 F.1): %s V for %s V net, OVC %s',
      [F1(VTr), F1(I.VMains), SIf(I.OVC = 4, 'IV', StringOfChar('I', I.OVC))]));
  end
  else
    AddLine(R.Basis, 'Ikke net-forbundet og ingen transient angivet: kun U_peak');

  if I.Grade = igFunctional then
  begin
    R.VWithstand := I.VPeak;
    AddLine(R.Basis, 'Funktionel isolation: U_w = U_peak = ' + F1(I.VPeak) + ' V');
  end
  else
  begin
    R.VWithstand := Max(VTr, I.VPeak);
    AddLine(R.Basis, 'Påkrævet stødholdespænding U_w = max(transient, U_peak) = ' +
      F1(R.VWithstand) + ' V');
  end;
  if not (R.VWithstand > 0) then
  begin
    R.Msg := 'Stødholdespændingen er 0 V - angiv arbejdsspænding';
    Exit;
  end;

  VImp := R.VWithstand;
  if I.Grade = igReinforced then
  begin
    VImp := ReinforcedImpulse(R.VWithstand);
    AddLine(R.Basis, 'Forstærket: luftafstand dimensioneres for ' + F1(VImp) +
      ' V (ét trin op / 160 %, IEC 60664-1 5.1.6)');
  end;
  R.VImpulseUsed := VImp;
  if not ClearanceF2(VImp, I.PD, Cl) then
  begin
    R.Msg := 'Spændingen ligger over tabel F.2 (100 kV)';
    Exit;
  end;
  R.ClearanceBase := Cl;
  AddLine(R.Basis, Format('Luftafstand (F.2, tilfælde A, PD%d): %s mm', [I.PD, F1(Cl)]));
  R.AltFactor := AltitudeFactorA2(I.AltitudeM);
  R.Clearance := Cl * R.AltFactor;
  AddLine(R.Basis, Format('Højdefaktor (A.2) ved %s m: %s', [F1(I.AltitudeM),
    FormatFloat('0.000', R.AltFactor)]));

  if not CreepageF4(I.VRms, I.PD, R.MatGroup, I.OnPCB, Cr, Note) then
  begin
    R.Msg := Note;
    Exit;
  end;
  if Note <> '' then AddLine(R.Warnings, Note);
  AddLine(R.Basis, Format('Krybestrækning (F.4, PD%d, gruppe %s%s) ved %s V rms: %s mm',
    [I.PD, MatGroupNames[R.MatGroup],
     SIf(I.OnPCB and (I.PD <= 2) and (Note = ''), ', printplade', ''),
     F1(I.VRms), FormatFloat('0.###', Cr)]));
  if I.Grade = igReinforced then
  begin
    Cr := 2 * Cr;
    AddLine(R.Basis, 'Forstærket: krybestrækning = 2 x basis = ' + FormatFloat('0.###', Cr) + ' mm');
  end;
  R.CreepageTable := Cr;
  R.Creepage := Max(Cr, R.Clearance);
  if R.Creepage > Cr then
    AddLine(R.Basis, 'Krybestrækning hævet til luftafstanden (creepage >= clearance)');
  AddLine(R.Basis, 'Regelgrundlag: ' + StdName + ' via IEC 60664-1');
  R.OK := True;
end;

procedure Analyze60601(const I: TIsoInput; var R: TIsoResult);
var
  k, Col, Col14: Integer;
  Two: Boolean;
  Cl, Cr, Add, VMainsPk: Double;
  Note: string;
begin
  if I.Grade = igFunctional then
  begin
    R.Msg := 'IEC 60601-1 definerer ikke MOOP/MOPP for funktionel isolation';
    Exit;
  end;
  Two := I.Grade = igReinforced;
  if I.AltitudeM > 5000 then
  begin
    R.Msg := 'IEC 60601-1 tabel 8 dækker kun op til 5000 m';
    Exit;
  end;
  R.AltFactor := AltitudeFactor60601(I.AltitudeM, I.MedKind);
  if I.MedKind = mkMOPP then
  begin
    k := 0;
    while (k < T12N) and ((I.VRms > T12Vrms[k] * (1 + 1e-9)) or
      (I.VPeak > T12Vdc[k] * (1 + 1e-9))) do Inc(k);
    if k >= T12N then
    begin
      R.Msg := 'Spændingen ligger over tabel 12 (10 kV rms / 14.14 kV DC)';
      Exit;
    end;
    if Two then
    begin
      Cl := T12Cl2[k];
      Cr := T12Cr2[k];
    end
    else
    begin
      Cl := T12Cl1[k];
      Cr := T12Cr1[k];
    end;
    R.ClearanceBase := Cl;
    R.Clearance := Cl * R.AltFactor;
    R.CreepageTable := Cr;
    R.Creepage := Max(Cr, R.Clearance);
    AddLine(R.Basis, Format('IEC 60601-1 tabel 12, række <= %s V DC / %s V rms: %d MOPP',
      [F1(T12Vdc[k]), F1(T12Vrms[k]), IfThen(Two, 2, 1)]));
    AddLine(R.Basis, Format('Luftafstand %s mm, krybestrækning %s mm (PD2, gruppe IIIb forudsat)',
      [F1(Cl), F1(Cr)]));
    AddLine(R.Basis, Format('Højdefaktor (tabel 8, MOPP) ved %s m: %s',
      [F1(I.AltitudeM), FormatFloat('0.00', R.AltFactor)]));
    if I.PD = 3 then
      AddLine(R.Warnings, 'Tabel 12 forudsætter PD2 - PD3 kræver indkapsling eller særskilt vurdering');
    if Two then
      AddLine(R.Basis, '2 MOPP svarer til dobbelt/forstærket isolation over for patient');
    R.VWithstand := I.VPeak;
    R.VImpulseUsed := I.VPeak;
    R.OK := True;
    Exit;
  end;

  { MOOP }
  if I.MainsConnected then
  begin
    if I.VMains <= 150 then
    begin
      if I.PD <= 2 then Col := 0 else Col := 1;
    end
    else if I.VMains <= 300 then Col := 2
    else if I.VMains <= 600 then Col := 3
    else
    begin
      R.Msg := 'Tabel 13 dækker net-spænding op til 600 V';
      Exit;
    end;
    k := 0;
    while (k < T13N) and (I.VPeak > T13Vpk[k] * (1 + 1e-9)) do Inc(k);
    if k >= T13N then
    begin
      R.Msg := 'Spændingen ligger over tabel 13 (28 kV peak)';
      Exit;
    end;
    if Two then Cl := T13R[k, Col] else Cl := T13B[k, Col];
    AddLine(R.Basis, Format('IEC 60601-1 tabel 13 (net-del), række <= %s V peak: %s mm',
      [F1(T13Vpk[k]), F1(Cl)]));
    { tabel 14 tillæg }
    VMainsPk := I.VMains * Sqrt(2);
    if (Col <= 2) and (I.VPeak > VMainsPk) then
    begin
      if Col = 0 then Col14 := 0 else Col14 := 1;
      Add := NaN;
      for k := 0 to T14N - 1 do
        if I.VPeak <= T14Vpk[k, Col14] * (1 + 1e-9) then
        begin
          Add := T14Add[k];
          Break;
        end;
      if IsNan(Add) then
        AddLine(R.Basis, 'Tabel 14: arbejdsspændingen ligger over tabellen - tabel 13-rækken bruges alene')
      else
      begin
        if Two then Add := 2 * Add;
        { tillæg lægges til værdien for net-toppen }
        k := 0;
        while (k < T13N - 1) and (VMainsPk > T13Vpk[k]) do Inc(k);
        if Two then Add := Add + T13R[k, Col] else Add := Add + T13B[k, Col];
        AddLine(R.Basis, Format('Tabel 14 (U_peak > net-top): net-værdi + tillæg = %s mm',
          [F1(Add)]));
        Cl := Max(Cl, Add);
      end;
    end;
  end
  else
  begin
    if I.VMains <= 150 then Col := 0 else if I.VMains <= 300 then Col := 1
    else
    begin
      R.Msg := 'Tabel 15 dækker sekundære kredse fra net op til 300 V';
      Exit;
    end;
    k := 0;
    while (k < T15N) and (I.VPeak > T15Vpk[k] * (1 + 1e-9)) do Inc(k);
    if k >= T15N then
    begin
      R.Msg := 'Spændingen ligger over tabel 15 (42 kV peak)';
      Exit;
    end;
    if Two then Cl := T15R[k, Col] else Cl := T15B[k, Col];
    AddLine(R.Basis, Format('IEC 60601-1 tabel 15 (sekundær kreds), række <= %s V peak: %s mm',
      [F1(T15Vpk[k]), F1(Cl)]));
  end;
  R.ClearanceBase := Cl;
  R.Clearance := Cl * R.AltFactor;
  AddLine(R.Basis, Format('Højdefaktor (tabel 8, MOOP) ved %s m: %s',
    [F1(I.AltitudeM), FormatFloat('0.00', R.AltFactor)]));

  if not CreepageF4(I.VRms, I.PD, R.MatGroup, False, Cr, Note) then
  begin
    R.Msg := Note;
    Exit;
  end;
  if Note <> '' then AddLine(R.Warnings, Note);
  AddLine(R.Basis, Format('Krybestrækning (tabel 16 / IEC 60664-1 F.4, PD%d, gruppe %s): %s mm',
    [I.PD, MatGroupNames[R.MatGroup], FormatFloat('0.###', Cr)]));
  if Two then
  begin
    Cr := 2 * Cr;
    AddLine(R.Basis, '2 MOOP: krybestrækning = 2 x 1 MOOP = ' + FormatFloat('0.###', Cr) + ' mm');
  end;
  R.CreepageTable := Cr;
  R.Creepage := Max(Cr, R.Clearance);
  if R.Creepage > Cr then
    AddLine(R.Basis, 'Krybestrækning hævet til luftafstanden');
  R.VWithstand := I.VPeak;
  R.VImpulseUsed := I.VPeak;
  R.OK := True;
end;

procedure AnalyzeIPC(const I: TIsoInput; var R: TIsoResult);
var
  C: TIPCClass;
  V: Double;
begin
  C := I.IPCClass;
  if (I.AltitudeM > 3050) and (C in [ipcB2, ipcA6]) then
  begin
    AddLine(R.Warnings, IPCClassNames[C] + ' gælder kun op til 3050 m - B3 bruges');
    C := ipcB3;
  end;
  V := I.VPeak;
  R.ClearanceBase := IPCSpacing(V, C);
  R.AltFactor := 1.0;
  R.Clearance := R.ClearanceBase;
  R.CreepageTable := R.ClearanceBase;
  R.Creepage := R.ClearanceBase;
  R.VWithstand := V;
  R.VImpulseUsed := V;
  AddLine(R.Basis, Format('IPC-2221B tabel 6-1, %s, %s V (DC/AC top)',
    [IPCClassNames[C], F1(V)]));
  if V > 500 then
    AddLine(R.Basis, Format('Over 500 V: %s mm + (V - 500) x %s mm/V',
      [F1(IPCTab[C, 8]), FormatFloat('0.#####', IPCSlope[C])]));
  AddLine(R.Basis, 'Mindste lederafstand (funktionel). Sikkerhedsisolation kræver ' +
    'en produktstandard (IEC 62368-1/60601-1/61010-1)');
  if I.Grade <> igFunctional then
    AddLine(R.Warnings, 'IPC-2221B dækker ikke ' + LowerCase(GradeNames[I.Grade]) +
      ' isolation - værdien er kun funktionel');
  R.OK := True;
end;

function AnalyzeIsolation(const I: TIsoInput): TIsoResult;
begin
  Result.OK := False;
  Result.Msg := '';
  Result.Basis := '';
  Result.Warnings := '';
  Result.VWithstand := NaN;
  Result.VImpulseUsed := NaN;
  Result.ClearanceBase := NaN;
  Result.AltFactor := NaN;
  Result.Clearance := NaN;
  Result.CreepageTable := NaN;
  Result.Creepage := NaN;
  Result.MatGroup := MatGroupFromCTI(I.CTI);
  if not (I.VRms >= 0) or not (I.VPeak >= 0) or ((I.VRms = 0) and (I.VPeak = 0)) then
  begin
    Result.Msg := 'Angiv arbejdsspænding (rms og/eller top)';
    Exit;
  end;
  if I.VPeak + 1e-9 < I.VRms then
  begin
    Result.Msg := 'U_peak kan ikke være mindre end U_rms';
    Exit;
  end;
  if (I.AltitudeM < 0) or (I.AltitudeM > 5000) then
  begin
    Result.Msg := 'Højde skal ligge mellem 0 og 5000 m';
    Exit;
  end;
  if (I.PD < 1) or (I.PD > 3) or (I.OVC < 1) or (I.OVC > 4) then
  begin
    Result.Msg := 'Ugyldig forureningsgrad eller overspændingskategori';
    Exit;
  end;
  case I.Std of
    isIEC62368, isIEC61010: Analyze60664Based(I, Result);
    isIEC60601: Analyze60601(I, Result);
    isIPC2221B: AnalyzeIPC(I, Result);
  end;
end;

{ ---------------- slids ---------------- }

function DefaultSlot: TSlotInput;
begin
  Result.Gap := 4.0;
  Result.CreepReq := 8.0;
  Result.ClearReq := 4.0;
  Result.PD := 2;
  Result.BoardT := 1.6;
  Result.Overlap := 10.0;
  Result.SlotW := 1.0;
end;

function AnalyzeSlot(const I: TSlotInput): TSlotResult;
var
  a, b: Double;
begin
  Result.OK := False;
  Result.Msg := '';
  Result.GrooveDepth := NaN;
  Result.GrooveFits := False;
  Result.Extension := NaN;
  Result.SlotLength := NaN;
  Result.CreepWithSlot := NaN;
  Result.NeedSlot := False;
  Result.SlotCounts := False;
  case I.PD of
    1: Result.X := 0.25;
    2: Result.X := 1.0;
    3: Result.X := 1.5;
  else
    begin
      Result.X := NaN;
      Result.Msg := 'Ugyldig forureningsgrad';
      Exit;
    end;
  end;
  if not ((I.Gap > 0) and (I.CreepReq > 0) and (I.ClearReq >= 0) and
    (I.BoardT > 0) and (I.Overlap >= 0) and (I.SlotW > 0)) then
  begin
    Result.Msg := 'Alle mål skal være positive';
    Exit;
  end;
  Result.ClearOK := I.Gap >= I.ClearReq;
  Result.NeedSlot := I.Gap < I.CreepReq;
  if I.SlotW > I.Gap then
  begin
    Result.Msg := 'Slidsen er bredere end afstanden mellem lederne';
    Exit;
  end;
  Result.SlotCounts := I.SlotW >= Result.X;
  Result.OK := True;
  if not Result.NeedSlot then
  begin
    Result.GrooveDepth := 0;
    Result.GrooveFits := True;
    Result.Extension := 0;
    Result.SlotLength := 0;
    Result.CreepWithSlot := I.Gap;
    Exit;
  end;
  if not Result.SlotCounts then
  begin
    Result.Msg := Format('Slidsbredden er under X = %s mm og tæller ikke (kortsluttes af forurening)',
      [FormatFloat('0.##', Result.X)]);
    Exit;
  end;
  { ikke-gennemgående rille: d + 2h }
  Result.GrooveDepth := (I.CreepReq - I.Gap) / 2;
  Result.GrooveFits := Result.GrooveDepth < I.BoardT;
  { gennemfræset slids }
  a := (I.CreepReq - I.SlotW) / 2;
  b := (I.Gap - I.SlotW) / 2;
  if a <= b then Result.Extension := 0
  else Result.Extension := Sqrt(Sqr(a) - Sqr(b));
  Result.SlotLength := I.Overlap + 2 * Result.Extension;
  Result.CreepWithSlot := 2 * Sqrt(Sqr(Result.Extension) + Sqr(b)) + I.SlotW;
end;

{ ---------------- Paschen ---------------- }

procedure PaschenConstants(G: TPaschenGas; out A, B: Double);
begin
  case G of
    pgAir: begin A := 15; B := 365; end;
    pgN2: begin A := 12; B := 342; end;
    pgH2: begin A := 5; B := 130; end;
    pgHe: begin A := 3; B := 34; end;
    pgAr: begin A := 12; B := 180; end;
    pgCO2: begin A := 20; B := 466; end;
    pgSF6: begin A := 27.7; B := 2120; end;
  else
    begin A := NaN; B := NaN; end;
  end;
end;

function PaschenV(A, B, Gamma, PdTorrCm: Double): Double;
var
  Den: Double;
begin
  if not ((A > 0) and (B > 0) and (Gamma > 0) and (PdTorrCm > 0)) then Exit(NaN);
  Den := Ln(A * PdTorrCm) - Ln(Ln(1 + 1 / Gamma));
  if Den <= 0 then Result := Infinity
  else Result := B * PdTorrCm / Den;
end;

function PaschenBreakdown(Gas: TPaschenGas; PressKPa, GapM, Gamma: Double): Double;
var
  A, B: Double;
begin
  PaschenConstants(Gas, A, B);
  Result := PaschenV(A, B, Gamma, PressKPa * KPa2Torr * GapM * 100);
end;

function DefaultPaschen: TPaschenInput;
begin
  Result.Gas := pgAir;
  Result.A := 15;
  Result.B := 365;
  Result.Gamma := 0.01;
  Result.PressKPa := 101.325;
  Result.GapM := 1e-3;
end;

function PaschenGapFor(V, A, B, Gamma, PressKPa: Double): Double;
var
  pTorr, Lo, Hi, Mid, PdMin: Double;
  k: Integer;
begin
  Result := NaN;
  if not ((V > 0) and (PressKPa > 0) and (A > 0) and (B > 0) and (Gamma > 0)) then Exit;
  pTorr := PressKPa * KPa2Torr;
  PdMin := Exp(1) * Ln(1 + 1 / Gamma) / A;
  if V < B * PdMin then Exit(0);   { under Paschen-minimum: ingen gennemslag }
  Lo := PdMin;
  Hi := PdMin * 2;
  k := 0;
  while (PaschenV(A, B, Gamma, Hi) < V) and (k < 200) do
  begin
    Hi := Hi * 2;
    Inc(k);
  end;
  for k := 1 to 200 do
  begin
    Mid := Sqrt(Lo * Hi);
    if PaschenV(A, B, Gamma, Mid) < V then Lo := Mid else Hi := Mid;
    if Hi / Lo < 1 + 1e-12 then Break;
  end;
  Result := Hi / pTorr / 100;
end;

function AnalyzePaschen(const I: TPaschenInput): TPaschenResult;
const
  NP = 400;
var
  k: Integer;
  x, lo, hi: Double;
begin
  Result.OK := False;
  Result.Msg := '';
  SetLength(Result.PD, 0);
  SetLength(Result.V, 0);
  Result.Vb := NaN;
  Result.Eb := NaN;
  Result.PdMin := NaN;
  Result.VMin := NaN;
  Result.PdTorrCm := NaN;
  Result.OnLeftBranch := False;
  if I.Gas = pgCustom then
  begin
    Result.A := I.A;
    Result.B := I.B;
  end
  else
    PaschenConstants(I.Gas, Result.A, Result.B);
  if not ((Result.A > 0) and (Result.B > 0)) then
  begin
    Result.Msg := 'A og B skal være positive';
    Exit;
  end;
  if not ((I.Gamma > 0) and (I.Gamma < 1)) then
  begin
    Result.Msg := 'gamma skal ligge mellem 0 og 1';
    Exit;
  end;
  if not ((I.PressKPa > 0) and (I.GapM > 0)) then
  begin
    Result.Msg := 'Tryk og afstand skal være positive';
    Exit;
  end;
  Result.PdTorrCm := I.PressKPa * KPa2Torr * I.GapM * 100;
  Result.Vb := PaschenV(Result.A, Result.B, I.Gamma, Result.PdTorrCm);
  Result.Eb := Result.Vb / I.GapM;
  Result.PdMin := Exp(1) * Ln(1 + 1 / I.Gamma) / Result.A;
  Result.VMin := Result.B * Result.PdMin;
  Result.OnLeftBranch := Result.PdTorrCm < Result.PdMin;
  lo := Log10(Result.PdMin * 0.4);
  hi := Log10(Max(Result.PdTorrCm * 10, Result.PdMin * 1e4));
  SetLength(Result.PD, NP);
  SetLength(Result.V, NP);
  for k := 0 to NP - 1 do
  begin
    x := Power(10, lo + (hi - lo) * k / (NP - 1));
    Result.PD[k] := x;
    Result.V[k] := PaschenV(Result.A, Result.B, I.Gamma, x);
    if IsInfinite(Result.V[k]) then Result.V[k] := NaN;
  end;
  Result.OK := True;
end;

end.
