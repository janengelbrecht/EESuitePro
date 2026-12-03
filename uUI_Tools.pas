{ ============================================================================
  EE-Suite Pro  -  uUI_Tools.pas
  Værktøjer-fanen: hurtigberegnere til hverdagsopgaver ("Quick Bench").
  Al beregning ligger i uEngine_Tools (og uCore_ESeries for E-serierne).

  Underfaner:
    1. Enheder ............... SI-parser, præfikstabel, E-serie-syntese,
                                AWG <-> mm²/diameter, dBm/W/V ved Z0
    2. dB ..................... forhold, dB <-> lineær, summering, niveauer
    3. Y-Δ & dæmpningsled ..... komplekse Y <-> Δ, Pi/T/bridged-T/L-led
    4. Spændingsdeler ......... n modstande med belastning + 2-R-optimering
    5. Strømdeler ............. n parallelle grene
    6. RC-attenuator .......... frekvenskompenseret n-trins deler
    7. Effekttab & køling ..... lineær regulator / MOSFET / effekt, køleplade
    8. Batterilevetid ......... to-tilstands hurtigestimat
    9. RC-tid & NE555 ......... tid til tærskel, Schmitt-oscillator, 555
   10. Kabelfald .............. ΔV for Cu/Al, mindste tværsnit
   11. Passive filtre ......... RC, RL og LC med Bode-plot
   12. Feedback-deler ......... regulatorens R1/R2 i E-serie med worst-case
                                (V_ref-tolerance, R-tolerance + TK·ΔT, I_FB)
  ============================================================================ }
unit uUI_Tools;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Types, Controls, StdCtrls, ExtCtrls, ComCtrls, Forms, Graphics,
  Grids, Spin, fpjson, uComplex,
  TAGraph, TASeries, TATypes, TAChartUtils,
  uCore_UnitParser, uCore_ESeries, uCore_Export, uCore_WorstCase, uUI_ModuleBase,
  uEngine_Tools;

type
  TToolStateItem = record
    Key: string;
    Ctl: TControl;
  end;

  TToolsFrame = class(TEEModuleFrame)
  private
    FPages: TPageControl;
    FTimer: TTimer;
    FUpdating: Boolean;
    FState: array of TToolStateItem;
    { 1. enheder }
    edValue, edLocked, edAWG, edPVal, edPZ0: TEngEdit;
    cbKind, cbSeries, cbMode, cbAWGMode, cbPUnit, cbPZ0: TComboBox;
    lblParsed: TLabel;
    gridOut, gridAll, gridAWG: TStringGrid;
    { 2. dB }
    edDP1, edDP2, edDV1, edDV2, edDdB, edDLvl, edDZ0, edDVfs, edDCar, edDSpur: TEngEdit;
    edDLevels: TEdit;
    cbDUnit: TComboBox;
    gridD: TStringGrid;
    { 3. netværk }
    cbYDir, cbPdKind, cbPdSer: TComboBox;
    edY: array[0..5] of TEngEdit;
    edPdA, edPdZin, edPdZout, edPdPin: TEngEdit;
    gridN: TStringGrid;
    { 4. spændingsdeler }
    edVVin, edVOut, edVRtot: TEngEdit;
    spVCnt: TSpinEdit;
    gridVIn, gridV: TStringGrid;
    cbVSer: TComboBox;
    chV: TChart;
    sVLoad, sVNoLoad: TLineSeries;
    { 5. strømdeler }
    cbIMode: TComboBox;
    edIVal: TEngEdit;
    spICnt: TSpinEdit;
    gridIIn, gridI: TStringGrid;
    chI: TChart;
    sIBar: TBarSeries;
    { 6. RC-attenuator }
    spACnt: TSpinEdit;
    gridAIn, gridA: TStringGrid;
    edACin, edATau, edATrim: TEngEdit;
    cbASer: TComboBox;
    chA: TChart;
    sAAct, sAUnder, sAOver: TLineSeries;
    { 7. termik }
    cbTKind: TComboBox;
    edTVin, edTVout, edTIL, edTIQ, edTIrms, edTRds, edTAlpha, edTP, edTTA, edTRjc, edTRcs, edTRsa,
      edTRja, edTTjm: TEngEdit;
    gridT: TStringGrid;
    chT: TChart;
    sTHS, sTNoHS, sTMax, sTOp: TLineSeries;
    { 8. batteri }
    cbBChem: TComboBox;
    edBCap, edBDer, edBIa, edBTa, edBIs, edBTs: TEngEdit;
    lblBNote: TLabel;
    gridB: TStringGrid;
    { 9. RC og 555 }
    edRR, edRC, edRVcc, edRV0, edRVth, edRVtp, edRVtn: TEngEdit;
    cbNMode, cbNSer: TComboBox;
    edNF, edND, edNT, edNC, edNVcc: TEngEdit;
    gridR: TStringGrid;
    chR, chN: TChart;
    sRVc, sRTh, sRTp, sRTn, sNVc, sNOut: TLineSeries;
    { 10. kabel }
    cbCMat, cbCSys, cbCAMode, cbCAWG, cbCDMode: TComboBox;
    edCT, edCLen, edCI, edCArea, edCVs, edCDv: TEngEdit;
    gridC: TStringGrid;
    { 11. filtre }
    cbFKind, cbFRSer, cbFCSer, cbFLSer: TComboBox;
    edFFc, edFQ, edFFix: TEngEdit;
    lblFFix: TLabel;
    gridF: TStringGrid;
    chFM, chFP: TChart;
    sFMI, sFMA, sFPI, sFPA: TLineSeries;
    { 12. feedback-deler }
    edFBVout, edFBVref, edFBVrefTol, edFBIfb, edFBIdiv, edFBR2, edFBTol, edFBTC, edFBdT,
      edFBReq, edFBR1o, edFBR2o: TEngEdit;
    cbFBMode, cbFBSer: TComboBox;
    chkFBGlobal: TCheckBox;
    gridFB, gridFBK: TStringGrid;
    chFB: TChart;
    sFBMax, sFBMin, sFBNom, sFBHi, sFBLo: TLineSeries;

    procedure Reg(const Key: string; C: TControl);
    function MakeLeft(Tab: TTabSheet): TPanel;
    function RightPanel(Tab: TTabSheet): TPanel;
    function MakeResGrid(AParent: TWinControl; AAlign: TAlign; AHeight: Integer;
      const Heads: array of string; const Widths: array of Integer): TStringGrid;
    function MakeInGrid(AParent: TWinControl; const Heads: array of string;
      const Widths: array of Integer): TStringGrid;
    function AddChart(AParent: TWinControl; AAlign: TAlign; AHeight: Integer;
      const ATitle, XT, YT: string; LogX: Boolean): TChart;
    procedure BuildUnitsTab(Tab: TTabSheet);
    procedure BuildDBTab(Tab: TTabSheet);
    procedure BuildNetTab(Tab: TTabSheet);
    procedure BuildVDivTab(Tab: TTabSheet);
    procedure BuildIDivTab(Tab: TTabSheet);
    procedure BuildRCAttTab(Tab: TTabSheet);
    procedure BuildThermTab(Tab: TTabSheet);
    procedure BuildBattTab(Tab: TTabSheet);
    procedure BuildRCTab(Tab: TTabSheet);
    procedure BuildCableTab(Tab: TTabSheet);
    procedure BuildFilterTab(Tab: TTabSheet);
    procedure BuildFBTab(Tab: TTabSheet);
    procedure SetRows(G: TStringGrid; N: Integer; const Defaults: array of string);
    procedure InputChanged(Sender: TObject);
    procedure GridEdited(Sender: TObject; ACol, ARow: Integer; const Value: string);
    procedure CountChanged(Sender: TObject);
    procedure ChemChanged(Sender: TObject);
    procedure TimerFired(Sender: TObject);
    procedure UpdateVisibility;
    procedure Recalculate;
    procedure CalcUnits;
    procedure CalcDB;
    procedure CalcNet;
    procedure CalcVDiv;
    procedure CalcIDiv;
    procedure CalcRCAtt;
    procedure CalcTherm;
    procedure CalcBatt;
    procedure CalcRC;
    procedure CalcCable;
    procedure CalcFilter;
    procedure CalcFB;
    procedure SaveGrid(Obj: TJSONObject; const Key: string; G: TStringGrid; NCols: Integer);
    procedure LoadGrid(Obj: TJSONObject; const Key: string; G: TStringGrid; NCols: Integer;
      Spin: TSpinEdit);
  public
    constructor Create(AOwner: TComponent); override;
    function ModuleID: string; override;
    function ModuleTitle: string; override;
    procedure SaveState(Obj: TJSONObject); override;
    procedure LoadState(Obj: TJSONObject); override;
    procedure ResetToDefaults; override;
    procedure SetGlobalWorstCase(const S: TWCSettings); override;
    procedure SetGlobalESeries(S: TESeries); override;
  end;

implementation

const
  clA = TColor($00C06000);
  clB = TColor($000060E0);
  clC = TColor($00009000);
  clD = TColor($00808080);
  clE = TColor($00A000A0);
  KindUnits: array[TComponentKind] of string = (#$CE#$A9, 'F', 'H');
  Z0Items: array[0..3] of string = ('50 Ω', '75 Ω', '600 Ω', 'Brugerdefineret');
  Z0Vals: array[0..2] of Double = (50, 75, 600);
  AWGModeItems: array[0..2] of string = ('AWG-nummer', 'Tværsnit [m²]', 'Diameter [m]');
  VDivDefaults: array[0..1] of string = ('10k', '');
  IDivDefaults: array[0..0] of string = ('1k');
  RCAttDefaults: array[0..1] of string = ('1Meg', '0');
  PrefixNames: array[0..9] of string = ('femto (f)', 'piko (p)', 'nano (n)', 'mikro (µ)',
    'milli (m)', '(ingen)', 'kilo (k)', 'mega (M)', 'giga (G)', 'tera (T)');
  PrefixExp: array[0..9] of Integer = (-15, -12, -9, -6, -3, 0, 3, 6, 9, 12);

{ ----------------------------------------------------------------- hjælp }

function Fin(const X: Double): Boolean; inline;
begin
  Result := not (IsNan(X) or IsInfinite(X));
end;

function Pos0(const X: Double): Boolean; inline;
begin
  Result := Fin(X) and (X > 0);
end;

function SafeLog10Ex(const X: Double): Double;
begin
  if IsNan(X) then Exit(NaN);
  if X <= 0 then Exit(NegInfinity);
  if IsInfinite(X) then Exit(Infinity);
  Result := Log10(X);
end;

function IfS(B: Boolean; const A, C: string): string;
begin
  if B then Result := A else Result := C;
end;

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

function DBs(const V: Double; Dec: Integer = 2): string;
begin
  if IsNan(V) then Exit('—');
  if IsInfinite(V) then
  begin
    if V > 0 then Exit('∞ dB') else Exit('-∞ dB');
  end;
  if Abs(V) > 999 then Exit('> 999 dB');
  Result := FloatToFixDot(V, Dec) + ' dB';
end;

procedure GridClear(G: TStringGrid);
begin
  G.RowCount := G.FixedRows;
end;

procedure GridRow(G: TStringGrid; const Cells: array of string);
var
  k: Integer;
begin
  G.RowCount := G.RowCount + 1;
  for k := 0 to G.ColCount - 1 do
    if k <= High(Cells) then G.Cells[k, G.RowCount - 1] := Cells[k]
    else G.Cells[k, G.RowCount - 1] := '';
end;

procedure GridHead(G: TStringGrid; const T: string);
begin
  GridRow(G, ['— ' + T + ' —']);
end;

function SeriesFromCombo(C: TComboBox): TESeries;
begin
  Result := TESeries(EnsureRange(C.ItemIndex, Ord(esE6), Ord(esExact)));
end;

function CellVal(G: TStringGrid; ACol, ARow: Integer; const Def: Double): Double;
begin
  if not ParseEng(Trim(G.Cells[ACol, ARow]), Result) then Result := Def;
end;

procedure SetXYs(S: TLineSeries; const X, Y: array of Double; XFac, YFac: Double);
var
  k, N: Integer;
begin
  S.BeginUpdate;
  try
    S.Clear;
    N := Min(Length(X), Length(Y));
    for k := 0 to N - 1 do
      if not (IsNan(Y[k]) or IsInfinite(Y[k]) or IsNan(X[k]) or IsInfinite(X[k])) then
        S.AddXY(X[k] * XFac, Y[k] * YFac);
  finally
    S.EndUpdate;
  end;
end;

procedure TimeScale(TEnd: Double; out Fac: Double; out U: string);
begin
  if TEnd < 2e-6 then begin Fac := 1e9; U := 'ns'; end
  else if TEnd < 2e-3 then begin Fac := 1e6; U := 'µs'; end
  else if TEnd < 2 then begin Fac := 1e3; U := 'ms'; end
  else begin Fac := 1; U := 's'; end;
end;

function AWGItems: TStringArray;
var
  k: Integer;
begin
  Result := nil;
  SetLength(Result, AWGMax - AWGMin + 1);
  for k := AWGMin to AWGMax do Result[k - AWGMin] := 'AWG ' + AWGName(k);
end;

function PUnitItems: TStringArray;
var
  U: TPowerUnit;
begin
  Result := nil;
  SetLength(Result, Ord(High(TPowerUnit)) + 1);
  for U := Low(TPowerUnit) to High(TPowerUnit) do Result[Ord(U)] := PowerUnitNames[U];
end;

function LUnitItems: TStringArray;
var
  U: TLevelUnit;
begin
  Result := nil;
  SetLength(Result, Ord(High(TLevelUnit)) + 1);
  for U := Low(TLevelUnit) to High(TLevelUnit) do Result[Ord(U)] := LevelUnitNames[U];
end;

function PowerUnitStr(U: TPowerUnit; const V: Double): string;
begin
  case U of
    puW, puMW: if U = puW then Result := Eng(V, 'W', 5) else Result := F2(V, '0.#####') + ' mW';
    puVrms, puVpk, puVpp: Result := Eng(V, 'V', 5);
  else
    Result := DBs(V, 3);
  end;
end;

{ ============================================================= TToolsFrame == }

constructor TToolsFrame.Create(AOwner: TComponent);
const
  Captions: array[0..11] of string = ('Enheder', 'dB', 'Y-Δ && dæmpningsled', 'Spændingsdeler',
    'Strømdeler', 'RC-attenuator', 'Effekttab && køling', 'Batterilevetid', 'RC-tid && NE555',
    'Kabelfald', 'Passive filtre', 'Feedback-deler');
var
  T: array[0..11] of TTabSheet;
  k: Integer;
begin
  inherited Create(AOwner);
  FUpdating := True;
  FPages := TPageControl.Create(Self);
  FPages.Parent := Self;
  FPages.Align := alClient;
  for k := 0 to 11 do
  begin
    T[k] := FPages.AddTabSheet;
    T[k].Caption := Captions[k];
  end;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 250;
  FTimer.OnTimer := @TimerFired;
  BuildUnitsTab(T[0]);
  BuildDBTab(T[1]);
  BuildNetTab(T[2]);
  BuildVDivTab(T[3]);
  BuildIDivTab(T[4]);
  BuildRCAttTab(T[5]);
  BuildThermTab(T[6]);
  BuildBattTab(T[7]);
  BuildRCTab(T[8]);
  BuildCableTab(T[9]);
  BuildFilterTab(T[10]);
  BuildFBTab(T[11]);
  FPages.ActivePageIndex := 0;
  FUpdating := False;
  UpdateVisibility;
  Recalculate;
end;

function TToolsFrame.ModuleID: string;
begin
  Result := 'tools_eseries';
end;

function TToolsFrame.ModuleTitle: string;
begin
  Result := 'Værktøjer: hurtigberegnere';
end;

procedure TToolsFrame.Reg(const Key: string; C: TControl);
begin
  SetLength(FState, Length(FState) + 1);
  FState[High(FState)].Key := Key;
  FState[High(FState)].Ctl := C;
end;

function TToolsFrame.MakeLeft(Tab: TTabSheet): TPanel;
var
  Spl: TSplitter;
  Box: TScrollBox;
begin
  Result := MakeScrollColumn(Self, Tab, Px(370), Box);
  Spl := TSplitter.Create(Self);
  Spl.Parent := Tab;
  Spl.Align := alLeft;
  Spl.Left := Box.Left + Box.Width + 1;
  Spl.Width := Px(5);
end;

function TToolsFrame.RightPanel(Tab: TTabSheet): TPanel;
begin
  Result := TPanel.Create(Self);
  Result.Parent := Tab;
  Result.Align := alClient;
  Result.BevelOuter := bvNone;
  Result.Caption := '';
end;

function TToolsFrame.MakeResGrid(AParent: TWinControl; AAlign: TAlign; AHeight: Integer;
  const Heads: array of string; const Widths: array of Integer): TStringGrid;
var
  k: Integer;
begin
  Result := TStringGrid.Create(Self);
  Result.Parent := AParent;
  Result.Align := AAlign;
  if AHeight > 0 then
  begin
    if AAlign in [alLeft, alRight] then Result.Width := AHeight else Result.Height := AHeight;
  end;
  Result.FixedCols := 0;
  Result.FixedRows := 1;
  Result.RowCount := 1;
  Result.ColCount := Length(Heads);
  Result.DefaultRowHeight := Px(22);
  Result.Options := Result.Options + [goColSizing, goRowSelect, goThumbTracking] - [goRangeSelect];
  for k := 0 to High(Heads) do
  begin
    Result.Cells[k, 0] := Heads[k];
    if k <= High(Widths) then Result.ColWidths[k] := Px(Widths[k]);
  end;
end;

function TToolsFrame.MakeInGrid(AParent: TWinControl; const Heads: array of string;
  const Widths: array of Integer): TStringGrid;
var
  k: Integer;
begin
  Result := TStringGrid.Create(Self);
  Result.FixedCols := 1;
  Result.FixedRows := 1;
  Result.ColCount := Length(Heads);
  Result.RowCount := 2;
  Result.DefaultRowHeight := Px(22);
  Result.Options := Result.Options + [goEditing, goTabs, goThumbTracking] - [goRangeSelect];
  for k := 0 to High(Heads) do
  begin
    Result.Cells[k, 0] := Heads[k];
    if k <= High(Widths) then Result.ColWidths[k] := Px(Widths[k]);
  end;
  Result.BorderSpacing.Around := Px(4);
  StackTop(Result, AParent, Px(22) * 7 + Px(6));
  Result.OnSetEditText := @GridEdited;
end;

function TToolsFrame.AddChart(AParent: TWinControl; AAlign: TAlign; AHeight: Integer;
  const ATitle, XT, YT: string; LogX: Boolean): TChart;
var
  Spl: TSplitter;
begin
  Result := MakeChart(Self, AParent, ATitle, XT, YT, LogX);
  if not LogX then
  begin
    Result.BottomAxis.Intervals.MinLength := Px(60);
    Result.BottomAxis.Intervals.MaxLength := Px(140);
  end;
  if AAlign <> alClient then
  begin
    Result.Align := AAlign;
    Result.Height := AHeight;
    Spl := TSplitter.Create(Self);
    Spl.Parent := AParent;
    Spl.Align := AAlign;
    if AAlign = alBottom then Spl.Top := Result.Top - 1 else Spl.Top := Result.Top + Result.Height + 1;
    Spl.Height := Px(5);
  end;
end;

procedure TToolsFrame.SetRows(G: TStringGrid; N: Integer; const Defaults: array of string);
var
  r, c, Old: Integer;
  Empty: Boolean;
begin
  Old := G.RowCount - 1;
  G.RowCount := N + 1;
  for r := 1 to N do
  begin
    G.Cells[0, r] := IntToStr(r);
    Empty := True;
    for c := 1 to G.ColCount - 1 do
      if Trim(G.Cells[c, r]) <> '' then Empty := False;
    if (r > Old) or Empty then
      for c := 1 to G.ColCount - 1 do
        if c - 1 <= High(Defaults) then G.Cells[c, r] := Defaults[c - 1]
        else G.Cells[c, r] := '';
  end;
end;

{ ------------------------------------------------------------- 1. enheder }

procedure TToolsFrame.BuildUnitsTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  k: Integer;
begin
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Enhedsparser && E-serie-syntese');
  edValue := MakeEngEdit(G, 'Målværdi', '', 12345, @InputChanged);
  edValue.Text := '12k345';
  lblParsed := MakeInfoLabel(G, '');
  lblParsed.Font.Color := clWindowText;
  cbKind := MakeCombo(G, 'Komponenttype', ['Modstand', 'Kondensator', 'Spole'], 0, @InputChanged);
  cbSeries := MakeCombo(G, 'E-serie', ESeriesItems(False), Ord(esE24), @InputChanged);
  cbMode := MakeCombo(G, 'Kombination', ['Kun serie', 'Kun parallel', 'Serie eller parallel'], 2,
    @InputChanged);
  edLocked := MakeEngEdit(G, 'Låst komponent (0 = fri)', '', 0, @InputChanged);
  MakeInfoLabel(G, 'Eksempler: 4k7, 2u2, 100n, 10M, 50m, 15p, 4R7, 1.5e-3, 3,3 kΩ, 10meg.');
  Reg('value', edValue); Reg('kind', cbKind); Reg('series', cbSeries); Reg('mode', cbMode);
  Reg('locked', edLocked);

  G := MakeGroup(SB, 'AWG ↔ tværsnit og diameter');
  cbAWGMode := MakeCombo(G, 'Angiv som', AWGModeItems, 0, @InputChanged);
  edAWG := MakeEngEdit(G, 'Værdi', '', 24, @InputChanged);
  MakeInfoLabel(G, 'AWG 0000 skrives -3, 000 = -2, 00 = -1. Tværsnit i m² (1,5 mm² = 1.5u), ' +
    'diameter i m (0,5 mm = 0.5m). Kobber ved 20 °C (IEC 60028).');
  Reg('awg_mode', cbAWGMode); Reg('awg_val', edAWG);

  G := MakeGroup(SB, 'Effekt og spænding (sinus)');
  edPVal := MakeEngEdit(G, 'Værdi', '', 0, @InputChanged);
  cbPUnit := MakeCombo(G, 'Enhed', PUnitItems, 0, @InputChanged);
  cbPZ0 := MakeCombo(G, 'Referenceimpedans', Z0Items, 0, @InputChanged);
  edPZ0 := MakeEngEdit(G, 'Z0 (brugerdef.)', 'Ω', 50, @InputChanged);
  MakeInfoLabel(G, 'dBu er refereret til 0,7746 V_rms (1 mW i 600 Ω), dBV til 1 V_rms og ' +
    'dBµV til 1 µV_rms. V_pk og V_pp forudsætter sinus.');
  Reg('pw_val', edPVal); Reg('pw_unit', cbPUnit); Reg('pw_z0sel', cbPZ0); Reg('pw_z0', edPZ0);

  Right := RightPanel(Tab);
  gridAll := MakeResGrid(Right, alBottom, Px(190), ['Serie', 'Nærmeste', 'Afvigelse',
    'Bedste kombination', 'Afvigelse', 'Tolerance'], [60, 100, 90, 320, 90, 80]);
  gridAll.RowCount := 7;
  gridAWG := MakeResGrid(Right, alRight, Px(400), ['AWG', 'Ø [mm]', 'Ø [mil]', 'A [mm²]',
    'R [mΩ/m]'], [80, 70, 70, 80, 80]);
  gridAWG.RowCount := AWGMax - AWGMin + 2;
  for k := AWGMin to AWGMax do
    with AWGInfo(k) do
    begin
      gridAWG.Cells[0, k - AWGMin + 1] := AWGName(k);
      gridAWG.Cells[1, k - AWGMin + 1] := FloatToFixDot(DiamM * 1e3, 4);
      gridAWG.Cells[2, k - AWGMin + 1] := FloatToFixDot(DiamM / 25.4e-6, 2);
      gridAWG.Cells[3, k - AWGMin + 1] := FloatToStrDot(AreaM2 * 1e6, 4);
      gridAWG.Cells[4, k - AWGMin + 1] := FloatToStrDot(ROhmPerM * 1e3, 4);
    end;
  gridOut := MakeResGrid(Right, alClient, 0, ['Størrelse', 'Værdi'], [260, 380]);
end;

procedure TToolsFrame.CalcUnits;
var
  V, Locked, Nr, Z0, D, A: Double;
  E, U: string;
  S: TESeries;
  CK: TComponentKind;
  M: TCombiMode;
  R: TCombiResult;
  Row, k: Integer;
  PC: TPowerConv;
  PU: TPowerUnit;
  Ok: Boolean;
begin
  GridClear(gridOut);
  CK := TComponentKind(Max(0, cbKind.ItemIndex));
  U := KindUnits[CK];
  Ok := ParseEngEx(edValue.Text, V, E);
  GridHead(gridOut, 'Enhedsparser');
  if not Ok then
  begin
    lblParsed.Caption := 'Fejl: ' + E;
    lblParsed.Font.Color := clRed;
    GridRow(gridOut, ['Fejl', E]);
  end
  else
  begin
    lblParsed.Font.Color := clWindowText;
    lblParsed.Caption := Format('Fortolket: %s  =  %s', [FloatToStrDot(V, 10), FormatEng(V, U, 6)]);
    GridRow(gridOut, ['Værdi (SI)', FloatToStrDot(V, 10)]);
    GridRow(gridOut, ['RKM-kode', FormatRKM(V, 4)]);
    GridRow(gridOut, ['SPICE-notation', FormatSpice(V)]);
    if V <> 0 then
      for k := 0 to High(PrefixNames) do
        GridRow(gridOut, ['  ' + PrefixNames[k], FloatToStrDot(V / Power(10, PrefixExp[k]), 8)]);
  end;
  S := SeriesFromCombo(cbSeries);
  if S = esExact then S := esE24;
  if Ok and (V > 0) then
  begin
    GridHead(gridOut, 'E-serie ' + ESeriesNames[S]);
    M := TCombiMode(Max(0, cbMode.ItemIndex));
    Locked := 0;
    if edLocked.Valid then Locked := Max(0, edLocked.Value);
    Nr := ENearest(V, S);
    GridRow(gridOut, ['Nærmeste', FormatEng(Nr, U, 4) + Format('   (%s %%)',
      [FloatToStrDot(DeviationPct(Nr, V), 4)])]);
    GridRow(gridOut, ['Næste op', FormatEng(ENextUp(V, S), U, 4) + Format('   (%s %%)',
      [FloatToStrDot(DeviationPct(ENextUp(V, S), V), 4)])]);
    GridRow(gridOut, ['Næste ned', FormatEng(ENextDown(V, S), U, 4) + Format('   (%s %%)',
      [FloatToStrDot(DeviationPct(ENextDown(V, S), V), 4)])]);
    R := EBestCombination(V, S, CK, M, Locked);
    GridRow(gridOut, ['Bedste kombination', R.Description]);
    if R.Valid then
    begin
      GridRow(gridOut, ['Opnået værdi', FormatEng(R.Achieved, U, 7)]);
      GridRow(gridOut, ['Afvigelse', FloatToStrDot(R.ErrorPct, 5) + ' %']);
    end;
    for S := esE6 to esE192 do
    begin
      Row := Ord(S) + 1;
      Nr := ENearest(V, S);
      R := EBestCombination(V, S, CK, cmBoth, Locked);
      gridAll.Cells[0, Row] := ESeriesNames[S];
      gridAll.Cells[1, Row] := FormatEng(Nr, U, 4);
      gridAll.Cells[2, Row] := FloatToStrDot(DeviationPct(Nr, V), 3) + ' %';
      gridAll.Cells[3, Row] := '';
      gridAll.Cells[4, Row] := '';
      if R.Valid then
      begin
        if R.Topology = ctSingle then
          gridAll.Cells[3, Row] := FormatEng(R.V1, U, 4)
        else if R.Topology = ctSeries then
          gridAll.Cells[3, Row] := FormatEng(R.V1, U, 4) + ' + (serie) ' + FormatEng(R.V2, U, 4)
        else
          gridAll.Cells[3, Row] := FormatEng(R.V1, U, 4) + ' || ' + FormatEng(R.V2, U, 4);
        gridAll.Cells[4, Row] := FloatToStrDot(R.ErrorPct, 3) + ' %';
      end;
      gridAll.Cells[5, Row] := '±' + FloatToStrDot(ESeriesTolerancePct[S], 2) + ' %';
    end;
  end
  else
    for Row := 1 to gridAll.RowCount - 1 do
      for k := 0 to gridAll.ColCount - 1 do gridAll.Cells[k, Row] := '';

  { AWG }
  GridHead(gridOut, 'AWG');
  V := edAWG.Value;
  case cbAWGMode.ItemIndex of
    0: if (Abs(V - Round(V)) < 1e-9) and (V >= AWGMin) and (V <= AWGMax) then
         D := AWGDiameter(Round(V))
       else if (V >= AWGMin - 1) and (V <= 60) then D := AWGDiameter(V)
       else D := NaN;
    1: if V > 0 then D := Sqrt(4 * V / Pi) else D := NaN;
  else
    if V > 0 then D := V else D := NaN;
  end;
  if IsNan(D) or IsInfinite(D) or (D <= 0) then
    GridRow(gridOut, ['Fejl', 'Ugyldig værdi (AWG fra -3 til 40, eller positivt tværsnit/diameter)'])
  else
  begin
    A := Pi / 4 * Sqr(D);
    GridRow(gridOut, ['Ækvivalent AWG', FloatToFixDot(AWGFromDiameter(D), 2)]);
    k := SmallestAWGForArea(A * (1 - 1e-6));
    if k >= AWGMin then
      GridRow(gridOut, ['Nærmeste AWG med mindst samme areal', 'AWG ' + AWGName(k) + Format(
        '  (%s mm²)', [FloatToStrDot(AWGArea(k) * 1e6, 4)])])
    else
      GridRow(gridOut, ['Nærmeste AWG med mindst samme areal', 'større end AWG 0000']);
    GridRow(gridOut, ['Diameter', FloatToFixDot(D * 1e3, 4) + ' mm  =  ' +
      FloatToFixDot(D / 25.4e-6, 2) + ' mil']);
    GridRow(gridOut, ['Tværsnit', FloatToStrDot(A * 1e6, 5) + ' mm²  =  ' +
      FloatToStrDot(A / Sqr(25.4e-6) * 4 / Pi, 6) + ' cmil (circular mil)  =  ' +
      FloatToStrDot(A / Sqr(25.4e-6), 6) + ' kvadrat-mil']);
    GridRow(gridOut, ['Kobbermodstand ved 20 °C', FloatToStrDot(RhoCu20 / A * 1e3, 5) + ' mΩ/m']);
  end;

  { effekt/spænding }
  GridHead(gridOut, 'Effekt og spænding');
  if cbPZ0.ItemIndex in [0..2] then Z0 := Z0Vals[cbPZ0.ItemIndex] else Z0 := edPZ0.Value;
  PC := ConvertPower(edPVal.Value, TPowerUnit(EnsureRange(cbPUnit.ItemIndex, 0, 9)), Z0);
  if not PC.OK then
    GridRow(gridOut, ['Fejl', PC.Msg])
  else
    for PU := Low(TPowerUnit) to High(TPowerUnit) do
      GridRow(gridOut, [PowerUnitNames[PU] + Format(' (Z0 = %s)', [Eng(Z0, 'Ω')]),
        PowerUnitStr(PU, PC.Values[PU])]);
end;

{ ------------------------------------------------------------------ 2. dB }

procedure TToolsFrame.BuildDBTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  Row: TPanel;
begin
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Forhold og dB ↔ lineær');
  edDP1 := MakeEngEdit(G, 'P1 (reference)', 'W', 1e-3, @InputChanged);
  edDP2 := MakeEngEdit(G, 'P2', 'W', 2e-3, @InputChanged);
  edDV1 := MakeEngEdit(G, 'V1 (reference)', 'V', 1, @InputChanged);
  edDV2 := MakeEngEdit(G, 'V2', 'V', 2, @InputChanged);
  edDdB := MakeEngEdit(G, 'dB → lineær', 'dB', 3, @InputChanged);
  Reg('db_p1', edDP1); Reg('db_p2', edDP2); Reg('db_v1', edDV1); Reg('db_v2', edDV2);
  Reg('db_db', edDdB);
  G := MakeGroup(SB, 'Summering af niveauer');
  Row := MakeRow(G, 'Niveauer [dB]');
  edDLevels := TEdit.Create(Row);
  edDLevels.Parent := Row;
  edDLevels.Align := alClient;
  edDLevels.BorderSpacing.Top := Px(2);
  edDLevels.BorderSpacing.Bottom := Px(2);
  edDLevels.Text := '-10; -10; -13';
  edDLevels.OnChange := @InputChanged;
  MakeInfoLabel(G, 'Adskil med semikolon. Inkohærent: 10·log Σ 10^(L/10) (ukorrelerede kilder). ' +
    'Kohærent: 20·log Σ 10^(L/20) (samme frekvens og fase).');
  G := MakeGroup(SB, 'Niveauomregning');
  edDLvl := MakeEngEdit(G, 'Niveau', '', 0, @InputChanged);
  cbDUnit := MakeCombo(G, 'Enhed', LUnitItems, 0, @InputChanged);
  edDZ0 := MakeEngEdit(G, 'Z0', 'Ω', 50, @InputChanged);
  edDVfs := MakeEngEdit(G, 'Fuldskala V_FS (top)', 'V', 1, @InputChanged);
  MakeInfoLabel(G, '0 dBFS = en sinus med amplitude V_FS (V_rms = V_FS/√2).');
  G := MakeGroup(SB, 'dBc');
  edDCar := MakeEngEdit(G, 'Bærebølge', 'dBm', 0, @InputChanged);
  edDSpur := MakeEngEdit(G, 'Spur/harmonisk', 'dBm', -60, @InputChanged);
  Reg('db_lvl', edDLvl); Reg('db_lunit', cbDUnit); Reg('db_z0', edDZ0); Reg('db_vfs', edDVfs);
  Reg('db_car', edDCar); Reg('db_spur', edDSpur);
  Right := RightPanel(Tab);
  gridD := MakeResGrid(Right, alClient, 0, ['Størrelse', 'Værdi'], [320, 360]);
end;

procedure TToolsFrame.CalcDB;
var
  I: TDBInput;
  R: TDBResult;
  Parts: TStringArray;
  k, n: Integer;
  V: Double;
  LU: TLevelUnit;
  S: string;
begin
  GridClear(gridD);
  I := Default(TDBInput);
  I.P1 := edDP1.Value; I.P2 := edDP2.Value; I.V1 := edDV1.Value; I.V2 := edDV2.Value;
  I.DB := edDdB.Value;
  Parts := nil;
  S := edDLevels.Text + ';';
  while Pos(';', S) > 0 do
  begin
    SetLength(Parts, Length(Parts) + 1);
    Parts[High(Parts)] := Trim(Copy(S, 1, Pos(';', S) - 1));
    Delete(S, 1, Pos(';', S));
  end;
  n := 0;
  SetLength(I.Levels, Length(Parts));
  for k := 0 to High(Parts) do
    if (Parts[k] <> '') and ParseEng(Parts[k], V) then
    begin
      I.Levels[n] := V;
      Inc(n);
    end;
  SetLength(I.Levels, n);
  I.Level := edDLvl.Value;
  I.LevelUnit := TLevelUnit(EnsureRange(cbDUnit.ItemIndex, 0, Ord(High(TLevelUnit))));
  I.Z0 := edDZ0.Value;
  I.VFSPeak := edDVfs.Value;
  I.Carrier := edDCar.Value;
  I.Spur := edDSpur.Value;
  R := AnalyzeDB(I);
  if not R.OK then
  begin
    GridRow(gridD, ['Fejl', R.Msg]);
    Exit;
  end;
  GridHead(gridD, 'Forhold');
  GridRow(gridD, ['Effektforhold 10·log(P2/P1)', DBs(R.PowerDB, 4)]);
  GridRow(gridD, ['Spændingsforhold 20·log(V2/V1)', DBs(R.VoltDB, 4)]);
  GridRow(gridD, [Format('%s dB som effektfaktor', [F2(I.DB, '0.###')]), F2(R.LinP, '0.######') + ' ×']);
  GridRow(gridD, [Format('%s dB som spændingsfaktor', [F2(I.DB, '0.###')]), F2(R.LinV, '0.######') + ' ×']);
  GridHead(gridD, Format('Summering af %d niveauer', [n]));
  if n > 0 then
  begin
    GridRow(gridD, ['Inkohærent (effekter lægges sammen)', DBs(R.SumIncoh, 3)]);
    GridRow(gridD, ['Kohærent i fase (spændinger lægges sammen)', DBs(R.SumCoh, 3)]);
  end
  else
    GridRow(gridD, ['', 'Ingen gyldige niveauer']);
  GridHead(gridD, 'Niveauomregning');
  if R.LevelOK then
    for LU := Low(TLevelUnit) to High(TLevelUnit) do
    begin
      case LU of
        luVrms: S := Eng(R.LevelVals[LU], 'V', 5);
        luW: S := Eng(R.LevelVals[LU], 'W', 5);
      else
        S := DBs(R.LevelVals[LU], 3);
      end;
      if (LU = luDBFS) and IsNan(R.LevelVals[LU]) then S := '— (angiv V_FS > 0)';
      GridRow(gridD, [LevelUnitNames[LU], S]);
    end
  else
    GridRow(gridD, ['Fejl', 'Ugyldigt niveau, Z0 eller V_FS']);
  GridHead(gridD, 'dBc');
  GridRow(gridD, ['Spur relativt til bærebølgen', DBs(R.DBc, 2) + 'c']);
end;

{ ------------------------------------------------------------- 3. netværk }

procedure TToolsFrame.BuildNetTab(Tab: TTabSheet);
const
  YNames: array[0..5] of string = ('R1 / R_A', 'X1 / X_A', 'R2 / R_B', 'X2 / X_B', 'R3 / R_C',
    'X3 / X_C');
  YDef: array[0..5] of Double = (10, 0, 20, 0, 30, 0);
var
  SB, Right: TPanel;
  G: TGroupBox;
  k: Integer;
  PD: TPadInput;
begin
  PD := DefaultPad;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Stjerne ↔ trekant (Y ↔ Δ, T ↔ Pi)');
  cbYDir := MakeCombo(G, 'Retning', ['Y → Δ', 'Δ → Y'], 0, @InputChanged);
  for k := 0 to 5 do
  begin
    edY[k] := MakeEngEdit(G, YNames[k], 'Ω', YDef[k], @InputChanged);
    Reg('yd_' + IntToStr(k), edY[k]);
  end;
  MakeInfoLabel(G, 'Z = R + jX. Y: Z1, Z2, Z3 sidder ved knude 1, 2, 3. Δ: Z_A ligger mellem ' +
    'knude 2 og 3 (over for knude 1), Z_B mellem 3 og 1, Z_C mellem 1 og 2.');
  Reg('yd_dir', cbYDir);
  G := MakeGroup(SB, 'Dæmpningsled');
  cbPdKind := MakeCombo(G, 'Type', [PadNames[pkPi], PadNames[pkT], PadNames[pkBridgedT],
    PadNames[pkL]], 0, @InputChanged);
  edPdA := MakeEngEdit(G, 'Dæmpning', 'dB', PD.AdB, @InputChanged);
  edPdZin := MakeEngEdit(G, 'Z_in', 'Ω', PD.Zin, @InputChanged);
  edPdZout := MakeEngEdit(G, 'Z_out', 'Ω', PD.Zout, @InputChanged);
  edPdPin := MakeEngEdit(G, 'Indgangseffekt', 'W', PD.Pin, @InputChanged);
  cbPdSer := MakeCombo(G, 'E-serie', ESeriesItems(True), Ord(PD.Series), @InputChanged);
  MakeInfoLabel(G, 'Pi- og T-led er tilpasset i begge ender (også ved Z_in ≠ Z_out, når ' +
    'dæmpningen er over minimum). Bridged-T kræver Z_in = Z_out. L-ledet er tilpasset mod ' +
    'indgangen med lasten Z_out og viser udgangssidens returtab.');
  Reg('pd_kind', cbPdKind); Reg('pd_a', edPdA); Reg('pd_zin', edPdZin); Reg('pd_zout', edPdZout);
  Reg('pd_pin', edPdPin); Reg('pd_ser', cbPdSer);
  Right := RightPanel(Tab);
  gridN := MakeResGrid(Right, alClient, 0, ['Størrelse', 'Ideel', 'E-serie', 'Effekt'],
    [260, 160, 160, 140]);
end;

procedure TToolsFrame.CalcNet;
var
  Z: array[0..2] of complex;
  O: array[0..2] of complex;
  Ok: Boolean;
  k: Integer;
  I: TPadInput;
  R: TPadResult;
  Lab: string;

  function CStr(const C: complex): string;
  begin
    if Abs(C.im) < 1e-12 * Max(1e-300, Abs(C.re)) then Result := Eng(C.re, 'Ω', 5)
    else if C.im >= 0 then Result := Eng(C.re, 'Ω', 5) + ' + j' + Eng(C.im, 'Ω', 5)
    else Result := Eng(C.re, 'Ω', 5) + ' - j' + Eng(-C.im, 'Ω', 5);
  end;

  function RStr(const V: Double): string;
  begin
    if IsInfinite(V) then Result := 'udelades (∞)' else Result := Eng(V, 'Ω', 5);
  end;

begin
  GridClear(gridN);
  for k := 0 to 2 do Z[k] := cinit(edY[2 * k].Value, edY[2 * k + 1].Value);
  if cbYDir.ItemIndex = 0 then
  begin
    GridHead(gridN, 'Y → Δ');
    Ok := WyeToDelta(Z[0], Z[1], Z[2], O[0], O[1], O[2]);
    Lab := 'Z_';
  end
  else
  begin
    GridHead(gridN, 'Δ → Y');
    Ok := DeltaToWye(Z[0], Z[1], Z[2], O[0], O[1], O[2]);
    Lab := 'Z';
  end;
  if Ok then
  begin
    if cbYDir.ItemIndex = 0 then
    begin
      GridRow(gridN, ['Z_A (mellem knude 2 og 3)', CStr(O[0])]);
      GridRow(gridN, ['Z_B (mellem knude 3 og 1)', CStr(O[1])]);
      GridRow(gridN, ['Z_C (mellem knude 1 og 2)', CStr(O[2])]);
    end
    else
      for k := 0 to 2 do GridRow(gridN, [Lab + IntToStr(k + 1) + Format(' (ved knude %d)', [k + 1]),
        CStr(O[k])]);
  end
  else
    GridRow(gridN, ['Fejl', 'Mindst én impedans er 0 (eller summen er 0).']);

  I.Kind := TPadKind(EnsureRange(cbPdKind.ItemIndex, 0, 3));
  I.AdB := edPdA.Value; I.Zin := edPdZin.Value; I.Zout := edPdZout.Value; I.Pin := edPdPin.Value;
  I.Series := SeriesFromCombo(cbPdSer);
  R := DesignPad(I);
  GridHead(gridN, PadNames[I.Kind]);
  if not R.OK then
  begin
    GridRow(gridN, ['Fejl', R.Msg]);
    if Fin(R.AMinDB) and (Abs(I.Zin - I.Zout) > 1e-9 * I.Zin) then
      GridRow(gridN, ['Mindste dæmpning (tilpasset led)', DBs(R.AMinDB, 3)]);
    Exit;
  end;
  for k := 0 to R.N - 1 do
    GridRow(gridN, [R.Names[k], RStr(R.RIdeal[k]), RStr(R.RE[k]), Eng(R.PDiss[k], 'W')]);
  GridRow(gridN, ['Dæmpning', DBs(R.AActIdeal, 3), DBs(R.AAct, 3)]);
  GridRow(gridN, ['Indgangsimpedans (med Z_out)', '', Eng(R.ZinAct, 'Ω', 5)]);
  GridRow(gridN, ['Udgangsimpedans (med Z_in)', '', Eng(R.ZoutAct, 'Ω', 5)]);
  GridRow(gridN, ['Returtab indgang', '', DBs(R.RLIn, 1)]);
  GridRow(gridN, ['Returtab udgang', '', DBs(R.RLOut, 1)]);
  GridRow(gridN, ['Udgangseffekt', '', Eng(R.POut, 'W')]);
  if Abs(I.Zin - I.Zout) > 1e-9 * I.Zin then
    GridRow(gridN, ['Mindste dæmpning (tilpasset led)', DBs(R.AMinDB, 3)]);
end;

{ ------------------------------------------------------ 4. spændingsdeler }

procedure TToolsFrame.BuildVDivTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
begin
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Kæde af n modstande');
  edVVin := MakeEngEdit(G, 'V_in', 'V', 12, @InputChanged);
  spVCnt := MakeSpin(G, 'Antal modstande n', 1, ToolMaxRows, 3, @CountChanged);
  gridVIn := MakeInGrid(G, ['#', 'R_k (øverst først)', 'R_last på knude k'], [30, 140, 140]);
  SetRows(gridVIn, 3, VDivDefaults);
  gridVIn.Cells[2, 3] := '—';
  MakeInfoLabel(G, 'Knude k ligger under R_k. Den nederste modstand går til GND, så knude n ' +
    'har ingen last. Tom eller 0 = ingen last.');
  Reg('vd_vin', edVVin); Reg('vd_n', spVCnt);
  G := MakeGroup(SB, 'E-serie-optimering af 2-R-deler');
  edVOut := MakeEngEdit(G, 'Ønsket V_out', 'V', 3.3, @InputChanged);
  edVRtot := MakeEngEdit(G, 'R1 + R2 cirka', 'Ω', 100e3, @InputChanged);
  cbVSer := MakeCombo(G, 'E-serie', ESeriesItems(False), Ord(esE24), @InputChanged);
  MakeInfoLabel(G, 'Søger alle par med R1 + R2 mellem 1/3 og 3 gange den ønskede sum ' +
    '(ubelastet deler, V_out = V_in·R2/(R1 + R2)).');
  Reg('vd_vout', edVOut); Reg('vd_rtot', edVRtot); Reg('vd_ser', cbVSer);
  Right := RightPanel(Tab);
  chV := AddChart(Right, alBottom, Px(240), 'Knudespændinger', 'Knude', 'Spænding [V]', False);
  sVNoLoad := AddLine(chV, 'Ubelastet', clD, 2, psDash);
  sVLoad := AddLine(chV, 'Med last', clA, 2);
  sVLoad.ShowPoints := True;
  sVLoad.Pointer.Style := psCircle;
  gridV := MakeResGrid(Right, alClient, 0, ['Størrelse', 'Værdi', 'Strøm', 'Effekt'],
    [240, 160, 140, 140]);
end;

procedure TToolsFrame.CalcVDiv;
var
  I: TVDivInput;
  R: TVDivResult;
  k, N, Node: Integer;
  P: TDivPairArray;
  X, Y, Y0: TDoubleDynArray;
  WV: TWCVarArray;
  WR: TWCResult;
  S0: TWCSettings;
begin
  GridClear(gridV);
  sVLoad.Clear; sVNoLoad.Clear;
  N := gridVIn.RowCount - 1;
  I.Vin := edVVin.Value;
  SetLength(I.R, N);
  SetLength(I.RL, Max(0, N - 1));
  for k := 1 to N do
  begin
    I.R[k - 1] := CellVal(gridVIn, 1, k, NaN);
    if k < N then I.RL[k - 1] := CellVal(gridVIn, 2, k, 0);
  end;
  R := AnalyzeVDiv(I);
  if not R.OK then
    GridRow(gridV, ['Fejl', R.Msg])
  else
  begin
    GridHead(gridV, 'Kæden');
    for k := 0 to N - 1 do
      GridRow(gridV, [Format('R%d = %s', [k + 1, Eng(I.R[k], 'Ω')]), Format('ΔV = %s',
        [Eng(R.V[k] - R.V[k + 1], 'V', 5)]), Eng(R.IR[k], 'A'), Eng(R.PR[k], 'W')]);
    GridHead(gridV, 'Knuder');
    for k := 1 to N - 1 do
    begin
      if (k - 1 < Length(I.RL)) and (I.RL[k - 1] > 0) then
        GridRow(gridV, [Format('V%d (last %s)', [k, Eng(I.RL[k - 1], 'Ω')]), Eng(R.V[k], 'V', 6),
          Eng(R.IL[k - 1], 'A'), Eng(R.PL[k - 1], 'W')])
      else
        GridRow(gridV, [Format('V%d', [k]), Eng(R.V[k], 'V', 6), '', '']);
      GridRow(gridV, [Format('   ubelastet / forhold', []), Eng(R.VUnloaded[k], 'V', 6) +
        Format('  (%s)', [FloatToStrDot(R.V[k] / I.Vin, 6)])]);
    end;
    GridRow(gridV, ['Strøm fra V_in', '', Eng(R.IIn, 'A'), Eng(R.PIn, 'W')]);
    GridRow(gridV, ['Indgangsmodstand', Eng(R.RIn, 'Ω', 5)]);
    if N >= 2 then
    begin
      { fælles worst-case: V_in-tolerance, R-tolerance + TK over T_min..T_max }
      GridHead(gridV, 'Worst-case');
      S0 := FGlobalWC;
      S0.VTolPct := 0;
      for Node := 1 to N - 1 do
      begin
        WR := VDivWorstCase(I, Node, FGlobalWC, WV);
        if WR.OK then
          GridRow(gridV, [Format('V%d worst-case', [Node]), WCMinMaxText(WR, 'V', 5),
            WCSpreadPct(WR), WCDominantText(WV, WR)])
        else
          GridRow(gridV, [Format('V%d worst-case', [Node]), WR.Msg]);
        { kun modstandene (forholdet V_k/V_in) }
        WR := VDivWorstCase(I, Node, S0, WV);
        if WR.OK and (I.Vin <> 0) then
          GridRow(gridV, [Format('   forhold V%d/V_in (kun R)', [Node]),
            FloatToStrDot(WR.Min / I.Vin, 5) + ' … ' + FloatToStrDot(WR.Max / I.Vin, 5),
            WCSpreadPct(WR), WCDominantText(WV, WR)]);
      end;
    end;
    SetLength(X, N + 1); SetLength(Y, N + 1); SetLength(Y0, N + 1);
    for k := 0 to N do
    begin
      X[k] := k; Y[k] := R.V[k]; Y0[k] := R.VUnloaded[k];
    end;
    SetXYs(sVLoad, X, Y, 1, 1);
    SetXYs(sVNoLoad, X, Y0, 1, 1);
  end;
  GridHead(gridV, 'E-serie-optimering (R1 øverst, R2 nederst)');
  if Pos0(edVVin.Value) and (edVOut.Value > 0) and (edVOut.Value < edVVin.Value) then
  begin
    P := OptimizeDivider(edVOut.Value / edVVin.Value, edVRtot.Value, SeriesFromCombo(cbVSer), 8);
    if Length(P) = 0 then GridRow(gridV, ['', 'Ingen kombination fundet'])
    else
      for k := 0 to High(P) do
        GridRow(gridV, [Format('R1 = %s, R2 = %s', [Eng(P[k].R1, 'Ω'), Eng(P[k].R2, 'Ω')]),
          'V_out = ' + Eng(edVVin.Value * P[k].Ratio, 'V', 6), FloatToStrDot(P[k].ErrPct, 4) + ' %',
          'sum ' + Eng(P[k].RSum, 'Ω')]);
  end
  else
    GridRow(gridV, ['', 'Kræver 0 < V_out < V_in']);
end;

{ ---------------------------------------------------------- 5. strømdeler }

procedure TToolsFrame.BuildIDivTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
begin
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Parallelle grene');
  cbIMode := MakeCombo(G, 'Kilde', ['Strøm I_in', 'Spænding V_in'], 0, @InputChanged);
  edIVal := MakeEngEdit(G, 'I_in / V_in', '', 0.1, @InputChanged);
  spICnt := MakeSpin(G, 'Antal grene n', 1, ToolMaxRows, 3, @CountChanged);
  gridIIn := MakeInGrid(G, ['#', 'R_k'], [30, 200]);
  SetRows(gridIIn, 3, IDivDefaults);
  gridIIn.Cells[1, 2] := '2k2';
  gridIIn.Cells[1, 3] := '4k7';
  Reg('id_mode', cbIMode); Reg('id_val', edIVal); Reg('id_n', spICnt);
  Right := RightPanel(Tab);
  chI := AddChart(Right, alBottom, Px(240), 'Strømfordeling', 'Gren', 'Andel [%]', False);
  sIBar := TBarSeries.Create(Self);
  sIBar.SeriesColor := clA;
  sIBar.BarWidthPercent := 60;
  sIBar.Marks.Style := smsValue;
  sIBar.Marks.Format := '%0:.1f %%';
  sIBar.Title := 'Andel';
  chI.AddSeries(sIBar);
  chI.Legend.Visible := False;
  gridI := MakeResGrid(Right, alClient, 0, ['Gren', 'Strøm', 'Andel', 'Effekt'], [200, 160, 120, 140]);
end;

procedure TToolsFrame.CalcIDiv;
var
  I: TIDivInput;
  R: TIDivResult;
  k, N: Integer;
  WR: TWCResult;
  WV: TWCVarArray;
begin
  GridClear(gridI);
  sIBar.Clear;
  N := gridIIn.RowCount - 1;
  I.UseVoltage := cbIMode.ItemIndex = 1;
  I.Iin := edIVal.Value;
  I.Vin := edIVal.Value;
  SetLength(I.R, N);
  for k := 1 to N do I.R[k - 1] := CellVal(gridIIn, 1, k, NaN);
  R := AnalyzeIDiv(I);
  if not R.OK then
  begin
    GridRow(gridI, ['Fejl', R.Msg]);
    Exit;
  end;
  for k := 0 to N - 1 do
  begin
    GridRow(gridI, [Format('R%d = %s', [k + 1, Eng(I.R[k], 'Ω')]), Eng(R.I[k], 'A', 5),
      F2(R.Share[k], '0.00') + ' %', Eng(R.P[k], 'W')]);
    sIBar.AddXY(k + 1, R.Share[k]);
  end;
  GridRow(gridI, ['R_eq', Eng(R.Req, 'Ω', 6)]);
  GridRow(gridI, ['I_in / V_in', Eng(R.Iin, 'A', 5), Eng(R.Vin, 'V', 5)]);
  GridRow(gridI, ['Samlet effekt', '', '', Eng(R.PTot, 'W')]);
  { fælles worst-case: R-tolerance + TK, V_in-tolerance ved spændingskilde }
  GridHead(gridI, 'Worst-case');
  for k := 0 to N - 1 do
  begin
    WR := IDivWorstCase(I, k, FGlobalWC, WV);
    if WR.OK then
      GridRow(gridI, [Format('I%d worst-case', [k + 1]), WCMinMaxText(WR, 'A', 5),
        WCSpreadPct(WR), WCDominantText(WV, WR)])
    else
      GridRow(gridI, [Format('I%d worst-case', [k + 1]), WR.Msg]);
  end;
end;

{ ------------------------------------------------------- 6. RC-attenuator }

procedure TToolsFrame.BuildRCAttTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
begin
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Sektioner (R_k || C_k i serie)');
  spACnt := MakeSpin(G, 'Antal sektioner n', 2, ToolMaxRows, 2, @CountChanged);
  gridAIn := MakeInGrid(G, ['#', 'R_k (øverst først)', 'C_strø over R_k'], [30, 140, 140]);
  SetRows(gridAIn, 2, RCAttDefaults);
  gridAIn.Cells[1, 1] := '9Meg';
  gridAIn.Cells[2, 1] := '1p';
  edACin := MakeEngEdit(G, 'C_in over nederste', 'F', 20e-12, @InputChanged);
  edATau := MakeEngEdit(G, 'τ (0 = mindst mulig)', 's', 0, @InputChanged);
  edATrim := MakeEngEdit(G, 'Fejl på C1 i plot', '%', 20, @InputChanged);
  cbASer := MakeCombo(G, 'E-serie for C', ESeriesItems(True), Ord(esE12), @InputChanged);
  MakeInfoLabel(G, 'Udgangen er spændingen over den nederste sektion (fx et oscilloskops ' +
    '1 MΩ || C_in). Kompensation: R_k·C_k = τ for alle sektioner. Den tilføjede C_k er C_k ' +
    'minus parasitkapaciteten; i praksis er den øverste ofte en trimmer.');
  Reg('ra_n', spACnt); Reg('ra_cin', edACin); Reg('ra_tau', edATau); Reg('ra_trim', edATrim);
  Reg('ra_ser', cbASer);
  Right := RightPanel(Tab);
  chA := AddChart(Right, alBottom, Px(300), 'Overføring V_ud/V_ind', 'Frekvens', 'Forstærkning [dB]',
    True);
  sAUnder := AddLine(chA, 'C1 for lille (underkompenseret)', clB, 2, psDash);
  sAOver := AddLine(chA, 'C1 for stor (overkompenseret)', clC, 2, psDash);
  sAAct := AddLine(chA, 'E-serie-værdier', clA, 2);
  gridA := MakeResGrid(Right, alClient, 0, ['Sektion', 'C_k i alt', 'Tilføjet C (ideel)',
    'Tilføjet C (E-serie)', 'DC-forhold', 'HF-forhold'], [150, 120, 140, 140, 110, 110]);
end;

procedure TToolsFrame.CalcRCAtt;
var
  I: TRCAttInput;
  R: TRCAttResult;
  k, N: Integer;
  WR: TWCResult;
  WV: TWCVarArray;
begin
  GridClear(gridA);
  sAAct.Clear; sAUnder.Clear; sAOver.Clear;
  N := gridAIn.RowCount - 1;
  SetLength(I.R, N);
  SetLength(I.CStray, N);
  for k := 1 to N do
  begin
    I.R[k - 1] := CellVal(gridAIn, 1, k, NaN);
    I.CStray[k - 1] := CellVal(gridAIn, 2, k, 0);
  end;
  I.CIn := edACin.Value;
  I.TauUser := edATau.Value;
  I.TrimPct := edATrim.Value;
  I.Series := SeriesFromCombo(cbASer);
  R := AnalyzeRCAtt(I);
  if not R.OK then
  begin
    GridRow(gridA, ['Fejl', R.Msg]);
    Exit;
  end;
  for k := 0 to N - 1 do
    GridRow(gridA, [Format('%d: %s', [k + 1, Eng(I.R[k], 'Ω')]), Eng(R.CTotReq[k], 'F'),
      Eng(R.CAdd[k], 'F'), Eng(R.CAddE[k], 'F'), FloatToStrDot(R.TapDC[k], 5),
      F2(R.TapHF[k], '0.00000')]);
  GridRow(gridA, ['τ = R_k·C_k', Eng(R.Tau, 's', 5)]);
  GridRow(gridA, ['Dæmpning DC', '1 : ' + F2(1 / R.RatioDC, '0.###'), DBs(20 * SafeLog10Ex(R.RatioDC), 3)]);
  GridRow(gridA, ['Dæmpning HF (E-serie)', '1 : ' + F2(1 / R.RatioHF, '0.###'),
    DBs(20 * SafeLog10Ex(R.RatioHF), 3)]);
  GridRow(gridA, ['HF/DC-afvigelse', DBs(R.MismatchDB, 3), F2((Power(10, R.MismatchDB / 20) - 1) * 100,
    '0.00') + ' %']);
  { fælles worst-case: R_k (tolerance + TK) og de valgte E-serie-C'er (tolerance + TK) }
  WR := RCAttWorstCase(I, R, FGlobalWC, WV);
  if WR.OK then
    GridRow(gridA, ['HF/DC-afvigelse worst-case', DBs(WR.Min, 3) + ' … ' + DBs(WR.Max, 3),
      '', WCDominantText(WV, WR)])
  else if WR.Msg <> '' then
    GridRow(gridA, ['HF/DC-afvigelse worst-case', WR.Msg]);
  SetXYs(sAAct, R.F, R.MagAct, 1, 1);
  SetXYs(sAUnder, R.F, R.MagUnder, 1, 1);
  SetXYs(sAOver, R.F, R.MagOver, 1, 1);
end;

{ --------------------------------------------------- 7. effekttab & køling }

procedure TToolsFrame.BuildThermTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TThermInput;
begin
  D := DefaultTherm;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Effekttab');
  cbTKind := MakeCombo(G, 'Kilde', ['Lineær regulator', 'MOSFET (I²·R_DS(on))', 'Kendt effekt'],
    Ord(D.Kind), @InputChanged);
  edTVin := MakeEngEdit(G, 'V_in', 'V', D.Vin, @InputChanged);
  edTVout := MakeEngEdit(G, 'V_out', 'V', D.Vout, @InputChanged);
  edTIL := MakeEngEdit(G, 'I_last', 'A', D.ILoad, @InputChanged);
  edTIQ := MakeEngEdit(G, 'I_Q (hvilestrøm)', 'A', D.IQ, @InputChanged);
  edTIrms := MakeEngEdit(G, 'I_rms', 'A', D.IRms, @InputChanged);
  edTRds := MakeEngEdit(G, 'R_DS(on) ved 25 °C', 'Ω', D.RDS25, @InputChanged);
  edTAlpha := MakeEngEdit(G, 'R_DS(on)-tempko.', '%/°C', D.AlphaPct, @InputChanged);
  edTP := MakeEngEdit(G, 'Effekt', 'W', D.PDirect, @InputChanged);
  G := MakeGroup(SB, 'Termisk kæde');
  edTTA := MakeEngEdit(G, 'T_A', '°C', D.TA, @InputChanged);
  edTRjc := MakeEngEdit(G, 'R_θJC', 'K/W', D.RJC, @InputChanged);
  edTRcs := MakeEngEdit(G, 'R_θCS (pasta/pad)', 'K/W', D.RCS, @InputChanged);
  edTRsa := MakeEngEdit(G, 'R_θSA (køleplade)', 'K/W', D.RSA, @InputChanged);
  edTRja := MakeEngEdit(G, 'R_θJA (uden køleplade)', 'K/W', D.RJA, @InputChanged);
  edTTjm := MakeEngEdit(G, 'T_J,max', '°C', D.TJMax, @InputChanged);
  MakeInfoLabel(G, 'MOSFET: R_DS(on)(T_J) = R_DS(on),25·(1 + α·(T_J − 25 °C)), løst eksakt. ' +
    'Hvis α·I²·R·R_θ ≥ 1 er der ingen ligevægt (termisk løbskhed).');
  Reg('th_kind', cbTKind); Reg('th_vin', edTVin); Reg('th_vout', edTVout); Reg('th_il', edTIL);
  Reg('th_iq', edTIQ); Reg('th_irms', edTIrms); Reg('th_rds', edTRds); Reg('th_alpha', edTAlpha);
  Reg('th_p', edTP); Reg('th_ta', edTTA); Reg('th_rjc', edTRjc); Reg('th_rcs', edTRcs);
  Reg('th_rsa', edTRsa); Reg('th_rja', edTRja); Reg('th_tjm', edTTjm);
  Right := RightPanel(Tab);
  chT := AddChart(Right, alBottom, Px(280), 'T_J over effekttab (konstant effekt)', 'Effekt [W]',
    'T_J [°C]', False);
  sTMax := AddLine(chT, 'T_J,max', clB, 2, psDash);
  sTNoHS := AddLine(chT, 'Uden køleplade', clD, 2);
  sTHS := AddLine(chT, 'Med køleplade', clA, 2);
  sTOp := AddPoints(chT, 'Arbejdspunkt', clC, psCircle);
  gridT := MakeResGrid(Right, alClient, 0, ['Størrelse', 'Værdi'], [320, 360]);
end;

procedure TToolsFrame.CalcTherm;
var
  I: TThermInput;
  R: TThermResult;
  PMax: Double;
  k: Integer;
  X, Y1, Y2, Y3: TDoubleDynArray;
  WR: TWCResult;
  WV: TWCVarArray;
begin
  GridClear(gridT);
  sTHS.Clear; sTNoHS.Clear; sTMax.Clear; sTOp.Clear;
  I.Kind := TThermKind(EnsureRange(cbTKind.ItemIndex, 0, 2));
  I.Vin := edTVin.Value; I.Vout := edTVout.Value; I.ILoad := edTIL.Value; I.IQ := edTIQ.Value;
  I.IRms := edTIrms.Value; I.RDS25 := edTRds.Value; I.AlphaPct := edTAlpha.Value;
  I.PDirect := edTP.Value; I.TA := edTTA.Value; I.RJC := edTRjc.Value; I.RCS := edTRcs.Value;
  I.RSA := edTRsa.Value; I.RJA := edTRja.Value; I.TJMax := edTTjm.Value;
  R := AnalyzeTherm(I);
  if not R.OK then
  begin
    GridRow(gridT, ['Fejl', R.Msg]);
    Exit;
  end;
  GridHead(gridT, 'Med køleplade (R_θJC + R_θCS + R_θSA = ' +
    Eng(I.RJC + I.RCS + I.RSA, 'K/W') + ')');
  if R.Runaway then
    GridRow(gridT, ['Termisk løbskhed', 'Ingen ligevægt: R_DS(on) stiger hurtigere end kølingen'])
  else
  begin
    GridRow(gridT, ['Effekttab', Eng(R.P, 'W')]);
    GridRow(gridT, ['T_J', F2(R.TJ, '0.0') + ' °C' + IfS(R.TJ > I.TJMax, '  (OVER T_J,max)',
      Format('  (margin %s K)', [F2(I.TJMax - R.TJ, '0.0')]))]);
    GridRow(gridT, ['T_C (kapsel) / T_S (køleplade)', F2(R.TJ - R.P * I.RJC, '0.0') + ' °C / ' +
      F2(R.TJ - R.P * (I.RJC + I.RCS), '0.0') + ' °C']);
    if I.Kind = tkMOSFET then GridRow(gridT, ['R_DS(on) ved T_J', Eng(R.RDSHot, 'Ω')]);
  end;
  if I.Kind = tkLinear then GridRow(gridT, ['Virkningsgrad', F2(R.Eff * 100, '0.0') + ' %']);
  GridRow(gridT, ['Største R_θSA for T_J ≤ T_J,max', IfS(R.RSAMax < 0,
    'umuligt (R_θJC + R_θCS er allerede for stor)', Eng(R.RSAMax, 'K/W'))]);
  GridHead(gridT, 'Uden køleplade (R_θJA = ' + Eng(I.RJA, 'K/W') + ')');
  if R.RunawayNoHS then
    GridRow(gridT, ['Termisk løbskhed', 'Ingen ligevægt uden køleplade'])
  else
  begin
    GridRow(gridT, ['Effekttab', Eng(R.PNoHS, 'W')]);
    GridRow(gridT, ['T_J', F2(R.TJNoHS, '0.0') + ' °C' + IfS(R.TJNoHS > I.TJMax,
      '  (OVER T_J,max: køleplade nødvendig)', '  (ok uden køleplade)')]);
  end;
  GridRow(gridT, ['Største effekt uden køleplade', Eng(R.PMaxNoHS, 'W')]);
  { fælles worst-case: T_A gennemløber T_min..T_max (V_in-tolerance for lineær regulator) }
  GridHead(gridT, Format('Worst-case, T_A = %s … %s °C (med køleplade)',
    [F2(FGlobalWC.TMin, '0.#'), F2(FGlobalWC.TMax, '0.#')]));
  WR := ThermWorstCase(I, FGlobalWC, WV);
  if WR.OK then
  begin
    GridRow(gridT, ['T_J worst-case', F2(WR.Min, '0.0') + ' … ' + F2(WR.Max, '0.0') + ' °C',
      IfS(WR.Max > I.TJMax, 'OVER T_J,max', Format('margin %s K', [F2(I.TJMax - WR.Max, '0.0')]))]);
    GridRow(gridT, ['   ved T_A', F2(WR.TAtMax, '0.#') + ' °C']);
  end
  else
    GridRow(gridT, ['T_J worst-case', WR.Msg]);
  { plot: T_J lineært i P for begge termiske veje }
  PMax := Max(R.PMaxNoHS, (I.TJMax - I.TA) / Max(1e-9, I.RJC + I.RCS + I.RSA)) * 1.3;
  if Fin(R.P) then PMax := Max(PMax, R.P * 1.3);
  if Fin(R.PNoHS) then PMax := Max(PMax, R.PNoHS * 1.3);
  if Pos0(PMax) then
  begin
    SetLength(X, 2); SetLength(Y1, 2); SetLength(Y2, 2); SetLength(Y3, 2);
    for k := 0 to 1 do
    begin
      X[k] := PMax * k;
      Y1[k] := I.TA + X[k] * (I.RJC + I.RCS + I.RSA);
      Y2[k] := I.TA + X[k] * I.RJA;
      Y3[k] := I.TJMax;
    end;
    SetXYs(sTHS, X, Y1, 1, 1);
    SetXYs(sTNoHS, X, Y2, 1, 1);
    SetXYs(sTMax, X, Y3, 1, 1);
    if Fin(R.P) and Fin(R.TJ) then sTOp.AddXY(R.P, R.TJ);
  end;
end;

{ ---------------------------------------------------------- 8. batteri }

function ChemItems: TStringArray;
var
  k: Integer;
begin
  Result := nil;
  SetLength(Result, Length(BattChems));
  for k := 0 to High(BattChems) do Result[k] := BattChems[k].Name;
end;

procedure TToolsFrame.BuildBattTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
begin
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Batteri');
  cbBChem := MakeCombo(G, 'Kemi', ChemItems, 0, @ChemChanged);
  edBCap := MakeEngEdit(G, 'Kapacitet', 'mAh', 1000, @InputChanged);
  edBDer := MakeEngEdit(G, 'Udnyttelse (derating)', '%', BattChems[0].Derate * 100, @InputChanged);
  lblBNote := MakeInfoLabel(G, BattChems[0].Note);
  G := MakeGroup(SB, 'Last');
  edBIa := MakeEngEdit(G, 'I_aktiv', 'A', 20e-3, @InputChanged);
  edBTa := MakeEngEdit(G, 't_aktiv', 's', 1, @InputChanged);
  edBIs := MakeEngEdit(G, 'I_sleep', 'A', 10e-6, @InputChanged);
  edBTs := MakeEngEdit(G, 't_sleep', 's', 59, @InputChanged);
  MakeInfoLabel(G, 'Hurtigestimat: I_avg = (I_a·t_a + I_s·t_s)/(t_a + t_s) og levetid = ' +
    'C·udnyttelse/I_avg. Brug Modul 11 for flere tilstande, temperatur og selvafladning.');
  Reg('bq_chem', cbBChem); Reg('bq_cap', edBCap); Reg('bq_der', edBDer); Reg('bq_ia', edBIa);
  Reg('bq_ta', edBTa); Reg('bq_is', edBIs); Reg('bq_ts', edBTs);
  Right := RightPanel(Tab);
  gridB := MakeResGrid(Right, alClient, 0, ['Størrelse', 'Værdi'], [320, 360]);
end;

procedure TToolsFrame.ChemChanged(Sender: TObject);
var
  k: Integer;
begin
  if FUpdating then Exit;
  k := EnsureRange(cbBChem.ItemIndex, 0, High(BattChems));
  lblBNote.Caption := BattChems[k].Note;
  if k < High(BattChems) then
  begin
    FUpdating := True;
    edBDer.SetValue(BattChems[k].Derate * 100);
    FUpdating := False;
  end;
  RestackGroups(Self);
  InputChanged(Sender);
end;

procedure TToolsFrame.CalcBatt;
var
  I: TBattQInput;
  R: TBattQResult;
begin
  GridClear(gridB);
  I.CmAh := edBCap.Value; I.Derate := edBDer.Value / 100; I.IAct := edBIa.Value;
  I.TAct := edBTa.Value; I.ISleep := edBIs.Value; I.TSleep := edBTs.Value;
  R := AnalyzeBattQ(I);
  if not R.OK then
  begin
    GridRow(gridB, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridB, ['Duty cycle (aktiv)', F2(R.Duty * 100, '0.####') + ' %']);
  GridRow(gridB, ['Ladning pr. cyklus', Eng(R.QCycle, 'C') + '  (' + Eng(R.QCycle / 3.6, 'Ah') + ')']);
  GridRow(gridB, ['Gennemsnitsstrøm I_avg', Eng(R.IAvg, 'A', 5)]);
  GridRow(gridB, ['Brugbar kapacitet', F2(I.CmAh * I.Derate, '0.#') + ' mAh']);
  GridRow(gridB, ['Driftstid', F2(R.LifeH, '0.#') + ' h']);
  GridRow(gridB, ['', F2(R.LifeD, '0.#') + ' dage']);
  GridRow(gridB, ['', F2(R.LifeY, '0.00') + ' år']);
end;

{ ---------------------------------------------------------- 9. RC og 555 }

procedure TToolsFrame.BuildRCTab(Tab: TTabSheet);
var
  SB, Right, PCh: TPanel;
  G: TGroupBox;
begin
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'RC-led');
  edRR := MakeEngEdit(G, 'R', 'Ω', 10e3, @InputChanged);
  edRC := MakeEngEdit(G, 'C', 'F', 100e-9, @InputChanged);
  edRVcc := MakeEngEdit(G, 'V_CC', 'V', 5, @InputChanged);
  edRV0 := MakeEngEdit(G, 'Startspænding V_0', 'V', 0, @InputChanged);
  edRVth := MakeEngEdit(G, 'Tærskel V_th', 'V', 2.5, @InputChanged);
  edRVtp := MakeEngEdit(G, 'Schmitt V_T+', 'V', 3, @InputChanged);
  edRVtn := MakeEngEdit(G, 'Schmitt V_T−', 'V', 2, @InputChanged);
  MakeInfoLabel(G, 'Opladning: t = τ·ln((V_CC − V_0)/(V_CC − V_th)). Afladning fra V_CC: ' +
    't = τ·ln(V_CC/V_th). Schmitt-oscillator (inverter med R fra udgang til C): ' +
    't_H = τ·ln((V_CC − V_T−)/(V_CC − V_T+)), t_L = τ·ln(V_T+/V_T−).');
  Reg('rc_r', edRR); Reg('rc_c', edRC); Reg('rc_vcc', edRVcc); Reg('rc_v0', edRV0);
  Reg('rc_vth', edRVth); Reg('rc_vtp', edRVtp); Reg('rc_vtn', edRVtn);
  G := MakeGroup(SB, 'NE555');
  cbNMode := MakeCombo(G, 'Funktion', ['Astabil', 'Monostabil'], 0, @InputChanged);
  edNF := MakeEngEdit(G, 'Frekvens', 'Hz', 1e3, @InputChanged);
  edND := MakeEngEdit(G, 'Duty cycle (> 50 %)', '%', 60, @InputChanged);
  edNT := MakeEngEdit(G, 'Pulsvarighed', 's', 1e-3, @InputChanged);
  edNC := MakeEngEdit(G, 'C', 'F', 10e-9, @InputChanged);
  edNVcc := MakeEngEdit(G, 'V_CC', 'V', 5, @InputChanged);
  cbNSer := MakeCombo(G, 'E-serie for R', ESeriesItems(True), Ord(esE24), @InputChanged);
  MakeInfoLabel(G, 'Astabil: t_H = ln2·(R_A + R_B)·C, t_L = ln2·R_B·C. Monostabil: t = ln3·R·C ' +
    '≈ 1,1·R·C. Ideel 555 (tærskler 1/3 og 2/3 V_CC).');
  Reg('n5_mode', cbNMode); Reg('n5_f', edNF); Reg('n5_d', edND); Reg('n5_t', edNT); Reg('n5_c', edNC);
  Reg('n5_vcc', edNVcc); Reg('n5_ser', cbNSer);
  Right := RightPanel(Tab);
  PCh := TPanel.Create(Self);
  PCh.Parent := Right;
  PCh.Align := alBottom;
  PCh.Height := Px(300);
  PCh.BevelOuter := bvNone;
  PCh.Caption := '';
  chN := MakeChart(Self, PCh, 'NE555', 'Tid', 'Spænding [V]', False);
  chN.Align := alRight;
  chN.Width := Px(460);
  chR := MakeChart(Self, PCh, 'RC-opladning fra V_0', 'Tid', 'V_C [V]', False);
  chR.Align := alClient;
  chR.BottomAxis.Intervals.MinLength := Px(60);
  chR.BottomAxis.Intervals.MaxLength := Px(140);
  chN.BottomAxis.Intervals.MinLength := Px(60);
  chN.BottomAxis.Intervals.MaxLength := Px(140);
  sRTh := AddLine(chR, 'V_th', clB, 1, psDash);
  sRTp := AddLine(chR, 'V_T+', clC, 1, psDot);
  sRTn := AddLine(chR, 'V_T−', clE, 1, psDot);
  sRVc := AddLine(chR, 'V_C', clA, 2);
  sNOut := AddLine(chN, 'Udgang', clD, 1);
  sNVc := AddLine(chN, 'V_C', clA, 2);
  gridR := MakeResGrid(Right, alClient, 0, ['Størrelse', 'Værdi'], [320, 360]);
end;

procedure TToolsFrame.CalcRC;
var
  I: TRCTimeInput;
  R: TRCTimeResult;
  Q: T555QInput;
  N: T555QResult;
  k: Integer;
  Fac, TEnd: Double;
  U: string;
  X, Y: TDoubleDynArray;
  WV: TWCVarArray;
  WC, WO, WF, WD, WT: TWCResult;
begin
  GridClear(gridR);
  sRVc.Clear; sRTh.Clear; sRTp.Clear; sRTn.Clear; sNVc.Clear; sNOut.Clear;
  I.R := edRR.Value; I.C := edRC.Value; I.VCC := edRVcc.Value; I.V0 := edRV0.Value;
  I.VTh := edRVth.Value; I.VTPlus := edRVtp.Value; I.VTMinus := edRVtn.Value;
  R := AnalyzeRCTime(I);
  GridHead(gridR, 'RC-led');
  if not R.OK then
    GridRow(gridR, ['Fejl', R.Msg])
  else
  begin
    GridRow(gridR, ['τ = R·C', Eng(R.Tau, 's', 5)]);
    for k := 1 to 5 do
      GridRow(gridR, [Format('%dτ', [k]), Eng(k * R.Tau, 's') + Format('  (%s %% af springet)',
        [FloatToFixDot((1 - Exp(-k)) * 100, 1)])]);
    GridRow(gridR, ['Opladning V_0 → V_th', IfS(IsNan(R.TCharge), 'kræver V_0 < V_th < V_CC',
      Eng(R.TCharge, 's', 5))]);
    GridRow(gridR, ['Afladning V_CC → V_th', IfS(IsNan(R.TDischarge), 'kræver 0 < V_th < V_CC',
      Eng(R.TDischarge, 's', 5))]);
    if R.SchmittOK then
    begin
      GridRow(gridR, ['Schmitt-oscillator t_H / t_L', Eng(R.TH, 's') + ' / ' + Eng(R.TL, 's')]);
      GridRow(gridR, ['   frekvens / duty cycle', Eng(R.FOsc, 'Hz', 5) + ' / ' + F2(R.Duty, '0.0') + ' %']);
      GridRow(gridR, ['   hysterese', Eng(I.VTPlus - I.VTMinus, 'V')]);
    end
    else
      GridRow(gridR, ['Schmitt-oscillator', 'kræver 0 < V_T− < V_T+ < V_CC']);
    { fælles worst-case: R, C, V_CC (forsyning) og tærsklerne (reference) }
    RCTimeWorstCase(I, FGlobalWC, WV, WC, WO);
    if WC.OK or (WC.Msg <> '') then
      GridRow(gridR, ['Opladning → V_th worst-case', WCLineText(WV, WC, 's')]);
    if WO.OK or (WO.Msg <> '') then
      GridRow(gridR, ['Oscillatorfrekvens worst-case', WCLineText(WV, WO, 'Hz')]);
    TEnd := R.T[High(R.T)];
    TimeScale(TEnd, Fac, U);
    chR.BottomAxis.Title.Caption := 'Tid [' + U + ']';
    SetXYs(sRVc, R.T, R.VC, Fac, 1);
    SetLength(X, 2); SetLength(Y, 2);
    X[0] := 0; X[1] := TEnd * Fac;
    Y[0] := I.VTh; Y[1] := I.VTh;
    SetXYs(sRTh, X, Y, 1, 1);
    if R.SchmittOK then
    begin
      Y[0] := I.VTPlus; Y[1] := I.VTPlus;
      SetXYs(sRTp, X, Y, 1, 1);
      Y[0] := I.VTMinus; Y[1] := I.VTMinus;
      SetXYs(sRTn, X, Y, 1, 1);
    end;
  end;
  Q.Mode := T555Mode(EnsureRange(cbNMode.ItemIndex, 0, 1));
  Q.F := edNF.Value; Q.DutyPct := edND.Value; Q.TPulse := edNT.Value; Q.C := edNC.Value;
  Q.VCC := edNVcc.Value; Q.Series := SeriesFromCombo(cbNSer);
  N := Analyze555Q(Q);
  GridHead(gridR, 'NE555 ' + LowerCase(cbNMode.Text));
  if not N.OK then
  begin
    GridRow(gridR, ['Fejl', N.Msg]);
    Exit;
  end;
  if Q.Mode = m5Astable then
  begin
    GridRow(gridR, ['R_A (ideel → E-serie)', Eng(N.RAIdeal, 'Ω', 5) + '  →  ' + Eng(N.RA, 'Ω')]);
    GridRow(gridR, ['R_B (ideel → E-serie)', Eng(N.RBIdeal, 'Ω', 5) + '  →  ' + Eng(N.RB, 'Ω')]);
    GridRow(gridR, ['Faktisk frekvens', Eng(N.F, 'Hz', 5) + Format('  (%s %%)',
      [F2((N.F / Q.F - 1) * 100, '0.00')])]);
    GridRow(gridR, ['Faktisk duty cycle', F2(N.DutyPct, '0.00') + ' %']);
    GridRow(gridR, ['t_H / t_L', Eng(N.TH, 's') + ' / ' + Eng(N.TL, 's')]);
    GridRow(gridR, ['Første periode efter tænd (fra 0 V)', Eng(N.TFirst, 's')]);
  end
  else
  begin
    GridRow(gridR, ['R (ideel → E-serie)', Eng(N.RAIdeal, 'Ω', 5) + '  →  ' + Eng(N.RA, 'Ω')]);
    GridRow(gridR, ['Faktisk pulsvarighed', Eng(N.TPulse, 's', 5) + Format('  (%s %%)',
      [F2((N.TPulse / Q.TPulse - 1) * 100, '0.00')])]);
  end;
  { fælles worst-case: E-serie-R, C og 555'ens interne tærskel-/timingspredning }
  T555QWorstCase(Q, N, FGlobalWC, WV, WF, WD, WT);
  if WF.OK then
    GridRow(gridR, ['Frekvens worst-case', WCLineText(WV, WF, 'Hz')]);
  if WD.OK then
    GridRow(gridR, ['Duty cycle worst-case', F2(WD.Min, '0.00') + ' … ' + F2(WD.Max, '0.00') + ' %']);
  if WT.OK then
    GridRow(gridR, ['Pulsvarighed worst-case', WCLineText(WV, WT, 's')]);
  if Length(N.T) > 1 then
  begin
    TimeScale(N.T[High(N.T)], Fac, U);
    chN.BottomAxis.Title.Caption := 'Tid [' + U + ']';
    SetXYs(sNVc, N.T, N.VC, Fac, 1);
    SetXYs(sNOut, N.T, N.VOut, Fac, 1);
  end;
end;

{ ------------------------------------------------------------- 10. kabel }

procedure TToolsFrame.BuildCableTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TCableInput;
begin
  D := DefaultCable;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Kabel');
  cbCMat := MakeCombo(G, 'Leder', ['Kobber', 'Aluminium'], 0, @InputChanged);
  cbCSys := MakeCombo(G, 'System', ['DC / 1-faset (2·L)', '3-faset (√3·L)'], 0, @InputChanged);
  edCT := MakeEngEdit(G, 'Ledertemperatur', '°C', D.TempC, @InputChanged);
  edCLen := MakeEngEdit(G, 'Længde (én vej)', 'm', D.Length, @InputChanged);
  edCI := MakeEngEdit(G, 'Strøm', 'A', D.I, @InputChanged);
  cbCAMode := MakeCombo(G, 'Tværsnit angives', ['mm²', 'AWG'], 0, @InputChanged);
  edCArea := MakeEngEdit(G, 'Tværsnit', 'mm²', 1.5, @InputChanged);
  edCArea.Plain := True;
  edCArea.SetValue(1.5);
  cbCAWG := MakeCombo(G, 'AWG', AWGItems, 16 - AWGMin, @InputChanged);
  edCVs := MakeEngEdit(G, 'Kildespænding', 'V', D.VSource, @InputChanged);
  G := MakeGroup(SB, 'Syntese');
  cbCDMode := MakeCombo(G, 'Største fald angives', ['i volt', 'i % af kilden'], 1, @InputChanged);
  edCDv := MakeEngEdit(G, 'Største ΔV', '', 3, @InputChanged);
  MakeInfoLabel(G, 'ρ(T) = ρ20·(1 + α·(T − 20 °C)); Cu: 17,241 nΩ·m, α = 0,00393/K. Al: ' +
    '28,264 nΩ·m, α = 0,00403/K. Standardtværsnit efter IEC 60228.');
  Reg('ca_mat', cbCMat); Reg('ca_sys', cbCSys); Reg('ca_t', edCT); Reg('ca_len', edCLen);
  Reg('ca_i', edCI); Reg('ca_amode', cbCAMode); Reg('ca_area', edCArea); Reg('ca_awg', cbCAWG);
  Reg('ca_vs', edCVs); Reg('ca_dmode', cbCDMode); Reg('ca_dv', edCDv);
  Right := RightPanel(Tab);
  gridC := MakeResGrid(Right, alClient, 0, ['Størrelse', 'Værdi'], [320, 400]);
end;

procedure TToolsFrame.CalcCable;
var
  I: TCableInput;
  R: TCableResult;
  WR: TWCResult;
  WV: TWCVarArray;
begin
  GridClear(gridC);
  I.Material := TCableMaterial(EnsureRange(cbCMat.ItemIndex, 0, 1));
  I.System := TCableSystem(EnsureRange(cbCSys.ItemIndex, 0, 1));
  I.TempC := edCT.Value; I.Length := edCLen.Value; I.I := edCI.Value;
  if cbCAMode.ItemIndex = 1 then I.AreaM2 := AWGArea(cbCAWG.ItemIndex + AWGMin)
  else I.AreaM2 := edCArea.Value * 1e-6;
  I.VSource := edCVs.Value;
  if cbCDMode.ItemIndex = 1 then I.DVMax := edCDv.Value / 100 * I.VSource
  else I.DVMax := edCDv.Value;
  R := AnalyzeCable(I);
  if not R.OK then
  begin
    GridRow(gridC, ['Fejl', R.Msg]);
    Exit;
  end;
  GridHead(gridC, 'Spændingsfald');
  GridRow(gridC, ['Tværsnit', FloatToStrDot(I.AreaM2 * 1e6, 5) + ' mm²  (≈ AWG ' +
    F2(R.AWGEq, '0.0') + ')']);
  GridRow(gridC, ['Resistivitet ved ' + F2(I.TempC, '0.#') + ' °C', FloatToStrDot(R.Rho * 1e9, 5) + ' nΩ·m']);
  GridRow(gridC, ['Modstand pr. leder', Eng(R.RCond, 'Ω', 5)]);
  GridRow(gridC, ['ΔV', Eng(R.DV, 'V', 5) + Format('  (%s %%)', [F2(R.DVPct, '0.00')])]);
  GridRow(gridC, ['Spænding ved lasten', Eng(R.VLoad, 'V', 5)]);
  GridRow(gridC, ['Effekttab i kablet', Eng(R.PLoss, 'W')]);
  { fælles worst-case: lederen ved T_min..T_max og kildespændingens tolerance }
  WR := CableWorstCase(I, FGlobalWC, WV);
  GridRow(gridC, [Format('V_last worst-case (leder %s … %s °C)', [F2(FGlobalWC.TMin, '0.#'),
    F2(FGlobalWC.TMax, '0.#')]), WCLineText(WV, WR, 'V', 5)]);
  GridHead(gridC, 'Syntese for ΔV ≤ ' + Eng(I.DVMax, 'V'));
  if IsNan(R.AMin) then
    GridRow(gridC, ['', 'Kræver ΔV_max > 0 og I > 0'])
  else
  begin
    GridRow(gridC, ['Mindste tværsnit', FloatToStrDot(R.AMin * 1e6, 5) + ' mm²']);
    if Fin(R.AStd) then
      GridRow(gridC, ['Standardtværsnit (IEC 60228)', FloatToStrDot(R.AStd * 1e6, 4) + ' mm²'])
    else
      GridRow(gridC, ['Standardtværsnit (IEC 60228)', 'større end 630 mm²: brug parallelle ledere']);
    if R.AWGStd >= AWGMin then
      GridRow(gridC, ['Nærmeste AWG', 'AWG ' + AWGName(R.AWGStd) + Format('  (%s mm²)',
        [FloatToStrDot(AWGArea(R.AWGStd) * 1e6, 4)])])
    else
      GridRow(gridC, ['Nærmeste AWG', 'større end AWG 0000']);
  end;
end;

{ ------------------------------------------------------------- 11. filtre }

procedure TToolsFrame.BuildFilterTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TPFInput;
  Items: array of string;
  k: TPFKind;
  PB: TPanel;
  Spl: TSplitter;
begin
  D := DefaultPF;
  Items := nil;
  SetLength(Items, Ord(High(TPFKind)) + 1);
  for k := Low(TPFKind) to High(TPFKind) do Items[Ord(k)] := PFNames[k];
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Filter');
  cbFKind := MakeCombo(G, 'Type', Items, Ord(D.Kind), @InputChanged);
  edFFc := MakeEngEdit(G, 'f_c (RC/RL) / f0 (LC)', 'Hz', D.FC, @InputChanged);
  edFQ := MakeEngEdit(G, 'Q (kun LC)', '', D.Q, @InputChanged);
  edFFix := MakeEngEdit(G, 'Fast komponent', '', D.Fixed, @InputChanged);
  lblFFix := MakeInfoLabel(G, '');
  cbFRSer := MakeCombo(G, 'E-serie R', ESeriesItems(True), Ord(D.SeriesR), @InputChanged);
  cbFCSer := MakeCombo(G, 'E-serie C', ESeriesItems(True), Ord(D.SeriesC), @InputChanged);
  cbFLSer := MakeCombo(G, 'E-serie L', ESeriesItems(True), Ord(D.SeriesL), @InputChanged);
  MakeInfoLabel(G, 'RC: R i serie og C til GND (lavpas) eller omvendt. RL: L i serie og R til GND ' +
    '(lavpas) eller omvendt. LC: serie-R-L og C til GND (lavpas) eller serie-R-C og L til GND ' +
    '(højpas); Q = √(L/C)/R, ζ = 1/(2Q). Ubelastet udgang og ideel kilde.');
  Reg('pf_kind', cbFKind); Reg('pf_fc', edFFc); Reg('pf_q', edFQ); Reg('pf_fix', edFFix);
  Reg('pf_rser', cbFRSer); Reg('pf_cser', cbFCSer); Reg('pf_lser', cbFLSer);
  Right := RightPanel(Tab);
  PB := TPanel.Create(Self);
  PB.Parent := Right;
  PB.Align := alBottom;
  PB.Height := Px(440);
  PB.BevelOuter := bvNone;
  PB.Caption := '';
  Spl := TSplitter.Create(Self);
  Spl.Parent := Right;
  Spl.Align := alBottom;
  Spl.Top := PB.Top - 1;
  Spl.Height := Px(5);
  chFP := AddChart(PB, alBottom, Px(190), '', 'Frekvens', 'Fase [°]', True);
  chFM := AddChart(PB, alClient, 0, 'Bode-plot', '', 'Forstærkning [dB]', True);
  sFMI := AddLine(chFM, 'Ideel', clD, 2, psDash);
  sFMA := AddLine(chFM, 'E-serie', clA, 2);
  sFPI := AddLine(chFP, 'Ideel', clD, 2, psDash);
  sFPA := AddLine(chFP, 'E-serie', clA, 2);
  gridF := MakeResGrid(Right, alClient, 0, ['Størrelse', 'Ideel', 'E-serie'], [260, 180, 180]);
end;

procedure TToolsFrame.CalcFilter;
var
  I: TPFInput;
  R: TPFResult;
  WR: TWCResult;
  WV: TWCVarArray;
begin
  GridClear(gridF);
  sFMI.Clear; sFMA.Clear; sFPI.Clear; sFPA.Clear;
  I.Kind := TPFKind(EnsureRange(cbFKind.ItemIndex, 0, Ord(High(TPFKind))));
  I.FC := edFFc.Value; I.Q := edFQ.Value; I.Fixed := edFFix.Value;
  I.SeriesR := SeriesFromCombo(cbFRSer); I.SeriesC := SeriesFromCombo(cbFCSer);
  I.SeriesL := SeriesFromCombo(cbFLSer);
  R := AnalyzePF(I);
  if not R.OK then
  begin
    GridRow(gridF, ['Fejl', R.Msg]);
    Exit;
  end;
  if not IsNan(R.RI) then GridRow(gridF, ['R', Eng(R.RI, 'Ω', 5), Eng(R.RE, 'Ω')]);
  if not IsNan(R.LI) then GridRow(gridF, ['L', Eng(R.LI, 'H', 5), Eng(R.LE, 'H')]);
  if not IsNan(R.CI) then GridRow(gridF, ['C', Eng(R.CI, 'F', 5), Eng(R.CE, 'F')]);
  GridRow(gridF, ['−3 dB-frekvens', Eng(R.F3Ideal, 'Hz', 5), Eng(R.F3Act, 'Hz', 5)]);
  GridRow(gridF, ['Fase ved −3 dB-frekvensen', '', F2(R.PhAtF3, '0.00') + '°']);
  if I.Kind in [pfLCLP, pfLCHP] then
  begin
    GridRow(gridF, ['f0 = 1/(2π√(LC))', Eng(I.FC, 'Hz', 5), Eng(R.F0Act, 'Hz', 5)]);
    GridRow(gridF, ['Q / ζ', F2(I.Q, '0.0000') + ' / ' + F2(1 / (2 * I.Q), '0.0000'),
      F2(R.QAct, '0.0000') + ' / ' + F2(R.Zeta, '0.0000')]);
  end
  else
    GridRow(gridF, ['τ', '', Eng(1 / (2 * Pi * R.F3Act), 's')]);
  { fælles worst-case: de valgte E-serie-komponenter med R-, L- og C-tolerance + TK }
  WR := PFWorstCase(I, R, FGlobalWC, WV);
  if WR.OK then
    GridRow(gridF, ['−3 dB-frekvens worst-case', WCSpreadPct(WR), WCMinMaxText(WR, 'Hz', 4)]);
  if WR.OK then
    GridRow(gridF, ['   største bidrag', '', WCContribText(WV, WR, 3)])
  else if WR.Msg <> '' then
    GridRow(gridF, ['−3 dB-frekvens worst-case', WR.Msg]);
  SetXYs(sFMI, R.F, R.MagI, 1, 1);
  SetXYs(sFMA, R.F, R.MagA, 1, 1);
  SetXYs(sFPI, R.F, R.PhI, 1, 1);
  SetXYs(sFPA, R.F, R.PhA, 1, 1);
end;

{ ------------------------------------------------------- 12. feedback-deler }

procedure TToolsFrame.BuildFBTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TFBInput;
begin
  D := DefaultFB;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Regulator (datablad)');
  edFBVout := MakeEngEdit(G, 'Ønsket V_out', 'V', D.Vout, @InputChanged);
  edFBVref := MakeEngEdit(G, 'V_ref (V_FB) typisk', 'V', D.Vref, @InputChanged);
  edFBVrefTol := MakeEngEdit(G, 'V_ref-tolerance ±', '%', D.VrefTolPct, @InputChanged);
  edFBIfb := MakeEngEdit(G, 'I_FB maks. (bias)', 'A', D.Ifb, @InputChanged);
  MakeInfoLabel(G, 'R1 sidder mellem V_out og FB, R2 mellem FB og GND: ' +
    'V_out = V_ref·(1 + R1/R2) + I_FB·R1. Brug V_ref-tolerancen over hele temperaturområdet ' +
    'fra databladet (min./maks.-kolonnen).');
  Reg('fb_vout', edFBVout); Reg('fb_vref', edFBVref); Reg('fb_vreftol', edFBVrefTol);
  Reg('fb_ifb', edFBIfb);
  G := MakeGroup(SB, 'Modstande');
  cbFBMode := MakeCombo(G, 'Valg af R2', ['Ud fra deler-strøm', 'Låst R2'], 0, @InputChanged);
  edFBIdiv := MakeEngEdit(G, 'Deler-strøm', 'A', D.Idiv, @InputChanged);
  edFBR2 := MakeEngEdit(G, 'Låst R2', 'Ω', D.R2Lock, @InputChanged);
  cbFBSer := MakeCombo(G, 'E-serie', ESeriesItems(False), Ord(D.Series), @InputChanged);
  edFBTol := MakeEngEdit(G, 'R-tolerance ±', '%', D.RTolPct, @InputChanged);
  edFBTC := MakeEngEdit(G, 'Temperaturkoeff. ±', 'ppm/K', D.RTCppm, @InputChanged);
  edFBdT := MakeEngEdit(G, 'ΔT fra 25 °C', 'K', D.DeltaT, @InputChanged);
  chkFBGlobal := MakeCheck(G, 'Brug fælles worst-case-indstillinger', True, @InputChanged);
  MakeInfoLabel(G, 'Fælles indstillinger (Ctrl+W): R-tolerance, R-TK og største ΔT fra 25 °C ' +
    'i temperaturområdet. Deler-strømmen bør være mindst ca. 100 gange I_FB, så bias-strømmen ' +
    'ikke flytter V_out mærkbart. Låst R2 bruges, når databladet foreskriver R2 (fx 10 kΩ).');
  Reg('fb_mode', cbFBMode); Reg('fb_idiv', edFBIdiv); Reg('fb_r2', edFBR2); Reg('fb_ser', cbFBSer);
  Reg('fb_tol', edFBTol); Reg('fb_tc', edFBTC); Reg('fb_dt', edFBdT); Reg('fb_wcg', chkFBGlobal);
  G := MakeGroup(SB, 'Krav og kontrol');
  edFBReq := MakeEngEdit(G, 'Krav til V_out ±', '%', D.VoutTolReqPct, @InputChanged);
  edFBR1o := MakeEngEdit(G, 'Eget R1 (0 = intet)', 'Ω', 0, @InputChanged);
  edFBR2o := MakeEngEdit(G, 'Eget R2 (0 = intet)', 'Ω', 0, @InputChanged);
  MakeInfoLabel(G, 'Worst case regner alle hjørner af V_ref-tolerance, R-tolerance + TK·ΔT ' +
    '(R1 og R2 hver sin vej) og I_FB-fortegn. RSS er den statistiske spredning (1σ-agtig ' +
    'sum af kvadrater) og er typisk langt mindre.');
  Reg('fb_req', edFBReq); Reg('fb_r1own', edFBR1o); Reg('fb_r2own', edFBR2o);
  Right := RightPanel(Tab);
  chFB := AddChart(Right, alBottom, Px(240), 'Worst-case-bånd pr. kandidat', 'Kandidat (#)',
    'V_out [V]', False);
  sFBHi := AddLine(chFB, 'Krav maks.', clD, 1, psDash);
  sFBLo := AddLine(chFB, 'Krav min.', clD, 1, psDash);
  sFBMax := AddLine(chFB, 'V_max', clB, 1);
  sFBMin := AddLine(chFB, 'V_min', clC, 1);
  sFBNom := AddLine(chFB, 'Nominel', clA, 1);
  sFBMax.ShowPoints := True; sFBMax.Pointer.Style := psTriangle; sFBMax.LinePen.Style := psClear;
  sFBMin.ShowPoints := True; sFBMin.Pointer.Style := psDownTriangle; sFBMin.LinePen.Style := psClear;
  sFBNom.ShowPoints := True; sFBNom.Pointer.Style := psCircle; sFBNom.LinePen.Style := psClear;
  gridFBK := MakeResGrid(Right, alTop, Px(22) * 9 + Px(8), ['Nøgletal', 'Værdi'], [300, 520]);
  gridFB := MakeResGrid(Right, alClient, 0, ['#', 'R1 / R2', 'V_out nom.', 'E-fejl',
    'V_min … V_max', 'WC ±', 'RSS ±', 'I_deler', 'Krav'], [40, 170, 90, 70, 150, 64, 64, 80, 50]);
end;

procedure TToolsFrame.CalcFB;
var
  I: TFBInput;
  R: TFBResult;
  k, n: Integer;
  X, Y1, Y2, Y3, XL, YH, YL: TDoubleDynArray;
  RowTag, KravS: string;
begin
  X := nil; Y1 := nil; Y2 := nil; Y3 := nil; XL := nil; YH := nil; YL := nil;
  GridClear(gridFB);
  GridClear(gridFBK);
  sFBMax.Clear; sFBMin.Clear; sFBNom.Clear; sFBHi.Clear; sFBLo.Clear;
  I := DefaultFB;
  I.Vout := edFBVout.Value;
  I.Vref := edFBVref.Value;
  I.VrefTolPct := edFBVrefTol.Value;
  I.Ifb := edFBIfb.Value;
  I.LockR2 := cbFBMode.ItemIndex = 1;
  I.Idiv := edFBIdiv.Value;
  I.R2Lock := edFBR2.Value;
  I.Series := SeriesFromCombo(cbFBSer);
  { fælles indstillinger: felterne vises med de globale værdier og låses }
  edFBTol.Enabled := not chkFBGlobal.Checked;
  edFBTC.Enabled := not chkFBGlobal.Checked;
  edFBdT.Enabled := not chkFBGlobal.Checked;
  if chkFBGlobal.Checked then
  begin
    FUpdating := True;
    try
      edFBTol.SetValue(FGlobalWC.RTolPct);
      edFBTC.SetValue(FGlobalWC.RTCppm);
      edFBdT.SetValue(WCMaxDT(FGlobalWC));
    finally
      FUpdating := False;
    end;
  end;
  I.RTolPct := edFBTol.Value;
  I.RTCppm := edFBTC.Value;
  I.DeltaT := edFBdT.Value;
  I.VoutTolReqPct := edFBReq.Value;
  if not Fin(I.VoutTolReqPct) then I.VoutTolReqPct := 0;
  I.R1Own := edFBR1o.Value;
  I.R2Own := edFBR2o.Value;
  if not Fin(I.R1Own) then I.R1Own := 0;
  if not Fin(I.R2Own) then I.R2Own := 0;
  R := AnalyzeFB(I);
  if not R.OK then
  begin
    GridRow(gridFBK, ['Fejl', R.Msg]);
    Exit;
  end;
  n := Length(R.Pairs);
  SetLength(X, n); SetLength(Y1, n); SetLength(Y2, n); SetLength(Y3, n);
  for k := 0 to n - 1 do
    with R.Pairs[k] do
    begin
      if Own then RowTag := 'eget' else RowTag := IntToStr(k + 1);
      if I.VoutTolReqPct > 0 then KravS := IfS(Meets, 'OK', 'NEJ') else KravS := '—';
      GridRow(gridFB, [RowTag, Eng(R1, 'Ω') + ' / ' + Eng(R2, 'Ω'), Eng(VNom, 'V', 5),
        FloatToStrDot(ErrPct, 3) + ' %', Eng(VMin, 'V', 5) + ' … ' + Eng(VMax, 'V', 5),
        FloatToStrDot(WCPct, 3) + ' %', FloatToStrDot(RSSPct, 3) + ' %', Eng(IDivA, 'A', 3), KravS]);
      X[k] := k + 1; Y1[k] := VMax; Y2[k] := VMin; Y3[k] := VNom;
    end;
  SetXYs(sFBMax, X, Y1, 1, 1);
  SetXYs(sFBMin, X, Y2, 1, 1);
  SetXYs(sFBNom, X, Y3, 1, 1);
  if (I.VoutTolReqPct > 0) and (n > 0) then
  begin
    SetLength(XL, 2); SetLength(YH, 2); SetLength(YL, 2);
    XL[0] := 0.5; XL[1] := n + 0.5;
    YH[0] := I.Vout * (1 + I.VoutTolReqPct / 100); YH[1] := YH[0];
    YL[0] := I.Vout * (1 - I.VoutTolReqPct / 100); YL[1] := YL[0];
    SetXYs(sFBHi, XL, YH, 1, 1);
    SetXYs(sFBLo, XL, YL, 1, 1);
  end;
  GridRow(gridFBK, ['Forstærkning V_out/V_ref', FloatToStrDot(R.Gain, 5)]);
  GridRow(gridFBK, ['Følsomhed pr. modstand (1 - V_ref/V_out)', FloatToStrDot(R.Sens, 4) + ' %/%']);
  GridRow(gridFBK, ['R-afvigelse (tolerance + TK·ΔT)', '±' + FloatToStrDot(R.ERPct, 3) + ' %']);
  if (n > 0) and not R.Pairs[0].Own then
  begin
    GridRow(gridFBK, ['Bedste kandidat (#1): R1 / R2', Eng(R.Pairs[0].R1, 'Ω') + ' / ' +
      Eng(R.Pairs[0].R2, 'Ω') + '   (worst case ±' + FloatToStrDot(R.Pairs[0].WCPct, 3) + ' %)']);
    GridRow(gridFBK, ['Effekt i R1 / R2 (#1)', Eng(R.Pairs[0].P1, 'W', 3) + ' / ' +
      Eng(R.Pairs[0].P2, 'W', 3)]);
    GridRow(gridFBK, ['I_FB-bidrag til V_out (#1)', FloatToStrDot(R.Pairs[0].IfbErrPct, 3) + ' %']);
  end;
  if I.VoutTolReqPct > 0 then
  begin
    if IsNan(R.RTolMaxPct) then
      GridRow(gridFBK, ['Største R-tolerance der klarer kravet', 'umuligt – V_ref-tolerance, ' +
        'E-fejl og TK·ΔT bruger allerede hele budgettet'])
    else
      GridRow(gridFBK, ['Største R-tolerance der klarer kravet', '±' +
        FloatToStrDot(R.RTolMaxPct, 3) + ' % (lineariseret, med valgt TK·ΔT)']);
  end;
end;

{ ============================================================ hændelser }

procedure TToolsFrame.UpdateVisibility;
var
  K: Integer;
begin
  K := cbTKind.ItemIndex;
  edTVin.Enabled := K = 0; edTVout.Enabled := K = 0; edTIL.Enabled := K = 0; edTIQ.Enabled := K = 0;
  edTIrms.Enabled := K = 1; edTRds.Enabled := K = 1; edTAlpha.Enabled := K = 1;
  edTP.Enabled := K = 2;
  edPZ0.Enabled := cbPZ0.ItemIndex = 3;
  edNF.Enabled := cbNMode.ItemIndex = 0;
  edND.Enabled := cbNMode.ItemIndex = 0;
  edNT.Enabled := cbNMode.ItemIndex = 1;
  edCArea.Enabled := cbCAMode.ItemIndex = 0;
  cbCAWG.Enabled := cbCAMode.ItemIndex = 1;
  edFQ.Enabled := cbFKind.ItemIndex >= Ord(pfLCLP);
  edFBIdiv.Enabled := cbFBMode.ItemIndex = 0;
  edFBR2.Enabled := cbFBMode.ItemIndex = 1;
  cbFLSer.Enabled := cbFKind.ItemIndex >= Ord(pfRLLP);
  cbFCSer.Enabled := not (cbFKind.ItemIndex in [Ord(pfRLLP), Ord(pfRLHP)]);
  case TPFKind(EnsureRange(cbFKind.ItemIndex, 0, Ord(High(TPFKind)))) of
    pfRLLP, pfRLHP:
      begin
        edFFix.UnitStr := 'Ω';
        lblFFix.Caption := 'Fast komponent = R; L beregnes.';
      end;
  else
    edFFix.UnitStr := 'F';
    if cbFKind.ItemIndex >= Ord(pfLCLP) then
      lblFFix.Caption := 'Fast komponent = C; L og serie-R beregnes.'
    else
      lblFFix.Caption := 'Fast komponent = C; R beregnes.';
  end;
  if cbCDMode.ItemIndex = 1 then edCDv.UnitStr := '%' else edCDv.UnitStr := 'V';
  RestackGroups(Self);
end;

procedure TToolsFrame.InputChanged(Sender: TObject);
begin
  if FUpdating then Exit;
  if (Sender = cbTKind) or (Sender = cbPZ0) or (Sender = cbNMode) or (Sender = cbCAMode) or
    (Sender = cbFKind) or (Sender = cbCDMode) or (Sender = cbFBMode) then UpdateVisibility;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TToolsFrame.GridEdited(Sender: TObject; ACol, ARow: Integer; const Value: string);
begin
  InputChanged(Sender);
end;

procedure TToolsFrame.CountChanged(Sender: TObject);
begin
  if FUpdating then Exit;
  if Sender = spVCnt then
  begin
    SetRows(gridVIn, EnsureRange(spVCnt.Value, 1, ToolMaxRows), VDivDefaults);
    gridVIn.Cells[2, gridVIn.RowCount - 1] := '—';
  end
  else if Sender = spICnt then
    SetRows(gridIIn, EnsureRange(spICnt.Value, 1, ToolMaxRows), IDivDefaults)
  else if Sender = spACnt then
    SetRows(gridAIn, EnsureRange(spACnt.Value, 2, ToolMaxRows), RCAttDefaults);
  InputChanged(Sender);
end;

procedure TToolsFrame.TimerFired(Sender: TObject);
begin
  FTimer.Enabled := False;
  Recalculate;
end;

procedure TToolsFrame.Recalculate;
begin
  CalcUnits;
  CalcDB;
  CalcNet;
  CalcVDiv;
  CalcIDiv;
  CalcRCAtt;
  CalcTherm;
  CalcBatt;
  CalcRC;
  CalcCable;
  CalcFilter;
  CalcFB;
end;

procedure TToolsFrame.SetGlobalESeries(S: TESeries);
begin
  inherited SetGlobalESeries(S);
  if (S = esExact) or FUpdating then Exit;
  { kun valg der udelukkende vælger modstande følger værktøjslinjen }
  FUpdating := True;
  try
    cbPdSer.ItemIndex := Ord(S);
    cbVSer.ItemIndex := Ord(S);
    cbNSer.ItemIndex := Ord(S);
    cbFRSer.ItemIndex := Ord(S);
    cbFBSer.ItemIndex := Ord(S);
  finally
    FUpdating := False;
  end;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

{ ============================================================ projektfil }

procedure TToolsFrame.SaveGrid(Obj: TJSONObject; const Key: string; G: TStringGrid; NCols: Integer);
var
  Arr, Row: TJSONArray;
  r, c: Integer;
begin
  Arr := TJSONArray.Create;
  for r := 1 to G.RowCount - 1 do
  begin
    Row := TJSONArray.Create;
    for c := 1 to NCols do Row.Add(G.Cells[c, r]);
    Arr.Add(Row);
  end;
  Obj.Add(Key, Arr);
end;

procedure TToolsFrame.LoadGrid(Obj: TJSONObject; const Key: string; G: TStringGrid;
  NCols: Integer; Spin: TSpinEdit);
var
  Arr: TJSONArray;
  Row: TJSONData;
  r, c, n: Integer;
begin
  Arr := JSONGetArray(Obj, Key);
  if (Arr = nil) or (Arr.Count < 1) then Exit;
  n := EnsureRange(Arr.Count, Spin.MinValue, Spin.MaxValue);
  Spin.Value := n;
  G.RowCount := n + 1;
  for r := 1 to n do
  begin
    G.Cells[0, r] := IntToStr(r);
    for c := 1 to NCols do G.Cells[c, r] := '';
    if r - 1 < Arr.Count then
    begin
      Row := Arr.Items[r - 1];
      if Row is TJSONArray then
        for c := 1 to Min(NCols, TJSONArray(Row).Count) do
          G.Cells[c, r] := TJSONArray(Row).Items[c - 1].AsString;
    end;
  end;
end;

procedure TToolsFrame.SaveState(Obj: TJSONObject);
var
  k: Integer;
  C: TControl;
begin
  inherited SaveState(Obj);
  for k := 0 to High(FState) do
  begin
    C := FState[k].Ctl;
    if C is TEngEdit then Obj.Add(FState[k].Key, TEngEdit(C).Text)
    else if C is TComboBox then Obj.Add(FState[k].Key, TComboBox(C).ItemIndex)
    else if C is TCheckBox then Obj.Add(FState[k].Key, TCheckBox(C).Checked)
    else if C is TSpinEdit then Obj.Add(FState[k].Key, TSpinEdit(C).Value);
  end;
  Obj.Add('db_levels', edDLevels.Text);
  SaveGrid(Obj, 'vd_rows', gridVIn, 2);
  SaveGrid(Obj, 'id_rows', gridIIn, 1);
  SaveGrid(Obj, 'ra_rows', gridAIn, 2);
  Obj.Add('page', FPages.ActivePageIndex);
end;

procedure TToolsFrame.LoadState(Obj: TJSONObject);
var
  k, U: Integer;
  C: TControl;
  Key: string;
begin
  if Obj = nil then Exit;
  FUpdating := True;
  try
    for k := 0 to High(FState) do
    begin
      C := FState[k].Ctl;
      Key := FState[k].Key;
      if Obj.Find(Key) = nil then Continue;
      if C is TEngEdit then TEngEdit(C).Text := JSONGetStr(Obj, Key, TEngEdit(C).Text)
      else if C is TComboBox then
      begin
        U := JSONGetInt(Obj, Key, TComboBox(C).ItemIndex);
        if (U >= 0) and (U < TComboBox(C).Items.Count) then TComboBox(C).ItemIndex := U;
      end
      else if C is TCheckBox then TCheckBox(C).Checked := JSONGetBool(Obj, Key, TCheckBox(C).Checked)
      else if C is TSpinEdit then TSpinEdit(C).Value := JSONGetInt(Obj, Key, TSpinEdit(C).Value);
    end;
    if Obj.Find('db_levels') <> nil then edDLevels.Text := JSONGetStr(Obj, 'db_levels', edDLevels.Text);
    { projekter fra før Etape 15 beholder deres egne tolerancer }
    if (Obj.Find('fb_wcg') = nil) and (Obj.Find('fb_tol') <> nil) then chkFBGlobal.Checked := False;
    LoadGrid(Obj, 'vd_rows', gridVIn, 2, spVCnt);
    LoadGrid(Obj, 'id_rows', gridIIn, 1, spICnt);
    LoadGrid(Obj, 'ra_rows', gridAIn, 2, spACnt);
    { spin-felter uden tabel (gamle filer): tabellen følger antallet }
    if gridVIn.RowCount - 1 <> spVCnt.Value then SetRows(gridVIn, spVCnt.Value, VDivDefaults);
    if gridIIn.RowCount - 1 <> spICnt.Value then SetRows(gridIIn, spICnt.Value, IDivDefaults);
    if gridAIn.RowCount - 1 <> spACnt.Value then SetRows(gridAIn, spACnt.Value, RCAttDefaults);
    k := EnsureRange(cbBChem.ItemIndex, 0, High(BattChems));
    lblBNote.Caption := BattChems[k].Note;
    FPages.ActivePageIndex := EnsureRange(JSONGetInt(Obj, 'page', 0), 0, FPages.PageCount - 1);
  finally
    FUpdating := False;
  end;
  UpdateVisibility;
  Recalculate;
end;

procedure TToolsFrame.ResetToDefaults;
var
  PD: TPadInput;
  TD: TThermInput;
  CD: TCableInput;
  FD: TPFInput;
  FB: TFBInput;
  k: Integer;
const
  YDef: array[0..5] of Double = (10, 0, 20, 0, 30, 0);

  function Ser(Def: TESeries): Integer;
  begin
    if FGlobalSeries = esExact then Result := Ord(Def) else Result := Ord(FGlobalSeries);
  end;

begin
  PD := DefaultPad; TD := DefaultTherm; CD := DefaultCable; FD := DefaultPF; FB := DefaultFB;
  FUpdating := True;
  try
    edValue.Text := '12k345'; cbKind.ItemIndex := 0; cbSeries.ItemIndex := Ord(esE24);
    cbMode.ItemIndex := 2; edLocked.Text := '0';
    cbAWGMode.ItemIndex := 0; edAWG.SetValue(24);
    edPVal.SetValue(0); cbPUnit.ItemIndex := 0; cbPZ0.ItemIndex := 0; edPZ0.SetValue(50);
    edDP1.SetValue(1e-3); edDP2.SetValue(2e-3); edDV1.SetValue(1); edDV2.SetValue(2); edDdB.SetValue(3);
    edDLevels.Text := '-10; -10; -13';
    edDLvl.SetValue(0); cbDUnit.ItemIndex := 0; edDZ0.SetValue(50); edDVfs.SetValue(1);
    edDCar.SetValue(0); edDSpur.SetValue(-60);
    cbYDir.ItemIndex := 0;
    for k := 0 to 5 do edY[k].SetValue(YDef[k]);
    cbPdKind.ItemIndex := Ord(PD.Kind); edPdA.SetValue(PD.AdB); edPdZin.SetValue(PD.Zin);
    edPdZout.SetValue(PD.Zout); edPdPin.SetValue(PD.Pin); cbPdSer.ItemIndex := Ser(PD.Series);
    edVVin.SetValue(12); spVCnt.Value := 3;
    gridVIn.RowCount := 1;
    SetRows(gridVIn, 3, VDivDefaults);
    gridVIn.Cells[2, 3] := '—';
    edVOut.SetValue(3.3); edVRtot.SetValue(100e3); cbVSer.ItemIndex := Ser(esE24);
    cbIMode.ItemIndex := 0; edIVal.SetValue(0.1); spICnt.Value := 3;
    gridIIn.RowCount := 1;
    SetRows(gridIIn, 3, IDivDefaults);
    gridIIn.Cells[1, 2] := '2k2';
    gridIIn.Cells[1, 3] := '4k7';
    spACnt.Value := 2;
    gridAIn.RowCount := 1;
    SetRows(gridAIn, 2, RCAttDefaults);
    gridAIn.Cells[1, 1] := '9Meg';
    gridAIn.Cells[2, 1] := '1p';
    edACin.SetValue(20e-12); edATau.SetValue(0); edATrim.SetValue(20); cbASer.ItemIndex := Ord(esE12);
    cbTKind.ItemIndex := Ord(TD.Kind); edTVin.SetValue(TD.Vin); edTVout.SetValue(TD.Vout);
    edTIL.SetValue(TD.ILoad); edTIQ.SetValue(TD.IQ); edTIrms.SetValue(TD.IRms);
    edTRds.SetValue(TD.RDS25); edTAlpha.SetValue(TD.AlphaPct); edTP.SetValue(TD.PDirect);
    edTTA.SetValue(TD.TA); edTRjc.SetValue(TD.RJC); edTRcs.SetValue(TD.RCS); edTRsa.SetValue(TD.RSA);
    edTRja.SetValue(TD.RJA); edTTjm.SetValue(TD.TJMax);
    cbBChem.ItemIndex := 0; edBCap.SetValue(1000); edBDer.SetValue(BattChems[0].Derate * 100);
    lblBNote.Caption := BattChems[0].Note;
    edBIa.SetValue(20e-3); edBTa.SetValue(1); edBIs.SetValue(10e-6); edBTs.SetValue(59);
    edRR.SetValue(10e3); edRC.SetValue(100e-9); edRVcc.SetValue(5); edRV0.SetValue(0);
    edRVth.SetValue(2.5); edRVtp.SetValue(3); edRVtn.SetValue(2);
    cbNMode.ItemIndex := 0; edNF.SetValue(1e3); edND.SetValue(60); edNT.SetValue(1e-3);
    edNC.SetValue(10e-9); edNVcc.SetValue(5); cbNSer.ItemIndex := Ser(esE24);
    cbCMat.ItemIndex := Ord(CD.Material); cbCSys.ItemIndex := Ord(CD.System); edCT.SetValue(CD.TempC);
    edCLen.SetValue(CD.Length); edCI.SetValue(CD.I); cbCAMode.ItemIndex := 0; edCArea.SetValue(1.5);
    cbCAWG.ItemIndex := 16 - AWGMin; edCVs.SetValue(CD.VSource); cbCDMode.ItemIndex := 1;
    edCDv.SetValue(3);
    cbFKind.ItemIndex := Ord(FD.Kind); edFFc.SetValue(FD.FC); edFQ.SetValue(FD.Q);
    edFFix.SetValue(FD.Fixed); cbFRSer.ItemIndex := Ser(FD.SeriesR);
    cbFCSer.ItemIndex := Ord(FD.SeriesC); cbFLSer.ItemIndex := Ord(FD.SeriesL);
    edFBVout.SetValue(FB.Vout); edFBVref.SetValue(FB.Vref); edFBVrefTol.SetValue(FB.VrefTolPct);
    edFBIfb.SetValue(FB.Ifb); cbFBMode.ItemIndex := 0; edFBIdiv.SetValue(FB.Idiv);
    edFBR2.SetValue(FB.R2Lock); cbFBSer.ItemIndex := Ser(FB.Series); edFBTol.SetValue(FB.RTolPct);
    edFBTC.SetValue(FB.RTCppm); edFBdT.SetValue(FB.DeltaT); edFBReq.SetValue(FB.VoutTolReqPct);
    chkFBGlobal.Checked := True;
    edFBR1o.SetValue(0); edFBR2o.SetValue(0);
    FPages.ActivePageIndex := 0;
  finally
    FUpdating := False;
  end;
  UpdateVisibility;
  Recalculate;
end;

procedure TToolsFrame.SetGlobalWorstCase(const S: TWCSettings);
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
