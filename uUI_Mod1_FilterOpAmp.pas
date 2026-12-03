{ ============================================================================
  EE-Suite Pro  -  uUI_Mod1_FilterOpAmp.pas
  Modul 1 (brugerflade): Aktiv filtersyntese + op-amp applikationsbibliotek.

  Hele UI'et opbygges programmatisk (ingen .lfm). Beregninger udføres af
  uEngine_Mod1_FilterOpAmp; denne unit står kun for input, visning og plots.

  Faneblade:
    1. Aktiv filtersyntese   – specifikation, realisering, op-amp, Monte Carlo
                               Plots: Bode (gain + fase), group delay,
                               step-respons, pol/nul-diagram, trin/BOM, rapport
    2. Op-amp bibliotek      – 13 applikationer med parametertabel,
                               resultattabel og frekvensplot
  ============================================================================ }
unit uUI_Mod1_FilterOpAmp;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Types, Controls, StdCtrls, ExtCtrls, ComCtrls, Graphics,
  Forms, Grids, Spin, Dialogs, fpjson, uComplex,
  TAGraph, TASeries, TATypes,
  uCore_UnitParser, uCore_ESeries, uCore_DSP, uCore_Export, uCore_WorstCase,
  uEngine_Mod1_FilterOpAmp, uUI_ModuleBase, uCore_CompDB, uUI_CompDB;

type
  TLineSeriesArray = array of TLineSeries;

  TMod1Frame = class(TEEModuleFrame)
  private
    FPages: TPageControl;
    { --- filter input --- }
    FScroll: TScrollBox;
    FCol: TPanel;
    cbResponse, cbApprox, cbTopology, cbNotch, cbLock, cbCSeries: TComboBox;
    seOrder, seMCIter: TSpinEdit;
    edFc, edF0, edBW, edRipple, edStop, edGain, edC, edR, edGBW, edAol, edSR, edVpk: TEngEdit;
    { --- krav / ordensberegning --- }
    edAp, edAs, edKFp, edKFs, edKFp1, edKFp2, edKFs1, edKFs2: TEngEdit;
    cbMargin: TComboBox;
    gridOrder: TStringGrid;
    lblOrder: TLabel;
    chkMask: TCheckBox;
    FGrpSpec, FGrpKrav, FGrpSupply: TGroupBox;
    FLastRsp: TFilterResponse;
    sMaskP1, sMaskP2, sMaskS1, sMaskS2: TLineSeries;
    FOrderReq: TOrderReq;
    FOrderRes: TOrderResultArray;
    FOrderValid: Boolean;
    edRTol, edCTol, edFStart, edFStop, edFs: TEngEdit;
    chkQSort, chkUseGBW, chkGauss, chkAutoRange, chkShowMC: TCheckBox;
    lblRSeries: TLabel;
    { --- filter output --- }
    FPlotPages: TPageControl;
    chMag, chPhase, chGD, chStep, chPZ: TChart;
    sIdealMag, sRealMag, sEnvMin, sEnvMax: TLineSeries;
    sIdealPh, sRealPh, sIdealGD, sRealGD, sIdealStep, sRealStep: TLineSeries;
    sPoles, sZeros, sRealPoles: TLineSeries;
    FMCSeries: TLineSeriesArray;
    { --- forsyning, sving og støj (Etape 13) --- }
    cbSupply, cbVRef: TComboBox;
    edVPos, edVNeg, edVRefOwn, edOHLo, edOHHi, edCMLo, edCMHi: TEngEdit;
    edEn, edIn, edFcEn, edFcIn, edTemp, edNF1, edNF2, edRBias, edFLow: TEngEdit;
    FOpBinder: TCompBinder;
    chkNoiseAuto: TCheckBox;
    gridRobK, gridRobN: TStringGrid;
    chNoise: TChart;
    sNTot, sNR, sNEn, sNIn: TLineSeries;
    FRobust: TFilterRobust;
    FWC: TFilterWC;
    chkMCGlobal: TCheckBox;
    gridSections, gridParts: TStringGrid;
    memoReport: TMemo;
    FTimer: TTimer;
    FDesign: TFilterDesign;
    FHasDesign: Boolean;
    FUpdating: Boolean;
    { --- op-amp bibliotek --- }
    cbApp: TComboBox;
    lblAppDesc: TLabel;
    gridParams, gridResults: TStringGrid;
    chOA: TChart;
    sOA1, sOA2: TLineSeries;
    memoOANotes: TMemo;
    FOAParams: array[TOAApp] of TOAParamArray;
    FOATimer: TTimer;

    procedure BuildFilterTab(Tab: TTabSheet);
    procedure BuildOpAmpTab(Tab: TTabSheet);
    function ReadSpec(out S: TFilterSpec; out Msg: string): Boolean;
    procedure WriteSpec(const S: TFilterSpec);
    function ReadOrderReq(out R: TOrderReq; out Msg: string): Boolean;
    procedure WriteOrderReq(const R: TOrderReq);
    procedure UpdateOrderTable;
    procedure UpdateOrderLabel;
    procedure OrderGridClick(Sender: TObject);
    procedure OrderTransferClick(Sender: TObject);
    procedure UpdateMask(const GMax, YBot: Double);
    procedure UpdateVisibility;
    procedure InputChanged(Sender: TObject);
    procedure TimerFired(Sender: TObject);
    procedure Recalculate(WithMC: Boolean);
    procedure UpdatePlots;
    procedure UpdateMCPlot;
    procedure UpdateGrids;
    procedure UpdateRobust;
    procedure RunMCClick(Sender: TObject);
    procedure SyncMCTol;
    procedure CalcClick(Sender: TObject);
    procedure ResetClick(Sender: TObject);
    { op-amp }
    procedure AppChanged(Sender: TObject);
    procedure LoadParamGrid;
    procedure ParamEditingDone(Sender: TObject);
    procedure ParamSelectCell(Sender: TObject; aCol, aRow: Integer; var CanSelect: Boolean);
    procedure OATimerFired(Sender: TObject);
    procedure ComputeOA;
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
    function ReceiveData(Data: TJSONObject): Boolean; override;
    property Design: TFilterDesign read FDesign;
  end;

implementation

const
  clMaskPass = TColor($00008000);   { mørkegrøn: pasbåndskrav }
  clMaskStop = TColor($00800080);   { lilla: stopbåndskrav }

{ ---------------------------------------------------------------- hjælp -- }

function ResultText(const V: Double; const U: string): string;
begin
  if (U = '%') or (U = 'dB') or (U = '°') or (U = 'dBΩ') or (U = 'LSB') or
     (U = 'V/V') or (U = '') or (U = 'bit') or (U = 'µV RMS') or (U = 'µV pp') or
     (U = 'nA RMS') then
  begin
    if IsInfinite(V) then Result := '∞'
    else if IsNan(V) then Result := '—'
    else Result := FloatToStrDot(V, 5);
    if U <> '' then Result := Result + ' ' + U;
  end
  else
    Result := FormatEng(V, U, 5);
end;

procedure TimeScale(const MaxT: Double; out Scale: Double; out UnitStr: string);
begin
  if MaxT < 1e-6 then begin Scale := 1e9; UnitStr := 'ns'; end
  else if MaxT < 1e-3 then begin Scale := 1e6; UnitStr := 'µs'; end
  else if MaxT < 1 then begin Scale := 1e3; UnitStr := 'ms'; end
  else begin Scale := 1; UnitStr := 's'; end;
end;

procedure QuadRoots(const A2, A1, A0: Double; out R1, R2: Complex; out N: Integer);
var
  D: Double;
begin
  if A2 <> 0 then
  begin
    N := 2;
    D := A1 * A1 - 4 * A2 * A0;
    if D >= 0 then
    begin
      R1 := cinit((-A1 + Sqrt(D)) / (2 * A2), 0);
      R2 := cinit((-A1 - Sqrt(D)) / (2 * A2), 0);
    end
    else
    begin
      R1 := cinit(-A1 / (2 * A2), Sqrt(-D) / (2 * A2));
      R2 := cinit(-A1 / (2 * A2), -Sqrt(-D) / (2 * A2));
    end;
  end
  else if A1 <> 0 then
  begin
    N := 1;
    R1 := cinit(-A0 / A1, 0);
    R2 := R1;
  end
  else
  begin
    N := 0;
    R1 := 0.0;
    R2 := 0.0;
  end;
end;

function MakeGrid(AOwner: TComponent; AParent: TWinControl; const Headers: array of string;
  const Widths: array of Integer): TStringGrid;
var
  i: Integer;
begin
  Result := TStringGrid.Create(AOwner);
  Result.Parent := AParent;
  Result.Align := alClient;
  Result.FixedCols := 0;
  Result.RowCount := 1;
  Result.FixedRows := 1;
  Result.ColCount := Length(Headers);
  Result.DefaultRowHeight := Px(22);
  Result.Options := Result.Options + [goColSizing, goRowSelect, goThumbTracking] - [goRangeSelect];
  for i := 0 to High(Headers) do
  begin
    Result.Cells[i, 0] := Headers[i];
    Result.ColWidths[i] := Px(Widths[i]);
  end;
end;

{ ============================================================ TMod1Frame == }

constructor TMod1Frame.Create(AOwner: TComponent);
var
  T1, T2: TTabSheet;
  A: TOAApp;
begin
  inherited Create(AOwner);
  for A := Low(TOAApp) to High(TOAApp) do
    FOAParams[A] := OAAppDefaultParams(A);
  FPages := TPageControl.Create(Self);
  FPages.Parent := Self;
  FPages.Align := alClient;
  T1 := FPages.AddTabSheet;
  T1.Caption := 'Aktiv filtersyntese';
  T2 := FPages.AddTabSheet;
  T2.Caption := 'Op-amp applikationsbibliotek';
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 300;
  FTimer.OnTimer := @TimerFired;
  FOATimer := TTimer.Create(Self);
  FOATimer.Enabled := False;
  FOATimer.Interval := 250;
  FOATimer.OnTimer := @OATimerFired;
  FUpdating := True;
  BuildFilterTab(T1);
  BuildOpAmpTab(T2);
  FUpdating := False;
  UpdateVisibility;
  FTimer.Enabled := True;
  FOATimer.Enabled := True;
end;

function TMod1Frame.ModuleID: string;
begin
  Result := 'mod1_filter_opamp';
end;

function TMod1Frame.ModuleTitle: string;
begin
  Result := 'Modul 1: Op-Amp & Aktiv Filter-syntese';
end;

procedure TMod1Frame.BuildFilterTab(Tab: TTabSheet);
var
  G: TGroupBox;
  Spl: TSplitter;
  Items: array of string;
  A: TFilterApprox;
  T: TFilterTopology;
  Rsp: TFilterResponse;
  TS: TTabSheet;
  P, PTop: TPanel;
  Spl2: TSplitter;
  BtnPanel: TPanel;
  D: TFilterSpec;
  K: TOrderReq;
  M: TOrderMargin;
begin
  D := DefaultFilterSpec;
  { ---------------- venstre: input ---------------- }
  FCol := MakeScrollColumn(Self, Tab, Px(360), FScroll);

  G := MakeGroup(FCol, 'Filterspecifikation');
  FGrpSpec := G;
  Items := nil;
  SetLength(Items, Ord(High(TFilterResponse)) + 1);
  for Rsp := Low(TFilterResponse) to High(TFilterResponse) do Items[Ord(Rsp)] := ResponseNames[Rsp];
  cbResponse := MakeCombo(G, 'Filtertype', Items, Ord(D.Response), @InputChanged);
  SetLength(Items, Ord(High(TFilterApprox)) + 1);
  for A := Low(TFilterApprox) to High(TFilterApprox) do Items[Ord(A)] := ApproxNames[A];
  cbApprox := MakeCombo(G, 'Approksimation', Items, Ord(D.Approx), @InputChanged);
  seOrder := MakeSpin(G, 'Orden (BP/BS: lige)', 1, 10, D.Order, @InputChanged);
  edFc := MakeEngEdit(G, 'Knækfrekvens f_c', 'Hz', D.Fc, @InputChanged);
  edF0 := MakeEngEdit(G, 'Centerfrekvens f_0', 'Hz', D.F0, @InputChanged);
  edBW := MakeEngEdit(G, 'Båndbredde BW', 'Hz', D.BW, @InputChanged);
  edRipple := MakeEngEdit(G, 'Pasbånd-ripple', 'dB', D.RippleDB, @InputChanged);
  edStop := MakeEngEdit(G, 'Stopbånd-dæmpning', 'dB', D.StopAttenDB, @InputChanged);
  edGain := MakeEngEdit(G, 'Pasbånd-gain', 'dB', D.GainDB, @InputChanged);
  MakeInfoLabel(G, 'f_c = -3 dB for Butterworth/Bessel/Inv. Chebyshev; ripple-kant for ' +
    'Chebyshev/Elliptic. Lige ordens Chebyshev/Elliptic har DC = gain, ripple-toppe over.');

  G := MakeGroup(FCol, 'Krav (tolerance-skema) → nødvendig orden');
  FGrpKrav := G;
  K := DefaultOrderReq;
  MakeInfoLabel(G, 'Angiv kravene til filteret. Programmet finder den mindste orden ' +
    'for hver approksimation og den f_c / f_0 / BW, der opfylder kravene. Filtertypen ' +
    'tages fra feltet ovenfor. Båndpas: f_s1 < f_p1 < f_p2 < f_s2. ' +
    'Båndstop: f_p1 < f_s1 < f_s2 < f_p2.');
  edAp := MakeEngEdit(G, 'A_p (pasbånd, maks.)', 'dB', K.ApDB, @InputChanged);
  edAs := MakeEngEdit(G, 'A_s (stopbånd, min.)', 'dB', K.AsDB, @InputChanged);
  edKFp := MakeEngEdit(G, 'Pasbåndskant f_p', 'Hz', K.Fp, @InputChanged);
  edKFs := MakeEngEdit(G, 'Stopbåndskant f_s', 'Hz', K.Fs, @InputChanged);
  edKFp1 := MakeEngEdit(G, 'Pasbåndskant f_p1', 'Hz', K.Fp1, @InputChanged);
  edKFp2 := MakeEngEdit(G, 'Pasbåndskant f_p2', 'Hz', K.Fp2, @InputChanged);
  edKFs1 := MakeEngEdit(G, 'Stopbåndskant f_s1', 'Hz', K.Fs1, @InputChanged);
  edKFs2 := MakeEngEdit(G, 'Stopbåndskant f_s2', 'Hz', K.Fs2, @InputChanged);
  SetLength(Items, Ord(High(TOrderMargin)) + 1);
  for M := Low(TOrderMargin) to High(TOrderMargin) do Items[Ord(M)] := OrderMarginNames[M];
  cbMargin := MakeCombo(G, 'Overskydende margin', Items, Ord(K.Margin), @InputChanged);
  gridOrder := TStringGrid.Create(Self);
  gridOrder.FixedCols := 0;
  gridOrder.FixedRows := 1;
  gridOrder.RowCount := Ord(High(TFilterApprox)) + 2;
  gridOrder.ColCount := 4;
  gridOrder.DefaultRowHeight := Px(22);
  gridOrder.Options := gridOrder.Options + [goRowSelect] - [goRangeSelect];
  gridOrder.ScrollBars := ssNone;
  gridOrder.Cells[0, 0] := 'Approksimation';
  gridOrder.Cells[1, 0] := 'Orden';
  gridOrder.Cells[2, 0] := 'f_c / f_0';
  gridOrder.Cells[3, 0] := 'A(f_s)';
  gridOrder.ColWidths[0] := Px(126);
  gridOrder.ColWidths[1] := Px(44);
  gridOrder.ColWidths[2] := Px(80);
  gridOrder.ColWidths[3] := Px(68);
  for A := Low(TFilterApprox) to High(TFilterApprox) do
    gridOrder.Cells[0, Ord(A) + 1] := ApproxNames[A];
  gridOrder.OnClick := @OrderGridClick;
  gridOrder.OnDblClick := @OrderTransferClick;
  StackTop(gridOrder, G, Px(22) * (Ord(High(TFilterApprox)) + 2) + Px(6));
  gridOrder.BorderSpacing.Left := Px(4);
  gridOrder.BorderSpacing.Right := Px(4);
  lblOrder := MakeInfoLabel(G, '');
  MakeButton(G, 'Overfør valgt approksimation til design', @OrderTransferClick);
  chkMask := MakeCheck(G, 'Vis tolerance-skema i Bode-plot', True, @InputChanged);

  G := MakeGroup(FCol, 'Realisering');
  SetLength(Items, Ord(High(TFilterTopology)) + 1);
  for T := Low(TFilterTopology) to High(TFilterTopology) do Items[Ord(T)] := TopologyNames[T];
  cbTopology := MakeCombo(G, 'Topologi', Items, Ord(D.Topology), @InputChanged);
  cbNotch := MakeCombo(G, 'Notch-realisering', [NotchRealNames[nrTwinT], NotchRealNames[nrBiquad]],
    Ord(D.NotchReal), @InputChanged);
  cbLock := MakeCombo(G, 'Lås komponent', ['Lås C (C = basisværdi)', 'Lås R (R1 = basisværdi)'],
    Ord(D.LockMode), @InputChanged);
  edC := MakeEngEdit(G, 'C-basisværdi', 'F', D.CBase, @InputChanged);
  edR := MakeEngEdit(G, 'R-basis / gain-R', #$CE#$A9, D.RBase, @InputChanged);
  cbCSeries := MakeCombo(G, 'E-serie for C', ESeriesItems(True), Ord(D.CSeries), @InputChanged);
  lblRSeries := MakeInfoLabel(G, '');
  chkQSort := MakeCheck(G, 'Automatisk Q-sortering (lav Q først)', D.QSort, @InputChanged);

  G := MakeGroup(FCol, 'Op-amp');
  edGBW := MakeEngEdit(G, 'GBW', 'Hz', D.GBW, @InputChanged);
  edAol := MakeEngEdit(G, 'A_OL (DC)', 'dB', D.AolDB, @InputChanged);
  edSR := MakeEngEdit(G, 'Slew rate', 'V/s', D.SlewRate, @InputChanged);
  edVpk := MakeEngEdit(G, 'Indgangsamplitude', 'Vpk', D.SignalVpk, @InputChanged);
  chkUseGBW := MakeCheck(G, 'Medtag GBW/A_OL i realiseret kurve', D.UseGBW, @InputChanged);
  edEn := MakeEngEdit(G, 'Spændingsstøj e_n', 'V/√Hz', D.EnV, @InputChanged);
  edIn := MakeEngEdit(G, 'Strømstøj i_n', 'A/√Hz', D.InA, @InputChanged);
  edFcEn := MakeEngEdit(G, '1/f-hjørne for e_n', 'Hz', D.FcEn, @InputChanged);
  edFcIn := MakeEngEdit(G, '1/f-hjørne for i_n', 'Hz', D.FcIn, @InputChanged);
  FOpBinder := MakeCompButtons(Self, G, ccOpAmp, @InputChanged);
  FOpBinder.Bind('gbw', edGBW); FOpBinder.Bind('aol', edAol); FOpBinder.Bind('sr', edSR);
  FOpBinder.Bind('en', edEn); FOpBinder.Bind('in', edIn); FOpBinder.Bind('fcen', edFcEn);
  FOpBinder.Bind('fcin', edFcIn);

  G := MakeGroup(FCol, 'Forsyning og udgangssving');
  FGrpSupply := G;
  cbSupply := MakeCombo(G, 'Forsyning', [SupplyModeNames[smDual], SupplyModeNames[smSingle]],
    Ord(D.SupplyMode), @InputChanged);
  edVPos := MakeEngEdit(G, 'V+', 'V', D.VPos, @InputChanged);
  edVNeg := MakeEngEdit(G, 'V-', 'V', D.VNeg, @InputChanged);
  cbVRef := MakeCombo(G, 'Signalreference V_ref', [VRefModeNames[vrHalf], VRefModeNames[vrMidSwing],
    VRefModeNames[vrOwn]], Ord(D.VRefMode), @InputChanged);
  edVRefOwn := MakeEngEdit(G, 'Egen V_ref', 'V', D.VRefOwn, @InputChanged);
  edOHLo := MakeEngEdit(G, 'Ud: afstand til V-', 'V', D.OutHeadLo, @InputChanged);
  edOHHi := MakeEngEdit(G, 'Ud: afstand til V+', 'V', D.OutHeadHi, @InputChanged);
  edCMLo := MakeEngEdit(G, 'CM: afstand til V-', 'V', D.CMHeadLo, @InputChanged);
  edCMHi := MakeEngEdit(G, 'CM: afstand til V+', 'V', D.CMHeadHi, @InputChanged);
  FOpBinder.Bind('ohlo', edOHLo); FOpBinder.Bind('ohhi', edOHHi);
  FOpBinder.Bind('cmlo', edCMLo); FOpBinder.Bind('cmhi', edCMHi);
  edRBias := MakeEngEdit(G, 'Bias-/deler-R', #$CE#$A9, D.RBias, @InputChanged);
  edFLow := MakeEngEdit(G, 'Laveste signalfrekvens', 'Hz', D.FLow, @InputChanged);
  MakeInfoLabel(G, 'Ud = udgangens afstand til skinnerne ved den aktuelle last (V_OH/V_OL). ' +
    'CM = indgangens common mode-område. Negativ CM-afstand = indgangen går ud over ' +
    'skinnen (RRI). Indgangsamplituden står i op-amp-gruppen.');

  G := MakeGroup(FCol, 'Støjberegning');
  edTemp := MakeEngEdit(G, 'Temperatur', '°C', D.TempC, @InputChanged);
  chkNoiseAuto := MakeCheck(G, 'Støjbånd = plotområdet', D.NoiseAuto, @InputChanged);
  edNF1 := MakeEngEdit(G, 'Støjbånd f_min', 'Hz', D.NoiseF1, @InputChanged);
  edNF2 := MakeEngEdit(G, 'Støjbånd f_max', 'Hz', D.NoiseF2, @InputChanged);
  MakeInfoLabel(G, 'Støjen beregnes med fysisk op-amp (GBW og A_OL), E-serie-værdier ' +
    'og kilden ved indgangen kortsluttet. Kontrolleret mod ngspice .noise.');

  G := MakeGroup(FCol, 'Monte Carlo toleranceanalyse');
  chkMCGlobal := MakeCheck(G, 'Brug fælles worst-case-indstillinger', True, @InputChanged);
  MakeInfoLabel(G, 'Afkrydset: tolerancen = fælles tolerance + |TK|·ΔT_max (Ctrl+W). ' +
    'Den deterministiske worst-case for gain og f_c står altid i rapporten.');
  edRTol := MakeEngEdit(G, 'R-tolerance', '%', D.RTolPct, @InputChanged);
  edCTol := MakeEngEdit(G, 'C-tolerance', '%', D.CTolPct, @InputChanged);
  seMCIter := MakeSpin(G, 'Iterationer', 10, 5000, D.MCIterations, nil);
  chkGauss := MakeCheck(G, 'Gauss-fordeling (3σ = tolerance)', D.MCGaussian, nil);
  chkShowMC := MakeCheck(G, 'Vis MC-kurver i Bode-plot', True, @InputChanged);
  MakeButton(G, 'Kør Monte Carlo', @RunMCClick);

  G := MakeGroup(FCol, 'Plot og firmware');
  chkAutoRange := MakeCheck(G, 'Automatisk frekvensområde', True, @InputChanged);
  edFStart := MakeEngEdit(G, 'Start-frekvens', 'Hz', D.FStart, @InputChanged);
  edFStop := MakeEngEdit(G, 'Stop-frekvens', 'Hz', D.FStop, @InputChanged);
  edFs := MakeEngEdit(G, 'Samplerate (C-header)', 'Hz', D.SampleRate, @InputChanged);

  BtnPanel := TPanel.Create(Self);
  BtnPanel.BevelOuter := bvNone;
  BtnPanel.AutoSize := True;
  StackTop(BtnPanel, FCol);
  MakeButton(BtnPanel, 'Beregn nu', @CalcClick, alLeft);
  MakeButton(BtnPanel, 'Nulstil modul', @ResetClick, alLeft);

  Spl := TSplitter.Create(Self);
  Spl.Parent := Tab;
  Spl.Align := alLeft;
  Spl.Left := FScroll.Left + FScroll.Width + 1;
  Spl.Width := Px(5);

  { ---------------- højre: plots ---------------- }
  FPlotPages := TPageControl.Create(Self);
  FPlotPages.Parent := Tab;
  FPlotPages.Align := alClient;

  TS := FPlotPages.AddTabSheet;
  TS.Caption := 'Bode';
  P := TPanel.Create(Self);
  P.Parent := TS;
  P.Align := alBottom;
  P.Height := Px(230);
  P.BevelOuter := bvNone;
  Spl2 := TSplitter.Create(Self);
  Spl2.Parent := TS;
  Spl2.Align := alBottom;
  Spl2.Height := Px(5);
  PTop := TPanel.Create(Self);
  PTop.Parent := TS;
  PTop.Align := alClient;
  PTop.BevelOuter := bvNone;
  chMag := MakeChart(Self, PTop, 'Amplituderespons', 'Frekvens', 'Gain [dB]', True);
  chPhase := MakeChart(Self, P, '', 'Frekvens', 'Fase [°]', True);
  sEnvMin := AddLine(chMag, 'MC min/max', clEnvelope, 1, psDash);
  sEnvMax := AddLine(chMag, 'MC max', clEnvelope, 1, psDash, False);
  sIdealMag := AddLine(chMag, 'Ideel', clIdeal, 2);
  sRealMag := AddLine(chMag, 'E-serie realiseret', clReal, 2, psDash);
  { Hovedkurver tegnes over Monte Carlo-kurverne }
  sEnvMin.ZPosition := 5;
  sEnvMax.ZPosition := 5;
  sIdealMag.ZPosition := 10;
  sRealMag.ZPosition := 11;
  sMaskP1 := AddLine(chMag, 'Krav: pasbånd', clMaskPass, 2, psSolid);
  sMaskP2 := AddLine(chMag, 'Krav: pasbånd', clMaskPass, 2, psSolid, False);
  sMaskS1 := AddLine(chMag, 'Krav: stopbånd', clMaskStop, 2, psSolid);
  sMaskS2 := AddLine(chMag, 'Krav: stopbånd', clMaskStop, 2, psSolid, False);
  sMaskP1.ZPosition := 3;
  sMaskP2.ZPosition := 3;
  sMaskS1.ZPosition := 3;
  sMaskS2.ZPosition := 3;
  sIdealPh := AddLine(chPhase, 'Ideel', clIdeal, 2);
  sRealPh := AddLine(chPhase, 'E-serie realiseret', clReal, 2, psDash);

  TS := FPlotPages.AddTabSheet;
  TS.Caption := 'Group delay';
  chGD := MakeChart(Self, TS, 'Group delay  τ = -dφ/dω', 'Frekvens', 'τ', True);
  sIdealGD := AddLine(chGD, 'Ideel', clIdeal, 2);
  sRealGD := AddLine(chGD, 'E-serie realiseret', clReal, 2, psDash);

  TS := FPlotPages.AddTabSheet;
  TS.Caption := 'Step-respons';
  chStep := MakeChart(Self, TS, 'Step-respons (enhedsspring)', 'Tid', 'V_out [V]', False);
  sIdealStep := AddLine(chStep, 'Ideel', clIdeal, 2);
  sRealStep := AddLine(chStep, 'E-serie realiseret', clReal, 2, psDash);

  TS := FPlotPages.AddTabSheet;
  TS.Caption := 'Pol/nul';
  chPZ := MakeChart(Self, TS, 'Pol/nul-diagram (s-plan, i Hz)', 'σ/2π [Hz]', 'jω/2π [Hz]', False);
  sPoles := AddPoints(chPZ, 'Poler (ideel)', clIdeal, psCross);
  sZeros := AddPoints(chPZ, 'Nuller (ideel)', clIdeal, psCircle);
  sRealPoles := AddPoints(chPZ, 'Poler (E-serie)', clReal, psDiagCross);

  TS := FPlotPages.AddTabSheet;
  TS.Caption := 'Trin && komponenter';
  P := TPanel.Create(Self);
  P.Parent := TS;
  P.Align := alTop;
  P.Height := Px(170);
  P.BevelOuter := bvNone;
  gridSections := MakeGrid(Self, P,
    ['Trin', 'Type', 'Kredsløb', 'f0', 'Q', 'K', 'fz', 'Op-amps', 'GBW-krav', 'Peak (kum.)', 'Selvtest', 'Note'],
    [40, 70, 200, 85, 60, 65, 85, 60, 80, 85, 70, 400]);
  Spl2 := TSplitter.Create(Self);
  Spl2.Parent := TS;
  Spl2.Align := alTop;
  Spl2.Top := P.Top + P.Height + 1;
  Spl2.Height := Px(5);
  gridParts := MakeGrid(Self, TS,
    ['Trin', 'Ref.', 'Type', 'Ideel værdi', 'E-serie værdi', 'Afvigelse', 'Funktion', 'Noder'],
    [40, 60, 90, 110, 110, 80, 170, 260]);

  TS := FPlotPages.AddTabSheet;
  TS.Caption := 'Støj && sving';
  P := TPanel.Create(Self);
  P.Parent := TS;
  P.Align := alTop;
  P.Height := Px(250);
  P.BevelOuter := bvNone;
  PTop := TPanel.Create(Self);
  PTop.Parent := P;
  PTop.Align := alLeft;
  PTop.Width := Px(540);
  PTop.BevelOuter := bvNone;
  gridRobK := MakeGrid(Self, PTop, ['Nøgletal', 'Værdi'], [250, 270]);
  gridRobN := MakeGrid(Self, P,
    ['Trin', 'Op-amp', 'Node', 'Maks. gain', 'ved', 'DC-gain', 'Maks. ind'],
    [40, 60, 110, 80, 80, 70, 90]);
  Spl2 := TSplitter.Create(Self);
  Spl2.Parent := TS;
  Spl2.Align := alTop;
  Spl2.Top := P.Top + P.Height + 1;
  Spl2.Height := Px(5);
  chNoise := MakeChart(Self, TS, 'Udgangsstøj (spektraltæthed)', 'Frekvens', 'e_n,ud', True);
  MakeLogY(chNoise, 'V/√Hz');
  sNTot := AddLine(chNoise, 'I alt', clIdeal, 2);
  sNR := AddLine(chNoise, 'Modstande', TColor($00A000), 1, psDash);
  sNEn := AddLine(chNoise, 'Op-amp e_n', TColor($0080FF), 1, psDash);
  sNIn := AddLine(chNoise, 'Op-amp i_n', TColor($C000C0), 1, psDot);

  TS := FPlotPages.AddTabSheet;
  TS.Caption := 'Rapport';
  memoReport := TMemo.Create(Self);
  memoReport.Parent := TS;
  memoReport.Align := alClient;
  memoReport.ReadOnly := True;
  memoReport.ScrollBars := ssBoth;
  memoReport.WordWrap := False;
  memoReport.Font.Name := 'Monospace';
  {$IFDEF WINDOWS}
  memoReport.Font.Name := 'Consolas';
  {$ENDIF}
end;

procedure TMod1Frame.BuildOpAmpTab(Tab: TTabSheet);
var
  PL, PR, P: TPanel;
  Spl, Spl2: TSplitter;
  Items: array of string;
  A: TOAApp;
begin
  PL := TPanel.Create(Self);
  PL.Parent := Tab;
  PL.Align := alLeft;
  PL.Width := Px(440);
  PL.BevelOuter := bvNone;
  Items := nil;
  SetLength(Items, Ord(High(TOAApp)) + 1);
  for A := Low(TOAApp) to High(TOAApp) do Items[Ord(A)] := OAAppNames[A];
  cbApp := MakeCombo(PL, 'Applikation', Items, 0, @AppChanged);
  lblAppDesc := MakeInfoLabel(PL, '');
  lblAppDesc.Font.Color := clWindowText;
  gridParams := MakeGrid(Self, PL, ['Parameter', 'Værdi', 'Enhed'], [230, 110, 70]);
  gridParams.Options := gridParams.Options - [goRowSelect] + [goEditing, goAlwaysShowEditor];
  gridParams.OnEditingDone := @ParamEditingDone;
  gridParams.OnSelectCell := @ParamSelectCell;
  P := TPanel.Create(Self);
  P.Parent := PL;
  P.Align := alBottom;
  P.Height := Px(90);
  P.BevelOuter := bvNone;
  memoOANotes := TMemo.Create(Self);
  memoOANotes.Parent := P;
  memoOANotes.Align := alClient;
  memoOANotes.ReadOnly := True;
  memoOANotes.WordWrap := True;
  memoOANotes.ScrollBars := ssAutoVertical;

  Spl := TSplitter.Create(Self);
  Spl.Parent := Tab;
  Spl.Align := alLeft;
  Spl.Left := PL.Left + PL.Width + 1;
  Spl.Width := Px(5);

  PR := TPanel.Create(Self);
  PR.Parent := Tab;
  PR.Align := alClient;
  PR.BevelOuter := bvNone;
  P := TPanel.Create(Self);
  P.Parent := PR;
  P.Align := alBottom;
  P.Height := Px(300);
  P.BevelOuter := bvNone;
  Spl2 := TSplitter.Create(Self);
  Spl2.Parent := PR;
  Spl2.Align := alBottom;
  Spl2.Height := Px(5);
  gridResults := MakeGrid(Self, PR, ['Resultat', 'Værdi', 'Note'], [330, 150, 300]);
  chOA := MakeChart(Self, P, '', 'Frekvens', '', True);
  sOA1 := AddLine(chOA, 'Kurve 1', clIdeal, 2);
  sOA2 := AddLine(chOA, 'Kurve 2', clReal, 2, psDash);
  LoadParamGrid;
end;

{ --------------------------------------------------------- spec <-> UI -- }

function TMod1Frame.ReadSpec(out S: TFilterSpec; out Msg: string): Boolean;
var
  Eds: array of TEngEdit;
  i: Integer;
  Fr: Double;
begin
  Result := False;
  Msg := '';
  SyncMCTol;
  Eds := [edFc, edF0, edBW, edRipple, edStop, edGain, edC, edR, edGBW, edAol, edSR, edVpk,
    edRTol, edCTol, edFStart, edFStop, edFs, edVPos, edVNeg, edVRefOwn, edOHLo, edOHHi,
    edCMLo, edCMHi, edEn, edIn, edFcEn, edFcIn, edTemp, edNF1, edNF2, edRBias, edFLow];
  for i := 0 to High(Eds) do
    if not Eds[i].Valid then
    begin
      Msg := 'Ugyldig indtastning: ' + Eds[i].Text;
      Exit;
    end;
  S := DefaultFilterSpec;
  S.Response := TFilterResponse(Max(0, cbResponse.ItemIndex));
  S.Approx := TFilterApprox(Max(0, cbApprox.ItemIndex));
  S.Order := seOrder.Value;
  S.Fc := edFc.Value;
  S.F0 := edF0.Value;
  S.BW := edBW.Value;
  S.RippleDB := edRipple.Value;
  S.StopAttenDB := edStop.Value;
  S.GainDB := edGain.Value;
  S.Topology := TFilterTopology(Max(0, cbTopology.ItemIndex));
  S.NotchReal := TNotchRealization(Max(0, cbNotch.ItemIndex));
  S.LockMode := TLockMode(Max(0, cbLock.ItemIndex));
  S.CBase := edC.Value;
  S.RBase := edR.Value;
  S.RSeries := FGlobalSeries;
  S.CSeries := TESeries(Max(0, cbCSeries.ItemIndex));
  S.RTolPct := edRTol.Value;
  S.CTolPct := edCTol.Value;
  S.QSort := chkQSort.Checked;
  S.GBW := edGBW.Value;
  S.AolDB := edAol.Value;
  S.SlewRate := edSR.Value;
  S.SignalVpk := edVpk.Value;
  S.UseGBW := chkUseGBW.Checked;
  S.MCIterations := seMCIter.Value;
  S.MCGaussian := chkGauss.Checked;
  S.SampleRate := edFs.Value;
  S.NPoints := 400;
  S.SupplyMode := TSupplyMode(Max(0, cbSupply.ItemIndex));
  S.VPos := edVPos.Value;
  if S.SupplyMode = smSingle then S.VNeg := 0 else S.VNeg := edVNeg.Value;
  S.VRefMode := TVRefMode(Max(0, cbVRef.ItemIndex));
  S.VRefOwn := edVRefOwn.Value;
  S.OutHeadLo := edOHLo.Value;
  S.OutHeadHi := edOHHi.Value;
  S.CMHeadLo := edCMLo.Value;
  S.CMHeadHi := edCMHi.Value;
  S.EnV := edEn.Value;
  S.InA := edIn.Value;
  S.FcEn := edFcEn.Value;
  S.FcIn := edFcIn.Value;
  S.TempC := edTemp.Value;
  S.NoiseAuto := chkNoiseAuto.Checked;
  S.NoiseF1 := edNF1.Value;
  S.NoiseF2 := edNF2.Value;
  S.RBias := edRBias.Value;
  S.FLow := edFLow.Value;
  if chkAutoRange.Checked then
  begin
    if S.Response in [frLowPass, frHighPass] then Fr := S.Fc else Fr := S.F0;
    S.FStart := Fr / 100;
    S.FStop := Fr * 100;
  end
  else
  begin
    S.FStart := edFStart.Value;
    S.FStop := edFStop.Value;
  end;
  Result := ValidateSpec(S, Msg);
end;

procedure TMod1Frame.WriteSpec(const S: TFilterSpec);
begin
  FUpdating := True;
  try
    cbResponse.ItemIndex := Ord(S.Response);
    cbApprox.ItemIndex := Ord(S.Approx);
    seOrder.Value := S.Order;
    edFc.SetValue(S.Fc);
    edF0.SetValue(S.F0);
    edBW.SetValue(S.BW);
    edRipple.SetValue(S.RippleDB);
    edStop.SetValue(S.StopAttenDB);
    edGain.SetValue(S.GainDB);
    cbTopology.ItemIndex := Ord(S.Topology);
    cbNotch.ItemIndex := Ord(S.NotchReal);
    cbLock.ItemIndex := Ord(S.LockMode);
    edC.SetValue(S.CBase);
    edR.SetValue(S.RBase);
    cbCSeries.ItemIndex := Ord(S.CSeries);
    edRTol.SetValue(S.RTolPct);
    edCTol.SetValue(S.CTolPct);
    chkQSort.Checked := S.QSort;
    edGBW.SetValue(S.GBW);
    edAol.SetValue(S.AolDB);
    edSR.SetValue(S.SlewRate);
    edVpk.SetValue(S.SignalVpk);
    chkUseGBW.Checked := S.UseGBW;
    seMCIter.Value := S.MCIterations;
    chkGauss.Checked := S.MCGaussian;
    edFStart.SetValue(S.FStart);
    edFStop.SetValue(S.FStop);
    edFs.SetValue(S.SampleRate);
    cbSupply.ItemIndex := Ord(S.SupplyMode);
    edVPos.SetValue(S.VPos);
    if S.SupplyMode = smDual then edVNeg.SetValue(S.VNeg)
    else if edVNeg.Value >= 0 then edVNeg.SetValue(-S.VPos);
    cbVRef.ItemIndex := Ord(S.VRefMode);
    edVRefOwn.SetValue(S.VRefOwn);
    edOHLo.SetValue(S.OutHeadLo);
    edOHHi.SetValue(S.OutHeadHi);
    edCMLo.SetValue(S.CMHeadLo);
    edCMHi.SetValue(S.CMHeadHi);
    edEn.SetValue(S.EnV);
    edIn.SetValue(S.InA);
    edFcEn.SetValue(S.FcEn);
    edFcIn.SetValue(S.FcIn);
    edTemp.SetValue(S.TempC);
    chkNoiseAuto.Checked := S.NoiseAuto;
    edNF1.SetValue(S.NoiseF1);
    edNF2.SetValue(S.NoiseF2);
    edRBias.SetValue(S.RBias);
    edFLow.SetValue(S.FLow);
    FLastRsp := S.Response;
  finally
    FUpdating := False;
  end;
  UpdateVisibility;
end;

{ ------------------------------------------------- krav / ordensberegning -- }

function TMod1Frame.ReadOrderReq(out R: TOrderReq; out Msg: string): Boolean;
var
  Eds: array of TEngEdit;
  i: Integer;
begin
  Result := False;
  Msg := '';
  R := DefaultOrderReq;
  Eds := [edAp, edAs, edKFp, edKFs, edKFp1, edKFp2, edKFs1, edKFs2];
  for i := 0 to High(Eds) do
    if Eds[i].Parent.Visible and not Eds[i].Valid then
    begin
      Msg := 'Ugyldig indtastning: ' + Eds[i].Text;
      Exit;
    end;
  R.Response := TFilterResponse(Max(0, cbResponse.ItemIndex));
  R.ApDB := edAp.Value;
  R.AsDB := edAs.Value;
  R.Fp := edKFp.Value;
  R.Fs := edKFs.Value;
  R.Fp1 := edKFp1.Value;
  R.Fp2 := edKFp2.Value;
  R.Fs1 := edKFs1.Value;
  R.Fs2 := edKFs2.Value;
  R.Margin := TOrderMargin(Max(0, cbMargin.ItemIndex));
  Result := ValidateOrderReq(R, Msg);
end;

procedure TMod1Frame.WriteOrderReq(const R: TOrderReq);
begin
  FUpdating := True;
  try
    edAp.SetValue(R.ApDB);
    edAs.SetValue(R.AsDB);
    edKFp.SetValue(R.Fp);
    edKFs.SetValue(R.Fs);
    edKFp1.SetValue(R.Fp1);
    edKFp2.SetValue(R.Fp2);
    edKFs1.SetValue(R.Fs1);
    edKFs2.SetValue(R.Fs2);
    cbMargin.ItemIndex := Ord(R.Margin);
  finally
    FUpdating := False;
  end;
end;

procedure TMod1Frame.UpdateOrderTable;
var
  Msg: string;
  A: TFilterApprox;
  Res: TOrderResult;
  r: Integer;
begin
  FOrderValid := ReadOrderReq(FOrderReq, Msg);
  for A := Low(TFilterApprox) to High(TFilterApprox) do
  begin
    r := Ord(A) + 1;
    gridOrder.Cells[1, r] := '';
    gridOrder.Cells[2, r] := '';
    gridOrder.Cells[3, r] := '';
  end;
  if not FOrderValid then
  begin
    lblOrder.Caption := 'Krav: ' + Msg;
    lblOrder.Font.Color := clRed;
    Exit;
  end;
  FOrderRes := EstimateAllOrders(FOrderReq);
  for A := Low(TFilterApprox) to High(TFilterApprox) do
  begin
    Res := FOrderRes[A];
    r := Ord(A) + 1;
    if not Res.Feasible then
    begin
      gridOrder.Cells[1, r] := '> 10';
      gridOrder.Cells[2, r] := '—';
      gridOrder.Cells[3, r] := '—';
      Continue;
    end;
    gridOrder.Cells[1, r] := IntToStr(Res.Order);
    if FOrderReq.Response in [frLowPass, frHighPass] then
      gridOrder.Cells[2, r] := FormatEng(Res.Fc, 'Hz')
    else
      gridOrder.Cells[2, r] := FormatEng(Res.F0, 'Hz');
    gridOrder.Cells[3, r] := FloatToFixDot(Res.AttFs, 1) + ' dB';
  end;
  { markér den approksimation, der er valgt i designet }
  gridOrder.Row := Max(0, cbApprox.ItemIndex) + 1;
  UpdateOrderLabel;
end;

procedure TMod1Frame.UpdateOrderLabel;
var
  A: TFilterApprox;
  Res: TOrderResult;
  T: string;
begin
  lblOrder.Font.Color := clDefault;
  if not FOrderValid then Exit;
  A := TFilterApprox(EnsureRange(gridOrder.Row - 1, 0, Ord(High(TFilterApprox))));
  Res := FOrderRes[A];
  if not Res.Feasible then
  begin
    lblOrder.Caption := ApproxNames[A] + ': ' + Res.Msg + '.';
    lblOrder.Font.Color := clRed;
    Exit;
  end;
  if IsNan(Res.NExact) then
    T := Format('%s: orden %d (fundet numerisk).', [ApproxNames[A], Res.Order])
  else if FOrderReq.Response in [frBandPass, frBandStop] then
    T := Format('%s: orden %d (teoretisk %s = 2 x %s).',
      [ApproxNames[A], Res.Order, FloatToStrDot(2 * Res.NExact, 3), FloatToStrDot(Res.NExact, 3)])
  else
    T := Format('%s: orden %d (teoretisk N = %s).',
      [ApproxNames[A], Res.Order, FloatToStrDot(Res.NExact, 3)]);
  if FOrderReq.Response in [frLowPass, frHighPass] then
    T := T + ' f_c = ' + FormatEng(Res.Fc, 'Hz') + '.'
  else
    T := T + ' f_0 = ' + FormatEng(Res.F0, 'Hz') + ', BW = ' + FormatEng(Res.BW, 'Hz') + '.';
  T := T + Format(' Opnået: %s dB ved pasbåndskanten, %s dB ved stopbåndskanten.',
    [FloatToFixDot(Res.AttFp, 2), FloatToFixDot(Res.AttFs, 1)]);
  if A = faBessel then
    T := T + ' Bessel giver lineær fase, men kræver høj orden.';
  T := T + ' Dobbeltklik eller tryk på knappen for at overføre.';
  lblOrder.Caption := T;
end;

procedure TMod1Frame.OrderGridClick(Sender: TObject);
begin
  UpdateOrderLabel;
end;

procedure TMod1Frame.OrderTransferClick(Sender: TObject);
var
  A: TFilterApprox;
  Res: TOrderResult;
begin
  { valgt række læses før tabellen genberegnes (den markerer designets approksimation) }
  A := TFilterApprox(EnsureRange(gridOrder.Row - 1, 0, Ord(High(TFilterApprox))));
  UpdateOrderTable;
  if not FOrderValid then
  begin
    Status('Modul 1: kravene er ugyldige – intet overført');
    Exit;
  end;
  Res := FOrderRes[A];
  if not Res.Feasible then
  begin
    Status('Modul 1: ' + ApproxNames[A] + ' kan ikke opfylde kravene med orden ≤ 10');
    Exit;
  end;
  FUpdating := True;
  try
    cbApprox.ItemIndex := Ord(A);
    seOrder.Value := Res.Order;
    if FOrderReq.Response in [frLowPass, frHighPass] then
      edFc.SetValue(Res.Fc)
    else
    begin
      edF0.SetValue(Res.F0);
      edBW.SetValue(Res.BW);
    end;
    edRipple.SetValue(FOrderReq.ApDB);
    edStop.SetValue(FOrderReq.AsDB);
  finally
    FUpdating := False;
  end;
  UpdateVisibility;
  Recalculate(False);
  gridOrder.Row := Ord(A) + 1;
  UpdateOrderLabel;
  Status(Format('Modul 1: overført %s orden %d fra kravene', [ApproxNames[A], Res.Order]));
end;

{ Krav fra et andet modul (Modul 7: anti-aliasing). Data:
    kind = 'orderreq', req = tolerance-skema (OrderReqToJSON),
    approx = valgt approksimation, transfer = overfør straks til designet }
function TMod1Frame.ReceiveData(Data: TJSONObject): Boolean;
var
  R: TOrderReq;
  Obj: TJSONObject;
  A: Integer;
begin
  Result := False;
  if (Data = nil) or (JSONGetStr(Data, 'kind', '') <> 'orderreq') then Exit;
  Obj := JSONGetObject(Data, 'req');
  if Obj = nil then Exit;
  R := OrderReqFromJSON(Obj);
  A := EnsureRange(JSONGetInt(Data, 'approx', Ord(faButterworth)), 0, Ord(High(TFilterApprox)));
  FUpdating := True;
  try
    cbResponse.ItemIndex := Ord(R.Response);
    FLastRsp := R.Response;
  finally
    FUpdating := False;
  end;
  WriteOrderReq(R);
  FPages.ActivePageIndex := 0;
  UpdateVisibility;
  UpdateOrderTable;
  gridOrder.Row := A + 1;
  if JSONGetBool(Data, 'transfer', False) then
    OrderTransferClick(nil)
  else
  begin
    Recalculate(False);
    gridOrder.Row := A + 1;
    UpdateOrderLabel;
  end;
  Result := True;
end;

procedure TMod1Frame.UpdateMask(const GMax, YBot: Double);
var
  F1, F2, YB, YT, LP, LS: Double;
  R: TOrderReq;

  procedure Pt(S: TLineSeries; const F, Y: Double);
  begin
    S.AddXY(EnsureRange(F, F1, F2), Y);
  end;

begin
  sMaskP1.Clear;
  sMaskP2.Clear;
  sMaskS1.Clear;
  sMaskS2.Clear;
  sMaskP1.Active := chkMask.Checked and FOrderValid;
  sMaskS1.Active := sMaskP1.Active;
  sMaskP2.Active := sMaskP1.Active;
  sMaskS2.Active := sMaskP1.Active;
  if not sMaskP1.Active then Exit;
  R := FOrderReq;
  if (R.Response <> FDesign.Spec.Response) or (Length(FDesign.Freq) = 0) then Exit;
  F1 := FDesign.Freq[0];
  F2 := FDesign.Freq[High(FDesign.Freq)];
  LP := GMax - R.ApDB;
  LS := GMax - R.AsDB;
  YB := Max(YBot, LS - 30);
  YT := GMax + 5;
  case R.Response of
    frLowPass:
      begin
        Pt(sMaskP1, F1, LP); Pt(sMaskP1, R.Fp, LP); Pt(sMaskP1, R.Fp, YB);
        Pt(sMaskS1, R.Fs, YT); Pt(sMaskS1, R.Fs, LS); Pt(sMaskS1, F2, LS);
      end;
    frHighPass:
      begin
        Pt(sMaskP1, R.Fp, YB); Pt(sMaskP1, R.Fp, LP); Pt(sMaskP1, F2, LP);
        Pt(sMaskS1, F1, LS); Pt(sMaskS1, R.Fs, LS); Pt(sMaskS1, R.Fs, YT);
      end;
    frBandPass:
      begin
        Pt(sMaskP1, R.Fp1, YB); Pt(sMaskP1, R.Fp1, LP);
        Pt(sMaskP1, R.Fp2, LP); Pt(sMaskP1, R.Fp2, YB);
        Pt(sMaskS1, F1, LS); Pt(sMaskS1, R.Fs1, LS); Pt(sMaskS1, R.Fs1, YT);
        Pt(sMaskS2, R.Fs2, YT); Pt(sMaskS2, R.Fs2, LS); Pt(sMaskS2, F2, LS);
      end;
    frBandStop:
      begin
        Pt(sMaskP1, F1, LP); Pt(sMaskP1, R.Fp1, LP); Pt(sMaskP1, R.Fp1, YB);
        Pt(sMaskP2, R.Fp2, YB); Pt(sMaskP2, R.Fp2, LP); Pt(sMaskP2, F2, LP);
        Pt(sMaskS1, R.Fs1, YT); Pt(sMaskS1, R.Fs1, LS);
        Pt(sMaskS1, R.Fs2, LS); Pt(sMaskS1, R.Fs2, YT);
      end;
  end;
end;

procedure TMod1Frame.UpdateVisibility;
var
  Rsp: TFilterResponse;
  Apx: TFilterApprox;
begin
  Rsp := TFilterResponse(Max(0, cbResponse.ItemIndex));
  Apx := TFilterApprox(Max(0, cbApprox.ItemIndex));
  edFc.Parent.Visible := Rsp in [frLowPass, frHighPass];
  edF0.Parent.Visible := Rsp in [frBandPass, frBandStop];
  edBW.Parent.Visible := Rsp in [frBandPass, frBandStop];
  edRipple.Parent.Visible := Apx in [faChebyshev, faElliptic];
  edKFp.Parent.Visible := Rsp in [frLowPass, frHighPass];
  edKFs.Parent.Visible := Rsp in [frLowPass, frHighPass];
  edKFp1.Parent.Visible := Rsp in [frBandPass, frBandStop];
  edKFp2.Parent.Visible := Rsp in [frBandPass, frBandStop];
  edKFs1.Parent.Visible := Rsp in [frBandPass, frBandStop];
  edKFs2.Parent.Visible := Rsp in [frBandPass, frBandStop];
  edStop.Parent.Visible := Apx in [faInvChebyshev, faElliptic];
  cbNotch.Parent.Visible := Rsp = frBandStop;
  edVNeg.Parent.Visible := cbSupply.ItemIndex = Ord(smDual);
  cbVRef.Parent.Visible := cbSupply.ItemIndex = Ord(smSingle);
  edVRefOwn.Parent.Visible := (cbSupply.ItemIndex = Ord(smSingle)) and (cbVRef.ItemIndex = Ord(vrOwn));
  edRBias.Parent.Visible := cbSupply.ItemIndex = Ord(smSingle);
  edFLow.Parent.Visible := cbSupply.ItemIndex = Ord(smSingle);
  edNF1.Enabled := not chkNoiseAuto.Checked;
  edNF2.Enabled := not chkNoiseAuto.Checked;
  edFStart.Enabled := not chkAutoRange.Checked;
  edFStop.Enabled := not chkAutoRange.Checked;
  if Rsp in [frBandPass, frBandStop] then
  begin
    seOrder.Increment := 2;
    if Odd(seOrder.Value) then seOrder.Value := Min(10, seOrder.Value + 1);
  end
  else
    seOrder.Increment := 1;
  lblRSeries.Caption := 'Modstande afrundes til global E-serie fra værktøjslinjen: ' +
    ESeriesNames[FGlobalSeries] + '.';
  RestackGroups(FGrpSpec);
  RestackGroups(FGrpKrav);
  RestackGroups(FGrpSupply);
end;

{ ----------------------------------------------------------- beregning -- }

procedure TMod1Frame.InputChanged(Sender: TObject);
var
  NewRsp: TFilterResponse;
  V1, V2: Double;
begin
  if FUpdating then Exit;
  if Sender = cbResponse then
  begin
    { BP <-> BS: kanterne bytter rolle (BP: f_s1 < f_p1 < f_p2 < f_s2,
      BS: f_p1 < f_s1 < f_s2 < f_p2), så pas- og stopkanter ombyttes }
    NewRsp := TFilterResponse(Max(0, cbResponse.ItemIndex));
    if (FLastRsp in [frBandPass, frBandStop]) and (NewRsp in [frBandPass, frBandStop]) and
      (NewRsp <> FLastRsp) and edKFp1.TryValue(V1) and edKFs1.TryValue(V2) then
    begin
      FUpdating := True;
      edKFp1.SetValue(V2);
      edKFs1.SetValue(V1);
      if edKFp2.TryValue(V1) and edKFs2.TryValue(V2) then
      begin
        edKFp2.SetValue(V2);
        edKFs2.SetValue(V1);
      end;
      FUpdating := False;
    end;
    FLastRsp := NewRsp;
  end;
  UpdateVisibility;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TMod1Frame.TimerFired(Sender: TObject);
begin
  FTimer.Enabled := False;
  Recalculate(False);
end;

procedure TMod1Frame.SyncMCTol;
var
  Old: Boolean;
begin
  edRTol.Enabled := not chkMCGlobal.Checked;
  edCTol.Enabled := not chkMCGlobal.Checked;
  if not chkMCGlobal.Checked then Exit;
  Old := FUpdating;
  FUpdating := True;
  try
    edRTol.SetValue(FGlobalWC.RTolPct + Abs(FGlobalWC.RTCppm) * 1e-4 * WCMaxDT(FGlobalWC));
    edCTol.SetValue(FGlobalWC.CTolPct + Abs(FGlobalWC.CTCppm) * 1e-4 * WCMaxDT(FGlobalWC));
  finally
    FUpdating := Old;
  end;
end;

procedure TMod1Frame.CalcClick(Sender: TObject);
begin
  Recalculate(False);
end;

procedure TMod1Frame.RunMCClick(Sender: TObject);
begin
  Recalculate(True);
end;

procedure TMod1Frame.ResetClick(Sender: TObject);
begin
  ResetToDefaults;
end;

procedure TMod1Frame.ResetToDefaults;
var
  A: TOAApp;
begin
  for A := Low(TOAApp) to High(TOAApp) do
    FOAParams[A] := OAAppDefaultParams(A);
  WriteSpec(DefaultFilterSpec);
  WriteOrderReq(DefaultOrderReq);
  FUpdating := True;
  chkMask.Checked := True;
  chkMCGlobal.Checked := True;
  FUpdating := False;
  chkAutoRange.Checked := True;
  cbApp.ItemIndex := 0;
  LoadParamGrid;
  ComputeOA;
  Recalculate(False);
end;

procedure TMod1Frame.Recalculate(WithMC: Boolean);
var
  S: TFilterSpec;
  Msg: string;
  OldCursor: TCursor;
begin
  UpdateOrderTable;
  if not ReadSpec(S, Msg) then
  begin
    Status('Modul 1: ' + Msg);
    memoReport.Text := 'Kan ikke beregne: ' + Msg;
    Exit;
  end;
  OldCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    FDesign := DesignFilter(S);
    FHasDesign := FDesign.Valid;
    if not FDesign.Valid then
    begin
      Status('Modul 1: ' + FDesign.ErrorText);
      memoReport.Text := 'FEJL: ' + FDesign.ErrorText;
      Exit;
    end;
    if WithMC then
    begin
      Status(Format('Modul 1: Monte Carlo kører (%d iterationer)...', [S.MCIterations]));
      Application.ProcessMessages;
      RunMonteCarlo(FDesign, 12345);
    end;
    if chkAutoRange.Checked then
    begin
      FUpdating := True;
      edFStart.SetValue(S.FStart);
      edFStop.SetValue(S.FStop);
      FUpdating := False;
    end;
    UpdatePlots;
    UpdateGrids;
    FRobust := AnalyzeFilterRobust(FDesign);
    UpdateRobust;
    FWC := FilterWorstCase(FDesign, FGlobalWC);
    if FOrderValid then
      memoReport.Text := FilterSummaryText(FDesign) + LineEnding +
        FilterWorstCaseText(FDesign, FWC, FGlobalWC) + LineEnding +
        FilterRobustText(FDesign, FRobust) + LineEnding +
        OrderReportText(FOrderReq, FOrderRes)
    else
      memoReport.Text := FilterSummaryText(FDesign) + LineEnding +
        FilterWorstCaseText(FDesign, FWC, FGlobalWC) + LineEnding +
        FilterRobustText(FDesign, FRobust);
    if WithMC then
      Status(Format('Modul 1: Monte Carlo færdig – gain σ = %s dB, f σ = %s %%',
        [FloatToStrDot(FDesign.MCStats.RefGainStd, 3),
         FloatToStrDot(100 * FDesign.MCStats.FcStd / FDesign.MCStats.FcMean, 3)]))
    else
      Status(Format('Modul 1: %s %s orden %d – %d trin, %d op-amps, %d advarsler',
        [ApproxNames[S.Approx], ResponseNames[S.Response], S.Order, Length(FDesign.Sections),
         FDesign.TotalOpAmps, Length(FDesign.Warnings)]));
  finally
    Screen.Cursor := OldCursor;
  end;
end;

procedure TMod1Frame.UpdateMCPlot;
var
  i: Integer;
  S: TLineSeries;
begin
  for i := 0 to High(FMCSeries) do
    FMCSeries[i].Free;
  FMCSeries := nil;
  sEnvMin.Clear;
  sEnvMax.Clear;
  if (FDesign.MCStats.Count = 0) or not chkShowMC.Checked then Exit;
  SetLength(FMCSeries, Length(FDesign.MCCurves));
  for i := 0 to High(FDesign.MCCurves) do
  begin
    S := TLineSeries.Create(chMag);
    S.Title := 'MC';
    S.SeriesColor := clMC;
    S.LinePen.Width := 1;
    S.Legend.Visible := False;
    S.AxisIndexX := chMag.BottomAxis.Index;
    S.AxisIndexY := chMag.LeftAxis.Index;
    chMag.AddSeries(S);
    SetSeriesData(S, FDesign.MCFreq, FDesign.MCCurves[i]);
    FMCSeries[i] := S;
  end;
  SetSeriesData(sEnvMin, FDesign.MCFreq, FDesign.MCMinDB);
  SetSeriesData(sEnvMax, FDesign.MCFreq, FDesign.MCMaxDB);
end;

procedure TMod1Frame.UpdatePlots;
var
  MaxV, Sc, YMin: Double;
  U: string;
  i, k, n: Integer;
  R1, R2: Complex;
  Sec: TSOSection;
  M: TDoubleDynArray;
begin
  if not FHasDesign then Exit;
  { Bode: begræns y-akse nedadtil til peak - 120 dB for læsbarhed }
  M := Copy(FDesign.IdealResp.MagDB);
  MaxV := -1e9;
  for i := 0 to High(M) do MaxV := Max(MaxV, M[i]);
  YMin := MaxV - 120;
  for i := 0 to High(M) do M[i] := Max(M[i], YMin);
  SetSeriesData(sIdealMag, FDesign.Freq, M);
  M := Copy(FDesign.RealResp.MagDB);
  for i := 0 to High(M) do M[i] := Max(M[i], YMin);
  SetSeriesData(sRealMag, FDesign.Freq, M);
  UpdateMask(MaxV, YMin);
  SetSeriesData(sIdealPh, FDesign.Freq, FDesign.IdealResp.PhaseDeg);
  SetSeriesData(sRealPh, FDesign.Freq, FDesign.RealResp.PhaseDeg);
  UpdateMCPlot;

  { Group delay med automatisk tidsenhed }
  MaxV := 0;
  for i := 0 to High(FDesign.IdealResp.GroupDelay) do
    MaxV := Max(MaxV, Abs(FDesign.IdealResp.GroupDelay[i]));
  TimeScale(MaxV, Sc, U);
  chGD.LeftAxis.Title.Caption := 'τ [' + U + ']';
  SetSeriesData(sIdealGD, FDesign.Freq, FDesign.IdealResp.GroupDelay, Sc);
  SetSeriesData(sRealGD, FDesign.Freq, FDesign.RealResp.GroupDelay, Sc);

  { Step }
  TimeScale(FDesign.StepT[High(FDesign.StepT)], Sc, U);
  chStep.BottomAxis.Title.Caption := 'Tid [' + U + ']';
  sIdealStep.Clear;
  sRealStep.Clear;
  for i := 0 to High(FDesign.StepT) do
  begin
    sIdealStep.AddXY(FDesign.StepT[i] * Sc, FDesign.StepIdeal[i]);
    sRealStep.AddXY(FDesign.StepT[i] * Sc, FDesign.StepReal[i]);
  end;

  { Pol/nul }
  sPoles.Clear;
  sZeros.Clear;
  sRealPoles.Clear;
  for k := 0 to High(FDesign.Sections) do
  begin
    Sec := FDesign.Sections[k].Ideal;
    QuadRoots(Sec.a2, Sec.a1, Sec.a0, R1, R2, n);
    if n >= 1 then sPoles.AddXY(R1.re / TwoPi, R1.im / TwoPi);
    if n = 2 then sPoles.AddXY(R2.re / TwoPi, R2.im / TwoPi);
    QuadRoots(Sec.b2, Sec.b1, Sec.b0, R1, R2, n);
    if n >= 1 then sZeros.AddXY(R1.re / TwoPi, R1.im / TwoPi);
    if n = 2 then sZeros.AddXY(R2.re / TwoPi, R2.im / TwoPi);
    Sec := FDesign.Sections[k].Realized;
    QuadRoots(Sec.a2, Sec.a1, Sec.a0, R1, R2, n);
    if n >= 1 then sRealPoles.AddXY(R1.re / TwoPi, R1.im / TwoPi);
    if n = 2 then sRealPoles.AddXY(R2.re / TwoPi, R2.im / TwoPi);
  end;
end;

procedure TMod1Frame.UpdateGrids;
var
  i, j, r, Total: Integer;
  S: TFilterSection;
  P: TPart;
  U, Tp: string;
begin
  if not FHasDesign then Exit;
  gridSections.RowCount := Length(FDesign.Sections) + 1;
  for i := 0 to High(FDesign.Sections) do
  begin
    S := FDesign.Sections[i];
    r := i + 1;
    gridSections.Cells[0, r] := IntToStr(i + 1);
    gridSections.Cells[1, r] := SectionTypeNames[S.SType];
    gridSections.Cells[2, r] := CircuitNames[S.Circuit];
    gridSections.Cells[3, r] := FormatEng(S.W0 / TwoPi, 'Hz', 5);
    if S.Q > 0 then gridSections.Cells[4, r] := FloatToStrDot(S.Q, 4)
    else gridSections.Cells[4, r] := '—';
    gridSections.Cells[5, r] := FloatToStrDot(S.K * S.Sign, 4);
    if S.SType = stNotch then gridSections.Cells[6, r] := FormatEng(S.Wz / TwoPi, 'Hz', 5)
    else gridSections.Cells[6, r] := '—';
    gridSections.Cells[7, r] := IntToStr(S.OpAmps);
    gridSections.Cells[8, r] := FormatEng(S.GBWRequired, 'Hz', 3);
    gridSections.Cells[9, r] := FloatToFixDot(S.PeakGainDB, 2) + ' dB';
    gridSections.Cells[10, r] := FloatToStrDot(S.SynthErrDB, 2) + ' dB';
    gridSections.Cells[11, r] := S.Notes;
  end;
  Total := 0;
  for i := 0 to High(FDesign.Sections) do Inc(Total, Length(FDesign.Sections[i].Parts));
  gridParts.RowCount := Total + 1;
  r := 1;
  for i := 0 to High(FDesign.Sections) do
    for j := 0 to High(FDesign.Sections[i].Parts) do
    begin
      P := FDesign.Sections[i].Parts[j];
      gridParts.Cells[0, r] := IntToStr(i + 1);
      gridParts.Cells[1, r] := FilterPartRef(FDesign, i, j);
      case P.Kind of
        pkR: begin Tp := 'Modstand'; U := #$CE#$A9; end;
        pkC: begin Tp := 'Kondensator'; U := 'F'; end;
      else
        begin Tp := 'Op-amp'; U := ''; end;
      end;
      gridParts.Cells[2, r] := Tp;
      if P.Kind = pkOpAmp then
      begin
        gridParts.Cells[3, r] := '—';
        gridParts.Cells[4, r] := '—';
        gridParts.Cells[5, r] := '—';
        gridParts.Cells[6, r] := 'op-amp';
        gridParts.Cells[7, r] := Format('+:%s  -:%s  ud:%s',
          [FilterNodeName(FDesign, i, P.N1), FilterNodeName(FDesign, i, P.N2),
           FilterNodeName(FDesign, i, P.N3)]);
      end
      else
      begin
        gridParts.Cells[3, r] := FormatEng(P.Ideal, U, 5);
        gridParts.Cells[4, r] := FormatEng(P.Value, U, 4);
        gridParts.Cells[5, r] := FloatToStrDot(DeviationPct(P.Value, P.Ideal), 3) + ' %';
        if P.Role = 'f' then gridParts.Cells[6, r] := 'frekvens/Q'
        else if P.Role = 'gain' then gridParts.Cells[6, r] := 'gain-indstilling'
        else gridParts.Cells[6, r] := 'gain/summering';
        gridParts.Cells[7, r] := FilterNodeName(FDesign, i, P.N1) + ' – ' +
          FilterNodeName(FDesign, i, P.N2);
      end;
      Inc(r);
    end;
end;

procedure TMod1Frame.UpdateRobust;
var
  R: TFilterRobust;
  r_, i: Integer;

  procedure K(const C, V: string);
  begin
    if r_ >= gridRobK.RowCount then gridRobK.RowCount := r_ + 1;
    gridRobK.Cells[0, r_] := C;
    gridRobK.Cells[1, r_] := V;
    Inc(r_);
  end;

  function dBs(const X: Double): string;
  begin
    if IsNan(X) or IsInfinite(X) then Result := '—' else Result := FloatToFixDot(X, 1) + ' dB';
  end;

  function Vp(const X: Double): string;
  begin
    if IsNan(X) or IsInfinite(X) then Result := '—' else Result := FormatEng(X, 'Vpk', 3);
  end;

begin
  R := FRobust;
  gridRobK.RowCount := 2;
  gridRobK.Cells[0, 1] := '';
  gridRobK.Cells[1, 1] := '';
  gridRobN.RowCount := 2;
  for i := 0 to gridRobN.ColCount - 1 do gridRobN.Cells[i, 1] := '';
  sNTot.Clear; sNR.Clear; sNEn.Clear; sNIn.Clear;
  r_ := 1;
  if not R.Valid then
  begin
    K('Ingen analyse', R.Msg);
    Exit;
  end;
  K('V_ref (signalreference)', FloatToFixDot(R.VRef, 3) + ' V');
  K('Udgangssving', FloatToFixDot(R.OutLo, 2) + ' … ' + FloatToFixDot(R.OutHi, 2) + ' V');
  K('Indgangens CM-område', FloatToFixDot(R.CMLo, 2) + ' … ' + FloatToFixDot(R.CMHi, 2) + ' V');
  K('Maks. indgangsamplitude', Vp(R.MaxInVpk));
  if R.LimitIdx >= 0 then
    K('Begrænses af', Format('%s %s (trin %d)', [R.Nodes[R.LimitIdx].Ref,
      R.Nodes[R.LimitIdx].What, R.Nodes[R.LimitIdx].Sec + 1]));
  K('Maks. udgang i pasbåndet', Vp(R.MaxOutVpk));
  K('Udgangsstøj i alt', FormatEng(R.NoiseRms, 'Vrms', 3));
  K('  modstande / e_n / i_n', FormatEng(R.NoiseRmsR, 'V', 2) + ' / ' +
    FormatEng(R.NoiseRmsEn, 'V', 2) + ' / ' + FormatEng(R.NoiseRmsIn, 'V', 2));
  K('Støjbånd', FormatEng(R.F1, 'Hz', 3) + ' … ' + FormatEng(R.F2, 'Hz', 3));
  K('SNR ved signalamplituden', dBs(R.SNRdB));
  K('Dynamisk område (fuldt sving)', dBs(R.DRdB));
  if FDesign.Spec.SupplyMode = smSingle then
  begin
    K('V_ref-afkobling (deler 2×R_bias)', FormatEng(R.CDecE, 'F', 3) + ' (≥ ' + FormatEng(R.CDec, 'F', 3) + ')');
    if R.InputDCCoupled then
      K('C_in (AC-kobling, R_bias til V_ref)', FormatEng(R.CInE, 'F', 3) + ' (≥ ' + FormatEng(R.CIn, 'F', 3) + ')')
    else
      K('Indgang', 'ingen DC-vej – ingen C_in nødvendig');
  end;
  for i := 0 to Min(4, High(R.Contribs)) do
    K(Format('Bidrag %d: %s %s', [i + 1, R.Contribs[i].Ref, R.Contribs[i].Kind]),
      FormatEng(R.Contribs[i].Rms, 'Vrms', 3));
  for i := 0 to High(R.Warnings) do
    K('Advarsel', R.Warnings[i]);

  gridRobN.RowCount := Length(R.Nodes) + 1;
  for i := 0 to High(R.Nodes) do
  begin
    gridRobN.Cells[0, i + 1] := IntToStr(R.Nodes[i].Sec + 1);
    gridRobN.Cells[1, i + 1] := R.Nodes[i].Ref;
    gridRobN.Cells[2, i + 1] := R.Nodes[i].What;
    gridRobN.Cells[3, i + 1] := FloatToFixDot(20 * Log10(Max(R.Nodes[i].MaxGain, 1e-12)), 2) + ' dB';
    gridRobN.Cells[4, i + 1] := FormatEng(R.Nodes[i].FMax, 'Hz', 3);
    gridRobN.Cells[5, i + 1] := FloatToStrDot(R.Nodes[i].DCGain, 3);
    gridRobN.Cells[6, i + 1] := Vp(R.Nodes[i].LimitVpk);
  end;
  SetSeriesData(sNTot, R.PSDFreq, R.PSDTot);
  SetSeriesData(sNR, R.PSDFreq, R.PSDR);
  SetSeriesData(sNEn, R.PSDFreq, R.PSDEn);
  SetSeriesData(sNIn, R.PSDFreq, R.PSDIn);
end;

{ -------------------------------------------------------- op-amp biblio -- }

procedure TMod1Frame.AppChanged(Sender: TObject);
begin
  LoadParamGrid;
  ComputeOA;
end;

procedure TMod1Frame.LoadParamGrid;
var
  A: TOAApp;
  i: Integer;
begin
  A := TOAApp(Max(0, cbApp.ItemIndex));
  lblAppDesc.Caption := OAAppDescription(A);
  gridParams.RowCount := Length(FOAParams[A]) + 1;
  for i := 0 to High(FOAParams[A]) do
  begin
    gridParams.Cells[0, i + 1] := FOAParams[A][i].Caption;
    gridParams.Cells[1, i + 1] := StringReplace(StringReplace(FormatEng(FOAParams[A][i].Value, '', 6),
      ' ', '', [rfReplaceAll]), #$C2#$B5, 'u', [rfReplaceAll]);
    gridParams.Cells[2, i + 1] := FOAParams[A][i].UnitStr;
  end;
  if gridParams.RowCount > 1 then
  begin
    gridParams.Col := 1;
    gridParams.Row := 1;
  end;
end;

procedure TMod1Frame.ParamSelectCell(Sender: TObject; aCol, aRow: Integer; var CanSelect: Boolean);
begin
  if aCol = 1 then
    gridParams.Options := gridParams.Options + [goEditing]
  else
    gridParams.Options := gridParams.Options - [goEditing];
  CanSelect := True;
end;

procedure TMod1Frame.ParamEditingDone(Sender: TObject);
var
  A: TOAApp;
  i: Integer;
  V: Double;
  E: string;
begin
  A := TOAApp(Max(0, cbApp.ItemIndex));
  for i := 0 to High(FOAParams[A]) do
  begin
    if ParseEngEx(gridParams.Cells[1, i + 1], V, E) then
      FOAParams[A][i].Value := V
    else
    begin
      Status(Format('Op-amp: ugyldig værdi for "%s": %s', [FOAParams[A][i].Caption, E]));
      gridParams.Cells[1, i + 1] := FloatToStrDot(FOAParams[A][i].Value, 6);
    end;
  end;
  FOATimer.Enabled := False;
  FOATimer.Enabled := True;
end;

procedure TMod1Frame.OATimerFired(Sender: TObject);
begin
  FOATimer.Enabled := False;
  ComputeOA;
end;

procedure TMod1Frame.ComputeOA;
var
  A: TOAApp;
  O: TOAOutput;
  i: Integer;
begin
  A := TOAApp(Max(0, cbApp.ItemIndex));
  O := OAAppCompute(A, FOAParams[A], FGlobalSeries);
  gridResults.RowCount := Length(O.Results) + 1;
  for i := 0 to High(O.Results) do
  begin
    gridResults.Cells[0, i + 1] := O.Results[i].Caption;
    gridResults.Cells[1, i + 1] := ResultText(O.Results[i].Value, O.Results[i].UnitStr);
    gridResults.Cells[2, i + 1] := O.Results[i].Note;
  end;
  memoOANotes.Text := O.Notes;
  sOA1.Clear;
  sOA2.Clear;
  if Length(O.CurveF) > 0 then
  begin
    chOA.Visible := True;
    chOA.LeftAxis.Title.Caption := O.CurveYLabel;
    sOA1.Title := O.CurveTitle;
    SetSeriesData(sOA1, O.CurveF, O.CurveY);
    sOA2.Active := Length(O.Curve2Y) > 0;
    if Length(O.Curve2Y) > 0 then
    begin
      sOA2.Title := O.Curve2Title;
      SetSeriesData(sOA2, O.CurveF, O.Curve2Y);
    end;
  end
  else
    chOA.Visible := False;
end;

{ ------------------------------------------------------ modul-grænseflade -- }

function TMod1Frame.SupportsSpice: Boolean;
begin
  Result := FHasDesign;
end;

function TMod1Frame.SupportsBOM: Boolean;
begin
  Result := FHasDesign;
end;

function TMod1Frame.SupportsCHeader: Boolean;
begin
  Result := FHasDesign;
end;

procedure TMod1Frame.BuildSpice(N: TSpiceNetlist);
begin
  if FHasDesign then
    FilterBuildSpice(FDesign, N)
  else
    inherited BuildSpice(N);
end;

procedure TMod1Frame.BuildBOM(var L: TBOMList);
begin
  if FHasDesign then FilterBuildBOM(FDesign, L);
end;

procedure TMod1Frame.BuildCHeader(H: TCHeaderWriter);
begin
  if FHasDesign then FilterBuildCHeader(FDesign, H)
  else inherited BuildCHeader(H);
end;

procedure TMod1Frame.SetGlobalESeries(S: TESeries);
begin
  inherited SetGlobalESeries(S);
  UpdateVisibility;
  if not FUpdating then
  begin
    FTimer.Enabled := False;
    FTimer.Enabled := True;
  end;
end;

procedure TMod1Frame.SaveState(Obj: TJSONObject);
var
  S: TFilterSpec;
  Msg: string;
  F, OA, AppObj, KObj: TJSONObject;
  A: TOAApp;
  i: Integer;
  K: TOrderReq;
begin
  inherited SaveState(Obj);
  if not ReadSpec(S, Msg) then
    S := FDesign.Spec;
  F := TJSONObject.Create;
  SpecToJSON(S, F);
  F.Add('autoRange', chkAutoRange.Checked);
  F.Add('showMC', chkShowMC.Checked);
  F.Add('mcGlobalWC', chkMCGlobal.Checked);
  Obj.Add('filter', F);
  if not ReadOrderReq(K, Msg) then K := FOrderReq;
  KObj := TJSONObject.Create;
  OrderReqToJSON(K, KObj);
  KObj.Add('showMask', chkMask.Checked);
  Obj.Add('krav', KObj);
  OA := TJSONObject.Create;
  OA.Add('selected', cbApp.ItemIndex);
  for A := Low(TOAApp) to High(TOAApp) do
  begin
    AppObj := TJSONObject.Create;
    for i := 0 to High(FOAParams[A]) do
      AppObj.Add(FOAParams[A][i].Key, FOAParams[A][i].Value);
    OA.Add('app' + IntToStr(Ord(A)), AppObj);
  end;
  Obj.Add('opamp', OA);
end;

procedure TMod1Frame.LoadState(Obj: TJSONObject);
var
  F, OA, AppObj, KObj: TJSONObject;
  A: TOAApp;
  i: Integer;
begin
  KObj := JSONGetObject(Obj, 'krav');
  if KObj <> nil then
  begin
    WriteOrderReq(OrderReqFromJSON(KObj));
    FUpdating := True;
    chkMask.Checked := JSONGetBool(KObj, 'showMask', True);
    FUpdating := False;
  end;
  F := JSONGetObject(Obj, 'filter');
  if F <> nil then
  begin
    WriteSpec(SpecFromJSON(F));
    FUpdating := True;
    chkAutoRange.Checked := JSONGetBool(F, 'autoRange', True);
    chkShowMC.Checked := JSONGetBool(F, 'showMC', True);
    chkMCGlobal.Checked := JSONGetBool(F, 'mcGlobalWC', False);
    FUpdating := False;
  end;
  OA := JSONGetObject(Obj, 'opamp');
  if OA <> nil then
  begin
    for A := Low(TOAApp) to High(TOAApp) do
    begin
      FOAParams[A] := OAAppDefaultParams(A);
      AppObj := JSONGetObject(OA, 'app' + IntToStr(Ord(A)));
      if AppObj <> nil then
        for i := 0 to High(FOAParams[A]) do
          FOAParams[A][i].Value := JSONGetFloat(AppObj, FOAParams[A][i].Key, FOAParams[A][i].Value);
    end;
    cbApp.ItemIndex := EnsureRange(JSONGetInt(OA, 'selected', 0), 0, Ord(High(TOAApp)));
    LoadParamGrid;
    ComputeOA;
  end;
  UpdateVisibility;
  Recalculate(False);
end;

procedure TMod1Frame.SetGlobalWorstCase(const S: TWCSettings);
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
