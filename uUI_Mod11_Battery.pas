{ ============================================================================
  EE-Suite Pro  -  uUI_Mod11_Battery.pas
  Modul 11 GUI: batteri, energy harvesting og lavenergi-budget.

  Faneblade:
    1. Strømprofil & levetid ... redigerbar tabel med op til 10 driftstilstande,
                                  gennemsnitsstrøm, energi, levetid, energifordeling
    2. Pulslast & peak-shaving . spændingsdyk ved strømpulser, bulk- eller
                                  superkondensator mod brown-out
    3. Ladning, NTC & UVLO ..... R_prog, JEITA-NTC-deler og UVLO med hysterese
  SPICE-eksporten følger den aktive fane (fane 1 og 2: batteri + kondensator
  under pulslast; fane 3: NTC-deler og UVLO-tærskler).
  ============================================================================ }
unit uUI_Mod11_Battery;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Controls, StdCtrls, ExtCtrls, ComCtrls, Graphics,
  Forms, Grids, Spin, fpjson,
  TAGraph, TASeries, TATypes, TASources, TAChartUtils,
  uCore_UnitParser, uCore_ESeries, uCore_Export, uCore_WorstCase, uUI_ModuleBase, uCore_CompDB, uUI_CompDB,
  uEngine_Mod11_Battery;

type
  TM11StateItem = record
    Key: string;
    Ctl: TControl;
  end;

  TMod11Frame = class(TEEModuleFrame)
  private
    FPages: TPageControl;
    FTimer: TTimer;
    FUpdating: Boolean;
    FState: array of TM11StateItem;
    { profil }
    cbPChem, cbPReg: TComboBox;
    spPNs, spPNp: TSpinEdit;
    edPCap, edPTemp, edPSelf, edPRes, edPVLoad, edPEff, edPIQ: TEngEdit;
    gridP, gridPR: TStringGrid;
    btnPAdd, btnPDel: TButton;
    chPBar, chPLife: TChart;
    sPBar: TBarSeries;
    sPLife, sPEnd: TLineSeries;
    FPIn: TProfileInput;
    FP: TProfileResult;
    { puls }
    edUVoc, edURint, edUIbase, edUIpk, edUTp, edUPer, edUVbo, edUEsr, edUTol, edUCuser: TEngEdit;
    cbUSer, cbUType: TComboBox;
    gridU: TStringGrid;
    chU, chUI: TChart;
    sUV, sUVNo, sUBo, sUI, sUINo: TLineSeries;
    FUIn: TPulseInput;
    FU: TPulseResult;
    { ladning }
    cbCChg, cbCMeth, cbCSer: TComboBox;
    edCK, edCI, edCVin, edCVbat, edCRth, edCTa, edCR25, edCBeta, edCVst, edCVsp, edCVref, edCVoh,
      edCIh, edCR1, edCRtol, edCVtol, edCItol: TEngEdit;
    chkUGlobal, chkCGlobal: TCheckBox;
    edCT, edCKj: array[0..3] of TEngEdit;
    gridC: TStringGrid;
    chC, chCU: TChart;
    sCK, sCThr, sCPts, sCUp, sCDown: TLineSeries;
    FCIn: TChargeInput;
    FC: TChargeResult;

    procedure Reg(const Key: string; C: TControl);
    function MakeLeft(Tab: TTabSheet): TPanel;
    function RightPanel(Tab: TTabSheet): TPanel;
    procedure AddSplitTop(AParent: TWinControl; Above: TControl);
    function MakeResGrid(AParent: TWinControl; AHeight: Integer): TStringGrid;
    function TopChart(AParent: TWinControl; Above: TControl; const ATitle, XT, YT: string;
      LogX: Boolean; AHeight: Integer): TChart;
    procedure BuildProfileTab(Tab: TTabSheet);
    procedure BuildPulseTab(Tab: TTabSheet);
    procedure BuildChargeTab(Tab: TTabSheet);
    procedure FillProfileGrid(const I: TProfileInput);
    procedure ProfileEdited(Sender: TObject; ACol, ARow: Integer; const Value: string);
    procedure ProfileSelectEditor(Sender: TObject; ACol, ARow: Integer; var Editor: TWinControl);
    procedure AddModeClick(Sender: TObject);
    procedure DelModeClick(Sender: TObject);
    procedure ChemChanged(Sender: TObject);
    procedure ChargerChanged(Sender: TObject);
    procedure UpdateVisibility;
    procedure InputChanged(Sender: TObject);
    procedure TimerFired(Sender: TObject);
    procedure ResetClick(Sender: TObject);
    procedure Recalculate;
    procedure CalcProfile;
    procedure CalcPulse;
    procedure CalcCharge;
    procedure SpicePulse(N: TSpiceNetlist);
    procedure SpiceCharge(N: TSpiceNetlist);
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
  RegItems: array[0..1] of string = ('Lineær (LDO)', 'Switch (buck/boost)');
  CapTypeItems: array[0..2] of string = ('Keramisk (MLCC)', 'Elektrolyt / polymer',
    'Superkondensator (EDLC)');
  { typisk ESR og minus-tolerance pr. kondensatortype }
  CapTypeESR: array[0..2] of Double = (0.005, 0.05, 0.1);
  CapTypeTol: array[0..2] of Double = (20, 20, 20);
  ColNames: array[0..7] of string = ('Tilstand', 'Strøm', 'Varighed', 'Interval (0 = grund)',
    'Ledetid', 'Gns. strøm', 'Andel', 'Energi pr. gang');
  JName: array[0..3] of string = ('T1 (lad stop, kold)', 'T2 (reduceret I)', 'T3 (reduceret V)',
    'T4 (lad stop, varm)');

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

procedure SetScaled(S: TLineSeries; const X, Y: array of Double; XFac, YFac: Double);
var
  i, N: Integer;
begin
  S.BeginUpdate;
  try
    S.Clear;
    N := Min(Length(X), Length(Y));
    for i := 0 to N - 1 do
      if not (IsNan(Y[i]) or IsInfinite(Y[i])) then S.AddXY(X[i] * XFac, Y[i] * YFac);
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

function LifeTxt(H: Double): string;
begin
  if IsNan(H) then Exit('—');
  if IsInfinite(H) then Exit('∞');
  Result := Format('%s h = %s døgn = %s år', [F2(H, '0'), F2(H / 24, '0.0'), F2(H / 8760, '0.00')]);
end;

function ChemItems: TStringArray;
var
  c: TChemistry;
begin
  Result := nil;
  SetLength(Result, ChemistryCount);
  for c := Low(TChemistry) to High(TChemistry) do Result[Ord(c)] := Chemistries[c].Name;
end;

{ ========================================================== TMod11Frame == }

constructor TMod11Frame.Create(AOwner: TComponent);
var
  T: array[0..2] of TTabSheet;
  i: Integer;
const
  Captions: array[0..2] of string = ('Strømprofil && levetid', 'Pulslast && peak-shaving',
    'Ladning, NTC && UVLO');
begin
  inherited Create(AOwner);
  FUpdating := True;
  FPages := TPageControl.Create(Self);
  FPages.Parent := Self;
  FPages.Align := alClient;
  for i := 0 to 2 do
  begin
    T[i] := FPages.AddTabSheet;
    T[i].Caption := Captions[i];
  end;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 300;
  FTimer.OnTimer := @TimerFired;
  BuildProfileTab(T[0]);
  BuildPulseTab(T[1]);
  BuildChargeTab(T[2]);
  MakePlain([edPTemp, edPSelf, edPRes, edPEff, edUTol, edCTa, edCBeta, edCRtol, edCVtol, edCItol,
    edCT[0], edCT[1], edCT[2], edCT[3], edCKj[0], edCKj[1], edCKj[2], edCKj[3]]);
  FPages.ActivePageIndex := 0;
  FUpdating := False;
  UpdateVisibility;
  FTimer.Enabled := True;
end;

function TMod11Frame.ModuleID: string;
begin
  Result := 'mod11_battery';
end;

function TMod11Frame.ModuleTitle: string;
begin
  Result := 'Modul 11: Batteri, energy harvesting og lavenergi-budget';
end;

function TMod11Frame.SupportsSpice: Boolean;
begin
  Result := True;
end;

function TMod11Frame.SupportsBOM: Boolean;
begin
  Result := True;
end;

function TMod11Frame.SupportsCHeader: Boolean;
begin
  Result := True;
end;

procedure TMod11Frame.Reg(const Key: string; C: TControl);
begin
  SetLength(FState, Length(FState) + 1);
  FState[High(FState)].Key := Key;
  FState[High(FState)].Ctl := C;
end;

function TMod11Frame.MakeLeft(Tab: TTabSheet): TPanel;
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

function TMod11Frame.RightPanel(Tab: TTabSheet): TPanel;
begin
  Result := TPanel.Create(Self);
  Result.Parent := Tab;
  Result.Align := alClient;
  Result.BevelOuter := bvNone;
  Result.Caption := '';
end;

procedure TMod11Frame.AddSplitTop(AParent: TWinControl; Above: TControl);
var
  Spl: TSplitter;
begin
  Spl := TSplitter.Create(Self);
  Spl.Parent := AParent;
  Spl.Align := alTop;
  Spl.Top := Above.Top + Above.Height + 1;
  Spl.Height := Px(5);
end;

function TMod11Frame.MakeResGrid(AParent: TWinControl; AHeight: Integer): TStringGrid;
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

function TMod11Frame.TopChart(AParent: TWinControl; Above: TControl; const ATitle, XT,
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

{ ---------------------------------------------------------------- profil }

procedure TMod11Frame.BuildProfileTab(Tab: TTabSheet);
var
  SB, Right, Bar: TPanel;
  G: TGroupBox;
  D: TProfileInput;
  i: Integer;
begin
  D := DefaultProfile;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Batteri');
  cbPChem := MakeCombo(G, 'Kemi', ChemItems, Ord(D.Chem), @ChemChanged);
  edPCap := MakeEngEdit(G, 'Kapacitet pr. celle', 'Ah', D.CNom, @InputChanged);
  spPNs := MakeSpin(G, 'Celler i serie', 1, 100, D.NSeries, @InputChanged);
  spPNp := MakeSpin(G, 'Celler parallelt', 1, 100, D.NParallel, @InputChanged);
  edPTemp := MakeEngEdit(G, 'Driftstemperatur', '°C', D.TempC, @InputChanged);
  edPSelf := MakeEngEdit(G, 'Selvafladning ved 20 °C', '%/md.', D.SelfPctMonth, @InputChanged);
  edPRes := MakeEngEdit(G, 'Reserve (ældning)', '%', D.ReservePct, @InputChanged);
  MakeInfoLabel(G, 'Selvafladningen fordobles pr. 10 K over 20 °C (Arrhenius). ' +
    'Temperaturfaktoren er typiske databladsværdier ved lav belastning (C/20-C/5).');
  Reg('p_chem', cbPChem); Reg('p_cap', edPCap); Reg('p_ns', spPNs); Reg('p_np', spPNp);
  Reg('p_temp', edPTemp); Reg('p_self', edPSelf); Reg('p_res', edPRes);
  with MakeCompButtons(Self, G, ccBattery, @InputChanged) do
  begin
    Bind('chem', cbPChem); Bind('cap', edPCap); Bind('self', edPSelf);
  end;
  G := MakeGroup(SB, 'Regulator mellem batteri og last');
  cbPReg := MakeCombo(G, 'Type', RegItems, Ord(D.Reg), @InputChanged);
  edPVLoad := MakeEngEdit(G, 'Lastens spænding', 'V', D.VLoad, @InputChanged);
  edPEff := MakeEngEdit(G, 'Virkningsgrad η (0-1)', '', D.Eff, @InputChanged);
  edPIQ := MakeEngEdit(G, 'Regulatorens I_Q', 'A', D.IQ, @InputChanged);
  Reg('p_reg', cbPReg); Reg('p_vload', edPVLoad); Reg('p_eff', edPEff); Reg('p_iq', edPIQ);
  MakeInfoLabel(SB, 'Profilen redigeres direkte i tabellen til højre (strøm, varighed og ' +
    'interval med SI-præfiks, f.eks. 2u5, 50m, 15m). Én tilstand kan have interval 0: ' +
    'den fylder resten af tiden (deep sleep).');
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  Bar := TPanel.Create(Self);
  Bar.Parent := Right;
  Bar.Align := alTop;
  Bar.Height := Px(34);
  Bar.BevelOuter := bvNone;
  Bar.Caption := '';
  btnPAdd := MakeButton(Bar, 'Tilføj tilstand', @AddModeClick, alLeft);
  btnPDel := MakeButton(Bar, 'Fjern markeret tilstand', @DelModeClick, alLeft);
  btnPDel.Left := btnPAdd.Left + btnPAdd.Width + Px(4);
  gridP := TStringGrid.Create(Self);
  gridP.Parent := Right;
  gridP.Align := alTop;
  gridP.Top := Bar.Top + Bar.Height + 1;
  gridP.Height := Px(22) * 7 + Px(6);
  gridP.FixedCols := 0;
  gridP.FixedRows := 1;
  gridP.ColCount := 8;
  gridP.RowCount := 1;
  gridP.DefaultRowHeight := Px(22);
  gridP.Options := gridP.Options + [goEditing, goColSizing, goThumbTracking, goTabs] -
    [goRangeSelect];
  for i := 0 to 7 do gridP.Cells[i, 0] := ColNames[i];
  gridP.ColWidths[0] := Px(170);
  for i := 1 to 3 do gridP.ColWidths[i] := Px(110);
  gridP.ColWidths[3] := Px(150);
  for i := 4 to 7 do gridP.ColWidths[i] := Px(100);
  gridP.OnSetEditText := @ProfileEdited;
  gridP.OnSelectEditor := @ProfileSelectEditor;
  AddSplitTop(Right, gridP);
  gridPR := MakeResGrid(Right, Px(200));
  gridPR.Top := gridP.Top + gridP.Height + Px(8);
  chPBar := TopChart(Right, gridPR, 'Andel af ladningen pr. tilstand', 'Tilstand', 'Andel [%]',
    False, Px(190));
  sPBar := TBarSeries.Create(Self);
  sPBar.SeriesColor := clA;
  sPBar.BarWidthPercent := 60;
  sPBar.Marks.Style := smsValue;
  sPBar.Marks.Format := '%0:.1f %%';
  sPBar.Title := 'Andel';
  chPBar.AddSeries(sPBar);
  chPBar.BottomAxis.Marks.Source := sPBar.ListSource;
  chPBar.BottomAxis.Marks.Style := smsLabel;
  chPBar.Legend.Visible := False;
  chPLife := TopChart(Right, chPBar, 'Brugbar restladning over tid', 't [år]', 'Q [Ah]', False, 0);
  sPLife := AddLine(chPLife, 'Restladning (inkl. selvafladning)', clA, 2);
  sPEnd := AddLine(chPLife, 'Uden selvafladning', clD, 1, psDash);
  FillProfileGrid(D);
end;

procedure TMod11Frame.FillProfileGrid(const I: TProfileInput);
var
  k: Integer;
begin
  gridP.RowCount := Length(I.Modes) + 1;
  for k := 0 to High(I.Modes) do
  begin
    gridP.Cells[0, k + 1] := I.Modes[k].Name;
    gridP.Cells[1, k + 1] := FormatEng(I.Modes[k].I, 'A');
    gridP.Cells[2, k + 1] := FormatEng(I.Modes[k].T, 's');
    gridP.Cells[3, k + 1] := FormatEng(I.Modes[k].Interval, 's');
    gridP.Cells[4, k + 1] := '';
    gridP.Cells[5, k + 1] := '';
    gridP.Cells[6, k + 1] := '';
    gridP.Cells[7, k + 1] := '';
  end;
  btnPAdd.Enabled := gridP.RowCount - 1 < MaxProfileModes;
  btnPDel.Enabled := gridP.RowCount > 2;
end;

procedure TMod11Frame.ProfileSelectEditor(Sender: TObject; ACol, ARow: Integer;
  var Editor: TWinControl);
begin
  { de beregnede kolonner kan ikke redigeres }
  if ACol >= 4 then Editor := nil;
end;

procedure TMod11Frame.ProfileEdited(Sender: TObject; ACol, ARow: Integer; const Value: string);
begin
  if FUpdating then Exit;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TMod11Frame.AddModeClick(Sender: TObject);
var
  r: Integer;
begin
  if gridP.RowCount - 1 >= MaxProfileModes then Exit;
  gridP.RowCount := gridP.RowCount + 1;
  r := gridP.RowCount - 1;
  gridP.Cells[0, r] := 'Ny tilstand ' + IntToStr(r);
  gridP.Cells[1, r] := '1mA';
  gridP.Cells[2, r] := '10ms';
  gridP.Cells[3, r] := '10s';
  btnPAdd.Enabled := gridP.RowCount - 1 < MaxProfileModes;
  btnPDel.Enabled := gridP.RowCount > 2;
  InputChanged(gridP);
end;

procedure TMod11Frame.DelModeClick(Sender: TObject);
var
  r: Integer;
begin
  r := gridP.Row;
  if (r < 1) or (gridP.RowCount <= 2) then Exit;
  gridP.DeleteRow(r);
  btnPAdd.Enabled := gridP.RowCount - 1 < MaxProfileModes;
  btnPDel.Enabled := gridP.RowCount > 2;
  InputChanged(gridP);
end;

procedure TMod11Frame.ChemChanged(Sender: TObject);
begin
  if FUpdating then Exit;
  FUpdating := True;
  try
    edPSelf.SetValue(Chemistries[TChemistry(EnsureRange(cbPChem.ItemIndex, 0,
      ChemistryCount - 1))].SelfPctMonth);
  finally
    FUpdating := False;
  end;
  InputChanged(Sender);
end;

{ ------------------------------------------------------------------ puls }

procedure TMod11Frame.BuildPulseTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TPulseInput;
begin
  D := DefaultPulse;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Batteri og last');
  edUVoc := MakeEngEdit(G, 'V_oc (ved slutningen)', 'V', D.VOC, @InputChanged);
  edURint := MakeEngEdit(G, 'Indre modstand R_int', 'Ω', D.RInt, @InputChanged);
  edUIbase := MakeEngEdit(G, 'Hvilestrøm (inkl. læk)', 'A', D.IBase, @InputChanged);
  edUIpk := MakeEngEdit(G, 'Ekstra strøm i pulsen', 'A', D.IPeak, @InputChanged);
  edUTp := MakeEngEdit(G, 'Pulsvarighed', 's', D.TPulse, @InputChanged);
  edUPer := MakeEngEdit(G, 'Periode', 's', D.Period, @InputChanged);
  edUVbo := MakeEngEdit(G, 'Brown-out-grænse', 'V', D.VBrownout, @InputChanged);
  MakeInfoLabel(G, 'Brug V_oc og R_int ved den laveste temperatur og ved slutningen af ' +
    'levetiden. En Li-SOCl2-bobbincelle har ofte 10-30 Ω og kan ikke levere radio-pulser alene.');
  Reg('u_voc', edUVoc); Reg('u_rint', edURint); Reg('u_ibase', edUIbase); Reg('u_ipk', edUIpk);
  Reg('u_tp', edUTp); Reg('u_per', edUPer); Reg('u_vbo', edUVbo);
  with MakeCompButtons(Self, G, ccBattery, @InputChanged) do
    Bind('rint', edURint);
  G := MakeGroup(SB, 'Kondensator (C1101)');
  cbUType := MakeCombo(G, 'Type', CapTypeItems, 2, @InputChanged);
  edUEsr := MakeEngEdit(G, 'ESR', 'Ω', D.ESR, @InputChanged);
  chkUGlobal := MakeCheck(G, 'Brug fælles worst-case-indstillinger', True, @InputChanged);
  edUTol := MakeEngEdit(G, 'Tolerance (minus)', '%', D.TolPct, @InputChanged);
  edUCuser := MakeEngEdit(G, 'Valgt C (0 = anbefalet)', 'F', D.CUser, @InputChanged);
  cbUSer := MakeCombo(G, 'E-serie for C', ESeriesItems(False), Ord(D.Series), @InputChanged);
  MakeInfoLabel(G, 'Fælles indstillinger: minus-tolerance = C-tolerance + |TK|·ΔT_max (Ctrl+W). ' +
    'Valg af type sætter typisk ESR. Superkondensatorer: brug den ' +
    'ESR, der gælder for pulsens længde (DC-ESR), og husk lækstrømmen i hvilestrømmen.');
  Reg('u_type', cbUType); Reg('u_esr', edUEsr); Reg('u_tol', edUTol); Reg('u_cuser', edUCuser);
  Reg('u_wcg', chkUGlobal);
  Reg('u_ser', cbUSer);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridU := MakeResGrid(Right, Px(300));
  chU := TopChart(Right, gridU, 'Forsyningsspænding under pulsen (stationær periode)', 't', 'V',
    False, Px(280));
  sUBo := AddLine(chU, 'Brown-out', clB, 1, psDash);
  sUVNo := AddLine(chU, 'Uden kondensator', clD, 2, psDot);
  sUV := AddLine(chU, 'Med C1101 (C_min ved tolerance)', clA, 2);
  chUI := TopChart(Right, chU, 'Batteriets strøm (peak-shaving)', 't', 'I [mA]', False, 0);
  sUINo := AddLine(chUI, 'Uden kondensator', clD, 2, psDot);
  sUI := AddLine(chUI, 'Med C1101', clC, 2);
end;

{ --------------------------------------------------------------- ladning }

procedure TMod11Frame.BuildChargeTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TChargeInput;
  k: Integer;
  Items: TStringArray;
  c: TChargerKind;
  m: TUVLOMethod;
begin
  D := DefaultCharge;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Lineær ladeIC (CC/CV)');
  Items := nil;
  SetLength(Items, Ord(High(TChargerKind)) + 1);
  for c := Low(TChargerKind) to High(TChargerKind) do Items[Ord(c)] := ChargerNames[c];
  cbCChg := MakeCombo(G, 'LadeIC', Items, Ord(D.Charger), @ChargerChanged);
  edCK := MakeEngEdit(G, 'K i I = K/R_prog', 'V', D.K, @InputChanged);
  edCI := MakeEngEdit(G, 'Ønsket ladestrøm', 'A', D.ICharge, @InputChanged);
  edCVin := MakeEngEdit(G, 'V_in (USB/adapter)', 'V', D.VIn, @InputChanged);
  edCVbat := MakeEngEdit(G, 'V_bat ved CC-start', 'V', D.VBatLow, @InputChanged);
  edCRth := MakeEngEdit(G, 'R_thJA (ladeIC)', 'K/W', D.RthJA, @InputChanged);
  edCTa := MakeEngEdit(G, 'T_a', '°C', D.TAmb, @InputChanged);
  Reg('c_chg', cbCChg); Reg('c_k', edCK); Reg('c_i', edCI); Reg('c_vin', edCVin);
  Reg('c_vbat', edCVbat); Reg('c_rth', edCRth); Reg('c_ta', edCTa);
  G := MakeGroup(SB, 'NTC og JEITA-vindue (TS-ben)');
  edCR25 := MakeEngEdit(G, 'NTC R25', 'Ω', D.R25, @InputChanged);
  edCBeta := MakeEngEdit(G, 'NTC β (25/85)', 'K', D.Beta, @InputChanged);
  Reg('c_r25', edCR25); Reg('c_beta', edCBeta);
  for k := 0 to 3 do
  begin
    edCT[k] := MakeEngEdit(G, JName[k], '°C', D.TJ[k], @InputChanged);
    Reg('c_t' + IntToStr(k + 1), edCT[k]);
  end;
  for k := 0 to 3 do
  begin
    edCKj[k] := MakeEngEdit(G, Format('k%d = V_TS/V_ref', [k + 1]), '%', D.KJ[k] * 100,
      @InputChanged);
    Reg('c_k' + IntToStr(k + 1), edCKj[k]);
  end;
  MakeInfoLabel(G, 'Tærsklerne k1-k4 står i ladeIC''ens datablad (standard: eksempel med ' +
    'TS-tærskler 73,5/68/44,5/34,4 % af V_ref). R_T1 og R_T2 løses for T1 og T4; T2 og T3 ' +
    'vises som faktiske skiftetemperaturer.');
  G := MakeGroup(SB, 'UVLO med hysterese');
  Items := nil;
  SetLength(Items, Ord(High(TUVLOMethod)) + 1);
  for m := Low(TUVLOMethod) to High(TUVLOMethod) do Items[Ord(m)] := UVLOMethodNames[m];
  cbCMeth := MakeCombo(G, 'Metode', Items, Ord(D.Method), @InputChanged);
  edCVst := MakeEngEdit(G, 'V_start (stigende)', 'V', D.VStart, @InputChanged);
  edCVsp := MakeEngEdit(G, 'V_stop (faldende)', 'V', D.VStop, @InputChanged);
  edCVref := MakeEngEdit(G, 'V_ref / EN-tærskel', 'V', D.VRef, @InputChanged);
  edCVoh := MakeEngEdit(G, 'Komparatorens V_OH', 'V', D.VOH, @InputChanged);
  edCR1 := MakeEngEdit(G, 'R1 (øverste, komparator)', 'Ω', D.R1Target, @InputChanged);
  edCIh := MakeEngEdit(G, 'Hysterese-strøm I_hys', 'A', D.IHyst, @InputChanged);
  chkCGlobal := MakeCheck(G, 'Brug fælles worst-case-indstillinger', True, @InputChanged);
  edCRtol := MakeEngEdit(G, 'Modstandstolerance', '%', D.RTolPct, @InputChanged);
  edCVtol := MakeEngEdit(G, 'V_ref-tolerance', '%', D.VRefTolPct, @InputChanged);
  edCItol := MakeEngEdit(G, 'I_hys-tolerance', '%', D.IHystTolPct, @InputChanged);
  cbCSer := MakeCombo(G, 'E-serie (alle R)', ESeriesItems(False), Ord(D.RSeries), @InputChanged);
  Reg('c_meth', cbCMeth); Reg('c_vst', edCVst); Reg('c_vsp', edCVsp); Reg('c_vref', edCVref);
  Reg('c_voh', edCVoh); Reg('c_r1', edCR1); Reg('c_ih', edCIh); Reg('c_rtol', edCRtol);
  Reg('c_vtol', edCVtol); Reg('c_itol', edCItol); Reg('c_ser', cbCSer); Reg('c_wcg', chkCGlobal);
  MakeInfoLabel(G, 'Fælles indstillinger: R- og V_ref-tolerance fra Ctrl+W (I_hys-tolerancen er ' +
    'altid egen). Worst-case: tolerancerne her + fælles TK for R og V_ref over ' +
    'omgivelsestemperaturen (værktøjslinjen "Worst-case...").');
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridC := MakeResGrid(Right, Px(330));
  chC := TopChart(Right, gridC, 'TS-spænding vs. temperatur (JEITA)', 'T [°C]', 'V_TS/V_ref [%]',
    False, Px(260));
  sCThr := AddLine(chC, 'LadeIC''ens tærskler', clD, 1, psDash);
  sCK := AddLine(chC, 'V_TS/V_ref med valgte R_T1/R_T2', clA, 2);
  sCPts := AddPoints(chC, 'Faktiske skiftepunkter', clB, psCircle);
  chCU := TopChart(Right, chC, 'UVLO-hysterese', 'V_in [V]', 'Aktiv', False, 0);
  sCUp := AddLine(chCU, 'Stigende V_in', clC, 2);
  sCDown := AddLine(chCU, 'Faldende V_in', clB, 2, psDash);
end;

procedure TMod11Frame.ChargerChanged(Sender: TObject);
var
  c: TChargerKind;
begin
  if FUpdating then Exit;
  c := TChargerKind(EnsureRange(cbCChg.ItemIndex, 0, Ord(High(TChargerKind))));
  if c <> ckCustom then
  begin
    FUpdating := True;
    try
      edCK.SetValue(ChargerK[c]);
    finally
      FUpdating := False;
    end;
  end;
  UpdateVisibility;
  InputChanged(Sender);
end;

procedure TMod11Frame.UpdateVisibility;
var
  Comp, Sw: Boolean;
begin
  Comp := cbCMeth.ItemIndex = Ord(umComparator);
  edCVoh.Enabled := Comp;
  edCR1.Enabled := Comp;
  edCIh.Enabled := not Comp;
  edCItol.Enabled := not Comp;
  edUTol.Enabled := not chkUGlobal.Checked;
  edCRtol.Enabled := not chkCGlobal.Checked;
  edCVtol.Enabled := not chkCGlobal.Checked;
  edCK.Enabled := cbCChg.ItemIndex = Ord(ckCustom);
  Sw := cbPReg.ItemIndex = Ord(rkSwitch);
  edPEff.Enabled := Sw;
  edPVLoad.Enabled := Sw;
  RestackGroups(Self);
end;

procedure TMod11Frame.InputChanged(Sender: TObject);
begin
  if FUpdating then Exit;
  if (Sender = cbCMeth) or (Sender = cbPReg) or (Sender = cbCChg) or (Sender = chkUGlobal) or
    (Sender = chkCGlobal) then UpdateVisibility;
  if Sender = cbUType then
  begin
    FUpdating := True;
    try
      edUEsr.SetValue(CapTypeESR[EnsureRange(cbUType.ItemIndex, 0, 2)]);
      edUTol.SetValue(CapTypeTol[EnsureRange(cbUType.ItemIndex, 0, 2)]);
    finally
      FUpdating := False;
    end;
  end;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TMod11Frame.TimerFired(Sender: TObject);
begin
  FTimer.Enabled := False;
  Recalculate;
end;

procedure TMod11Frame.ResetClick(Sender: TObject);
begin
  ResetToDefaults;
end;

procedure TMod11Frame.SetGlobalESeries(S: TESeries);
begin
  inherited SetGlobalESeries(S);
  if (S = esExact) or FUpdating then Exit;
  FUpdating := True;
  try
    { kun rene modstandsvalg følger den globale R-serie (C1101 har sin egen) }
    cbCSer.ItemIndex := Ord(S);
  finally
    FUpdating := False;
  end;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TMod11Frame.Recalculate;
begin
  CalcProfile;
  CalcPulse;
  CalcCharge;
end;

{ ============================================================ beregning }

procedure TMod11Frame.CalcProfile;
var
  I: TProfileInput;
  R: TProfileResult;
  k, n: Integer;
  V: Double;
  Bad: string;
begin
  GridClear(gridPR);
  sPBar.Clear;
  sPLife.Clear;
  sPEnd.Clear;
  I := DefaultProfile;
  I.Modes := nil;
  Bad := '';
  n := gridP.RowCount - 1;
  SetLength(I.Modes, n);
  for k := 0 to n - 1 do
  begin
    I.Modes[k].Name := Trim(gridP.Cells[0, k + 1]);
    if I.Modes[k].Name = '' then I.Modes[k].Name := 'Tilstand ' + IntToStr(k + 1);
    if ParseEng(gridP.Cells[1, k + 1], V) then I.Modes[k].I := V
    else begin I.Modes[k].I := NaN; Bad := Format('række %d, strøm', [k + 1]); end;
    if ParseEng(gridP.Cells[2, k + 1], V) then I.Modes[k].T := V
    else begin I.Modes[k].T := NaN; Bad := Format('række %d, varighed', [k + 1]); end;
    if ParseEng(gridP.Cells[3, k + 1], V) then I.Modes[k].Interval := V
    else begin I.Modes[k].Interval := NaN; Bad := Format('række %d, interval', [k + 1]); end;
  end;
  I.Chem := TChemistry(EnsureRange(cbPChem.ItemIndex, 0, ChemistryCount - 1));
  I.CNom := edPCap.Value; I.NSeries := spPNs.Value; I.NParallel := spPNp.Value;
  I.TempC := edPTemp.Value; I.SelfPctMonth := edPSelf.Value; I.ReservePct := edPRes.Value;
  I.Reg := TRegKind(EnsureRange(cbPReg.ItemIndex, 0, 1));
  I.VLoad := edPVLoad.Value; I.Eff := edPEff.Value; I.IQ := edPIQ.Value;
  FPIn := I;
  for k := 1 to gridP.RowCount - 1 do
  begin
    gridP.Cells[4, k] := ''; gridP.Cells[5, k] := ''; gridP.Cells[6, k] := '';
    gridP.Cells[7, k] := '';
  end;
  if Bad <> '' then
  begin
    FP := Default(TProfileResult);
    GridRow(gridPR, ['Fejl', 'Kan ikke læse værdien i ' + Bad + ' (brug f.eks. 2u5, 50m, 15m).']);
    Exit;
  end;
  R := AnalyzeProfile(I);
  FP := R;
  if not R.OK then
  begin
    GridRow(gridPR, ['Fejl', R.Msg]);
    Exit;
  end;
  for k := 0 to R.N - 1 do
  begin
    gridP.Cells[4, k + 1] := F2(R.Duty[k] * 100, '0.0000') + ' %';
    gridP.Cells[5, k + 1] := Eng(R.IAvgMode[k], 'A');
    gridP.Cells[6, k + 1] := F2(R.Share[k], '0.0') + ' %';
    gridP.Cells[7, k + 1] := Eng(R.EEvent[k], 'J');
    sPBar.AddXY(k, R.Share[k], I.Modes[k].Name);
  end;
  chPBar.Extent.UseXMin := True;
  chPBar.Extent.UseXMax := True;
  chPBar.Extent.XMin := -0.6;
  chPBar.Extent.XMax := R.N - 0.4;
  GridRow(gridPR, ['Gennemsnitlig laststrøm I_avg', Eng(R.ILoadAvg, 'A')]);
  GridRow(gridPR, ['Gennemsnitlig batteristrøm (inkl. regulator)', Eng(R.IBatAvg, 'A') + ' ved ' +
    Eng(R.VBat, 'V') + ' nominelt']);
  GridRow(gridPR, ['Cyklus (længste interval) / energi pr. cyklus', Eng(R.TCycle, 's') + ' / ' +
    Eng(R.ECycle, 'J') + ' = ' + F2(R.ECycle / 3.6, '0.0000') + ' mWh']);
  GridRow(gridPR, ['Gennemsnitseffekt fra batteriet', Eng(R.PAvg, 'W')]);
  GridRow(gridPR, ['Temperaturfaktor / brugbar ladning Q_0', F2(R.KTemp, '0.000') + ' / ' +
    F2(R.Q0, '0.000') + ' Ah' + OkTxt(R.TempOK, '', '  (UDEN FOR KEMIENS DRIFTSOMRÅDE)')]);
  GridRow(gridPR, ['Selvafladning ved driftstemperatur', F2(R.Lambda * 730 * 100, '0.000') +
    ' %/md. af restladningen']);
  GridRow(gridPR, ['Forventet levetid', LifeTxt(R.LifeH)]);
  GridRow(gridPR, ['Levetid uden selvafladning', LifeTxt(R.LifeNoSelfH)]);
  GridRow(gridPR, ['Ladning tabt til selvafladning', Eng(R.SelfLossAh * 3600, 'C') + ' = ' +
    F2(R.SelfLossAh * 1000, '0.0') + ' mAh']);
  GridRow(gridPR, ['Lagerlevetid til 80 % (ingen last)', LifeTxt(R.ShelfLifeH)]);
  SetScaled(sPLife, R.TPlot, R.QPlot, 1 / 8760, 1);
  if not IsInfinite(R.LifeNoSelfH) then
  begin
    sPEnd.AddXY(0, R.Q0);
    sPEnd.AddXY(Min(R.LifeNoSelfH, R.TPlot[High(R.TPlot)]) / 8760,
      Max(0, R.Q0 - R.IBatAvg * Min(R.LifeNoSelfH, R.TPlot[High(R.TPlot)])));
  end;
end;

procedure TMod11Frame.CalcPulse;
var
  I: TPulseInput;
  R: TPulseResult;
  Fac: Double;
  U: string;
  k, n: Integer;
begin
  GridClear(gridU);
  sUV.Clear; sUVNo.Clear; sUBo.Clear; sUI.Clear; sUINo.Clear;
  if chkUGlobal.Checked then
  begin
    { fælles worst-case: C-tolerance + |TK|·ΔT_max som minus-tolerance }
    FUpdating := True;
    try
      edUTol.SetValue(FGlobalWC.CTolPct + Abs(FGlobalWC.CTCppm) * 1e-4 * WCMaxDT(FGlobalWC));
    finally
      FUpdating := False;
    end;
  end;
  I := DefaultPulse;
  I.VOC := edUVoc.Value; I.RInt := edURint.Value; I.IBase := edUIbase.Value;
  I.IPeak := edUIpk.Value; I.TPulse := edUTp.Value; I.Period := edUPer.Value;
  I.VBrownout := edUVbo.Value; I.ESR := edUEsr.Value; I.TolPct := edUTol.Value;
  I.CUser := edUCuser.Value; I.Series := SeriesFromCombo(cbUSer);
  FUIn := I;
  R := AnalyzePulse(I);
  FU := R;
  if not R.OK then
  begin
    GridRow(gridU, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridU, ['Hvilespænding V_0 = V_oc - I_hvile·R_int', Eng(R.V0, 'V')]);
  GridRow(gridU, ['Uden kondensator: ΔV = I_puls·R_int', Eng(R.DropNoCap, 'V') + ' → V_min = ' +
    Eng(R.VMinNoCap, 'V') + OkTxt(R.NeedCap, '  UNDER BROWN-OUT', '  OK (ingen C nødvendig)')]);
  GridRow(gridU, ['Største ESR (R_int ∥ ESR ≤ margin/I_puls)', Eng(R.ESRMax, 'Ω') +
    OkTxt(I.ESR < R.ESRMax, '  OK', '  ESR FOR HØJ')]);
  GridRow(gridU, ['Mindste C (eksakt løsning)', Eng(R.CMin, 'F')]);
  GridRow(gridU, ['Anbefalet C1101 (' + ESeriesNames[I.Series] + ', inkl. -' + F2(I.TolPct, '0') +
    ' %)', Eng(R.CRec, 'F')]);
  GridRow(gridU, ['C i simuleringen (nominel / minimum)', Eng(R.CUsed, 'F') + ' / ' +
    Eng(R.CSim, 'F')]);
  GridRow(gridU, ['τ = C·(R_int + ESR)', Eng(R.Tau, 's') + OkTxt(R.RecoveryOK,
    '  (genopladet inden næste puls)', '  (NÅR IKKE AT GENOPLADE: periodisk tilstand vist)')]);
  GridRow(gridU, ['V_min med kondensator / margin', Eng(R.VMin, 'V') + ' / ' +
    Eng(R.Margin, 'V') + OkTxt(R.Margin >= 0, '  OK', '  UNDER BROWN-OUT')]);
  GridRow(gridU, ['Batteriets spidsstrøm uden / med C', Eng(R.IBatPeakNoCap, 'A') + ' / ' +
    Eng(R.IBatPeak, 'A')]);
  GridRow(gridU, ['Energi fra kondensatoren pr. puls', Eng(R.ECapPulse, 'J')]);
  if Length(R.T) < 2 then Exit;
  TimeScale(R.TView * 0.999, Fac, U);
  chU.BottomAxis.Title.Caption := 't [' + U + ']';
  chUI.BottomAxis.Title.Caption := 't [' + U + ']';
  n := 0;
  while (n < High(R.T)) and (R.T[n] <= R.TView * 1.0001) do Inc(n);
  SetScaled(sUV, Copy(R.T, 0, n), Copy(R.V, 0, n), Fac, 1);
  SetScaled(sUVNo, Copy(R.T, 0, n), Copy(R.VNoCap, 0, n), Fac, 1);
  HLine(sUBo, 0, R.TView * Fac, I.VBrownout);
  SetScaled(sUI, Copy(R.T, 0, n), Copy(R.IBat, 0, n), Fac, 1e3);
  sUINo.BeginUpdate;
  try
    for k := 0 to Min(n - 1, High(R.VNoCap)) do
      sUINo.AddXY(R.T[k] * Fac, (I.VOC - R.VNoCap[k]) / I.RInt * 1e3);
  finally
    sUINo.EndUpdate;
  end;
end;

procedure TMod11Frame.CalcCharge;
var
  I, IW: TChargeInput;
  R, RW: TChargeResult;
  k: Integer;
  V0, V1, Vs, Vp, Dw: Double;
begin
  GridClear(gridC);
  sCK.Clear; sCThr.Clear; sCPts.Clear; sCUp.Clear; sCDown.Clear;
  if chkCGlobal.Checked then
  begin
    { fælles worst-case: modstands- og referencetolerance (TK lægges til i motoren) }
    FUpdating := True;
    try
      edCRtol.SetValue(FGlobalWC.RTolPct);
      edCVtol.SetValue(FGlobalWC.RefTolPct);
    finally
      FUpdating := False;
    end;
  end;
  I := DefaultCharge;
  I.Charger := TChargerKind(EnsureRange(cbCChg.ItemIndex, 0, Ord(High(TChargerKind))));
  I.K := edCK.Value; I.ICharge := edCI.Value; I.VIn := edCVin.Value; I.VBatLow := edCVbat.Value;
  I.RthJA := edCRth.Value; I.TAmb := edCTa.Value; I.RSeries := SeriesFromCombo(cbCSer);
  I.R25 := edCR25.Value; I.Beta := edCBeta.Value;
  for k := 0 to 3 do
  begin
    I.TJ[k] := edCT[k].Value;
    I.KJ[k] := edCKj[k].Value / 100;
  end;
  I.Method := TUVLOMethod(EnsureRange(cbCMeth.ItemIndex, 0, Ord(High(TUVLOMethod))));
  I.VStart := edCVst.Value; I.VStop := edCVsp.Value; I.VRef := edCVref.Value;
  I.VOH := edCVoh.Value; I.IHyst := edCIh.Value; I.R1Target := edCR1.Value;
  I.RTolPct := edCRtol.Value; I.VRefTolPct := edCVtol.Value;
  I.IHystTolPct := edCItol.Value;
  I.WC := FGlobalWC;
  FCIn := I;
  R := AnalyzeCharge(I);
  FC := R;
  if not R.OK then
  begin
    GridRow(gridC, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridC, ['R1101 = R_prog (beregnet / ' + ESeriesNames[I.RSeries] + ', næste op)',
    Eng(R.RProgIdeal, 'Ω') + ' / ' + Eng(R.RProg, 'Ω')]);
  GridRow(gridC, ['Faktisk ladestrøm', Eng(R.IActual, 'A')]);
  { fælles worst-case: R_prog med R-tolerance + TK (I = K/R_prog; IC'ens K-tolerance ikke med) }
  Dw := FGlobalWC.RTolPct / 100 + Abs(FGlobalWC.RTCppm) * 1e-6 * WCMaxDT(FGlobalWC);
  if (Dw < 1) and (R.IActual > 0) then
    GridRow(gridC, ['Worst-case ladestrøm (kun R_prog)', Eng(R.IActual / (1 + Dw), 'A') + ' … ' +
      Eng(R.IActual / (1 - Dw), 'A')]);
  GridRow(gridC, ['LadeIC: effekt / T_J ved CC-start', Eng(R.PCharger, 'W') + ' / ' +
    F2(R.TJCharger, '0.0') + ' °C' + OkTxt(R.TJCharger <= 125, '  OK',
    '  FOR VARM (IC''en regulerer strømmen ned)')]);
  IW := I;
  IW.TAmb := FGlobalWC.TMax;
  RW := AnalyzeCharge(IW);
  if RW.OK then
    GridRow(gridC, [Format('Worst-case T_J ved T_A = %s °C', [F2(FGlobalWC.TMax, '0.#')]),
      F2(RW.TJCharger, '0.0') + ' °C' + OkTxt(RW.TJCharger <= 125, '  OK',
      '  FOR VARM (IC''en regulerer strømmen ned)')]);
  if R.NTCOK then
  begin
    GridRow(gridC, ['R1102 = R_T1 (V_ref → TS) beregnet / valgt', Eng(R.RT1Ideal, 'Ω') + ' / ' +
      Eng(R.RT1, 'Ω')]);
    if IsInfinite(R.RT2) then
      GridRow(gridC, ['R1103 = R_T2 (∥ NTC)', 'ikke nødvendig (kun R_T1)'])
    else
      GridRow(gridC, ['R1103 = R_T2 (∥ NTC) beregnet / valgt', Eng(R.RT2Ideal, 'Ω') + ' / ' +
        Eng(R.RT2, 'Ω')]);
    for k := 0 to 3 do
      GridRow(gridC, [Format('%s: %s °C, k%d = %s %%', [JName[k], F2(I.TJ[k], '0'), k + 1,
        F2(I.KJ[k] * 100, '0.0')]), Format('faktisk skift ved %s °C (NTC %s)',
        [F2(R.TTrip[k], '0.0'), Eng(R.RNTC[k], 'Ω')])]);
    for k := 0 to High(R.TSweep) do sCK.AddXY(R.TSweep[k], R.KSweep[k] * 100);
    sCThr.BeginUpdate;
    try
      for k := 0 to 3 do
      begin
        sCThr.AddXY(-30, I.KJ[k] * 100);
        sCThr.AddXY(110, I.KJ[k] * 100);
        if k < 3 then sCThr.AddXY(NaN, NaN);
      end;
    finally
      sCThr.EndUpdate;
    end;
    for k := 0 to 3 do
      if not IsNan(R.TTrip[k]) then sCPts.AddXY(R.TTrip[k], I.KJ[k] * 100);
  end
  else
    GridRow(gridC, ['NTC', R.NTCMsg]);
  if R.UVOK then
  begin
    if I.Method = umComparator then
      GridRow(gridC, ['UVLO: R1104 / R1105 / R1106 (feedback)', Eng(R.R1, 'Ω') + ' / ' +
        Eng(R.R2, 'Ω') + ' / ' + Eng(R.R3, 'Ω')])
    else
      GridRow(gridC, ['UVLO: R1104 (top) / R1105 (bund)', Eng(R.R1, 'Ω') + ' / ' + Eng(R.R2, 'Ω') +
        '  (beregnet ' + Eng(R.R1Ideal, 'Ω') + ' / ' + Eng(R.R2Ideal, 'Ω') + ')']);
    GridRow(gridC, ['V_start / V_stop (nominelt)', Eng(R.VStartAct, 'V') + ' / ' +
      Eng(R.VStopAct, 'V') + '  (hysterese ' + Eng(R.VStartAct - R.VStopAct, 'V') + ')']);
    GridRow(gridC, ['V_start worst case (tol + TK)', Eng(R.VStartMin, 'V') + ' - ' +
      Eng(R.VStartMax, 'V') + '  (' + WCSpreadPct(R.UVWStart) + ')  · ' +
      WCDominantText(R.UVVars, R.UVWStart)]);
    GridRow(gridC, ['V_stop worst case (tol + TK)', Eng(R.VStopMin, 'V') + ' - ' +
      Eng(R.VStopMax, 'V') + OkTxt(R.VStopMax < R.VStartMin, '  OK (ingen overlap)',
      '  OVERLAPPER V_START') + '  · ' + WCDominantText(R.UVVars, R.UVWStop)]);
    GridRow(gridC, ['Delerstrøm ved V_start', Eng(R.IDiv, 'A')]);
    Vs := R.VStartAct;
    Vp := R.VStopAct;
    V0 := Max(0, Vp - 0.4 * (Vs - Vp) - 0.1 * Vs);
    V1 := Vs + 0.4 * (Vs - Vp) + 0.1 * Vs;
    sCUp.AddXY(V0, 0); sCUp.AddXY(Vs, 0); sCUp.AddXY(Vs, 1); sCUp.AddXY(V1, 1);
    sCDown.AddXY(V1, 1.02); sCDown.AddXY(Vp, 1.02); sCDown.AddXY(Vp, 0.02);
    sCDown.AddXY(V0, 0.02);
  end
  else
    GridRow(gridC, ['UVLO', R.UVMsg]);
end;

{ ================================================================ eksport }

procedure TMod11Frame.BuildSpice(N: TSpiceNetlist);
begin
  N.Comment(ModuleTitle);
  if FPages.ActivePageIndex = 2 then SpiceCharge(N) else SpicePulse(N);
end;

procedure TMod11Frame.SpicePulse(N: TSpiceNetlist);
var
  I: TPulseInput;
  TStop, TDel: Double;
begin
  if not FU.OK then
  begin
    N.Comment('Pulslast: ugyldige indtastninger - udeladt');
    Exit;
  end;
  I := FUIn;
  TDel := Min(I.Period * 0.1, 10 * I.TPulse);
  TStop := TDel + 2 * I.Period;
  N.Comment('Batteri (V_oc + R_int) med C1101 (minimumsværdi ved tolerance) + ESR under pulslast.');
  N.Comment(Format('Motor (stationær periode): V_min = %s, uden C: %s; brown-out = %s V.',
    [FormatEng(FU.VMin, 'V'), FormatEng(FU.VMinNoCap, 'V'), FloatToStrDot(I.VBrownout, 4)]));
  N.Comment('Første puls starter med fuldt opladet C; ved fuld genopladning (τ ≪ periode) er');
  N.Comment('den lig den stationære periode.');
  N.Line('VBAT bat 0 DC ' + FloatToStrDot(I.VOC, 6));
  N.Resistor('RINT', 'bat', 'vdd', I.RInt, 'batteriets indre modstand');
  if FU.CSim > 0 then
  begin
    N.Resistor('RESR', 'vdd', 'cx', Max(I.ESR, 1e-6), 'ESR');
    N.Capacitor('C1101', 'cx', '0', FU.CSim, Format('bulk/superkondensator, nominel %s',
      [FormatEng(FU.CUsed, 'F')]));
  end;
  N.Line(Format('ILOAD vdd 0 PULSE(%s %s %s 1u 1u %s %s)', [FormatSpice(I.IBase),
    FormatSpice(I.IBase + I.IPeak), FormatSpice(TDel), FormatSpice(I.TPulse), FormatSpice(I.Period)]));
  if FU.CSim > 0 then
    N.Line(Format('.ic V(vdd)=%s V(cx)=%s', [FloatToStrDot(FU.V0, 6), FloatToStrDot(FU.V0, 6)]));
  N.AnalysisLine(Format('.tran %s %s 0 %s uic', [FormatSpice(I.TPulse / 200), FormatSpice(TStop),
    FormatSpice(I.TPulse / 200)]));
  N.AnalysisLine(Format('.meas tran vmin MIN V(vdd) FROM=%s TO=%s', [FormatSpice(TDel),
    FormatSpice(TDel + I.TPulse * 1.01)]));
  N.Comment(Format('Batteriets spidsstrøm = (V_oc - vmin)/R_int (motor: %s).',
    [FormatEng(FU.IBatPeak, 'A')]));
  N.Probe('V(vdd) I(VBAT)');
end;

procedure TMod11Frame.SpiceCharge(N: TSpiceNetlist);
var
  I: TChargeInput;
  VLo, VHi, TStop: Double;
begin
  I := FCIn;
  if FC.OK and FC.NTCOK then
  begin
    N.Comment('NTC-deler til TS-benet: .dc-sweep af temperaturen (V(temp) = °C).');
    N.Comment(Format('Motor: V_TS/V_ref = %s %% ved %s °C og %s %% ved %s °C.',
      [FloatToStrDot(FC.KIdeal[0] * 100, 4), FloatToStrDot(I.TJ[0], 3),
      FloatToStrDot(FC.KIdeal[3] * 100, 4), FloatToStrDot(I.TJ[3], 3)]));
    N.Line('VREF ref 0 DC 1');
    N.Line('VTEMP temp 0 DC 25');
    N.Resistor('R1102', 'ref', 'ts', FC.RT1, 'R_T1');
    if not IsInfinite(FC.RT2) then N.Resistor('R1103', 'ts', '0', FC.RT2, 'R_T2');
    N.Line(Format('BNTC ts 0 I=V(ts)/(%s*exp(%s*(1/(V(temp)+273.15)-1/298.15)))',
      [FormatSpice(I.R25), FloatToStrDot(I.Beta, 6)]));
    N.AnalysisLine('.dc VTEMP -20 80 0.5');
  end;
  if FC.OK and FC.UVOK then
  begin
    VLo := Max(0, FC.VStopAct - 0.5 * (FC.VStartAct - FC.VStopAct) - 0.1);
    VHi := FC.VStartAct + 0.5 * (FC.VStartAct - FC.VStopAct) + 0.1;
    TStop := 2e-3;
    N.Comment(Format('UVLO (%s): V_in rampes %s → %s → %s V på 2 ms.', [UVLOMethodNames[I.Method],
      FloatToStrDot(VLo, 4), FloatToStrDot(VHi, 4), FloatToStrDot(VLo, 4)]));
    N.Comment(Format('Motor: V_start = %s V, V_stop = %s V.', [FloatToStrDot(FC.VStartAct, 5),
      FloatToStrDot(FC.VStopAct, 5)]));
    N.Comment('Komparatoren er en kontakt med ±0,5 mV hysterese (EN = V(en), 0/1 V).');
    N.Line(Format('VIN vin 0 PWL(0 %s 1m %s 2m %s)', [FloatToStrDot(VLo, 6), FloatToStrDot(VHi, 6),
      FloatToStrDot(VLo, 6)]));
    N.Resistor('R1104', 'vin', 'uv', FC.R1, 'UVLO top');
    N.Resistor('R1105', 'uv', '0', FC.R2, 'UVLO bund');
    N.Line('VONE one 0 DC 1');
    N.Line('SCMP one en uv 0 SCMP');
    N.Resistor('REN', 'en', '0', 1e6, 'komparatorens tilstand');
    N.ModelLine(Format('.model SCMP SW(Ron=1 Roff=1G Vt=%s Vh=0.0005)', [FloatToStrDot(I.VRef, 6)]));
    case I.Method of
      umComparator:
        begin
          N.Line(Format('BOUT out 0 V=%s*V(en)', [FloatToStrDot(I.VOH, 6)]));
          N.Resistor('R1106', 'out', 'uv', FC.R3, 'hysterese-feedback');
        end;
      umHystSource:
        N.Line(Format('BHYS 0 uv I=%s*V(en)', [FormatSpice(I.IHyst)]));
    else
      N.Line(Format('BHYS uv 0 I=%s*(1-V(en))', [FormatSpice(I.IHyst)]));
    end;
    N.AnalysisLine(Format('.tran %s %s 0 %s', [FormatSpice(TStop / 20000), FormatSpice(TStop),
      FormatSpice(TStop / 20000)]));
    N.AnalysisLine('.meas tran tup WHEN V(en)=0.5 RISE=1');
    N.AnalysisLine('.meas tran tdn WHEN V(en)=0.5 FALL=1');
    N.AnalysisLine('.meas tran vstart FIND V(vin) WHEN V(en)=0.5 RISE=1');
    N.AnalysisLine('.meas tran vstop FIND V(vin) WHEN V(en)=0.5 FALL=1');
    N.Probe('V(vin) V(uv) V(en)');
  end;
  if not (FC.OK and (FC.NTCOK or FC.UVOK)) then
    N.Comment('Ladning/NTC/UVLO: ugyldige indtastninger - udeladt');
end;

procedure TMod11Frame.BuildBOM(var L: TBOMList);
var
  Grp: string;
begin
  if FU.OK and (FU.CUsed > 0) then
    BOMAdd(L, 'C1101', 'Kondensator', FormatEng(FU.CUsed, 'F', 3), FU.CUsed,
      ESeriesNames[FUIn.Series], CapTypeItems[EnsureRange(cbUType.ItemIndex, 0, 2)],
      Format('Peak-shaving, ESR ≤ %s, V ≥ %s', [FormatEng(FU.ESRMax, 'Ω', 3),
      FormatEng(FUIn.VOC * 1.2, 'V', 3)]), 'Pulslast');
  if FC.OK then
  begin
    Grp := 'Ladning';
    BOMAdd(L, 'R1101', 'Modstand', FormatEng(FC.RProg, 'Ω', 4), FC.RProg,
      ESeriesNames[FCIn.RSeries], '0603', Format('R_prog, I_lad = %s',
      [FormatEng(FC.IActual, 'A', 3)]), Grp);
    BOMAdd(L, 'U1101', 'IC', ChargerNames[FCIn.Charger], 0, '', '',
      'Lineær Li-ion-ladeIC (CC/CV)', Grp);
    if FC.NTCOK then
    begin
      BOMAdd(L, 'R1102', 'Modstand', FormatEng(FC.RT1, 'Ω', 4), FC.RT1,
        ESeriesNames[FCIn.RSeries], '0603', 'NTC-deler R_T1 (V_ref til TS)', Grp);
      if not IsInfinite(FC.RT2) then
        BOMAdd(L, 'R1103', 'Modstand', FormatEng(FC.RT2, 'Ω', 4), FC.RT2,
          ESeriesNames[FCIn.RSeries], '0603', 'NTC-deler R_T2 (TS til GND)', Grp);
      BOMAdd(L, 'RT1101', 'NTC', FormatEng(FCIn.R25, 'Ω', 3), FCIn.R25, '1%',
        '0402', Format('β = %s K, termisk koblet til cellen', [FloatToStrDot(FCIn.Beta, 5)]), Grp);
    end;
    if FC.UVOK then
    begin
      Grp := 'UVLO';
      BOMAdd(L, 'R1104', 'Modstand', FormatEng(FC.R1, 'Ω', 4), FC.R1, ESeriesNames[FCIn.RSeries],
        '0603', 'UVLO-deler top', Grp);
      BOMAdd(L, 'R1105', 'Modstand', FormatEng(FC.R2, 'Ω', 4), FC.R2, ESeriesNames[FCIn.RSeries],
        '0603', 'UVLO-deler bund', Grp);
      if FCIn.Method = umComparator then
      begin
        BOMAdd(L, 'R1106', 'Modstand', FormatEng(FC.R3, 'Ω', 4), FC.R3,
          ESeriesNames[FCIn.RSeries], '0603', 'UVLO hysterese-feedback', Grp);
        BOMAdd(L, 'U1102', 'IC', 'Komparator + reference', 0, '', 'SOT-23',
          Format('V_ref = %s V, push-pull V_OH = %s V', [FloatToStrDot(FCIn.VRef, 4),
          FloatToStrDot(FCIn.VOH, 4)]), Grp);
      end;
    end;
  end;
end;

procedure TMod11Frame.BuildCHeader(H: TCHeaderWriter);
begin
  H.Section(ModuleTitle);
  if FP.OK then
  begin
    H.DefineFloat('EE_BAT_CAPACITY_AH', FP.Q0, 'brugbar ladning efter temperatur og reserve');
    H.DefineFloat('EE_BAT_CAPACITY_NOM_AH', FPIn.CNom * FPIn.NParallel);
    H.DefineFloat('EE_BAT_V_NOM_V', FP.VBat);
    H.DefineFloat('EE_BAT_I_LOAD_AVG_A', FP.ILoadAvg);
    H.DefineFloat('EE_BAT_I_AVG_A', FP.IBatAvg, 'batteriside inkl. regulator');
    H.DefineFloat('EE_BAT_E_CYCLE_J', FP.ECycle);
    H.DefineFloat('EE_BAT_T_CYCLE_S', FP.TCycle);
    if not IsInfinite(FP.LifeH) then
      H.DefineFloat('EE_BAT_LIFETIME_H', FP.LifeH);
    H.DefineFloat('EE_BAT_SELF_DISCHARGE_PER_H', FP.Lambda);
  end;
  if FU.OK then
  begin
    H.DefineFloat('EE_BAT_R_INT_OHM', FUIn.RInt);
    H.DefineFloat('EE_BAT_V_BROWNOUT_V', FUIn.VBrownout);
    H.DefineFloat('EE_BAT_PULSE_V_MIN_V', FU.VMin);
    if FU.CUsed > 0 then H.DefineFloat('EE_BAT_C_BULK_F', FU.CUsed, 'C1101');
  end;
  if FC.OK then
  begin
    H.DefineFloat('EE_BAT_I_CHARGE_A', FC.IActual, 'R1101');
    if FC.NTCOK then
    begin
      H.DefineFloat('EE_BAT_NTC_T_COLD_C', FC.TTrip[0]);
      H.DefineFloat('EE_BAT_NTC_T_COOL_C', FC.TTrip[1]);
      H.DefineFloat('EE_BAT_NTC_T_WARM_C', FC.TTrip[2]);
      H.DefineFloat('EE_BAT_NTC_T_HOT_C', FC.TTrip[3]);
    end;
    if FC.UVOK then
    begin
      H.DefineFloat('EE_BAT_UVLO_START_V', FC.VStartAct);
      H.DefineFloat('EE_BAT_UVLO_STOP_V', FC.VStopAct);
      H.DefineFloat('EE_BAT_UVLO_DIV_RATIO', FC.R2 / (FC.R1 + FC.R2), 'R1105/(R1104+R1105)');
    end;
  end;
end;

{ ============================================================ tilstand }

procedure TMod11Frame.SaveState(Obj: TJSONObject);
var
  i, k: Integer;
  C: TControl;
  Arr: TJSONArray;
  Row: TJSONArray;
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
  Arr := TJSONArray.Create;
  for i := 1 to gridP.RowCount - 1 do
  begin
    Row := TJSONArray.Create;
    for k := 0 to 3 do Row.Add(gridP.Cells[k, i]);
    Arr.Add(Row);
  end;
  Obj.Add('p_modes', Arr);
  Obj.Add('page', FPages.ActivePageIndex);
end;

procedure TMod11Frame.LoadState(Obj: TJSONObject);
var
  i, U, k, n: Integer;
  C: TControl;
  K_: string;
  Arr: TJSONArray;
  Row: TJSONData;
begin
  if Obj = nil then Exit;
  FUpdating := True;
  try
    for i := 0 to High(FState) do
    begin
      C := FState[i].Ctl;
      K_ := FState[i].Key;
      if Obj.Find(K_) = nil then Continue;
      if C is TEngEdit then TEngEdit(C).Text := JSONGetStr(Obj, K_, TEngEdit(C).Text)
      else if C is TComboBox then
      begin
        U := JSONGetInt(Obj, K_, TComboBox(C).ItemIndex);
        if (U >= 0) and (U < TComboBox(C).Items.Count) then TComboBox(C).ItemIndex := U;
      end
      else if C is TCheckBox then TCheckBox(C).Checked := JSONGetBool(Obj, K_, TCheckBox(C).Checked)
      else if C is TSpinEdit then TSpinEdit(C).Value := JSONGetInt(Obj, K_, TSpinEdit(C).Value);
    end;
    Arr := JSONGetArray(Obj, 'p_modes');
    if (Arr <> nil) and (Arr.Count >= 1) then
    begin
      n := Min(Arr.Count, MaxProfileModes);
      gridP.RowCount := n + 1;
      for i := 0 to n - 1 do
      begin
        Row := Arr.Items[i];
        for k := 0 to 7 do gridP.Cells[k, i + 1] := '';
        if Row is TJSONArray then
          for k := 0 to Min(3, TJSONArray(Row).Count - 1) do
            gridP.Cells[k, i + 1] := TJSONArray(Row).Items[k].AsString;
      end;
      btnPAdd.Enabled := gridP.RowCount - 1 < MaxProfileModes;
      btnPDel.Enabled := gridP.RowCount > 2;
    end;
    FPages.ActivePageIndex := EnsureRange(JSONGetInt(Obj, 'page', 0), 0, FPages.PageCount - 1);
    { projekter fra før Etape 15 beholder deres egne tolerancer }
    if (Obj.Find('u_wcg') = nil) and (Obj.Find('u_tol') <> nil) then chkUGlobal.Checked := False;
    if (Obj.Find('c_wcg') = nil) and (Obj.Find('c_rtol') <> nil) then chkCGlobal.Checked := False;
  finally
    FUpdating := False;
  end;
  UpdateVisibility;
  Recalculate;
end;

procedure TMod11Frame.ResetToDefaults;
var
  P: TProfileInput;
  U: TPulseInput;
  C: TChargeInput;
  k: Integer;

  function Ser(Def: TESeries): Integer;
  begin
    if FGlobalSeries = esExact then Result := Ord(Def) else Result := Ord(FGlobalSeries);
  end;

begin
  P := DefaultProfile; U := DefaultPulse; C := DefaultCharge;
  FUpdating := True;
  try
    cbPChem.ItemIndex := Ord(P.Chem); edPCap.SetValue(P.CNom); spPNs.Value := P.NSeries;
    spPNp.Value := P.NParallel; edPTemp.SetValue(P.TempC); edPSelf.SetValue(P.SelfPctMonth);
    edPRes.SetValue(P.ReservePct); cbPReg.ItemIndex := Ord(P.Reg); edPVLoad.SetValue(P.VLoad);
    edPEff.SetValue(P.Eff); edPIQ.SetValue(P.IQ);
    FillProfileGrid(P);
    edUVoc.SetValue(U.VOC); edURint.SetValue(U.RInt); edUIbase.SetValue(U.IBase);
    edUIpk.SetValue(U.IPeak); edUTp.SetValue(U.TPulse); edUPer.SetValue(U.Period);
    edUVbo.SetValue(U.VBrownout); cbUType.ItemIndex := 2; edUEsr.SetValue(U.ESR);
    edUTol.SetValue(U.TolPct); edUCuser.SetValue(U.CUser); cbUSer.ItemIndex := Ord(U.Series);
    cbCChg.ItemIndex := Ord(C.Charger); edCK.SetValue(C.K); edCI.SetValue(C.ICharge);
    edCVin.SetValue(C.VIn); edCVbat.SetValue(C.VBatLow); edCRth.SetValue(C.RthJA);
    edCTa.SetValue(C.TAmb); edCR25.SetValue(C.R25); edCBeta.SetValue(C.Beta);
    for k := 0 to 3 do
    begin
      edCT[k].SetValue(C.TJ[k]);
      edCKj[k].SetValue(C.KJ[k] * 100);
    end;
    cbCMeth.ItemIndex := Ord(C.Method); edCVst.SetValue(C.VStart); edCVsp.SetValue(C.VStop);
    edCVref.SetValue(C.VRef); edCVoh.SetValue(C.VOH); edCIh.SetValue(C.IHyst);
    edCR1.SetValue(C.R1Target); edCRtol.SetValue(C.RTolPct); edCVtol.SetValue(C.VRefTolPct);
    edCItol.SetValue(C.IHystTolPct);
    cbCSer.ItemIndex := Ser(C.RSeries);
    chkUGlobal.Checked := True;
    chkCGlobal.Checked := True;
  finally
    FUpdating := False;
  end;
  UpdateVisibility;
  Recalculate;
end;

procedure TMod11Frame.SetGlobalWorstCase(const S: TWCSettings);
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
