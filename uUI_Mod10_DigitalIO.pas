{ ============================================================================
  EE-Suite Pro  -  uUI_Mod10_DigitalIO.pas
  Modul 10 GUI: digitale interfaces, timing og logikniveauer.

  Faneblade:
    1. I²C pull-up ............. R_p-vindue vs. C_b for Sm/Fm/Fm+, E-serie-forslag
    2. RS-485 / CAN ............ terminering, fail-safe bias, unit loads, længde
    3. Logikniveauer ........... støjmargener, kompatibilitetsmatrix, N-MOSFET-
                                  niveauskifter
    4. Reset & debounce ........ RC-debounce med Schmitt-trigger og RC-reset
  SPICE-eksporten følger den aktive fane.
  ============================================================================ }
unit uUI_Mod10_DigitalIO;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Controls, StdCtrls, ExtCtrls, ComCtrls, Graphics,
  Forms, Grids, Spin, fpjson,
  TAGraph, TASeries, TATypes, TASources,
  uCore_UnitParser, uCore_ESeries, uCore_Export, uCore_WorstCase, uUI_ModuleBase,
  uEngine_Mod10_DigitalIO;

type
  TM10StateItem = record
    Key: string;
    Ctl: TControl;
  end;

  TMod10Frame = class(TEEModuleFrame)
  private
    FPages: TPageControl;
    FTimer: TTimer;
    FUpdating: Boolean;
    FState: array of TM10StateItem;
    { I²C }
    cbIMode, cbISer: TComboBox;
    edIVdd, edICb, edIVol, edIIol, edITr: TEngEdit;
    gridI: TStringGrid;
    chI, chIT: TChart;
    srcIY: TListChartSource;
    sISm, sIFm, sIFmp, sIMin, sINow, sIV, sIHi, sILo: TLineSeries;
    FIIn: TI2CInput;
    FI: TI2CResult;
    { bus }
    cbBKind, cbBUL, cbBSer: TComboBox;
    spBNodes: TSpinEdit;
    edBZ0, edBVcc, edBVfs, edBBaud, edBLen, edBVf, edBTr, edBTloop, edBSP, edBRdiff,
      edBCsplit: TEngEdit;
    gridB: TStringGrid;
    chB, chBL: TChart;
    srcBY: TListChartSource;
    sBVab, sBReq, sBNow, sBL, sBLNow: TLineSeries;
    FBIn: TBusInput;
    FB: TBusResult;
    { logik }
    cbLDrv, cbLRx, cbLSer: TComboBox;
    edLDVdd, edLDVoh, edLDVol, edLRVih, edLRVil, edLRVmax, edLVddL, edLVddH, edLVth, edLRds,
      edLCL, edLCH, edLBR, edLRise, edLIol, edLVol: TEngEdit;
    gridL, gridLM: TStringGrid;
    chL: TChart;
    sLDVdd, sLDVoh, sLDVol, sLRVih, sLRVil, sLRMax: TLineSeries;
    FLIn: TLevelInput;
    FL: TLevelResult;
    { RC }
    cbRMode, cbRSer: TComboBox;
    edRVdd, edRVtpMin, edRVtpMax, edRVtnMin, edRVtnMax, edRC, edRTb, edRTr, edRVth,
      edRRpu: TEngEdit;
    gridR: TStringGrid;
    chR: TChart;
    sRVin, sRVc, sRVout, sRTp, sRTn: TLineSeries;
    FRIn: TRCInput;
    FR: TRCResult;

    procedure Reg(const Key: string; C: TControl);
    function MakeLeft(Tab: TTabSheet): TPanel;
    function RightPanel(Tab: TTabSheet): TPanel;
    procedure AddSplitTop(AParent: TWinControl; Above: TControl);
    function MakeResGrid(AParent: TWinControl; AHeight: Integer): TStringGrid;
    function TopChart(AParent: TWinControl; Above: TControl; const ATitle, XT, YT: string;
      LogX: Boolean; AHeight: Integer): TChart;
    procedure BuildI2CTab(Tab: TTabSheet);
    procedure BuildBusTab(Tab: TTabSheet);
    procedure BuildLevelTab(Tab: TTabSheet);
    procedure BuildRCTab(Tab: TTabSheet);
    procedure FillMatrix;
    procedure ApplyFamily(Sender: TObject);
    procedure UpdateVisibility;
    procedure InputChanged(Sender: TObject);
    procedure TimerFired(Sender: TObject);
    procedure ResetClick(Sender: TObject);
    procedure Recalculate;
    procedure CalcI2C;
    procedure CalcBus;
    procedure CalcLevel;
    procedure CalcRC;
    procedure SpiceI2C(N: TSpiceNetlist);
    procedure SpiceBus(N: TSpiceNetlist);
    procedure SpiceLevel(N: TSpiceNetlist);
    procedure SpiceRC(N: TSpiceNetlist);
  public
    constructor Create(AOwner: TComponent); override;
    function ModuleID: string; override;
    function ModuleTitle: string; override;
    function SupportsSpice: Boolean; override;
    function SupportsBOM: Boolean; override;
    function SupportsCHeader: Boolean; override;
    procedure SaveState(Obj: TJSONObject); override;
    procedure LoadState(Obj: TJSONObject); override;
    procedure ResetToDefaults; override;
    procedure SetGlobalWorstCase(const S: TWCSettings); override;
    procedure BuildSpice(N: TSpiceNetlist); override;
    procedure BuildBOM(var L: TBOMList); override;
    procedure BuildCHeader(H: TCHeaderWriter); override;
    procedure SetGlobalESeries(S: TESeries); override;
  end;

implementation

const
  clA = TColor($00C06000);
  clB = TColor($000060E0);
  clC = TColor($00009000);
  clD = TColor($00808080);
  clE = TColor($00A000A0);
  ULItems: array[0..3] of string = ('1 UL', '1/2 UL', '1/4 UL', '1/8 UL');
  ULVals: array[0..3] of Double = (1, 0.5, 0.25, 0.125);
  RCModeItems: array[0..1] of string = ('Debounce (trykknap/relæ)', 'RC-reset (power-on)');

{ ----------------------------------------------------------------- hjælp }

function Eng(const V: Double; const U: string; Digits: Integer = 4): string;
begin
  if IsNan(V) then Exit('—');
  if IsInfinite(V) then
  begin
    if V > 0 then Exit('∞') else Exit('-∞');
  end;
  Result := FormatEng(V, U, Digits);
end;

function F2(const V: Double; const Fmt: string = '0.00'): string;
begin
  if IsNan(V) then Exit('—');
  if IsInfinite(V) then
  begin
    if V > 0 then Exit('∞') else Exit('-∞');
  end;
  Result := FormatFloat(Fmt, V);
end;

function OkTxt(B: Boolean; const Good, Bad: string): string;
begin
  if B then Result := Good else Result := Bad;
end;

procedure GridClear(G: TStringGrid);
begin
  G.RowCount := G.FixedRows;
end;

procedure GridRow(G: TStringGrid; const Cells: array of string);
var
  i: Integer;
begin
  G.RowCount := G.RowCount + 1;
  for i := 0 to Min(High(Cells), G.ColCount - 1) do
    G.Cells[i, G.RowCount - 1] := Cells[i];
end;

procedure FixLinX(C: TChart);
begin
  C.BottomAxis.Intervals.MinLength := Px(60);
  C.BottomAxis.Intervals.MaxLength := Px(140);
end;

procedure MakePlain(const Edits: array of TEngEdit);
var
  i: Integer;
  V: Double;
begin
  for i := 0 to High(Edits) do
  begin
    V := Edits[i].Value;
    Edits[i].Plain := True;
    Edits[i].SetValue(V);
  end;
end;

function SeriesFromCombo(C: TComboBox): TESeries;
begin
  Result := TESeries(EnsureRange(C.ItemIndex, Ord(esE6), Ord(esE192)));
end;

procedure TimeScale(TEnd: Double; out Fac: Double; out U: string);
begin
  if TEnd < 2e-6 then begin Fac := 1e9; U := 'ns'; end
  else if TEnd < 2e-3 then begin Fac := 1e6; U := 'µs'; end
  else if TEnd < 2 then begin Fac := 1e3; U := 'ms'; end
  else begin Fac := 1; U := 's'; end;
end;

procedure SetScaled(S: TLineSeries; const X, Y: array of Double; XFac: Double);
var
  i, N: Integer;
begin
  S.BeginUpdate;
  try
    S.Clear;
    N := Min(Length(X), Length(Y));
    for i := 0 to N - 1 do
      if not (IsNan(Y[i]) or IsInfinite(Y[i])) then S.AddXY(X[i] * XFac, Y[i]);
  finally
    S.EndUpdate;
  end;
end;

procedure HLine(S: TLineSeries; X0, X1, Y: Double);
begin
  S.Clear;
  if IsNan(Y) or IsInfinite(Y) then Exit;
  S.AddXY(X0, Y);
  S.AddXY(X1, Y);
end;

{ 1-2-5-mærker på en logaritmisk akse }
procedure FillLogMarks(Src: TListChartSource; A, B: Double);
const
  Coarse: array[0..2] of Double = (1, 2, 5);
var
  k, k0, k1, m: Integer;
  v: Double;
begin
  Src.Clear;
  if not ((A > 0) and (B > A)) then Exit;
  k0 := Floor(Log10(A));
  k1 := Ceil(Log10(B));
  for k := k0 to k1 do
    for m := 0 to High(Coarse) do
    begin
      v := Coarse[m] * Power(10, k);
      if (v >= A * 0.999) and (v <= B * 1.001) then Src.Add(v, v);
    end;
end;

function FamilyItems: TStringArray;
var
  i: Integer;
begin
  Result := nil;
  SetLength(Result, LogicFamilyCount + 1);
  for i := 0 to LogicFamilyCount - 1 do Result[i] := LogicFamilies[i].Name;
  Result[LogicFamilyCount] := 'Brugerdefineret';
end;

{ ========================================================== TMod10Frame == }

constructor TMod10Frame.Create(AOwner: TComponent);
var
  T: array[0..3] of TTabSheet;
  i: Integer;
const
  Captions: array[0..3] of string = ('I²C pull-up', 'RS-485 / CAN', 'Logikniveauer',
    'Reset && debounce');
begin
  inherited Create(AOwner);
  FUpdating := True;
  FPages := TPageControl.Create(Self);
  FPages.Parent := Self;
  FPages.Align := alClient;
  for i := 0 to 3 do
  begin
    T[i] := FPages.AddTabSheet;
    T[i].Caption := Captions[i];
  end;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 300;
  FTimer.OnTimer := @TimerFired;
  BuildI2CTab(T[0]);
  BuildBusTab(T[1]);
  BuildLevelTab(T[2]);
  BuildRCTab(T[3]);
  MakePlain([edBZ0, edBLen, edBVf, edBSP, edLRise]);
  FPages.ActivePageIndex := 0;
  FUpdating := False;
  FillMatrix;
  UpdateVisibility;
  FTimer.Enabled := True;
end;

function TMod10Frame.ModuleID: string;
begin
  Result := 'mod10_digitalio';
end;

function TMod10Frame.ModuleTitle: string;
begin
  Result := 'Modul 10: Digitale interfaces, timing og logikniveauer';
end;

function TMod10Frame.SupportsSpice: Boolean;
begin
  Result := True;
end;

function TMod10Frame.SupportsBOM: Boolean;
begin
  Result := True;
end;

function TMod10Frame.SupportsCHeader: Boolean;
begin
  Result := True;
end;

procedure TMod10Frame.Reg(const Key: string; C: TControl);
begin
  SetLength(FState, Length(FState) + 1);
  FState[High(FState)].Key := Key;
  FState[High(FState)].Ctl := C;
end;

function TMod10Frame.MakeLeft(Tab: TTabSheet): TPanel;
var
  Spl: TSplitter;
  Box: TScrollBox;
begin
  Result := MakeScrollColumn(Self, Tab, Px(350), Box);
  Spl := TSplitter.Create(Self);
  Spl.Parent := Tab;
  Spl.Align := alLeft;
  Spl.Left := Box.Left + Box.Width + 1;
  Spl.Width := Px(5);
end;

function TMod10Frame.RightPanel(Tab: TTabSheet): TPanel;
begin
  Result := TPanel.Create(Self);
  Result.Parent := Tab;
  Result.Align := alClient;
  Result.BevelOuter := bvNone;
  Result.Caption := '';
end;

procedure TMod10Frame.AddSplitTop(AParent: TWinControl; Above: TControl);
var
  Spl: TSplitter;
begin
  Spl := TSplitter.Create(Self);
  Spl.Parent := AParent;
  Spl.Align := alTop;
  Spl.Top := Above.Top + Above.Height + 1;
  Spl.Height := Px(5);
end;

function TMod10Frame.MakeResGrid(AParent: TWinControl; AHeight: Integer): TStringGrid;
begin
  Result := TStringGrid.Create(Self);
  Result.Parent := AParent;
  Result.Align := alTop;
  Result.Height := AHeight;
  Result.FixedCols := 0;
  Result.FixedRows := 1;
  Result.RowCount := 1;
  Result.ColCount := 2;
  Result.DefaultRowHeight := Px(22);
  Result.Options := Result.Options + [goColSizing, goRowSelect, goThumbTracking] - [goRangeSelect];
  Result.ColWidths[0] := Px(300);
  Result.ColWidths[1] := Px(440);
  Result.Cells[0, 0] := 'Størrelse';
  Result.Cells[1, 0] := 'Værdi';
end;

function TMod10Frame.TopChart(AParent: TWinControl; Above: TControl; const ATitle, XT,
  YT: string; LogX: Boolean; AHeight: Integer): TChart;
begin
  AddSplitTop(AParent, Above);
  Result := MakeChart(Self, AParent, ATitle, XT, YT, LogX);
  if not LogX then FixLinX(Result);
  if AHeight > 0 then
  begin
    Result.Align := alTop;
    Result.Top := Above.Top + Above.Height + Px(10);
    Result.Height := AHeight;
  end;
end;

{ ------------------------------------------------------------------- I²C }

procedure TMod10Frame.BuildI2CTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TI2CInput;
begin
  D := DefaultI2C;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Bus');
  cbIMode := MakeCombo(G, 'Tilstand', I2CModeNames, Ord(D.Mode), @InputChanged);
  edIVdd := MakeEngEdit(G, 'V_DD (pull-up)', 'V', D.VDD, @InputChanged);
  edICb := MakeEngEdit(G, 'Buskapacitet C_b', 'F', D.CBus, @InputChanged);
  MakeInfoLabel(G, 'C_b = sum af ben-kapaciteter (typisk 5-10 pF pr. enhed) + print ' +
    '(ca. 1 pF/cm) + kabel.');
  Reg('i_mode', cbIMode); Reg('i_vdd', edIVdd); Reg('i_cb', edICb);
  G := MakeGroup(SB, 'Grænser (0 = standard for tilstanden)');
  edIVol := MakeEngEdit(G, 'V_OL,max', 'V', D.VOL, @InputChanged);
  edIIol := MakeEngEdit(G, 'I_OL', 'A', D.IOL, @InputChanged);
  edITr := MakeEngEdit(G, 't_r,max', 's', D.TRise, @InputChanged);
  cbISer := MakeCombo(G, 'E-serie', ESeriesItems(False), Ord(D.Series), @InputChanged);
  MakeInfoLabel(G, 'UM10204: V_OL = 0,4 V (V_DD > 2 V) eller 0,2·V_DD; I_OL = 3 mA (Sm/Fm) ' +
    'og 20 mA (Fm+); t_r = 1000/300/120 ns.');
  Reg('i_vol', edIVol); Reg('i_iol', edIIol); Reg('i_tr', edITr); Reg('i_ser', cbISer);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridI := MakeResGrid(Right, Px(310));
  chI := TopChart(Right, gridI, 'Tilladt R_p-vindue vs. buskapacitet', 'C_b', 'R_p', True,
    Px(280));
  SetLogXLabels(chI, 'F', False);
  MakeLogY(chI, 'Ω');
  srcIY := TListChartSource.Create(Self);
  chI.LeftAxis.Marks.Source := srcIY;
  chI.LeftAxis.Intervals.Options := [];
  sISm := AddLine(chI, 'R_p,max Sm (1000 ns)', clC, 2);
  sIFm := AddLine(chI, 'R_p,max Fm (300 ns)', clA, 2);
  sIFmp := AddLine(chI, 'R_p,max Fm+ (120 ns)', clE, 2);
  sIMin := AddLine(chI, 'R_p,min (valgt tilstand)', clB, 2, psDash);
  sINow := AddPoints(chI, 'Valgt R_p', clB, psCircle);
  chIT := TopChart(Right, chI, 'Stigning på SDA/SCL med valgt R_p', 't', 'V', False, 0);
  sIHi := AddLine(chIT, '0,7·V_DD', clD, 1, psDot);
  sILo := AddLine(chIT, '0,3·V_DD', clD, 1, psDot);
  sIV := AddLine(chIT, 'V(t)', clA, 2);
end;

{ ------------------------------------------------------------------- bus }

procedure TMod10Frame.BuildBusTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TBusInput;
begin
  D := DefaultBus;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Bus og kabel');
  cbBKind := MakeCombo(G, 'Bustype', BusKindNames, Ord(D.Kind), @InputChanged);
  edBZ0 := MakeEngEdit(G, 'Kablets Z0', 'Ω', D.Z0, @InputChanged);
  edBBaud := MakeEngEdit(G, 'Bitrate', 'bit/s', D.Baud, @InputChanged);
  edBLen := MakeEngEdit(G, 'Kabellængde', 'm', D.Length, @InputChanged);
  edBVf := MakeEngEdit(G, 'Hastighedsfaktor v/c', '', D.VF, @InputChanged);
  edBTr := MakeEngEdit(G, 'Driverens t_r', 's', D.TRiseDrv, @InputChanged);
  spBNodes := MakeSpin(G, 'Antal noder', 1, 512, D.Nodes, @InputChanged);
  Reg('b_kind', cbBKind); Reg('b_z0', edBZ0); Reg('b_baud', edBBaud); Reg('b_len', edBLen);
  Reg('b_vf', edBVf); Reg('b_tr', edBTr); Reg('b_nodes', spBNodes);
  G := MakeGroup(SB, 'RS-485 fail-safe');
  edBVcc := MakeEngEdit(G, 'V_CC (bias)', 'V', D.VCC, @InputChanged);
  edBVfs := MakeEngEdit(G, 'Krævet V_AB i tomgang', 'V', D.VFailSafe, @InputChanged);
  cbBUL := MakeCombo(G, 'Unit load pr. node', ULItems, 0, @InputChanged);
  MakeInfoLabel(G, 'Modtageren garanterer kun logisk 1 ved V_AB ≥ +200 mV. R1011 (A til V_CC) og ' +
    'R1012 (B til GND) holder bussen der, når ingen driver er aktiv. Termineringen R1013 i ' +
    'den forspændte ende justeres, så R1013 ∥ 2R_b = Z0.');
  Reg('b_vcc', edBVcc); Reg('b_vfs', edBVfs); Reg('b_ul', cbBUL);
  G := MakeGroup(SB, 'CAN (ISO 11898-2)');
  edBTloop := MakeEngEdit(G, 'Loop-forsinkelse t_loop', 's', D.TLoop, @InputChanged);
  edBSP := MakeEngEdit(G, 'Samplepunkt (0-1)', '', D.SamplePoint, @InputChanged);
  edBRdiff := MakeEngEdit(G, 'R_diff,in pr. node (min.)', 'Ω', D.RDiffNode, @InputChanged);
  edBCsplit := MakeEngEdit(G, 'C_split', 'F', D.CSplit, @InputChanged);
  cbBSer := MakeCombo(G, 'E-serie', ESeriesItems(False), Ord(D.Series), @InputChanged);
  Reg('b_tloop', edBTloop); Reg('b_sp', edBSP); Reg('b_rdiff', edBRdiff);
  Reg('b_csplit', edBCsplit); Reg('b_ser', cbBSer);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridB := MakeResGrid(Right, Px(300));
  chB := TopChart(Right, gridB, 'Fail-safe V_AB vs. R_b (tilpasset terminering)', 'R_b', 'V_AB [V]',
    True, Px(240));
  SetLogXLabels(chB, 'Ω', False);
  sBReq := AddLine(chB, 'Krav', clB, 1, psDash);
  sBVab := AddLine(chB, 'V_AB', clA, 2);
  sBNow := AddPoints(chB, 'Valgt R_b', clA, psCircle);
  chBL := TopChart(Right, chB, 'Maks. kabellængde vs. bitrate', 'bitrate', 'L_max [m]', True, 0);
  SetLogXLabels(chBL, 'bit/s', False);
  MakeLogY(chBL, 'm');
  srcBY := TListChartSource.Create(Self);
  chBL.LeftAxis.Marks.Source := srcBY;
  chBL.LeftAxis.Intervals.Options := [];
  sBL := AddLine(chBL, 'L_max', clA, 2);
  sBLNow := AddPoints(chBL, 'Aktuel', clB, psCircle);
end;

{ ------------------------------------------------------------- logik }

procedure TMod10Frame.BuildLevelTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TLevelInput;
  Lbl: TLabel;
begin
  D := DefaultLevel;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Driver (udgang)');
  cbLDrv := MakeCombo(G, 'Familie', FamilyItems, 3, @ApplyFamily);
  edLDVdd := MakeEngEdit(G, 'V_DD', 'V', D.Drv.VDD, @InputChanged);
  edLDVoh := MakeEngEdit(G, 'V_OH,min', 'V', D.Drv.VOH, @InputChanged);
  edLDVol := MakeEngEdit(G, 'V_OL,max', 'V', D.Drv.VOL, @InputChanged);
  Reg('l_drv', cbLDrv); Reg('l_dvdd', edLDVdd); Reg('l_dvoh', edLDVoh); Reg('l_dvol', edLDVol);
  G := MakeGroup(SB, 'Modtager (indgang)');
  cbLRx := MakeCombo(G, 'Familie', FamilyItems, 6, @ApplyFamily);
  edLRVih := MakeEngEdit(G, 'V_IH,min', 'V', D.Rx.VIH, @InputChanged);
  edLRVil := MakeEngEdit(G, 'V_IL,max', 'V', D.Rx.VIL, @InputChanged);
  edLRVmax := MakeEngEdit(G, 'Maks. indgang', 'V', D.Rx.VInMax, @InputChanged);
  MakeInfoLabel(G, 'Værdierne kan rettes efter et konkret datablad; familien skifter da til ' +
    '"Brugerdefineret".');
  Reg('l_rx', cbLRx); Reg('l_rvih', edLRVih); Reg('l_rvil', edLRVil); Reg('l_rvmax', edLRVmax);
  G := MakeGroup(SB, 'N-MOSFET-niveauskifter (Q1021)');
  edLVddL := MakeEngEdit(G, 'V_DD,L (gate)', 'V', D.VDDL, @InputChanged);
  edLVddH := MakeEngEdit(G, 'V_DD,H', 'V', D.VDDH, @InputChanged);
  edLVth := MakeEngEdit(G, 'V_GS(th),max', 'V', D.VthMax, @InputChanged);
  edLRds := MakeEngEdit(G, 'R_DS(on) (maks.)', 'Ω', D.RDSon, @InputChanged);
  edLCL := MakeEngEdit(G, 'C på lav side', 'F', D.CL, @InputChanged);
  edLCH := MakeEngEdit(G, 'C på høj side', 'F', D.CH, @InputChanged);
  edLBR := MakeEngEdit(G, 'Bitrate', 'bit/s', D.BitRate, @InputChanged);
  edLRise := MakeEngEdit(G, 't_r som andel af bittid', '', D.RiseFrac, @InputChanged);
  edLIol := MakeEngEdit(G, 'Driverens I_OL', 'A', D.IOLDrv, @InputChanged);
  edLVol := MakeEngEdit(G, 'Driverens V_OL', 'V', D.VOLDrv, @InputChanged);
  cbLSer := MakeCombo(G, 'E-serie', ESeriesItems(False), Ord(D.Series), @InputChanged);
  Reg('l_vddl', edLVddL); Reg('l_vddh', edLVddH); Reg('l_vth', edLVth); Reg('l_rds', edLRds);
  Reg('l_cl', edLCL); Reg('l_ch', edLCH); Reg('l_br', edLBR); Reg('l_rise', edLRise);
  Reg('l_iol', edLIol); Reg('l_vol', edLVol); Reg('l_ser', cbLSer);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridL := MakeResGrid(Right, Px(290));
  AddSplitTop(Right, gridL);
  Lbl := TLabel.Create(Self);
  Lbl.Parent := Right;
  Lbl.Align := alTop;
  Lbl.Top := gridL.Top + gridL.Height + Px(8);
  Lbl.Caption := ' Kompatibilitetsmatrix (række = driver, kolonne = modtager): OK eller årsag';
  gridLM := TStringGrid.Create(Self);
  gridLM.Parent := Right;
  gridLM.Align := alTop;
  gridLM.Top := Lbl.Top + Lbl.Height + 1;
  gridLM.Height := Px(250);
  gridLM.ColCount := LogicFamilyCount + 1;
  gridLM.RowCount := LogicFamilyCount + 1;
  gridLM.FixedCols := 1;
  gridLM.FixedRows := 1;
  gridLM.DefaultRowHeight := Px(22);
  gridLM.DefaultColWidth := Px(92);
  gridLM.ColWidths[0] := Px(210);
  gridLM.Options := gridLM.Options + [goColSizing, goThumbTracking] - [goRangeSelect];
  chL := TopChart(Right, gridLM, 'Niveauer: driver (venstre) mod modtager (højre)', '', 'V',
    False, 0);
  chL.BottomAxis.Marks.Visible := False;
  sLDVdd := AddLine(chL, 'Driver V_DD', clD, 1);
  sLDVoh := AddLine(chL, 'V_OH,min', clC, 3);
  sLDVol := AddLine(chL, 'V_OL,max', clB, 3);
  sLRMax := AddLine(chL, 'Modtager maks.', clD, 1, psDash);
  sLRVih := AddLine(chL, 'V_IH,min', clC, 3, psDash);
  sLRVil := AddLine(chL, 'V_IL,max', clB, 3, psDash);
end;

procedure TMod10Frame.FillMatrix;
var
  i, j: Integer;
  NH, NL: Double;
  D, X: TLogicFamily;
begin
  for i := 0 to LogicFamilyCount - 1 do
  begin
    gridLM.Cells[0, i + 1] := LogicFamilies[i].Name;
    gridLM.Cells[i + 1, 0] := Copy(LogicFamilies[i].Name, 1, Pos('(', LogicFamilies[i].Name + '(') - 2);
  end;
  for i := 0 to LogicFamilyCount - 1 do
    for j := 0 to LogicFamilyCount - 1 do
    begin
      D := LogicFamilies[i];
      X := LogicFamilies[j];
      if LevelCompatible(D, X, NH, NL) then
        gridLM.Cells[j + 1, i + 1] := 'OK ' + FormatFloat('0.00', Min(NH, NL))
      else if D.VDD > X.VInMax + 1e-9 then
        gridLM.Cells[j + 1, i + 1] := 'overspænd.'
      else if NH <= 0 then
        gridLM.Cells[j + 1, i + 1] := 'V_OH lav'
      else
        gridLM.Cells[j + 1, i + 1] := 'V_OL høj';
    end;
end;

procedure TMod10Frame.ApplyFamily(Sender: TObject);
var
  k: Integer;
begin
  if FUpdating then Exit;
  FUpdating := True;
  try
    if Sender = cbLDrv then
    begin
      k := cbLDrv.ItemIndex;
      if (k >= 0) and (k < LogicFamilyCount) then
      begin
        edLDVdd.SetValue(LogicFamilies[k].VDD);
        edLDVoh.SetValue(LogicFamilies[k].VOH);
        edLDVol.SetValue(LogicFamilies[k].VOL);
      end;
    end
    else if Sender = cbLRx then
    begin
      k := cbLRx.ItemIndex;
      if (k >= 0) and (k < LogicFamilyCount) then
      begin
        edLRVih.SetValue(LogicFamilies[k].VIH);
        edLRVil.SetValue(LogicFamilies[k].VIL);
        edLRVmax.SetValue(LogicFamilies[k].VInMax);
      end;
    end;
  finally
    FUpdating := False;
  end;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

{ -------------------------------------------------------------------- RC }

procedure TMod10Frame.BuildRCTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TRCInput;
begin
  D := DefaultRC;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Funktion og forsyning');
  cbRMode := MakeCombo(G, 'Kredsløb', RCModeItems, Ord(D.Mode), @InputChanged);
  edRVdd := MakeEngEdit(G, 'V_DD', 'V', D.VDD, @InputChanged);
  edRC := MakeEngEdit(G, 'Kondensator C', 'F', D.C, @InputChanged);
  cbRSer := MakeCombo(G, 'E-serie', ESeriesItems(False), Ord(D.Series), @InputChanged);
  Reg('r_mode', cbRMode); Reg('r_vdd', edRVdd); Reg('r_c', edRC); Reg('r_ser', cbRSer);
  G := MakeGroup(SB, 'Debounce med Schmitt-trigger (U1031)');
  edRTb := MakeEngEdit(G, 'Prelletid t_prel', 's', D.TBounce, @InputChanged);
  edRVtpMin := MakeEngEdit(G, 'V_T+ min', 'V', D.VTPMin, @InputChanged);
  edRVtpMax := MakeEngEdit(G, 'V_T+ maks.', 'V', D.VTPMax, @InputChanged);
  edRVtnMin := MakeEngEdit(G, 'V_T- min', 'V', D.VTNMin, @InputChanged);
  edRVtnMax := MakeEngEdit(G, 'V_T- maks.', 'V', D.VTNMax, @InputChanged);
  MakeInfoLabel(G, 'Kontakt til GND, R1031 pull-up til V_DD, R1032 i serie til C1031 og ' +
    'Schmitt-indgangen. Standardværdier: 74HC14 ved 4,5 V (min/maks fra databladet).');
  Reg('r_tb', edRTb); Reg('r_vtpmin', edRVtpMin); Reg('r_vtpmax', edRVtpMax);
  Reg('r_vtnmin', edRVtnMin); Reg('r_vtnmax', edRVtnMax);
  G := MakeGroup(SB, 'RC-reset');
  edRTr := MakeEngEdit(G, 'Ønsket reset-tid', 's', D.TReset, @InputChanged);
  edRVth := MakeEngEdit(G, 'Reset-tærskel V_th', 'V', D.VThReset, @InputChanged);
  edRRpu := MakeEngEdit(G, 'Intern pull-up', 'Ω', D.RPuInt, @InputChanged);
  MakeInfoLabel(G, 'Diode D1031 over R1033 (katode mod V_DD) aflader C ved hurtig ' +
    'spændingsudfald.');
  Reg('r_tr', edRTr); Reg('r_vth', edRVth); Reg('r_rpu', edRRpu);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridR := MakeResGrid(Right, Px(270));
  chR := TopChart(Right, gridR, 'Tidsforløb', 't', 'V', False, 0);
  sRTp := AddLine(chR, 'V_T+ (typ.)', clD, 1, psDot);
  sRTn := AddLine(chR, 'V_T- (typ.)', clD, 1, psDash);
  sRVin := AddLine(chR, 'Kontaktknude', clC, 1);
  sRVc := AddLine(chR, 'V_C (Schmitt-indgang)', clA, 2);
  sRVout := AddLine(chR, 'Udgang', clB, 2);
end;

{ ============================================================== styring }

procedure TMod10Frame.UpdateVisibility;
var
  IsCAN, Deb: Boolean;
begin
  IsCAN := cbBKind.ItemIndex = 1;
  edBVcc.Enabled := not IsCAN;
  edBVfs.Enabled := not IsCAN;
  cbBUL.Enabled := not IsCAN;
  edBTloop.Enabled := IsCAN;
  edBSP.Enabled := IsCAN;
  edBRdiff.Enabled := IsCAN;
  edBCsplit.Enabled := IsCAN;
  Deb := cbRMode.ItemIndex = 0;
  edRTb.Enabled := Deb;
  edRVtpMin.Enabled := Deb;
  edRVtpMax.Enabled := Deb;
  edRVtnMin.Enabled := Deb;
  edRVtnMax.Enabled := Deb;
  edRTr.Enabled := not Deb;
  edRVth.Enabled := not Deb;
  edRRpu.Enabled := not Deb;
  RestackGroups(Self);
end;

procedure TMod10Frame.InputChanged(Sender: TObject);
begin
  if FUpdating then Exit;
  if (Sender = cbBKind) or (Sender = cbRMode) then UpdateVisibility;
  if (Sender = edLDVdd) or (Sender = edLDVoh) or (Sender = edLDVol) then
  begin
    FUpdating := True;
    cbLDrv.ItemIndex := LogicFamilyCount;
    FUpdating := False;
  end;
  if (Sender = edLRVih) or (Sender = edLRVil) or (Sender = edLRVmax) then
  begin
    FUpdating := True;
    cbLRx.ItemIndex := LogicFamilyCount;
    FUpdating := False;
  end;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TMod10Frame.TimerFired(Sender: TObject);
begin
  FTimer.Enabled := False;
  Recalculate;
end;

procedure TMod10Frame.ResetClick(Sender: TObject);
begin
  ResetToDefaults;
end;

procedure TMod10Frame.SetGlobalESeries(S: TESeries);
begin
  inherited SetGlobalESeries(S);
  if (S = esExact) or FUpdating then Exit;
  FUpdating := True;
  try
    cbISer.ItemIndex := Ord(S);
    cbBSer.ItemIndex := Ord(S);
    cbLSer.ItemIndex := Ord(S);
    { RC-fanens serie gælder også kondensatoren og følger ikke R-serien }
  finally
    FUpdating := False;
  end;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TMod10Frame.Recalculate;
begin
  CalcI2C;
  CalcBus;
  CalcLevel;
  CalcRC;
end;

{ ============================================================ beregning }

procedure TMod10Frame.CalcI2C;
var
  I: TI2CInput;
  R: TI2CResult;
  k, N: Integer;
  Lo, Hi, Tau, TEnd, Fac, t: Double;
  U: string;
  WV: TWCVarArray;
  WT, WI: TWCResult;
begin
  GridClear(gridI);
  sISm.Clear; sIFm.Clear; sIFmp.Clear; sIMin.Clear; sINow.Clear; sIV.Clear; sIHi.Clear;
  sILo.Clear;
  I := DefaultI2C;
  I.Mode := TI2CMode(EnsureRange(cbIMode.ItemIndex, 0, 2));
  I.VDD := edIVdd.Value; I.CBus := edICb.Value; I.VOL := edIVol.Value; I.IOL := edIIol.Value;
  I.TRise := edITr.Value; I.Series := SeriesFromCombo(cbISer);
  FIIn := I;
  R := AnalyzeI2C(I);
  FI := R;
  if not R.OK then
  begin
    GridRow(gridI, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridI, ['Grænser: V_OL / I_OL / t_r', Eng(R.VOL, 'V') + ' / ' + Eng(R.IOL, 'A') + ' / ' +
    Eng(R.TRise, 's')]);
  GridRow(gridI, ['R_p,min = (V_DD - V_OL)/I_OL', Eng(R.RpMin, 'Ω')]);
  GridRow(gridI, ['R_p,max = t_r/(0,8473·C_b)', Eng(R.RpMax, 'Ω')]);
  if R.WindowOK then
    GridRow(gridI, ['Anbefalet R_p (R1001/R1002)', Eng(R.Rp, 'Ω') + '  (' +
      ESeriesNames[I.Series] + ', ≤ 0,8·R_p,max)'])
  else
    GridRow(gridI, ['Anbefalet R_p', 'INTET VINDUE: sænk C_b, brug buffer/accelerator eller ' +
      'lavere tilstand']);
  GridRow(gridI, ['Stigetid med R_p', Eng(R.TRiseActual, 's') +
    OkTxt(R.TRiseActual <= R.TRise, '  OK', '  FOR LANGSOM')]);
  GridRow(gridI, ['Strøm og effekt pr. linje i lav tilstand', Eng(R.ILow, 'A') + ' / ' +
    Eng(R.PLow, 'W')]);
  GridRow(gridI, ['Maks. C_b for valgt R_p', Eng(R.CMaxForRp, 'F')]);
  GridRow(gridI, ['C_b / grænse for tilstanden', Eng(I.CBus, 'F') + ' / ' + Eng(R.CMax, 'F') +
    OkTxt(R.CapOK, '  OK', '  OVERSKREDET')]);
  { fælles worst-case: V_DD, R_p (tol + TK) og C_b (kondensator-tolerancen som usikkerhed) }
  I2CWorstCase(I, R, FGlobalWC, WV, WT, WI);
  if WT.OK then
    GridRow(gridI, ['Worst-case t_r (min … max)', WCMinMaxText(WT, 's') +
      OkTxt(WT.Max <= R.TRise, '  OK', '  OVER t_r,max') + '  · ' + WCDominantText(WV, WT)]);
  if WI.OK then
    GridRow(gridI, ['Worst-case strøm i lav (min … max)', WCMinMaxText(WI, 'A') +
      OkTxt(WI.Max <= R.IOL, '  OK', '  OVER I_OL') + '  · ' + WCDominantText(WV, WI)]);
  SetSeriesData(sISm, R.CSweep, R.RMaxSm);
  SetSeriesData(sIFm, R.CSweep, R.RMaxFm);
  SetSeriesData(sIFmp, R.CSweep, R.RMaxFmp);
  HLine(sIMin, R.CSweep[0], R.CSweep[High(R.CSweep)], R.RpMin);
  if (I.CBus >= R.CSweep[0]) and (I.CBus <= R.CSweep[High(R.CSweep)]) then
    sINow.AddXY(I.CBus, R.Rp);
  Lo := Min(R.RpMin, R.RMaxFmp[High(R.RMaxFmp)]) * 0.8;
  Hi := R.RMaxSm[0] * 1.2;
  FillLogMarks(srcIY, Lo, Hi);
  { stigeforløb }
  Tau := R.Rp * I.CBus;
  TEnd := 5 * Tau;
  TimeScale(TEnd, Fac, U);
  chIT.BottomAxis.Title.Caption := 't [' + U + ']';
  N := 200;
  for k := 0 to N do
  begin
    t := TEnd * k / N;
    sIV.AddXY(t * Fac, R.VOL + (I.VDD - R.VOL) * (1 - Exp(-t / Tau)));
  end;
  HLine(sIHi, 0, TEnd * Fac, 0.7 * I.VDD);
  HLine(sILo, 0, TEnd * Fac, 0.3 * I.VDD);
end;

procedure TMod10Frame.CalcBus;
var
  I: TBusInput;
  R: TBusResult;
  Lo, Hi: Double;
  k: Integer;
  WV: TWCVarArray;
  WR: TWCResult;
begin
  GridClear(gridB);
  sBVab.Clear; sBReq.Clear; sBNow.Clear; sBL.Clear; sBLNow.Clear;
  I := DefaultBus;
  I.Kind := TBusKind(EnsureRange(cbBKind.ItemIndex, 0, 1));
  I.Z0 := edBZ0.Value; I.VCC := edBVcc.Value; I.VFailSafe := edBVfs.Value;
  I.Nodes := spBNodes.Value; I.ULPerNode := ULVals[EnsureRange(cbBUL.ItemIndex, 0, 3)];
  I.Baud := edBBaud.Value; I.Length := edBLen.Value; I.VF := edBVf.Value;
  I.TRiseDrv := edBTr.Value; I.TLoop := edBTloop.Value; I.SamplePoint := edBSP.Value;
  I.RDiffNode := edBRdiff.Value; I.CSplit := edBCsplit.Value; I.Series := SeriesFromCombo(cbBSer);
  FBIn := I;
  R := AnalyzeBus(I);
  FB := R;
  if not R.OK then
  begin
    GridRow(gridB, ['Fejl', R.Msg]);
    Exit;
  end;
  if I.Kind = bkRS485 then
  begin
    GridRow(gridB, ['Terminering i fjern ende (R1014)', Eng(R.RT, 'Ω')]);
    GridRow(gridB, ['Bias R_b (beregnet) / R1011 = R1012', Eng(R.RbIdeal, 'Ω') + ' / ' +
      Eng(R.Rb, 'Ω') + ' (' + ESeriesNames[I.Series] + ', næste ned)']);
    GridRow(gridB, ['Terminering i bias-ende R1013', Eng(R.RT1Ideal, 'Ω') + ' → ' + Eng(R.RT1, 'Ω') +
      Format('  (R1013 ∥ 2R_b = %s)', [Eng(R.ZEnd, 'Ω')])]);
    GridRow(gridB, ['Tomgangs-V_AB / krav', Eng(R.VAB, 'V') + ' / ' + Eng(I.VFailSafe, 'V') +
      OkTxt(R.VAB >= I.VFailSafe * 0.999, '  OK', '  FOR LAV')]);
    { fælles worst-case: V_CC og de fem modstande }
    WR := BusFailSafeWorstCase(I, R, FGlobalWC, WV);
    if WR.OK then
      GridRow(gridB, ['Worst-case tomgangs-V_AB', WCMinMaxText(WR, 'V') + OkTxt(WR.Min >= I.VFailSafe * 0.999,
        '  OK', '  FOR LAV i værste hjørne') + '  (mest ' + WCDominantText(WV, WR) + ')']);
    GridRow(gridB, ['Bias-strøm / effekt', Eng(R.IBias, 'A') + ' / ' + Eng(R.PBias, 'W')]);
    GridRow(gridB, ['Driverens differentielle last', Eng(R.RLoadDiff, 'Ω') +
      OkTxt(R.DriverLoadOK, '  OK (≥ 54 Ω)', '  UNDER 54 Ω')]);
    GridRow(gridB, ['Busbelastning', F2(R.ULTotal, '0.00') + ' UL' + OkTxt(R.ULOK,
      '  OK (≤ 32 UL)', '  OVER 32 UL')]);
  end
  else
  begin
    GridRow(gridB, ['Terminering (begge ender)', Eng(R.RT, 'Ω') + '  eller delt 2 × ' +
      Eng(R.RSplit, 'Ω') + ' + ' + Eng(I.CSplit, 'F')]);
    GridRow(gridB, ['Delt terminering, common-mode f_c', Eng(R.FSplit, 'Hz')]);
    GridRow(gridB, ['Driverens differentielle last', Eng(R.RLoadDiff, 'Ω') +
      OkTxt(R.DriverLoadOK, '  OK (≥ 45 Ω)', '  UNDER 45 Ω')]);
    GridRow(gridB, ['Maks. antal noder (R_diff,in)', IntToStr(R.NMaxCAN) +
      OkTxt(R.ULOK, '  OK', '  OVERSKREDET')]);
  end;
  GridRow(gridB, ['Udbredelsesforsinkelse', Eng(R.TProp * 1e9, 'ns/m', 3)]);
  GridRow(gridB, ['Maks. kabellængde ved bitrate', Eng(R.LMax, 'm') +
    OkTxt(R.LengthOK, '  OK', '  FOR LANGT')]);
  GridRow(gridB, ['Maks. stub-længde (t_r·v/10)', Eng(R.StubMax, 'm')]);
  if I.Kind = bkRS485 then
  begin
    SetSeriesData(sBVab, R.RbSweep, R.VABSweep);
    HLine(sBReq, R.RbSweep[0], R.RbSweep[High(R.RbSweep)], I.VFailSafe);
    sBNow.AddXY(R.Rb, R.VAB);
  end;
  SetSeriesData(sBL, R.BaudSweep, R.LSweep);
  if (I.Baud >= R.BaudSweep[0]) and (I.Baud <= R.BaudSweep[High(R.BaudSweep)]) then
    sBLNow.AddXY(I.Baud, Max(0.1, R.LMax));
  Lo := 1e30; Hi := 0;
  for k := 0 to High(R.LSweep) do
  begin
    Lo := Min(Lo, R.LSweep[k]);
    Hi := Max(Hi, R.LSweep[k]);
  end;
  FillLogMarks(srcBY, Lo * 0.8, Hi * 1.2);
end;

procedure TMod10Frame.CalcLevel;
var
  I: TLevelInput;
  R: TLevelResult;
begin
  GridClear(gridL);
  sLDVdd.Clear; sLDVoh.Clear; sLDVol.Clear; sLRVih.Clear; sLRVil.Clear; sLRMax.Clear;
  I := DefaultLevel;
  I.Drv.Name := cbLDrv.Text;
  I.Drv.VDD := edLDVdd.Value; I.Drv.VOH := edLDVoh.Value; I.Drv.VOL := edLDVol.Value;
  I.Drv.VIH := I.Drv.VOH; I.Drv.VIL := I.Drv.VOL; I.Drv.VInMax := I.Drv.VDD;
  I.Rx.Name := cbLRx.Text;
  I.Rx.VIH := edLRVih.Value; I.Rx.VIL := edLRVil.Value; I.Rx.VInMax := edLRVmax.Value;
  I.Rx.VDD := I.Rx.VInMax; I.Rx.VOH := I.Rx.VIH; I.Rx.VOL := I.Rx.VIL;
  I.VDDL := edLVddL.Value; I.VDDH := edLVddH.Value; I.VthMax := edLVth.Value;
  I.RDSon := edLRds.Value; I.CL := edLCL.Value; I.CH := edLCH.Value; I.BitRate := edLBR.Value;
  I.RiseFrac := edLRise.Value; I.IOLDrv := edLIol.Value; I.VOLDrv := edLVol.Value;
  I.Series := SeriesFromCombo(cbLSer);
  FLIn := I;
  R := AnalyzeLevel(I);
  FL := R;
  if not R.OK then
  begin
    GridRow(gridL, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridL, ['NM_H = V_OH,min - V_IH,min', Eng(R.NMH, 'V')]);
  GridRow(gridL, ['NM_L = V_IL,max - V_OL,max', Eng(R.NML, 'V')]);
  GridRow(gridL, ['Vurdering', R.Verdict]);
  if R.ShiftMsg <> '' then
  begin
    if IsNan(R.RL) then
      GridRow(gridL, ['Niveauskifter', R.ShiftMsg])
    else
    begin
      GridRow(gridL, ['Niveauskifter: V_DD,L - V_th,max', Eng(R.VGSMargin, 'V')]);
      GridRow(gridL, ['Krævet t_r', Eng(R.TRReq, 's')]);
      GridRow(gridL, ['R1021 (lav side) / R1022 (høj side)', Eng(R.RL, 'Ω') + ' / ' + Eng(R.RH, 'Ω') +
        '  (' + ESeriesNames[I.Series] + ')']);
      GridRow(gridL, ['t_r lav / høj side', Eng(R.TRL, 's') + ' / ' + Eng(R.TRH, 's')]);
      GridRow(gridL, ['Sænkestrøm / V_OL på modsat side', Eng(R.ISink, 'A') + ' / ' +
        Eng(R.VOLFar, 'V')]);
      GridRow(gridL, ['Maks. bitrate', Eng(R.BitRateMax, 'bit/s')]);
      GridRow(gridL, ['Status niveauskifter', R.ShiftMsg]);
    end;
  end;
  HLine(sLDVdd, 0, 1, I.Drv.VDD);
  HLine(sLDVoh, 0, 1, I.Drv.VOH);
  HLine(sLDVol, 0, 1, I.Drv.VOL);
  HLine(sLRMax, 1.5, 2.5, I.Rx.VInMax);
  HLine(sLRVih, 1.5, 2.5, I.Rx.VIH);
  HLine(sLRVil, 1.5, 2.5, I.Rx.VIL);
end;

procedure TMod10Frame.CalcRC;
var
  I: TRCInput;
  R: TRCResult;
  Fac: Double;
  U: string;
  TEnd: Double;
  WV: TWCVarArray;
  WP, WRl, WRs: TWCResult;
begin
  GridClear(gridR);
  sRVin.Clear; sRVc.Clear; sRVout.Clear; sRTp.Clear; sRTn.Clear;
  I := DefaultRC;
  I.Mode := TRCMode(EnsureRange(cbRMode.ItemIndex, 0, 1));
  I.VDD := edRVdd.Value; I.VTPMin := edRVtpMin.Value; I.VTPMax := edRVtpMax.Value;
  I.VTNMin := edRVtnMin.Value; I.VTNMax := edRVtnMax.Value; I.C := edRC.Value;
  I.TBounce := edRTb.Value; I.TReset := edRTr.Value; I.VThReset := edRVth.Value;
  I.RPuInt := edRRpu.Value; I.Series := SeriesFromCombo(cbRSer);
  FRIn := I;
  R := AnalyzeRC(I);
  FR := R;
  if not R.OK then
  begin
    GridRow(gridR, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridR, ['C (' + ESeriesNames[I.Series] + ')', Eng(R.CE, 'F')]);
  if I.Mode = rcDebounce then
  begin
    GridRow(gridR, ['R1032 (afladning) beregnet / valgt', Eng(R.R2Ideal, 'Ω') + ' / ' +
      Eng(R.R2, 'Ω')]);
    GridRow(gridR, ['R1031 (pull-up) beregnet / valgt', Eng(R.R1Ideal, 'Ω') + ' / ' +
      Eng(R.R1, 'Ω')]);
    GridRow(gridR, ['Tryk: tid til V_T- (min - maks.)', Eng(R.TPressMin, 's') + ' - ' +
      Eng(R.TPressMax, 's') + OkTxt(R.TPressMin >= I.TBounce * 0.999, '  OK', '  FOR KORT')]);
    GridRow(gridR, ['Slip: tid til V_T+ (min - maks.)', Eng(R.TReleaseMin, 's') + ' - ' +
      Eng(R.TReleaseMax, 's') + OkTxt(R.TReleaseMin >= I.TBounce * 0.999, '  OK', '  FOR KORT')]);
    GridRow(gridR, ['Kontaktstrøm (V_DD/R1031)', Eng(R.IPress, 'A')]);
    { fælles worst-case: R1031, R1032, C og V_DD ved de ugunstigste tærskler }
    RCWorstCase(I, R, FGlobalWC, WV, WP, WRl, WRs);
    if WP.OK then
      GridRow(gridR, ['Worst-case korteste trykketid', Eng(WP.Min, 's') +
        OkTxt(WP.Min >= I.TBounce * 0.999, '  OK', '  FOR KORT i værste hjørne') + '  (mest ' +
        WCDominantText(WV, WP) + ')']);
    if WRl.OK then
      GridRow(gridR, ['Worst-case korteste sliptid', Eng(WRl.Min, 's') +
        OkTxt(WRl.Min >= I.TBounce * 0.999, '  OK', '  FOR KORT i værste hjørne') + '  (mest ' +
        WCDominantText(WV, WRl) + ')']);
    GridRow(gridR, ['Udgangsskift i simuleringen', IntToStr(R.OutEdges) +
      OkTxt(R.OutEdges = 2, '  (ét skift pr. tryk og slip - OK)', '  (prel slipper igennem)')]);
    HLine(sRTp, 0, 1, (I.VTPMin + I.VTPMax) / 2);
    HLine(sRTn, 0, 1, (I.VTNMin + I.VTNMax) / 2);
  end
  else
  begin
    GridRow(gridR, ['R beregnet (effektiv)', Eng(R.RIdeal, 'Ω')]);
    GridRow(gridR, ['R1033 (' + ESeriesNames[I.Series] + ')', Eng(R.R, 'Ω')]);
    if I.RPuInt > 0 then
      GridRow(gridR, ['R1033 ∥ R_pu,int', Eng(R.REff, 'Ω')]);
    GridRow(gridR, ['Reset-tid', Eng(R.TResetAct, 's') + Format('  (%s %%)',
      [F2((R.TResetAct / I.TReset - 1) * 100, '+0.0;-0.0')])]);
    { fælles worst-case: R1033, C, V_DD og reset-tærsklen }
    RCWorstCase(I, R, FGlobalWC, WV, WP, WRl, WRs);
    if WRs.OK then
      GridRow(gridR, ['Worst-case reset-tid', WCLineText(WV, WRs, 's')]);
  end;
  TEnd := R.T[High(R.T)];
  TimeScale(TEnd, Fac, U);
  chR.BottomAxis.Title.Caption := 't [' + U + ']';
  if I.Mode = rcDebounce then
  begin
    HLine(sRTp, 0, TEnd * Fac, (I.VTPMin + I.VTPMax) / 2);
    HLine(sRTn, 0, TEnd * Fac, (I.VTNMin + I.VTNMax) / 2);
    SetScaled(sRVin, R.T, R.VIn, Fac);
  end
  else
    HLine(sRTp, 0, TEnd * Fac, I.VThReset);
  if I.Mode = rcDebounce then sRTp.Title := 'V_T+ (typ.)' else sRTp.Title := 'Reset-tærskel';
  sRTn.ShowInLegend := I.Mode = rcDebounce;
  sRVin.ShowInLegend := I.Mode = rcDebounce;
  SetScaled(sRVc, R.T, R.VC, Fac);
  SetScaled(sRVout, R.T, R.VOut, Fac);
end;

{ ================================================================ eksport }

procedure TMod10Frame.BuildSpice(N: TSpiceNetlist);
begin
  N.Comment(ModuleTitle);
  case FPages.ActivePageIndex of
    1: SpiceBus(N);
    2: SpiceLevel(N);
    3: SpiceRC(N);
  else
    SpiceI2C(N);
  end;
end;

procedure TMod10Frame.SpiceI2C(N: TSpiceNetlist);
var
  I: TI2CInput;
  TLow, TStop: Double;
begin
  if not FI.OK then
  begin
    N.Comment('I²C: ugyldige indtastninger - udeladt');
    Exit;
  end;
  I := FIIn;
  TLow := 200e-9;
  TStop := TLow + 6 * FI.Rp * I.CBus;
  N.Comment(Format('I²C-linje (%s): open-drain trækker lav til t = %s og slipper.',
    [I2CModeShort[I.Mode], FormatEng(TLow, 's')]));
  N.Comment(Format('Motor: t_r(30-70 %%) = %s med R_p = %s og C_b = %s.',
    [FormatEng(FI.TRiseActual, 's'), FormatEng(FI.Rp, 'Ω'), FormatEng(I.CBus, 'F')]));
  N.Line('VDD vdd 0 DC ' + FloatToStrDot(I.VDD, 6));
  N.Resistor('R1001', 'vdd', 'sda', FI.Rp, 'SDA pull-up');
  N.Capacitor('CBUS', 'sda', '0', I.CBus, 'buskapacitet');
  N.Line(Format('VCTL ctl 0 PULSE(1 0 %s 1n 1n 1 2)', [FormatSpice(TLow)]));
  N.Line('SOD sda 0 ctl 0 SOD');
  N.ModelLine(Format('.model SOD SW(Ron=%s Roff=1G Vt=0.5 Vh=0)',
    [FormatSpice(Max(FI.VOL / Max(FI.ILow, 1e-6) * 0.5, 0.1))]));
  N.AnalysisLine(Format('.tran %s %s 0 %s', [FormatSpice(TStop / 3000), FormatSpice(TStop),
    FormatSpice(TStop / 3000)]));
  N.AnalysisLine(Format('.meas tran t30 WHEN V(sda)=%s RISE=1', [FloatToStrDot(0.3 * I.VDD, 6)]));
  N.AnalysisLine(Format('.meas tran t70 WHEN V(sda)=%s RISE=1', [FloatToStrDot(0.7 * I.VDD, 6)]));
  N.AnalysisLine('.meas tran trise PARAM=''t70-t30''');
  N.Probe('V(sda)');
end;

procedure TMod10Frame.SpiceBus(N: TSpiceNetlist);
var
  I: TBusInput;
  RRx: Double;
begin
  if not FB.OK then
  begin
    N.Comment('Bus: ugyldige indtastninger - udeladt');
    Exit;
  end;
  I := FBIn;
  if I.Kind = bkRS485 then
  begin
    RRx := 24e3 / (I.Nodes * I.ULPerNode);
    N.Comment('RS-485 fail-safe i tomgang (ingen aktiv driver), .op.');
    N.Comment(Format('Motor: V(a,b) = %s V. Modtagerne er samlet som %s differentielt.',
      [FloatToStrDot(FB.VAB, 6), FormatEng(RRx, 'Ω')]));
    N.Line('VCC vcc 0 DC ' + FloatToStrDot(I.VCC, 6));
    N.Resistor('R1011', 'vcc', 'a', FB.Rb, 'fail-safe pull-up (A)');
    N.Resistor('R1012', 'b', '0', FB.Rb, 'fail-safe pull-down (B)');
    N.Resistor('R1013', 'a', 'b', FB.RT1, 'terminering, bias-ende');
    N.Resistor('R1014', 'a', 'b', I.Z0, 'terminering, fjern ende (kabelmodstand udeladt)');
    N.Resistor('RRX', 'a', 'b', RRx, Format('%s UL modtagere', [FloatToStrDot(I.Nodes * I.ULPerNode, 4)]));
    N.AnalysisLine('.op');
    N.Probe('V(a,b)');
  end
  else
  begin
    N.Comment('CAN delt terminering: common-mode-dæmpning (.ac).');
    N.Comment(Format('Motor: f_c = %s Hz (2 × %s Ω og %s F).', [FloatToStrDot(FB.FSplit, 6),
      FloatToStrDot(FB.RSplit, 6), FormatSpice(I.CSplit)]));
    N.Line('VCM cm 0 DC 0 AC 1');
    N.Line('VH cm canh DC 0');
    N.Line('VL cm canl DC 0');
    N.Resistor('R1015', 'canh', 'mid', FB.RSplit, 'delt terminering, CANH');
    N.Resistor('R1016', 'canl', 'mid', FB.RSplit, 'delt terminering, CANL');
    N.Capacitor('C1011', 'mid', '0', I.CSplit, 'split-kondensator');
    N.AnalysisLine(Format('.ac dec 50 %s %s', [FormatSpice(FB.FSplit / 100),
      FormatSpice(FB.FSplit * 100)]));
    N.Probe('V(mid)');
  end;
end;

procedure TMod10Frame.SpiceLevel(N: TSpiceNetlist);
var
  I: TLevelInput;
  Kp, TBit, TStop: Double;
begin
  if (not FL.OK) or IsNan(FL.RL) then
  begin
    N.Comment('Niveauskifter: ugyldige indtastninger - udeladt');
    Exit;
  end;
  I := FLIn;
  Kp := 1 / (Max(I.RDSon, 0.01) * (I.VDDL - I.VthMax));
  TBit := 1 / I.BitRate;
  TStop := 4 * TBit;
  N.Comment('Bidirektionel N-MOSFET-niveauskifter (gate på V_DD,L, kropsdiode S→D).');
  N.Comment(Format('Lav side drives open-drain med %s bit/s. Motor: t_r lav/høj = %s / %s.',
    [FormatEng(I.BitRate, 'bit/s'), FormatEng(FL.TRL, 's'), FormatEng(FL.TRH, 's')]));
  N.Line('VDDL vddl 0 DC ' + FloatToStrDot(I.VDDL, 6));
  N.Line('VDDH vddh 0 DC ' + FloatToStrDot(I.VDDH, 6));
  N.Resistor('R1021', 'vddl', 'lo', FL.RL, 'pull-up, lav side');
  N.Resistor('R1022', 'vddh', 'hi', FL.RH, 'pull-up, høj side');
  N.Capacitor('CLO', 'lo', '0', I.CL, 'kapacitet, lav side');
  N.Capacitor('CHI', 'hi', '0', I.CH, 'kapacitet, høj side');
  N.Line('M1021 hi vddl lo lo NLS L=1u W=1u');
  N.Line('DB1021 lo hi DBODY');
  N.ModelLine(Format('.model NLS NMOS(Level=1 Vto=%s Kp=%s)', [FloatToStrDot(I.VthMax, 6),
    FormatSpice(Kp)]));
  N.ModelLine('.model DBODY D(Is=1e-12 Cjo=5p)');
  N.Line(Format('VCTL ctl 0 PULSE(0 1 %s 1n 1n %s %s)', [FormatSpice(TBit / 2),
    FormatSpice(TBit), FormatSpice(2 * TBit)]));
  N.Line('SDRV lo 0 ctl 0 SOD');
  N.ModelLine(Format('.model SOD SW(Ron=%s Roff=1G Vt=0.5 Vh=0)',
    [FormatSpice(Max(I.VOLDrv / I.IOLDrv, 0.1))]));
  N.AnalysisLine(Format('.tran %s %s 0 %s', [FormatSpice(TStop / 4000), FormatSpice(TStop),
    FormatSpice(TStop / 4000)]));
  N.Probe('V(lo) V(hi)');
end;

procedure TMod10Frame.SpiceRC(N: TSpiceNetlist);
var
  I: TRCInput;
  k: Integer;
  S: string;
  t, TStop, TLast: Double;
  St: Boolean;
begin
  if not FR.OK then
  begin
    N.Comment('RC: ugyldige indtastninger - udeladt');
    Exit;
  end;
  I := FRIn;
  N.Line('VDD vdd 0 DC ' + FloatToStrDot(I.VDD, 6));
  if I.Mode = rcDebounce then
  begin
    N.Comment('RC-debounce med prellende kontakt (PWL) og Schmitt-inverter (kontakt med');
    N.Comment('hysterese: udgang lav over V_T+, høj under V_T-, typiske tærskler).');
    N.Comment(Format('Motor: tryk %s - %s, slip %s - %s til tærsklen; t_prel = %s.',
      [FormatEng(FR.TPressMin, 's'), FormatEng(FR.TPressMax, 's'), FormatEng(FR.TReleaseMin, 's'),
      FormatEng(FR.TReleaseMax, 's'), FormatEng(I.TBounce, 's')]));
    N.Resistor('R1031', 'vdd', 'sw', FR.R1, 'pull-up');
    N.Resistor('R1032', 'sw', 'c', FR.R2, 'serie til C');
    N.Capacitor('C1031', 'c', '0', FR.CE, 'debounce-C');
    S := 'VBNC ctl 0 PWL(0 0';
    St := False;
    TLast := 0;
    for k := 0 to High(FR.BounceT) do
    begin
      t := FR.BounceT[k];
      if FR.BounceClosed[k] = St then Continue;
      if t > TLast then S := S + Format(' %s %s', [FormatSpice(t), OkTxt(St, '1', '0')]);
      S := S + Format(' %s %s', [FormatSpice(t + 1e-6), OkTxt(FR.BounceClosed[k], '1', '0')]);
      TLast := t + 1e-6;
      St := FR.BounceClosed[k];
    end;
    S := S + ')';
    N.Line(S);
    N.Line('SKEY sw 0 ctl 0 SKEY');
    N.ModelLine('.model SKEY SW(Ron=0.05 Roff=1G Vt=0.5 Vh=0)');
    N.Line('SSCH out 0 c 0 SSCH');
    N.ModelLine(Format('.model SSCH SW(Ron=10 Roff=1G Vt=%s Vh=%s)',
      [FloatToStrDot((I.VTPMin + I.VTPMax + I.VTNMin + I.VTNMax) / 4, 6),
      FloatToStrDot(((I.VTPMin + I.VTPMax) - (I.VTNMin + I.VTNMax)) / 4, 6)]));
    N.Resistor('ROUT', 'vdd', 'out', 10e3, 'Schmitt-udgang (adfærdsmodel, inverterende)');
    N.Line(Format('.ic V(c)=%s', [FloatToStrDot(I.VDD, 6)]));
    TStop := FR.T[High(FR.T)];
    N.AnalysisLine(Format('.tran %s %s 0 %s uic', [FormatSpice(TStop / 4000), FormatSpice(TStop),
      FormatSpice(TStop / 4000)]));
    N.Probe('V(sw) V(c) V(out)');
  end
  else
  begin
    N.Comment(Format('RC-reset: motor t_reset = %s til V_th = %s V.', [FormatEng(FR.TResetAct, 's'),
      FloatToStrDot(I.VThReset, 4)]));
    N.Resistor('R1033', 'vdd', 'rst', FR.R, 'reset-R');
    if I.RPuInt > 0 then N.Resistor('RPUINT', 'vdd', 'rst', I.RPuInt, 'intern pull-up');
    N.Capacitor('C1032', 'rst', '0', FR.CE, 'reset-C');
    N.Line('D1031 rst vdd DRST');
    N.ModelLine('.model DRST D(Is=1e-9)');
    N.Line('.ic V(rst)=0');
    TStop := FR.T[High(FR.T)];
    N.AnalysisLine(Format('.tran %s %s 0 %s uic', [FormatSpice(TStop / 3000), FormatSpice(TStop),
      FormatSpice(TStop / 3000)]));
    N.AnalysisLine(Format('.meas tran treset WHEN V(rst)=%s RISE=1', [FloatToStrDot(I.VThReset, 6)]));
    N.Probe('V(rst)');
  end;
end;

procedure TMod10Frame.BuildBOM(var L: TBOMList);
var
  Grp: string;
  RS: Double;
begin
  if FI.OK then
  begin
    Grp := 'I²C';
    BOMAdd(L, 'R1001', 'Modstand', FormatEng(FI.Rp, 'Ω', 4), FI.Rp, ESeriesNames[FIIn.Series],
      '0402', 'SDA pull-up (' + I2CModeShort[FIIn.Mode] + ')', Grp);
    BOMAdd(L, 'R1002', 'Modstand', FormatEng(FI.Rp, 'Ω', 4), FI.Rp, ESeriesNames[FIIn.Series],
      '0402', 'SCL pull-up (' + I2CModeShort[FIIn.Mode] + ')', Grp);
  end;
  if FB.OK then
  begin
    if FBIn.Kind = bkRS485 then
    begin
      Grp := 'RS-485';
      BOMAdd(L, 'R1011', 'Modstand', FormatEng(FB.Rb, 'Ω', 4), FB.Rb, ESeriesNames[FBIn.Series],
        '0603', 'Fail-safe pull-up A til V_CC', Grp);
      BOMAdd(L, 'R1012', 'Modstand', FormatEng(FB.Rb, 'Ω', 4), FB.Rb, ESeriesNames[FBIn.Series],
        '0603', 'Fail-safe pull-down B til GND', Grp);
      BOMAdd(L, 'R1013', 'Modstand', FormatEng(FB.RT1, 'Ω', 4), FB.RT1, ESeriesNames[FBIn.Series],
        '1206', 'Terminering i bias-enden', Grp);
      BOMAdd(L, 'R1014', 'Modstand', FormatEng(FBIn.Z0, 'Ω', 4), FBIn.Z0, '1%', '1206',
        'Terminering i fjern ende', Grp);
    end
    else
    begin
      Grp := 'CAN';
      RS := ENearest(FB.RSplit, esE96);
      BOMAdd(L, 'R1015', 'Modstand', FormatEng(RS, 'Ω', 4), RS, 'E96', '1206',
        'Delt terminering, CANH', Grp);
      BOMAdd(L, 'R1016', 'Modstand', FormatEng(RS, 'Ω', 4), RS, 'E96', '1206',
        'Delt terminering, CANL', Grp);
      BOMAdd(L, 'C1011', 'Kondensator', FormatEng(FBIn.CSplit, 'F', 3), FBIn.CSplit, '10%',
        '0603', 'Split-kondensator (X7R)', Grp);
    end;
  end;
  if FL.OK and not IsNan(FL.RL) then
  begin
    Grp := 'Niveauskifter';
    BOMAdd(L, 'Q1021', 'N-MOSFET', 'BSS138', 0, '', 'SOT-23',
      Format('V_th ≤ %s V, R_DS(on) ≤ %s Ω', [FloatToStrDot(FLIn.VthMax, 3),
      FloatToStrDot(FLIn.RDSon, 3)]), Grp);
    BOMAdd(L, 'R1021', 'Modstand', FormatEng(FL.RL, 'Ω', 4), FL.RL, ESeriesNames[FLIn.Series],
      '0402', 'Pull-up lav side', Grp);
    BOMAdd(L, 'R1022', 'Modstand', FormatEng(FL.RH, 'Ω', 4), FL.RH, ESeriesNames[FLIn.Series],
      '0402', 'Pull-up høj side', Grp);
  end;
  if FR.OK then
  begin
    if FRIn.Mode = rcDebounce then
    begin
      Grp := 'Debounce';
      BOMAdd(L, 'R1031', 'Modstand', FormatEng(FR.R1, 'Ω', 4), FR.R1, ESeriesNames[FRIn.Series],
        '0603', 'Pull-up til kontakt', Grp);
      BOMAdd(L, 'R1032', 'Modstand', FormatEng(FR.R2, 'Ω', 4), FR.R2, ESeriesNames[FRIn.Series],
        '0603', 'Serie-R til debounce-C', Grp);
      BOMAdd(L, 'C1031', 'Kondensator', FormatEng(FR.CE, 'F', 3), FR.CE, ESeriesNames[FRIn.Series],
        '0603', 'Debounce-C (X7R)', Grp);
      BOMAdd(L, 'U1031', 'IC', '74HC1G14', 0, '', 'SOT-353', 'Schmitt-trigger-inverter', Grp);
    end
    else
    begin
      Grp := 'RC-reset';
      BOMAdd(L, 'R1033', 'Modstand', FormatEng(FR.R, 'Ω', 4), FR.R, ESeriesNames[FRIn.Series],
        '0603', 'Reset-R', Grp);
      BOMAdd(L, 'C1032', 'Kondensator', FormatEng(FR.CE, 'F', 3), FR.CE, ESeriesNames[FRIn.Series],
        '0603', 'Reset-C', Grp);
      BOMAdd(L, 'D1031', 'Diode', '1N4148', 0, '', 'SOD-323', 'Afladning af reset-C', Grp);
    end;
  end;
end;

procedure TMod10Frame.BuildCHeader(H: TCHeaderWriter);
begin
  H.Section(ModuleTitle);
  if FI.OK then
  begin
    H.DefineFloat('EE_DIO_I2C_BUS_HZ', I2CFreq[FIIn.Mode]);
    H.DefineFloat('EE_DIO_I2C_RP_OHM', FI.Rp, 'R1001/R1002');
    H.DefineFloat('EE_DIO_I2C_RP_MIN_OHM', FI.RpMin);
    H.DefineFloat('EE_DIO_I2C_RP_MAX_OHM', FI.RpMax);
    H.DefineFloat('EE_DIO_I2C_TRISE_S', FI.TRiseActual);
    H.DefineFloat('EE_DIO_I2C_CBUS_F', FIIn.CBus);
  end;
  if FB.OK then
  begin
    H.DefineFloat('EE_DIO_BUS_BAUD', FBIn.Baud);
    H.DefineFloat('EE_DIO_BUS_LEN_MAX_M', FB.LMax);
    if FBIn.Kind = bkRS485 then
    begin
      H.DefineFloat('EE_DIO_RS485_RBIAS_OHM', FB.Rb, 'R1011/R1012');
      H.DefineFloat('EE_DIO_RS485_RTERM_BIAS_OHM', FB.RT1, 'R1013');
      H.DefineFloat('EE_DIO_RS485_VAB_IDLE_V', FB.VAB);
      H.DefineFloat('EE_DIO_RS485_UNIT_LOADS', FB.ULTotal);
    end
    else
    begin
      H.DefineFloat('EE_DIO_CAN_SAMPLE_POINT', FBIn.SamplePoint);
      H.DefineInt('EE_DIO_CAN_NODES_MAX', FB.NMaxCAN);
    end;
  end;
  if FL.OK then
  begin
    H.DefineFloat('EE_DIO_LVL_NMH_V', FL.NMH);
    H.DefineFloat('EE_DIO_LVL_NML_V', FL.NML);
    H.DefineInt('EE_DIO_LVL_COMPATIBLE', Ord(FL.Compatible));
    if not IsNan(FL.RL) then
      H.DefineFloat('EE_DIO_LVL_SHIFT_BITRATE_MAX', FL.BitRateMax);
  end;
  if FR.OK then
  begin
    if FRIn.Mode = rcDebounce then
    begin
      H.DefineFloat('EE_DIO_DEBOUNCE_PRESS_MIN_S', FR.TPressMin);
      H.DefineFloat('EE_DIO_DEBOUNCE_RELEASE_MIN_S', FR.TReleaseMin);
      H.DefineFloat('EE_DIO_DEBOUNCE_SETTLE_MAX_S', Max(FR.TPressMax, FR.TReleaseMax),
        'vent så længe i firmware efter flanke');
    end
    else
      H.DefineFloat('EE_DIO_RESET_DELAY_S', FR.TResetAct);
  end;
end;

{ ============================================================ tilstand }

procedure TMod10Frame.SaveState(Obj: TJSONObject);
var
  i: Integer;
  C: TControl;
begin
  inherited SaveState(Obj);
  for i := 0 to High(FState) do
  begin
    C := FState[i].Ctl;
    if C is TEngEdit then Obj.Add(FState[i].Key, TEngEdit(C).Text)
    else if C is TComboBox then Obj.Add(FState[i].Key, TComboBox(C).ItemIndex)
    else if C is TCheckBox then Obj.Add(FState[i].Key, TCheckBox(C).Checked)
    else if C is TSpinEdit then Obj.Add(FState[i].Key, TSpinEdit(C).Value);
  end;
  Obj.Add('page', FPages.ActivePageIndex);
end;

procedure TMod10Frame.LoadState(Obj: TJSONObject);
var
  i, U: Integer;
  C: TControl;
  K: string;
begin
  if Obj = nil then Exit;
  FUpdating := True;
  try
    for i := 0 to High(FState) do
    begin
      C := FState[i].Ctl;
      K := FState[i].Key;
      if Obj.Find(K) = nil then Continue;
      if C is TEngEdit then TEngEdit(C).Text := JSONGetStr(Obj, K, TEngEdit(C).Text)
      else if C is TComboBox then
      begin
        U := JSONGetInt(Obj, K, TComboBox(C).ItemIndex);
        if (U >= 0) and (U < TComboBox(C).Items.Count) then TComboBox(C).ItemIndex := U;
      end
      else if C is TCheckBox then TCheckBox(C).Checked := JSONGetBool(Obj, K, TCheckBox(C).Checked)
      else if C is TSpinEdit then TSpinEdit(C).Value := JSONGetInt(Obj, K, TSpinEdit(C).Value);
    end;
    FPages.ActivePageIndex := EnsureRange(JSONGetInt(Obj, 'page', 0), 0, FPages.PageCount - 1);
  finally
    FUpdating := False;
  end;
  UpdateVisibility;
  Recalculate;
end;

procedure TMod10Frame.ResetToDefaults;
var
  I: TI2CInput;
  B: TBusInput;
  L: TLevelInput;
  R: TRCInput;

  function Ser(Def: TESeries): Integer;
  begin
    if FGlobalSeries = esExact then Result := Ord(Def) else Result := Ord(FGlobalSeries);
  end;

begin
  I := DefaultI2C; B := DefaultBus; L := DefaultLevel; R := DefaultRC;
  FUpdating := True;
  try
    cbIMode.ItemIndex := Ord(I.Mode); edIVdd.SetValue(I.VDD); edICb.SetValue(I.CBus);
    edIVol.SetValue(I.VOL); edIIol.SetValue(I.IOL); edITr.SetValue(I.TRise);
    cbISer.ItemIndex := Ser(I.Series);
    cbBKind.ItemIndex := Ord(B.Kind); edBZ0.SetValue(B.Z0); edBVcc.SetValue(B.VCC);
    edBVfs.SetValue(B.VFailSafe); spBNodes.Value := B.Nodes; cbBUL.ItemIndex := 0;
    edBBaud.SetValue(B.Baud); edBLen.SetValue(B.Length); edBVf.SetValue(B.VF);
    edBTr.SetValue(B.TRiseDrv); edBTloop.SetValue(B.TLoop); edBSP.SetValue(B.SamplePoint);
    edBRdiff.SetValue(B.RDiffNode); edBCsplit.SetValue(B.CSplit); cbBSer.ItemIndex := Ser(B.Series);
    cbLDrv.ItemIndex := 3; edLDVdd.SetValue(L.Drv.VDD); edLDVoh.SetValue(L.Drv.VOH);
    edLDVol.SetValue(L.Drv.VOL);
    cbLRx.ItemIndex := 6; edLRVih.SetValue(L.Rx.VIH); edLRVil.SetValue(L.Rx.VIL);
    edLRVmax.SetValue(L.Rx.VInMax);
    edLVddL.SetValue(L.VDDL); edLVddH.SetValue(L.VDDH); edLVth.SetValue(L.VthMax);
    edLRds.SetValue(L.RDSon); edLCL.SetValue(L.CL); edLCH.SetValue(L.CH);
    edLBR.SetValue(L.BitRate); edLRise.SetValue(L.RiseFrac); edLIol.SetValue(L.IOLDrv);
    edLVol.SetValue(L.VOLDrv); cbLSer.ItemIndex := Ser(L.Series);
    cbRMode.ItemIndex := Ord(R.Mode); edRVdd.SetValue(R.VDD); edRVtpMin.SetValue(R.VTPMin);
    edRVtpMax.SetValue(R.VTPMax); edRVtnMin.SetValue(R.VTNMin); edRVtnMax.SetValue(R.VTNMax);
    edRC.SetValue(R.C); edRTb.SetValue(R.TBounce); edRTr.SetValue(R.TReset);
    edRVth.SetValue(R.VThReset); edRRpu.SetValue(R.RPuInt); cbRSer.ItemIndex := Ord(R.Series);
  finally
    FUpdating := False;
  end;
  UpdateVisibility;
  Recalculate;
end;

procedure TMod10Frame.SetGlobalWorstCase(const S: TWCSettings);
var
  WCChanged: Boolean;
begin
  WCChanged := not CompareMem(@S, @FGlobalWC, SizeOf(TWCSettings));
  inherited SetGlobalWorstCase(S);
  if WCChanged and (FTimer <> nil) then
  begin
    FTimer.Enabled := False;
    FTimer.Enabled := True;
  end;
end;

end.
