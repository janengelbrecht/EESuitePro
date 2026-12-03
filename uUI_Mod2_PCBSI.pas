{ ============================================================================
  EE-Suite Pro  -  uUI_Mod2_PCBSI.pas
  Modul 2 GUI: High-Speed PCB Layout, Stackup & Signal Integrity.

  Faneblade:
    1. Impedans ........ struktur, geometri, materiale, solder mask, ruhed,
                         tværsnitstegning, resultater (lukket formel og 2D
                         feltløser), Z vs. bredde og bredde-syntese
    2. Tab & S-par. .... leder-/dielektrisk tab pr. længde, S21/S11 til 20 GHz
    3. Timing & skew ... fiber weave skew og serpentine/meander-tuning
    4. Strøm ........... IPC-2152 (Brooks & Adam) med korrektioner, IPC-2221,
                         R/dV/I^2R og Onderdonk fusing current
    5. Vias ............ L, C, Z, resonans, stub, termisk, arrays, stitching
    6. Spiralspole ..... Mohan/Wheeler, current-sheet, Q og SRF

  Alle længder indtastes i valgfri enhed (mm eller mil); kobbertykkelser,
  solder mask og ruhed i µm.
  ============================================================================ }
unit uUI_Mod2_PCBSI;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Types, Controls, StdCtrls, ExtCtrls, ComCtrls, Graphics,
  Forms, Grids, Spin, fpjson, uComplex,
  TAGraph, TASeries, TATypes,
  uCore_UnitParser, uCore_Export, uCore_WorstCase, uUI_ModuleBase,
  uEngine_Mod2_FieldSolver, uEngine_Mod2_PCBSI, uEngine_Mod2_Thermal;

type
  TStateItem = record
    Key: string;
    Ctl: TControl;
  end;

  TMod2Frame = class(TEEModuleFrame)
  private
    FPages: TPageControl;
    FTimer: TTimer;
    FUpdating: Boolean;
    FLenScale: Double;              { m pr. indtastet enhed }
    FLenEdits: array of TEngEdit;
    FState: array of TStateItem;
    cbUnit: TComboBox;
    { --- impedans --- }
    cbStruct: TComboBox;
    edW, edS, edH, edH2, edH3, edT, edCover: TEngEdit;
    edEr, edTanD, edFRef, edSigma: TEngEdit;
    chkDS, chkMask: TCheckBox;
    edMaskT, edMaskEr: TEngEdit;
    cbRough: TComboBox;
    edRq, edHurR, edHurSR: TEngEdit;
    edTargetZ: TEngEdit;
    pbCross: TPaintBox;
    gridZ: TStringGrid;
    chZW: TChart;
    sZW, sZWPt: TLineSeries;
    FGeom: TLineGeom;
    FGeomOK: Boolean;
    FRes: TLineResult;
    FSolverRes: TLineResult;
    FSolverValid: Boolean;
    { --- tab --- }
    edLen, edFMin, edFMax, edZref: TEngEdit;
    seLossPts: TSpinEdit;
    chLoss, chS: TChart;
    sAC, sAD, sAT, sS21, sS11: TLineSeries;
    gridLoss: TStringGrid;
    FLoss: TLossArray;
    { --- timing --- }
    edWLen, edErGlass, edErResin, edVgB, edVgG, edPitch, edAngle, edUI: TEngEdit;
    edMAdd, edMAmp, edMGap: TEngEdit;
    gridTiming: TStringGrid;
    FWeave: TWeaveResult;
    FMeander: TMeanderResult;
    { --- strøm --- }
    edI, edTW, edBoard, edKIn, edKZ, edPlaneD, edIMS, edEmis, edAmb, edTLen,
      edTarget, edFuseT: TEngEdit;
    cbOz, cbLayer, cbMat, cbPlaneOz, cbEnv: TComboBox;
    chkPlane: TCheckBox;
    gridCur: TStringGrid;
    chCur: TChart;
    s2152, s2221, sOp: TLineSeries;
    FTherm: TTraceThermalResult;
    FThermIn: TTraceThermalInput;
    { --- vias --- }
    edDrill, edPad, edAnti, edVLen, edStub, edPlating, edVEr, edVPitch, edVZ0,
      edVFMax, edVI: TEngEdit;
    cbFill: TComboBox;
    seVCount: TSpinEdit;
    gridVia: TStringGrid;
    chStub: TChart;
    sStub: TLineSeries;
    FVia: TViaResult;
    FViaIn: TViaInput;
    { --- spiral --- }
    cbShape, cbSOz: TComboBox;
    edTurns, edSW, edSS, edDOut, edSF, edSPlane, edSEr: TEngEdit;
    gridSpiral: TStringGrid;
    chSL, chSQ: TChart;
    sSL, sSQ: TLineSeries;
    FSpiral: TSpiralResult;
    FSpiralIn: TSpiralInput;

    procedure Reg(const Key: string; C: TControl);
    function LenEdit(AParent: TWinControl; const ACaption: string; const VMeters: Double): TEngEdit;
    function L(E: TEngEdit): Double;      { længde i meter }
    function LenUnitName: string;
    function MakeLeft(Tab: TTabSheet): TPanel;
    function MakeResGrid(AParent: TWinControl; Cols: Integer; AAlign: TAlign; AHeight: Integer): TStringGrid;
    procedure BuildTopBar;
    procedure BuildImpedanceTab(Tab: TTabSheet);
    procedure BuildLossTab(Tab: TTabSheet);
    procedure BuildTimingTab(Tab: TTabSheet);
    procedure BuildCurrentTab(Tab: TTabSheet);
    procedure BuildViaTab(Tab: TTabSheet);
    procedure BuildSpiralTab(Tab: TTabSheet);
    procedure UpdateVisibility;
    procedure InputChanged(Sender: TObject);
    procedure UnitChanged(Sender: TObject);
    procedure MaterialChanged(Sender: TObject);
    procedure TimerFired(Sender: TObject);
    procedure SolverClick(Sender: TObject);
    procedure SynthClick(Sender: TObject);
    procedure SendXtalkClick(Sender: TObject);
    procedure ResetClick(Sender: TObject);
    procedure CrossPaint(Sender: TObject);
    function ReadGeom(out G: TLineGeom; out Msg: string): Boolean;
    procedure Recalculate;
    procedure CalcImpedance;
    procedure CalcLoss;
    procedure CalcTiming;
    procedure CalcCurrent;
    procedure CalcVia;
    procedure CalcSpiral;
    procedure FillImpedanceGrid;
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
    procedure BuildCHeader(H: TCHeaderWriter); override;
  end;

implementation

const
  OzChoices: array[0..9] of Double = (0.5, 1, 2, 3, 4, 5, 6, 8, 10, 12);
  clCopper = TColor($003399CC);
  clSubstrate = TColor($00B5E6C8);
  clMaskCol = TColor($00508C30);
  clGround = TColor($00808080);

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

function IfThenFloat(Cond: Boolean; const A, B: Double): Double;
begin
  if Cond then Result := A else Result := B;
end;

{ Udbredelseshastighed i % af c. Pascal evaluerer alle argumenter, så et
  tomt resultat (eps_eff = 0) må ikke give division med nul. }
function SpeedPct(const R: TLineResult): Double;
var
  E: Double;
begin
  if R.Differential then E := R.EpsEffO else E := R.EpsEff;
  if E > 0 then Result := 100 / Sqrt(E) else Result := NaN;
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

function OzItems: TStringArray;
var
  i: Integer;
begin
  Result := nil;
  SetLength(Result, Length(OzChoices));
  for i := 0 to High(OzChoices) do
    Result[i] := FloatToStrDot(OzChoices[i], 3) + ' oz  (' +
      FloatToStrDot(OzChoices[i] * OzToM * 1e6, 3) + ' µm)';
end;

function OzIndex(const Oz: Double): Integer;
var
  i: Integer;
begin
  Result := 1;
  for i := 0 to High(OzChoices) do
    if Abs(OzChoices[i] - Oz) < 1e-6 then Exit(i);
end;

{ Gør et eksisterende felt "almindeligt" (ingen SI-præfiks ved SetValue) }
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

{ =========================================================== TMod2Frame == }

constructor TMod2Frame.Create(AOwner: TComponent);
var
  T: array[0..5] of TTabSheet;
  i: Integer;
const
  Captions: array[0..5] of string = ('Impedans', 'Tab && S-parametre', 'Timing && skew',
    'Strøm (IPC-2152)', 'Vias', 'Spiralspole');
begin
  inherited Create(AOwner);
  FLenScale := 1e-3;
  FUpdating := True;
  BuildTopBar;
  FPages := TPageControl.Create(Self);
  FPages.Parent := Self;
  FPages.Align := alClient;
  for i := 0 to 5 do
  begin
    T[i] := FPages.AddTabSheet;
    T[i].Caption := Captions[i];
  end;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 300;
  FTimer.OnTimer := @TimerFired;
  BuildImpedanceTab(T[0]);
  BuildLossTab(T[1]);
  BuildTimingTab(T[2]);
  BuildCurrentTab(T[3]);
  BuildViaTab(T[4]);
  BuildSpiralTab(T[5]);
  MakePlain([edT, edEr, edTanD, edMaskT, edMaskEr, edRq, edHurR, edHurSR, edTargetZ, edZref,
    edErGlass, edErResin, edVgB, edVgG, edAngle, edI, edKIn, edKZ, edEmis, edAmb, edTarget,
    edFuseT, edPlating, edVEr, edVZ0, edVI, edTurns, edSEr]);
  FPages.ActivePageIndex := 0;
  FUpdating := False;
  UpdateVisibility;
  FTimer.Enabled := True;
end;

function TMod2Frame.ModuleID: string;
begin
  Result := 'mod2_pcb_si';
end;

function TMod2Frame.ModuleTitle: string;
begin
  Result := 'Modul 2: High-Speed PCB Layout, Stackup & Signal Integrity';
end;

procedure TMod2Frame.Reg(const Key: string; C: TControl);
begin
  SetLength(FState, Length(FState) + 1);
  FState[High(FState)].Key := Key;
  FState[High(FState)].Ctl := C;
end;

function TMod2Frame.LenUnitName: string;
begin
  if cbUnit.ItemIndex = 1 then Result := 'mil' else Result := 'mm';
end;

function TMod2Frame.LenEdit(AParent: TWinControl; const ACaption: string;
  const VMeters: Double): TEngEdit;
begin
  Result := MakeEngEdit(AParent, ACaption, LenUnitName, VMeters / FLenScale, @InputChanged);
  Result.Plain := True;
  Result.SetValue(VMeters / FLenScale);
  SetLength(FLenEdits, Length(FLenEdits) + 1);
  FLenEdits[High(FLenEdits)] := Result;
end;

function TMod2Frame.L(E: TEngEdit): Double;
begin
  Result := E.Value * FLenScale;
end;

function TMod2Frame.MakeLeft(Tab: TTabSheet): TPanel;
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

function TMod2Frame.MakeResGrid(AParent: TWinControl; Cols: Integer; AAlign: TAlign;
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
  Result.ColWidths[0] := Px(260);
  for i := 1 to Cols - 1 do Result.ColWidths[i] := Px(170);
  if Cols = 2 then Result.ColWidths[1] := Px(420);
  Result.Cells[0, 0] := 'Størrelse';
  Result.Cells[1, 0] := 'Værdi';
end;

{ ---------------------------------------------------------------- topbar }

procedure TMod2Frame.BuildTopBar;
var
  P: TPanel;
  Lb: TLabel;
begin
  P := TPanel.Create(Self);
  P.Parent := Self;
  P.Align := alTop;
  P.Height := Px(32);
  P.BevelOuter := bvNone;
  Lb := TLabel.Create(Self);
  Lb.Parent := P;
  Lb.Align := alLeft;
  Lb.Layout := tlCenter;
  Lb.BorderSpacing.Left := Px(8);
  Lb.Caption := 'Længdeenhed: ';
  cbUnit := TComboBox.Create(Self);
  cbUnit.Parent := P;
  cbUnit.Align := alLeft;
  cbUnit.Style := csDropDownList;
  cbUnit.Width := Px(90);
  cbUnit.BorderSpacing.Around := Px(4);
  cbUnit.Items.Add('mm');
  cbUnit.Items.Add('mil');
  cbUnit.ItemIndex := 0;
  cbUnit.Left := Lb.Left + Lb.Width + 1;
  cbUnit.OnChange := @UnitChanged;
  Lb := TLabel.Create(Self);
  Lb.Parent := P;
  Lb.Align := alClient;
  Lb.Layout := tlCenter;
  Lb.BorderSpacing.Left := Px(12);
  Lb.Font.Color := clGrayText;
  Lb.Caption := 'Kobber, solder mask og ruhed angives i µm.  1 oz/ft² = 34.8 µm.  ' +
    'Værdier accepterer ingeniørnotation (f.eks. 4k7, 2u2).';
end;

{ -------------------------------------------------------------- impedans }

procedure TMod2Frame.BuildImpedanceTab(Tab: TTabSheet);
var
  SB: TPanel;
  G: TGroupBox;
  D: TLineGeom;
  Items: TStringArray;
  St: TLineStructure;
  R: TRoughModel;
  Right, BP: TPanel;
  Spl: TSplitter;
begin
  D := DefaultLineGeom;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Struktur og geometri');
  SetLength(Items, Ord(High(TLineStructure)) + 1);
  for St := Low(TLineStructure) to High(TLineStructure) do Items[Ord(St)] := LineStructureNames[St];
  cbStruct := MakeCombo(G, 'Struktur', Items, Ord(D.Structure), @InputChanged);
  edW := LenEdit(G, 'Banebredde W', D.W);
  edS := LenEdit(G, 'Gap S', D.S);
  edH := LenEdit(G, 'Dielektrikum H (under)', D.H);
  edH2 := LenEdit(G, 'H2', D.H2);
  edH3 := LenEdit(G, 'H3 (øverst)', D.H3);
  edT := MakeEngEdit(G, 'Kobbertykkelse T', 'µm', D.T * 1e6, @InputChanged);
  edCover := LenEdit(G, 'Dækning over bane', D.Cover);
  MakeInfoLabel(G, 'Stripline: H = under banen, H2 = over banen. Broadside: H2 = ' +
    'afstand mellem de to baner, H3 = over den øverste bane. GCPW: S = gap til sideplan.');
  Reg('struct', cbStruct); Reg('w', edW); Reg('s', edS); Reg('h', edH); Reg('h2', edH2);
  Reg('h3', edH3); Reg('t_um', edT); Reg('cover', edCover);

  G := MakeGroup(SB, 'Dielektrikum og leder');
  edEr := MakeEngEdit(G, 'eps_r (ved f_ref)', '', D.Er, @InputChanged);
  edTanD := MakeEngEdit(G, 'tan δ (ved f_ref)', '', D.TanD, @InputChanged);
  edFRef := MakeEngEdit(G, 'Referencefrekvens', 'Hz', D.FRef, @InputChanged);
  chkDS := MakeCheck(G, 'Djordjevic-Sarkar bredbåndsmodel', D.UseDS, @InputChanged);
  edSigma := MakeEngEdit(G, 'Ledningsevne σ', 'S/m', D.Sigma, @InputChanged);
  Reg('er', edEr); Reg('tand', edTanD); Reg('fref', edFRef); Reg('ds', chkDS); Reg('sigma', edSigma);

  G := MakeGroup(SB, 'Solder mask');
  chkMask := MakeCheck(G, 'Solder mask over banen', D.MaskOn, @InputChanged);
  edMaskT := MakeEngEdit(G, 'Tykkelse', 'µm', D.MaskT * 1e6, @InputChanged);
  edMaskEr := MakeEngEdit(G, 'eps_r (mask)', '', D.MaskEr, @InputChanged);
  Reg('mask', chkMask); Reg('mask_t_um', edMaskT); Reg('mask_er', edMaskEr);

  G := MakeGroup(SB, 'Kobberruhed');
  SetLength(Items, Ord(High(TRoughModel)) + 1);
  for R := Low(TRoughModel) to High(TRoughModel) do Items[Ord(R)] := RoughModelNames[R];
  cbRough := MakeCombo(G, 'Model', Items, Ord(D.Rough), @InputChanged);
  edRq := MakeEngEdit(G, 'RMS-ruhed Rq', 'µm', D.Rq * 1e6, @InputChanged);
  edHurR := MakeEngEdit(G, 'Huray kugleradius', 'µm', D.HurayR * 1e6, @InputChanged);
  edHurSR := MakeEngEdit(G, 'Huray overfladeforhold', '', D.HuraySR, @InputChanged);
  MakeInfoLabel(G, 'Huray: forhold = ΣN·4πa² / A_flad (typisk 1-3 for standard ED-kobber, ' +
    '0.5-1 for HVLP). Rq: RMS-profil fra laminatdatabladet.');
  Reg('rough', cbRough); Reg('rq_um', edRq); Reg('huray_r_um', edHurR); Reg('huray_sr', edHurSR);

  G := MakeGroup(SB, 'Syntese');
  edTargetZ := MakeEngEdit(G, 'Mål-Z (Z0 / Zdiff)', 'Ω', 50, nil);
  MakeButton(G, 'Find banebredde for mål-Z', @SynthClick);
  Reg('target_z', edTargetZ);

  MakeButton(SB, 'Send til Modul 4 (crosstalk)', @SendXtalkClick);
  BP := TPanel.Create(Self);
  BP.BevelOuter := bvNone;
  BP.AutoSize := True;
  StackTop(BP, SB);
  MakeButton(BP, 'Kør 2D feltløser', @SolverClick, alLeft).Left := 0;
  MakeButton(BP, 'Nulstil modul', @ResetClick, alLeft).Left := Px(400);

  Right := TPanel.Create(Self);
  Right.Parent := Tab;
  Right.Align := alClient;
  Right.BevelOuter := bvNone;
  pbCross := TPaintBox.Create(Self);
  pbCross.Parent := Right;
  pbCross.Align := alTop;
  pbCross.Height := Px(190);
  pbCross.OnPaint := @CrossPaint;
  gridZ := MakeResGrid(Right, 3, alTop, Px(250));
  gridZ.Top := pbCross.Top + pbCross.Height + 1;
  gridZ.Cells[1, 0] := 'Lukket formel';
  gridZ.Cells[2, 0] := '2D feltløser';
  Spl := TSplitter.Create(Self);
  Spl.Parent := Right;
  Spl.Align := alTop;
  Spl.Top := gridZ.Top + gridZ.Height + 1;
  Spl.Height := Px(5);
  chZW := MakeChart(Self, Right, 'Impedans vs. banebredde', 'Banebredde', 'Z [Ω]', False);
  sZW := AddLine(chZW, 'Z (lukket formel)', clIdeal, 2);
  sZWPt := AddPoints(chZW, 'Aktuel', clReal, psCircle);
end;

{ ------------------------------------------------------------------ tab }

procedure TMod2Frame.BuildLossTab(Tab: TTabSheet);
var
  SB: TPanel;
  G: TGroupBox;
  Right, PB: TPanel;
  Spl: TSplitter;
begin
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Linje og sweep');
  edLen := LenEdit(G, 'Linjelængde', 0.1);
  edFMin := MakeEngEdit(G, 'Start-frekvens', 'Hz', 10e6, @InputChanged);
  edFMax := MakeEngEdit(G, 'Stop-frekvens', 'Hz', 20e9, @InputChanged);
  edZref := MakeEngEdit(G, 'Referenceimpedans', 'Ω', 50, @InputChanged);
  seLossPts := MakeSpin(G, 'Punkter', 20, 1000, 201, @InputChanged);
  MakeInfoLabel(G, 'Geometri og materiale tages fra fanen Impedans. Differentielle ' +
    'strukturer analyseres i odd mode mod Zref/2 (dvs. Sdd21/Sdd11 mod Zref differentielt).');
  MakeInfoLabel(G, 'Ledertab: Wheelers incremental inductance rule med skin-effekt og ' +
    'ruhedsfaktor. Dielektrisk tab: fyldfaktor-formel. Microstrip: Kirschning-Jansen dispersion.');
  Reg('len', edLen); Reg('fmin', edFMin); Reg('fmax', edFMax); Reg('zref', edZref);
  Reg('loss_pts', seLossPts);

  Right := TPanel.Create(Self);
  Right.Parent := Tab;
  Right.Align := alClient;
  Right.BevelOuter := bvNone;
  gridLoss := MakeResGrid(Right, 7, alBottom, Px(170));
  gridLoss.Cells[0, 0] := 'Frekvens';
  gridLoss.Cells[1, 0] := 'Leder [dB/in]';
  gridLoss.Cells[2, 0] := 'Dielektrisk [dB/in]';
  gridLoss.Cells[3, 0] := 'Total [dB/cm]';
  gridLoss.Cells[4, 0] := 'S21 [dB]';
  gridLoss.Cells[5, 0] := 'S11 [dB]';
  gridLoss.Cells[6, 0] := 'eps_eff';
  gridLoss.ColWidths[0] := Px(110);
  PB := TPanel.Create(Self);
  PB.Parent := Right;
  PB.Align := alBottom;
  PB.Height := Px(260);
  PB.BevelOuter := bvNone;
  Spl := TSplitter.Create(Self);
  Spl.Parent := Right;
  Spl.Align := alBottom;
  Spl.Height := Px(5);
  chLoss := MakeChart(Self, Right, 'Tab pr. længde', 'Frekvens', 'Tab [dB/in]', True);
  sAC := AddLine(chLoss, 'Leder (inkl. ruhed)', clIdeal, 2);
  sAD := AddLine(chLoss, 'Dielektrisk', clEnvelope, 2);
  sAT := AddLine(chLoss, 'Total', clReal, 2);
  chS := MakeChart(Self, PB, 'S-parametre for linjen', 'Frekvens', '[dB]', True);
  sS21 := AddLine(chS, 'S21', clIdeal, 2);
  sS11 := AddLine(chS, 'S11', clReal, 2);
end;

{ --------------------------------------------------------------- timing }

procedure TMod2Frame.BuildTimingTab(Tab: TTabSheet);
var
  SB: TPanel;
  G: TGroupBox;
begin
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Fiber weave skew');
  edWLen := LenEdit(G, 'Parallel længde', 0.1);
  edErGlass := MakeEngEdit(G, 'eps_r glas (E-glas)', '', 6.1, @InputChanged);
  edErResin := MakeEngEdit(G, 'eps_r harpiks', '', 3.0, @InputChanged);
  edVgB := MakeEngEdit(G, 'Glasandel over bundt', '%', 55, @InputChanged);
  edVgG := MakeEngEdit(G, 'Glasandel over vindue', '%', 15, @InputChanged);
  edPitch := LenEdit(G, 'Glasbundt-pitch', 0.5e-3);
  edAngle := MakeEngEdit(G, 'Routingvinkel mod væv', '°', 0, @InputChanged);
  edUI := MakeEngEdit(G, 'Bitperiode (UI)', 's', 100e-12, @InputChanged);
  MakeInfoLabel(G, 'Lokal eps_r beregnes med Lichteneckers logaritmiske blandingsregel. ' +
    'Glasandelene er lokale volumenandele under banen; åben væv (106/1080) giver stor ' +
    'forskel, spread-glass (1067/1086) lille. Brug laminatleverandørens data når de findes.');
  Reg('weave_len', edWLen); Reg('er_glass', edErGlass); Reg('er_resin', edErResin);
  Reg('vg_bundle', edVgB); Reg('vg_gap', edVgG); Reg('weave_pitch', edPitch);
  Reg('weave_angle', edAngle); Reg('ui', edUI);

  G := MakeGroup(SB, 'Serpentine / meander');
  edMAdd := LenEdit(G, 'Ekstra længde', 5e-3);
  edMAmp := LenEdit(G, 'Amplitude A', 1.0e-3);
  edMGap := LenEdit(G, 'Gap mellem segmenter', 0.5e-3);
  MakeInfoLabel(G, 'Hvert U-sving tilføjer 2·A. Koblingen mellem nabosegmenter vurderes ' +
    'med den koblede-linje-model for samme lag (anbefaling: gap >= 3-4·H).');
  Reg('m_add', edMAdd); Reg('m_amp', edMAmp); Reg('m_gap', edMGap);

  gridTiming := MakeResGrid(Tab, 2, alClient, 0);
end;

{ ---------------------------------------------------------------- strøm }

procedure TMod2Frame.BuildCurrentTab(Tab: TTabSheet);
var
  SB: TPanel;
  G: TGroupBox;
  D: TTraceThermalInput;
  Items: TStringArray;
  i: Integer;
  Right: TPanel;
  Spl: TSplitter;
begin
  D := DefaultTraceThermal;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Leder');
  edI := MakeEngEdit(G, 'Strøm', 'A', D.Current, @InputChanged);
  edTW := LenEdit(G, 'Banebredde', D.Width);
  cbOz := MakeCombo(G, 'Kobbervægt', OzItems, OzIndex(D.CopperOz), @InputChanged);
  cbLayer := MakeCombo(G, 'Lag', ['Ekstern (yderlag)', 'Intern (indre lag)'], 0, @InputChanged);
  edTLen := LenEdit(G, 'Banelængde', D.Length);
  Reg('i', edI); Reg('tw', edTW); Reg('oz', cbOz); Reg('layer', cbLayer); Reg('tlen', edTLen);

  G := MakeGroup(SB, 'Print og omgivelser');
  edBoard := LenEdit(G, 'Printtykkelse', D.BoardThickness);
  SetLength(Items, Length(BoardMaterials) + 1);
  for i := 0 to High(BoardMaterials) do Items[i] := BoardMaterials[i].Name;
  Items[High(Items)] := 'Brugerdefineret';
  cbMat := MakeCombo(G, 'Substrat', Items, D.MaterialIndex, @MaterialChanged);
  edKIn := MakeEngEdit(G, 'k lateral', 'W/mK', D.KIn, @InputChanged);
  edKZ := MakeEngEdit(G, 'k gennem tykkelse', 'W/mK', D.KZ, @InputChanged);
  chkPlane := MakeCheck(G, 'Kobberplan under banen', D.PlanePresent, @InputChanged);
  edPlaneD := LenEdit(G, 'Afstand til plan / IMS-diel.', D.PlaneDistance);
  cbPlaneOz := MakeCombo(G, 'Planets kobbervægt', OzItems, OzIndex(D.PlaneOz), @InputChanged);
  edIMS := LenEdit(G, 'IMS aluminiumskerne', D.IMSBaseThickness);
  cbEnv := MakeCombo(G, 'Omgivelse', [EnvironmentNames[envAir], EnvironmentNames[envVacuum]],
    0, @InputChanged);
  edEmis := MakeEngEdit(G, 'Emissivitet (vakuum)', '', D.Emissivity, @InputChanged);
  edAmb := MakeEngEdit(G, 'Omgivelsestemperatur', '°C', D.Ambient, @InputChanged);
  Reg('board', edBoard); Reg('mat', cbMat); Reg('kin', edKIn); Reg('kz', edKZ);
  Reg('plane', chkPlane); Reg('plane_d', edPlaneD); Reg('plane_oz', cbPlaneOz);
  Reg('ims', edIMS); Reg('env', cbEnv); Reg('emis', edEmis); Reg('amb', edAmb);

  G := MakeGroup(SB, 'Dimensionering');
  edTarget := MakeEngEdit(G, 'Tilladt temperaturstigning', '°C', D.TargetRise, @InputChanged);
  edFuseT := MakeEngEdit(G, 'Fusing-tid (Onderdonk)', 's', D.FuseTime, @InputChanged);
  MakeInfoLabel(G, 'Basis: Brooks & Adam (2015) tilpasning af IPC-2152 data. Korrektioner ' +
    'for print, plan og omgivelse beregnes med en fysisk finne-model kalibreret til ' +
    'publicerede simuleringer. IPC-2221 vises til sammenligning.');
  Reg('target', edTarget); Reg('fuse_t', edFuseT);

  Right := TPanel.Create(Self);
  Right.Parent := Tab;
  Right.Align := alClient;
  Right.BevelOuter := bvNone;
  gridCur := MakeResGrid(Right, 2, alTop, Px(330));
  Spl := TSplitter.Create(Self);
  Spl.Parent := Right;
  Spl.Align := alTop;
  Spl.Top := gridCur.Top + gridCur.Height + 1;
  Spl.Height := Px(5);
  chCur := MakeChart(Self, Right, 'Temperaturstigning vs. strøm', 'Strøm [A]', 'ΔT [°C]', False);
  s2152 := AddLine(chCur, 'IPC-2152 (korrigeret)', clIdeal, 2);
  s2221 := AddLine(chCur, 'IPC-2221', clEnvelope, 2, psDash);
  sOp := AddPoints(chCur, 'Arbejdspunkt', clReal, psCircle);
end;

{ ----------------------------------------------------------------- vias }

procedure TMod2Frame.BuildViaTab(Tab: TTabSheet);
var
  SB: TPanel;
  G: TGroupBox;
  D: TViaInput;
  Items: TStringArray;
  F: TViaFill;
  Right: TPanel;
  Spl: TSplitter;
begin
  D := DefaultVia;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Via-geometri');
  edDrill := LenEdit(G, 'Færdig huldiameter', D.Drill);
  edPad := LenEdit(G, 'Pad-diameter', D.Pad);
  edAnti := LenEdit(G, 'Antipad-diameter', D.Antipad);
  edVLen := LenEdit(G, 'Via-længde (print)', D.Length);
  edStub := LenEdit(G, 'Stub-længde', D.StubLength);
  edPlating := MakeEngEdit(G, 'Plating-tykkelse', 'µm', D.Plating * 1e6, @InputChanged);
  edVEr := MakeEngEdit(G, 'eps_r', '', D.Er, @InputChanged);
  SetLength(Items, Ord(High(TViaFill)) + 1);
  for F := Low(TViaFill) to High(TViaFill) do Items[Ord(F)] := ViaFillNames[F];
  cbFill := MakeCombo(G, 'Fyld', Items, Ord(D.Fill), @InputChanged);
  Reg('drill', edDrill); Reg('pad', edPad); Reg('antipad', edAnti); Reg('vlen', edVLen);
  Reg('stub', edStub); Reg('plating_um', edPlating); Reg('ver', edVEr); Reg('fill', cbFill);

  G := MakeGroup(SB, 'Array, signal og stitching');
  seVCount := MakeSpin(G, 'Antal vias i array', 1, 400, D.Count, @InputChanged);
  edVPitch := LenEdit(G, 'Pitch', D.Pitch);
  edVZ0 := MakeEngEdit(G, 'Linje-Z0', 'Ω', D.TraceZ0, @InputChanged);
  edVFMax := MakeEngEdit(G, 'Højeste frekvens', 'Hz', D.FMax, @InputChanged);
  edVI := MakeEngEdit(G, 'Strøm pr. via', 'A', D.Current, @InputChanged);
  MakeInfoLabel(G, 'L og C: Johnson & Graham. Array-induktans med Grovers gensidige ' +
    'induktans (kvadratisk gitter). Strømkapacitet: barrel som ækvivalent yderlagsbane ' +
    '(bredde = π·d), konservativt.');
  Reg('vcount', seVCount); Reg('vpitch', edVPitch); Reg('vz0', edVZ0); Reg('vfmax', edVFMax);
  Reg('vi', edVI);

  Right := TPanel.Create(Self);
  Right.Parent := Tab;
  Right.Align := alClient;
  Right.BevelOuter := bvNone;
  gridVia := MakeResGrid(Right, 2, alTop, Px(380));
  Spl := TSplitter.Create(Self);
  Spl.Parent := Right;
  Spl.Align := alTop;
  Spl.Top := gridVia.Top + gridVia.Height + 1;
  Spl.Height := Px(5);
  chStub := MakeChart(Self, Right, 'Via-stub: transmission forbi åben stub', 'Frekvens',
    '|S21| [dB]', True);
  sStub := AddLine(chStub, '|S21|', clIdeal, 2);
end;

{ --------------------------------------------------------------- spiral }

procedure TMod2Frame.BuildSpiralTab(Tab: TTabSheet);
var
  SB: TPanel;
  G: TGroupBox;
  D: TSpiralInput;
  Items: TStringArray;
  Sh: TSpiralShape;
  Right, PB: TPanel;
  Spl: TSplitter;
begin
  D := DefaultSpiral;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Spiralspole');
  SetLength(Items, Ord(High(TSpiralShape)) + 1);
  for Sh := Low(TSpiralShape) to High(TSpiralShape) do Items[Ord(Sh)] := SpiralShapeNames[Sh];
  cbShape := MakeCombo(G, 'Form', Items, Ord(D.Shape), @InputChanged);
  edTurns := MakeEngEdit(G, 'Vindinger n', '', D.Turns, @InputChanged);
  edSW := LenEdit(G, 'Banebredde w', D.Width);
  edSS := LenEdit(G, 'Afstand s', D.Spacing);
  edDOut := LenEdit(G, 'Ydre diameter', D.DOut);
  cbSOz := MakeCombo(G, 'Kobbervægt', OzItems, OzIndex(D.CopperOz), @InputChanged);
  edSF := MakeEngEdit(G, 'Arbejdsfrekvens', 'Hz', D.Freq, @InputChanged);
  edSPlane := LenEdit(G, 'Afstand til jordplan (0 = intet)', D.PlaneDistance);
  edSEr := MakeEngEdit(G, 'eps_r', '', D.Er, @InputChanged);
  MakeInfoLabel(G, 'Induktans: Mohan et al. (1999) modificeret Wheeler (kvadratisk, ' +
    'sekskantet, ottekantet) og current-sheet (cirkulær). Diameter måles over flader. ' +
    'Q fra skin-effekt-modstand; SRF fra kapacitans til jordplan (estimat).');
  Reg('shape', cbShape); Reg('turns', edTurns); Reg('sw', edSW); Reg('ss', edSS);
  Reg('dout', edDOut); Reg('soz', cbSOz); Reg('sf', edSF); Reg('splane', edSPlane); Reg('ser', edSEr);

  Right := TPanel.Create(Self);
  Right.Parent := Tab;
  Right.Align := alClient;
  Right.BevelOuter := bvNone;
  gridSpiral := MakeResGrid(Right, 2, alTop, Px(300));
  PB := TPanel.Create(Self);
  PB.Parent := Right;
  PB.Align := alBottom;
  PB.Height := Px(220);
  PB.BevelOuter := bvNone;
  Spl := TSplitter.Create(Self);
  Spl.Parent := Right;
  Spl.Align := alBottom;
  Spl.Height := Px(5);
  chSL := MakeChart(Self, Right, 'Effektiv induktans', 'Frekvens', 'L_eff [nH]', True);
  sSL := AddLine(chSL, 'L_eff', clIdeal, 2);
  chSQ := MakeChart(Self, PB, 'Kvalitetsfaktor', 'Frekvens', 'Q', True);
  sSQ := AddLine(chSQ, 'Q', clReal, 2);
end;

{ ============================================================ hændelser }

procedure TMod2Frame.UpdateVisibility;
var
  St: TLineStructure;
  Diff: Boolean;

  procedure Show(E: TControl; V: Boolean);
  begin
    if (E <> nil) and (E.Parent <> nil) then E.Parent.Visible := V;
  end;

begin
  if cbStruct = nil then Exit;
  St := TLineStructure(Max(0, cbStruct.ItemIndex));
  Diff := IsDifferential(St);
  Show(edS, St in [lsEdgeMicrostrip, lsEdgeStripline, lsGCPW]);
  Show(edH2, UsesH2(St));
  Show(edH3, St = lsBroadsideStripline);
  Show(edCover, St = lsEmbeddedMicrostrip);
  chkMask.Parent.Visible := IsMicrostripType(St);
  if not chkMask.Parent.Visible then chkMask.Checked := False;
  Show(edMaskT, chkMask.Checked);
  Show(edMaskEr, chkMask.Checked);
  Show(edRq, cbRough.ItemIndex in [Ord(rmHammerstad), Ord(rmGroisse)]);
  Show(edHurR, cbRough.ItemIndex = Ord(rmHuray));
  Show(edHurSR, cbRough.ItemIndex = Ord(rmHuray));
  if edH2.Parent.ControlCount > 0 then
  begin
    if St = lsBroadsideStripline then
      TLabel(edH2.Parent.Controls[0]).Caption := 'H2 (mellem baner)'
    else
      TLabel(edH2.Parent.Controls[0]).Caption := 'H2 (over bane)';
  end;
  if St = lsBroadsideStripline then
    gridZ.Cells[1, 0] := 'Feltløser (auto)'
  else
    gridZ.Cells[1, 0] := 'Lukket formel';
  if Diff then gridZ.Cells[0, 0] := 'Størrelse (differentielt par)'
  else gridZ.Cells[0, 0] := 'Størrelse';
  { strøm }
  Show(edPlaneD, chkPlane.Checked or ((cbMat.ItemIndex >= 0) and
    (cbMat.ItemIndex <= High(BoardMaterials)) and BoardMaterials[cbMat.ItemIndex].IsIMS));
  Show(cbPlaneOz, chkPlane.Checked);
  Show(edIMS, (cbMat.ItemIndex >= 0) and (cbMat.ItemIndex <= High(BoardMaterials)) and
    BoardMaterials[cbMat.ItemIndex].IsIMS);
  Show(edEmis, cbEnv.ItemIndex = Ord(envVacuum));
  RestackGroups(Self);
end;

procedure TMod2Frame.InputChanged(Sender: TObject);
begin
  if FUpdating then Exit;
  if (Sender = cbStruct) or (Sender = chkMask) or (Sender = cbRough) or (Sender = chkPlane) or
     (Sender = cbEnv) then
    UpdateVisibility;
  FSolverValid := False;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TMod2Frame.MaterialChanged(Sender: TObject);
var
  i: Integer;
begin
  i := cbMat.ItemIndex;
  if (not FUpdating) and (i >= 0) and (i <= High(BoardMaterials)) then
  begin
    FUpdating := True;
    edKIn.SetValue(BoardMaterials[i].KIn);
    edKZ.SetValue(BoardMaterials[i].KZ);
    FUpdating := False;
  end;
  UpdateVisibility;
  InputChanged(Sender);
end;

procedure TMod2Frame.UnitChanged(Sender: TObject);
var
  NewScale, V: Double;
  i: Integer;
  U: string;
begin
  if cbUnit.ItemIndex = 1 then NewScale := MilToMeter else NewScale := 1e-3;
  if NewScale = FLenScale then Exit;
  U := LenUnitName;
  FUpdating := True;
  try
    for i := 0 to High(FLenEdits) do
    begin
      V := FLenEdits[i].Value * FLenScale / NewScale;
      FLenEdits[i].UnitStr := U;
      FLenEdits[i].SetValue(V);
      { enhedslabel til højre i rækken }
      if (FLenEdits[i].Parent <> nil) and (FLenEdits[i].Parent.ControlCount > 1) and
         (FLenEdits[i].Parent.Controls[1] is TLabel) then
        TLabel(FLenEdits[i].Parent.Controls[1]).Caption := ' ' + U;
    end;
    FLenScale := NewScale;
  finally
    FUpdating := False;
  end;
  InputChanged(Sender);
end;

procedure TMod2Frame.TimerFired(Sender: TObject);
begin
  FTimer.Enabled := False;
  Recalculate;
end;

procedure TMod2Frame.ResetClick(Sender: TObject);
begin
  ResetToDefaults;
end;

{ ============================================================ beregning }

function TMod2Frame.ReadGeom(out G: TLineGeom; out Msg: string): Boolean;
var
  E: TEngEdit;
  i: Integer;
  AllEdits: array of TEngEdit;
begin
  Result := False;
  Msg := '';
  AllEdits := [edW, edS, edH, edH2, edH3, edT, edCover, edEr, edTanD, edFRef, edSigma,
    edMaskT, edMaskEr, edRq, edHurR, edHurSR];
  for i := 0 to High(AllEdits) do
  begin
    E := AllEdits[i];
    if (E.Parent <> nil) and E.Parent.Visible and not E.Valid then
    begin
      Msg := 'Ugyldig værdi i feltet "' + TLabel(E.Parent.Controls[0]).Caption + '"';
      Exit;
    end;
  end;
  G := DefaultLineGeom;
  G.Structure := TLineStructure(Max(0, cbStruct.ItemIndex));
  G.W := L(edW);
  G.S := L(edS);
  G.H := L(edH);
  G.H2 := L(edH2);
  if G.Structure = lsStripline then G.H2 := G.H;
  G.H3 := L(edH3);
  G.T := edT.Value * 1e-6;
  G.Cover := L(edCover);
  G.Er := edEr.Value;
  G.TanD := edTanD.Value;
  G.FRef := edFRef.Value;
  G.UseDS := chkDS.Checked;
  G.Sigma := edSigma.Value;
  G.MaskOn := chkMask.Parent.Visible and chkMask.Checked;
  G.MaskT := edMaskT.Value * 1e-6;
  G.MaskEr := edMaskEr.Value;
  G.Rough := TRoughModel(Max(0, cbRough.ItemIndex));
  G.Rq := edRq.Value * 1e-6;
  G.HurayR := edHurR.Value * 1e-6;
  G.HuraySR := edHurSR.Value;
  Result := ValidateGeom(G, Msg);
end;

procedure TMod2Frame.Recalculate;
begin
  CalcImpedance;
  CalcLoss;
  CalcTiming;
  CalcCurrent;
  CalcVia;
  CalcSpiral;
end;

procedure TMod2Frame.FillImpedanceGrid;
var
  R, S: TLineResult;
  HasS: Boolean;
  Un: string;
  Sc: Double;

  function Col2(const V: Double; Digits: Integer = 4): string;
  begin
    if HasS then Result := Num(V, Digits) else Result := '';
  end;

  procedure Row(const Name, A, B: string);
  begin
    GridRow(gridZ, [Name, A, B]);
  end;

begin
  GridClear(gridZ);
  if not FGeomOK then
  begin
    Row('Fejl', FRes.Msg, '');
    Exit;
  end;
  R := FRes;
  S := FSolverRes;
  HasS := FSolverValid and S.OK;
  Un := LenUnitName;
  if Un = 'mil' then Sc := 1000 * MilToMeter else Sc := 1e-3;
  if R.Differential then
  begin
    Row('Zdiff [Ω]', Num(R.Zdiff), Col2(S.Zdiff));
    Row('Zcommon [Ω]', Num(R.Zcm), Col2(S.Zcm));
    Row('Z0 odd / even [Ω]', Num(R.Z0o) + ' / ' + Num(R.Z0e),
      IfThenStr(HasS, Num(S.Z0o) + ' / ' + Num(S.Z0e)));
    Row('eps_eff odd / even', Num(R.EpsEffO) + ' / ' + Num(R.EpsEffE),
      IfThenStr(HasS, Num(S.EpsEffO) + ' / ' + Num(S.EpsEffE)));
    Row('Forsinkelse odd [ps/mm]', Num(R.TpdO * 1e12 * 1e-3), Col2(S.TpdO * 1e9));
    Row('Forsinkelse odd [ps/in]', Num(R.TpdO * 1e12 * 0.0254), Col2(S.TpdO * 1e12 * 0.0254));
    Row('Koblingskoefficient Kb', Num(R.Kb), Col2(S.Kb));
    Row('NEXT (mætning) [dB]', Num(20 * Log10(Max(R.Kb, 1e-12)), 3),
      IfThenStr(HasS, Num(20 * Log10(Max(S.Kb, 1e-12)), 3)));
  end
  else
  begin
    Row('Z0 [Ω]', Num(R.Z0), Col2(S.Z0));
    Row('eps_eff', Num(R.EpsEff), Col2(S.EpsEff));
    Row('Forsinkelse [ps/mm]', Num(R.Tpd * 1e9), Col2(S.Tpd * 1e9));
    Row('Forsinkelse [ps/in]', Num(R.Tpd * 1e12 * 0.0254), Col2(S.Tpd * 1e12 * 0.0254));
  end;
  Row('L'' [nH/' + Un + ']', Num(R.Lpul * 1e9 * Sc), Col2(S.Lpul * 1e9 * Sc));
  Row('C'' [pF/' + Un + ']', Num(R.Cpul * 1e12 * Sc), Col2(S.Cpul * 1e12 * Sc));
  Row('Hastighed [% af c]', Num(SpeedPct(R), 4), IfThenStr(HasS, Num(SpeedPct(S), 4)));
  if R.FromSolver then
    Row('Metode', 'Feltløser (ingen lukket formel)', S.Msg)
  else if HasS then
    Row('Afvigelse formel/feltløser', Num(100 * (IfThenFloat(R.Differential, R.Zdiff, R.Z0) /
      IfThenFloat(S.Differential, S.Zdiff, S.Z0) - 1), 3) + ' %', S.Msg)
  else
    Row('2D feltløser', 'Tryk "Kør 2D feltløser"', '');
end;

procedure TMod2Frame.CalcImpedance;
var
  G, GG: TLineGeom;
  Msg: string;
  X, Y: TDoubleDynArray;
  i, N: Integer;
  W0, Wa, Wb: Double;
  R: TLineResult;
begin
  FGeomOK := ReadGeom(G, Msg);
  if not FGeomOK then
  begin
    FRes := Default(TLineResult);
    FRes.Msg := Msg;
    FillImpedanceGrid;
    Status('Modul 2: ' + Msg);
    pbCross.Invalidate;
    Exit;
  end;
  FGeom := G;
  FRes := LineAnalyze(G);
  if not FRes.OK then
  begin
    FGeomOK := False;
    FillImpedanceGrid;
    Status('Modul 2: ' + FRes.Msg);
    pbCross.Invalidate;
    Exit;
  end;
  if FRes.FromSolver then
  begin
    FSolverRes := FRes;
    FSolverValid := True;
  end;
  FillImpedanceGrid;
  pbCross.Invalidate;
  { Z vs bredde }
  if G.Structure = lsBroadsideStripline then N := 9 else N := 41;
  W0 := G.W;
  Wa := W0 / 4;
  Wb := W0 * 4;
  SetLength(X, N);
  SetLength(Y, N);
  GG := G;
  for i := 0 to N - 1 do
  begin
    GG.W := Wa * Power(Wb / Wa, i / (N - 1));
    R := LineAnalyze(GG);
    X[i] := GG.W / FLenScale;
    if not R.OK then Y[i] := NaN
    else if R.Differential then Y[i] := R.Zdiff
    else Y[i] := R.Z0;
  end;
  SetSeriesData(sZW, X, Y);
  if FRes.Differential then
    SetSeriesData(sZWPt, [W0 / FLenScale], [FRes.Zdiff])
  else
    SetSeriesData(sZWPt, [W0 / FLenScale], [FRes.Z0]);
  if FRes.Differential then sZW.Title := 'Zdiff (lukket formel)' else sZW.Title := 'Z0 (lukket formel)';
  chZW.BottomAxis.Title.Caption := 'Banebredde [' + LenUnitName + ']';
  if FRes.Differential then
    Status(Format('Modul 2: Zdiff = %s Ω, Z0o = %s Ω', [Num(FRes.Zdiff), Num(FRes.Z0o)]))
  else
    Status(Format('Modul 2: Z0 = %s Ω, eps_eff = %s', [Num(FRes.Z0), Num(FRes.EpsEff)]));
end;

procedure TMod2Frame.CalcLoss;
var
  X, AC, AD, AT, S21, S11: TDoubleDynArray;
  i, k: Integer;
  Fs: array[0..5] of Double = (100e6, 1e9, 2.5e9, 5e9, 10e9, 20e9);
  Best: Integer;
begin
  sAC.Clear; sAD.Clear; sAT.Clear; sS21.Clear; sS11.Clear;
  GridClear(gridLoss);
  FLoss := nil;
  if not FGeomOK then Exit;
  if not (edLen.Valid and edFMin.Valid and edFMax.Valid and edZref.Valid) then Exit;
  FLoss := LineLossSweep(FGeom, L(edLen), edFMin.Value, edFMax.Value, seLossPts.Value,
    edZref.Value);
  if Length(FLoss) = 0 then Exit;
  SetLength(X, Length(FLoss));
  SetLength(AC, Length(FLoss));
  SetLength(AD, Length(FLoss));
  SetLength(AT, Length(FLoss));
  SetLength(S21, Length(FLoss));
  SetLength(S11, Length(FLoss));
  for i := 0 to High(FLoss) do
  begin
    X[i] := FLoss[i].F;
    AC[i] := FLoss[i].AlphaC * 0.0254;
    AD[i] := FLoss[i].AlphaD * 0.0254;
    AT[i] := AC[i] + AD[i];
    S21[i] := FLoss[i].S21dB;
    S11[i] := FLoss[i].S11dB;
  end;
  SetSeriesData(sAC, X, AC);
  SetSeriesData(sAD, X, AD);
  SetSeriesData(sAT, X, AT);
  SetSeriesData(sS21, X, S21);
  SetSeriesData(sS11, X, S11);
  for k := 0 to High(Fs) do
  begin
    if (Fs[k] < edFMin.Value) or (Fs[k] > edFMax.Value * 1.0001) then Continue;
    Best := 0;
    for i := 1 to High(FLoss) do
      if Abs(Ln(FLoss[i].F / Fs[k])) < Abs(Ln(FLoss[Best].F / Fs[k])) then Best := i;
    GridRow(gridLoss, [Eng(FLoss[Best].F, 'Hz'), Num(FLoss[Best].AlphaC * 0.0254, 4),
      Num(FLoss[Best].AlphaD * 0.0254, 4),
      Num((FLoss[Best].AlphaC + FLoss[Best].AlphaD) * 0.01, 4),
      Num(FLoss[Best].S21dB, 4), Num(FLoss[Best].S11dB, 4), Num(FLoss[Best].EpsEff, 4)]);
  end;
end;

procedure TMod2Frame.CalcTiming;
var
  Un: string;
  Sc, UIv: Double;
begin
  GridClear(gridTiming);
  if not FGeomOK then
  begin
    GridRow(gridTiming, ['Fejl', 'Ugyldig geometri på fanen Impedans']);
    Exit;
  end;
  Un := LenUnitName;
  Sc := FLenScale;
  FWeave := FiberWeaveSkew(FGeom, L(edWLen), edErGlass.Value, edErResin.Value,
    edVgB.Value / 100, edVgG.Value / 100, L(edPitch), edAngle.Value);
  UIv := edUI.Value;
  GridRow(gridTiming, ['FIBER WEAVE SKEW', '']);
  GridRow(gridTiming, ['Lokal eps_r over vindue / bundt', Num(FWeave.ErMin) + ' / ' + Num(FWeave.ErMax)]);
  GridRow(gridTiming, ['eps_eff min / max', Num(FWeave.EffMin) + ' / ' + Num(FWeave.EffMax)]);
  GridRow(gridTiming, ['Forsinkelse min / max [ps/' + Un + ']',
    Num(FWeave.TpdMin * 1e12 * Sc) + ' / ' + Num(FWeave.TpdMax * 1e12 * Sc)]);
  if FRes.Differential then
    GridRow(gridTiming, ['Zdiff ved min / max eps_r [Ω]', Num(FWeave.Z0Min) + ' / ' + Num(FWeave.Z0Max)])
  else
    GridRow(gridTiming, ['Z0 ved min / max eps_r [Ω]', Num(FWeave.Z0Min) + ' / ' + Num(FWeave.Z0Max)]);
  GridRow(gridTiming, ['Skew, 0° routing (værste fald)', Eng(FWeave.SkewFull, 's')]);
  GridRow(gridTiming, ['Skew med routingvinkel', Eng(FWeave.SkewRotated, 's')]);
  if not IsInfinite(FWeave.PeriodAlong) then
    GridRow(gridTiming, ['Bundt-periode langs banen', Num(FWeave.PeriodAlong / Sc) + ' ' + Un]);
  if UIv > 0 then
  begin
    GridRow(gridTiming, ['Skew i % af UI (0° / vinklet)', Num(100 * FWeave.SkewFull / UIv, 3) +
      ' % / ' + Num(100 * FWeave.SkewRotated / UIv, 3) + ' %']);
    GridRow(gridTiming, ['Vurdering', IfThenStr(FWeave.SkewRotated / UIv > 0.2,
      'Over 20 % UI: vinkl routingen, brug spread-glass eller zig-zag',
      IfThenStr(FWeave.SkewRotated / UIv > 0.1, 'Over 10 % UI: overvej vinklet routing',
      'Under 10 % UI'))]);
  end;
  FMeander := MeanderDesign(FGeom, L(edMAdd), L(edMAmp), L(edMGap));
  GridRow(gridTiming, ['', '']);
  GridRow(gridTiming, ['SERPENTINE / MEANDER', '']);
  GridRow(gridTiming, ['Antal U-sving', IntToStr(FMeander.NumU)]);
  GridRow(gridTiming, ['Tilføjet længde', Num(FMeander.AddedLength / Sc) + ' ' + Un]);
  GridRow(gridTiming, ['Tilføjet forsinkelse', Eng(FMeander.AddedDelay, 's')]);
  GridRow(gridTiming, ['Fodaftryk langs routing', Num(FMeander.Footprint / Sc) + ' ' + Un]);
  GridRow(gridTiming, ['Gap / H', Num(FMeander.SpacingRatio, 3) + IfThenStr(FMeander.SpacingRatio < 3,
    '  (under 3: kraftig kobling)', '')]);
  GridRow(gridTiming, ['Koblingskoefficient Kb mellem segmenter', Num(FMeander.Kb, 4)]);
  GridRow(gridTiming, ['Øvre estimat for koblingsfejl i delay', Eng(FMeander.DelayErrorMax, 's')]);
  GridRow(gridTiming, ['Effektiv tilføjet forsinkelse', Eng(FMeander.AddedDelay -
    FMeander.DelayErrorMax, 's') + ' .. ' + Eng(FMeander.AddedDelay, 's')]);
end;

procedure TMod2Frame.CalcCurrent;
var
  P: TTraceThermalInput;
  I, R1, R2: TDoubleDynArray;
  Un: string;
  IMax: Double;
  PW: TTraceThermalInput;
  RLo, RHi: TTraceThermalResult;
begin
  GridClear(gridCur);
  s2152.Clear; s2221.Clear; sOp.Clear;
  P := DefaultTraceThermal;
  P.Current := edI.Value;
  P.Width := L(edTW);
  P.CopperOz := OzChoices[Max(0, cbOz.ItemIndex)];
  P.Internal := cbLayer.ItemIndex = 1;
  P.BoardThickness := L(edBoard);
  P.MaterialIndex := cbMat.ItemIndex;
  P.KIn := edKIn.Value;
  P.KZ := edKZ.Value;
  P.PlanePresent := chkPlane.Checked;
  P.PlaneDistance := L(edPlaneD);
  P.PlaneOz := OzChoices[Max(0, cbPlaneOz.ItemIndex)];
  P.IMSBaseThickness := L(edIMS);
  P.Environment := TEnvironment(Max(0, cbEnv.ItemIndex));
  P.Emissivity := edEmis.Value;
  P.Ambient := edAmb.Value;
  P.Length := L(edTLen);
  P.TargetRise := edTarget.Value;
  P.FuseTime := edFuseT.Value;
  FThermIn := P;
  FTherm := AnalyzeTrace(P);
  Un := LenUnitName;
  if not FTherm.OK then
  begin
    GridRow(gridCur, ['Fejl', FTherm.Msg]);
    Exit;
  end;
  GridRow(gridCur, ['Kobbertykkelse', Num(FTherm.ThicknessM * 1e6) + ' µm']);
  GridRow(gridCur, ['Tværsnit', Num(FTherm.Area * 1e6 * 1e3) + ' ·10⁻³ mm²  (' +
    Num(FTherm.Area / Sqr(Mil)) + ' mil²)']);
  GridRow(gridCur, ['ΔT IPC-2152 basis (Brooks & Adam)', Num(FTherm.RiseBase, 4) + ' °C']);
  GridRow(gridCur, ['Korrektionsfaktor (print/plan/omgivelse)', Num(FTherm.Modifier, 4)]);
  GridRow(gridCur, ['ΔT IPC-2152 korrigeret', Num(FTherm.Rise, 4) + ' °C']);
  GridRow(gridCur, ['ΔT IPC-2221 (sammenligning)', Num(FTherm.Rise2221, 4) + ' °C']);
  GridRow(gridCur, ['Banetemperatur', Num(FTherm.TempFinal, 4) + ' °C']);
  GridRow(gridCur, ['Modstand ved sluttemperatur', Eng(FTherm.Resistance, 'Ω')]);
  GridRow(gridCur, ['Spændingsfald ΔV', Eng(FTherm.VoltageDrop, 'V')]);
  GridRow(gridCur, ['Effekttab I²R', Eng(FTherm.Power, 'W') + '  (' +
    Eng(FTherm.PowerPerLength * 1e-3, 'W') + '/mm)']);
  GridRow(gridCur, ['Bredde for ΔT = ' + Num(P.TargetRise, 3) + ' °C (IPC-2152)',
    Num(FTherm.WidthForTarget / FLenScale) + ' ' + Un]);
  GridRow(gridCur, ['Bredde for ΔT = ' + Num(P.TargetRise, 3) + ' °C (IPC-2221)',
    Num(FTherm.WidthForTarget2221 / FLenScale) + ' ' + Un]);
  GridRow(gridCur, ['Maks. strøm ved aktuel bredde (ΔT-mål)', Num(FTherm.CurrentForTarget, 4) + ' A']);
  GridRow(gridCur, ['Fusing current (Onderdonk, ' + Num(P.FuseTime, 3) + ' s)',
    Num(FTherm.FusingCurrent, 4) + ' A']);
  GridRow(gridCur, ['Varmeovergangstal h', Num(FTherm.HTotal, 3) + ' W/m²K']);
  { fælles worst-case: omgivelsestemperaturen gennemløber T_min..T_max }
  PW := P;
  PW.Ambient := FGlobalWC.TMin;
  RLo := AnalyzeTrace(PW);
  PW.Ambient := FGlobalWC.TMax;
  RHi := AnalyzeTrace(PW);
  if RLo.OK and RHi.OK then
  begin
    GridRow(gridCur, [Format('Worst-case T_A = %s … %s °C (fælles)', [Num(FGlobalWC.TMin, 3),
      Num(FGlobalWC.TMax, 3)]), '']);
    GridRow(gridCur, ['   banetemperatur', Num(RLo.TempFinal, 4) + ' … ' + Num(RHi.TempFinal, 4) + ' °C']);
    GridRow(gridCur, ['   modstand', Eng(RLo.Resistance, 'Ω') + ' … ' + Eng(RHi.Resistance, 'Ω')]);
    GridRow(gridCur, ['   spændingsfald ΔV', Eng(RLo.VoltageDrop, 'V') + ' … ' + Eng(RHi.VoltageDrop, 'V')]);
    GridRow(gridCur, ['   effekttab I²R', Eng(RLo.Power, 'W') + ' … ' + Eng(RHi.Power, 'W')]);
  end;
  IMax := Max(P.Current * 2, FTherm.CurrentForTarget * 1.5);
  TraceRiseCurve(P, IMax, 60, I, R1, R2);
  SetSeriesData(s2152, I, R1);
  SetSeriesData(s2221, I, R2);
  SetSeriesData(sOp, [P.Current], [FTherm.Rise]);
end;

procedure TMod2Frame.CalcVia;
var
  V: TViaInput;
  F, Y: TDoubleDynArray;
  i: Integer;
  Zs, Zin, S21: Complex;
  Beta: Double;
  Un: string;
begin
  GridClear(gridVia);
  sStub.Clear;
  V := DefaultVia;
  V.Drill := L(edDrill);
  V.Pad := L(edPad);
  V.Antipad := L(edAnti);
  V.Length := L(edVLen);
  V.StubLength := L(edStub);
  V.Plating := edPlating.Value * 1e-6;
  V.Er := edVEr.Value;
  V.Fill := TViaFill(Max(0, cbFill.ItemIndex));
  V.Count := seVCount.Value;
  V.Pitch := L(edVPitch);
  V.TraceZ0 := edVZ0.Value;
  V.FMax := edVFMax.Value;
  V.Current := edVI.Value;
  FViaIn := V;
  FVia := AnalyzeVia(V);
  Un := LenUnitName;
  if not FVia.OK then
  begin
    GridRow(gridVia, ['Fejl', FVia.Msg]);
    Exit;
  end;
  GridRow(gridVia, ['Induktans L', Eng(FVia.L, 'H')]);
  GridRow(gridVia, ['Kapacitans C', Eng(FVia.C, 'F')]);
  GridRow(gridVia, ['Via-impedans √(L/C) (TDR)', Num(FVia.Z) + ' Ω']);
  GridRow(gridVia, ['LC-resonans', Eng(FVia.FRes, 'Hz')]);
  GridRow(gridVia, ['Forsinkelse √(LC)', Eng(FVia.Delay, 's')]);
  GridRow(gridVia, ['Stigetidsforringelse T10-90', Eng(FVia.RiseDegrade, 's')]);
  GridRow(gridVia, ['Stub kvartbølge-resonans', Eng(FVia.StubFRes, 'Hz')]);
  GridRow(gridVia, ['Barrel-tværsnit', Num(FVia.BarrelArea * 1e12) + ' µm²']);
  GridRow(gridVia, ['DC-modstand pr. via', Eng(FVia.RDC, 'Ω')]);
  GridRow(gridVia, ['Termisk modstand pr. via', Num(FVia.RTherm) + ' K/W']);
  GridRow(gridVia, ['ΔT ved ' + Num(V.Current, 3) + ' A (konservativ)', Num(FVia.RiseAtCurrent) + ' °C']);
  GridRow(gridVia, ['Maks. strøm for ΔT = 10 °C', Num(FVia.MaxCurrent10K) + ' A']);
  GridRow(gridVia, ['Array: middel gensidig induktans', Eng(FVia.MutualAvg, 'H')]);
  GridRow(gridVia, ['Array: samlet induktans', Eng(FVia.ArrayL, 'H')]);
  GridRow(gridVia, ['Array: termisk modstand', Num(FVia.ArrayRTherm) + ' K/W']);
  GridRow(gridVia, ['Array: DC-modstand', Eng(FVia.ArrayRDC, 'Ω')]);
  GridRow(gridVia, ['Stitching-afstand λ/20 (λ/10)', Num(FVia.StitchSpacing20 / FLenScale) + ' ' + Un +
    '  (' + Num(FVia.StitchSpacing10 / FLenScale) + ' ' + Un + ')']);
  { stub som åben, tabsfri shunt-linje med Z = via-impedans }
  if V.StubLength > 0 then
  begin
    SetLength(F, 300);
    SetLength(Y, 300);
    for i := 0 to 299 do
    begin
      F[i] := 100e6 * Power(Max(FVia.StubFRes * 3, 1e9) / 100e6, i / 299);
      Beta := 2 * Pi * F[i] * Sqrt(V.Er) / 299792458.0;
      Zs := cinit(0, -FVia.Z / Tan(Beta * V.StubLength));   { -jZ cot(bl) }
      if cmod(Zs) < 1e-9 then Zs := cinit(1e-9, 0);
      Zin := Zs;
      S21 := 2 * Zin / (2 * Zin + V.TraceZ0);
      Y[i] := 20 * Log10(Max(cmod(S21), 1e-3));
    end;
    SetSeriesData(sStub, F, Y);
  end;
end;

procedure TMod2Frame.CalcSpiral;
var
  S: TSpiralInput;
  F, Q, Lf: TDoubleDynArray;
  FMax: Double;
  Un: string;
begin
  GridClear(gridSpiral);
  sSL.Clear;
  sSQ.Clear;
  S := DefaultSpiral;
  S.Shape := TSpiralShape(Max(0, cbShape.ItemIndex));
  S.Turns := edTurns.Value;
  S.Width := L(edSW);
  S.Spacing := L(edSS);
  S.DOut := L(edDOut);
  S.CopperOz := OzChoices[Max(0, cbSOz.ItemIndex)];
  S.Freq := edSF.Value;
  S.PlaneDistance := L(edSPlane);
  S.Er := edSEr.Value;
  FSpiralIn := S;
  FSpiral := AnalyzeSpiral(S);
  Un := LenUnitName;
  if not FSpiral.OK then
  begin
    GridRow(gridSpiral, ['Fejl', FSpiral.Msg]);
    Exit;
  end;
  GridRow(gridSpiral, ['Indre diameter', Num(FSpiral.DIn / FLenScale) + ' ' + Un]);
  GridRow(gridSpiral, ['Fyldfaktor ρ', Num(FSpiral.Fill)]);
  GridRow(gridSpiral, ['L (modificeret Wheeler)', Eng(FSpiral.LWheeler, 'H')]);
  GridRow(gridSpiral, ['L (current sheet)', Eng(FSpiral.LSheet, 'H')]);
  GridRow(gridSpiral, ['Banelængde', Num(FSpiral.TraceLength / FLenScale) + ' ' + Un]);
  GridRow(gridSpiral, ['R_DC', Eng(FSpiral.RDC, 'Ω')]);
  GridRow(gridSpiral, ['R_AC ved ' + Eng(S.Freq, 'Hz'), Eng(FSpiral.RAC, 'Ω')]);
  GridRow(gridSpiral, ['Q ved ' + Eng(S.Freq, 'Hz'), Num(FSpiral.Q)]);
  if S.PlaneDistance > 0 then
  begin
    GridRow(gridSpiral, ['Kapacitans til plan', Eng(FSpiral.CPlane, 'F')]);
    GridRow(gridSpiral, ['Selvresonans (SRF, estimat)', Eng(FSpiral.SRF, 'Hz')]);
    FMax := FSpiral.SRF * 0.9;
  end
  else
    FMax := Max(S.Freq * 100, 1e9);
  SpiralQCurve(S, Max(FMax / 1e4, 1e3), FMax, 200, F, Q, Lf);
  SetSeriesData(sSL, F, Lf, 1e9);
  SetSeriesData(sSQ, F, Q);
end;

{ ================================================== feltløser og syntese }

procedure TMod2Frame.SolverClick(Sender: TObject);
var
  G: TLineGeom;
  Msg: string;
begin
  if not ReadGeom(G, Msg) then
  begin
    Status('Modul 2: ' + Msg);
    Exit;
  end;
  Screen.Cursor := crHourGlass;
  try
    FSolverRes := LineAnalyzeSolver(G);
    FSolverValid := FSolverRes.OK;
  finally
    Screen.Cursor := crDefault;
  end;
  FillImpedanceGrid;
  Status('Modul 2: ' + FSolverRes.Msg);
end;

{ Koblet geometri til crosstalk-fanen i Modul 4. Modul 4 dækker kantkoblet
  microstrip og stripline; længden tages fra fanen Tab & S-parametre. }
procedure TMod2Frame.SendXtalkClick(Sender: TObject);
var
  G: TLineGeom;
  Msg: string;
  Data: TJSONObject;
  St: Integer;
begin
  if not ReadGeom(G, Msg) then
  begin
    Status('Modul 2: ' + Msg);
    Exit;
  end;
  case G.Structure of
    lsEdgeMicrostrip: St := 0;
    lsEdgeStripline: St := 1;
  else
    begin
      Status('Modul 2: crosstalk i Modul 4 regner på to kantkoblede baner. Vælg strukturen ' +
        '"Edge-coupled microstrip" eller "Edge-coupled stripline" og skriv afstanden i Gap S.');
      Exit;
    end;
  end;
  Data := TJSONObject.Create;
  try
    Data.Add('kind', 'xtalk');
    Data.Add('struct', St);
    Data.Add('w', G.W);
    Data.Add('s', G.S);
    Data.Add('h', G.H);
    Data.Add('h2', G.H2);
    Data.Add('t', G.T);
    Data.Add('er', G.Er);
    Data.Add('len', L(edLen));
    if SendToModule('mod4_emc', Data) then
      Status(Format('Geometri sendt til Modul 4 (crosstalk): W %s, S %s, H %s, længde %s',
        [Eng(G.W, 'm'), Eng(G.S, 'm'), Eng(G.H, 'm'), Eng(L(edLen), 'm')]))
    else
      Status('Modul 4 blev ikke fundet');
  finally
    Data.Free;
  end;
end;

procedure TMod2Frame.SynthClick(Sender: TObject);
var
  G: TLineGeom;
  Msg: string;
  W: Double;
begin
  if not ReadGeom(G, Msg) then
  begin
    Status('Modul 2: ' + Msg);
    Exit;
  end;
  if not edTargetZ.Valid or (edTargetZ.Value <= 0) then
  begin
    Status('Modul 2: ugyldig mål-impedans');
    Exit;
  end;
  Screen.Cursor := crHourGlass;
  try
    if SynthesizeWidth(G, edTargetZ.Value, W) then
    begin
      edW.SetValue(W / FLenScale);
      Status(Format('Modul 2: bredde for %s Ω = %s %s', [Num(edTargetZ.Value),
        Num(W / FLenScale), LenUnitName]));
      InputChanged(edW);
    end
    else
      Status('Modul 2: mål-impedansen kan ikke nås med denne opbygning (bredde 0.01·H..40·H)');
  finally
    Screen.Cursor := crDefault;
  end;
end;

{ ========================================================= tværsnit }

procedure TMod2Frame.CrossPaint(Sender: TObject);
var
  C: TCanvas;
  P: TFSProblem;
  NL, i: Integer;
  X0, X1, Y1, Sc, Mx, My, YTop, Wd, Ht: Double;
  Cx, Cy: Integer;
  Txt: string;

  function SX(X: Double): Integer;
  begin
    Result := Round(Mx + (X - X0) * Sc);
  end;

  function SY(Y: Double): Integer;
  begin
    Result := Round(My - Y * Sc);
  end;

  procedure FillR(const R: TFSRect; Col: TColor);
  begin
    C.Brush.Color := Col;
    C.Pen.Color := Col;
    C.Rectangle(SX(Max(R.X1, X0)), SY(R.Y2), SX(Min(R.X2, X1)) + 1, SY(R.Y1) + 1);
  end;

begin
  C := pbCross.Canvas;
  C.Brush.Color := clWhite;
  C.FillRect(0, 0, pbCross.Width, pbCross.Height);
  if not FGeomOK then
  begin
    C.Font.Color := clRed;
    C.TextOut(Px(10), Px(10), 'Ugyldig geometri: ' + FRes.Msg);
    Exit;
  end;
  P := LineToFieldProblem(FGeom, FGeom.Er, NL);
  { visningsvindue omkring lederne }
  X0 := Infinity;
  X1 := -Infinity;
  Y1 := 0;
  for i := 0 to High(P.Conductors) do
    if P.Conductors[i].Net > 0 then
    begin
      X0 := Min(X0, P.Conductors[i].R.X1);
      X1 := Max(X1, P.Conductors[i].R.X2);
      Y1 := Max(Y1, P.Conductors[i].R.Y2);
    end;
  if FGeom.Structure in [lsStripline, lsAsymStripline, lsEdgeStripline, lsBroadsideStripline] then
    YTop := P.Height
  else
    YTop := Y1 + FGeom.Cover * Ord(FGeom.Structure = lsEmbeddedMicrostrip) +
      FGeom.MaskT * Ord(FGeom.MaskOn) + FGeom.H * 0.6;
  Wd := X1 - X0;
  X0 := X0 - Max(Wd * 0.6, 2 * FGeom.H);
  X1 := X1 + Max(Wd * 0.6, 2 * FGeom.H);
  Ht := YTop + 0.25 * FGeom.H;
  Sc := Min((pbCross.Width - Px(40)) / (X1 - X0), (pbCross.Height - Px(60)) / Ht);
  Mx := Px(20);
  My := pbCross.Height - Px(12);
  { dielektrika }
  for i := 0 to High(P.Dielectrics) do
    if Abs(P.Dielectrics[i].Er - FGeom.Er) < 1e-9 then
      FillR(P.Dielectrics[i].R, clSubstrate)
    else
      FillR(P.Dielectrics[i].R, clMaskCol);
  { jordplan(er) }
  C.Brush.Color := clGround;
  C.Pen.Color := clGround;
  C.Rectangle(SX(X0), SY(0), SX(X1), SY(0) + Px(6));
  if FGeom.Structure in [lsStripline, lsAsymStripline, lsEdgeStripline, lsBroadsideStripline] then
    C.Rectangle(SX(X0), SY(P.Height) - Px(6), SX(X1), SY(P.Height));
  { ledere }
  for i := 0 to High(P.Conductors) do
    if P.Conductors[i].Net > 0 then
      FillR(P.Conductors[i].R, clCopper)
    else
      FillR(P.Conductors[i].R, clGround);
  { mål }
  C.Brush.Style := bsClear;
  C.Font.Color := clBlack;
  C.Font.Height := -Px(11);
  Cx := SX(X0) + Px(4);
  Cy := Px(4);
  Txt := LineStructureNames[FGeom.Structure] + Format('   W=%s  H=%s  T=%s µm  eps_r=%s',
    [Num(FGeom.W / FLenScale, 4) + ' ' + LenUnitName, Num(FGeom.H / FLenScale, 4) + ' ' + LenUnitName,
     Num(FGeom.T * 1e6, 3), Num(FGeom.Er, 3)]);
  C.TextOut(Cx, Cy, Txt);
  if FRes.Differential then
    Txt := Format('Zdiff = %s Ω   Z0o = %s Ω   Z0e = %s Ω', [Num(FRes.Zdiff), Num(FRes.Z0o), Num(FRes.Z0e)])
  else
    Txt := Format('Z0 = %s Ω   eps_eff = %s', [Num(FRes.Z0), Num(FRes.EpsEff)]);
  C.Font.Style := [fsBold];
  C.TextOut(Cx, Cy + Px(16), Txt);
  C.Font.Style := [];
  C.Brush.Style := bsSolid;
end;

{ =========================================================== tilstand }

function TMod2Frame.SupportsSpice: Boolean;
begin
  Result := FGeomOK;
end;

function TMod2Frame.SupportsBOM: Boolean;
begin
  Result := False;
end;

function TMod2Frame.SupportsCHeader: Boolean;
begin
  Result := True;
end;

procedure TMod2Frame.SaveState(Obj: TJSONObject);
var
  i: Integer;
  C: TControl;
begin
  inherited SaveState(Obj);
  Obj.Add('lengthUnit', cbUnit.ItemIndex);
  for i := 0 to High(FState) do
  begin
    C := FState[i].Ctl;
    if C is TEngEdit then Obj.Add(FState[i].Key, TEngEdit(C).Text)
    else if C is TComboBox then Obj.Add(FState[i].Key, TComboBox(C).ItemIndex)
    else if C is TCheckBox then Obj.Add(FState[i].Key, TCheckBox(C).Checked)
    else if C is TSpinEdit then Obj.Add(FState[i].Key, TSpinEdit(C).Value);
  end;
end;

procedure TMod2Frame.LoadState(Obj: TJSONObject);
var
  i, U: Integer;
  C: TControl;
  K: string;
begin
  if Obj = nil then Exit;
  FUpdating := True;
  try
    U := JSONGetInt(Obj, 'lengthUnit', 0);
    if (U < 0) or (U > 1) then U := 0;
    if U <> cbUnit.ItemIndex then
    begin
      cbUnit.ItemIndex := U;
      FUpdating := False;
      UnitChanged(cbUnit);
      FUpdating := True;
    end;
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
  FSolverValid := False;
  UpdateVisibility;
  Recalculate;
end;

procedure TMod2Frame.ResetToDefaults;
var
  D: TLineGeom;
  T: TTraceThermalInput;
  V: TViaInput;
  S: TSpiralInput;
begin
  FUpdating := True;
  try
    if cbUnit.ItemIndex <> 0 then
    begin
      cbUnit.ItemIndex := 0;
      FUpdating := False;
      UnitChanged(cbUnit);
      FUpdating := True;
    end;
    D := DefaultLineGeom;
    cbStruct.ItemIndex := Ord(D.Structure);
    edW.SetValue(D.W * 1e3); edS.SetValue(D.S * 1e3); edH.SetValue(D.H * 1e3);
    edH2.SetValue(D.H2 * 1e3); edH3.SetValue(D.H3 * 1e3); edT.SetValue(D.T * 1e6);
    edCover.SetValue(D.Cover * 1e3); edEr.SetValue(D.Er); edTanD.SetValue(D.TanD);
    edFRef.SetValue(D.FRef); chkDS.Checked := D.UseDS; edSigma.SetValue(D.Sigma);
    chkMask.Checked := D.MaskOn; edMaskT.SetValue(D.MaskT * 1e6); edMaskEr.SetValue(D.MaskEr);
    cbRough.ItemIndex := Ord(D.Rough); edRq.SetValue(D.Rq * 1e6);
    edHurR.SetValue(D.HurayR * 1e6); edHurSR.SetValue(D.HuraySR); edTargetZ.SetValue(50);
    edLen.SetValue(100); edFMin.SetValue(10e6); edFMax.SetValue(20e9); edZref.SetValue(50);
    seLossPts.Value := 201;
    edWLen.SetValue(100); edErGlass.SetValue(6.1); edErResin.SetValue(3.0);
    edVgB.SetValue(55); edVgG.SetValue(15); edPitch.SetValue(0.5); edAngle.SetValue(0);
    edUI.SetValue(100e-12); edMAdd.SetValue(5); edMAmp.SetValue(1); edMGap.SetValue(0.5);
    T := DefaultTraceThermal;
    edI.SetValue(T.Current); edTW.SetValue(T.Width * 1e3); cbOz.ItemIndex := OzIndex(T.CopperOz);
    cbLayer.ItemIndex := 0; edTLen.SetValue(T.Length * 1e3); edBoard.SetValue(T.BoardThickness * 1e3);
    cbMat.ItemIndex := T.MaterialIndex; edKIn.SetValue(T.KIn); edKZ.SetValue(T.KZ);
    chkPlane.Checked := T.PlanePresent; edPlaneD.SetValue(T.PlaneDistance * 1e3);
    cbPlaneOz.ItemIndex := OzIndex(T.PlaneOz); edIMS.SetValue(T.IMSBaseThickness * 1e3);
    cbEnv.ItemIndex := 0; edEmis.SetValue(T.Emissivity); edAmb.SetValue(T.Ambient);
    edTarget.SetValue(T.TargetRise); edFuseT.SetValue(T.FuseTime);
    V := DefaultVia;
    edDrill.SetValue(V.Drill * 1e3); edPad.SetValue(V.Pad * 1e3); edAnti.SetValue(V.Antipad * 1e3);
    edVLen.SetValue(V.Length * 1e3); edStub.SetValue(V.StubLength * 1e3);
    edPlating.SetValue(V.Plating * 1e6); edVEr.SetValue(V.Er); cbFill.ItemIndex := Ord(V.Fill);
    seVCount.Value := V.Count; edVPitch.SetValue(V.Pitch * 1e3); edVZ0.SetValue(V.TraceZ0);
    edVFMax.SetValue(V.FMax); edVI.SetValue(V.Current);
    S := DefaultSpiral;
    cbShape.ItemIndex := Ord(S.Shape); edTurns.SetValue(S.Turns); edSW.SetValue(S.Width * 1e3);
    edSS.SetValue(S.Spacing * 1e3); edDOut.SetValue(S.DOut * 1e3); cbSOz.ItemIndex := OzIndex(S.CopperOz);
    edSF.SetValue(S.Freq); edSPlane.SetValue(S.PlaneDistance * 1e3); edSEr.SetValue(S.Er);
  finally
    FUpdating := False;
  end;
  FSolverValid := False;
  UpdateVisibility;
  Recalculate;
end;

{ ============================================================= eksport }

procedure TMod2Frame.BuildSpice(N: TSpiceNetlist);
var
  R, Lp, Gp, Cp, Zr, Len, F, FMax, Lambda: Double;
  NSeg: Integer;
begin
  if not FGeomOK then
  begin
    inherited BuildSpice(N);
    Exit;
  end;
  F := FGeom.FRef;
  LineRLGC(FGeom, F, R, Lp, Gp, Cp);
  Len := L(edLen);
  Zr := edZref.Value;
  if FRes.Differential then Zr := Zr / 2;
  FMax := Max(edFMax.Value, F);
  { 20 sektioner pr. bølgelængde ved fmax giver < 1 % fasefejl }
  Lambda := 1.0 / (FMax * Sqrt(Lp * Cp));
  NSeg := Ceil(20.0 * Len / Lambda);
  if NSeg < 10 then NSeg := 10;
  if NSeg > 2000 then NSeg := 2000;
  N.Comment('Modul 2: ' + LineStructureNames[FGeom.Structure]);
  if FRes.Differential then
    N.Comment(Format('Odd-mode ækvivalent: Zdiff = %s ohm, Z0o = %s ohm (Sdd21 = S21 mod Zref/2)',
      [Num(FRes.Zdiff), Num(FRes.Z0o)]))
  else
    N.Comment(Format('Z0 = %s ohm, eps_eff = %s', [Num(FRes.Z0), Num(FRes.EpsEff)]));
  N.Comment(Format('RLGC ved %s (skin-effekt, ruhed og tan d fastfrosset ved denne frekvens)',
    [Eng(F, 'Hz')]));
  N.Comment(Format('Længde %s m modelleret som %d RLGC-sektioner (gyldig op til ca. %s).',
    [FloatToStrDot(Len, 6), NSeg, Eng(FMax, 'Hz')]));
  N.InputSource('V1', 'src', '0', 1e-9, 20e-9);
  N.Resistor('RS', 'src', 'in', Zr, 'kildeimpedans');
  N.Line('X1 in out TLINE');
  N.Resistor('RL', 'out', '0', Zr, 'terminering');
  N.DefineRLGCLine('TLINE', R, Lp, Gp, Cp, Len, NSeg);
  N.ACAnalysis(50, Max(edFMin.Value, 1e6), edFMax.Value);
  N.TranAnalysisCommented(1e-12, 40e-9);
end;

procedure TMod2Frame.BuildCHeader(H: TCHeaderWriter);
begin
  H.Section(ModuleTitle);
  if FGeomOK then
  begin
    H.DefineStr('EE_PCB_STRUCTURE', LineStructureNames[FGeom.Structure]);
    if FRes.Differential then
    begin
      H.DefineFloat('EE_PCB_ZDIFF_OHM', FRes.Zdiff, 'differentiel impedans');
      H.DefineFloat('EE_PCB_Z0_ODD_OHM', FRes.Z0o);
      H.DefineFloat('EE_PCB_Z0_EVEN_OHM', FRes.Z0e);
    end
    else
      H.DefineFloat('EE_PCB_Z0_OHM', FRes.Z0, 'karakteristisk impedans');
    H.DefineFloat('EE_PCB_EPS_EFF', FRes.EpsEff);
    H.DefineFloat('EE_PCB_TPD_PS_PER_MM', FRes.Tpd * 1e9, 'udbredelsesforsinkelse');
    H.DefineFloat('EE_PCB_TRACE_WIDTH_MM', FGeom.W * 1e3);
  end;
  if FTherm.OK then
  begin
    H.DefineFloat('EE_PCB_TRACE_CURRENT_A', FThermIn.Current);
    H.DefineFloat('EE_PCB_TRACE_DT_C', FTherm.Rise, 'IPC-2152 korrigeret temperaturstigning');
    H.DefineFloat('EE_PCB_TRACE_IMAX_A', FTherm.CurrentForTarget, 'maks. strøm ved ΔT-mål');
    H.DefineFloat('EE_PCB_TRACE_R_OHM', FTherm.Resistance);
  end;
  if FVia.OK then
  begin
    H.DefineFloat('EE_PCB_VIA_L_NH', FVia.L * 1e9);
    H.DefineFloat('EE_PCB_VIA_C_PF', FVia.C * 1e12);
    H.DefineFloat('EE_PCB_VIA_RTH_KW', FVia.RTherm, 'termisk modstand pr. via');
  end;
  if FSpiral.OK then
  begin
    H.DefineFloat('EE_PCB_SPIRAL_L_NH', FSpiral.L * 1e9);
    H.DefineFloat('EE_PCB_SPIRAL_Q', FSpiral.Q);
  end;
end;

procedure TMod2Frame.SetGlobalWorstCase(const S: TWCSettings);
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
