{ ============================================================================
  EE-Suite Pro  -  uUI_Mod6_RF.pas
  Modul 6 GUI: RF, impedanstilpasning og link budget.

  Faneblade:
    1. Impedanstilpasning .. L-, Pi- og T-netværk fra kompleks Z_S til Z_L,
                             Q, båndbredde, E-serie-værdier, frekvensrespons
                             og Smith-diagram
    2. Link budget ......... Friis / log-afstand / to-stråle, EIRP, følsomhed,
                             SNR, fade margin og maks. rækkevidde
    3. Kaskade ............. Friis' støjformel, IIP3/OIP3, SFDR og
                             niveaudiagram for op til 10 trin
  ============================================================================ }
unit uUI_Mod6_RF;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Types, Controls, StdCtrls, ExtCtrls, ComCtrls, Graphics,
  Forms, Grids, Spin, fpjson,
  TAGraph, TASeries, TATypes, TACustomSource, TASources,
  uCore_UnitParser, uCore_ESeries, uCore_Export, uCore_WorstCase, uUI_ModuleBase,
  uEngine_Mod6_Match, uEngine_Mod6_Link;

type
  TM6StateItem = record
    Key: string;
    Ctl: TControl;
  end;

  TMod6Frame = class(TEEModuleFrame)
  private
    FPages: TPageControl;
    FTimer: TTimer;
    FUpdating: Boolean;
    FState: array of TM6StateItem;
    { tilpasning }
    edMF0, edMRs, edMXs, edMRL, edMXL, edMZ0, edMQ, edMQL, edMQC, edMFMin, edMFMax: TEngEdit;
    cbMTopo, cbMResp, cbMSol, cbMSer: TComboBox;
    gridM: TStringGrid;
    chM: TChart;
    sMGT, sMGTE, sMGam, sMGamE, sMF0: TLineSeries;
    pbSmith: TPaintBox;
    srcMX, srcLX: TListChartSource;
    FMIn: TMatchInput;
    FM: TMatchResult;
    { link }
    edLF, edLPtx, edLLtx, edLGtx, edLGrx, edLLrx, edLD, edLN, edLHt, edLHr, edLMisc,
      edLNF, edLBW, edLTa, edLSNR, edLRate, edLFade: TEngEdit;
    cbLModel: TComboBox;
    chkLCasc: TCheckBox;
    gridL: TStringGrid;
    chL: TChart;
    sLPrx, sLSens, sLFade, sLNow, sLMax: TLineSeries;
    FLIn: TLinkInput;
    FL: TLinkResult;
    { kaskade }
    edCBW, edCSNR, edCPin, edCTa: TEngEdit;
    gridStages, gridCRes, gridCSum: TStringGrid;
    chC: TChart;
    sCSig, sCNoise, sCIM3: TLineSeries;
    FCIn: TCascadeInput;
    FC: TCascadeResult;

    procedure Reg(const Key: string; C: TControl);
    function MakeLeft(Tab: TTabSheet): TPanel;
    function RightPanel(Tab: TTabSheet): TPanel;
    procedure AddSplitTop(AParent: TWinControl; Above: TControl);
    function MakeResGrid(AParent: TWinControl; AHeight: Integer): TStringGrid;
    procedure BuildMatchTab(Tab: TTabSheet);
    procedure BuildLinkTab(Tab: TTabSheet);
    procedure BuildCascadeTab(Tab: TTabSheet);
    procedure FillStageGrid(const C: TCascadeInput);
    function ReadStages(out Msg: string): Boolean;
    procedure UpdateVisibility;
    procedure InputChanged(Sender: TObject);
    procedure StageEdited(Sender: TObject);
    procedure StageToggled(Sender: TObject; ACol, ARow: Integer; AState: TCheckBoxState);
    procedure TimerFired(Sender: TObject);
    procedure ResetClick(Sender: TObject);
    procedure SmithPaint(Sender: TObject);
    procedure Recalculate;
    procedure CalcMatch;
    procedure CalcLink;
    procedure CalcCascade;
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
  end;

implementation

const
  { kolonner i trin-tabellen }
  scOn = 0;
  scName = 1;
  scG = 2;
  scNF = 3;
  scOIP3 = 4;
  clSig = TColor($00C06000);
  clNoise = TColor($00808080);
  clIM3 = TColor($002020D0);
  clPath = TColor($00009000);

{ ----------------------------------------------------------------- hjælp }

function Num(const V: Double; Digits: Integer = 4): string;
begin
  if IsNan(V) then Exit('—');
  if IsInfinite(V) then
  begin
    if V > 0 then Exit('∞') else Exit('-∞');
  end;
  Result := FloatToStrDot(V, Digits);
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

function DB(const V: Double; const U: string = 'dB'): string;
begin
  if IsNan(V) then Exit('—');
  if IsInfinite(V) then
  begin
    if V > 0 then Exit('∞ (ideel)') else Exit('-∞');
  end;
  Result := FormatFloat('0.00', V) + ' ' + U;
end;

function CplxStr(Re, Im: Double): string;
begin
  if Im >= 0 then Result := Format('%s + j%s Ω', [Num(Re, 4), Num(Im, 4)])
  else Result := Format('%s - j%s Ω', [Num(Re, 4), Num(-Im, 4)]);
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

{ Akse-mærker 1-2-5 (eller finere ved under 1,5 dekade) mellem A og B }
procedure FillLogMarks(Src: TListChartSource; A, B: Double);
const
  Coarse: array[0..2] of Double = (1, 2, 5);
  Fine: array[0..6] of Double = (1, 1.5, 2, 3, 4, 5, 7);
var
  k, k0, k1, m: Integer;
  v: Double;
begin
  Src.Clear;
  if not ((A > 0) and (B > A)) then Exit;
  k0 := Floor(Log10(A));
  k1 := Ceil(Log10(B));
  for k := k0 to k1 do
    if Log10(B / A) < 1.5 then
    begin
      for m := 0 to High(Fine) do
      begin
        v := Fine[m] * Power(10, k);
        if (v >= A * 0.999) and (v <= B * 1.001) then Src.Add(v, 0);
      end;
    end
    else
      for m := 0 to High(Coarse) do
      begin
        v := Coarse[m] * Power(10, k);
        if (v >= A * 0.999) and (v <= B * 1.001) then Src.Add(v, 0);
      end;
end;

function ElemValueStr(const E: TMatchElem; UseE: Boolean): string;
var
  V: Double;
begin
  if UseE then V := E.EValue else V := E.Value;
  case E.Kind of
    ekL: Result := FormatEng(V, 'H', 4);
    ekC: Result := FormatEng(V, 'F', 4);
  else
    Result := '—';
  end;
end;

{ =========================================================== TMod6Frame == }

constructor TMod6Frame.Create(AOwner: TComponent);
var
  T: array[0..2] of TTabSheet;
  i: Integer;
const
  Captions: array[0..2] of string = ('Impedanstilpasning', 'Link budget', 'Kaskade (NF / IP3)');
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
  BuildMatchTab(T[0]);
  BuildLinkTab(T[1]);
  BuildCascadeTab(T[2]);
  MakePlain([edMQ, edMQL, edMQC, edLPtx, edLLtx, edLGtx, edLGrx, edLLrx, edLD, edLN, edLHt,
    edLHr, edLMisc, edLNF, edLTa, edLSNR, edLFade, edCSNR, edCPin, edCTa]);
  FPages.ActivePageIndex := 0;
  FUpdating := False;
  UpdateVisibility;
  FTimer.Enabled := True;
end;

function TMod6Frame.ModuleID: string;
begin
  Result := 'mod6_rf';
end;

function TMod6Frame.ModuleTitle: string;
begin
  Result := 'Modul 6: RF, impedanstilpasning & link budget';
end;

function TMod6Frame.SupportsSpice: Boolean;
begin
  Result := True;
end;

function TMod6Frame.SupportsBOM: Boolean;
begin
  Result := True;
end;

function TMod6Frame.SupportsCHeader: Boolean;
begin
  Result := True;
end;

procedure TMod6Frame.Reg(const Key: string; C: TControl);
begin
  SetLength(FState, Length(FState) + 1);
  FState[High(FState)].Key := Key;
  FState[High(FState)].Ctl := C;
end;

function TMod6Frame.MakeLeft(Tab: TTabSheet): TPanel;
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

function TMod6Frame.RightPanel(Tab: TTabSheet): TPanel;
begin
  Result := TPanel.Create(Self);
  Result.Parent := Tab;
  Result.Align := alClient;
  Result.BevelOuter := bvNone;
  Result.Caption := '';
end;

procedure TMod6Frame.AddSplitTop(AParent: TWinControl; Above: TControl);
var
  Spl: TSplitter;
begin
  Spl := TSplitter.Create(Self);
  Spl.Parent := AParent;
  Spl.Align := alTop;
  Spl.Top := Above.Top + Above.Height + 1;
  Spl.Height := Px(5);
end;

function TMod6Frame.MakeResGrid(AParent: TWinControl; AHeight: Integer): TStringGrid;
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
  Result.ColWidths[0] := Px(260);
  Result.ColWidths[1] := Px(480);
  Result.Cells[0, 0] := 'Størrelse';
  Result.Cells[1, 0] := 'Værdi';
end;

{ ------------------------------------------------------------ tilpasning }

procedure TMod6Frame.BuildMatchTab(Tab: TTabSheet);
var
  SB, Right, Bottom: TPanel;
  G: TGroupBox;
  D: TMatchInput;
  t: TMatchTopology;
  Items: TStringArray;
  Spl: TSplitter;
begin
  D := DefaultMatch;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Kilde og last ved f0');
  edMF0 := MakeEngEdit(G, 'Frekvens f0', 'Hz', D.F0, @InputChanged);
  edMRs := MakeEngEdit(G, 'Kilde R_S', 'Ω', D.Rs, @InputChanged);
  edMXs := MakeEngEdit(G, 'Kilde X_S', 'Ω', D.Xs, @InputChanged);
  edMRL := MakeEngEdit(G, 'Last R_L', 'Ω', D.RL, @InputChanged);
  edMXL := MakeEngEdit(G, 'Last X_L', 'Ω', D.XL, @InputChanged);
  edMZ0 := MakeEngEdit(G, 'Smith-normering Z0', 'Ω', D.Z0, @InputChanged);
  MakeInfoLabel(G, 'Netværket giver konjugeret tilpasning: kilden ser Z_S*. ' +
    'X > 0 er induktiv, X < 0 kapacitiv. Uden for f0 regnes X som en fast L eller C.');
  Reg('m_f0', edMF0); Reg('m_rs', edMRs); Reg('m_xs', edMXs); Reg('m_rl', edMRL);
  Reg('m_xl', edMXL); Reg('m_z0', edMZ0);

  G := MakeGroup(SB, 'Netværk');
  SetLength(Items, Ord(High(TMatchTopology)) + 1);
  for t := Low(TMatchTopology) to High(TMatchTopology) do Items[Ord(t)] := MatchTopologyNames[t];
  cbMTopo := MakeCombo(G, 'Topologi', Items, Ord(D.Topology), @InputChanged);
  cbMResp := MakeCombo(G, 'Karakteristik', [MatchResponseNames[mrLowpass],
    MatchResponseNames[mrHighpass]], Ord(D.Response), @InputChanged);
  cbMSol := MakeCombo(G, 'L-løsning', ['Automatisk', 'Løsning 1', 'Løsning 2', 'Løsning 3',
    'Løsning 4'], D.LChoice, @InputChanged);
  edMQ := MakeEngEdit(G, 'Belastet Q (Pi/T)', '', D.Q, @InputChanged);
  MakeInfoLabel(G, 'L-netværkets Q er bestemt af impedansforholdet. Pi og T giver frit ' +
    'valg af Q over Q_min: højere Q = smallere båndbredde.');
  Reg('m_topo', cbMTopo); Reg('m_resp', cbMResp); Reg('m_sol', cbMSol); Reg('m_q', edMQ);

  G := MakeGroup(SB, 'Komponenter og sweep');
  cbMSer := MakeCombo(G, 'E-serie for L og C', ESeriesItems(True), Ord(D.Series), @InputChanged);
  edMQL := MakeEngEdit(G, 'Spole-Q (0 = ideel)', '', D.QInd, @InputChanged);
  edMQC := MakeEngEdit(G, 'Kondensator-Q (0 = ideel)', '', D.QCap, @InputChanged);
  edMFMin := MakeEngEdit(G, 'f min (0 = f0/4)', 'Hz', D.FMin, @InputChanged);
  edMFMax := MakeEngEdit(G, 'f max (0 = 4·f0)', 'Hz', D.FMax, @InputChanged);
  MakeInfoLabel(G, 'Komponent-Q regnes konstant over frekvens (R = ωL/Q_L og 1/(ωC·Q_C)).');
  Reg('m_ser', cbMSer); Reg('m_ql', edMQL); Reg('m_qc', edMQC); Reg('m_fmin', edMFMin);
  Reg('m_fmax', edMFMax);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridM := MakeResGrid(Right, Px(330));
  AddSplitTop(Right, gridM);
  Bottom := TPanel.Create(Self);
  Bottom.Parent := Right;
  Bottom.Align := alClient;
  Bottom.BevelOuter := bvNone;
  Bottom.Caption := '';
  pbSmith := TPaintBox.Create(Self);
  pbSmith.Parent := Bottom;
  pbSmith.Align := alRight;
  pbSmith.Width := Px(430);
  pbSmith.OnPaint := @SmithPaint;
  Spl := TSplitter.Create(Self);
  Spl.Parent := Bottom;
  Spl.Align := alRight;
  Spl.Width := Px(5);
  Spl.Left := pbSmith.Left - Px(6);
  chM := MakeChart(Self, Bottom, 'Transducer-forstærkning og refleksion', 'Frekvens', 'dB', True);
  sMGT := AddLine(chM, 'G_T ideelle værdier', clIdeal, 2);
  sMGTE := AddLine(chM, 'G_T E-serie', clReal, 2);
  sMGam := AddLine(chM, '|Γ| ideelle værdier', clIdeal, 1, psDash);
  sMGamE := AddLine(chM, '|Γ| E-serie', clReal, 1, psDash);
  sMF0 := AddPoints(chM, 'f0', clBlack, psDiamond);
  srcMX := TListChartSource.Create(Self);
  chM.BottomAxis.Marks.Source := srcMX;
  chM.BottomAxis.Intervals.Options := [];
end;

{ ------------------------------------------------------------------ link }

procedure TMod6Frame.BuildLinkTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TLinkInput;
  m: TPropModel;
  Items: TStringArray;
begin
  D := DefaultLink;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Sender');
  edLF := MakeEngEdit(G, 'Frekvens', 'Hz', D.F, @InputChanged);
  edLPtx := MakeEngEdit(G, 'Sendeeffekt P_tx', 'dBm', D.PtxDBm, @InputChanged);
  edLLtx := MakeEngEdit(G, 'Kabel-/connectortab tx', 'dB', D.LtxDB, @InputChanged);
  edLGtx := MakeEngEdit(G, 'Antenneforstærkning tx', 'dBi', D.GtxDBi, @InputChanged);
  Reg('l_f', edLF); Reg('l_ptx', edLPtx); Reg('l_ltx', edLLtx); Reg('l_gtx', edLGtx);

  G := MakeGroup(SB, 'Udbredelse');
  SetLength(Items, Ord(High(TPropModel)) + 1);
  for m := Low(TPropModel) to High(TPropModel) do Items[Ord(m)] := PropModelNames[m];
  cbLModel := MakeCombo(G, 'Model', Items, Ord(D.Model), @InputChanged);
  edLD := MakeEngEdit(G, 'Afstand', 'm', D.DistM, @InputChanged);
  edLN := MakeEngEdit(G, 'Eksponent n', '', D.PLExp, @InputChanged);
  edLHt := MakeEngEdit(G, 'Antennehøjde tx', 'm', D.HtxM, @InputChanged);
  edLHr := MakeEngEdit(G, 'Antennehøjde rx', 'm', D.HrxM, @InputChanged);
  edLMisc := MakeEngEdit(G, 'Øvrige tab', 'dB', D.LMiscDB, @InputChanged);
  MakeInfoLabel(G, 'Afstand i meter (skriv 2000 eller 2k for 2 km). Log-afstand: n = 2 fri ' +
    'sigtelinje, 2,7-3,5 by, 4-6 indendørs med vægge. Øvrige tab: polarisering, regn, ' +
    'krop, vegetation m.m.');
  Reg('l_model', cbLModel); Reg('l_d', edLD); Reg('l_n', edLN); Reg('l_ht', edLHt);
  Reg('l_hr', edLHr); Reg('l_misc', edLMisc);

  G := MakeGroup(SB, 'Modtager');
  edLGrx := MakeEngEdit(G, 'Antenneforstærkning rx', 'dBi', D.GrxDBi, @InputChanged);
  edLLrx := MakeEngEdit(G, 'Kabel-/connectortab rx', 'dB', D.LrxDB, @InputChanged);
  chkLCasc := MakeCheck(G, 'Brug NF fra fanen Kaskade', False, @InputChanged);
  edLNF := MakeEngEdit(G, 'Støjtal NF', 'dB', D.NFdB, @InputChanged);
  edLBW := MakeEngEdit(G, 'Støjbåndbredde B', 'Hz', D.BW, @InputChanged);
  edLTa := MakeEngEdit(G, 'Antennetemperatur', 'K', D.TAntK, @InputChanged);
  edLSNR := MakeEngEdit(G, 'Krævet SNR', 'dB', D.SNRReqDB, @InputChanged);
  edLRate := MakeEngEdit(G, 'Datarate (0 = ingen)', 'bit/s', D.RateBps, @InputChanged);
  edLFade := MakeEngEdit(G, 'Krævet fade margin', 'dB', D.FadeReqDB, @InputChanged);
  MakeInfoLabel(G, 'Med T_ant = 290 K er støjgulvet -174 dBm/Hz + 10·log B + NF.');
  Reg('l_grx', edLGrx); Reg('l_lrx', edLLrx); Reg('l_casc', chkLCasc); Reg('l_nf', edLNF);
  Reg('l_bw', edLBW); Reg('l_ta', edLTa); Reg('l_snr', edLSNR); Reg('l_rate', edLRate);
  Reg('l_fade', edLFade);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridL := MakeResGrid(Right, Px(470));
  AddSplitTop(Right, gridL);
  chL := MakeChart(Self, Right, 'Modtaget effekt som funktion af afstanden', 'Afstand',
    'P_rx [dBm]', True);
  SetLogXLabels(chL, 'm', False);
  srcLX := TListChartSource.Create(Self);
  chL.BottomAxis.Marks.Source := srcLX;
  chL.BottomAxis.Intervals.Options := [];
  sLPrx := AddLine(chL, 'P_rx', clIdeal, 2);
  sLSens := AddLine(chL, 'Følsomhed', clReal, 1, psDash);
  sLFade := AddLine(chL, 'Følsomhed + krævet fade margin', clEnvelope, 1, psDash);
  sLNow := AddPoints(chL, 'Aktuel afstand', clBlack, psDiamond);
  sLMax := AddPoints(chL, 'Maks. rækkevidde', clReal, psCircle);
end;

{ --------------------------------------------------------------- kaskade }

procedure TMod6Frame.BuildCascadeTab(Tab: TTabSheet);
var
  SB, Right, TopP: TPanel;
  G: TGroupBox;
  D: TCascadeInput;
  C: TGridColumn;
  i: Integer;
  Spl: TSplitter;
const
  Heads: array[0..4] of string = ('Aktiv', 'Trin', 'G [dB]', 'NF [dB]', 'OIP3 [dBm]');
  Widths: array[0..4] of Integer = (50, 170, 80, 80, 100);
  RHeads: array[0..9] of string = ('Efter trin', 'G kum. [dB]', 'NF kum. [dB]',
    'IIP3 kum. [dBm]', 'OIP3 kum. [dBm]', 'NF-bidrag', 'IP3-bidrag', 'P_ud [dBm]',
    'Støj ud [dBm]', 'IM3 ud [dBm]');
  RWidths: array[0..9] of Integer = (150, 85, 90, 105, 110, 80, 80, 85, 95, 95);
begin
  D := DefaultCascade;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Kæde');
  edCBW := MakeEngEdit(G, 'Støjbåndbredde B', 'Hz', D.BW, @InputChanged);
  edCSNR := MakeEngEdit(G, 'Krævet SNR', 'dB', D.SNRReqDB, @InputChanged);
  edCTa := MakeEngEdit(G, 'Kildens støjtemperatur', 'K', D.TAntK, @InputChanged);
  edCPin := MakeEngEdit(G, 'To-tone, pr. tone', 'dBm', D.PinDBm, @InputChanged);
  MakeInfoLabel(G, 'Trinene indtastes i tabellen til højre (G og NF i dB). Passive trin: ' +
    'G = -tab og NF = tab. Tom OIP3 = ideelt lineært trin.');
  Reg('c_bw', edCBW); Reg('c_snr', edCSNR); Reg('c_ta', edCTa); Reg('c_pin', edCPin);
  MakeInfoLabel(SB, 'NF-bidrag: andel af (F_tot - 1) fra hvert trin. IP3-bidrag: andel af ' +
    '1/IIP3_tot. Det trin, der dominerer, er det, der bedst kan betale sig at forbedre.');
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  TopP := TPanel.Create(Self);
  TopP.Parent := Right;
  TopP.Align := alTop;
  TopP.BevelOuter := bvNone;
  TopP.Caption := '';
  TopP.Height := Px(22) * (CascadeMaxStages + 1) + Px(8);
  gridStages := TStringGrid.Create(Self);
  gridStages.Parent := TopP;
  gridStages.Align := alLeft;
  gridStages.Width := Px(510);
  gridStages.FixedCols := 0;
  gridStages.FixedRows := 1;
  gridStages.DefaultRowHeight := Px(22);
  gridStages.Options := gridStages.Options + [goEditing, goColSizing, goTabs] - [goRangeSelect];
  for i := 0 to 4 do
  begin
    C := gridStages.Columns.Add;
    C.Title.Caption := Heads[i];
    C.Width := Px(Widths[i]);
    if i = scOn then
    begin
      C.ButtonStyle := cbsCheckboxColumn;
      C.ValueChecked := '1';
      C.ValueUnchecked := '0';
    end;
  end;
  gridStages.RowCount := CascadeMaxStages + 1;
  FillStageGrid(D);
  gridStages.OnEditingDone := @StageEdited;
  gridStages.OnCheckboxToggled := @StageToggled;
  Spl := TSplitter.Create(Self);
  Spl.Parent := TopP;
  Spl.Align := alLeft;
  Spl.Left := gridStages.Width + 1;
  Spl.Width := Px(5);
  gridCSum := MakeResGrid(TopP, 100);
  gridCSum.Align := alClient;
  gridCSum.ColWidths[0] := Px(230);
  gridCSum.ColWidths[1] := Px(330);
  AddSplitTop(Right, TopP);

  gridCRes := TStringGrid.Create(Self);
  gridCRes.Parent := Right;
  gridCRes.Align := alTop;
  gridCRes.Top := TopP.Top + TopP.Height + Px(10);
  gridCRes.Height := Px(22) * 7 + Px(24);
  gridCRes.FixedCols := 0;
  gridCRes.FixedRows := 1;
  gridCRes.RowCount := 1;
  gridCRes.ColCount := 10;
  gridCRes.DefaultRowHeight := Px(22);
  gridCRes.Options := gridCRes.Options + [goColSizing, goRowSelect, goThumbTracking] -
    [goRangeSelect];
  for i := 0 to 9 do
  begin
    gridCRes.Cells[i, 0] := RHeads[i];
    gridCRes.ColWidths[i] := Px(RWidths[i]);
  end;
  AddSplitTop(Right, gridCRes);
  chC := MakeChart(Self, Right, 'Niveaudiagram (to-tone-test)', 'Trin (0 = indgang)',
    'Niveau [dBm]', False);
  chC.BottomAxis.Intervals.Options := chC.BottomAxis.Intervals.Options + [aipInteger];
  sCSig := AddLine(chC, 'Signal pr. tone', clSig, 2);
  sCNoise := AddLine(chC, 'Støj i B', clNoise, 2);
  sCIM3 := AddLine(chC, 'IM3-produkt', clIM3, 2);
  sCSig.ShowPoints := True;
  sCNoise.ShowPoints := True;
  sCIM3.ShowPoints := True;
end;

procedure TMod6Frame.FillStageGrid(const C: TCascadeInput);
var
  r: Integer;
begin
  for r := 1 to CascadeMaxStages do
  begin
    if r - 1 <= High(C.Stages) then
    begin
      if C.Stages[r - 1].Enabled then gridStages.Cells[scOn, r] := '1'
      else gridStages.Cells[scOn, r] := '0';
      gridStages.Cells[scName, r] := C.Stages[r - 1].Name;
      gridStages.Cells[scG, r] := FloatToStrDot(C.Stages[r - 1].GdB, 6);
      gridStages.Cells[scNF, r] := FloatToStrDot(C.Stages[r - 1].NFdB, 6);
      if C.Stages[r - 1].HasIP3 then
        gridStages.Cells[scOIP3, r] := FloatToStrDot(C.Stages[r - 1].OIP3dBm, 6)
      else
        gridStages.Cells[scOIP3, r] := '';
    end
    else
    begin
      gridStages.Cells[scOn, r] := '0';
      gridStages.Cells[scName, r] := 'Trin ' + IntToStr(r);
      gridStages.Cells[scG, r] := '0';
      gridStages.Cells[scNF, r] := '0';
      gridStages.Cells[scOIP3, r] := '';
    end;
  end;
end;

function TMod6Frame.ReadStages(out Msg: string): Boolean;
var
  r: Integer;
  S: TStage;
  T: string;

  function Cell(Col: Integer; const What: string; out V: Double): Boolean;
  begin
    Result := ParseEng(Trim(gridStages.Cells[Col, r]), V);
    if not Result then
      Msg := Format('Række %d: ugyldig %s "%s".', [r, What, gridStages.Cells[Col, r]]);
  end;

begin
  Result := False;
  Msg := '';
  SetLength(FCIn.Stages, 0);
  for r := 1 to CascadeMaxStages do
  begin
    S := Default(TStage);
    S.Enabled := gridStages.Cells[scOn, r] = '1';
    S.Name := Trim(gridStages.Cells[scName, r]);
    if S.Name = '' then S.Name := 'Trin ' + IntToStr(r);
    if S.Enabled then
    begin
      if not Cell(scG, 'forstærkning', S.GdB) then Exit;
      if not Cell(scNF, 'støjtal', S.NFdB) then Exit;
      T := Trim(gridStages.Cells[scOIP3, r]);
      S.HasIP3 := T <> '';
      if S.HasIP3 and not Cell(scOIP3, 'OIP3', S.OIP3dBm) then Exit;
    end;
    SetLength(FCIn.Stages, Length(FCIn.Stages) + 1);
    FCIn.Stages[High(FCIn.Stages)] := S;
  end;
  Result := True;
end;

procedure TMod6Frame.StageEdited(Sender: TObject);
begin
  InputChanged(Sender);
end;

procedure TMod6Frame.StageToggled(Sender: TObject; ACol, ARow: Integer; AState: TCheckBoxState);
begin
  InputChanged(Sender);
end;

{ ---------------------------------------------------------- styring }

procedure TMod6Frame.UpdateVisibility;
var
  Topo: TMatchTopology;
  M: TPropModel;
begin
  Topo := TMatchTopology(Max(0, cbMTopo.ItemIndex));
  edMQ.Parent.Visible := Topo <> mtL;
  cbMSol.Parent.Visible := Topo = mtL;
  M := TPropModel(Max(0, cbLModel.ItemIndex));
  edLN.Parent.Visible := M = pmLogDistance;
  edLHt.Parent.Visible := M = pmTwoRay;
  edLHr.Parent.Visible := M = pmTwoRay;
  edLNF.Enabled := not chkLCasc.Checked;
  RestackGroups(Self);
end;

procedure TMod6Frame.InputChanged(Sender: TObject);
begin
  if FUpdating then Exit;
  if (Sender = cbMTopo) or (Sender = cbLModel) or (Sender = chkLCasc) then
    UpdateVisibility;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TMod6Frame.TimerFired(Sender: TObject);
begin
  FTimer.Enabled := False;
  Recalculate;
end;

procedure TMod6Frame.ResetClick(Sender: TObject);
begin
  ResetToDefaults;
end;

procedure TMod6Frame.Recalculate;
begin
  CalcMatch;
  CalcCascade;
  CalcLink;
end;

{ ============================================================ beregning }

procedure TMod6Frame.CalcMatch;
var
  I: TMatchInput;
  R: TMatchResult;
  k, n: Integer;
  S, Pos: string;
  WV: TWCVarArray;
  WG, WR: TWCResult;
  Y: array of Double;
begin
  GridClear(gridM);
  sMGT.Clear; sMGTE.Clear; sMGam.Clear; sMGamE.Clear; sMF0.Clear;
  I := DefaultMatch;
  I.F0 := edMF0.Value;
  I.Rs := edMRs.Value;
  I.Xs := edMXs.Value;
  I.RL := edMRL.Value;
  I.XL := edMXL.Value;
  I.Z0 := edMZ0.Value;
  I.Topology := TMatchTopology(Max(0, cbMTopo.ItemIndex));
  I.Response := TMatchResponse(Max(0, cbMResp.ItemIndex));
  I.LChoice := Max(0, cbMSol.ItemIndex);
  I.Q := edMQ.Value;
  I.QInd := edMQL.Value;
  I.QCap := edMQC.Value;
  I.Series := TESeries(Max(0, cbMSer.ItemIndex));
  I.FMin := edMFMin.Value;
  I.FMax := edMFMax.Value;
  FMIn := I;
  R := AnalyzeMatch(I);
  FM := R;
  pbSmith.Invalidate;
  if not R.OK then
  begin
    GridRow(gridM, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridM, ['Opgave', Format('%s  →  %s  ved %s', [CplxStr(I.Rs, I.Xs),
    CplxStr(I.RL, I.XL), Eng(I.F0, 'Hz')])]);
  n := 0;
  for k := 0 to High(R.Elems) do
  begin
    if k = 0 then Pos := ' (ved kilden)'
    else if k = High(R.Elems) then Pos := ' (ved lasten)'
    else Pos := '';
    if R.Elems[k].Kind = ekNone then
      S := 'ikke nødvendig'
    else
    begin
      Inc(n);
      S := Format('%s  →  %s: %s  (%s %%)', [ElemValueStr(R.Elems[k], False),
        ESeriesNames[I.Series], ElemValueStr(R.Elems[k], True),
        FormatFloat('+0.0;-0.0', DeviationPct(R.Elems[k].EValue, R.Elems[k].Value))]);
      if R.Elems[k].Pos = epSeries then
        S := S + Format('   X = %s', [Eng(R.Elems[k].React, 'Ω')])
      else
        S := S + Format('   B = %s', [Eng(R.Elems[k].React, 'S')]);
    end;
    GridRow(gridM, [Format('%d. %s%s', [k + 1, ElemKindText(R.Elems[k]), Pos]), S]);
  end;
  if I.Topology = mtL then
  begin
    S := '';
    for k := 0 to High(R.LSol) do
    begin
      if S <> '' then S := S + ';  ';
      S := S + Format('%d: %s + %s (Q %s)', [k + 1, ElemKindText(R.LSol[k].Elems[0]),
        ElemKindText(R.LSol[k].Elems[1]), Num(R.LSol[k].Q, 3)]);
      if k = R.LSelected then S := S + ' ◄';
    end;
    GridRow(gridM, ['Mulige L-løsninger (kilde → last)', S]);
    if (I.LChoice > Length(R.LSol)) then
      GridRow(gridM, ['Bemærk', Format('Løsning %d findes ikke - den automatiske er valgt.',
        [I.LChoice])]);
  end
  else
    GridRow(gridM, ['Virtuel modstand R_v / Q_min', Eng(R.RVirt, 'Ω') + '  /  ' +
      Num(R.QMin, 4)]);
  GridRow(gridM, ['Knude-Q (design)', Num(R.QNode, 4) + Format('   →  B ≈ f0/Q = %s',
    [Eng(I.F0 / Max(R.QNode, 1e-12), 'Hz')])]);
  if IsNan(R.BW3) then
    GridRow(gridM, ['-3 dB båndbredde (ideel)', 'kurven falder ikke 3 dB på begge sider ' +
      'inden for sweepet (bredbåndet eller lav-/højpaskarakter)'])
  else
    GridRow(gridM, ['-3 dB båndbredde (ideel)', Format('%s  (%s - %s),  Q_BW = %s',
      [Eng(R.BW3, 'Hz'), Eng(R.FLo, 'Hz'), Eng(R.FHi, 'Hz'), Num(R.QBW, 4)])]);
  GridRow(gridM, ['Z_in ved f0: ideel / E-serie', CplxStr(R.ZinRe0, R.ZinIm0) + '   /   ' +
    CplxStr(R.ZinRe0E, R.ZinIm0E)]);
  GridRow(gridM, ['Indsætningstab ved f0 (komp.-tab)', DB(-R.GT0) + '  ideel,   ' +
    DB(-R.GT0E) + '  E-serie']);
  GridRow(gridM, ['Returtab ved f0, E-serie', DB(R.RL0E) + Format('   (VSWR %s)',
    [Num(R.VSWR0E, 4)])]);
  { fælles worst-case: E-serie-L og -C med L-/C-tolerance + TK }
  MatchWorstCase(I, R, FGlobalWC, WV, WG, WR);
  if WG.OK then
    GridRow(gridM, ['Worst-case indsætningstab ved f0', DB(-WG.Max) + ' … ' + DB(-WG.Min) +
      '  (mest ' + WCDominantText(WV, WG) + ')']);
  if WR.OK then
    GridRow(gridM, ['Worst-case returtab ved f0 (dårligst)', DB(WR.Min) +
      '  (mest ' + WCDominantText(WV, WR) + ')']);
  if not IsNan(R.FPeakE) then
    GridRow(gridM, ['Bedste tilpasning med E-serie', Format('ved %s (%s %% fra f0)',
      [Eng(R.FPeakE, 'Hz'), FormatFloat('+0.0;-0.0', 100 * (R.FPeakE / I.F0 - 1))])]);
  if n = 0 then GridRow(gridM, ['Bemærk', 'Kilde og last er allerede konjugeret tilpasset.']);

  SetLength(Y, Length(R.F));
  FillLogMarks(srcMX, R.F[0], R.F[High(R.F)]);
  SetSeriesData(sMGT, R.F, R.GT);
  SetSeriesData(sMGTE, R.F, R.GTE);
  for k := 0 to High(R.F) do Y[k] := Max(-R.RLoss[k], -60);
  SetSeriesData(sMGam, R.F, Y);
  for k := 0 to High(R.F) do Y[k] := Max(-R.RLossE[k], -60);
  SetSeriesData(sMGamE, R.F, Y);
  sMF0.AddXY(I.F0, R.GT0);
end;

procedure TMod6Frame.SmithPaint(Sender: TObject);
var
  C: TCanvas;
  W, H, k, j, R0, CX, CY, k0: Integer;
  r, x, t, gx, gy: Double;
  P: array of TPoint;
const
  RVals: array[0..5] of Double = (0, 0.2, 0.5, 1, 2, 5);
  XVals: array[0..4] of Double = (0.2, 0.5, 1, 2, 5);

  function GP(Re, Im: Double): TPoint;
  begin
    Result.X := CX + Round(Re * R0);
    Result.Y := CY - Round(Im * R0);
  end;

  procedure ZPoint(zr, zx: Double; out OutRe, OutIm: Double);
  var
    d: Double;
  begin
    { Γ = (z-1)/(z+1) }
    d := Sqr(zr + 1) + zx * zx;
    OutRe := (zr * zr + zx * zx - 1) / d;
    OutIm := 2 * zx / d;
  end;

  procedure Mark(Re, Im: Double; AColor: TColor; const Txt: string; Cross: Boolean);
  var
    Q: TPoint;
    s: Integer;
  begin
    Q := GP(Re, Im);
    s := Px(5);
    C.Pen.Color := AColor;
    C.Pen.Width := Px(2);
    if Cross then
    begin
      C.Line(Q.X - s, Q.Y - s, Q.X + s + 1, Q.Y + s + 1);
      C.Line(Q.X - s, Q.Y + s, Q.X + s + 1, Q.Y - s - 1);
    end
    else
    begin
      C.Brush.Style := bsSolid;
      C.Brush.Color := AColor;
      C.Ellipse(Q.X - s, Q.Y - s, Q.X + s, Q.Y + s);
    end;
    C.Pen.Width := 1;
    C.Brush.Style := bsClear;
    C.Font.Color := AColor;
    C.TextOut(Q.X + s + Px(2), Q.Y - C.TextHeight('X') div 2, Txt);
  end;

begin
  C := pbSmith.Canvas;
  W := pbSmith.Width;
  H := pbSmith.Height;
  C.Brush.Style := bsSolid;
  C.Brush.Color := clWhite;
  C.FillRect(0, 0, W, H);
  R0 := Min(W, H - Px(40)) div 2 - Px(14);
  if R0 < Px(30) then Exit;
  CX := W div 2;
  CY := Px(24) + R0 + Px(4);
  C.Font.Color := clBlack;
  C.Font.Style := [fsBold];
  C.TextOut(Px(6), Px(4), 'Smith-diagram (Z0 = ' + Eng(FMIn.Z0, 'Ω') + ')');
  C.Font.Style := [];
  { gitter }
  C.Brush.Style := bsClear;
  C.Pen.Color := TColor($00D8D8D8);
  for k := 1 to High(RVals) do
  begin
    r := RVals[k];
    gx := r / (1 + r);
    t := 1 / (1 + r);
    C.Ellipse(CX + Round((gx - t) * R0), CY - Round(t * R0), CX + Round((gx + t) * R0) + 1,
      CY + Round(t * R0) + 1);
  end;
  for k := 0 to High(XVals) do
    for j := -1 to 1 do
    begin
      if j = 0 then Continue;
      x := j * XVals[k];
      SetLength(P, 61);
      for k0 := 0 to 60 do
      begin
        if k0 = 0 then r := 0 else r := Power(10, -2 + 5 * (k0 - 1) / 59);
        ZPoint(r, x, gx, gy);
        P[k0] := GP(gx, gy);
      end;
      C.Polyline(P);
    end;
  C.Line(CX - R0, CY, CX + R0, CY);
  C.Pen.Color := clGray;
  C.Ellipse(CX - R0, CY - R0, CX + R0 + 1, CY + R0 + 1);
  C.Font.Color := clGray;
  for k := 1 to High(RVals) do
  begin
    ZPoint(RVals[k], 0, gx, gy);
    C.TextOut(GP(gx, 0).X + Px(2), CY + Px(1), FloatToStrDot(RVals[k], 2));
  end;
  if not FM.OK then
  begin
    C.Font.Color := clRed;
    C.TextOut(Px(6), H - Px(20), 'Ingen gyldig løsning');
    Exit;
  end;
  { frekvens-locus for Z_in }
  if Length(FM.GamRe) > 1 then
  begin
    SetLength(P, Length(FM.GamRe));
    for k := 0 to High(P) do P[k] := GP(FM.GamRe[k], FM.GamIm[k]);
    C.Pen.Color := clIdeal;
    C.Pen.Width := 1;
    C.Polyline(P);
    for k := 0 to High(P) do P[k] := GP(FM.GamReE[k], FM.GamImE[k]);
    C.Pen.Color := clReal;
    C.Polyline(P);
  end;
  { transformationsvej ved f0 }
  if Length(FM.PathRe) > 1 then
  begin
    SetLength(P, Length(FM.PathRe));
    for k := 0 to High(P) do P[k] := GP(FM.PathRe[k], FM.PathIm[k]);
    C.Pen.Color := clPath;
    C.Pen.Width := Px(3);
    C.Polyline(P);
    C.Pen.Width := 1;
    C.Brush.Style := bsSolid;
    C.Brush.Color := clPath;
    for k := 1 to High(FM.PathMarks) - 1 do
      with P[FM.PathMarks[k]] do C.Ellipse(X - Px(4), Y - Px(4), X + Px(4), Y + Px(4));
    C.Brush.Style := bsClear;
  end;
  if Length(FM.PathRe) > 0 then Mark(FM.PathRe[0], FM.PathIm[0], clBlack, 'Z_L', False);
  ZPoint(FMIn.Rs / FMIn.Z0, -FMIn.Xs / FMIn.Z0, gx, gy);
  Mark(gx, gy, clReal, 'Z_S*', True);
  { forklaring }
  C.Font.Color := clPath;
  C.TextOut(Px(6), H - Px(20), 'Vej ved f0');
  C.Font.Color := clIdeal;
  C.TextOut(Px(6) + C.TextWidth('Vej ved f0') + Px(16), H - Px(20), 'Z_in(f) ideel');
  C.Font.Color := clReal;
  C.TextOut(Px(6) + C.TextWidth('Vej ved f0Z_in(f) ideel') + Px(32), H - Px(20),
    'Z_in(f) E-serie');
end;

procedure TMod6Frame.CalcLink;
var
  I: TLinkInput;
  R: TLinkResult;
  NFUsed: Double;
begin
  GridClear(gridL);
  sLPrx.Clear; sLSens.Clear; sLFade.Clear; sLNow.Clear; sLMax.Clear;
  I := DefaultLink;
  I.F := edLF.Value;
  I.PtxDBm := edLPtx.Value;
  I.LtxDB := edLLtx.Value;
  I.GtxDBi := edLGtx.Value;
  I.GrxDBi := edLGrx.Value;
  I.LrxDB := edLLrx.Value;
  I.DistM := edLD.Value;
  I.Model := TPropModel(Max(0, cbLModel.ItemIndex));
  I.PLExp := edLN.Value;
  I.HtxM := edLHt.Value;
  I.HrxM := edLHr.Value;
  I.LMiscDB := edLMisc.Value;
  NFUsed := edLNF.Value;
  if chkLCasc.Checked then
  begin
    if FC.OK then NFUsed := FC.NFTot
    else
    begin
      GridRow(gridL, ['Fejl', 'Kaskaden på fanen Kaskade er ugyldig: ' + FC.Msg]);
      FL := Default(TLinkResult);
      Exit;
    end;
  end;
  I.NFdB := NFUsed;
  I.BW := edLBW.Value;
  I.TAntK := edLTa.Value;
  I.SNRReqDB := edLSNR.Value;
  I.RateBps := edLRate.Value;
  I.FadeReqDB := edLFade.Value;
  FLIn := I;
  R := AnalyzeLink(I);
  FL := R;
  if not R.OK then
  begin
    GridRow(gridL, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridL, ['Bølgelængde λ', Eng(R.Lambda, 'm')]);
  GridRow(gridL, ['EIRP', DB(R.EIRPdBm, 'dBm') + Format('  (%s)',
    [Eng(Power(10, R.EIRPdBm / 10) * 1e-3, 'W')])]);
  GridRow(gridL, ['Fri-rums-dæmpning FSPL', DB(R.FSPLdB)]);
  if I.Model <> pmFreeSpace then
    GridRow(gridL, ['Banedæmpning (' + PropModelNames[I.Model] + ')', DB(R.PathLossDB)]);
  if I.Model = pmTwoRay then
    GridRow(gridL, ['Overgangsafstand d_c', Eng(R.CrossoverM, 'm') + '  (derover 40 dB/dekade)']);
  GridRow(gridL, ['Effekt ved rx-antennen (isotrop)', DB(R.PrxAntDBm, 'dBm')]);
  GridRow(gridL, ['Effekt ved modtagerindgangen P_rx', DB(R.PrxDBm, 'dBm') + Format('  (%s)',
    [Eng(Power(10, R.PrxDBm / 10) * 1e-3, 'W')])]);
  if chkLCasc.Checked then
    GridRow(gridL, ['Støjtal (fra kaskaden)', DB(NFUsed)]);
  GridRow(gridL, ['Systemstøjtemperatur T_sys', FormatFloat('0.0', R.TSysK) + ' K']);
  GridRow(gridL, ['Støjtæthed', DB(R.NoiseDensDBmHz, 'dBm/Hz')]);
  GridRow(gridL, ['Støjgulv i B', DB(R.NoiseDBm, 'dBm')]);
  GridRow(gridL, ['SNR', DB(R.SNRdB)]);
  if not IsNan(R.EbN0dB) then GridRow(gridL, ['Eb/N0', DB(R.EbN0dB)]);
  GridRow(gridL, ['Følsomhed', DB(R.SensDBm, 'dBm')]);
  if R.FadeMarginDB >= I.FadeReqDB then
    GridRow(gridL, ['Fade margin', DB(R.FadeMarginDB) + Format('  - OK (krav %s)',
      [DB(I.FadeReqDB)])])
  else
    GridRow(gridL, ['Fade margin', DB(R.FadeMarginDB) + Format('  - FOR LIDT (krav %s)',
      [DB(I.FadeReqDB)])]);
  if IsInfinite(R.MaxRangeM) then
    GridRow(gridL, ['Maks. rækkevidde med krævet margin', '> 1 000 000 km'])
  else if R.MaxRangeM <= 0 then
    GridRow(gridL, ['Maks. rækkevidde med krævet margin', 'kravet nås ikke på nogen afstand'])
  else
    GridRow(gridL, ['Maks. rækkevidde med krævet margin', Eng(R.MaxRangeM, 'm')]);
  GridRow(gridL, ['1. Fresnel-zone, radius midt på', Eng(R.Fresnel1M, 'm') +
    Format('  (hold %s fri)', [Eng(0.6 * R.Fresnel1M, 'm')])]);

  FillLogMarks(srcLX, R.Dist[0], R.Dist[High(R.Dist)]);
  SetSeriesData(sLPrx, R.Dist, R.Prx);
  sLSens.AddXY(R.Dist[0], R.SensDBm);
  sLSens.AddXY(R.Dist[High(R.Dist)], R.SensDBm);
  sLFade.AddXY(R.Dist[0], R.SensDBm + I.FadeReqDB);
  sLFade.AddXY(R.Dist[High(R.Dist)], R.SensDBm + I.FadeReqDB);
  sLNow.AddXY(I.DistM, R.PrxDBm);
  if (not IsInfinite(R.MaxRangeM)) and (R.MaxRangeM > 0) and (R.MaxRangeM >= R.Dist[0]) and
     (R.MaxRangeM <= R.Dist[High(R.Dist)]) then
    sLMax.AddXY(R.MaxRangeM, R.SensDBm + I.FadeReqDB);
end;

procedure TMod6Frame.CalcCascade;
var
  R: TCascadeResult;
  Msg: string;
  k: Integer;

  function Pct(V: Double): string;
  begin
    Result := FormatFloat('0.0', V) + ' %';
  end;

  function Lvl(V: Double): string;
  begin
    if IsInfinite(V) then Result := '—' else Result := FormatFloat('0.00', V);
  end;

begin
  GridClear(gridCRes);
  GridClear(gridCSum);
  sCSig.Clear; sCNoise.Clear; sCIM3.Clear;
  FC := Default(TCascadeResult);
  if not ReadStages(Msg) then
  begin
    GridRow(gridCSum, ['Fejl', Msg]);
    FC.Msg := Msg;
    Exit;
  end;
  FCIn.BW := edCBW.Value;
  FCIn.SNRReqDB := edCSNR.Value;
  FCIn.PinDBm := edCPin.Value;
  FCIn.TAntK := edCTa.Value;
  if FCIn.TAntK < 0 then
  begin
    GridRow(gridCSum, ['Fejl', 'Kildens støjtemperatur kan ikke være negativ.']);
    FC.Msg := 'negativ støjtemperatur';
    Exit;
  end;
  R := AnalyzeCascade(FCIn);
  FC := R;
  if not R.OK then
  begin
    GridRow(gridCSum, ['Fejl', R.Msg]);
    Exit;
  end;
  for k := 0 to R.N - 1 do
    with R.St[k] do
      GridRow(gridCRes, [Format('%d. %s', [k + 1, Name]), Lvl(GCum), FormatFloat('0.000', NFCum),
        Lvl(IIP3Cum), Lvl(OIP3Cum), Pct(NFContribPct), Pct(IP3ContribPct), Lvl(PoutDBm),
        Lvl(NoiseOutDBm), Lvl(IM3OutDBm)]);
  GridRow(gridCSum, ['Samlet forstærkning', DB(R.GTot)]);
  GridRow(gridCSum, ['Samlet støjtal NF / T_e', DB(R.NFTot) + '  /  ' + FormatFloat('0.0', R.TeK) + ' K']);
  GridRow(gridCSum, ['IIP3 / OIP3', DB(R.IIP3Tot, 'dBm') + '  /  ' + DB(R.OIP3Tot, 'dBm')]);
  GridRow(gridCSum, ['Støj fra kilden i B', DB(R.NoiseInDBm, 'dBm')]);
  GridRow(gridCSum, ['MDS (indgangsrefereret støjgulv)', DB(R.MDSdBm, 'dBm')]);
  GridRow(gridCSum, ['Følsomhed (MDS + SNR)', DB(R.SensDBm, 'dBm')]);
  GridRow(gridCSum, ['SFDR', DB(R.SFDRdB)]);
  if not IsInfinite(R.IIP3Tot) then
    GridRow(gridCSum, ['IM3 ved udgangen (to-tone)', DB(R.St[R.N - 1].IM3OutDBm, 'dBm') +
      Format('  (%s under signalet)', [DB(R.St[R.N - 1].PoutDBm - R.St[R.N - 1].IM3OutDBm)])]);
  { niveaudiagram: indgang = punkt 0 }
  sCSig.AddXY(0, FCIn.PinDBm);
  if not IsInfinite(R.NoiseInDBm) then sCNoise.AddXY(0, R.NoiseInDBm);
  for k := 0 to R.N - 1 do
  begin
    sCSig.AddXY(k + 1, R.St[k].PoutDBm);
    if not IsInfinite(R.St[k].NoiseOutDBm) then sCNoise.AddXY(k + 1, R.St[k].NoiseOutDBm);
    if not IsInfinite(R.St[k].IM3OutDBm) then sCIM3.AddXY(k + 1, R.St[k].IM3OutDBm);
  end;
end;

{ ============================================================ eksport }

procedure TMod6Frame.BuildSpice(N: TSpiceNetlist);
var
  k, Idx: Integer;
  Node, Nxt, Nm: string;
  w0, Rs: Double;
  E: TMatchElem;

  procedure Termination(const Pfx, NA, NB: string; R, X: Double);
  begin
    { R i serie med L eller C (NA -> NB) }
    if X > 0 then
    begin
      N.Resistor('R' + Pfx, NA, NA + 'x', R);
      N.Inductor('L' + Pfx, NA + 'x', NB, X / w0);
    end
    else if X < 0 then
    begin
      N.Resistor('R' + Pfx, NA, NA + 'x', R);
      N.Capacitor('C' + Pfx, NA + 'x', NB, -1 / (w0 * X));
    end
    else
      N.Resistor('R' + Pfx, NA, NB, R);
  end;

begin
  N.Comment(ModuleTitle);
  if not FM.OK then
  begin
    N.Comment('Tilpasningsnetværk: ugyldige indtastninger - udeladt');
    Exit;
  end;
  w0 := 2 * Pi * FMIn.F0;
  Rs := FMIn.Rs;
  N.Comment(Format('%s (%s), f0 = %s, E-serie %s.', [MatchTopologyNames[FMIn.Topology],
    MatchResponseNames[FMIn.Response], FormatEng(FMIn.F0, 'Hz'), ESeriesNames[FMIn.Series]]));
  N.Comment('Komponenttab er modelleret som serie-R beregnet ved f0 (Q_L, Q_C).');
  N.Comment(Format('G_T [dB] = vdb(vl) + %s   (= 10*log10(4*R_S/R_L))',
    [FloatToStrDot(10 * Log10(4 * Rs / FMIn.RL), 6)]));
  N.Line('VS vs 0 DC 0 AC 1');
  Termination('S', 'vs', 'n0', FMIn.Rs, FMIn.Xs);
  if FMIn.Xs < 0 then N.Resistor('RDCS', 'n0', '0', 1e9, 'kun DC-sti (flydende knude)');
  Node := 'n0';
  Idx := 0;
  for k := 0 to High(FM.Elems) do
  begin
    E := FM.Elems[k];
    if E.Kind = ekNone then Continue;
    Inc(Idx);
    if E.Pos = epSeries then
    begin
      Nxt := 'n' + IntToStr(Idx);
      Nm := IntToStr(600 + Idx);
      if E.Kind = ekL then
      begin
        if FMIn.QInd > 0 then
        begin
          N.Inductor('L' + Nm, Node, Node + 'r', E.EValue, 'ideel ' + FormatEng(E.Value, 'H', 4));
          N.Resistor('RL' + Nm, Node + 'r', Nxt, w0 * E.EValue / FMIn.QInd);
        end
        else
          N.Inductor('L' + Nm, Node, Nxt, E.EValue, 'ideel ' + FormatEng(E.Value, 'H', 4));
      end
      else
      begin
        if FMIn.QCap > 0 then
        begin
          N.Capacitor('C' + Nm, Node, Node + 'r', E.EValue, 'ideel ' + FormatEng(E.Value, 'F', 4));
          N.Resistor('RC' + Nm, Node + 'r', Nxt, 1 / (w0 * E.EValue * FMIn.QCap));
        end
        else
          N.Capacitor('C' + Nm, Node, Nxt, E.EValue, 'ideel ' + FormatEng(E.Value, 'F', 4));
        N.Resistor('RDC' + Nm, Nxt, '0', 1e9, 'kun DC-sti (flydende knude)');
      end;
      Node := Nxt;
    end
    else
    begin
      Nm := IntToStr(600 + Idx);
      if E.Kind = ekL then
      begin
        if FMIn.QInd > 0 then
        begin
          N.Inductor('L' + Nm, Node, 'g' + Nm, E.EValue, 'ideel ' + FormatEng(E.Value, 'H', 4));
          N.Resistor('RL' + Nm, 'g' + Nm, '0', w0 * E.EValue / FMIn.QInd);
        end
        else
          N.Inductor('L' + Nm, Node, '0', E.EValue, 'ideel ' + FormatEng(E.Value, 'H', 4));
      end
      else
      begin
        if FMIn.QCap > 0 then
        begin
          N.Capacitor('C' + Nm, Node, 'g' + Nm, E.EValue, 'ideel ' + FormatEng(E.Value, 'F', 4));
          N.Resistor('RC' + Nm, 'g' + Nm, '0', 1 / (w0 * E.EValue * FMIn.QCap));
        end
        else
          N.Capacitor('C' + Nm, Node, '0', E.EValue, 'ideel ' + FormatEng(E.Value, 'F', 4));
      end;
    end;
  end;
  { last: reaktans fra sidste knude til vl, R_L fra vl til 0 }
  if FMIn.XL > 0 then
    N.Inductor('LLOAD', Node, 'vl', FMIn.XL / w0)
  else if FMIn.XL < 0 then
    N.Capacitor('CLOAD', Node, 'vl', -1 / (w0 * FMIn.XL))
  else
    N.Resistor('RWIRE', Node, 'vl', 1e-6);
  N.Resistor('RLOAD', 'vl', '0', FMIn.RL, 'last');
  N.ACAnalysis(100, FM.F[0], FM.F[High(FM.F)]);
  N.AnalysisLine('* ac: vdb(vl)');
end;

procedure TMod6Frame.BuildBOM(var L: TBOMList);
var
  k, Idx: Integer;
  E: TMatchElem;
  Grp, Desc: string;
begin
  if not FM.OK then Exit;
  Grp := 'Tilpasning ' + FormatEng(FMIn.F0, 'Hz', 4);
  Idx := 0;
  for k := 0 to High(FM.Elems) do
  begin
    E := FM.Elems[k];
    if E.Kind = ekNone then Continue;
    Inc(Idx);
    Desc := Format('%s, %s', [ElemKindText(E), MatchTopologyNames[FMIn.Topology]]);
    if E.Kind = ekL then
      BOMAdd(L, 'L' + IntToStr(600 + Idx), 'Spole', FormatEng(E.EValue, 'H', 4), E.EValue,
        ESeriesNames[FMIn.Series], '', Desc + Format(', Q >= %s ved f0',
        [FloatToStrDot(FMIn.QInd, 3)]), Grp)
    else
      BOMAdd(L, 'C' + IntToStr(600 + Idx), 'Kondensator', FormatEng(E.EValue, 'F', 4), E.EValue,
        ESeriesNames[FMIn.Series], '', Desc + ', C0G/NP0', Grp);
  end;
end;

procedure TMod6Frame.BuildCHeader(H: TCHeaderWriter);
var
  k, Idx: Integer;
begin
  H.Section(ModuleTitle);
  if FM.OK then
  begin
    H.DefineFloat('EE_RF_MATCH_F0_HZ', FMIn.F0);
    Idx := 0;
    for k := 0 to High(FM.Elems) do
    begin
      if FM.Elems[k].Kind = ekNone then Continue;
      Inc(Idx);
      if FM.Elems[k].Kind = ekL then
        H.DefineFloat(Format('EE_RF_MATCH_L%d_H', [600 + Idx]), FM.Elems[k].EValue,
          ElemKindText(FM.Elems[k]))
      else
        H.DefineFloat(Format('EE_RF_MATCH_C%d_F', [600 + Idx]), FM.Elems[k].EValue,
          ElemKindText(FM.Elems[k]));
    end;
    H.DefineFloat('EE_RF_MATCH_Q', FM.QNode, 'knude-Q');
  end;
  if FL.OK then
  begin
    H.DefineFloat('EE_RF_LINK_EIRP_DBM', FL.EIRPdBm);
    H.DefineFloat('EE_RF_LINK_PATHLOSS_DB', FL.PathLossDB);
    H.DefineFloat('EE_RF_LINK_PRX_DBM', FL.PrxDBm);
    H.DefineFloat('EE_RF_LINK_SENS_DBM', FL.SensDBm);
    H.DefineFloat('EE_RF_LINK_FADE_MARGIN_DB', FL.FadeMarginDB);
    if (not IsNan(FL.MaxRangeM)) and (not IsInfinite(FL.MaxRangeM)) then
      H.DefineFloat('EE_RF_LINK_MAX_RANGE_M', FL.MaxRangeM);
  end;
  if FC.OK then
  begin
    H.DefineFloat('EE_RF_CASC_GAIN_DB', FC.GTot);
    H.DefineFloat('EE_RF_CASC_NF_DB', FC.NFTot);
    if not IsInfinite(FC.IIP3Tot) then
    begin
      H.DefineFloat('EE_RF_CASC_IIP3_DBM', FC.IIP3Tot);
      H.DefineFloat('EE_RF_CASC_OIP3_DBM', FC.OIP3Tot);
      H.DefineFloat('EE_RF_CASC_SFDR_DB', FC.SFDRdB);
    end;
    H.DefineFloat('EE_RF_CASC_MDS_DBM', FC.MDSdBm);
  end;
end;

{ ============================================================ tilstand }

procedure TMod6Frame.SaveState(Obj: TJSONObject);
var
  i, r: Integer;
  C: TControl;
  Arr: TJSONArray;
  SO: TJSONObject;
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
  for r := 1 to CascadeMaxStages do
  begin
    SO := TJSONObject.Create;
    SO.Add('on', gridStages.Cells[scOn, r] = '1');
    SO.Add('name', gridStages.Cells[scName, r]);
    SO.Add('g', gridStages.Cells[scG, r]);
    SO.Add('nf', gridStages.Cells[scNF, r]);
    SO.Add('oip3', gridStages.Cells[scOIP3, r]);
    Arr.Add(SO);
  end;
  Obj.Add('stages', Arr);
end;

procedure TMod6Frame.LoadState(Obj: TJSONObject);
var
  i, U: Integer;
  C: TControl;
  K: string;
  Arr: TJSONArray;
  SO: TJSONObject;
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
    Arr := JSONGetArray(Obj, 'stages');
    if Arr <> nil then
      for i := 0 to Min(Arr.Count, CascadeMaxStages) - 1 do
        if Arr.Items[i] is TJSONObject then
        begin
          SO := TJSONObject(Arr.Items[i]);
          if JSONGetBool(SO, 'on', False) then gridStages.Cells[scOn, i + 1] := '1'
          else gridStages.Cells[scOn, i + 1] := '0';
          gridStages.Cells[scName, i + 1] := JSONGetStr(SO, 'name', gridStages.Cells[scName, i + 1]);
          gridStages.Cells[scG, i + 1] := JSONGetStr(SO, 'g', gridStages.Cells[scG, i + 1]);
          gridStages.Cells[scNF, i + 1] := JSONGetStr(SO, 'nf', gridStages.Cells[scNF, i + 1]);
          gridStages.Cells[scOIP3, i + 1] := JSONGetStr(SO, 'oip3', gridStages.Cells[scOIP3, i + 1]);
        end;
  finally
    FUpdating := False;
  end;
  UpdateVisibility;
  Recalculate;
end;

procedure TMod6Frame.ResetToDefaults;
var
  M: TMatchInput;
  L: TLinkInput;
  C: TCascadeInput;
begin
  M := DefaultMatch;
  L := DefaultLink;
  C := DefaultCascade;
  FUpdating := True;
  try
    edMF0.SetValue(M.F0); edMRs.SetValue(M.Rs); edMXs.SetValue(M.Xs); edMRL.SetValue(M.RL);
    edMXL.SetValue(M.XL); edMZ0.SetValue(M.Z0);
    cbMTopo.ItemIndex := Ord(M.Topology); cbMResp.ItemIndex := Ord(M.Response);
    cbMSol.ItemIndex := M.LChoice; edMQ.SetValue(M.Q);
    cbMSer.ItemIndex := Ord(M.Series); edMQL.SetValue(M.QInd); edMQC.SetValue(M.QCap);
    edMFMin.SetValue(M.FMin); edMFMax.SetValue(M.FMax);
    edLF.SetValue(L.F); edLPtx.SetValue(L.PtxDBm); edLLtx.SetValue(L.LtxDB);
    edLGtx.SetValue(L.GtxDBi); cbLModel.ItemIndex := Ord(L.Model); edLD.SetValue(L.DistM);
    edLN.SetValue(L.PLExp); edLHt.SetValue(L.HtxM); edLHr.SetValue(L.HrxM);
    edLMisc.SetValue(L.LMiscDB); edLGrx.SetValue(L.GrxDBi); edLLrx.SetValue(L.LrxDB);
    chkLCasc.Checked := False; edLNF.SetValue(L.NFdB); edLBW.SetValue(L.BW);
    edLTa.SetValue(L.TAntK); edLSNR.SetValue(L.SNRReqDB); edLRate.SetValue(L.RateBps);
    edLFade.SetValue(L.FadeReqDB);
    edCBW.SetValue(C.BW); edCSNR.SetValue(C.SNRReqDB); edCTa.SetValue(C.TAntK);
    edCPin.SetValue(C.PinDBm);
    FillStageGrid(C);
  finally
    FUpdating := False;
  end;
  UpdateVisibility;
  Recalculate;
end;

procedure TMod6Frame.SetGlobalWorstCase(const S: TWCSettings);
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
