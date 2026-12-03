{ ============================================================================
  EE-Suite Pro  -  uUI_Mod5_HV.pas
  Modul 5 GUI: højspænding og isolation.

  Faneblade:
    1. Creepage & clearance .. regelmotor for IEC 62368-1, IEC 60601-1
                                (MOOP/MOPP), IEC 61010-1 og IPC-2221B
    2. Slids / fræsning ...... rille- og slidsberegning med skitse
    3. Paschen ............... gennemslagsspænding vs. tryk·afstand
  ============================================================================ }
unit uUI_Mod5_HV;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Types, Controls, StdCtrls, ExtCtrls, ComCtrls, Graphics,
  Forms, Grids, Spin, fpjson,
  TAGraph, TASeries, TATypes,
  uCore_UnitParser, uCore_ESeries, uCore_Export, uCore_WorstCase, uUI_ModuleBase,
  uEngine_Mod5_HV;

type
  TM5StateItem = record
    Key: string;
    Ctl: TControl;
  end;

  TMod5Frame = class(TEEModuleFrame)
  private
    FPages: TPageControl;
    FTimer: TTimer;
    FUpdating: Boolean;
    FState: array of TM5StateItem;
    { isolation }
    cbIStd, cbIGrade, cbIMed, cbIIPC, cbIOVC, cbIPD: TComboBox;
    edIVrms, edIVpk, edIVm, edIVtr, edICTI, edIAlt: TEngEdit;
    chkISine, chkIMains, chkIPCB: TCheckBox;
    gridI: TStringGrid;
    memI: TMemo;
    chI: TChart;
    sICl, sICr, sINowCl, sINowCr: TLineSeries;
    FIIn: TIsoInput;
    FI: TIsoResult;
    { slids }
    chkSFrom: TCheckBox;
    edSGap, edSCr, edSCl, edST, edSOv, edSW: TEngEdit;
    cbSPD: TComboBox;
    gridS: TStringGrid;
    pbS: TPaintBox;
    FSIn: TSlotInput;
    FS: TSlotResult;
    { Paschen }
    cbPGas, cbPPress: TComboBox;
    edPA, edPB, edPGam, edPAlt, edPP, edPGap, edPVt: TEngEdit;
    gridP: TStringGrid;
    chP: TChart;
    sPCurve, sPNow, sPMin: TLineSeries;
    FPIn: TPaschenInput;
    FP: TPaschenResult;
    FPGapT: Double;

    procedure Reg(const Key: string; C: TControl);
    function MakeLeft(Tab: TTabSheet): TPanel;
    function RightPanel(Tab: TTabSheet): TPanel;
    procedure AddSplitTop(AParent: TWinControl; Above: TControl);
    function MakeResGrid(AParent: TWinControl; AHeight: Integer): TStringGrid;
    procedure BuildIsoTab(Tab: TTabSheet);
    procedure BuildSlotTab(Tab: TTabSheet);
    procedure BuildPaschenTab(Tab: TTabSheet);
    procedure UpdateVisibility;
    procedure InputChanged(Sender: TObject);
    procedure TimerFired(Sender: TObject);
    procedure ResetClick(Sender: TObject);
    procedure SlotPaint(Sender: TObject);
    function ReadIso: TIsoInput;
    procedure Recalculate;
    procedure CalcIso;
    procedure CalcSlot;
    procedure CalcPaschen;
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
    procedure BuildCHeader(H: TCHeaderWriter); override;
  end;

implementation

const
  StdNames: array[TIsoStandard] of string = ('IEC 62368-1 (ICT/AV)',
    'IEC 60601-1 (medicinsk)', 'IEC 61010-1 (måle-/laboratorieudstyr)',
    'IPC-2221B (funktionel PCB-afstand)');
  OVCNames: array[1..4] of string = ('OVC I', 'OVC II', 'OVC III', 'OVC IV');
  PDNames: array[1..3] of string = ('PD 1 (tør, ren)', 'PD 2 (normal, kondens lejlighedsvis)',
    'PD 3 (ledende forurening)');
  clCl = TColor($00C06000);
  clCr = TColor($000080FF);

{ ----------------------------------------------------------------- hjælp }

function Num(const V: Double; Digits: Integer = 4): string;
begin
  if IsNan(V) then Exit('—');
  if IsInfinite(V) then Exit('∞');
  Result := FloatToStrDot(V, Digits);
end;

function Eng(const V: Double; const U: string; Digits: Integer = 4): string;
begin
  if IsNan(V) then Exit('—');
  if IsInfinite(V) then Exit('∞');
  Result := FormatEng(V, U, Digits);
end;

function MM(const V: Double): string;
begin
  if IsNan(V) then Exit('—');
  if IsInfinite(V) then Exit('∞');
  Result := FormatFloat('0.00', V) + ' mm';
end;

function OkStr(B: Boolean; const Yes: string = 'OK'; const No: string = 'IKKE OK'): string;
begin
  if B then Result := Yes else Result := No;
end;

procedure GridClear(G: TStringGrid);
begin
  G.RowCount := 1;
end;

procedure GridRow(G: TStringGrid; const Cells: array of string);
var
  i: Integer;
begin
  G.RowCount := G.RowCount + 1;
  for i := 0 to Min(High(Cells), G.ColCount - 1) do
    G.Cells[i, G.RowCount - 1] := Cells[i];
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

{ =========================================================== TMod5Frame == }

constructor TMod5Frame.Create(AOwner: TComponent);
var
  T: array[0..2] of TTabSheet;
  i: Integer;
const
  Captions: array[0..2] of string = ('Creepage && clearance', 'Slids / fræsning', 'Paschen');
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
  BuildIsoTab(T[0]);
  BuildSlotTab(T[1]);
  BuildPaschenTab(T[2]);
  MakePlain([edIVrms, edIVpk, edIVm, edIVtr, edICTI, edIAlt, edSGap, edSCr, edSCl, edST,
    edSOv, edSW, edPA, edPB, edPGam, edPAlt, edPP, edPGap, edPVt]);
  FPages.ActivePageIndex := 0;
  FUpdating := False;
  UpdateVisibility;
  FTimer.Enabled := True;
end;

function TMod5Frame.ModuleID: string;
begin
  Result := 'mod5_hv_isolation';
end;

function TMod5Frame.ModuleTitle: string;
begin
  Result := 'Modul 5: Højspænding & isolation';
end;

function TMod5Frame.SupportsSpice: Boolean;
begin
  Result := False;
end;

function TMod5Frame.SupportsBOM: Boolean;
begin
  Result := False;
end;

function TMod5Frame.SupportsCHeader: Boolean;
begin
  Result := True;
end;

procedure TMod5Frame.Reg(const Key: string; C: TControl);
begin
  SetLength(FState, Length(FState) + 1);
  FState[High(FState)].Key := Key;
  FState[High(FState)].Ctl := C;
end;

function TMod5Frame.MakeLeft(Tab: TTabSheet): TPanel;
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

function TMod5Frame.RightPanel(Tab: TTabSheet): TPanel;
begin
  Result := TPanel.Create(Self);
  Result.Parent := Tab;
  Result.Align := alClient;
  Result.BevelOuter := bvNone;
  Result.Caption := '';
end;

procedure TMod5Frame.AddSplitTop(AParent: TWinControl; Above: TControl);
var
  Spl: TSplitter;
begin
  Spl := TSplitter.Create(Self);
  Spl.Parent := AParent;
  Spl.Align := alTop;
  Spl.Top := Above.Top + Above.Height + 1;
  Spl.Height := Px(5);
end;

function TMod5Frame.MakeResGrid(AParent: TWinControl; AHeight: Integer): TStringGrid;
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

{ -------------------------------------------------------------- isolation }

procedure TMod5Frame.BuildIsoTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TIsoInput;
  s: TIsoStandard;
  gr: TInsGrade;
  c: TIPCClass;
  Items: array of string;
begin
  D := DefaultIso;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Standard og isolation');
  Items := nil;
  for s := Low(TIsoStandard) to High(TIsoStandard) do
  begin
    SetLength(Items, Length(Items) + 1);
    Items[High(Items)] := StdNames[s];
  end;
  cbIStd := MakeCombo(G, 'Standard', Items, Ord(D.Std), @InputChanged);
  Items := nil;
  for gr := Low(TInsGrade) to High(TInsGrade) do
  begin
    SetLength(Items, Length(Items) + 1);
    Items[High(Items)] := GradeNames[gr];
  end;
  cbIGrade := MakeCombo(G, 'Isolationsgrad', Items, Ord(D.Grade), @InputChanged);
  cbIMed := MakeCombo(G, 'Beskyttelse', ['MOOP (operatør)', 'MOPP (patient)'],
    Ord(D.MedKind), @InputChanged);
  Items := nil;
  for c := Low(TIPCClass) to High(TIPCClass) do
  begin
    SetLength(Items, Length(Items) + 1);
    Items[High(Items)] := IPCClassNames[c];
  end;
  cbIIPC := MakeCombo(G, 'IPC-kategori', Items, Ord(D.IPCClass), @InputChanged);
  MakeInfoLabel(G, 'IEC 60601-1: Basis/supplerende = 1 MOOP/MOPP, forstærket = 2 MOOP/MOPP ' +
    '(dobbelt isolation).');
  Reg('i_std', cbIStd); Reg('i_grade', cbIGrade); Reg('i_med', cbIMed); Reg('i_ipc', cbIIPC);

  G := MakeGroup(SB, 'Spændinger');
  edIVrms := MakeEngEdit(G, 'U_rms (arbejds)', 'V', D.VRms, @InputChanged);
  chkISine := MakeCheck(G, 'Sinus/DC: U_peak = √2·U_rms', False, @InputChanged);
  edIVpk := MakeEngEdit(G, 'U_peak (arbejds)', 'V', D.VPeak, @InputChanged);
  chkIMains := MakeCheck(G, 'Kredsen er net-forbundet', D.MainsConnected, @InputChanged);
  edIVm := MakeEngEdit(G, 'Net fase-nul (rms)', 'V', D.VMains, @InputChanged);
  edIVtr := MakeEngEdit(G, 'Transient (0 = auto)', 'V', D.VTransient, @InputChanged);
  MakeInfoLabel(G, 'Ved DC sættes U_rms = U_peak. Net-spændingen bestemmer mærkeimpulsen ' +
    '(IEC 60664-1 F.1) og - for 60601-1 MOOP - kolonnen i tabel 13/15.');
  Reg('i_vrms', edIVrms); Reg('i_sine', chkISine); Reg('i_vpk', edIVpk);
  Reg('i_mains', chkIMains); Reg('i_vm', edIVm); Reg('i_vtr', edIVtr);

  G := MakeGroup(SB, 'Miljø og materiale');
  cbIOVC := MakeCombo(G, 'Overspændingskategori', OVCNames, D.OVC - 1, @InputChanged);
  cbIPD := MakeCombo(G, 'Forureningsgrad', PDNames, D.PD - 1, @InputChanged);
  edICTI := MakeEngEdit(G, 'CTI (FR-4 typisk 175)', 'V', D.CTI, @InputChanged);
  chkIPCB := MakeCheck(G, 'Printplade (F.4 printkolonner, PD1/PD2)', D.OnPCB, @InputChanged);
  edIAlt := MakeEngEdit(G, 'Højde (≤ 5000 m)', 'm', D.AltitudeM, @InputChanged);
  MakeInfoLabel(G, 'Materialegruppe: I ≥ 600, II 400-600, IIIa 175-400, IIIb 100-175 V CTI. ' +
    'Højdekorrektion gælder kun luftafstanden.');
  Reg('i_ovc', cbIOVC); Reg('i_pd', cbIPD); Reg('i_cti', edICTI); Reg('i_pcb', chkIPCB);
  Reg('i_alt', edIAlt);
  MakeInfoLabel(SB, 'Tabelværdierne er transskriberet fra sekundære kilder og IEC 60664-1. ' +
    'Endelig godkendelse skal altid ske mod den gældende udgave af standarden.');
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridI := MakeResGrid(Right, Px(230));
  AddSplitTop(Right, gridI);
  memI := TMemo.Create(Self);
  memI.Parent := Right;
  memI.Align := alTop;
  memI.Top := gridI.Top + gridI.Height + Px(10);
  memI.Height := Px(190);
  memI.ReadOnly := True;
  memI.ScrollBars := ssAutoVertical;
  memI.WordWrap := True;
  AddSplitTop(Right, memI);
  chI := MakeChart(Self, Right, 'Krav som funktion af arbejdsspændingen (øvrige valg fastholdt)',
    'U_rms', 'Afstand', True);
  SetLogXLabels(chI, 'V', False);
  MakeLogY(chI, 'm');
  sICl := AddLine(chI, 'Luftafstand', clCl, 2);
  sICr := AddLine(chI, 'Krybestrækning', clCr, 2);
  sINowCl := AddPoints(chI, 'Aktuel luftafstand', clCl, psDiamond);
  sINowCr := AddPoints(chI, 'Aktuel krybestrækning', clCr, psCircle);
end;

{ ------------------------------------------------------------------ slids }

procedure TMod5Frame.BuildSlotTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TSlotInput;
begin
  D := DefaultSlot;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Krav');
  chkSFrom := MakeCheck(G, 'Brug krav fra Creepage && clearance', True, @InputChanged);
  edSCr := MakeEngEdit(G, 'Krævet krybestrækning', 'mm', D.CreepReq, @InputChanged);
  edSCl := MakeEngEdit(G, 'Krævet luftafstand', 'mm', D.ClearReq, @InputChanged);
  cbSPD := MakeCombo(G, 'Forureningsgrad', ['PD 1', 'PD 2', 'PD 3'], D.PD - 1, @InputChanged);
  Reg('s_from', chkSFrom); Reg('s_cr', edSCr); Reg('s_cl', edSCl); Reg('s_pd', cbSPD);
  G := MakeGroup(SB, 'Layout');
  edSGap := MakeEngEdit(G, 'Lederafstand d', 'mm', D.Gap, @InputChanged);
  edSOv := MakeEngEdit(G, 'Parallel længde L_c', 'mm', D.Overlap, @InputChanged);
  edST := MakeEngEdit(G, 'Printtykkelse', 'mm', D.BoardT, @InputChanged);
  edSW := MakeEngEdit(G, 'Fræserbredde w', 'mm', D.SlotW, @InputChanged);
  MakeInfoLabel(G, 'En rille tæller kun, hvis w ≥ X (PD1 0.25 / PD2 1.0 / PD3 1.5 mm). ' +
    'Ikke-gennemgående rille: creepage = d + 2h. Gennemfræset slids: vejen går rundt ' +
    'om slidsens ender. Luftafstanden forbedres ikke af en slids.');
  Reg('s_gap', edSGap); Reg('s_ov', edSOv); Reg('s_t', edST); Reg('s_w', edSW);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridS := MakeResGrid(Right, Px(300));
  AddSplitTop(Right, gridS);
  pbS := TPaintBox.Create(Self);
  pbS.Parent := Right;
  pbS.Align := alClient;
  pbS.OnPaint := @SlotPaint;
end;

{ ---------------------------------------------------------------- Paschen }

procedure TMod5Frame.BuildPaschenTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TPaschenInput;
  g_: TPaschenGas;
  Items: array of string;
begin
  D := DefaultPaschen;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Gas');
  Items := nil;
  for g_ := Low(TPaschenGas) to High(TPaschenGas) do
  begin
    SetLength(Items, Length(Items) + 1);
    Items[High(Items)] := PaschenGasNames[g_];
  end;
  cbPGas := MakeCombo(G, 'Gas', Items, Ord(D.Gas), @InputChanged);
  edPA := MakeEngEdit(G, 'A [1/(cm·Torr)]', '', D.A, @InputChanged);
  edPB := MakeEngEdit(G, 'B [V/(cm·Torr)]', '', D.B, @InputChanged);
  edPGam := MakeEngEdit(G, 'Sekundær-emission γ', '', D.Gamma, @InputChanged);
  MakeInfoLabel(G, 'V_b = B·pd / (ln(A·pd) − ln(ln(1+1/γ))). Konstanterne er tilpasset ' +
    'et begrænset pd-område; for luft ved 1 atm og 1 mm giver modellen ≈ 5 kV (målt ≈ 4.5 kV).');
  Reg('p_gas', cbPGas); Reg('p_a', edPA); Reg('p_b', edPB); Reg('p_gam', edPGam);
  G := MakeGroup(SB, 'Tryk og afstand');
  cbPPress := MakeCombo(G, 'Tryk', ['Fra højde over havet', 'Angivet direkte'], 0, @InputChanged);
  edPAlt := MakeEngEdit(G, 'Højde', 'm', 0, @InputChanged);
  edPP := MakeEngEdit(G, 'Tryk', 'kPa', D.PressKPa, @InputChanged);
  edPGap := MakeEngEdit(G, 'Elektrodeafstand', 'mm', D.GapM * 1e3, @InputChanged);
  edPVt := MakeEngEdit(G, 'Spænding at holde', 'V', 3000, @InputChanged);
  MakeInfoLabel(G, 'Barometrisk formel: p = 101.325·(1 − 2.25577e-5·h)^5.25588 kPa (ICAO-atmosfære op til 32 km). ' +
    'Paschen gælder for homogent felt; spidser og kanter tænder tidligere.');
  Reg('p_pm', cbPPress); Reg('p_alt', edPAlt); Reg('p_p', edPP); Reg('p_gap', edPGap);
  Reg('p_vt', edPVt);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridP := MakeResGrid(Right, Px(250));
  AddSplitTop(Right, gridP);
  chP := MakeChart(Self, Right, 'Paschen-kurve', 'p·d [Torr·cm]', 'V_b', True);
  SetLogXLabels(chP, '', True);
  MakeLogY(chP, 'V');
  sPCurve := AddLine(chP, 'V_b(pd)', clCl, 2);
  sPMin := AddPoints(chP, 'Paschen-minimum', clGray, psCircle);
  sPNow := AddPoints(chP, 'Aktuelt punkt', clReal, psDiamond);
end;

{ ------------------------------------------------------------- styring }

procedure TMod5Frame.UpdateVisibility;
var
  Std: TIsoStandard;
  Custom, Mopp: Boolean;
begin
  Std := TIsoStandard(Max(0, cbIStd.ItemIndex));
  cbIMed.Parent.Visible := Std = isIEC60601;
  cbIIPC.Parent.Visible := Std = isIPC2221B;
  edIVpk.Enabled := not chkISine.Checked;
  Mopp := (Std = isIEC60601) and (cbIMed.ItemIndex = Ord(mkMOPP));
  edIVm.Parent.Visible := (Std <> isIPC2221B) and not Mopp;
  chkIMains.Visible := (Std <> isIPC2221B) and not Mopp;
  edIVtr.Parent.Visible := Std in [isIEC62368, isIEC61010];
  cbIOVC.Parent.Visible := Std in [isIEC62368, isIEC61010];
  cbIPD.Parent.Visible := Std <> isIPC2221B;
  edICTI.Parent.Visible := Std <> isIPC2221B;
  chkIPCB.Visible := Std in [isIEC62368, isIEC61010];
  edSCr.Enabled := not chkSFrom.Checked;
  edSCl.Enabled := not chkSFrom.Checked;
  cbSPD.Enabled := not chkSFrom.Checked;
  Custom := cbPGas.ItemIndex = Ord(pgCustom);
  edPA.Enabled := Custom;
  edPB.Enabled := Custom;
  edPAlt.Parent.Visible := cbPPress.ItemIndex = 0;
  edPP.Parent.Visible := cbPPress.ItemIndex = 1;
  RestackGroups(Self);
end;

procedure TMod5Frame.InputChanged(Sender: TObject);
var
  A, B: Double;
begin
  if FUpdating then Exit;
  if (Sender = cbPGas) and (cbPGas.ItemIndex <> Ord(pgCustom)) then
  begin
    PaschenConstants(TPaschenGas(cbPGas.ItemIndex), A, B);
    FUpdating := True;
    try
      edPA.SetValue(A);
      edPB.SetValue(B);
    finally
      FUpdating := False;
    end;
  end;
  if (Sender = cbIStd) or (Sender = cbIMed) or (Sender = chkISine) or (Sender = chkSFrom) or (Sender = cbPGas) or
     (Sender = cbPPress) then
    UpdateVisibility;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TMod5Frame.TimerFired(Sender: TObject);
begin
  FTimer.Enabled := False;
  Recalculate;
end;

procedure TMod5Frame.ResetClick(Sender: TObject);
begin
  ResetToDefaults;
end;

{ ============================================================ beregning }

procedure TMod5Frame.Recalculate;
begin
  CalcIso;
  CalcSlot;
  CalcPaschen;
end;

function TMod5Frame.ReadIso: TIsoInput;
begin
  Result := DefaultIso;
  Result.Std := TIsoStandard(Max(0, cbIStd.ItemIndex));
  Result.Grade := TInsGrade(Max(0, cbIGrade.ItemIndex));
  Result.MedKind := TMedKind(Max(0, cbIMed.ItemIndex));
  Result.IPCClass := TIPCClass(Max(0, cbIIPC.ItemIndex));
  Result.VRms := edIVrms.Value;
  if chkISine.Checked then Result.VPeak := Result.VRms * Sqrt(2)
  else Result.VPeak := edIVpk.Value;
  Result.MainsConnected := chkIMains.Checked;
  Result.VMains := edIVm.Value;
  Result.VTransient := edIVtr.Value;
  Result.OVC := Max(0, cbIOVC.ItemIndex) + 1;
  Result.PD := Max(0, cbIPD.ItemIndex) + 1;
  Result.CTI := edICTI.Value;
  Result.OnPCB := chkIPCB.Checked;
  Result.AltitudeM := edIAlt.Value;
end;

procedure TMod5Frame.CalcIso;
const
  NS = 80;
var
  I, J: TIsoInput;
  R, RS: TIsoResult;
  k: Integer;
  V, Ratio: Double;
begin
  GridClear(gridI);
  memI.Lines.Clear;
  sICl.Clear; sICr.Clear; sINowCl.Clear; sINowCr.Clear;
  I := ReadIso;
  if chkISine.Checked then
  begin
    FUpdating := True;
    try
      edIVpk.SetValue(I.VPeak);
    finally
      FUpdating := False;
    end;
  end;
  FIIn := I;
  R := AnalyzeIsolation(I);
  FI := R;
  if not R.OK then
  begin
    GridRow(gridI, ['Fejl', R.Msg]);
    if R.Basis <> '' then memI.Lines.Text := R.Basis;
    Exit;
  end;
  GridRow(gridI, ['Standard', StdNames[I.Std]]);
  if I.Std = isIEC60601 then
    GridRow(gridI, ['Beskyttelse', Format('%d × %s', [IfThen(I.Grade = igReinforced, 2, 1),
      OkStr(I.MedKind = mkMOPP, 'MOPP', 'MOOP')])])
  else
    GridRow(gridI, ['Isolationsgrad', GradeNames[I.Grade]]);
  if I.Std <> isIPC2221B then
    GridRow(gridI, ['Materialegruppe (CTI ' + Num(I.CTI, 4) + ' V)', MatGroupNames[R.MatGroup]]);
  GridRow(gridI, ['Luftafstand ved ≤ 2000 m', MM(R.ClearanceBase)]);
  GridRow(gridI, ['Højdefaktor', Num(R.AltFactor, 3)]);
  GridRow(gridI, ['Min. luftafstand (clearance)', MM(R.Clearance)]);
  GridRow(gridI, ['Krybestrækning fra tabel', MM(R.CreepageTable)]);
  GridRow(gridI, ['Min. krybestrækning (creepage)', MM(R.Creepage)]);
  if R.Warnings <> '' then
    GridRow(gridI, ['Advarsel', StringReplace(R.Warnings, LineEnding, ' | ', [rfReplaceAll])]);
  { fælles worst-case: arbejdsspændingen ved +V-tolerance (net-spændingens tolerance er
    allerede indeholdt i standardens tabeller) }
  if FGlobalWC.VTolPct > 0 then
  begin
    J := I;
    J.VRms := I.VRms * (1 + FGlobalWC.VTolPct / 100);
    J.VPeak := I.VPeak * (1 + FGlobalWC.VTolPct / 100);
    RS := AnalyzeIsolation(J);
    if RS.OK then
      GridRow(gridI, [Format('Worst-case: arbejdsspænding +%s %%', [Num(FGlobalWC.VTolPct, 3)]),
        'luft ' + MM(RS.Clearance) + ', kryb ' + MM(RS.Creepage) +
        OkStr((RS.Clearance > R.Clearance) or (RS.Creepage > R.Creepage),
          '  – større krav end nominelt!', '  (samme krav)')]);
  end;
  memI.Lines.Text := R.Basis;
  { sweep over U_rms med fast forhold U_peak/U_rms }
  if I.VRms > 0 then Ratio := I.VPeak / I.VRms else Ratio := Sqrt(2);
  for k := 0 to NS - 1 do
  begin
    V := 10 * Power(1000, k / (NS - 1));
    J := I;
    J.VRms := V;
    J.VPeak := V * Ratio;
    RS := AnalyzeIsolation(J);
    if RS.OK then
    begin
      sICl.AddXY(V, RS.Clearance * 1e-3);
      sICr.AddXY(V, RS.Creepage * 1e-3);
    end;
  end;
  if I.VRms > 0 then
  begin
    sINowCl.AddXY(I.VRms, R.Clearance * 1e-3);
    sINowCr.AddXY(I.VRms, R.Creepage * 1e-3);
  end;
end;

procedure TMod5Frame.CalcSlot;
var
  I: TSlotInput;
  R: TSlotResult;
begin
  GridClear(gridS);
  I := DefaultSlot;
  if chkSFrom.Checked and FI.OK then
  begin
    FUpdating := True;
    try
      edSCr.SetValue(RoundTo(FI.Creepage, -3));
      edSCl.SetValue(RoundTo(FI.Clearance, -3));
      if FIIn.Std = isIPC2221B then cbSPD.ItemIndex := 1
      else cbSPD.ItemIndex := FIIn.PD - 1;
    finally
      FUpdating := False;
    end;
  end;
  I.CreepReq := edSCr.Value;
  I.ClearReq := edSCl.Value;
  I.PD := Max(0, cbSPD.ItemIndex) + 1;
  I.Gap := edSGap.Value;
  I.Overlap := edSOv.Value;
  I.BoardT := edST.Value;
  I.SlotW := edSW.Value;
  FSIn := I;
  R := AnalyzeSlot(I);
  FS := R;
  pbS.Invalidate;
  if not R.OK then
  begin
    GridRow(gridS, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridS, ['Luftafstand d ≥ krav', OkStr(R.ClearOK, Format('OK (%s ≥ %s)', [MM(I.Gap),
    MM(I.ClearReq)]), Format('IKKE OK - øg d til %s (en slids hjælper ikke)', [MM(I.ClearReq)]))]);
  GridRow(gridS, ['Krybestrækning over overfladen', MM(I.Gap) + '  ' +
    OkStr(not R.NeedSlot, 'tilstrækkelig - ingen slids nødvendig', Format('mangler %s',
    [MM(I.CreepReq - I.Gap)]))]);
  GridRow(gridS, ['Mindste rillebredde X', MM(R.X) + '  ' + OkStr(R.SlotCounts,
    '(w opfylder X)', '(w < X: rillen tæller ikke)')]);
  if R.NeedSlot and R.SlotCounts then
  begin
    GridRow(gridS, ['Ikke-gennemgående rille: dybde h', MM(R.GrooveDepth) + '  ' +
      OkStr(R.GrooveFits, 'kan fræses', 'dybere end printet - brug gennemfræset slids')]);
    GridRow(gridS, ['Gennemfræset slids: forlængelse pr. ende', MM(R.Extension)]);
    GridRow(gridS, ['Gennemfræset slids: samlet længde', MM(R.SlotLength)]);
    GridRow(gridS, ['Kontrol: vej rundt om slidsens ende', MM(R.CreepWithSlot)]);
  end
  else if R.NeedSlot then
    GridRow(gridS, ['Løsning', 'Øg fræserbredden til mindst X eller øg d']);
  if R.Msg <> '' then GridRow(gridS, ['Bemærk', R.Msg]);
end;

procedure TMod5Frame.SlotPaint(Sender: TObject);
var
  C: TCanvas;
  W, H, Ls, Lc, d, wS, e, Sc, CX, CY, SpanX, SpanY: Double;
  ax0, ax1, ay0, ay1: Integer;

  function X(V: Double): Integer;
  begin
    Result := Round(CX + V * Sc);
  end;

  function Y(V: Double): Integer;
  begin
    Result := Round(CY + V * Sc);
  end;

begin
  C := pbS.Canvas;
  W := pbS.Width;
  H := pbS.Height;
  C.Brush.Color := clWindow;
  C.Brush.Style := bsSolid;
  C.FillRect(0, 0, pbS.Width, pbS.Height);
  if not FS.OK then Exit;
  d := FSIn.Gap;
  Lc := Max(FSIn.Overlap, d);
  wS := FSIn.SlotW;
  if FS.NeedSlot and FS.SlotCounts and not IsNan(FS.Extension) then
  begin
    e := FS.Extension;
    Ls := FS.SlotLength;
  end
  else
  begin
    e := 0;
    Ls := 0;
  end;
  SpanX := Max(Lc, Ls) + 4 * d;
  SpanY := 5 * d;
  Sc := Min((W - Px(40)) / SpanX, (H - Px(60)) / SpanY);
  if Sc <= 0 then Exit;
  CX := W / 2;
  CY := H / 2 + Px(10);
  { ledere }
  C.Pen.Color := TColor($00206080);
  C.Brush.Color := TColor($0060B0E0);
  C.Rectangle(X(-Lc / 2), Y(-d / 2 - 1.5 * d), X(Lc / 2), Y(-d / 2));
  C.Rectangle(X(-Lc / 2), Y(d / 2), X(Lc / 2), Y(d / 2 + 1.5 * d));
  { slids }
  if Ls > 0 then
  begin
    C.Pen.Color := clBlack;
    C.Brush.Color := TColor($00404040);
    C.Rectangle(X(-Ls / 2), Y(-wS / 2), X(Ls / 2), Y(wS / 2));
    { krybevej rundt om højre ende }
    C.Pen.Color := clRed;
    C.Pen.Width := Px(2);
    C.Pen.Style := psDash;
    ax0 := X(Lc / 2);
    ax1 := X(Ls / 2);
    ay0 := Y(-d / 2);
    ay1 := Y(-wS / 2);
    C.Line(ax0, ay0, ax1, ay1);
    C.Line(ax1, ay1, ax1, Y(wS / 2));
    C.Line(ax1, Y(wS / 2), ax0, Y(d / 2));
    C.Pen.Style := psSolid;
    C.Pen.Width := 1;
  end;
  { mål }
  C.Brush.Style := bsClear;
  C.Font.Color := clWindowText;
  C.TextOut(X(-Lc / 2), Y(-d / 2 - 1.5 * d) - C.TextHeight('X') - Px(2), 'Leder A');
  C.TextOut(X(-Lc / 2), Y(d / 2 + 1.5 * d) + Px(2), 'Leder B');
  C.Pen.Color := clGray;
  C.Line(X(-Lc / 2 - d), Y(-d / 2), X(-Lc / 2 - d), Y(d / 2));
  C.TextOut(X(-Lc / 2 - d) - C.TextWidth('d = ' + MM(d)) - Px(4), Y(0) - C.TextHeight('X') div 2,
    'd = ' + MM(d));
  if Ls > 0 then
    C.TextOut(X(-Ls / 2), Y(wS / 2) + Px(4), Format('Slids %s × %s (forlængelse %s pr. ende)',
      [MM(Ls), MM(wS), MM(e)]))
  else if FS.NeedSlot then
    C.TextOut(Px(10), Px(10), 'Ingen gyldig slids (w < X)')
  else
    C.TextOut(Px(10), Px(10), 'Ingen slids nødvendig');
end;

procedure TMod5Frame.CalcPaschen;
var
  I: TPaschenInput;
  R: TPaschenResult;
  GapT: Double;
begin
  GridClear(gridP);
  sPCurve.Clear; sPNow.Clear; sPMin.Clear;
  I := DefaultPaschen;
  I.Gas := TPaschenGas(Max(0, cbPGas.ItemIndex));
  I.A := edPA.Value;
  I.B := edPB.Value;
  I.Gamma := edPGam.Value;
  if cbPPress.ItemIndex = 0 then I.PressKPa := PressureAtAltitude(edPAlt.Value)
  else I.PressKPa := edPP.Value;
  I.GapM := edPGap.Value * 1e-3;
  FPIn := I;
  R := AnalyzePaschen(I);
  FP := R;
  if not R.OK then
  begin
    GridRow(gridP, ['Fejl', R.Msg]);
    FPGapT := NaN;
    Exit;
  end;
  GridRow(gridP, ['Konstanter A / B', Num(R.A, 4) + ' / ' + Num(R.B, 4)]);
  GridRow(gridP, ['Tryk', Eng(I.PressKPa * 1e3, 'Pa') + Format('  (%s Torr)',
    [Num(I.PressKPa * 7.500617, 4)])]);
  GridRow(gridP, ['p·d', Num(R.PdTorrCm, 4) + ' Torr·cm']);
  GridRow(gridP, ['Gennemslagsspænding V_b', Eng(R.Vb, 'V') + OkStr(R.OnLeftBranch,
    '  (venstre gren: kortere afstand giver HØJERE V_b)', '')]);
  GridRow(gridP, ['Middelfeltstyrke', Eng(R.Eb * 1e-3, 'V') + '/mm']);
  GridRow(gridP, ['Paschen-minimum', Eng(R.VMin, 'V') + ' ved ' + Num(R.PdMin, 4) + ' Torr·cm' +
    Format('  (d = %s ved dette tryk)', [Eng(R.PdMin / (I.PressKPa * 7.500617) / 100, 'm')])]);
  GapT := PaschenGapFor(edPVt.Value, R.A, R.B, I.Gamma, I.PressKPa);
  FPGapT := GapT;
  if GapT = 0 then
    GridRow(gridP, ['Afstand for ' + Eng(edPVt.Value, 'V'), 'Under Paschen-minimum - intet gennemslag uanset afstand'])
  else
    GridRow(gridP, ['Mindste afstand for ' + Eng(edPVt.Value, 'V'), Eng(GapT, 'm')]);
  GridRow(gridP, ['Holder afstanden?', OkStr(IsInfinite(R.Vb) or (R.Vb > edPVt.Value),
    'Ja', 'NEJ - gennemslag')]);
  SetSeriesData(sPCurve, R.PD, R.V);
  sPMin.AddXY(R.PdMin, R.VMin);
  if not IsInfinite(R.Vb) then sPNow.AddXY(R.PdTorrCm, R.Vb);
end;

{ ============================================================ tilstand }

procedure TMod5Frame.SaveState(Obj: TJSONObject);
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
end;

procedure TMod5Frame.LoadState(Obj: TJSONObject);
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
  finally
    FUpdating := False;
  end;
  UpdateVisibility;
  Recalculate;
end;

procedure TMod5Frame.ResetToDefaults;
var
  I: TIsoInput;
  S: TSlotInput;
  P: TPaschenInput;
begin
  I := DefaultIso;
  S := DefaultSlot;
  P := DefaultPaschen;
  FUpdating := True;
  try
    cbIStd.ItemIndex := Ord(I.Std); cbIGrade.ItemIndex := Ord(I.Grade);
    cbIMed.ItemIndex := Ord(I.MedKind); cbIIPC.ItemIndex := Ord(I.IPCClass);
    edIVrms.SetValue(I.VRms); chkISine.Checked := False; edIVpk.SetValue(I.VPeak);
    chkIMains.Checked := I.MainsConnected; edIVm.SetValue(I.VMains);
    edIVtr.SetValue(I.VTransient); cbIOVC.ItemIndex := I.OVC - 1; cbIPD.ItemIndex := I.PD - 1;
    edICTI.SetValue(I.CTI); chkIPCB.Checked := I.OnPCB; edIAlt.SetValue(I.AltitudeM);
    chkSFrom.Checked := True; edSCr.SetValue(S.CreepReq); edSCl.SetValue(S.ClearReq);
    cbSPD.ItemIndex := S.PD - 1; edSGap.SetValue(S.Gap); edSOv.SetValue(S.Overlap);
    edST.SetValue(S.BoardT); edSW.SetValue(S.SlotW);
    cbPGas.ItemIndex := Ord(P.Gas); edPA.SetValue(P.A); edPB.SetValue(P.B);
    edPGam.SetValue(P.Gamma); cbPPress.ItemIndex := 0; edPAlt.SetValue(0);
    edPP.SetValue(P.PressKPa); edPGap.SetValue(P.GapM * 1e3); edPVt.SetValue(3000);
  finally
    FUpdating := False;
  end;
  UpdateVisibility;
  Recalculate;
end;

procedure TMod5Frame.BuildCHeader(H: TCHeaderWriter);
begin
  H.Section(ModuleTitle);
  if FI.OK then
  begin
    H.DefineStr('EE_ISO_STANDARD', StdNames[FIIn.Std]);
    H.DefineFloat('EE_ISO_CLEARANCE_MM', FI.Clearance, 'min. luftafstand inkl. højde');
    H.DefineFloat('EE_ISO_CREEPAGE_MM', FI.Creepage, 'min. krybestrækning');
    H.DefineFloat('EE_ISO_WORK_VRMS', FIIn.VRms);
  end;
  if FS.OK and FS.NeedSlot and FS.SlotCounts then
    H.DefineFloat('EE_ISO_SLOT_LEN_MM', FS.SlotLength, 'gennemfræset slids');
  if FP.OK and not IsInfinite(FP.Vb) then
    H.DefineFloat('EE_PASCHEN_VB_V', FP.Vb, 'gennemslagsspænding');
end;

procedure TMod5Frame.SetGlobalWorstCase(const S: TWCSettings);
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
