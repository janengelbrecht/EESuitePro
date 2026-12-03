{ ============================================================================
  EE-Suite Pro  -  uUI_Mod3_PDNSMPS.pas
  Modul 3 GUI: Power Distribution Network & Power Electronics.

  Faneblade:
    1. PDN .............. målimpedans, op til 12 kondensatorbanker, VRM,
                          plan-par (lumped eller kavitetsmodel), Z(f) til 1 GHz,
                          antiresonans-toppe og kavitetsresonanser
    2. SMPS-effekttrin .. buck/boost/buck-boost/flyback, CCM/DCM, L, strømme,
                          ripple, ESR/ESL-krav, tab og kurveformer
    3. Kompensation ..... Type II/III (K-faktor), komponenter, sløjfe-Bode,
                          fasemargin og forstærkningsmargin
    4. RC-snubber ....... dimensionering fra måling eller L/C, ringe-simulering
    5. Termik ........... R_JC + R_CS + R_SA, Foster-netværk, pulserende last
  ============================================================================ }
unit uUI_Mod3_PDNSMPS;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Types, Controls, StdCtrls, ExtCtrls, ComCtrls, Graphics,
  Forms, Grids, Spin, fpjson, uComplex,
  TAGraph, TASeries, TATypes,
  uCore_UnitParser, uCore_ESeries, uCore_Export, uCore_WorstCase, uUI_ModuleBase,
  uEngine_Mod3_PDN, uEngine_Mod3_SMPS, uEngine_Mod3_Power;

type
  TM3StateItem = record
    Key: string;
    Ctl: TControl;
  end;

  TMod3Frame = class(TEEModuleFrame)
  private
    FPages: TPageControl;
    FTimer: TTimer;
    FUpdating: Boolean;
    FState: array of TM3StateItem;
    { --- PDN --- }
    edVDD, edRip, edDI, edPFMin, edPFMax, edVRMR, edVRML: TEngEdit;
    sePts: TSpinEdit;
    chkPlane, chkCavity, chkShowBanks: TCheckBox;
    edPA, edPB, edPD, edPEr, edPTan, edPCu, edPX, edPY, edPW: TEngEdit;
    gridBanks: TStringGrid;
    chZ: TChart;
    sZ, sZt, sZPlane: TLineSeries;
    sBank: array[0..PDNMaxBanks - 1] of TLineSeries;
    gridPDN: TStringGrid;
    FPDNIn: TPDNInput;
    FPDN: TPDNResult;
    { --- SMPS --- }
    cbTopo, cbMode: TComboBox;
    edVinMin, edVinNom, edVinMax, edVout, edIout, edFsw, edRipR, edDCMF, edLOvr,
      edRdsH, edRdsL, edVf, edDCR, edNRat, edDMax, edCout, edESR, edESL, edDVt,
      edTTr: TEngEdit;
    chkSync: TCheckBox;
    gridSMPS: TStringGrid;
    chWave: TChart;
    sIL, sISw, sIRect: TLineSeries;
    FSMPSIn: TSMPSInput;
    FSMPS: TSMPSResult;
    { --- kompensation --- }
    cbCType, cbCSer: TComboBox;
    edVRamp, edVRef, edR1, edFc, edPM: TEngEdit;
    chkRound: TCheckBox;
    cbCtl, cbSlope: TComboBox;
    edRi, edVSl, edQp: TEngEdit;
    gridComp: TStringGrid;
    chMag, chPh: TChart;
    sPlantDB, sCompDB, sLoopDB, sLoopPh, sPlantPh, sFcMark: TLineSeries;
    FCompIn: TCompInput;
    FComp: TCompResult;
    { --- snubber --- }
    cbSnM: TComboBox;
    edF0, edF1, edCAdd, edLp, edCp, edSnV, edSnF, edKR, edKC, edRPar: TEngEdit;
    gridSn: TStringGrid;
    chRing: TChart;
    sNo, sWith: TLineSeries;
    FSnIn: TSnubberInput;
    FSn: TSnubberResult;
    { --- termik --- }
    edP, edTA, edTJM, edRJC, edRCS, edRSA, edTauSA, edPPk, edTp, edTPer: TEngEdit;
    edFR, edFT: array[0..3] of TEngEdit;
    gridTh: TStringGrid;
    chZth, chTJ: TChart;
    sZth: array[0..6] of TLineSeries;
    sTJ, sTJMax: TLineSeries;
    FThIn: TThermalInput;
    FTh: TThermalResult;

    procedure Reg(const Key: string; C: TControl);
    function MakeLeft(Tab: TTabSheet): TPanel;
    function MakeResGrid(AParent: TWinControl; Cols: Integer; AAlign: TAlign;
      AHeight: Integer): TStringGrid;
    function RightPanel(Tab: TTabSheet): TPanel;
    procedure AddSplitTop(AParent: TWinControl; Above: TControl);
    procedure BuildPDNTab(Tab: TTabSheet);
    procedure BuildSMPSTab(Tab: TTabSheet);
    procedure BuildCompTab(Tab: TTabSheet);
    procedure BuildSnubberTab(Tab: TTabSheet);
    procedure BuildThermalTab(Tab: TTabSheet);
    procedure FillBankGrid(const P: TPDNInput);
    function ReadBanks(var P: TPDNInput; out Msg: string): Boolean;
    procedure BankGridEdited(Sender: TObject);
    procedure BankCheckToggled(Sender: TObject; ACol, ARow: Integer; AState: TCheckBoxState);
    procedure UpdateVisibility;
    procedure InputChanged(Sender: TObject);
    procedure TimerFired(Sender: TObject);
    procedure ResetClick(Sender: TObject);
    procedure Recalculate;
    procedure CalcPDN;
    procedure CalcSMPS;
    procedure CalcComp;
    procedure CalcSnubber;
    procedure CalcThermal;
    procedure SendEMIClick(Sender: TObject);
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
    function ReceiveData(Data: TJSONObject): Boolean; override;
    procedure BuildSpice(N: TSpiceNetlist); override;
    procedure BuildBOM(var L: TBOMList); override;
    procedure BuildCHeader(H: TCHeaderWriter); override;
    procedure SetGlobalESeries(S: TESeries); override;
  end;

implementation

const
  BankColors: array[0..PDNMaxBanks - 1] of TColor = (
    TColor($00B07020), TColor($003080E0), TColor($0040A040), TColor($00A040A0),
    TColor($002090C0), TColor($00606060), TColor($00C0A000), TColor($000060A0),
    TColor($008000FF), TColor($00808000), TColor($004040C0), TColor($00A0A0A0));
  ZthColors: array[0..6] of TColor = (
    TColor($00202020), TColor($00C06000), TColor($0000A000), TColor($000080FF),
    TColor($00A000A0), TColor($002020D0), TColor($00808000));
  ZthDuty: array[0..6] of Double = (0, 0.01, 0.02, 0.05, 0.1, 0.2, 0.5);
  { kolonner i bank-tabellen }
  bcOn = 0; bcName = 1; bcCount = 2; bcC = 3; bcESR = 4; bcESL = 5; bcMount = 6; bcSRF = 7;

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

function IfThenStr(Cond: Boolean; const A: string; const B: string = ''): string;
begin
  if Cond then Result := A else Result := B;
end;

function QpText(const Q: Double): string;
begin
  if IsNan(Q) then Result := '—' else Result := FloatToStrF(Q, ffGeneral, 3, 0);
end;

function IfThenFloat(Cond: Boolean; const A, B: Double): Double;
begin
  if Cond then Result := A else Result := B;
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

function ESeriesCItems: TStringArray;
begin
  Result := ESeriesItems(True);
end;

{ =========================================================== TMod3Frame == }

constructor TMod3Frame.Create(AOwner: TComponent);
var
  T: array[0..4] of TTabSheet;
  i: Integer;
const
  Captions: array[0..4] of string = ('PDN', 'SMPS-effekttrin', 'Kompensation',
    'RC-snubber', 'Termik');
begin
  inherited Create(AOwner);
  FUpdating := True;
  FPages := TPageControl.Create(Self);
  FPages.Parent := Self;
  FPages.Align := alClient;
  for i := 0 to 4 do
  begin
    T[i] := FPages.AddTabSheet;
    T[i].Caption := Captions[i];
  end;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 300;
  FTimer.OnTimer := @TimerFired;
  BuildPDNTab(T[0]);
  BuildSMPSTab(T[1]);
  BuildCompTab(T[2]);
  BuildSnubberTab(T[3]);
  BuildThermalTab(T[4]);
  MakePlain([edVDD, edRip, edDI, edPA, edPB, edPD, edPEr, edPTan, edPCu, edPX, edPY, edPW,
    edVinMin, edVinNom, edVinMax, edVout, edIout, edRipR, edDCMF, edVf, edNRat, edDMax,
    edVRamp, edVRef, edPM, edQp, edSnV, edKR, edKC, edP, edTA, edTJM, edRJC, edRCS, edRSA,
    edPPk, edFR[0], edFR[1], edFR[2], edFR[3]]);
  FPages.ActivePageIndex := 0;
  FUpdating := False;
  UpdateVisibility;
  FTimer.Enabled := True;
end;

function TMod3Frame.ModuleID: string;
begin
  Result := 'mod3_pdn_smps';
end;

function TMod3Frame.ModuleTitle: string;
begin
  Result := 'Modul 3: Power Distribution Network & Power Electronics';
end;

function TMod3Frame.SupportsSpice: Boolean;
begin
  Result := True;
end;

function TMod3Frame.SupportsBOM: Boolean;
begin
  Result := True;
end;

function TMod3Frame.SupportsCHeader: Boolean;
begin
  Result := True;
end;

procedure TMod3Frame.Reg(const Key: string; C: TControl);
begin
  SetLength(FState, Length(FState) + 1);
  FState[High(FState)].Key := Key;
  FState[High(FState)].Ctl := C;
end;

function TMod3Frame.MakeLeft(Tab: TTabSheet): TPanel;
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

function TMod3Frame.RightPanel(Tab: TTabSheet): TPanel;
begin
  Result := TPanel.Create(Self);
  Result.Parent := Tab;
  Result.Align := alClient;
  Result.BevelOuter := bvNone;
  Result.Caption := '';
end;

procedure TMod3Frame.AddSplitTop(AParent: TWinControl; Above: TControl);
var
  Spl: TSplitter;
begin
  Spl := TSplitter.Create(Self);
  Spl.Parent := AParent;
  Spl.Align := alTop;
  Spl.Top := Above.Top + Above.Height + 1;
  Spl.Height := Px(5);
end;

function TMod3Frame.MakeResGrid(AParent: TWinControl; Cols: Integer; AAlign: TAlign;
  AHeight: Integer): TStringGrid;
var
  i: Integer;
begin
  Result := TStringGrid.Create(Self);
  Result.Parent := AParent;
  Result.Align := AAlign;
  if AHeight > 0 then Result.Height := AHeight;
  Result.FixedCols := 0;
  Result.FixedRows := 1;
  Result.RowCount := 1;
  Result.ColCount := Cols;
  Result.DefaultRowHeight := Px(22);
  Result.Options := Result.Options + [goColSizing, goRowSelect, goThumbTracking] - [goRangeSelect];
  Result.ColWidths[0] := Px(280);
  for i := 1 to Cols - 1 do Result.ColWidths[i] := Px(150);
  if Cols = 2 then Result.ColWidths[1] := Px(420);
  Result.Cells[0, 0] := 'Størrelse';
  Result.Cells[1, 0] := 'Værdi';
end;

{ ------------------------------------------------------------------ PDN }

procedure TMod3Frame.BuildPDNTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TPDNInput;
  C: TGridColumn;
  i: Integer;
const
  Heads: array[0..7] of string = ('Aktiv', 'Navn', 'Antal', 'C', 'ESR [Ω]', 'ESL [H]',
    'L_mount [H]', 'SRF');
  Widths: array[0..7] of Integer = (48, 170, 54, 80, 80, 80, 90, 100);
begin
  D := DefaultPDN;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Målimpedans');
  edVDD := MakeEngEdit(G, 'Forsyning VDD', 'V', D.VDD, @InputChanged);
  edRip := MakeEngEdit(G, 'Tilladt ripple', '%', D.RipplePct, @InputChanged);
  edDI := MakeEngEdit(G, 'Transientstrøm ΔI', 'A', D.DeltaI, @InputChanged);
  MakeInfoLabel(G, 'Z_target = VDD · ripple% / ΔI.');
  Reg('vdd', edVDD); Reg('ripple', edRip); Reg('di', edDI);

  G := MakeGroup(SB, 'Frekvens og VRM');
  edPFMin := MakeEngEdit(G, 'f min', 'Hz', D.FMin, @InputChanged);
  edPFMax := MakeEngEdit(G, 'f max', 'Hz', D.FMax, @InputChanged);
  sePts := MakeSpin(G, 'Antal punkter', 50, 2000, D.NPts, @InputChanged);
  edVRMR := MakeEngEdit(G, 'VRM R_out', 'Ω', D.VRMR, @InputChanged);
  edVRML := MakeEngEdit(G, 'VRM L_out', 'H', D.VRML, @InputChanged);
  MakeInfoLabel(G, 'VRM: flad udgangsmodstand i serie med den induktans, der ' +
    'beskriver reguleringssløjfens begrænsede båndbredde.');
  Reg('pfmin', edPFMin); Reg('pfmax', edPFMax); Reg('npts', sePts);
  Reg('vrmr', edVRMR); Reg('vrml', edVRML);

  G := MakeGroup(SB, 'Strøm-/jordplan');
  chkPlane := MakeCheck(G, 'Medtag plan-par', D.PlaneOn, @InputChanged);
  chkCavity := MakeCheck(G, 'Kavitetsmodel (resonanser)', D.CavityModel, @InputChanged);
  edPA := MakeEngEdit(G, 'Længde a', 'mm', D.PlaneA * 1e3, @InputChanged);
  edPB := MakeEngEdit(G, 'Bredde b', 'mm', D.PlaneB * 1e3, @InputChanged);
  edPD := MakeEngEdit(G, 'Afstand d', 'µm', D.PlaneD * 1e6, @InputChanged);
  edPEr := MakeEngEdit(G, 'eps_r', '', D.PlaneEr, @InputChanged);
  edPTan := MakeEngEdit(G, 'tan δ', '', D.PlaneTanD, @InputChanged);
  edPCu := MakeEngEdit(G, 'Kobbertykkelse', 'µm', D.PlaneCuT * 1e6, @InputChanged);
  edPX := MakeEngEdit(G, 'Port x', 'mm', D.PortX * 1e3, @InputChanged);
  edPY := MakeEngEdit(G, 'Port y', 'mm', D.PortY * 1e3, @InputChanged);
  edPW := MakeEngEdit(G, 'Port-bredde', 'mm', D.PortW * 1e3, @InputChanged);
  MakeInfoLabel(G, 'Kavitetsmodel: Okoshi/Lei dobbeltsum med dielektrisk tab og ' +
    'kobbertab. Porten er observationspunktet (IC''ens forsyningsvias); ' +
    'kondensatorerne antages monteret der, deres spredningsinduktans lægges i L_mount.');
  Reg('plane', chkPlane); Reg('cavity', chkCavity); Reg('pa', edPA); Reg('pb', edPB);
  Reg('pd', edPD); Reg('per', edPEr); Reg('ptan', edPTan); Reg('pcu', edPCu);
  Reg('px', edPX); Reg('py', edPY); Reg('pw', edPW);

  G := MakeGroup(SB, 'Visning');
  chkShowBanks := MakeCheck(G, 'Vis de enkelte banker', True, @InputChanged);
  Reg('showbanks', chkShowBanks);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridBanks := TStringGrid.Create(Self);
  gridBanks.Parent := Right;
  gridBanks.Align := alTop;
  gridBanks.Height := Px(22) * (PDNMaxBanks + 1) + Px(24);
  gridBanks.FixedCols := 0;
  gridBanks.FixedRows := 1;
  gridBanks.DefaultRowHeight := Px(22);
  gridBanks.Options := gridBanks.Options + [goEditing, goColSizing, goTabs] - [goRangeSelect];
  for i := 0 to 7 do
  begin
    C := gridBanks.Columns.Add;
    C.Title.Caption := Heads[i];
    C.Width := Px(Widths[i]);
    if i = bcOn then
    begin
      C.ButtonStyle := cbsCheckboxColumn;
      C.ValueChecked := '1';
      C.ValueUnchecked := '0';
    end;
    if i = bcSRF then C.ReadOnly := True;
  end;
  gridBanks.RowCount := PDNMaxBanks + 1;
  gridBanks.OnEditingDone := @BankGridEdited;
  gridBanks.OnCheckboxToggled := @BankCheckToggled;
  AddSplitTop(Right, gridBanks);
  gridPDN := MakeResGrid(Right, 2, alBottom, Px(210));
  chZ := MakeChart(Self, Right, 'PDN-impedans set fra IC''en', 'Frekvens', '|Z| [Ω]', True);
  MakeLogY(chZ, 'Ω');
  for i := 0 to PDNMaxBanks - 1 do
  begin
    sBank[i] := AddLine(chZ, 'Bank ' + IntToStr(i + 1), BankColors[i], 1, psDot);
    sBank[i].Legend.Visible := False;
  end;
  sZPlane := AddLine(chZ, 'Plan alene', clGray, 1, psDash);
  sZt := AddLine(chZ, 'Z_target', clReal, 2, psDash);
  sZ := AddLine(chZ, '|Z| samlet', clIdeal, 2);
  FillBankGrid(D);
end;

procedure TMod3Frame.FillBankGrid(const P: TPDNInput);

  function CellEng(const V: Double): string;
  begin
    Result := StringReplace(FormatEng(V, '', 4), ' ', '', [rfReplaceAll]);
    Result := StringReplace(Result, #$C2#$B5, 'u', [rfReplaceAll]);
  end;

var
  i: Integer;
begin
  for i := 0 to PDNMaxBanks - 1 do
  begin
    if P.Banks[i].Enabled then gridBanks.Cells[bcOn, i + 1] := '1'
    else gridBanks.Cells[bcOn, i + 1] := '0';
    gridBanks.Cells[bcName, i + 1] := P.Banks[i].Name;
    gridBanks.Cells[bcCount, i + 1] := IntToStr(P.Banks[i].Count);
    gridBanks.Cells[bcC, i + 1] := CellEng(P.Banks[i].C);
    gridBanks.Cells[bcESR, i + 1] := CellEng(P.Banks[i].ESR);
    gridBanks.Cells[bcESL, i + 1] := CellEng(P.Banks[i].ESL);
    gridBanks.Cells[bcMount, i + 1] := CellEng(P.Banks[i].LMount);
  end;
end;

function TMod3Frame.ReadBanks(var P: TPDNInput; out Msg: string): Boolean;
var
  i, Cnt: Integer;

  function Cell(ACol, ARow: Integer; const What: string; out V: Double): Boolean;
  begin
    Result := ParseEng(Trim(gridBanks.Cells[ACol, ARow]), V);
    if not Result then
      Msg := Format('Bank %d: ugyldig %s "%s"', [ARow, What, gridBanks.Cells[ACol, ARow]]);
  end;

begin
  Result := False;
  Msg := '';
  for i := 0 to PDNMaxBanks - 1 do
  begin
    P.Banks[i].Enabled := gridBanks.Cells[bcOn, i + 1] = '1';
    P.Banks[i].Name := Trim(gridBanks.Cells[bcName, i + 1]);
    if P.Banks[i].Name = '' then P.Banks[i].Name := Format('Bank %d', [i + 1]);
    if not P.Banks[i].Enabled then Continue;
    if not TryStrToInt(Trim(gridBanks.Cells[bcCount, i + 1]), Cnt) or (Cnt < 1) then
    begin
      Msg := Format('Bank %d: antal skal være et helt tal >= 1', [i + 1]);
      Exit;
    end;
    P.Banks[i].Count := Cnt;
    if not Cell(bcC, i + 1, 'C', P.Banks[i].C) then Exit;
    if not Cell(bcESR, i + 1, 'ESR', P.Banks[i].ESR) then Exit;
    if not Cell(bcESL, i + 1, 'ESL', P.Banks[i].ESL) then Exit;
    if not Cell(bcMount, i + 1, 'L_mount', P.Banks[i].LMount) then Exit;
  end;
  Result := True;
end;

procedure TMod3Frame.BankGridEdited(Sender: TObject);
begin
  InputChanged(Sender);
end;

procedure TMod3Frame.BankCheckToggled(Sender: TObject; ACol, ARow: Integer;
  AState: TCheckBoxState);
begin
  InputChanged(Sender);
end;

{ ----------------------------------------------------------------- SMPS }

procedure TMod3Frame.BuildSMPSTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TSMPSInput;
  Items: TStringArray;
  T: TSMPSTopology;
begin
  D := DefaultSMPS;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Topologi');
  SetLength(Items, Ord(High(TSMPSTopology)) + 1);
  for T := Low(TSMPSTopology) to High(TSMPSTopology) do Items[Ord(T)] := SMPSTopologyNames[T];
  cbTopo := MakeCombo(G, 'Konverter', Items, Ord(D.Topology), @InputChanged);
  cbMode := MakeCombo(G, 'Dimensionér L', ['CCM (ripple r)', 'DCM (k · L_krit)'],
    Ord(D.DesignMode), @InputChanged);
  edRipR := MakeEngEdit(G, 'Ripple r = ΔI/I_L', '', D.RippleRatio, @InputChanged);
  edDCMF := MakeEngEdit(G, 'DCM-faktor', '', D.DCMFactor, @InputChanged);
  edLOvr := MakeEngEdit(G, 'Fast L (0 = auto)', 'H', D.LOverride, @InputChanged);
  MakeInfoLabel(G, 'CCM: L vælges, så r ikke overskrides ved nogen Vin. Driftstilstanden ' +
    '(CCM/DCM) bestemmes derefter for hvert driftspunkt.');
  Reg('topo', cbTopo); Reg('dmode', cbMode); Reg('rr', edRipR); Reg('dcmf', edDCMF);
  Reg('lovr', edLOvr);

  G := MakeGroup(SB, 'Spændinger og last');
  edVinMin := MakeEngEdit(G, 'Vin min', 'V', D.VinMin, @InputChanged);
  edVinNom := MakeEngEdit(G, 'Vin nominel', 'V', D.VinNom, @InputChanged);
  edVinMax := MakeEngEdit(G, 'Vin max', 'V', D.VinMax, @InputChanged);
  edVout := MakeEngEdit(G, '|Vout|', 'V', D.Vout, @InputChanged);
  edIout := MakeEngEdit(G, 'Iout', 'A', D.Iout, @InputChanged);
  edFsw := MakeEngEdit(G, 'Switchfrekvens', 'Hz', D.Fsw, @InputChanged);
  Reg('vinmin', edVinMin); Reg('vinnom', edVinNom); Reg('vinmax', edVinMax);
  Reg('vout', edVout); Reg('iout', edIout); Reg('fsw', edFsw);

  G := MakeGroup(SB, 'Halvledere og spole');
  edRdsH := MakeEngEdit(G, 'R_DS(on) kontakt', 'Ω', D.RdsHigh, @InputChanged);
  edRdsL := MakeEngEdit(G, 'R_DS(on) synkron', 'Ω', D.RdsLow, @InputChanged);
  chkSync := MakeCheck(G, 'Synkron ensretning (boost/bb/flyback)', D.Synchronous, @InputChanged);
  edVf := MakeEngEdit(G, 'Diode V_f', 'V', D.Vf, @InputChanged);
  edDCR := MakeEngEdit(G, 'Spole-DCR', 'Ω', D.DCR, @InputChanged);
  edTTr := MakeEngEdit(G, 'Skiftetid t_r = t_f', 's', D.TTrans, @InputChanged);
  edNRat := MakeEngEdit(G, 'Flyback Np/Ns (0 = auto)', '', D.NRatio, @InputChanged);
  edDMax := MakeEngEdit(G, 'Flyback D ved Vin min', '', D.DMax, @InputChanged);
  Reg('rdsh', edRdsH); Reg('rdsl', edRdsL); Reg('sync', chkSync); Reg('vf', edVf);
  Reg('dcr', edDCR); Reg('ttr', edTTr); Reg('nrat', edNRat); Reg('dmax', edDMax);

  G := MakeGroup(SB, 'Udgangskondensator');
  edCout := MakeEngEdit(G, 'Cout', 'F', D.Cout, @InputChanged);
  edESR := MakeEngEdit(G, 'ESR', 'Ω', D.ESR, @InputChanged);
  edESL := MakeEngEdit(G, 'ESL', 'H', D.ESL, @InputChanged);
  edDVt := MakeEngEdit(G, 'Mål ΔV (pk-pk)', 'V', D.DeltaVTarget, @InputChanged);
  MakeInfoLabel(G, 'C_min, ESR_max og ESL_max beregnes hver for sig, som om hele ' +
    'ripple-budgettet går til det ene bidrag. Den faktiske ripple er summen.');
  Reg('cout', edCout); Reg('esr', edESR); Reg('esl', edESL); Reg('dvt', edDVt);
  MakeButton(SB, 'Send til Modul 4 (ledningsbåren EMI)', @SendEMIClick);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridSMPS := MakeResGrid(Right, 4, alTop, Px(520));
  gridSMPS.Cells[1, 0] := 'Vin min';
  gridSMPS.Cells[2, 0] := 'Vin nom';
  gridSMPS.Cells[3, 0] := 'Vin max';
  AddSplitTop(Right, gridSMPS);
  chWave := MakeChart(Self, Right, 'Strømme ved Vin nom (2 perioder)', 'Tid [µs]', 'Strøm [A]', False);
  sIL := AddLine(chWave, 'Spole / magnetisering (primær)', clIdeal, 2);
  sISw := AddLine(chWave, 'Kontakt', clReal, 1, psDash);
  sIRect := AddLine(chWave, 'Ensretter (sekundær)', TColor($0000A000), 1, psDash);
end;

{ --------------------------------------------------------- kompensation }

procedure TMod3Frame.BuildCompTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TCompInput;
begin
  D := DefaultComp;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Styring');
  cbCtl := MakeCombo(G, 'Kontrolmetode', [CtlModeNames[cmVoltage], CtlModeNames[cmPeakCurrent]],
    Ord(D.Control), @InputChanged);
  edVRamp := MakeEngEdit(G, 'PWM-rampe V_ramp', 'V', D.VRamp, @InputChanged);
  edRi := MakeEngEdit(G, 'Strømmåling R_i', 'V/A', D.Ri, @InputChanged);
  cbSlope := MakeCombo(G, 'Slope compensation', ['Automatisk (Q_p-mål)', 'Fast rampe-amplitude'],
    0, @InputChanged);
  edQp := MakeEngEdit(G, 'Største Q_p ved f_sw/2', '', D.QpTarget, @InputChanged);
  edVSl := MakeEngEdit(G, 'Rampe-amplitude pr. periode', 'V', D.VSlope, @InputChanged);
  MakeInfoLabel(G, 'Peak current mode: Ridleys model med samplings-dobbeltpolen ved f_sw/2. ' +
    'R_i = R_sense·A_cs er spændingen på strømkomparatorens indgang pr. ampere spolestrøm (primærstrøm for ' +
    'flyback). Rampen er målt på samme side som R_i·i_L. Q_p = 1 giver god dæmpning; ' +
    'mc·D'' skal være over 0,5 for at undgå subharmonisk svingning.');
  Reg('ctl', cbCtl); Reg('ri', edRi); Reg('slope', cbSlope); Reg('qp', edQp); Reg('vsl', edVSl);
  G := MakeGroup(SB, 'Fejlforstærker');
  cbCType := MakeCombo(G, 'Kompensator', [CompTypeNames[ctTypeII], CompTypeNames[ctTypeIII]],
    Ord(D.CType), @InputChanged);
  edVRef := MakeEngEdit(G, 'Referencespænding', 'V', D.VRef, @InputChanged);
  edR1 := MakeEngEdit(G, 'R1 (top i deler)', 'Ω', D.R1, @InputChanged);
  edFc := MakeEngEdit(G, 'Krydsning f_c (0 = auto)', 'Hz', D.Fc, @InputChanged);
  edPM := MakeEngEdit(G, 'Ønsket fasemargin', '°', D.PMTarget, @InputChanged);
  chkRound := MakeCheck(G, 'Afrund til E-serie', D.RoundE, @InputChanged);
  cbCSer := MakeCombo(G, 'E-serie for C', ESeriesCItems, Ord(D.ESeriesC), @InputChanged);
  MakeInfoLabel(G, 'Inverterende fejlforstærker (ideel op-amp). Current mode bruger normalt ' +
    'Type II. K-faktor-metoden (Venable). Auto f_c = min(f_sw/10, f_RHP/4). ' +
    'Modstande afrundes til den globale E-serie fra værktøjslinjen. ' +
    'Plant-modellen bruger effekttrinnet ved Vin nom.');
  Reg('ctype', cbCType); Reg('vramp', edVRamp); Reg('vref', edVRef); Reg('r1', edR1);
  Reg('fc', edFc); Reg('pm', edPM); Reg('rounde', chkRound); Reg('cser', cbCSer);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridComp := MakeResGrid(Right, 2, alTop, Px(330));
  AddSplitTop(Right, gridComp);
  chPh := MakeChart(Self, Right, '', 'Frekvens', 'Fase [°]', True);
  chPh.Align := alBottom;
  chPh.Height := Px(230);
  sLoopPh := AddLine(chPh, 'Sløjfe', clIdeal, 2);
  sPlantPh := AddLine(chPh, 'Plant', clGray, 1, psDash);
  chMag := MakeChart(Self, Right, 'Sløjfeforstærkning T = Gc · Gvd / V_ramp', 'Frekvens',
    'Forstærkning [dB]', True);
  sPlantDB := AddLine(chMag, 'Plant Gvd/V_ramp', clGray, 1, psDash);
  sCompDB := AddLine(chMag, 'Kompensator', TColor($0000A000), 1, psDash);
  sLoopDB := AddLine(chMag, 'Sløjfe T', clIdeal, 2);
  sFcMark := AddPoints(chMag, 'f_c', clReal, psCircle);
end;

{ ------------------------------------------------------------- snubber }

procedure TMod3Frame.BuildSnubberTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TSnubberInput;
begin
  D := DefaultSnubber;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Parasitisk ringekreds');
  cbSnM := MakeCombo(G, 'Metode', [SnubberMethodNames[snMeasured], SnubberMethodNames[snKnownLC]],
    Ord(D.Method), @InputChanged);
  edF0 := MakeEngEdit(G, 'Ringefrekvens f0', 'Hz', D.F0, @InputChanged);
  edF1 := MakeEngEdit(G, 'f1 med C_add', 'Hz', D.F1, @InputChanged);
  edCAdd := MakeEngEdit(G, 'C_add', 'F', D.CAdd, @InputChanged);
  edLp := MakeEngEdit(G, 'L_p', 'H', D.Lp, @InputChanged);
  edCp := MakeEngEdit(G, 'C_p', 'F', D.Cp, @InputChanged);
  edRPar := MakeEngEdit(G, 'Seriemodstand r_p', 'Ω', D.RPar, @InputChanged);
  MakeInfoLabel(G, 'Mål ringningen på switch-knuden, læg en kendt kondensator C_add ' +
    'parallelt (typisk 2-4 × C_oss) og mål igen. Halveres frekvensen, er C_add = 3·C_p.');
  Reg('snm', cbSnM); Reg('f0', edF0); Reg('f1', edF1); Reg('cadd', edCAdd); Reg('lp', edLp);
  Reg('cp', edCp); Reg('rpar', edRPar);
  G := MakeGroup(SB, 'Snubber og drift');
  edSnV := MakeEngEdit(G, 'Omskiftet spænding', 'V', D.V, @InputChanged);
  edSnF := MakeEngEdit(G, 'Switchfrekvens', 'Hz', D.Fsw, @InputChanged);
  edKR := MakeEngEdit(G, 'R_s = k_R · Z0, k_R', '', D.KR, @InputChanged);
  edKC := MakeEngEdit(G, 'C_s = k_C · C_p, k_C', '', D.KC, @InputChanged);
  MakeInfoLabel(G, 'Klassisk valg: R_s = Z0 og C_s = 3-4 × C_p. Større C_s dæmper ' +
    'bedre men øger tabet C_s·V²·f_sw.');
  Reg('snv', edSnV); Reg('snf', edSnF); Reg('kr', edKR); Reg('kc', edKC);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridSn := MakeResGrid(Right, 2, alTop, Px(330));
  AddSplitTop(Right, gridSn);
  chRing := MakeChart(Self, Right, 'Spændingsspring på switch-knuden', 'Tid [ns]', 'Spænding [V]', False);
  sNo := AddLine(chRing, 'Uden snubber', clGray, 1);
  sWith := AddLine(chRing, 'Med RC-snubber', clIdeal, 2);
end;

{ --------------------------------------------------------------- termik }

procedure TMod3Frame.BuildThermalTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TThermalInput;
  i: Integer;
  Lb: string;
  Lab: TAxisLabeler;
begin
  D := DefaultThermal;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Kontinuert last');
  edP := MakeEngEdit(G, 'Effekttab P', 'W', D.P, @InputChanged);
  edTA := MakeEngEdit(G, 'Omgivelse T_A', '°C', D.TA, @InputChanged);
  edTJM := MakeEngEdit(G, 'T_J,max', '°C', D.TJMax, @InputChanged);
  edRJC := MakeEngEdit(G, 'R_θJC', 'K/W', D.RJC, @InputChanged);
  edRCS := MakeEngEdit(G, 'R_θCS (interface)', 'K/W', D.RCS, @InputChanged);
  edRSA := MakeEngEdit(G, 'R_θSA (køleplade)', 'K/W', D.RSA, @InputChanged);
  Reg('p', edP); Reg('ta', edTA); Reg('tjm', edTJM); Reg('rjc', edRJC); Reg('rcs', edRCS);
  Reg('rsa', edRSA);
  G := MakeGroup(SB, 'Transient: Foster-netværk J-C');
  for i := 0 to 3 do
  begin
    Lb := IntToStr(i + 1);
    edFR[i] := MakeEngEdit(G, 'R' + Lb + ' (relativ)', '', D.JC[i].R, @InputChanged);
    edFT[i] := MakeEngEdit(G, 'τ' + Lb, 's', D.JC[i].Tau, @InputChanged);
    Reg('fr' + Lb, edFR[i]);
    Reg('ft' + Lb, edFT[i]);
  end;
  edTauSA := MakeEngEdit(G, 'Køleplade τ_SA', 's', D.TauSA, @InputChanged);
  MakeInfoLabel(G, 'R-værdierne normaliseres, så summen er R_θJC. Aflæs R_i og τ_i i ' +
    'databladets Foster-model (eller tilpas Z_th-kurven). R_θCS regnes uden ' +
    'varmekapacitet.');
  Reg('tausa', edTauSA);
  G := MakeGroup(SB, 'Pulserende last');
  edPPk := MakeEngEdit(G, 'Pulseffekt P_pk', 'W', D.PPk, @InputChanged);
  edTp := MakeEngEdit(G, 'Pulsbredde t_p', 's', D.Tp, @InputChanged);
  edTPer := MakeEngEdit(G, 'Periode T', 's', D.TPer, @InputChanged);
  Reg('ppk', edPPk); Reg('tp', edTp); Reg('tper', edTPer);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridTh := MakeResGrid(Right, 2, alTop, Px(330));
  AddSplitTop(Right, gridTh);
  chTJ := MakeChart(Self, Right, 'T_J ved pulstog (stationært, 3 perioder)', 'Tid [ms]',
    'T_J [°C]', False);
  chTJ.Align := alBottom;
  chTJ.Height := Px(220);
  sTJ := AddLine(chTJ, 'T_J', clReal, 2);
  sTJMax := AddLine(chTJ, 'T_J,max', clGray, 1, psDash);
  chZth := MakeChart(Self, Right, 'Transient termisk impedans Z_th,JC', 'Pulsbredde t_p [s]',
    'Z_th [K/W]', True);
  Lab := TAxisLabeler.Create(chZth);
  Lab.UnitStr := 's';
  chZth.BottomAxis.OnGetMarkText := @Lab.GetMarkText;
  MakeLogY(chZth, '');
  for i := 0 to 6 do
    if i = 0 then
      sZth[i] := AddLine(chZth, 'Enkeltpuls', ZthColors[i], 2)
    else
      sZth[i] := AddLine(chZth, 'D = ' + FloatToStrDot(ZthDuty[i], 3), ZthColors[i], 1);
end;

{ ------------------------------------------------------------ hændelser }

procedure TMod3Frame.UpdateVisibility;
var
  Meas, Fly, PlaneOn: Boolean;
begin
  Meas := cbSnM.ItemIndex = Ord(snMeasured);
  edF0.Parent.Visible := Meas;
  edF1.Parent.Visible := Meas;
  edCAdd.Parent.Visible := Meas;
  edLp.Parent.Visible := not Meas;
  edCp.Parent.Visible := not Meas;
  Fly := cbTopo.ItemIndex = Ord(stFlyback);
  edNRat.Parent.Visible := Fly;
  edDMax.Parent.Visible := Fly;
  chkSync.Visible := cbTopo.ItemIndex <> Ord(stBuck);
  edVf.Parent.Visible := (cbTopo.ItemIndex <> Ord(stBuck)) and not chkSync.Checked;
  edRipR.Parent.Visible := cbMode.ItemIndex = Ord(smCCM);
  edDCMF.Parent.Visible := cbMode.ItemIndex = Ord(smDCM);
  cbCSer.Parent.Visible := chkRound.Checked;
  edVRamp.Parent.Visible := cbCtl.ItemIndex = Ord(cmVoltage);
  edRi.Parent.Visible := cbCtl.ItemIndex = Ord(cmPeakCurrent);
  cbSlope.Parent.Visible := cbCtl.ItemIndex = Ord(cmPeakCurrent);
  edQp.Parent.Visible := (cbCtl.ItemIndex = Ord(cmPeakCurrent)) and (cbSlope.ItemIndex = 0);
  edVSl.Parent.Visible := (cbCtl.ItemIndex = Ord(cmPeakCurrent)) and (cbSlope.ItemIndex = 1);
  PlaneOn := chkPlane.Checked;
  chkCavity.Visible := PlaneOn;
  edPA.Parent.Visible := PlaneOn;
  edPB.Parent.Visible := PlaneOn;
  edPD.Parent.Visible := PlaneOn;
  edPEr.Parent.Visible := PlaneOn;
  edPTan.Parent.Visible := PlaneOn;
  edPCu.Parent.Visible := PlaneOn and chkCavity.Checked;
  edPX.Parent.Visible := PlaneOn and chkCavity.Checked;
  edPY.Parent.Visible := PlaneOn and chkCavity.Checked;
  edPW.Parent.Visible := PlaneOn and chkCavity.Checked;
  RestackGroups(Self);
end;

procedure TMod3Frame.InputChanged(Sender: TObject);
begin
  if FUpdating then Exit;
  if (Sender = cbSnM) or (Sender = cbTopo) or (Sender = cbMode) or (Sender = chkSync) or
     (Sender = chkRound) or (Sender = chkPlane) or (Sender = chkCavity) or (Sender = cbCtl) or
     (Sender = cbSlope) then
    UpdateVisibility;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TMod3Frame.TimerFired(Sender: TObject);
begin
  FTimer.Enabled := False;
  Recalculate;
end;

procedure TMod3Frame.ResetClick(Sender: TObject);
begin
  ResetToDefaults;
end;

procedure TMod3Frame.SetGlobalESeries(S: TESeries);
begin
  inherited SetGlobalESeries(S);
  if not FUpdating then InputChanged(Self);
end;

{ ============================================================ beregning }

procedure TMod3Frame.Recalculate;
begin
  CalcPDN;
  CalcSMPS;
  CalcComp;
  CalcSnubber;
  CalcThermal;
end;

procedure TMod3Frame.CalcPDN;

  function Clip(const A: TDoubleDynArray; const Lim: Double): TDoubleDynArray;
  var
    k: Integer;
  begin
    Result := Copy(A);
    for k := 0 to High(Result) do
      if Result[k] > Lim then Result[k] := NaN;
  end;

var
  P: TPDNInput;
  R: TPDNResult;
  Msg, S: string;
  i, b, Cnt: Integer;
  Cap: Double;
begin
  GridClear(gridPDN);
  sZ.Clear;
  sZt.Clear;
  sZPlane.Clear;
  for b := 0 to PDNMaxBanks - 1 do sBank[b].Clear;
  P := DefaultPDN;
  P.VDD := edVDD.Value;
  P.RipplePct := edRip.Value;
  P.DeltaI := edDI.Value;
  P.FMin := edPFMin.Value;
  P.FMax := edPFMax.Value;
  P.NPts := sePts.Value;
  P.VRMR := edVRMR.Value;
  P.VRML := edVRML.Value;
  P.PlaneOn := chkPlane.Checked;
  P.CavityModel := chkCavity.Checked;
  P.PlaneA := edPA.Value * 1e-3;
  P.PlaneB := edPB.Value * 1e-3;
  P.PlaneD := edPD.Value * 1e-6;
  P.PlaneEr := edPEr.Value;
  P.PlaneTanD := edPTan.Value;
  P.PlaneCuT := edPCu.Value * 1e-6;
  P.PortX := edPX.Value * 1e-3;
  P.PortY := edPY.Value * 1e-3;
  P.PortW := edPW.Value * 1e-3;
  FPDN := Default(TPDNResult);
  if not ReadBanks(P, Msg) then
  begin
    for b := 1 to PDNMaxBanks do gridBanks.Cells[bcSRF, b] := '';
    GridRow(gridPDN, ['Fejl', Msg]);
    Status('Modul 3 PDN: ' + Msg);
    Exit;
  end;
  FPDNIn := P;
  R := AnalyzePDN(P);
  FPDN := R;
  for b := 0 to PDNMaxBanks - 1 do
    if P.Banks[b].Enabled then
      gridBanks.Cells[bcSRF, b + 1] := Eng(BankSRF(P.Banks[b]), 'Hz')
    else
      gridBanks.Cells[bcSRF, b + 1] := '';
  if not R.OK then
  begin
    GridRow(gridPDN, ['Fejl', R.Msg]);
    Status('Modul 3 PDN: ' + R.Msg);
    Exit;
  end;
  SetSeriesData(sZ, R.Freq, R.ZMag);
  if not IsNan(R.ZTarget) and (R.ZTarget > 0) then
  begin
    sZt.AddXY(R.Freq[0], R.ZTarget);
    sZt.AddXY(R.Freq[High(R.Freq)], R.ZTarget);
  end;
  { delkurver klippes over 30 × max(|Z|, Z_target), så den samlede kurve
    får plads i den logaritmiske akse }
  Cap := 30 * Max(R.ZMax, IfThenFloat(IsNan(R.ZTarget), 0, R.ZTarget));
  if P.PlaneOn then SetSeriesData(sZPlane, R.Freq, Clip(R.ZPlaneMag, Cap));
  if chkShowBanks.Checked then
  begin
    for b := 0 to PDNMaxBanks - 1 do
      if P.Banks[b].Enabled then
      begin
        SetSeriesData(sBank[b], R.Freq, Clip(R.ZBankMag[b], Cap));
        sBank[b].Title := P.Banks[b].Name;
        sBank[b].Legend.Visible := True;
      end
      else
        sBank[b].Legend.Visible := False;
  end
  else
    for b := 0 to PDNMaxBanks - 1 do sBank[b].Legend.Visible := False;
  GridRow(gridPDN, ['Målimpedans Z_target', Eng(R.ZTarget, 'Ω')]);
  GridRow(gridPDN, ['Største |Z| i området', Eng(R.ZMax, 'Ω') + ' ved ' + Eng(R.FZMax, 'Hz')]);
  if Length(R.Bands) = 0 then
    GridRow(gridPDN, ['Overholdelse', 'OK: |Z| <= Z_target i hele området'])
  else
  begin
    S := '';
    for i := 0 to High(R.Bands) do
    begin
      if i > 0 then S := S + ';  ';
      S := S + Eng(R.Bands[i].F1, 'Hz') + ' – ' + Eng(R.Bands[i].F2, 'Hz') +
        ' (maks ' + Eng(R.Bands[i].ZMax, 'Ω') + ')';
      if i = 4 then
      begin
        S := S + ' …';
        Break;
      end;
    end;
    GridRow(gridPDN, ['Overskridelse (|Z| > Z_target)', S]);
  end;
  GridRow(gridPDN, ['Samlet kapacitans', Eng(R.CTotal, 'F')]);
  if P.PlaneOn then
  begin
    GridRow(gridPDN, ['Plan-kapacitans', Eng(R.PlaneC, 'F')]);
    S := '';
    Cnt := 0;
    for i := 0 to High(R.Modes) do
    begin
      if Cnt = 6 then Break;
      if S <> '' then S := S + ',  ';
      S := S + Format('(%d,%d) %s', [R.Modes[i].M, R.Modes[i].N, Eng(R.Modes[i].F, 'Hz')]);
      Inc(Cnt);
    end;
    if S = '' then S := 'ingen under 3·f_max';
    GridRow(gridPDN, ['Kavitetsresonanser f_mn', S]);
    if P.CavityModel then
      GridRow(gridPDN, ['Kavitetsmodel', Format('%d modes summeret', [R.PlaneModesUsed])]);
  end;
  GridRow(gridPDN, ['Tilladt samlet L ved f_max', Eng(R.LMaxAtFMax, 'H')]);
  S := '';
  Cnt := 0;
  for i := 0 to High(R.Peaks) do
  begin
    if Cnt = 6 then Break;
    if S <> '' then S := S + ',  ';
    S := S + Eng(R.Peaks[i].F, 'Hz') + ': ' + Eng(R.Peaks[i].Z, 'Ω');
    Inc(Cnt);
  end;
  if S = '' then S := 'ingen';
  GridRow(gridPDN, ['Antiresonans-toppe', S]);
  for b := 0 to PDNMaxBanks - 1 do
    if P.Banks[b].Enabled then
      GridRow(gridPDN, [P.Banks[b].Name, Format('%d × %s: SRF %s, |Z|min %s', [P.Banks[b].Count,
        Eng(P.Banks[b].C, 'F'), Eng(R.BankSRF[b], 'Hz'), Eng(R.BankZMin[b], 'Ω')])]);
  if Length(R.Bands) = 0 then
    Status('Modul 3 PDN: Z_target overholdt')
  else
    Status(Format('Modul 3 PDN: Z_target overskredet i %d bånd', [Length(R.Bands)]));
end;

procedure TMod3Frame.CalcSMPS;
var
  S: TSMPSInput;
  R: TSMPSResult;
  T, IL, ISw, IRect: TDoubleDynArray;
  i: Integer;
  Sec: string;
  WV: TWCVarArray;
  WDV, WIPk: TWCResult;

  procedure Row3(const Name: string; const V0, V1, V2: string);
  begin
    GridRow(gridSMPS, [Name, V0, V1, V2]);
  end;

  procedure RowE(const Name, U: string; const A, B, C: Double);
  begin
    Row3(Name, Eng(A, U), Eng(B, U), Eng(C, U));
  end;

begin
  GridClear(gridSMPS);
  sIL.Clear;
  sISw.Clear;
  sIRect.Clear;
  S := DefaultSMPS;
  S.Topology := TSMPSTopology(Max(0, cbTopo.ItemIndex));
  S.DesignMode := TSMPSMode(Max(0, cbMode.ItemIndex));
  S.VinMin := edVinMin.Value;
  S.VinNom := edVinNom.Value;
  S.VinMax := edVinMax.Value;
  S.Vout := edVout.Value;
  S.Iout := edIout.Value;
  S.Fsw := edFsw.Value;
  S.RippleRatio := edRipR.Value;
  S.DCMFactor := edDCMF.Value;
  S.LOverride := edLOvr.Value;
  S.RdsHigh := edRdsH.Value;
  S.RdsLow := edRdsL.Value;
  S.Synchronous := chkSync.Checked and (S.Topology <> stBuck);
  S.Vf := edVf.Value;
  S.DCR := edDCR.Value;
  S.NRatio := edNRat.Value;
  S.DMax := edDMax.Value;
  S.Cout := edCout.Value;
  S.ESR := edESR.Value;
  S.ESL := edESL.Value;
  S.DeltaVTarget := edDVt.Value;
  S.TTrans := edTTr.Value;
  FSMPSIn := S;
  R := AnalyzeSMPS(S);
  FSMPS := R;
  if not R.OK then
  begin
    Row3('Fejl', R.Msg, '', '');
    Status('Modul 3 SMPS: ' + R.Msg);
    Exit;
  end;
  if S.Topology = stFlyback then Sec := ' (sekundær)' else Sec := '';
  Row3('Valgt induktans L' + IfThenStr(S.Topology = stFlyback, ' (primær)'),
    Eng(R.L, 'H'), '', '');
  Row3('Kritisk L (CCM/DCM-grænse, min)', Eng(R.LCritMin, 'H'), '', '');
  if S.Topology = stFlyback then
    Row3('Omsætning Np/Ns', Num(R.N), 'Ns/Np = ' + Num(1 / R.N), '');
  with R do
  begin
    Row3('Tilstand', SMPSModeNames[OP[0].Mode], SMPSModeNames[OP[1].Mode], SMPSModeNames[OP[2].Mode]);
    Row3('Duty cycle D', Num(OP[0].D), Num(OP[1].D), Num(OP[2].D));
    Row3('Afmagnetisering D2', Num(OP[0].D2), Num(OP[1].D2), Num(OP[2].D2));
    RowE('Spolens middelstrøm I_L', 'A', OP[0].IL, OP[1].IL, OP[2].IL);
    RowE('Ripple ΔI_L (pk-pk)', 'A', OP[0].DeltaI, OP[1].DeltaI, OP[2].DeltaI);
    RowE('Topstrøm I_pk', 'A', OP[0].IPk, OP[1].IPk, OP[2].IPk);
    RowE('Topstrøm ensretter' + Sec, 'A', OP[0].IPkSec, OP[1].IPkSec, OP[2].IPkSec);
    RowE('Spole RMS', 'A', OP[0].ILRms, OP[1].ILRms, OP[2].ILRms);
    RowE('Kontakt RMS', 'A', OP[0].ISwRms, OP[1].ISwRms, OP[2].ISwRms);
    RowE('Ensretter RMS' + Sec, 'A', OP[0].IRectRms, OP[1].IRectRms, OP[2].IRectRms);
    RowE('Ensretter middel' + Sec, 'A', OP[0].IRectAvg, OP[1].IRectAvg, OP[2].IRectAvg);
    RowE('Indgangsstrøm middel', 'A', OP[0].IinAvg, OP[1].IinAvg, OP[2].IinAvg);
    RowE('C_in RMS-strøm', 'A', OP[0].ICinRms, OP[1].ICinRms, OP[2].ICinRms);
    RowE('C_out RMS-strøm', 'A', OP[0].ICoutRms, OP[1].ICoutRms, OP[2].ICoutRms);
    RowE('Kontakt spændingsstress', 'V', OP[0].VSwStress, OP[1].VSwStress, OP[2].VSwStress);
    RowE('Ensretter spændingsstress' + Sec, 'V', OP[0].VRectStress, OP[1].VRectStress, OP[2].VRectStress);
    RowE('ΔV fra kapacitans', 'V', OP[0].DVCap, OP[1].DVCap, OP[2].DVCap);
    RowE('ΔV fra ESR', 'V', OP[0].DVESR, OP[1].DVESR, OP[2].DVESR);
    RowE('ΔV fra ESL (spids)', 'V', OP[0].DVESL, OP[1].DVESL, OP[2].DVESL);
    RowE('ΔV samlet (konservativ sum)', 'V', OP[0].DVTotal, OP[1].DVTotal, OP[2].DVTotal);
    RowE('Ledningstab kontakt', 'W', OP[0].PCondSw, OP[1].PCondSw, OP[2].PCondSw);
    RowE('Tab ensretter', 'W', OP[0].PCondRect, OP[1].PCondRect, OP[2].PCondRect);
    RowE('Tab DCR', 'W', OP[0].PDCR, OP[1].PDCR, OP[2].PDCR);
    RowE('Switch-tab (½·V·I·t·f, to flanker)', 'W', OP[0].PSwitching, OP[1].PSwitching, OP[2].PSwitching);
    Row3('Virkningsgrad (estimat)', Num(OP[0].Efficiency * 100, 4) + ' %',
      Num(OP[1].Efficiency * 100, 4) + ' %', Num(OP[2].Efficiency * 100, 4) + ' %');
    Row3('C_out min (kun kapacitiv ripple)', Eng(CoutMin, 'F'), '', '');
    Row3('ESR max (kun ESR-ripple)', Eng(ESRMax, 'Ω'), '', '');
    Row3('ESL max (kun ESL-spids)', Eng(ESLMax, 'H'), '', '');
    Row3('LC-dobbeltpol f0 (Vin nom)', Eng(F0, 'Hz'), '', '');
    Row3('ESR-nul', Eng(FESR, 'Hz'), '', '');
    Row3('Højreplan-nul f_RHP (Vin min)', Eng(FRHP, 'Hz'), '', '');
  end;
  { fælles worst-case: L- og C_out-tolerance + TK, værste V_in i området }
  SMPSRippleWorstCase(S, R, FGlobalWC, WV, WDV, WIPk);
  if WDV.OK then
    Row3('Worst-case ΔV samlet (L, C_out, alle V_in)', WCMinMaxText(WDV, 'V'), WCSpreadPct(WDV),
      WCDominantText(WV, WDV))
  else if WDV.Msg <> '' then
    Row3('Worst-case ΔV samlet', WDV.Msg, '', '');
  if WIPk.OK then
    Row3('Worst-case topstrøm I_pk (alle V_in)', WCMinMaxText(WIPk, 'A'), WCSpreadPct(WIPk),
      WCDominantText(WV, WIPk));
  Waveforms(S, R, R.OP[1], 400, T, IL, ISw, IRect);
  for i := 0 to High(T) do T[i] := T[i] * 1e6;
  SetSeriesData(sIL, T, IL);
  SetSeriesData(sISw, T, ISw);
  SetSeriesData(sIRect, T, IRect);
  Status(Format('Modul 3 SMPS: L = %s, η = %s %% ved Vin nom',
    [Eng(R.L, 'H'), Num(R.OP[1].Efficiency * 100, 3)]));
end;

procedure TMod3Frame.CalcComp;
var
  CI: TCompInput;
  C: TCompResult;
  WV: TWCVarArray;
  WFc, WPM: TWCResult;
begin
  GridClear(gridComp);
  sPlantDB.Clear;
  sCompDB.Clear;
  sLoopDB.Clear;
  sLoopPh.Clear;
  sPlantPh.Clear;
  sFcMark.Clear;
  CI := DefaultComp;
  CI.CType := TCompType(Max(0, cbCType.ItemIndex));
  CI.VRamp := edVRamp.Value;
  CI.Control := TCtlMode(Max(0, cbCtl.ItemIndex));
  CI.Ri := edRi.Value;
  CI.SlopeAuto := cbSlope.ItemIndex <> 1;
  CI.QpTarget := edQp.Value;
  CI.VSlope := edVSl.Value;
  CI.VRef := edVRef.Value;
  CI.R1 := edR1.Value;
  CI.Fc := edFc.Value;
  CI.PMTarget := edPM.Value;
  CI.RoundE := chkRound.Checked;
  CI.ESeriesR := FGlobalSeries;
  CI.ESeriesC := TESeries(Max(0, cbCSer.ItemIndex));
  FCompIn := CI;
  C := DesignCompensation(FSMPSIn, FSMPS, CI);
  FComp := C;
  if not C.OK then
  begin
    GridRow(gridComp, ['Fejl', C.Msg]);
    Exit;
  end;
  if C.Msg <> '' then GridRow(gridComp, ['Bemærk', C.Msg]);
  GridRow(gridComp, ['Mål: f_c / fasemargin', Eng(C.FcTarget, 'Hz') + ' / ' + Num(CI.PMTarget, 3) + '°']);
  if CI.Control = cmPeakCurrent then
  begin
    GridRow(gridComp, ['Slope compensation S_e', Eng(C.Se, 'V/s') + '  (' + Eng(C.VSlope, 'V') +
      ' pr. periode)']);
    GridRow(gridComp, ['S_n / S_f ved Vin min', Eng(C.Sn[0], 'V/s') + ' / ' + Eng(C.Sf[0], 'V/s')]);
    GridRow(gridComp, ['m_c ved Vin min / nom / max', Num(C.Mc[0], 4) + ' / ' + Num(C.Mc[1], 4) +
      ' / ' + Num(C.Mc[2], 4)]);
    GridRow(gridComp, ['Q_p ved Vin min / nom / max', QpText(C.Qp[0]) + ' / ' + QpText(C.Qp[1]) +
      ' / ' + QpText(C.Qp[2]) + IfThenStr(not C.SubOK, '  – subharmonisk ustabil!')]);
    GridRow(gridComp, ['Plant Gvc ved DC', Num(20 * Log10(C.GvcDC), 4) + ' dB (' +
      Num(C.GvcDC, 4) + ' V/V)']);
    GridRow(gridComp, ['V_c ved fuld last (Vin nom)', Eng(C.VcPk, 'V') +
      '  = R_i·I_pk + S_e·D·T_s']);
  end;
  GridRow(gridComp, ['Plant ved f_c', Num(C.PlantGainDB, 4) + ' dB, ' + Num(C.PlantPhase, 4) + '°']);
  GridRow(gridComp, ['Fase-boost / K', Num(C.Boost, 4) + '° / ' + Num(C.K, 4)]);
  GridRow(gridComp, ['R1 / R_bias', Eng(C.R1, 'Ω') + ' / ' + Eng(C.RBias, 'Ω')]);
  GridRow(gridComp, ['R2 (ideel)', Eng(C.R2, 'Ω') + '  (' + Eng(C.R2i, 'Ω') + ')']);
  GridRow(gridComp, ['C1 (ideel)', Eng(C.C1, 'F') + '  (' + Eng(C.C1i, 'F') + ')']);
  GridRow(gridComp, ['C2 (ideel)', Eng(C.C2, 'F') + '  (' + Eng(C.C2i, 'F') + ')']);
  if CI.CType = ctTypeIII then
  begin
    GridRow(gridComp, ['R3 (ideel)', Eng(C.R3, 'Ω') + '  (' + Eng(C.R3i, 'Ω') + ')']);
    GridRow(gridComp, ['C3 (ideel)', Eng(C.C3, 'F') + '  (' + Eng(C.C3i, 'F') + ')']);
  end;
  GridRow(gridComp, ['Nuller f_z1 / f_z2', Eng(C.Fz1, 'Hz') + ' / ' + Eng(C.Fz2, 'Hz')]);
  GridRow(gridComp, ['Poler f_p1 / f_p2', Eng(C.Fp1, 'Hz') + ' / ' + Eng(C.Fp2, 'Hz')]);
  GridRow(gridComp, ['Opnået f_c', Eng(C.Fc, 'Hz')]);
  GridRow(gridComp, ['Opnået fasemargin', Num(C.PM, 4) + '°']);
  if IsNan(C.GM) then
    GridRow(gridComp, ['Forstærkningsmargin', 'fasen når ikke -180° under f_sw'])
  else
    GridRow(gridComp, ['Forstærkningsmargin', Num(C.GM, 4) + ' dB ved ' + Eng(C.F180, 'Hz')]);
  { fælles worst-case: L, C_out og kompensationens R/C (tolerance + TK) ved V_in,nom }
  CompWorstCase(FSMPSIn, FSMPS, CI, C, FGlobalWC, WV, WFc, WPM);
  if WFc.OK then
    GridRow(gridComp, ['Worst-case f_c', WCLineText(WV, WFc, 'Hz')]);
  if WPM.OK then
    GridRow(gridComp, ['Worst-case fasemargin', Num(WPM.Min, 4) + '° … ' + Num(WPM.Max, 4) +
      '°  (mest ' + WCDominantText(WV, WPM) + ')' + IfThenStr(WPM.Min < 30, '  – under 30°!')])
  else if WFc.OK or (WPM.Msg <> '') then
    GridRow(gridComp, ['Worst-case fasemargin', 'sløjfen krydser ikke 0 dB i alle hjørner']);
  if CI.Control = cmPeakCurrent then
  begin
    chMag.Title.Text.Text := 'Sløjfeforstærkning T = Gc · Gvc (peak current mode)';
    sPlantDB.Title := 'Plant Gvc';
  end
  else
  begin
    chMag.Title.Text.Text := 'Sløjfeforstærkning T = Gc · Gvd / V_ramp';
    sPlantDB.Title := 'Plant Gvd/V_ramp';
  end;
  SetSeriesData(sPlantDB, C.Freq, C.PlantDB);
  SetSeriesData(sCompDB, C.Freq, C.CompDB);
  SetSeriesData(sLoopDB, C.Freq, C.LoopDB);
  SetSeriesData(sLoopPh, C.Freq, C.LoopPh);
  SetSeriesData(sPlantPh, C.Freq, C.PlantPh);
  if not IsNan(C.Fc) then sFcMark.AddXY(C.Fc, 0);
end;

{ Etape 16: indgangsstrømmen ved Vin min sendes til Modul 4 → Ledningsbåren EMI }
{ MOSFET-data fra Modul 9 (kind = 'mosfet') }
function TMod3Frame.ReceiveData(Data: TJSONObject): Boolean;
var
  Rds, Ttr: Double;
  P: string;
begin
  Result := False;
  if (Data = nil) or (JSONGetStr(Data, 'kind', '') <> 'mosfet') then Exit;
  Rds := JSONGetFloat(Data, 'rds', NaN);
  Ttr := JSONGetFloat(Data, 'ttr', NaN);
  if IsNan(Rds) or IsNan(Ttr) or (Rds <= 0) or (Ttr <= 0) then Exit;
  FUpdating := True;
  try
    edRdsH.SetValue(Rds);
    edTTr.SetValue(Ttr);
  finally
    FUpdating := False;
  end;
  FPages.ActivePageIndex := 1;
  Recalculate;
  P := JSONGetStr(Data, 'part', '');
  if P <> '' then P := P + ': ';
  Status(Format('Modul 3: %sR_DS(on) kontakt = %s (ved T_J %s °C) og skiftetid = %s fra Modul 9. ' +
    'Den synkrone kontakt er uændret.', [P, Eng(Rds, 'Ω'), Num(JSONGetFloat(Data, 'tj', 25), 3),
    Eng(Ttr, 's')]));
  Result := True;
end;

procedure TMod3Frame.SendEMIClick(Sender: TObject);
var
  Data: TJSONObject;
  OP: TOperatingPoint;
  Iv: Double;
begin
  CalcSMPS;
  if not FSMPS.OK then
  begin
    Status('Modul 3: effekttrinnet er ikke gyldigt – ' + FSMPS.Msg);
    Exit;
  end;
  OP := FSMPS.OP[0];
  if OP.Mode = smCCM then Iv := Max(OP.IL - OP.DeltaI / 2, 0) else Iv := 0;
  Data := TJSONObject.Create;
  try
    Data.Add('kind', 'cond_emi');
    if FSMPSIn.Topology = stBoost then
    begin
      Data.Add('wave', 1);
      if OP.Mode = smCCM then Data.Add('d2', 0.0) else Data.Add('d2', OP.D2);
    end
    else
      Data.Add('wave', 0);
    Data.Add('fsw', FSMPSIn.Fsw);
    Data.Add('d', OP.D);
    Data.Add('ivalley', Iv);
    Data.Add('ipeak', OP.IPk);
    Data.Add('tr', FSMPSIn.TTrans);
    Data.Add('vinmin', FSMPSIn.VinMin);
    Data.Add('pout', FSMPSIn.Vout * FSMPSIn.Iout);
    Data.Add('eff', OP.Efficiency);
    if SendToModule('mod4_emc', Data) then
      Status(Format('Indgangsstrøm ved Vin min sendt til Modul 4: D = %s, I_top = %s, f_sw = %s',
        [Num(OP.D, 4), Eng(OP.IPk, 'A'), Eng(FSMPSIn.Fsw, 'Hz')]))
    else
      Status('Modul 4 blev ikke fundet');
  finally
    Data.Free;
  end;
end;

procedure TMod3Frame.CalcSnubber;
var
  S: TSnubberInput;
  R: TSnubberResult;
  T: TDoubleDynArray;
  i: Integer;
begin
  GridClear(gridSn);
  sNo.Clear;
  sWith.Clear;
  S := DefaultSnubber;
  S.Method := TSnubberMethod(Max(0, cbSnM.ItemIndex));
  S.F0 := edF0.Value;
  S.F1 := edF1.Value;
  S.CAdd := edCAdd.Value;
  S.Lp := edLp.Value;
  S.Cp := edCp.Value;
  S.V := edSnV.Value;
  S.Fsw := edSnF.Value;
  S.KR := edKR.Value;
  S.KC := edKC.Value;
  S.RPar := edRPar.Value;
  FSnIn := S;
  R := AnalyzeSnubber(S);
  FSn := R;
  if not R.OK then
  begin
    GridRow(gridSn, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridSn, ['Parasitisk L_p', Eng(R.Lp, 'H')]);
  GridRow(gridSn, ['Parasitisk C_p', Eng(R.Cp, 'F')]);
  GridRow(gridSn, ['Ringefrekvens f0', Eng(R.F0, 'Hz')]);
  GridRow(gridSn, ['Karakteristisk impedans Z0', Eng(R.Z0, 'Ω')]);
  GridRow(gridSn, ['Snubber R_s', Eng(R.Rs, 'Ω') + '  (E-serie: ' +
    Eng(ENearest(R.Rs, FGlobalSeries), 'Ω') + ')']);
  GridRow(gridSn, ['Snubber C_s', Eng(R.Cs, 'F') + '  (E12: ' + Eng(ENearest(R.Cs, esE12), 'F') + ')']);
  GridRow(gridSn, ['Effekt i R_s (C_s·V²·f_sw)', Eng(R.PRs, 'W')]);
  GridRow(gridSn, ['Energi pr. flanke', Eng(R.EPerEdge, 'J')]);
  GridRow(gridSn, ['Spidsstrøm i R_s (V/R_s)', Eng(R.IPeak, 'A')]);
  GridRow(gridSn, ['Dæmpning ζ uden / med', Num(R.ZetaNo, 3) + ' / ' + Num(R.ZetaWith, 3)]);
  GridRow(gridSn, ['Oversving uden / med', Num(R.OvershootNo, 3) + ' % / ' + Num(R.OvershootWith, 3) + ' %']);
  SetLength(T, Length(R.T));
  for i := 0 to High(T) do T[i] := R.T[i] * 1e9;
  SetSeriesData(sNo, T, R.VNo);
  SetSeriesData(sWith, T, R.VWith);
end;

procedure TMod3Frame.CalcThermal;
var
  Ti: TThermalInput;
  R: TThermalResult;
  i, k: Integer;
  X, Y, Tm, TJ: TDoubleDynArray;
  JCNet: array of TFosterPair;
  Tp: Double;
  TiW: TThermalInput;
  RLo, RHi: TThermalResult;
begin
  GridClear(gridTh);
  for k := 0 to 6 do sZth[k].Clear;
  sTJ.Clear;
  sTJMax.Clear;
  Ti := DefaultThermal;
  Ti.P := edP.Value;
  Ti.TA := edTA.Value;
  Ti.TJMax := edTJM.Value;
  Ti.RJC := edRJC.Value;
  Ti.RCS := edRCS.Value;
  Ti.RSA := edRSA.Value;
  for i := 0 to 3 do
  begin
    Ti.JC[i].R := edFR[i].Value;
    Ti.JC[i].Tau := edFT[i].Value;
  end;
  Ti.TauSA := edTauSA.Value;
  Ti.PPk := edPPk.Value;
  Ti.Tp := edTp.Value;
  Ti.TPer := edTPer.Value;
  FThIn := Ti;
  R := AnalyzeThermal(Ti);
  FTh := R;
  if not R.OK then
  begin
    GridRow(gridTh, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridTh, ['Samlet R_θJA', Num(R.RTot, 4) + ' K/W']);
  GridRow(gridTh, ['T_J (kontinuert)', Num(R.TJ, 4) + ' °C' +
    IfThenStr(R.TJ > Ti.TJMax, '  – OVER T_J,max!')]);
  GridRow(gridTh, ['T_C (kapsel) / T_S (køleplade)', Num(R.TC, 4) + ' / ' + Num(R.TS, 4) + ' °C']);
  if R.RSAReq > 0 then
    GridRow(gridTh, ['Krævet R_θSA for T_J,max', Num(R.RSAReq, 4) + ' K/W'])
  else
    GridRow(gridTh, ['Krævet R_θSA for T_J,max', 'Ikke muligt: R_θJC + R_θCS er for stor']);
  GridRow(gridTh, ['Maks. kontinuert effekt', Eng(R.PMax, 'W')]);
  GridRow(gridTh, ['Puls: D / middeleffekt', Num(R.Duty, 4) + ' / ' + Eng(R.PAvg, 'W')]);
  GridRow(gridTh, ['Puls: effektiv Z_th,JA', Num(R.ZthPulse, 4) + ' K/W']);
  GridRow(gridTh, ['Puls: T_J top / bund (stationært)', Num(R.TJPkPulse, 4) + ' / ' +
    Num(R.TJMinPulse, 4) + ' °C' + IfThenStr(R.TJPkPulse > Ti.TJMax, '  – OVER T_J,max!')]);
  GridRow(gridTh, ['Enkeltpuls fra T_A', Num(R.TJSingle, 4) + ' °C']);
  GridRow(gridTh, ['Maks. pulseffekt for T_J,max', Eng(R.PPkMax, 'W')]);
  { fælles worst-case: T_A gennemløber T_min..T_max }
  TiW := Ti;
  TiW.TA := FGlobalWC.TMin;
  RLo := AnalyzeThermal(TiW);
  TiW.TA := FGlobalWC.TMax;
  RHi := AnalyzeThermal(TiW);
  if RLo.OK and RHi.OK then
  begin
    GridRow(gridTh, [Format('Worst-case T_J, T_A = %s … %s °C', [Num(FGlobalWC.TMin, 3),
      Num(FGlobalWC.TMax, 3)]), Num(RLo.TJ, 4) + ' … ' + Num(RHi.TJ, 4) + ' °C' +
      IfThenStr(RHi.TJ > Ti.TJMax, '  – OVER T_J,max!')]);
    GridRow(gridTh, ['Worst-case puls-top T_J', Num(RLo.TJPkPulse, 4) + ' … ' + Num(RHi.TJPkPulse, 4) +
      ' °C' + IfThenStr(RHi.TJPkPulse > Ti.TJMax, '  – OVER T_J,max!')]);
  end;
  { Z_th,JC-kurver (som i datablade) }
  SetLength(JCNet, 4);
  for i := 0 to 3 do JCNet[i] := R.Net[i];
  SetLength(X, 200);
  SetLength(Y, 200);
  for k := 0 to 6 do
  begin
    for i := 0 to 199 do
    begin
      Tp := 1e-6 * Power(1e7, i / 199);
      X[i] := Tp;
      Y[i] := FosterZthPulse(JCNet, Tp, ZthDuty[k]);
    end;
    SetSeriesData(sZth[k], X, Y);
  end;
  ThermalPulseWave(Ti, R, 3, 600, Tm, TJ);
  for i := 0 to High(Tm) do Tm[i] := Tm[i] * 1e3;
  SetSeriesData(sTJ, Tm, TJ);
  sTJMax.AddXY(0, Ti.TJMax);
  sTJMax.AddXY(Tm[High(Tm)], Ti.TJMax);
end;

{ ============================================================== tilstand }

procedure TMod3Frame.SaveState(Obj: TJSONObject);
var
  i, b: Integer;
  C: TControl;
  Arr: TJSONArray;
  BO: TJSONObject;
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
  for b := 1 to PDNMaxBanks do
  begin
    BO := TJSONObject.Create;
    BO.Add('on', gridBanks.Cells[bcOn, b] = '1');
    BO.Add('name', gridBanks.Cells[bcName, b]);
    BO.Add('count', gridBanks.Cells[bcCount, b]);
    BO.Add('c', gridBanks.Cells[bcC, b]);
    BO.Add('esr', gridBanks.Cells[bcESR, b]);
    BO.Add('esl', gridBanks.Cells[bcESL, b]);
    BO.Add('lmount', gridBanks.Cells[bcMount, b]);
    Arr.Add(BO);
  end;
  Obj.Add('banks', Arr);
end;

procedure TMod3Frame.LoadState(Obj: TJSONObject);
var
  i, U: Integer;
  C: TControl;
  K: string;
  Arr: TJSONArray;
  BO: TJSONObject;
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
    Arr := JSONGetArray(Obj, 'banks');
    if Arr <> nil then
      for i := 0 to Min(Arr.Count, PDNMaxBanks) - 1 do
        if Arr.Items[i] is TJSONObject then
        begin
          BO := TJSONObject(Arr.Items[i]);
          if JSONGetBool(BO, 'on', False) then gridBanks.Cells[bcOn, i + 1] := '1'
          else gridBanks.Cells[bcOn, i + 1] := '0';
          gridBanks.Cells[bcName, i + 1] := JSONGetStr(BO, 'name', gridBanks.Cells[bcName, i + 1]);
          gridBanks.Cells[bcCount, i + 1] := JSONGetStr(BO, 'count', gridBanks.Cells[bcCount, i + 1]);
          gridBanks.Cells[bcC, i + 1] := JSONGetStr(BO, 'c', gridBanks.Cells[bcC, i + 1]);
          gridBanks.Cells[bcESR, i + 1] := JSONGetStr(BO, 'esr', gridBanks.Cells[bcESR, i + 1]);
          gridBanks.Cells[bcESL, i + 1] := JSONGetStr(BO, 'esl', gridBanks.Cells[bcESL, i + 1]);
          gridBanks.Cells[bcMount, i + 1] := JSONGetStr(BO, 'lmount', gridBanks.Cells[bcMount, i + 1]);
        end;
  finally
    FUpdating := False;
  end;
  UpdateVisibility;
  Recalculate;
end;

procedure TMod3Frame.ResetToDefaults;
var
  P: TPDNInput;
  S: TSMPSInput;
  CI: TCompInput;
  Sn: TSnubberInput;
  T: TThermalInput;
  i: Integer;
begin
  P := DefaultPDN;
  S := DefaultSMPS;
  CI := DefaultComp;
  Sn := DefaultSnubber;
  T := DefaultThermal;
  FUpdating := True;
  try
    edVDD.SetValue(P.VDD); edRip.SetValue(P.RipplePct); edDI.SetValue(P.DeltaI);
    edPFMin.SetValue(P.FMin); edPFMax.SetValue(P.FMax); sePts.Value := P.NPts;
    edVRMR.SetValue(P.VRMR); edVRML.SetValue(P.VRML);
    chkPlane.Checked := P.PlaneOn; chkCavity.Checked := P.CavityModel;
    edPA.SetValue(P.PlaneA * 1e3); edPB.SetValue(P.PlaneB * 1e3); edPD.SetValue(P.PlaneD * 1e6);
    edPEr.SetValue(P.PlaneEr); edPTan.SetValue(P.PlaneTanD); edPCu.SetValue(P.PlaneCuT * 1e6);
    edPX.SetValue(P.PortX * 1e3); edPY.SetValue(P.PortY * 1e3); edPW.SetValue(P.PortW * 1e3);
    chkShowBanks.Checked := True;
    FillBankGrid(P);
    cbTopo.ItemIndex := Ord(S.Topology); cbMode.ItemIndex := Ord(S.DesignMode);
    edRipR.SetValue(S.RippleRatio); edDCMF.SetValue(S.DCMFactor); edLOvr.SetValue(S.LOverride);
    edVinMin.SetValue(S.VinMin); edVinNom.SetValue(S.VinNom); edVinMax.SetValue(S.VinMax);
    edVout.SetValue(S.Vout); edIout.SetValue(S.Iout); edFsw.SetValue(S.Fsw);
    edRdsH.SetValue(S.RdsHigh); edRdsL.SetValue(S.RdsLow); chkSync.Checked := S.Synchronous;
    edVf.SetValue(S.Vf); edDCR.SetValue(S.DCR); edTTr.SetValue(S.TTrans);
    edNRat.SetValue(S.NRatio); edDMax.SetValue(S.DMax);
    edCout.SetValue(S.Cout); edESR.SetValue(S.ESR); edESL.SetValue(S.ESL);
    edDVt.SetValue(S.DeltaVTarget);
    cbCType.ItemIndex := Ord(CI.CType); edVRamp.SetValue(CI.VRamp); edVRef.SetValue(CI.VRef);
    cbCtl.ItemIndex := Ord(CI.Control); edRi.SetValue(CI.Ri); cbSlope.ItemIndex := 0;
    edQp.SetValue(CI.QpTarget); edVSl.SetValue(CI.VSlope);
    edR1.SetValue(CI.R1); edFc.SetValue(CI.Fc); edPM.SetValue(CI.PMTarget);
    chkRound.Checked := CI.RoundE; cbCSer.ItemIndex := Ord(CI.ESeriesC);
    cbSnM.ItemIndex := Ord(Sn.Method); edF0.SetValue(Sn.F0); edF1.SetValue(Sn.F1);
    edCAdd.SetValue(Sn.CAdd); edLp.SetValue(Sn.Lp); edCp.SetValue(Sn.Cp);
    edRPar.SetValue(Sn.RPar); edSnV.SetValue(Sn.V); edSnF.SetValue(Sn.Fsw);
    edKR.SetValue(Sn.KR); edKC.SetValue(Sn.KC);
    edP.SetValue(T.P); edTA.SetValue(T.TA); edTJM.SetValue(T.TJMax);
    edRJC.SetValue(T.RJC); edRCS.SetValue(T.RCS); edRSA.SetValue(T.RSA);
    for i := 0 to 3 do
    begin
      edFR[i].SetValue(T.JC[i].R);
      edFT[i].SetValue(T.JC[i].Tau);
    end;
    edTauSA.SetValue(T.TauSA); edPPk.SetValue(T.PPk); edTp.SetValue(T.Tp); edTPer.SetValue(T.TPer);
  finally
    FUpdating := False;
  end;
  UpdateVisibility;
  Recalculate;
end;

{ ============================================================== eksport }

procedure TMod3Frame.BuildSpice(N: TSpiceNetlist);
var
  b: Integer;
  Nd, Nm: string;
  NB: Double;
begin
  N.Comment(ModuleTitle);
  N.Comment('Del 1: PDN-impedans. I1 injicerer 1 A AC i knuden pdn, så V(pdn) = Z(f).');
  N.Comment('Kondensatorbanker som én ækvivalent gren pr. bank (ESR/N, (ESL+L_mount)/N, N*C).');
  if FPDN.OK then
  begin
    N.Line('I1 0 pdn DC 0 AC 1');
    N.Resistor('RVRM', 'pdn', 'vrm1', Max(FPDNIn.VRMR, 1e-9), 'VRM udgangsmodstand');
    N.Inductor('LVRM', 'vrm1', '0', Max(FPDNIn.VRML, 1e-15), 'VRM udgangsinduktans');
    for b := 0 to PDNMaxBanks - 1 do
      with FPDNIn.Banks[b] do
        if Enabled then
        begin
          NB := Count;
          Nd := Format('b%d', [b + 1]);
          Nm := Format('m%d', [b + 1]);
          N.Comment(Format('%s: %d x %sF', [Name, Count, FormatSpice(C)]));
          N.Resistor(Format('RB%d', [b + 1]), 'pdn', Nd, Max(ESR / NB, 1e-9));
          N.Inductor(Format('LB%d', [b + 1]), Nd, Nm, Max((ESL + LMount) / NB, 1e-15));
          N.Capacitor(Format('CB%d', [b + 1]), Nm, '0', C * NB);
        end;
    if FPDNIn.PlaneOn then
    begin
      N.Comment('Plan-par som lumped kapacitans med dielektrisk tab ved 100 MHz ' +
        '(kavitetsresonanser kan ikke udtrykkes som et simpelt netværk)');
      N.Capacitor('CPLANE', 'pdn', '0', FPDN.PlaneC);
      if FPDNIn.PlaneTanD > 0 then
        N.Resistor('RPLANE', 'pdn', '0', 1 / (2 * Pi * 100e6 * FPDN.PlaneC * FPDNIn.PlaneTanD));
    end;
  end
  else
    N.Comment('PDN: ugyldige indtastninger – udeladt');
  N.Blank;
  N.Comment('Del 2: kompensator Zf/Zin med ideel fejlforstærker (E1, forstærkning 1e6).');
  N.Comment('V(ea)/V(vo) = -Gc(s). Effekttrin: ' + SMPSTopologyNames[FSMPSIn.Topology] +
    ', ' + CompTypeNames[FCompIn.CType] + ', ' + CtlModeNames[FCompIn.Control]);
  if FComp.OK then
  begin
    N.Line('VC vo 0 DC 0 AC 1');
    N.Resistor('R1', 'vo', 'fb', FComp.R1, 'top i spændingsdeler');
    N.Resistor('RBIAS', 'fb', '0', FComp.RBias, 'bund i deler (påvirker ikke AC med ideel op-amp)');
    if FCompIn.CType = ctTypeIII then
    begin
      N.Resistor('R3', 'vo', 'n3', FComp.R3);
      N.Capacitor('C3', 'n3', 'fb', FComp.C3);
    end;
    N.Resistor('R2', 'fb', 'n2', FComp.R2);
    N.Capacitor('C1', 'n2', 'ea', FComp.C1);
    N.Capacitor('C2', 'fb', 'ea', FComp.C2);
    N.Line('E1 ea 0 0 fb 1e6');
  end
  else
    N.Comment('Kompensator: ikke gyldig – udeladt');
  N.ACAnalysis(50, Min(Max(FPDNIn.FMin, 1), 10), Max(FPDNIn.FMax, 1e6));
  N.AnalysisLine('* Z(f) = vm(pdn);  Gc(f) = vm(ea)');
end;

procedure TMod3Frame.BuildBOM(var L: TBOMList);
const
  Grp = 'Modul 3';
var
  SerR: string;
begin
  SerR := ESeriesNames[FGlobalSeries];
  if FSMPS.OK then
  begin
    BOMAdd(L, 'L301', 'Spole', FormatEng(FSMPS.L, 'H', 4), FSMPS.L, '', '',
      Format('Effekttrin-spole (%s), I_pk %s, I_rms %s', [SMPSTopologyNames[FSMPSIn.Topology],
      FormatEng(Max(FSMPS.OP[0].IPk, FSMPS.OP[2].IPk), 'A', 3),
      FormatEng(Max(FSMPS.OP[0].ILRms, FSMPS.OP[2].ILRms), 'A', 3)]), Grp);
    BOMAdd(L, 'C304', 'Kondensator', FormatEng(FSMPSIn.Cout, 'F', 4), FSMPSIn.Cout, '', '',
      Format('Udgangskondensator, ESR <= %s, I_rms %s', [FormatEng(FSMPSIn.ESR, 'Ω', 3),
      FormatEng(Max(FSMPS.OP[0].ICoutRms, FSMPS.OP[2].ICoutRms), 'A', 3)]), Grp);
  end;
  if FComp.OK then
  begin
    BOMAdd(L, 'R301', 'Modstand', FormatEng(FComp.R1, 'Ω', 4), FComp.R1, SerR, '', 'R1: deler top / kompensator', Grp);
    BOMAdd(L, 'R304', 'Modstand', FormatEng(FComp.RBias, 'Ω', 4), FComp.RBias, SerR, '', 'R_bias: deler bund', Grp);
    BOMAdd(L, 'R302', 'Modstand', FormatEng(FComp.R2, 'Ω', 4), FComp.R2, SerR, '', 'R2: kompensator', Grp);
    BOMAdd(L, 'C301', 'Kondensator', FormatEng(FComp.C1, 'F', 4), FComp.C1,
      ESeriesNames[FCompIn.ESeriesC], '', 'C1: kompensator', Grp);
    BOMAdd(L, 'C302', 'Kondensator', FormatEng(FComp.C2, 'F', 4), FComp.C2,
      ESeriesNames[FCompIn.ESeriesC], '', 'C2: kompensator', Grp);
    if FCompIn.CType = ctTypeIII then
    begin
      BOMAdd(L, 'R303', 'Modstand', FormatEng(FComp.R3, 'Ω', 4), FComp.R3, SerR, '', 'R3: kompensator', Grp);
      BOMAdd(L, 'C303', 'Kondensator', FormatEng(FComp.C3, 'F', 4), FComp.C3,
        ESeriesNames[FCompIn.ESeriesC], '', 'C3: kompensator', Grp);
    end;
  end;
  if FSn.OK then
  begin
    BOMAdd(L, 'R305', 'Modstand', FormatEng(ENearest(FSn.Rs, FGlobalSeries), 'Ω', 4),
      ENearest(FSn.Rs, FGlobalSeries), SerR, '', Format('Snubber R_s, tab %s', [FormatEng(FSn.PRs, 'W', 3)]), Grp);
    BOMAdd(L, 'C305', 'Kondensator', FormatEng(ENearest(FSn.Cs, esE12), 'F', 4),
      ENearest(FSn.Cs, esE12), 'E12', '', Format('Snubber C_s, spænding >= %s', [FormatEng(FSnIn.V * 1.5, 'V', 3)]), Grp);
  end;
end;

procedure TMod3Frame.BuildCHeader(H: TCHeaderWriter);
begin
  H.Section(ModuleTitle);
  if FPDN.OK then
  begin
    H.DefineFloat('EE_PDN_ZTARGET_OHM', FPDN.ZTarget, 'målimpedans');
    H.DefineFloat('EE_PDN_ZMAX_OHM', FPDN.ZMax, 'største |Z| i området');
  end;
  if FSMPS.OK then
  begin
    H.DefineStr('EE_SMPS_TOPOLOGY', SMPSTopologyNames[FSMPSIn.Topology]);
    H.DefineFloat('EE_SMPS_FSW_HZ', FSMPSIn.Fsw);
    H.DefineFloat('EE_SMPS_VOUT_V', FSMPSIn.Vout);
    H.DefineFloat('EE_SMPS_L_H', FSMPS.L);
    H.DefineFloat('EE_SMPS_DUTY_NOM', FSMPS.OP[1].D, 'duty ved Vin nom');
    H.DefineFloat('EE_SMPS_IPK_A', Max(FSMPS.OP[0].IPk, FSMPS.OP[2].IPk), 'til strømbegrænsning');
  end;
  if FComp.OK then
  begin
    H.DefineFloat('EE_SMPS_VREF_V', FCompIn.VRef);
    H.DefineFloat('EE_SMPS_FC_HZ', FComp.Fc, 'opnået krydsningsfrekvens');
    H.DefineFloat('EE_SMPS_PM_DEG', FComp.PM, 'fasemargin');
    if FCompIn.Control = cmPeakCurrent then
    begin
      H.DefineFloat('EE_SMPS_RI_V_PER_A', FCompIn.Ri, 'peak current mode: R_sense*A_cs');
      H.DefineFloat('EE_SMPS_SLOPE_V_PER_S', FComp.Se, 'slope compensation (maalt side)');
      H.DefineFloat('EE_SMPS_VC_FULL_LOAD_V', FComp.VcPk, 'fejlforstaerkerens udgang ved fuld last');
    end;
  end;
  if FTh.OK then
  begin
    H.DefineFloat('EE_THERM_TJ_C', FTh.TJ, 'T_J ved kontinuert last');
    H.DefineFloat('EE_THERM_PMAX_W', FTh.PMax);
  end;
end;

procedure TMod3Frame.SetGlobalWorstCase(const S: TWCSettings);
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
