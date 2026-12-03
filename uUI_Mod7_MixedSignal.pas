{ ============================================================================
  EE-Suite Pro  -  uUI_Mod7_MixedSignal.pas
  Modul 7 GUI: mixed-signal / ADC-frontend.

  Faneblade:
    1. ENOB-budget ........... SNR-bidrag (kvantisering, termisk, jitter, DNL,
                                reference), SFDR, SINAD og ENOB vs f_in
    2. Anti-aliasing & S&H ... RC-filter + sample/hold kickback og indsvingning,
                                anti-aliasing-krav -> filterorden (sendes til Modul 1)
    3. Referencedrift ........ worst case- og RSS-budget i ppm, mV og LSB
    4. Oversampling .......... OSR = 4^w, gevinst, ny rate og minimum dither
  ============================================================================ }
unit uUI_Mod7_MixedSignal;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Types, Controls, StdCtrls, ExtCtrls, ComCtrls, Graphics,
  Forms, Grids, Spin, fpjson,
  TAGraph, TASeries, TATypes,
  uCore_UnitParser, uCore_ESeries, uCore_Export, uCore_WorstCase, uUI_ModuleBase, uCore_CompDB, uUI_CompDB,
  uEngine_Mod1_FilterOpAmp, uEngine_Mod7_MixedSignal;

type
  TM7StateItem = record
    Key: string;
    Ctl: TControl;
  end;

  TMod7Frame = class(TEEModuleFrame)
  private
    FPages: TPageControl;
    FTimer: TTimer;
    FUpdating: Boolean;
    FState: array of TM7StateItem;
    { ENOB }
    spEBits: TSpinEdit;
    edEVfs, edEFs, edEFin, edELvl, edETj, edEVn, edEINL, edEDNL, edEVref, edERefN,
      edESFDR, edEFk, edEFMin, edEFMax: TEngEdit;
    gridE: TStringGrid;
    chE, chEN: TChart;
    sESINAD, sESFDR, sEJit, sEIdeal, sENow, sEENOB, sEENOBNow: TLineSeries;
    FEIn: TENOBInput;
    FE: TENOBResult;
    { S&H }
    spSBits: TSpinEdit;
    edSVfs, edSVin, edSV0, edSRo, edSRf, edSCf, edSCsh, edSRsw, edSTacq: TEngEdit;
    cbSTarget, cbSSer: TComboBox;
    gridS: TStringGrid;
    chS, chSErr: TChart;
    sSVA, sSVB, sSHi, sSLo, sSAcq, sSErr, sSTol, sSAcqE: TLineSeries;
    FSIn: TSettleInput;
    FS: TSettleResult;
    FSSeries: TESeries;
    { anti-aliasing-krav }
    edAFmax, edAFs, edAOwn, edAInt, edAAp: TEngEdit;
    cbACrit: TComboBox;
    gridAA: TStringGrid;
    lblAA: TLabel;
    FAA: TAAResult;
    { reference }
    spRBits: TSpinEdit;
    edRV, edRInit, edRTC, edRTMin, edRTMax, edRTCal, edRLT, edRHours, edRHyst, edRPSRR,
      edRDVs: TEngEdit;
    chkRCal: TCheckBox;
    chkRGlobal: TCheckBox;
    gridR: TStringGrid;
    chR: TChart;
    sRWC, sRRSS, sRWCn, sRRSSn: TLineSeries;
    FRIn: TRefInput;
    FR: TRefResult;
    { oversampling }
    spOBits, spOW: TSpinEdit;
    edOVfs, edOFs, edONoise: TEngEdit;
    gridO: TStringGrid;
    chO: TChart;
    sOIdeal, sODith, sONow: TLineSeries;
    FOIn: TOSInput;
    FO: TOSResult;

    procedure Reg(const Key: string; C: TControl);
    function MakeLeft(Tab: TTabSheet): TPanel;
    function RightPanel(Tab: TTabSheet): TPanel;
    procedure AddSplitTop(AParent: TWinControl; Above: TControl);
    function MakeResGrid(AParent: TWinControl; AHeight: Integer): TStringGrid;
    procedure BuildENOBTab(Tab: TTabSheet);
    procedure BuildSettleTab(Tab: TTabSheet);
    procedure BuildAAGroup(SB: TPanel);
    procedure BuildRefTab(Tab: TTabSheet);
    procedure BuildOSTab(Tab: TTabSheet);
    procedure UpdateVisibility;
    procedure InputChanged(Sender: TObject);
    procedure TimerFired(Sender: TObject);
    procedure ResetClick(Sender: TObject);
    procedure Recalculate;
    procedure CalcENOB;
    procedure CalcSettle;
    procedure CalcRef;
    procedure CalcOS;
    procedure CalcAA;
    procedure UpdateAALabel;
    procedure AAGridClick(Sender: TObject);
    procedure AASendClick(Sender: TObject);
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
  TargetItems: array[0..1] of string = ('0,25 LSB', '0,5 LSB');
  TargetVals: array[0..1] of Double = (0.25, 0.5);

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
    if V > 0 then Exit('∞ (intet bidrag)') else Exit('-∞');
  end;
  Result := FormatFloat('0.00', V) + ' ' + U;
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
  { lineær X-akse: undgå overlappende tal (TAChart-standard er 10-50 px) }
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
  { ESeriesItems(False): E6..E192 }
  Result := TESeries(EnsureRange(C.ItemIndex, Ord(esE6), Ord(esE192)));
end;

{ =========================================================== TMod7Frame == }

constructor TMod7Frame.Create(AOwner: TComponent);
var
  T: array[0..3] of TTabSheet;
  i: Integer;
const
  Captions: array[0..3] of string = ('ENOB-budget', 'Anti-aliasing && S/H',
    'Referencedrift', 'Oversampling');
begin
  inherited Create(AOwner);
  FUpdating := True;
  FSSeries := esE96;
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
  BuildENOBTab(T[0]);
  BuildSettleTab(T[1]);
  BuildRefTab(T[2]);
  BuildOSTab(T[3]);
  MakePlain([edELvl, edEINL, edEDNL, edESFDR, edRInit, edRTC, edRTMin, edRTMax, edRTCal,
    edRLT, edRHours, edRHyst, edRPSRR, edONoise]);
  FPages.ActivePageIndex := 0;
  FUpdating := False;
  UpdateVisibility;
  FTimer.Enabled := True;
end;

function TMod7Frame.ModuleID: string;
begin
  Result := 'mod7_mixedsignal';
end;

function TMod7Frame.ModuleTitle: string;
begin
  Result := 'Modul 7: Mixed-signal / ADC-frontend';
end;

function TMod7Frame.SupportsSpice: Boolean;
begin
  Result := True;
end;

function TMod7Frame.SupportsBOM: Boolean;
begin
  Result := True;
end;

function TMod7Frame.SupportsCHeader: Boolean;
begin
  Result := True;
end;

procedure TMod7Frame.Reg(const Key: string; C: TControl);
begin
  SetLength(FState, Length(FState) + 1);
  FState[High(FState)].Key := Key;
  FState[High(FState)].Ctl := C;
end;

function TMod7Frame.MakeLeft(Tab: TTabSheet): TPanel;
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

function TMod7Frame.RightPanel(Tab: TTabSheet): TPanel;
begin
  Result := TPanel.Create(Self);
  Result.Parent := Tab;
  Result.Align := alClient;
  Result.BevelOuter := bvNone;
  Result.Caption := '';
end;

procedure TMod7Frame.AddSplitTop(AParent: TWinControl; Above: TControl);
var
  Spl: TSplitter;
begin
  Spl := TSplitter.Create(Self);
  Spl.Parent := AParent;
  Spl.Align := alTop;
  Spl.Top := Above.Top + Above.Height + 1;
  Spl.Height := Px(5);
end;

function TMod7Frame.MakeResGrid(AParent: TWinControl; AHeight: Integer): TStringGrid;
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

{ ------------------------------------------------------------------ ENOB }

procedure TMod7Frame.BuildENOBTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TENOBInput;
begin
  D := DefaultENOB;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'ADC');
  spEBits := MakeSpin(G, 'Opløsning N [bit]', 4, 32, D.Bits, @InputChanged);
  edEVfs := MakeEngEdit(G, 'Fuld skala V_FS (p-p)', 'V', D.VFSpp, @InputChanged);
  edEFs := MakeEngEdit(G, 'Samplerate f_s', 'Hz', D.FS, @InputChanged);
  edEINL := MakeEngEdit(G, 'INL (maks.)', 'LSB', D.INL, @InputChanged);
  edEDNL := MakeEngEdit(G, 'DNL (maks.)', 'LSB', D.DNL, @InputChanged);
  edESFDR := MakeEngEdit(G, 'SFDR (datablad)', 'dBc', D.SFDRDatasheet, @InputChanged);
  edEFk := MakeEngEdit(G, 'SFDR-knæk f_k', 'Hz', D.SFDRCorner, @InputChanged);
  MakeInfoLabel(G, 'V_FS er den samlede p-p-spænding (differentiel ADC med V_ref = 4,096 V: ' +
    '8,192 V). SFDR = 0 bruger kun INL. Over f_k falder SFDR med 20 dB/dekade ' +
    '(S/H-båndbredde, driver); f_k = 0 betyder konstant SFDR.');
  Reg('e_bits', spEBits); Reg('e_vfs', edEVfs); Reg('e_fs', edEFs); Reg('e_inl', edEINL);
  Reg('e_dnl', edEDNL); Reg('e_sfdr', edESFDR); Reg('e_fk', edEFk);
  with MakeCompButtons(Self, G, ccADC, @InputChanged) do
  begin
    Bind('bits', spEBits); Bind('vfs', edEVfs); Bind('fs', edEFs); Bind('inl', edEINL);
    Bind('dnl', edEDNL); Bind('sfdr', edESFDR); Bind('fk', edEFk);
  end;
  G := MakeGroup(SB, 'Signal og støjkilder');
  edEFin := MakeEngEdit(G, 'Indgangsfrekvens f_in', 'Hz', D.FIn, @InputChanged);
  edELvl := MakeEngEdit(G, 'Signalniveau', 'dBFS', D.LeveldBFS, @InputChanged);
  edETj := MakeEngEdit(G, 'Clock-jitter t_j (RMS)', 's', D.JitterRMS, @InputChanged);
  edEVn := MakeEngEdit(G, 'Termisk støj (RMS)', 'V', D.ThermalRMS, @InputChanged);
  edEVref := MakeEngEdit(G, 'V_ref', 'V', D.VRef, @InputChanged);
  edERefN := MakeEngEdit(G, 'Referencestøj (RMS)', 'V', D.RefNoiseRMS, @InputChanged);
  MakeInfoLabel(G, 'Termisk støj: ADC''ens transitionsstøj + driver + filter-kTC, alt ' +
    'input-refereret. Referencestøj integreret i signalbåndet. ' +
    'Jitter = sqrt(t_j,clock² + t_aperture²).');
  Reg('e_fin', edEFin); Reg('e_lvl', edELvl); Reg('e_tj', edETj); Reg('e_vn', edEVn);
  Reg('e_vref', edEVref); Reg('e_refn', edERefN);
  G := MakeGroup(SB, 'Frekvensakse');
  edEFMin := MakeEngEdit(G, 'f_min', 'Hz', D.FSweepMin, @InputChanged);
  edEFMax := MakeEngEdit(G, 'f_max', 'Hz', D.FSweepMax, @InputChanged);
  Reg('e_fmin', edEFMin); Reg('e_fmax', edEFMax);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridE := MakeResGrid(Right, Px(260));
  AddSplitTop(Right, gridE);
  chE := MakeChart(Self, Right, 'SINAD, SFDR og jitter-grænse vs. f_in', 'f_in', 'dB', True);
  chE.Align := alTop;
  chE.Top := gridE.Top + gridE.Height + Px(10);
  chE.Height := Px(260);
  sEIdeal := AddLine(chE, 'Ideel SNR (6,02N+1,76)', clD, 1, psDash);
  sEJit := AddLine(chE, 'Jitter-SNR', clC, 2, psDot);
  sESFDR := AddLine(chE, 'SFDR', clB, 2);
  sESINAD := AddLine(chE, 'SINAD', clA, 2);
  sENow := AddPoints(chE, 'Aktuel f_in', clA, psCircle);
  AddSplitTop(Right, chE);
  chEN := MakeChart(Self, Right, 'ENOB (refereret til fuld skala) vs. f_in', 'f_in', 'bit', True);
  sEENOB := AddLine(chEN, 'ENOB', clE, 2);
  sEENOBNow := AddPoints(chEN, 'Aktuel f_in', clE, psCircle);
end;

{ ------------------------------------------------------------------- S&H }

procedure TMod7Frame.BuildSettleTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TSettleInput;
begin
  D := DefaultSettle;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'ADC og signal');
  spSBits := MakeSpin(G, 'Opløsning N [bit]', 4, 32, D.Bits, @InputChanged);
  edSVfs := MakeEngEdit(G, 'Fuld skala V_FS (til LSB)', 'V', D.VFS, @InputChanged);
  edSVin := MakeEngEdit(G, 'Indgangsspænding V_in', 'V', D.VIn, @InputChanged);
  edSV0 := MakeEngEdit(G, 'Start V_SH0 (på C_SH)', 'V', D.VSH0, @InputChanged);
  edSTacq := MakeEngEdit(G, 'Acquisition-tid t_acq', 's', D.TAcq, @InputChanged);
  cbSTarget := MakeCombo(G, 'Indsvingningskrav', TargetItems, 1, @InputChanged);
  MakeInfoLabel(G, 'Worst case for en SAR-ADC: V_SH0 = 0 (C_SH nulstillet) og V_in = fuld skala.');
  Reg('s_bits', spSBits); Reg('s_vfs', edSVfs); Reg('s_vin', edSVin); Reg('s_v0', edSV0);
  Reg('s_tacq', edSTacq); Reg('s_target', cbSTarget);
  G := MakeGroup(SB, 'Driver og RC-filter');
  edSRo := MakeEngEdit(G, 'Driverens R_out', 'Ω', D.ROut, @InputChanged);
  edSRf := MakeEngEdit(G, 'R_filt (R701)', 'Ω', D.RFilt, @InputChanged);
  edSCf := MakeEngEdit(G, 'C_filt (C701)', 'F', D.CFilt, @InputChanged);
  cbSSer := MakeCombo(G, 'E-serie', ESeriesItems(False), Ord(esE96), @InputChanged);
  Reg('s_ro', edSRo); Reg('s_rf', edSRf); Reg('s_cf', edSCf); Reg('s_ser', cbSSer);
  G := MakeGroup(SB, 'Sample/hold (datablad)');
  edSCsh := MakeEngEdit(G, 'C_SH', 'F', D.CSH, @InputChanged);
  edSRsw := MakeEngEdit(G, 'R_switch (R_on)', 'Ω', D.RSw, @InputChanged);
  MakeInfoLabel(G, 'C_filt fungerer som ladningsreservoir: ved switch-lukning deles ladningen ' +
    'med C_SH (dyk), hvorefter R1·C_filt og R_sw·C_SH svinger ind. C_filt ≥ 20·C_SH holder ' +
    'dykket under ca. 5 % af springet.');
  Reg('s_csh', edSCsh); Reg('s_rsw', edSRsw);
  with MakeCompButtons(Self, G, ccADC, @InputChanged) do
  begin
    Bind('bits', spSBits); Bind('vfs', edSVfs); Bind('csh', edSCsh); Bind('rsw', edSRsw);
  end;
  BuildAAGroup(SB);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridS := MakeResGrid(Right, Px(280));
  AddSplitTop(Right, gridS);
  chS := MakeChart(Self, Right, 'Spændinger under acquisition', 't [ns]', 'V', False);
  FixLinX(chS);
  chS.Align := alTop;
  chS.Top := gridS.Top + gridS.Height + Px(10);
  chS.Height := Px(250);
  sSVA := AddLine(chS, 'V_A (over C_filt)', clB, 2);
  sSVB := AddLine(chS, 'V_SH (over C_SH)', clA, 2);
  sSHi := AddLine(chS, 'V_in ± krav', clC, 1, psDash);
  sSLo := AddLine(chS, '', clC, 1, psDash, False);
  sSAcq := AddLine(chS, 't_acq', clE, 1, psDot);
  AddSplitTop(Right, chS);
  chSErr := MakeChart(Self, Right, 'Restfejl |V_SH - V_in|', 't [ns]', 'LSB', False);
  FixLinX(chSErr);
  MakeLogY(chSErr, 'LSB');
  sSErr := AddLine(chSErr, 'Restfejl', clA, 2);
  sSTol := AddLine(chSErr, 'Krav', clC, 1, psDash);
  sSAcqE := AddLine(chSErr, 't_acq', clE, 1, psDot);
end;

{ ------------------------------------------------- anti-aliasing-krav }

procedure TMod7Frame.BuildAAGroup(SB: TPanel);
var
  G: TGroupBox;
  D: TAAInput;
  Items: array of string;
  C: TAACriterion;
  A: TFilterApprox;
begin
  D := DefaultAA;
  Items := nil;
  G := MakeGroup(SB, 'Anti-aliasing-krav → filterorden');
  edAFmax := MakeEngEdit(G, 'f_max (højeste signal)', 'Hz', D.FMax, @InputChanged);
  edAFs := MakeEngEdit(G, 'f_s (samplerate)', 'Hz', D.FS, @InputChanged);
  SetLength(Items, Ord(High(TAACriterion)) + 1);
  for C := Low(TAACriterion) to High(TAACriterion) do Items[Ord(C)] := AACriterionNames[C];
  cbACrit := MakeCombo(G, 'Kriterium', Items, Ord(D.Criterion), @InputChanged);
  edAOwn := MakeEngEdit(G, 'Egen dæmpning', 'dB', D.OwnDB, @InputChanged);
  edAInt := MakeEngEdit(G, 'Forstyrrerniveau', 'dBFS', D.InterfDBFS,
    @InputChanged);
  edAAp := MakeEngEdit(G, 'A_p ved f_max', 'dB', D.ApDB, @InputChanged);
  MakeInfoLabel(G, 'N er opløsningen øverst i fanen. Forstyrrerniveauet er den kraftigste ' +
    'komponent over f_s - f_max i dBFS. Signaler over f_s - f_max foldes ned i båndet 0…f_max. ' +
    'Stopbåndet starter derfor ved f_stop = f_s - f_max, og dæmpningen skal bringe den ' +
    'værste forstyrrer under kriteriet. Forstyrrer = 0 dBFS er det sikre valg.');
  Reg('aa_fmax', edAFmax); Reg('aa_fs', edAFs); Reg('aa_crit', cbACrit); Reg('aa_own', edAOwn);
  Reg('aa_int', edAInt); Reg('aa_ap', edAAp);
  gridAA := TStringGrid.Create(Self);
  gridAA.FixedCols := 0;
  gridAA.FixedRows := 1;
  gridAA.RowCount := Ord(High(TFilterApprox)) + 2;
  gridAA.ColCount := 4;
  gridAA.DefaultRowHeight := Px(22);
  gridAA.Options := gridAA.Options + [goRowSelect] - [goRangeSelect];
  gridAA.ScrollBars := ssNone;
  gridAA.Cells[0, 0] := 'Approksimation';
  gridAA.Cells[1, 0] := 'Orden';
  gridAA.Cells[2, 0] := 'f_c';
  gridAA.Cells[3, 0] := 'A(f_stop)';
  gridAA.ColWidths[0] := Px(126);
  gridAA.ColWidths[1] := Px(44);
  gridAA.ColWidths[2] := Px(80);
  gridAA.ColWidths[3] := Px(68);
  for A := Low(TFilterApprox) to High(TFilterApprox) do
    gridAA.Cells[0, Ord(A) + 1] := ApproxNames[A];
  gridAA.OnClick := @AAGridClick;
  gridAA.OnDblClick := @AASendClick;
  StackTop(gridAA, G, Px(22) * (Ord(High(TFilterApprox)) + 2) + Px(6));
  gridAA.BorderSpacing.Left := Px(4);
  gridAA.BorderSpacing.Right := Px(4);
  lblAA := MakeInfoLabel(G, '');
  MakeButton(G, 'Send valgt approksimation til Modul 1', @AASendClick);
end;

procedure TMod7Frame.CalcAA;
var
  I: TAAInput;
  A: TFilterApprox;
  r: Integer;
begin
  I := DefaultAA;
  I.FMax := edAFmax.Value;
  I.FS := edAFs.Value;
  I.Bits := spSBits.Value;
  I.Criterion := TAACriterion(EnsureRange(cbACrit.ItemIndex, 0, Ord(High(TAACriterion))));
  I.OwnDB := edAOwn.Value;
  I.InterfDBFS := edAInt.Value;
  I.ApDB := edAAp.Value;
  FAA := AnalyzeAA(I);
  for A := Low(TFilterApprox) to High(TFilterApprox) do
  begin
    r := Ord(A) + 1;
    gridAA.Cells[1, r] := '';
    gridAA.Cells[2, r] := '';
    gridAA.Cells[3, r] := '';
    if not FAA.OK then Continue;
    if not FAA.Orders[A].Feasible then
    begin
      gridAA.Cells[1, r] := '> 10';
      gridAA.Cells[2, r] := '—';
      gridAA.Cells[3, r] := '—';
    end
    else
    begin
      gridAA.Cells[1, r] := IntToStr(FAA.Orders[A].Order);
      gridAA.Cells[2, r] := Eng(FAA.Orders[A].Fc, 'Hz');
      gridAA.Cells[3, r] := F2(FAA.Orders[A].AttFs, '0.0') + ' dB';
    end;
  end;
  UpdateAALabel;
end;

procedure TMod7Frame.UpdateAALabel;
var
  A: TFilterApprox;
  T: string;
  Att: Double;
begin
  if not FAA.OK then
  begin
    lblAA.Caption := FAA.Msg + '.';
    lblAA.Font.Color := clRed;
    Exit;
  end;
  lblAA.Font.Color := clDefault;
  A := TFilterApprox(EnsureRange(gridAA.Row - 1, 0, Ord(High(TFilterApprox))));
  T := Format('f_stop = %s (%s × f_max). Krav: %s dB (kriterium %s dB, forstyrrer %s dBFS). ',
    [Eng(FAA.FStop, 'Hz'), F2(FAA.Selectivity, '0.00'), F2(FAA.AsDB, '0.0'), F2(FAA.CritDB, '0.0'),
    F2(edAInt.Value, '0.0')]);
  if FAA.Orders[A].Feasible then
    T := T + Format('%s: orden %d.', [ApproxNames[A], FAA.Orders[A].Order])
  else
    T := T + ApproxNames[A] + ': ' + FAA.Orders[A].Msg + '.';
  { RC-filteret foran ADC'en (R_filt·C_filt) hjælper en smule }
  if FS.OK and (FS.FCutoff > 0) then
  begin
    Att := 10 * Log10(1 + Sqr(FAA.FStop / FS.FCutoff));
    T := T + Format(' RC-filteret ovenfor (f_c = %s) giver yderligere %s dB ved f_stop.',
      [Eng(FS.FCutoff, 'Hz'), F2(Att, '0.0')]);
  end;
  lblAA.Caption := T;
end;

procedure TMod7Frame.AAGridClick(Sender: TObject);
begin
  UpdateAALabel;
end;

procedure TMod7Frame.AASendClick(Sender: TObject);
var
  Data, Req: TJSONObject;
  A: TFilterApprox;
begin
  A := TFilterApprox(EnsureRange(gridAA.Row - 1, 0, Ord(High(TFilterApprox))));
  CalcAA;
  if not FAA.OK then
  begin
    Status('Modul 7: ' + FAA.Msg);
    Exit;
  end;
  Data := TJSONObject.Create;
  try
    Data.Add('kind', 'orderreq');
    Req := TJSONObject.Create;
    OrderReqToJSON(FAA.Req, Req);
    Data.Add('req', Req);
    Data.Add('approx', Ord(A));
    Data.Add('transfer', FAA.Orders[A].Feasible);
    if SendToModule('mod1_filter_opamp', Data) then
      Status(Format('Anti-aliasing-krav sendt til Modul 1: lavpas, A_p = %s dB ved %s, ' +
        'A_s = %s dB ved %s', [F2(FAA.Req.ApDB, '0.00'), Eng(FAA.Req.Fp, 'Hz'),
        F2(FAA.Req.AsDB, '0.0'), Eng(FAA.Req.Fs, 'Hz')]))
    else
      Status('Modul 1 blev ikke fundet');
  finally
    Data.Free;
  end;
end;

{ ------------------------------------------------------------- reference }

procedure TMod7Frame.BuildRefTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TRefInput;
begin
  D := DefaultRef;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Reference og ADC');
  edRV := MakeEngEdit(G, 'V_ref', 'V', D.VRef, @InputChanged);
  spRBits := MakeSpin(G, 'ADC-opløsning N [bit]', 4, 32, D.Bits, @InputChanged);
  Reg('r_v', edRV); Reg('r_bits', spRBits);
  G := MakeGroup(SB, 'Fejlkilder (datablad)');
  chkRGlobal := MakeCheck(G, 'Brug fælles worst-case-indstillinger', True, @InputChanged);
  edRInit := MakeEngEdit(G, 'Initial tolerance', '%', D.InitialPct, @InputChanged);
  chkRCal := MakeCheck(G, 'Initialfejl kalibreres ud', D.CalInitial, @InputChanged);
  edRTC := MakeEngEdit(G, 'TC [ppm/°C]', '', D.TCppm, @InputChanged);
  edRTMin := MakeEngEdit(G, 'T_min', '°C', D.TMinC, @InputChanged);
  edRTMax := MakeEngEdit(G, 'T_max', '°C', D.TMaxC, @InputChanged);
  edRTCal := MakeEngEdit(G, 'T_kal (reference)', '°C', D.TCalC, @InputChanged);
  edRLT := MakeEngEdit(G, 'Langtid [ppm/√kh]', '', D.LongTermPpm, @InputChanged);
  edRHours := MakeEngEdit(G, 'Driftstid', 'h', D.Hours, @InputChanged);
  edRHyst := MakeEngEdit(G, 'Termisk hysterese', 'ppm', D.HystPpm, @InputChanged);
  edRPSRR := MakeEngEdit(G, 'PSRR (line regulation)', 'dB', D.PSRRdB, @InputChanged);
  edRDVs := MakeEngEdit(G, 'Forsyningsændring ΔV_s', 'V', D.DeltaVSupply, @InputChanged);
  MakeInfoLabel(G, 'Fælles indstillinger (Ctrl+W): initial tolerance = ref.-tolerance, TC = ref.-TK, ' +
    'T_min/T_max = temperaturområdet. Fjern fluebenet for egne datablad-værdier. ' +
    'TC efter box-metoden: fejl = TC·max|T - T_kal|. Langtidsdrift angives ' +
    'i ppm/√1000 h og skaleres med sqrt(t/1000 h). 8760 h = 1 år.');
  Reg('r_init', edRInit); Reg('r_cal', chkRCal); Reg('r_tc', edRTC); Reg('r_tmin', edRTMin);
  Reg('r_tmax', edRTMax); Reg('r_tcal', edRTCal); Reg('r_lt', edRLT); Reg('r_h', edRHours);
  Reg('r_hyst', edRHyst); Reg('r_psrr', edRPSRR); Reg('r_dvs', edRDVs); Reg('r_wcg', chkRGlobal);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridR := MakeResGrid(Right, Px(330));
  gridR.ColCount := 4;
  gridR.ColWidths[0] := Px(260);
  gridR.ColWidths[1] := Px(140);
  gridR.ColWidths[2] := Px(140);
  gridR.ColWidths[3] := Px(140);
  gridR.Cells[1, 0] := 'ppm';
  gridR.Cells[2, 0] := 'mV';
  gridR.Cells[3, 0] := 'LSB';
  AddSplitTop(Right, gridR);
  chR := MakeChart(Self, Right, 'Referencefejl vs. temperatur', 'T [°C]', 'ppm', False);
  FixLinX(chR);
  sRWC := AddLine(chR, 'Worst case', clB, 2);
  sRRSS := AddLine(chR, 'RSS', clA, 2);
  sRWCn := AddLine(chR, '', clB, 2, psSolid, False);
  sRRSSn := AddLine(chR, '', clA, 2, psSolid, False);
end;

{ ---------------------------------------------------------- oversampling }

procedure TMod7Frame.BuildOSTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TOSInput;
begin
  D := DefaultOS;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'ADC');
  spOBits := MakeSpin(G, 'Opløsning N [bit]', 4, 32, D.Bits, @InputChanged);
  edOVfs := MakeEngEdit(G, 'Fuld skala V_FS (p-p)', 'V', D.VFSpp, @InputChanged);
  edOFs := MakeEngEdit(G, 'Samplerate f_s', 'Hz', D.FS, @InputChanged);
  edONoise := MakeEngEdit(G, 'Eksisterende støj (RMS)', 'LSB', D.NoiseLSB, @InputChanged);
  Reg('o_bits', spOBits); Reg('o_vfs', edOVfs); Reg('o_fs', edOFs); Reg('o_noise', edONoise);
  with MakeCompButtons(Self, G, ccADC, @InputChanged) do
  begin
    Bind('bits', spOBits); Bind('vfs', edOVfs); Bind('fs', edOFs);
  end;
  G := MakeGroup(SB, 'Oversampling');
  spOW := MakeSpin(G, 'Ekstra bit w', 0, 12, D.ExtraBits, @InputChanged);
  MakeInfoLabel(G, 'Summér OSR = 4^w samples og skift resultatet w bit til højre. Kræver ' +
    'hvid, ukorreleret støj på mindst σ_min ved indgangen (ellers giver gennemsnittet ' +
    'ingen ny information), og signalet skal være stationært i 4^w·T_s.');
  Reg('o_w', spOW);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridO := MakeResGrid(Right, Px(320));
  AddSplitTop(Right, gridO);
  chO := MakeChart(Self, Right, 'Effektiv opløsning vs. OSR', 'OSR', 'bit', True);
  SetLogXLabels(chO, '', False);
  sOIdeal := AddLine(chO, 'Ideel N + w', clD, 1, psDash);
  sODith := AddLine(chO, 'Med kvant.- og ditherstøj', clA, 2);
  sONow := AddPoints(chO, 'Valgt w', clA, psCircle);
end;

{ ---------------------------------------------------------- styring }

procedure TMod7Frame.UpdateVisibility;
begin
  edRInit.Enabled := not (chkRCal.Checked or chkRGlobal.Checked);
  edRTC.Enabled := not chkRGlobal.Checked;
  edRTMin.Enabled := not chkRGlobal.Checked;
  edRTMax.Enabled := not chkRGlobal.Checked;
  edAOwn.Enabled := cbACrit.ItemIndex = Ord(aaOwn);
  RestackGroups(Self);
end;

procedure TMod7Frame.InputChanged(Sender: TObject);
begin
  if FUpdating then Exit;
  if (Sender = chkRCal) or (Sender = cbACrit) or (Sender = chkRGlobal) then UpdateVisibility;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TMod7Frame.TimerFired(Sender: TObject);
begin
  FTimer.Enabled := False;
  Recalculate;
end;

procedure TMod7Frame.ResetClick(Sender: TObject);
begin
  ResetToDefaults;
end;

procedure TMod7Frame.SetGlobalESeries(S: TESeries);
begin
  inherited SetGlobalESeries(S);
  if (S = esExact) or FUpdating then Exit;
  FUpdating := True;
  try
    cbSSer.ItemIndex := Ord(S);
  finally
    FUpdating := False;
  end;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TMod7Frame.Recalculate;
begin
  CalcENOB;
  CalcSettle;
  CalcRef;
  CalcOS;
  CalcAA;
end;

{ ============================================================ beregning }

procedure TMod7Frame.CalcENOB;
var
  I: TENOBInput;
  R: TENOBResult;
  k: Integer;
begin
  GridClear(gridE);
  sESINAD.Clear; sESFDR.Clear; sEJit.Clear; sEIdeal.Clear; sENow.Clear;
  sEENOB.Clear; sEENOBNow.Clear;
  I := DefaultENOB;
  I.Bits := spEBits.Value;
  I.VFSpp := edEVfs.Value;
  I.FS := edEFs.Value;
  I.FIn := edEFin.Value;
  I.LeveldBFS := edELvl.Value;
  I.JitterRMS := edETj.Value;
  I.ThermalRMS := edEVn.Value;
  I.INL := edEINL.Value;
  I.DNL := edEDNL.Value;
  I.VRef := edEVref.Value;
  I.RefNoiseRMS := edERefN.Value;
  I.SFDRDatasheet := edESFDR.Value;
  I.SFDRCorner := edEFk.Value;
  I.FSweepMin := edEFMin.Value;
  I.FSweepMax := edEFMax.Value;
  FEIn := I;
  R := AnalyzeENOB(I);
  FE := R;
  if not R.OK then
  begin
    GridRow(gridE, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridE, ['LSB', Eng(R.LSB, 'V')]);
  GridRow(gridE, ['Signal (RMS)', Eng(Sqrt(R.PSig), 'V') + Format('  (%s dBFS)',
    [F2(I.LeveldBFS, '0.0')])]);
  GridRow(gridE, ['Ideel SNR = 6,02N + 1,76', DB(R.SNRIdeal)]);
  for k := 0 to 4 do
    GridRow(gridE, ['  SNR: ' + R.Contribs[k].Name, DB(R.Contribs[k].SNRdB) +
      Format('   (%s %% af støjeffekten)', [F2(R.Contribs[k].SharePct, '0.0')])]);
  GridRow(gridE, ['Samlet støj (RMS, input)', Eng(R.NoiseRMS, 'V') + Format('  = %s LSB',
    [F2(R.NoiseRMS / R.LSB, '0.000')])]);
  GridRow(gridE, ['SNR', DB(R.SNR)]);
  GridRow(gridE, ['SFDR fra INL = 20log(2^(N-1)/INL)', DB(R.SFDRINL, 'dBc')]);
  GridRow(gridE, ['SFDR (anvendt, ved f_in)', DB(R.SFDR, 'dBc')]);
  GridRow(gridE, ['THD ≈ -SFDR (én dominerende spur)', DB(R.THD, 'dBc')]);
  GridRow(gridE, ['SINAD', DB(R.SINAD)]);
  GridRow(gridE, ['ENOB (refereret til fuld skala)', F2(R.ENOB, '0.00') + ' bit']);
  GridRow(gridE, ['ENOB ved det aktuelle niveau', F2(R.ENOBAtLevel, '0.00') + ' bit']);
  if not IsInfinite(R.FJitter1LSB) then
    GridRow(gridE, ['f_in hvor jitter-SNR = ideel SNR', Eng(R.FJitter1LSB, 'Hz')]);
  if I.FIn > I.FS / 2 then
    GridRow(gridE, ['Bemærk', 'f_in > f_s/2: undersampling - S/H-båndbredde og jitter dominerer']);

  SetSeriesData(sESINAD, R.Freq, R.SINADCurve);
  SetSeriesData(sESFDR, R.Freq, R.SFDRCurve);
  SetSeriesData(sEJit, R.Freq, R.SNRJitCurve);
  sEIdeal.AddXY(R.Freq[0], R.SNRIdeal);
  sEIdeal.AddXY(R.Freq[High(R.Freq)], R.SNRIdeal);
  if (I.FIn >= I.FSweepMin) and (I.FIn <= I.FSweepMax) then
  begin
    sENow.AddXY(I.FIn, R.SINAD);
    sEENOBNow.AddXY(I.FIn, R.ENOB);
  end;
  SetSeriesData(sEENOB, R.Freq, R.ENOBCurve);
end;

procedure TMod7Frame.CalcSettle;
var
  I: TSettleInput;
  R: TSettleResult;
  X: TDoubleDynArray;
  k: Integer;
  Tol, RE, CE, TEnd: Double;
  WV: TWCVarArray;
  WR: TWCResult;
  Pf: string;
begin
  GridClear(gridS);
  sSVA.Clear; sSVB.Clear; sSHi.Clear; sSLo.Clear; sSAcq.Clear; sSErr.Clear; sSTol.Clear;
  sSAcqE.Clear;
  I := DefaultSettle;
  I.Bits := spSBits.Value;
  I.VFS := edSVfs.Value;
  I.VIn := edSVin.Value;
  I.VSH0 := edSV0.Value;
  I.ROut := edSRo.Value;
  I.RFilt := edSRf.Value;
  I.CFilt := edSCf.Value;
  I.CSH := edSCsh.Value;
  I.RSw := edSRsw.Value;
  I.TAcq := edSTacq.Value;
  I.TargetLSB := TargetVals[EnsureRange(cbSTarget.ItemIndex, 0, 1)];
  FSSeries := SeriesFromCombo(cbSSer);
  FSIn := I;
  R := AnalyzeSettle(I);
  FS := R;
  if not R.OK then
  begin
    GridRow(gridS, ['Fejl', R.Msg]);
    Exit;
  end;
  Tol := I.TargetLSB * R.LSB;
  GridRow(gridS, ['LSB / krav', Eng(R.LSB, 'V') + ' / ' + Eng(Tol, 'V')]);
  GridRow(gridS, ['Ladningsdelings-dyk (ideel)', Eng(R.DipIdeal, 'V') + Format('  (%s LSB)',
    [F2(R.DipIdeal / R.LSB, '0.0')])]);
  GridRow(gridS, ['Største dyk i V_A (beregnet)', Eng(R.DipActual, 'V')]);
  if IsNan(R.TauFast) then
    GridRow(gridS, ['Tidskonstant (én pol)', Eng(R.TauSlow, 's')])
  else
    GridRow(gridS, ['Tidskonstanter τ_langsom / τ_hurtig', Eng(R.TauSlow, 's') + ' / ' +
      Eng(R.TauFast, 's')]);
  GridRow(gridS, ['Krævet antal τ = ln(ΔV/(k·LSB))', F2(R.NTauReq, '0.00')]);
  GridRow(gridS, ['Krævet τ (én pol) = t_acq/n', Eng(R.TauReq, 's')]);
  if IsInfinite(R.TSettle) then
    GridRow(gridS, ['Indsvingningstid', 'nås ikke'])
  else
    GridRow(gridS, ['Indsvingningstid til ' + TargetItems[EnsureRange(cbSTarget.ItemIndex, 0, 1)],
      Eng(R.TSettle, 's')]);
  if R.Pass then
    GridRow(gridS, ['Restfejl ved t_acq', F2(R.ErrAtTAcqLSB, '0.0000') + ' LSB - OK'])
  else
    GridRow(gridS, ['Restfejl ved t_acq', F2(R.ErrAtTAcqLSB, '0.000') + ' LSB - FOR LANGSOM']);
  GridRow(gridS, ['Filterets -3 dB-frekvens', Eng(R.FCutoff, 'Hz')]);
  { fælles worst-case: R_filt og C_filt (tolerance + TK) }
  WR := SettleWorstCase(I, FGlobalWC, WV);
  if WR.OK then
  begin
    if WR.Max <= I.TargetLSB then Pf := ' - OK' else Pf := ' - FOR LANGSOM i værste hjørne';
    GridRow(gridS, ['Worst-case restfejl ved t_acq', F2(WR.Min, '0.0000') + ' … ' + F2(WR.Max, '0.0000') +
      ' LSB' + Pf + '  (mest ' + WCDominantText(WV, WR) + ')']);
  end
  else if WR.Msg <> '' then
    GridRow(gridS, ['Worst-case restfejl ved t_acq', WR.Msg]);
  if R.RFiltMax <= 0 then
    GridRow(gridS, ['Største R_filt der klarer kravet', 'ingen (driver/switch for langsom)'])
  else
  begin
    RE := ENextDown(R.RFiltMax, FSSeries);
    GridRow(gridS, ['Største R_filt der klarer kravet', Eng(R.RFiltMax, 'Ω') +
      Format('  -> %s %s', [ESeriesNames[FSSeries], Eng(RE, 'Ω')])]);
  end;
  CE := ENextUp(R.CFiltMin20, FSSeries);
  GridRow(gridS, ['Anbefalet C_filt ≥ 20·C_SH', Eng(R.CFiltMin20, 'F') +
    Format('  -> %s %s (C0G)', [ESeriesNames[FSSeries], Eng(CE, 'F')])]);
  if not EIsStandard(I.RFilt, FSSeries) then
    GridRow(gridS, ['R_filt i ' + ESeriesNames[FSSeries], Eng(ENearest(I.RFilt, FSSeries), 'Ω')]);
  if (I.CFilt > 0) and not EIsStandard(I.CFilt, FSSeries) then
    GridRow(gridS, ['C_filt i ' + ESeriesNames[FSSeries], Eng(ENearest(I.CFilt, FSSeries), 'F')]);

  SetLength(X, Length(R.T));
  for k := 0 to High(R.T) do X[k] := R.T[k] * 1e9;
  SetSeriesData(sSVA, X, R.VA);
  SetSeriesData(sSVB, X, R.VB);
  TEnd := X[High(X)];
  sSHi.AddXY(0, I.VIn + Tol); sSHi.AddXY(TEnd, I.VIn + Tol);
  sSLo.AddXY(0, I.VIn - Tol); sSLo.AddXY(TEnd, I.VIn - Tol);
  sSAcq.AddXY(I.TAcq * 1e9, Min(I.VIn, I.VSH0));
  sSAcq.AddXY(I.TAcq * 1e9, Max(I.VIn, I.VSH0));
  SetSeriesData(sSErr, X, R.ErrLSB);
  sSTol.AddXY(0, I.TargetLSB); sSTol.AddXY(TEnd, I.TargetLSB);
  Tol := 1;
  for k := 0 to High(R.ErrLSB) do
    if R.ErrLSB[k] > Tol then Tol := R.ErrLSB[k];
  sSAcqE.AddXY(I.TAcq * 1e9, 1e-4);
  sSAcqE.AddXY(I.TAcq * 1e9, Tol);
end;

procedure TMod7Frame.CalcRef;
var
  I: TRefInput;
  R: TRefResult;
  k: Integer;
  PPMtoLSB, mVperPpm: Double;
  Neg: TDoubleDynArray;
begin
  GridClear(gridR);
  sRWC.Clear; sRRSS.Clear; sRWCn.Clear; sRRSSn.Clear;
  if chkRGlobal.Checked then
  begin
    { fælles worst-case: referencetolerance, -TK og temperaturområde }
    FUpdating := True;
    try
      edRInit.SetValue(FGlobalWC.RefTolPct);
      edRTC.SetValue(FGlobalWC.RefTCppm);
      edRTMin.SetValue(FGlobalWC.TMin);
      edRTMax.SetValue(FGlobalWC.TMax);
    finally
      FUpdating := False;
    end;
  end;
  I := DefaultRef;
  I.VRef := edRV.Value;
  I.Bits := spRBits.Value;
  I.InitialPct := edRInit.Value;
  I.CalInitial := chkRCal.Checked;
  I.TCppm := edRTC.Value;
  I.TMinC := edRTMin.Value;
  I.TMaxC := edRTMax.Value;
  I.TCalC := edRTCal.Value;
  I.LongTermPpm := edRLT.Value;
  I.Hours := edRHours.Value;
  I.HystPpm := edRHyst.Value;
  I.PSRRdB := edRPSRR.Value;
  I.DeltaVSupply := edRDVs.Value;
  FRIn := I;
  R := AnalyzeRef(I);
  FR := R;
  if not R.OK then
  begin
    GridRow(gridR, ['Fejl', R.Msg]);
    Exit;
  end;
  PPMtoLSB := 1e-6 * Power(2, I.Bits);
  mVperPpm := 1e-6 * I.VRef * 1e3;
  for k := 0 to 4 do
    GridRow(gridR, [R.Contribs[k].Name, F2(R.Contribs[k].Ppm, '0.0'),
      F2(R.Contribs[k].Ppm * mVperPpm, '0.0000'), F2(R.Contribs[k].Ppm * PPMtoLSB, '0.00')]);
  GridRow(gridR, ['Worst case (Σ)', F2(R.WCppm, '0.0'), F2(R.WCmV, '0.0000'), F2(R.WCLSB, '0.00')]);
  GridRow(gridR, ['RSS (√Σ²)', F2(R.RSSppm, '0.0'), F2(R.RSSmV, '0.0000'), F2(R.RSSLSB, '0.00')]);
  GridRow(gridR, ['Ækvivalent nøjagtighed, WC / RSS', F2(R.WCBits, '0.0') + ' bit',
    F2(R.RSSBits, '0.0') + ' bit', '']);
  SetSeriesData(sRWC, R.Temp, R.WCCurve);
  SetSeriesData(sRRSS, R.Temp, R.RSSCurve);
  SetLength(Neg, Length(R.WCCurve));
  for k := 0 to High(Neg) do Neg[k] := -R.WCCurve[k];
  SetSeriesData(sRWCn, R.Temp, Neg);
  for k := 0 to High(Neg) do Neg[k] := -R.RSSCurve[k];
  SetSeriesData(sRRSSn, R.Temp, Neg);
end;

procedure TMod7Frame.CalcOS;
var
  I: TOSInput;
  R: TOSResult;
begin
  GridClear(gridO);
  sOIdeal.Clear; sODith.Clear; sONow.Clear;
  I := DefaultOS;
  I.Bits := spOBits.Value;
  I.VFSpp := edOVfs.Value;
  I.FS := edOFs.Value;
  I.ExtraBits := spOW.Value;
  I.NoiseLSB := edONoise.Value;
  FOIn := I;
  R := AnalyzeOS(I);
  FO := R;
  if not R.OK then
  begin
    GridRow(gridO, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridO, ['OSR = 4^w', F2(R.OSR, '0') + Format('  (summér %s samples, skift %d bit)',
    [F2(R.OSR, '0'), I.ExtraBits])]);
  GridRow(gridO, ['SNR-gevinst = 10·log(OSR)', DB(R.GaindB)]);
  GridRow(gridO, ['Ny datarate f_s/OSR', Eng(R.FSNew, 'Hz')]);
  GridRow(gridO, ['Ny Nyquist-båndbredde', Eng(R.BWNew, 'Hz')]);
  GridRow(gridO, ['Ideel opløsning', IntToStr(I.Bits + I.ExtraBits) + ' bit']);
  GridRow(gridO, ['SNR før / efter', DB(R.SNRBefore) + ' / ' + DB(R.SNRAfter)]);
  GridRow(gridO, ['ENOB før / efter', F2(R.ENOBBefore) + ' / ' + F2(R.ENOBAfter) + ' bit']);
  GridRow(gridO, ['Krævet gaussisk støj σ_min', F2(R.DitherSigmaLSB, '0.000') + ' LSB = ' +
    Eng(R.DitherVRMS, 'V') + ' RMS']);
  if R.DitherAddLSB > 0 then
    GridRow(gridO, ['Ekstra dither V_dither,RMS', F2(R.DitherAddLSB, '0.000') + ' LSB = ' +
      Eng(R.DitherAddVRMS, 'V') + ' RMS'])
  else
    GridRow(gridO, ['Ekstra dither V_dither,RMS', '0 (eksisterende støj er tilstrækkelig)']);
  GridRow(gridO, ['Alternativ: ligefordelt dither', Eng(R.UniformVpp, 'V') + ' p-p (1 LSB, ' +
    'f.eks. savtand uden for signalbåndet)']);
  GridRow(gridO, ['LSB', Eng(R.LSB, 'V')]);
  SetSeriesData(sOIdeal, R.W, R.ENOBIdeal);
  SetSeriesData(sODith, R.W, R.ENOBWithDither);
  sONow.AddXY(R.OSR, R.ENOBAfter);
end;

{ ============================================================ eksport }

procedure TMod7Frame.BuildSpice(N: TSpiceNetlist);
var
  I: TSettleInput;
  TStop: Double;
begin
  N.Comment(ModuleTitle);
  if not FS.OK then
  begin
    N.Comment('S/H-indsvingning: ugyldige indtastninger - udeladt');
    Exit;
  end;
  I := FSIn;
  N.Comment('ADC-driver + anti-aliasing RC + sample/hold-switch (kickback og indsvingning).');
  N.Comment(Format('Switch lukker ved t = 0 og åbner ved t_acq = %s; V(sh) holdes derefter.',
    [FormatEng(I.TAcq, 's')]));
  N.Comment(Format('Krav: |V(sh) - %s| < %s ved t_acq (%s LSB).', [FloatToStrDot(I.VIn, 6),
    FormatEng(I.TargetLSB * FS.LSB, 'V'), FloatToStrDot(I.TargetLSB, 3)]));
  N.Line('VIN in 0 DC ' + FloatToStrDot(I.VIn, 9));
  N.Comment('Ideel driver (buffer) med udgangsmodstand');
  N.Line('EDRV drv 0 in 0 1');
  N.Resistor('RDRV', 'drv', 'd1', Max(I.ROut, 1e-3), 'driverens R_out');
  N.Resistor('R701', 'd1', 'a', Max(I.RFilt, 1e-3), 'anti-aliasing R_filt');
  if I.CFilt > 0 then
    N.Capacitor('C701', 'a', '0', I.CFilt, 'anti-aliasing C_filt (C0G)');
  N.Line('SSH a sh ctl 0 SWSH');
  N.Capacitor('CSH', 'sh', '0', I.CSH, 'ADC''ens sample-kondensator');
  N.Line(Format('VCTL ctl 0 PULSE(0 1 0 1p 1p %s %s)', [FormatSpice(I.TAcq),
    FormatSpice(4 * I.TAcq)]));
  N.ModelLine(Format('.model SWSH SW(Ron=%s Roff=1G Vt=0.5 Vh=0)', [FormatSpice(I.RSw)]));
  if I.CFilt > 0 then
    N.Line(Format('.ic V(a)=%s V(d1)=%s V(sh)=%s', [FloatToStrDot(I.VIn, 9),
      FloatToStrDot(I.VIn, 9), FloatToStrDot(I.VSH0, 9)]))
  else
    N.Line(Format('.ic V(sh)=%s', [FloatToStrDot(I.VSH0, 9)]));
  TStop := 1.5 * I.TAcq;
  N.AnalysisLine(Format('.tran %s %s 0 %s uic', [FormatSpice(TStop / 3000), FormatSpice(TStop),
    FormatSpice(TStop / 3000)]));
  N.Probe('V(a) V(sh)');
end;

procedure TMod7Frame.BuildBOM(var L: TBOMList);
var
  Grp: string;
  RE, CE: Double;
begin
  if not FS.OK then Exit;
  Grp := 'ADC-frontend';
  RE := ENearest(Max(FSIn.RFilt, 1e-3), FSSeries);
  BOMAdd(L, 'R701', 'Modstand', FormatEng(RE, 'Ω', 4), RE, ESeriesNames[FSSeries], '0603',
    Format('Anti-aliasing R_filt, f_c = %s', [FormatEng(FS.FCutoff, 'Hz', 3)]), Grp);
  if FSIn.CFilt > 0 then
  begin
    CE := ENearest(FSIn.CFilt, FSSeries);
    BOMAdd(L, 'C701', 'Kondensator', FormatEng(CE, 'F', 4), CE, ESeriesNames[FSSeries], '0603',
      Format('Anti-aliasing/ladningsreservoir, C0G/NP0, >= %s', [FormatEng(FS.CFiltMin20, 'F', 3)]),
      Grp);
  end;
end;

procedure TMod7Frame.BuildCHeader(H: TCHeaderWriter);
begin
  H.Section(ModuleTitle);
  if FE.OK then
  begin
    H.DefineInt('EE_ADC_BITS', FEIn.Bits);
    H.DefineFloat('EE_ADC_VFS_PP_V', FEIn.VFSpp);
    H.DefineFloat('EE_ADC_LSB_V', FE.LSB);
    H.DefineFloat('EE_ADC_FS_HZ', FEIn.FS);
    H.DefineFloat('EE_ADC_FIN_HZ', FEIn.FIn);
    H.DefineFloat('EE_ADC_SNR_DB', FE.SNR);
    if not IsInfinite(FE.SFDR) then H.DefineFloat('EE_ADC_SFDR_DBC', FE.SFDR);
    H.DefineFloat('EE_ADC_SINAD_DB', FE.SINAD);
    H.DefineFloat('EE_ADC_ENOB_BITS', FE.ENOB, 'refereret til fuld skala');
  end;
  if FS.OK then
  begin
    H.DefineFloat('EE_ADC_RFILT_OHM', ENearest(Max(FSIn.RFilt, 1e-3), FSSeries), 'R701');
    if FSIn.CFilt > 0 then H.DefineFloat('EE_ADC_CFILT_F', ENearest(FSIn.CFilt, FSSeries), 'C701');
    H.DefineFloat('EE_ADC_TACQ_S', FSIn.TAcq);
    if not IsInfinite(FS.TSettle) then H.DefineFloat('EE_ADC_TSETTLE_S', FS.TSettle);
    H.DefineInt('EE_ADC_SETTLE_OK', Ord(FS.Pass));
  end;
  if FR.OK then
  begin
    H.DefineFloat('EE_ADC_VREF_V', FRIn.VRef);
    H.DefineFloat('EE_ADC_VREF_ERR_WC_PPM', FR.WCppm);
    H.DefineFloat('EE_ADC_VREF_ERR_RSS_PPM', FR.RSSppm);
    H.DefineFloat('EE_ADC_VREF_ERR_WC_LSB', FR.WCLSB);
  end;
  if FO.OK then
  begin
    H.DefineInt('EE_ADC_OS_EXTRA_BITS', FOIn.ExtraBits);
    H.DefineInt('EE_ADC_OS_RATIO', Round(FO.OSR), 'summér så mange samples');
    H.DefineInt('EE_ADC_OS_SHIFT', FOIn.ExtraBits, 'højreskift efter summering');
    H.DefineFloat('EE_ADC_OS_RATE_HZ', FO.FSNew);
    H.DefineFloat('EE_ADC_OS_DITHER_VRMS', FO.DitherVRMS, 'minimum gaussisk støj');
  end;
end;

{ ============================================================ tilstand }

procedure TMod7Frame.SaveState(Obj: TJSONObject);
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

procedure TMod7Frame.LoadState(Obj: TJSONObject);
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
    { projekter fra før Etape 15 beholder deres egne referencedata }
    if (Obj.Find('r_wcg') = nil) and (Obj.Find('r_init') <> nil) then chkRGlobal.Checked := False;
  finally
    FUpdating := False;
  end;
  UpdateVisibility;
  Recalculate;
end;

procedure TMod7Frame.ResetToDefaults;
var
  E: TENOBInput;
  S: TSettleInput;
  R: TRefInput;
  O: TOSInput;
  AA: TAAInput;
begin
  AA := DefaultAA;
  E := DefaultENOB;
  S := DefaultSettle;
  R := DefaultRef;
  O := DefaultOS;
  FUpdating := True;
  try
    spEBits.Value := E.Bits; edEVfs.SetValue(E.VFSpp); edEFs.SetValue(E.FS);
    edEFin.SetValue(E.FIn); edELvl.SetValue(E.LeveldBFS); edETj.SetValue(E.JitterRMS);
    edEVn.SetValue(E.ThermalRMS); edEINL.SetValue(E.INL); edEDNL.SetValue(E.DNL);
    edEVref.SetValue(E.VRef); edERefN.SetValue(E.RefNoiseRMS);
    edESFDR.SetValue(E.SFDRDatasheet); edEFk.SetValue(E.SFDRCorner);
    edEFMin.SetValue(E.FSweepMin); edEFMax.SetValue(E.FSweepMax);
    spSBits.Value := S.Bits; edSVfs.SetValue(S.VFS); edSVin.SetValue(S.VIn);
    edSV0.SetValue(S.VSH0); edSRo.SetValue(S.ROut); edSRf.SetValue(S.RFilt);
    edSCf.SetValue(S.CFilt); edSCsh.SetValue(S.CSH); edSRsw.SetValue(S.RSw);
    edSTacq.SetValue(S.TAcq); cbSTarget.ItemIndex := 1;
    edAFmax.SetValue(AA.FMax); edAFs.SetValue(AA.FS); cbACrit.ItemIndex := Ord(AA.Criterion);
    edAOwn.SetValue(AA.OwnDB); edAInt.SetValue(AA.InterfDBFS); edAAp.SetValue(AA.ApDB);
    gridAA.Row := 1;
    if FGlobalSeries = esExact then cbSSer.ItemIndex := Ord(esE96)
    else cbSSer.ItemIndex := Ord(FGlobalSeries);
    edRV.SetValue(R.VRef); spRBits.Value := R.Bits; edRInit.SetValue(R.InitialPct);
    chkRCal.Checked := R.CalInitial; edRTC.SetValue(R.TCppm); edRTMin.SetValue(R.TMinC);
    edRTMax.SetValue(R.TMaxC); edRTCal.SetValue(R.TCalC); edRLT.SetValue(R.LongTermPpm);
    edRHours.SetValue(R.Hours); edRHyst.SetValue(R.HystPpm); edRPSRR.SetValue(R.PSRRdB);
    edRDVs.SetValue(R.DeltaVSupply);
    chkRGlobal.Checked := True;
    spOBits.Value := O.Bits; edOVfs.SetValue(O.VFSpp); edOFs.SetValue(O.FS);
    spOW.Value := O.ExtraBits; edONoise.SetValue(O.NoiseLSB);
  finally
    FUpdating := False;
  end;
  UpdateVisibility;
  Recalculate;
end;

procedure TMod7Frame.SetGlobalWorstCase(const S: TWCSettings);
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
