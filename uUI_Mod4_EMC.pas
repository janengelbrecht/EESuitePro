{ ============================================================================
  EE-Suite Pro  -  uUI_Mod4_EMC.pas
  Modul 4 GUI: EMC, EMI og ESD.

  Faneblade:
    1. Knæfrekvens ...... f_knee, kritisk længde, trapez-spektrum
    2. Udstråling ....... DM-sløjfe og CM-kabel i dBuV/m mod CISPR 32 / FCC 15
    3. Crosstalk ........ NEXT/FEXT (mV og dB), 3W- og 20H-regler
    4. Skærmning ........ SE for plader (A + R + B), åbninger, lambda/20, vias
    5. Ferritperle ...... Z(f) med DC-forspænding, filter med shunt-C
    6. CM-drossel ....... Z_cm, indsættelsestab, mætning
    7. ESD .............. IEC 61000-4-2 strøm, TVS + spor + IC-ben, gnistgab
    8. Ledningsbåren EMI  SMPS-indgangsstrøm ved LISN mod CISPR 32, L/pi-filter,
                          dæmpning og Middlebrook-stabilitet (Etape 16)
  ============================================================================ }
unit uUI_Mod4_EMC;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Types, Controls, StdCtrls, ExtCtrls, ComCtrls, Graphics,
  Forms, Grids, Spin, fpjson,
  TAGraph, TASeries, TATypes,
  uCore_UnitParser, uCore_ESeries, uCore_Export, uCore_WorstCase, uUI_ModuleBase, uCore_CompDB, uUI_CompDB,
  uEngine_Mod2_PCBSI, uEngine_Mod4_EMC, uEngine_Mod4_ESD, uEngine_Mod4_CondEMI;

type
  TM4StateItem = record
    Key: string;
    Ctl: TControl;
  end;

  TMod4Frame = class(TEEModuleFrame)
  private
    FPages: TPageControl;
    FTimer: TTimer;
    FUpdating: Boolean;
    FState: array of TM4StateItem;
    { knæ }
    edKTr, edKEps, edKLen, edKF, edKD, edKA: TEngEdit;
    gridK: TStringGrid;
    chK: TChart;
    sKEnv, sKHarm, sKKnee: TLineSeries;
    FK: TKneeResult;
    FKIn: TKneeInput;
    { udstråling }
    edRI, edRF, edRD, edRTr, edRArea, edRCab, edRLg, edRZa, edRDist, edRFMin, edRFMax: TEngEdit;
    cbRStd, cbRCls: TComboBox;
    gridR: TStringGrid;
    chR, chRI: TChart;
    sRLim, sRDM, sRCM, sRTot, sREnvDM, sREnvCM, sRICm: TLineSeries;
    FR: TRadResult;
    FRIn: TRadInput;
    { crosstalk }
    cbXS: TComboBox;
    edXW, edXS, edXH, edXH2, edXT, edXEr, edXLen, edXVa, edXTr, edXPH: TEngEdit;
    gridX: TStringGrid;
    chX: TChart;
    sXNext, sXFext, sXNow: TLineSeries;
    FX: TXtalkResult;
    FXIn: TXtalkInput;
    { skærmning }
    cbSM, cbSF: TComboBox;
    edSSig, edSMu, edST, edSDist, edSSlot, edSDepth, edSFMax, edSEr, edSTarget: TEngEdit;
    seSN: TSpinEdit;
    gridS: TStringGrid;
    chS: TChart;
    sSA, sSR, sSB, sSSE, sSSlot, sSTot: TLineSeries;
    FS: TShieldResult;
    FSIn: TShieldInput;
    { ferrit }
    edBZ100, edBZMax, edBFp, edBRdc, edBI50, edBIdc, edBIr, edBC, edBESR, edBESL,
      edBRs, edBRL: TEngEdit;
    gridB: TStringGrid;
    chBZ, chBIL: TChart;
    sBZ0, sBZB, sBIL0, sBILB: TLineSeries;
    FB: TBeadResult;
    FBIn: TBeadInput;
    { CM-drossel }
    edCAL, edCLk, edCCw, edCRp, edCAe, edCBs, edCIcm, edCIdm, edCZs, edCZl: TEngEdit;
    seCN: TSpinEdit;
    gridC: TStringGrid;
    chCZ, chCIL: TChart;
    sCZ, sCIL: TLineSeries;
    FC: TChokeResult;
    FCIn: TChokeInput;
    { ESD }
    cbEMode, cbELevel: TComboBox;
    edEV, edECA, edELt, edERt, edECt, edEVbr, edERd, edELtr, edERs, edECp, edEVic, edERic,
      edEVmax, edETEnd: TEngEdit;
    chkETvs, chkEBi: TCheckBox;
    edGGap, edGAlt, edGEta, edGVw, edGMar, edGVt: TEngEdit;
    gridE: TStringGrid;
    chEI, chEV: TChart;
    sEI, sEIT, sEIC, sEVA, sEVP, sEVmax: TLineSeries;
    FE: TESDResult;
    FEIn: TESDInput;
    FG: TSparkResult;
    FGIn: TSparkInput;
    { ledningsbåren EMI }
    cbNWave, cbNFilt, cbNCls: TComboBox;
    edNFsw, edND, edND2, edNIv, edNIp, edNTr, edNCin, edNCinESR, edNCinESL, edNLf, edNLfDCR,
      edNCf, edNCfESR, edNCfESL, edNDampN, edNRd, edNCd, edNMar, edNVin, edNPout, edNEff,
      edNStab: TEngEdit;
    chkNLAuto, chkNDamp, chkNDampAuto: TCheckBox;
    gridN: TStringGrid;
    chN, chNZ: TChart;
    sNUnf, sNFilt, sNQP, sNAV, sNZo, sNZin: TLineSeries;
    FN: TEMIResult;
    FNIn: TEMIInput;

    procedure Reg(const Key: string; C: TControl);
    function MakeLeft(Tab: TTabSheet): TPanel;
    function RightPanel(Tab: TTabSheet): TPanel;
    procedure AddSplitTop(AParent: TWinControl; Above: TControl);
    function MakeResGrid(AParent: TWinControl; AHeight: Integer): TStringGrid;
    procedure BuildKneeTab(Tab: TTabSheet);
    procedure BuildRadTab(Tab: TTabSheet);
    procedure BuildXtalkTab(Tab: TTabSheet);
    procedure BuildShieldTab(Tab: TTabSheet);
    procedure BuildBeadTab(Tab: TTabSheet);
    procedure BuildChokeTab(Tab: TTabSheet);
    procedure BuildESDTab(Tab: TTabSheet);
    procedure BuildCEMITab(Tab: TTabSheet);
    procedure UpdateVisibility;
    procedure InputChanged(Sender: TObject);
    procedure TVSApplied(Sender: TObject);
    procedure LevelChanged(Sender: TObject);
    procedure TimerFired(Sender: TObject);
    procedure ResetClick(Sender: TObject);
    procedure Recalculate;
    procedure CalcKnee;
    procedure CalcRad;
    procedure CalcXtalk;
    procedure CalcShield;
    procedure CalcBead;
    procedure CalcChoke;
    procedure CalcESD;
    procedure CalcCEMI;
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
    function ReceiveData(Data: TJSONObject): Boolean; override;
  end;

implementation

const
  clDM = TColor($00C06000);
  clCM = TColor($000080FF);
  clLim = TColor($002020D0);
  clGreen = TColor($0000A000);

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

function DB(const V: Double): string;
begin
  if IsNan(V) then Exit('—');
  if IsInfinite(V) then
  begin
    if V > 0 then Exit('∞') else Exit('-∞');
  end;
  Result := FormatFloat('0.0', V) + ' dB';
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

function Scaled(const A: TDoubleDynArray; K: Double): TDoubleDynArray;
var
  i: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for i := 0 to High(A) do Result[i] := A[i] * K;
end;

function ClipHigh(const A: TDoubleDynArray; Lim: Double): TDoubleDynArray;
var
  i: Integer;
begin
  Result := Copy(A);
  for i := 0 to High(Result) do
    if not IsNan(Result[i]) and (Result[i] > Lim) then Result[i] := Lim;
end;

{ =========================================================== TMod4Frame == }

constructor TMod4Frame.Create(AOwner: TComponent);
var
  T: array[0..7] of TTabSheet;
  i: Integer;
const
  Captions: array[0..7] of string = ('Knæfrekvens', 'Udstråling', 'Crosstalk',
    'Skærmning', 'Ferritperle', 'CM-drossel', 'ESD', 'Ledningsbåren EMI');
begin
  inherited Create(AOwner);
  FUpdating := True;
  FPages := TPageControl.Create(Self);
  FPages.Parent := Self;
  FPages.Align := alClient;
  for i := 0 to 7 do
  begin
    T[i] := FPages.AddTabSheet;
    T[i].Caption := Captions[i];
  end;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 300;
  FTimer.OnTimer := @TimerFired;
  BuildKneeTab(T[0]);
  BuildRadTab(T[1]);
  BuildXtalkTab(T[2]);
  BuildShieldTab(T[3]);
  BuildBeadTab(T[4]);
  BuildChokeTab(T[5]);
  BuildESDTab(T[6]);
  BuildCEMITab(T[7]);
  MakePlain([edND, edND2, edNDampN, edNMar, edNEff, edNStab, edKEps, edKD, edKA, edRD, edRArea, edRCab, edRZa, edRDist, edXW, edXS, edXH,
    edXH2, edXT, edXEr, edXLen, edXVa, edXPH, edSSig, edSMu, edST, edSDist, edSSlot,
    edSDepth, edSEr, edSTarget, edBZ100, edBZMax, edBRdc, edBI50, edBIdc, edBIr,
    edCLk, edCAe, edCBs, edCIcm, edCIdm, edCZs, edCZl, edEV, edEVbr, edERd, edEVic, edERic,
    edEVmax, edGGap, edGAlt, edGEta, edGVw, edGMar, edGVt]);
  FPages.ActivePageIndex := 0;
  FUpdating := False;
  UpdateVisibility;
  FTimer.Enabled := True;
end;

function TMod4Frame.ModuleID: string;
begin
  Result := 'mod4_emc';
end;

function TMod4Frame.ModuleTitle: string;
begin
  Result := 'Modul 4: EMC, EMI & ESD';
end;

function TMod4Frame.SupportsSpice: Boolean;
begin
  Result := True;
end;

function TMod4Frame.SupportsBOM: Boolean;
begin
  Result := True;
end;

function TMod4Frame.SupportsCHeader: Boolean;
begin
  Result := True;
end;

procedure TMod4Frame.Reg(const Key: string; C: TControl);
begin
  SetLength(FState, Length(FState) + 1);
  FState[High(FState)].Key := Key;
  FState[High(FState)].Ctl := C;
end;

function TMod4Frame.MakeLeft(Tab: TTabSheet): TPanel;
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

function TMod4Frame.RightPanel(Tab: TTabSheet): TPanel;
begin
  Result := TPanel.Create(Self);
  Result.Parent := Tab;
  Result.Align := alClient;
  Result.BevelOuter := bvNone;
  Result.Caption := '';
end;

procedure TMod4Frame.AddSplitTop(AParent: TWinControl; Above: TControl);
var
  Spl: TSplitter;
begin
  Spl := TSplitter.Create(Self);
  Spl.Parent := AParent;
  Spl.Align := alTop;
  Spl.Top := Above.Top + Above.Height + 1;
  Spl.Height := Px(5);
end;

function TMod4Frame.MakeResGrid(AParent: TWinControl; AHeight: Integer): TStringGrid;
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

{ ----------------------------------------------------------- knæfrekvens }

procedure TMod4Frame.BuildKneeTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TKneeInput;
begin
  D := DefaultKnee;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Signal');
  edKTr := MakeEngEdit(G, 'Stigetid t_r (10-90%)', 's', D.Tr, @InputChanged);
  edKF := MakeEngEdit(G, 'Klokfrekvens', 'Hz', D.Freq, @InputChanged);
  edKD := MakeEngEdit(G, 'Duty cycle', '', D.Duty, @InputChanged);
  edKA := MakeEngEdit(G, 'Amplitude', 'V', D.Amp, @InputChanged);
  Reg('k_tr', edKTr); Reg('k_f', edKF); Reg('k_d', edKD); Reg('k_a', edKA);
  G := MakeGroup(SB, 'Leder');
  edKEps := MakeEngEdit(G, 'eps_eff', '', D.EpsEff, @InputChanged);
  edKLen := MakeEngEdit(G, 'Sporlængde', 'm', D.TraceLen, @InputChanged);
  MakeInfoLabel(G, 'Typisk eps_eff: microstrip på FR-4 ≈ 3.0-3.4, stripline ≈ eps_r (4.0-4.4). ' +
    'Brug Modul 2 for en præcis værdi.');
  Reg('k_eps', edKEps); Reg('k_len', edKLen);
  MakeInfoLabel(SB, 'f_knee = 0.5/t_r er den frekvens, hvor trapez-spektret er faldet ' +
    'markant under 1/f-asymptoten; frekvensindholdet over f_knee påvirker ikke ' +
    'flanken væsentligt. Sporet er elektrisk langt, når 2·TD > t_r.');
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridK := MakeResGrid(Right, Px(300));
  AddSplitTop(Right, gridK);
  chK := MakeChart(Self, Right, 'Trapez-spektrum (amplitude af harmoniske)', 'Frekvens',
    'Amplitude [dB re 1 V]', True);
  sKEnv := AddLine(chK, 'Indhylning (-20/-40 dB/dek)', clEnvelope, 2, psDash);
  sKHarm := AddPoints(chK, 'Harmoniske', clIdeal, psCircle);
  sKKnee := AddLine(chK, 'f_knee', clReal, 2, psDot);
end;

{ ------------------------------------------------------------ udstråling }

procedure TMod4Frame.BuildRadTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TRadInput;
begin
  D := DefaultRad;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Kilde (trapezstrøm)');
  edRI := MakeEngEdit(G, 'Strømamplitude I', 'A', D.IPk, @InputChanged);
  edRF := MakeEngEdit(G, 'Grundfrekvens', 'Hz', D.Freq, @InputChanged);
  edRD := MakeEngEdit(G, 'Duty cycle', '', D.Duty, @InputChanged);
  edRTr := MakeEngEdit(G, 'Stigetid t_r', 's', D.Tr, @InputChanged);
  Reg('r_i', edRI); Reg('r_f', edRF); Reg('r_d', edRD); Reg('r_tr', edRTr);
  G := MakeGroup(SB, 'Differential mode (sløjfe)');
  edRArea := MakeEngEdit(G, 'Sløjfeareal', 'mm²', D.LoopArea * 1e6, @InputChanged);
  MakeInfoLabel(G, 'Areal mellem signalleder og returstrøm. Over et jordplan: ' +
    'sporlængde × afstand til planet.');
  Reg('r_area', edRArea);
  G := MakeGroup(SB, 'Common mode (kabel)');
  edRCab := MakeEngEdit(G, 'Kabellængde', 'm', D.CableLen, @InputChanged);
  edRLg := MakeEngEdit(G, 'Jordinduktans L_gnd', 'H', D.LGnd, @InputChanged);
  edRZa := MakeEngEdit(G, 'Antenneimpedans', 'Ω', D.ZAnt, @InputChanged);
  MakeInfoLabel(G, 'CM-spændingen er faldet over jordforbindelsen mellem kabel og ' +
    'kreds: V_cm = 2πf·L_gnd·I_n. Kablet virker som monopol (L_eff ≤ λ/4).');
  Reg('r_cab', edRCab); Reg('r_lg', edRLg); Reg('r_za', edRZa);
  G := MakeGroup(SB, 'Grænseværdi');
  cbRStd := MakeCombo(G, 'Standard', [EmiStdNames[esCISPR32], EmiStdNames[esFCC15]],
    Ord(D.Std), @InputChanged);
  cbRCls := MakeCombo(G, 'Klasse', [EmiClassNames[ecA], EmiClassNames[ecB]], Ord(D.Cls),
    @InputChanged);
  edRDist := MakeEngEdit(G, 'Måleafstand', 'm', D.Dist, @InputChanged);
  edRFMin := MakeEngEdit(G, 'f min', 'Hz', D.FMin, @InputChanged);
  edRFMax := MakeEngEdit(G, 'f max', 'Hz', D.FMax, @InputChanged);
  MakeInfoLabel(G, 'Grænserne omregnes til den valgte afstand med 20·log(d_ref/d). ' +
    '30-1000 MHz: kvasi-peak; over 1 GHz: middelværdi.');
  Reg('r_std', cbRStd); Reg('r_cls', cbRCls); Reg('r_dist', edRDist);
  Reg('r_fmin', edRFMin); Reg('r_fmax', edRFMax);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridR := MakeResGrid(Right, Px(230));
  AddSplitTop(Right, gridR);
  chRI := MakeChart(Self, Right, 'Største tilladte CM-strøm pr. harmonisk', 'Frekvens',
    'I_cm [dBµA]', True);
  chRI.Align := alBottom;
  chRI.Height := Px(200);
  sRICm := AddLine(chRI, 'I_cm,max', clCM, 2);
  chR := MakeChart(Self, Right, 'Udstrålet feltstyrke', 'Frekvens', 'E [dBµV/m]', True);
  sRLim := AddLine(chR, 'Grænse', clLim, 2);
  sREnvDM := AddLine(chR, 'DM indhylning', clDM, 1, psDash);
  sREnvCM := AddLine(chR, 'CM indhylning', clCM, 1, psDash);
  sRDM := AddPoints(chR, 'DM', clDM, psCircle);
  sRCM := AddPoints(chR, 'CM', clCM, psDiamond);
  sRTot := AddPoints(chR, 'Sum', TColor($00202020), psCross);
end;

{ ------------------------------------------------------------- crosstalk }

procedure TMod4Frame.BuildXtalkTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TXtalkInput;
begin
  D := DefaultXtalk;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Koblet geometri');
  cbXS := MakeCombo(G, 'Struktur', ['Kantkoblet microstrip', 'Kantkoblet stripline'], 0,
    @InputChanged);
  edXW := MakeEngEdit(G, 'Banebredde W', 'mm', D.Geom.W * 1e3, @InputChanged);
  edXS := MakeEngEdit(G, 'Gap S (kant-kant)', 'mm', D.Geom.S * 1e3, @InputChanged);
  edXH := MakeEngEdit(G, 'Dielektrikum H (under)', 'mm', D.Geom.H * 1e3, @InputChanged);
  edXH2 := MakeEngEdit(G, 'Dielektrikum H2 (over)', 'mm', D.Geom.H2 * 1e3, @InputChanged);
  edXT := MakeEngEdit(G, 'Kobbertykkelse', 'µm', D.Geom.T * 1e6, @InputChanged);
  edXEr := MakeEngEdit(G, 'eps_r', '', D.Geom.Er, @InputChanged);
  MakeInfoLabel(G, 'Z0e, Z0o og eps_e/eps_o beregnes med Modul 2''s koblede-linje-modeller ' +
    '(Kirschning-Jansen / Cohn).');
  Reg('x_s', cbXS); Reg('x_w', edXW); Reg('x_gap', edXS); Reg('x_h', edXH); Reg('x_h2', edXH2);
  Reg('x_t', edXT); Reg('x_er', edXEr);
  G := MakeGroup(SB, 'Signal');
  edXLen := MakeEngEdit(G, 'Parallel længde', 'mm', D.Len * 1e3, @InputChanged);
  edXVa := MakeEngEdit(G, 'Aggressor-sving V_a', 'V', D.Va, @InputChanged);
  edXTr := MakeEngEdit(G, 'Stigetid t_r', 's', D.Tr, @InputChanged);
  MakeInfoLabel(G, 'Offerlinjen antages termineret i begge ender (svagt koblede linjer).');
  Reg('x_len', edXLen); Reg('x_va', edXVa); Reg('x_tr', edXTr);
  G := MakeGroup(SB, '20H-reglen');
  edXPH := MakeEngEdit(G, 'Plan-afstand H', 'mm', D.PlaneH * 1e3, @InputChanged);
  Reg('x_ph', edXPH);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridX := MakeResGrid(Right, Px(330));
  AddSplitTop(Right, gridX);
  chX := MakeChart(Self, Right, 'Crosstalk som funktion af gap', 'Gap / W', 'Spænding [mV]', True);
  SetLogXLabels(chX, '', True);
  sXNext := AddLine(chX, 'NEXT', clIdeal, 2);
  sXFext := AddLine(chX, '|FEXT|', clEnvelope, 2);
  sXNow := AddPoints(chX, 'Aktuelt gap', clReal, psDiamond);
end;

{ ------------------------------------------------------------- skærmning }

procedure TMod4Frame.BuildShieldTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TShieldInput;
  Items: array of string;
  m: TShieldMat;
  ft: TFieldType;
begin
  D := DefaultShield;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Materiale');
  Items := nil;
  for m := Low(TShieldMat) to High(TShieldMat) do
  begin
    SetLength(Items, Length(Items) + 1);
    Items[High(Items)] := ShieldMatNames[m];
  end;
  cbSM := MakeCombo(G, 'Materiale', Items, Ord(D.Mat), @InputChanged);
  edSSig := MakeEngEdit(G, 'σ relativ til Cu', '', D.SigmaR, @InputChanged);
  edSMu := MakeEngEdit(G, 'µ_r', '', D.MuR, @InputChanged);
  edST := MakeEngEdit(G, 'Pladetykkelse', 'mm', D.Thick * 1e3, @InputChanged);
  MakeInfoLabel(G, 'Stål og mu-metal: µ_r falder kraftigt over ca. 100 kHz-1 MHz; ' +
    'værdien gælder ved lav frekvens.');
  Reg('s_mat', cbSM); Reg('s_sig', edSSig); Reg('s_mu', edSMu); Reg('s_t', edST);
  G := MakeGroup(SB, 'Felt');
  Items := nil;
  for ft := Low(TFieldType) to High(TFieldType) do
  begin
    SetLength(Items, Length(Items) + 1);
    Items[High(Items)] := FieldTypeNames[ft];
  end;
  cbSF := MakeCombo(G, 'Bølgetype', Items, Ord(D.Field), @InputChanged);
  edSDist := MakeEngEdit(G, 'Kildeafstand r', 'mm', D.Dist * 1e3, @InputChanged);
  Reg('s_field', cbSF); Reg('s_dist', edSDist);
  G := MakeGroup(SB, 'Åbninger');
  edSSlot := MakeEngEdit(G, 'Største åbning L', 'mm', D.SlotLen * 1e3, @InputChanged);
  seSN := MakeSpin(G, 'Antal ens åbninger', 1, 10000, D.NHoles, @InputChanged);
  edSDepth := MakeEngEdit(G, 'Dybde (skorsten)', 'mm', D.SlotDepth * 1e3, @InputChanged);
  MakeInfoLabel(G, 'L = 0 betyder ingen åbninger. SE_a = 20·log(λ/2L) − 10·log(n) + 27.3·d/L.');
  Reg('s_slot', edSSlot); Reg('s_n', seSN); Reg('s_depth', edSDepth);
  G := MakeGroup(SB, 'Krav og PCB');
  edSFMax := MakeEngEdit(G, 'Højeste frekvens', 'Hz', D.FMax, @InputChanged);
  edSTarget := MakeEngEdit(G, 'Mål for SE', 'dB', D.TargetSE, @InputChanged);
  edSEr := MakeEngEdit(G, 'eps_r (via-stitching)', '', D.EpsR, @InputChanged);
  Reg('s_fmax', edSFMax); Reg('s_target', edSTarget); Reg('s_er', edSEr);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridS := MakeResGrid(Right, Px(330));
  AddSplitTop(Right, gridS);
  chS := MakeChart(Self, Right, 'Skærmningseffektivitet (vist op til 300 dB)', 'Frekvens',
    'SE [dB]', True);
  sSA := AddLine(chS, 'Absorption A', clGreen, 1, psDash);
  sSR := AddLine(chS, 'Refleksion R', clEnvelope, 1, psDash);
  sSB := AddLine(chS, 'Multirefleksion B', clGray, 1, psDot);
  sSSE := AddLine(chS, 'Plade SE', clIdeal, 2);
  sSSlot := AddLine(chS, 'Åbninger', TColor($00A000A0), 1, psDashDot);
  sSTot := AddLine(chS, 'Samlet', clReal, 2);
end;

{ ------------------------------------------------------------ ferritperle }

procedure TMod4Frame.BuildBeadTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TBeadInput;
begin
  D := DefaultBead;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Datablad');
  edBZ100 := MakeEngEdit(G, '|Z| @ 100 MHz', 'Ω', D.Z100, @InputChanged);
  edBZMax := MakeEngEdit(G, '|Z| maksimum', 'Ω', D.ZMax, @InputChanged);
  edBFp := MakeEngEdit(G, 'Frekvens for maksimum', 'Hz', D.FPeak, @InputChanged);
  edBRdc := MakeEngEdit(G, 'R_dc', 'Ω', D.Rdc, @InputChanged);
  edBIr := MakeEngEdit(G, 'Mærkestrøm', 'A', D.IRated, @InputChanged);
  edBI50 := MakeEngEdit(G, 'Strøm hvor L halveres', 'A', D.I50, @InputChanged);
  MakeInfoLabel(G, 'Model: R_dc + (L ∥ R ∥ C), tilpasset |Z|-maks og |Z| @ 100 MHz. ' +
    'DC-forspænding: L og R skaleres med 1/(1+(I/I_50)²) - aflæs I_50 af databladets ' +
    'Z-mod-DC-kurve.');
  Reg('b_z100', edBZ100); Reg('b_zmax', edBZMax); Reg('b_fp', edBFp); Reg('b_rdc', edBRdc);
  Reg('b_ir', edBIr); Reg('b_i50', edBI50);
  G := MakeGroup(SB, 'Drift og filter');
  edBIdc := MakeEngEdit(G, 'DC-strøm', 'A', D.IDC, @InputChanged);
  edBC := MakeEngEdit(G, 'Shunt-C efter perlen', 'F', D.CShunt, @InputChanged);
  edBESR := MakeEngEdit(G, 'ESR', 'Ω', D.CESR, @InputChanged);
  edBESL := MakeEngEdit(G, 'ESL', 'H', D.CESL, @InputChanged);
  edBRs := MakeEngEdit(G, 'Kildeimpedans R_s', 'Ω', D.Rs, @InputChanged);
  edBRL := MakeEngEdit(G, 'Lastimpedans R_L', 'Ω', D.RL, @InputChanged);
  MakeInfoLabel(G, 'Perlens lavfrekvente induktans danner LC-resonans med shunt-C. ' +
    'Q > 1 giver forstærkning (støjforøgelse) ved f_res.');
  Reg('b_idc', edBIdc); Reg('b_c', edBC); Reg('b_esr', edBESR); Reg('b_esl', edBESL);
  Reg('b_rs', edBRs); Reg('b_rl', edBRL);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridB := MakeResGrid(Right, Px(270));
  AddSplitTop(Right, gridB);
  chBIL := MakeChart(Self, Right, 'Indsættelsestab, perle + shunt-C', 'Frekvens', 'IL [dB]', True);
  chBIL.Align := alBottom;
  chBIL.Height := Px(230);
  sBIL0 := AddLine(chBIL, 'Uden DC', clGray, 1, psDash);
  sBILB := AddLine(chBIL, 'Med DC-forspænding', clIdeal, 2);
  chBZ := MakeChart(Self, Right, 'Perlens impedans', 'Frekvens', '|Z| [Ω]', True);
  MakeLogY(chBZ, 'Ω');
  sBZ0 := AddLine(chBZ, 'Uden DC', clGray, 1, psDash);
  sBZB := AddLine(chBZ, 'Med DC-forspænding', clIdeal, 2);
end;

{ ---------------------------------------------------- ledningsbåren EMI }

procedure TMod4Frame.BuildCEMITab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TEMIInput;
  W: TEMIWave;
  F: TEMIFilter;
  Items: TStringArray;
begin
  D := DefaultEMI;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Støjkilde: konverterens indgangsstrøm');
  SetLength(Items, Ord(High(TEMIWave)) + 1);
  for W := Low(TEMIWave) to High(TEMIWave) do Items[Ord(W)] := EMIWaveNames[W];
  cbNWave := MakeCombo(G, 'Bølgeform', Items, Ord(D.Wave), @InputChanged);
  edNFsw := MakeEngEdit(G, 'Switchfrekvens f_sw', 'Hz', D.Fsw, @InputChanged);
  edND := MakeEngEdit(G, 'Duty cycle D', '', D.D, @InputChanged);
  edND2 := MakeEngEdit(G, 'Faldandel D2 (0 = 1 - D)', '', D.D2, @InputChanged);
  edNIv := MakeEngEdit(G, 'Startstrøm I_dal', 'A', D.IValley, @InputChanged);
  edNIp := MakeEngEdit(G, 'Topstrøm I_top', 'A', D.IPeak, @InputChanged);
  edNTr := MakeEngEdit(G, 'Stige-/faldtid t_r', 's', D.TRise, @InputChanged);
  MakeInfoLabel(G, 'Strømmen i kontakten (primærsiden); pulserende gælder også buck-boost. ' +
    'C_in er den effektive værdi ved driftsspændingen (keramik taber kapacitet med DC-bias). Knappen Send til Modul 4 i Modul 3 ' +
    '(SMPS-effekttrin) udfylder felterne fra driftspunktet ved Vin min.');
  Reg('n_wave', cbNWave); Reg('n_fsw', edNFsw); Reg('n_d', edND); Reg('n_d2', edND2);
  Reg('n_iv', edNIv); Reg('n_ip', edNIp); Reg('n_tr', edNTr);
  G := MakeGroup(SB, 'Indgangskondensator C_in');
  edNCin := MakeEngEdit(G, 'C_in (effektiv)', 'F', D.Cin, @InputChanged);
  edNCinESR := MakeEngEdit(G, 'ESR', 'Ω', D.CinESR, @InputChanged);
  edNCinESL := MakeEngEdit(G, 'ESL', 'H', D.CinESL, @InputChanged);
  Reg('n_cin', edNCin); Reg('n_cesr', edNCinESR); Reg('n_cesl', edNCinESL);
  G := MakeGroup(SB, 'DM-filter');
  SetLength(Items, Ord(High(TEMIFilter)) + 1);
  for F := Low(TEMIFilter) to High(TEMIFilter) do Items[Ord(F)] := EMIFilterNames[F];
  cbNFilt := MakeCombo(G, 'Filter', Items, Ord(D.Filter), @InputChanged);
  chkNLAuto := MakeCheck(G, 'Find mindste L_f automatisk', D.LAuto, @InputChanged);
  edNLf := MakeEngEdit(G, 'L_f', 'H', D.Lf, @InputChanged);
  edNLfDCR := MakeEngEdit(G, 'L_f DCR', 'Ω', D.LfDCR, @InputChanged);
  edNCf := MakeEngEdit(G, 'C_f (linjeside)', 'F', D.Cf, @InputChanged);
  edNCfESR := MakeEngEdit(G, 'C_f ESR', 'Ω', D.CfESR, @InputChanged);
  edNCfESL := MakeEngEdit(G, 'C_f ESL', 'H', D.CfESL, @InputChanged);
  chkNDamp := MakeCheck(G, 'Dæmpning R_d + C_d over C_in', D.DampOn, @InputChanged);
  chkNDampAuto := MakeCheck(G, 'Optimal dæmpning (Erickson)', D.DampAuto, @InputChanged);
  edNDampN := MakeEngEdit(G, 'n = C_d/C_in', '', D.DampN, @InputChanged);
  edNRd := MakeEngEdit(G, 'R_d', 'Ω', D.Rd, @InputChanged);
  edNCd := MakeEngEdit(G, 'C_d', 'F', D.Cd, @InputChanged);
  MakeInfoLabel(G, 'L-filter: L_f + C_in. Pi-filter: C_f på linjesiden + L_f + C_in. ' +
    'Automatisk L_f er den mindste værdi, der giver den ønskede margin ved ' +
    'alle harmoniske. Dæmpningen tæmmer L_f-C_in-resonansen; R_d kan være ESR i en elektrolyt.');
  Reg('n_filt', cbNFilt); Reg('n_lauto', chkNLAuto); Reg('n_lf', edNLf); Reg('n_ldcr', edNLfDCR);
  Reg('n_cf', edNCf); Reg('n_cfesr', edNCfESR); Reg('n_cfesl', edNCfESL); Reg('n_damp', chkNDamp);
  Reg('n_dauto', chkNDampAuto); Reg('n_dn', edNDampN); Reg('n_rd', edNRd); Reg('n_cd', edNCd);
  G := MakeGroup(SB, 'Krav');
  cbNCls := MakeCombo(G, 'Grænse', [CEClassNames[ceClassA], CEClassNames[ceClassB]],
    Ord(D.EMIClass), @InputChanged);
  edNMar := MakeEngEdit(G, 'Margin til AV-grænse', 'dB', D.MarginDB, @InputChanged);
  Reg('n_cls', cbNCls); Reg('n_mar', edNMar);
  G := MakeGroup(SB, 'Stabilitet (Middlebrook)');
  edNVin := MakeEngEdit(G, 'V_in min', 'V', D.VinMin, @InputChanged);
  edNPout := MakeEngEdit(G, 'P_out', 'W', D.POut, @InputChanged);
  edNEff := MakeEngEdit(G, 'Virkningsgrad η', '%', D.Eff * 100, @InputChanged);
  edNStab := MakeEngEdit(G, 'Krævet margin', 'dB', D.StabMarginDB, @InputChanged);
  MakeInfoLabel(G, 'En reguleret konverter har negativ indgangsimpedans |Z_in| = V_in²·η/P. ' +
    'Filterets udgangsimpedans skal ligge et godt stykke under, ellers kan filter og regulator ' +
    'svinge. Kilden regnes ideel (0 Ω) som værste tilfælde.');
  Reg('n_vin', edNVin); Reg('n_pout', edNPout); Reg('n_eff', edNEff); Reg('n_stab', edNStab);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridN := MakeResGrid(Right, Px(300));
  AddSplitTop(Right, gridN);
  chNZ := MakeChart(Self, Right, 'Middlebrook: filterets |Z_o| mod konverterens |Z_in|',
    'Frekvens', '|Z| [dBΩ]', True);
  chNZ.Align := alBottom;
  chNZ.Height := Px(220);
  sNZo := AddLine(chNZ, '|Z_o| filter', clIdeal, 2);
  sNZin := AddLine(chNZ, '|Z_in| konverter', clReal, 2, psDash);
  chN := MakeChart(Self, Right, 'Ledningsbåren DM-støj ved LISN (harmoniske)', 'Frekvens',
    'Niveau [dBµV]', True);
  sNQP := AddLine(chN, 'Grænse QP', TColor($000000C0), 1, psDash);
  sNAV := AddLine(chN, 'Grænse AV', TColor($000000C0), 2);
  sNUnf := AddLine(chN, 'Uden filter', clGray, 1);
  sNFilt := AddLine(chN, 'Med filter', clIdeal, 2);
  sNUnf.Pointer.Style := psCircle;
  sNUnf.Pointer.Pen.Color := clGray;
  sNUnf.Pointer.Brush.Color := clGray;
  sNFilt.Pointer.Style := psDiamond;
  sNFilt.Pointer.Pen.Color := clIdeal;
  sNFilt.Pointer.Brush.Color := clIdeal;
end;

{ ------------------------------------------------------------- CM-drossel }

procedure TMod4Frame.BuildChokeTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TChokeInput;
begin
  D := DefaultChoke;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Kerne og vikling');
  edCAL := MakeEngEdit(G, 'A_L', 'H', D.AL, @InputChanged);
  seCN := MakeSpin(G, 'Vindinger N', 1, 1000, D.N, @InputChanged);
  edCAe := MakeEngEdit(G, 'Kernetværsnit A_e', 'mm²', D.Ae * 1e6, @InputChanged);
  edCBs := MakeEngEdit(G, 'B_sat', 'T', D.Bsat, @InputChanged);
  edCLk := MakeEngEdit(G, 'L_læk / L', '%', D.LLeakFrac * 100, @InputChanged);
  edCCw := MakeEngEdit(G, 'Viklingskapacitans', 'F', D.Cw, @InputChanged);
  edCRp := MakeEngEdit(G, 'Kernetab (parallel R)', 'Ω', D.Rp, @InputChanged);
  Reg('c_al', edCAL); Reg('c_n', seCN); Reg('c_ae', edCAe); Reg('c_bs', edCBs);
  Reg('c_lk', edCLk); Reg('c_cw', edCCw); Reg('c_rp', edCRp);
  G := MakeGroup(SB, 'Drift');
  edCIcm := MakeEngEdit(G, 'CM-strøm (top)', 'A', D.ICM, @InputChanged);
  edCIdm := MakeEngEdit(G, 'DM-strøm (top)', 'A', D.IDM, @InputChanged);
  edCZs := MakeEngEdit(G, 'CM-kildeimpedans', 'Ω', D.Zs, @InputChanged);
  edCZl := MakeEngEdit(G, 'CM-lastimpedans', 'Ω', D.Zl, @InputChanged);
  MakeInfoLabel(G, 'DM-strømmen ophæves i kernen; kun lækfluxen L_lk·I_dm belaster den. ' +
    'LISN (CISPR 16): CM-impedans 25 Ω.');
  Reg('c_icm', edCIcm); Reg('c_idm', edCIdm); Reg('c_zs', edCZs); Reg('c_zl', edCZl);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridC := MakeResGrid(Right, Px(250));
  AddSplitTop(Right, gridC);
  chCIL := MakeChart(Self, Right, 'CM-indsættelsestab', 'Frekvens', 'IL [dB]', True);
  chCIL.Align := alBottom;
  chCIL.Height := Px(230);
  sCIL := AddLine(chCIL, 'IL', clIdeal, 2);
  chCZ := MakeChart(Self, Right, 'Common-mode impedans', 'Frekvens', '|Z_cm| [Ω]', True);
  MakeLogY(chCZ, 'Ω');
  sCZ := AddLine(chCZ, '|Z_cm|', clIdeal, 2);
end;

{ -------------------------------------------------------------------- ESD }

procedure TMod4Frame.BuildESDTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TESDInput;
  S: TSparkInput;
begin
  D := DefaultESD;
  S := DefaultSpark;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'IEC 61000-4-2');
  cbEMode := MakeCombo(G, 'Udladning', [ESDModeNames[emContact], ESDModeNames[emAir]],
    Ord(D.Mode), @LevelChanged);
  cbELevel := MakeCombo(G, 'Niveau', ['1', '2', '3', '4', 'Brugerdefineret'], 3, @LevelChanged);
  edEV := MakeEngEdit(G, 'Testspænding', 'V', D.Volt, @InputChanged);
  edETEnd := MakeEngEdit(G, 'Simuleringstid', 's', D.TEnd, @InputChanged);
  edECA := MakeEngEdit(G, 'C_A ved stik', 'F', D.CA, @InputChanged);
  MakeInfoLabel(G, 'Kilden er standardens strømform (Heidler, bilag B) skaleret med ' +
    'spændingen: 3.75 A/kV top, 2 A/kV ved 30 ns, 1 A/kV ved 60 ns.');
  Reg('e_mode', cbEMode); Reg('e_level', cbELevel); Reg('e_v', edEV); Reg('e_tend', edETEnd);
  Reg('e_ca', edECA);
  G := MakeGroup(SB, 'TVS-diode');
  chkETvs := MakeCheck(G, 'Med TVS ved stikket', D.HasTVS, @InputChanged);
  chkEBi := MakeCheck(G, 'Bidirektionel', D.BiDir, @InputChanged);
  edEVbr := MakeEngEdit(G, 'Knæspænding V_BR', 'V', D.VBr, @InputChanged);
  edERd := MakeEngEdit(G, 'R_dyn (dynamisk)', 'Ω', D.RDyn, @InputChanged);
  edECt := MakeEngEdit(G, 'Kapacitans C_TVS', 'F', D.CTvs, @InputChanged);
  edELt := MakeEngEdit(G, 'L forbindelse', 'H', D.LTvs, @InputChanged);
  edERt := MakeEngEdit(G, 'R forbindelse', 'Ω', D.RTvs, @InputChanged);
  MakeInfoLabel(G, 'R_dyn og V_BR aflæses af TLP-kurven. L_tvs·dI/dt giver spidsen ' +
    'over TVS''en: 1 nH ved 8 kV ≈ 38 V ekstra.');
  Reg('e_tvs', chkETvs); Reg('e_bi', chkEBi); Reg('e_vbr', edEVbr); Reg('e_rd', edERd);
  Reg('e_ct', edECt); Reg('e_lt', edELt); Reg('e_rt', edERt);
  with MakeCompButtons(Self, G, ccTVS, @TVSApplied) do
  begin
    Bind('vbr', edEVbr); Bind('rdyn', edERd); Bind('ctvs', edECt); Bind('bidir', chkEBi);
  end;
  G := MakeGroup(SB, 'Spor og IC');
  edELtr := MakeEngEdit(G, 'Spor-induktans L_trace', 'H', D.LTrace, @InputChanged);
  edERs := MakeEngEdit(G, 'Seriemodstand R_s', 'Ω', D.RS, @InputChanged);
  edECp := MakeEngEdit(G, 'Benkapacitans C_pin', 'F', D.CPin, @InputChanged);
  edEVic := MakeEngEdit(G, 'IC''s interne klampe', 'V', D.VIc, @InputChanged);
  edERic := MakeEngEdit(G, 'Klampens modstand', 'Ω', D.RIc, @InputChanged);
  edEVmax := MakeEngEdit(G, 'Abs. maks. på benet', 'V', D.VAbsMax, @InputChanged);
  MakeInfoLabel(G, 'Spor-induktans ≈ 0.5-1 nH/mm. En seriemodstand mellem TVS og IC ' +
    'aflaster IC''ens interne klampe.');
  Reg('e_ltr', edELtr); Reg('e_rs', edERs); Reg('e_cp', edECp); Reg('e_vic', edEVic);
  Reg('e_ric', edERic); Reg('e_vmax', edEVmax);
  G := MakeGroup(SB, 'PCB-gnistgab');
  edGGap := MakeEngEdit(G, 'Gab', 'mm', S.Gap * 1e3, @InputChanged);
  edGAlt := MakeEngEdit(G, 'Højde over havet', 'm', S.AltitudeM, @InputChanged);
  edGEta := MakeEngEdit(G, 'Feltforstærkning η', '', S.Eta, @InputChanged);
  edGVw := MakeEngEdit(G, 'Driftsspænding (top)', 'V', S.VWork, @InputChanged);
  edGMar := MakeEngEdit(G, 'Sikkerhedsfaktor', '', S.Margin, @InputChanged);
  edGVt := MakeEngEdit(G, 'Ønsket tændspænding', 'V', S.VTarget, @InputChanged);
  MakeInfoLabel(G, 'Paschen for luft ved barometrisk tryk (A = 15, B = 365, γ = 0.01). ' +
    'Spidse pads: η ≈ 1.5-3. Gab uden loddestop; tænder kun ved kV-niveau.');
  Reg('g_gap', edGGap); Reg('g_alt', edGAlt); Reg('g_eta', edGEta); Reg('g_vw', edGVw);
  Reg('g_mar', edGMar); Reg('g_vt', edGVt);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridE := MakeResGrid(Right, Px(300));
  AddSplitTop(Right, gridE);
  chEV := MakeChart(Self, Right, 'Spændinger', 'Tid [ns]', 'Spænding [V]', False);
  chEV.Align := alBottom;
  chEV.Height := Px(250);
  sEVA := AddLine(chEV, 'Ved stik/TVS (knude A)', clEnvelope, 2);
  sEVP := AddLine(chEV, 'På IC-benet', clIdeal, 2);
  sEVmax := AddLine(chEV, 'Abs. maks.', clReal, 1, psDash);
  chEI := MakeChart(Self, Right, 'Strømme', 'Tid [ns]', 'Strøm [A]', False);
  sEI := AddLine(chEI, 'ESD-kilde', clGray, 2);
  sEIT := AddLine(chEI, 'TVS-gren', clEnvelope, 2);
  sEIC := AddLine(chEI, 'Ind i IC', clIdeal, 2);
end;

{ ------------------------------------------------------------- styring }

procedure TMod4Frame.UpdateVisibility;
var
  Custom, Strip, Tvs: Boolean;
begin
  Custom := cbSM.ItemIndex = Ord(smCustom);
  edSSig.Parent.Visible := Custom;
  edSMu.Parent.Visible := Custom;
  edSDist.Parent.Visible := cbSF.ItemIndex <> Ord(ftFar);
  Strip := cbXS.ItemIndex = 1;
  edXH2.Parent.Visible := Strip;
  Tvs := chkETvs.Checked;
  chkEBi.Visible := Tvs;
  edEVbr.Parent.Visible := Tvs;
  edERd.Parent.Visible := Tvs;
  edECt.Parent.Visible := Tvs;
  edELt.Parent.Visible := Tvs;
  edERt.Parent.Visible := Tvs;
  edEV.Enabled := cbELevel.ItemIndex = 4;
  edNTr.Parent.Visible := cbNWave.ItemIndex = Ord(ewPulsed);
  edND2.Parent.Visible := cbNWave.ItemIndex = Ord(ewContinuous);
  chkNLAuto.Visible := cbNFilt.ItemIndex <> Ord(efNone);
  edNLf.Parent.Visible := (cbNFilt.ItemIndex <> Ord(efNone)) and not chkNLAuto.Checked;
  edNLfDCR.Parent.Visible := cbNFilt.ItemIndex <> Ord(efNone);
  edNCf.Parent.Visible := cbNFilt.ItemIndex = Ord(efPi);
  edNCfESR.Parent.Visible := cbNFilt.ItemIndex = Ord(efPi);
  edNCfESL.Parent.Visible := cbNFilt.ItemIndex = Ord(efPi);
  chkNDamp.Visible := cbNFilt.ItemIndex <> Ord(efNone);
  chkNDampAuto.Visible := chkNDamp.Visible and chkNDamp.Checked;
  edNDampN.Parent.Visible := chkNDampAuto.Visible and chkNDampAuto.Checked;
  edNRd.Parent.Visible := chkNDampAuto.Visible and not chkNDampAuto.Checked;
  edNCd.Parent.Visible := chkNDampAuto.Visible and not chkNDampAuto.Checked;
  RestackGroups(Self);
end;

procedure TMod4Frame.LevelChanged(Sender: TObject);
var
  L: Integer;
begin
  if FUpdating then Exit;
  L := cbELevel.ItemIndex;
  if (L >= 0) and (L <= 3) then
  begin
    FUpdating := True;
    try
      if cbEMode.ItemIndex = Ord(emAir) then edEV.SetValue(ESDAirLevels[L + 1])
      else edEV.SetValue(ESDContactLevels[L + 1]);
    finally
      FUpdating := False;
    end;
  end;
  InputChanged(Sender);
end;

procedure TMod4Frame.InputChanged(Sender: TObject);
begin
  if FUpdating then Exit;
  if (Sender = cbSM) or (Sender = cbSF) or (Sender = cbXS) or (Sender = chkETvs) or
     (Sender = cbELevel) or (Sender = cbEMode) or (Sender = cbNWave) or (Sender = cbNFilt) or
     (Sender = chkNLAuto) or (Sender = chkNDamp) or (Sender = chkNDampAuto) then
    UpdateVisibility;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

{ en TVS fra komponentdatabasen: slå TVS til og regn igen }
procedure TMod4Frame.TVSApplied(Sender: TObject);
begin
  chkETvs.Checked := True;
  UpdateVisibility;
  InputChanged(chkETvs);
end;

procedure TMod4Frame.TimerFired(Sender: TObject);
begin
  FTimer.Enabled := False;
  Recalculate;
end;

procedure TMod4Frame.ResetClick(Sender: TObject);
begin
  ResetToDefaults;
end;

{ ============================================================ beregning }

procedure TMod4Frame.Recalculate;
begin
  CalcKnee;
  CalcRad;
  CalcXtalk;
  CalcShield;
  CalcBead;
  CalcChoke;
  CalcESD;
  CalcCEMI;
end;

procedure TMod4Frame.CalcKnee;
var
  I: TKneeInput;
  R: TKneeResult;
  Y: Double;
begin
  GridClear(gridK);
  sKEnv.Clear;
  sKHarm.Clear;
  sKKnee.Clear;
  I.Tr := edKTr.Value;
  I.EpsEff := edKEps.Value;
  I.TraceLen := edKLen.Value;
  I.Freq := edKF.Value;
  I.Duty := edKD.Value;
  I.Amp := edKA.Value;
  FKIn := I;
  R := AnalyzeKnee(I);
  FK := R;
  if not R.OK then
  begin
    GridRow(gridK, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridK, ['Knæfrekvens f_knee = 0.5/t_r', Eng(R.FKnee, 'Hz')]);
  GridRow(gridK, ['Båndbredde f_3dB = 0.35/t_r', Eng(R.F3dB, 'Hz')]);
  GridRow(gridK, ['Udbredelsesforsinkelse t_pd', Eng(R.Tpd * 1e-3, 's') + '/mm']);
  GridRow(gridK, ['Kritisk længde t_r/(2·t_pd)', Eng(R.LCrit, 'm')]);
  GridRow(gridK, ['Konservativ grænse t_r/(6·t_pd)', Eng(R.LCritCons, 'm')]);
  GridRow(gridK, ['Sporets forsinkelse TD', Eng(R.TD, 's')]);
  GridRow(gridK, ['Vurdering', OkStr(R.IsLong,
    'Elektrisk langt - terminér og styr impedansen',
    'Elektrisk kort (L < L_crit)')]);
  if (not R.IsLong) and (FKIn.TraceLen > R.LCritCons) then
    GridRow(gridK, ['', 'Over den konservative grænse: refleksioner kan ses ved hurtige flanker']);
  GridRow(gridK, ['Spektrum knæk f1 = 1/(π·D·T)', Eng(R.F1, 'Hz')]);
  GridRow(gridK, ['Spektrum knæk f2 = 1/(π·t_r)', Eng(R.F2, 'Hz')]);
  GridRow(gridK, ['Grundtone (n = 1)', DB(R.HAmp[0]) + ' re 1 V  (' +
    Eng(Power(10, R.HAmp[0] / 20), 'V') + ')']);
  SetSeriesData(sKEnv, R.F, R.Env);
  SetSeriesData(sKHarm, R.HF, R.HAmp);
  Y := R.Env[0];
  sKKnee.AddXY(R.FKnee, Y + 10);
  sKKnee.AddXY(R.FKnee, Y - 100);
end;

procedure TMod4Frame.CalcRad;
var
  I: TRadInput;
  R: TRadResult;
  k: Integer;
  F100, Lim100: Double;
begin
  GridClear(gridR);
  sRLim.Clear; sRDM.Clear; sRCM.Clear; sRTot.Clear; sREnvDM.Clear; sREnvCM.Clear;
  sRICm.Clear;
  I.IPk := edRI.Value;
  I.Freq := edRF.Value;
  I.Duty := edRD.Value;
  I.Tr := edRTr.Value;
  I.LoopArea := edRArea.Value * 1e-6;
  I.CableLen := edRCab.Value;
  I.LGnd := edRLg.Value;
  I.ZAnt := edRZa.Value;
  I.Dist := edRDist.Value;
  I.Std := TEmiStd(Max(0, cbRStd.ItemIndex));
  I.Cls := TEmiClass(Max(0, cbRCls.ItemIndex));
  I.FMin := edRFMin.Value;
  I.FMax := edRFMax.Value;
  FRIn := I;
  R := AnalyzeRadiation(I);
  FR := R;
  if not R.OK then
  begin
    GridRow(gridR, ['Fejl', R.Msg]);
    Exit;
  end;
  if R.Msg <> '' then GridRow(gridR, ['Bemærk', R.Msg]);
  GridRow(gridR, ['Grænse', EmiStdNames[I.Std] + ', ' + EmiClassNames[I.Cls] +
    Format(', omregnet til %s m', [Num(I.Dist, 3)])]);
  if IsNan(R.WorstMargin) then
    GridRow(gridR, ['Mindste margin', '— (ingen udstråling eller harmoniske inden for grænsernes område)'])
  else
  begin
    GridRow(gridR, ['Mindste margin', DB(R.WorstMargin) + ' ved ' + Eng(R.WorstF, 'Hz') +
      OkStr(R.WorstIsCM, '  (CM dominerer)', '  (DM dominerer)')]);
    GridRow(gridR, ['Vurdering', OkStr(R.WorstMargin >= 6, 'Bestået med ≥ 6 dB margin',
      OkStr(R.WorstMargin >= 0, 'Bestået, men under 6 dB margin', 'OVERSKRIDER grænsen'))]);
  end;
  GridRow(gridR, ['Antal harmoniske i området', IntToStr(R.NHarm)]);
  F100 := 100e6;
  Lim100 := LimitAt(I.Std, I.Cls, F100, I.Dist);
  if (I.CableLen > 0) and not IsNan(Lim100) then
    GridRow(gridR, ['Maks. CM-strøm @ 100 MHz', Eng(Power(10, Lim100 / 20) * 1e-6 * I.Dist /
      (1.257e-6 * F100 * Min(I.CableLen, C0 / F100 / 4)), 'A')]);
  if I.LoopArea > 0 then
    GridRow(gridR, ['Maks. sløjfeareal @ 100 MHz og 1 mA', Num(Power(10, Lim100 / 20) * 1e-6 *
      I.Dist / (263e-16 * Sqr(F100) * 1e-3) * 1e6, 4) + ' mm²']);
  for k := 0 to High(R.LimF) do sRLim.AddXY(R.LimF[k], R.LimV[k]);
  SetSeriesData(sREnvDM, R.EnvF, R.EnvDM);
  SetSeriesData(sREnvCM, R.EnvF, R.EnvCM);
  SetSeriesData(sRDM, R.HF, R.EDM);
  SetSeriesData(sRCM, R.HF, R.ECM);
  SetSeriesData(sRTot, R.HF, R.ETot);
  SetSeriesData(sRICm, R.EnvF, R.ICmMax);
end;

procedure TMod4Frame.CalcXtalk;
var
  I: TXtalkInput;
  R: TXtalkResult;
begin
  GridClear(gridX);
  sXNext.Clear; sXFext.Clear; sXNow.Clear;
  I := DefaultXtalk;
  if cbXS.ItemIndex = 1 then I.Geom.Structure := lsEdgeStripline
  else I.Geom.Structure := lsEdgeMicrostrip;
  I.Geom.W := edXW.Value * 1e-3;
  I.Geom.S := edXS.Value * 1e-3;
  I.Geom.H := edXH.Value * 1e-3;
  I.Geom.H2 := edXH2.Value * 1e-3;
  I.Geom.T := edXT.Value * 1e-6;
  I.Geom.Er := edXEr.Value;
  I.Geom.UseDS := False;
  I.Len := edXLen.Value * 1e-3;
  I.Va := edXVa.Value;
  I.Tr := edXTr.Value;
  I.PlaneH := edXPH.Value * 1e-3;
  FXIn := I;
  R := AnalyzeXtalk(I);
  FX := R;
  if not R.OK then
  begin
    GridRow(gridX, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridX, ['Z0 even / odd', Eng(R.Z0e, 'Ω') + ' / ' + Eng(R.Z0o, 'Ω')]);
  GridRow(gridX, ['eps_eff even / odd', Num(R.EffE, 4) + ' / ' + Num(R.EffO, 4)]);
  GridRow(gridX, ['L11 / Lm', Eng(R.L11, 'H/m') + ' / ' + Eng(R.Lm, 'H/m')]);
  GridRow(gridX, ['C11 / Cm', Eng(R.C11, 'F/m') + ' / ' + Eng(R.Cm, 'F/m')]);
  GridRow(gridX, ['Lm/L11  /  Cm/C11', Num(R.Lm / R.L11, 4) + ' / ' + Num(R.Cm / R.C11, 4)]);
  GridRow(gridX, ['Bagudkobling K_b', Num(R.Kb, 4)]);
  GridRow(gridX, ['Koblet længde TD', Eng(R.TD, 's') + '  (mætning ved ' + Eng(R.LSat, 'm') + ')']);
  GridRow(gridX, ['NEXT', Eng(Abs(R.VNext), 'V') + '  =  ' + DB(R.NextDB) +
    OkStr(R.Saturated, '  (mættet)', '  (ikke mættet: 2·TD < t_r)')]);
  GridRow(gridX, ['FEXT', Eng(R.VFext, 'V') + '  =  ' + DB(R.FextDB) +
    OkStr(Abs(R.VFext) < 1e-6 * I.Va, '  (homogent dielektrikum: ≈ 0)', '')]);
  GridRow(gridX, ['3W-reglen (gap ≥ 2W = ' + Eng(R.GapFor3W, 'm') + ')',
    OkStr(R.Rule3WOK, 'Overholdt', 'Ikke overholdt')]);
  GridRow(gridX, ['20H-reglen: træk kraftplanet tilbage', Eng(R.Pullback20H, 'm') +
    ' fra jordplanets kant']);
  SetSeriesData(sXNext, R.SweepS, R.SweepNext);
  SetSeriesData(sXFext, R.SweepS, R.SweepFext);
  sXNow.AddXY(I.Geom.S / I.Geom.W, Abs(R.VNext) * 1e3);
  sXNow.AddXY(I.Geom.S / I.Geom.W, Abs(R.VFext) * 1e3);
end;

procedure TMod4Frame.CalcShield;
var
  I: TShieldInput;
  R: TShieldResult;
begin
  GridClear(gridS);
  sSA.Clear; sSR.Clear; sSB.Clear; sSSE.Clear; sSSlot.Clear; sSTot.Clear;
  I := DefaultShield;
  I.Mat := TShieldMat(Max(0, cbSM.ItemIndex));
  I.SigmaR := edSSig.Value;
  I.MuR := edSMu.Value;
  I.Thick := edST.Value * 1e-3;
  I.Field := TFieldType(Max(0, cbSF.ItemIndex));
  I.Dist := edSDist.Value * 1e-3;
  I.SlotLen := edSSlot.Value * 1e-3;
  I.NHoles := seSN.Value;
  I.SlotDepth := edSDepth.Value * 1e-3;
  I.FMax := edSFMax.Value;
  I.EpsR := edSEr.Value;
  I.TargetSE := edSTarget.Value;
  FSIn := I;
  R := AnalyzeShield(I);
  FS := R;
  if not R.OK then
  begin
    GridRow(gridS, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridS, ['Materiale', ShieldMatNames[I.Mat] + Format(':  σ = %s,  µ_r = %s',
    [Eng(R.Sigma, 'S/m'), Num(R.Mu, 5)])]);
  GridRow(gridS, ['Indtrængningsdybde δ @ f_max', Eng(R.Skin, 'm') + Format('  (t/δ = %s)',
    [Num(I.Thick / R.Skin, 4)])]);
  GridRow(gridS, ['Plade: absorption A', DB(R.AAtFMax)]);
  GridRow(gridS, ['Plade: refleksion R', DB(R.RAtFMax)]);
  GridRow(gridS, ['Plade: multirefleksion B', DB(R.BAtFMax)]);
  GridRow(gridS, ['Plade SE @ f_max', DB(R.SEAtFMax)]);
  if I.SlotLen > 0 then
    GridRow(gridS, ['Åbninger SE @ f_max', DB(R.SlotAtFMax)])
  else
    GridRow(gridS, ['Åbninger', 'ingen']);
  GridRow(gridS, ['Samlet SE @ f_max', DB(R.TotAtFMax) + '   ' +
    OkStr(R.TotAtFMax >= I.TargetSE, 'opfylder målet', 'UNDER målet')]);
  GridRow(gridS, ['Største åbning for målet', Eng(R.SlotForTarget, 'm')]);
  GridRow(gridS, ['λ/20 @ f_max (maks. åbning, tommelfinger)', Eng(R.Lambda20, 'm')]);
  GridRow(gridS, ['Via-stitching afstand λ/20 i dielektrikum', Eng(R.ViaPitch, 'm')]);
  SetSeriesData(sSA, R.F, ClipHigh(R.A, 300));
  SetSeriesData(sSR, R.F, ClipHigh(R.R, 300));
  SetSeriesData(sSB, R.F, R.B);
  SetSeriesData(sSSE, R.F, ClipHigh(R.SE, 300));
  SetSeriesData(sSSlot, R.F, ClipHigh(R.SlotSE, 300));
  SetSeriesData(sSTot, R.F, ClipHigh(R.Total, 300));
end;

procedure TMod4Frame.CalcBead;
var
  I: TBeadInput;
  R: TBeadResult;
  WV: TWCVarArray;
  WF, WPk: TWCResult;
begin
  GridClear(gridB);
  sBZ0.Clear; sBZB.Clear; sBIL0.Clear; sBILB.Clear;
  I := DefaultBead;
  I.Z100 := edBZ100.Value;
  I.ZMax := edBZMax.Value;
  I.FPeak := edBFp.Value;
  I.Rdc := edBRdc.Value;
  I.I50 := edBI50.Value;
  I.IDC := edBIdc.Value;
  I.IRated := edBIr.Value;
  I.CShunt := edBC.Value;
  I.CESR := edBESR.Value;
  I.CESL := edBESL.Value;
  I.Rs := edBRs.Value;
  I.RL := edBRL.Value;
  FBIn := I;
  R := AnalyzeBead(I);
  FB := R;
  if not R.OK then
  begin
    GridRow(gridB, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridB, ['Model L / R / C', Eng(R.L0, 'H') + ' / ' + Eng(R.R0, 'Ω') + ' / ' +
    Eng(R.C0, 'F')]);
  GridRow(gridB, ['DC-faktor k(I)', Num(R.KBias, 4) + Format('  (%s A)', [Num(I.IDC, 4)])]);
  GridRow(gridB, ['|Z| @ 100 MHz med DC', Eng(R.Z100Bias, 'Ω') + '  (datablad: ' +
    Eng(I.Z100, 'Ω') + ')']);
  GridRow(gridB, ['Tab i R_dc', Eng(R.PLoss, 'W')]);
  GridRow(gridB, ['Strømudnyttelse', Num(I.IDC / I.IRated * 100, 3) + ' % af mærkestrøm  ' +
    OkStr(I.IDC <= I.IRated, '', '- OVER mærkestrømmen')]);
  if I.CShunt > 0 then
  begin
    GridRow(gridB, ['LC-resonans (perle-L, shunt-C)', Eng(R.FRes, 'Hz') + '  Q = ' + Num(R.QRes, 3)]);
    GridRow(gridB, ['Største forstærkning', DB(R.PeakGainDB) + '  ' +
      OkStr(R.PeakGainDB <= 0, '(ingen peaking)', '- dæmp med ESR/R i serie med en bulk-C')]);
    { fælles worst-case: perlens Z (L-tolerance) og shunt-C (C-tolerance) }
    BeadWorstCase(I, FGlobalWC, WV, WF, WPk);
    if WF.OK then
      GridRow(gridB, ['Worst-case LC-resonans', WCLineText(WV, WF, 'Hz')]);
    if WPk.OK then
      GridRow(gridB, ['Worst-case største forstærkning', DB(WPk.Min) + ' … ' + DB(WPk.Max) +
        '  ' + OkStr(WPk.Max <= 0, '(ingen peaking)', '- peaking i værste hjørne')]);
  end;
  SetSeriesData(sBZ0, R.F, R.Z0);
  SetSeriesData(sBZB, R.F, R.ZBias);
  SetSeriesData(sBIL0, R.F, R.IL0);
  SetSeriesData(sBILB, R.F, R.ILBias);
end;

procedure TMod4Frame.CalcCEMI;
var
  I: TEMIInput;
  R: TEMIResult;
  WV: TWCVarArray;
  WM, WS: TWCResult;
  QPm: Double;
begin
  GridClear(gridN);
  sNUnf.Clear; sNFilt.Clear; sNQP.Clear; sNAV.Clear; sNZo.Clear; sNZin.Clear;
  I := DefaultEMI;
  I.Wave := TEMIWave(Max(0, cbNWave.ItemIndex));
  I.Fsw := edNFsw.Value;
  I.D := edND.Value;
  I.D2 := edND2.Value;
  I.IValley := edNIv.Value;
  I.IPeak := edNIp.Value;
  I.TRise := edNTr.Value;
  I.Cin := edNCin.Value;
  I.CinESR := edNCinESR.Value;
  I.CinESL := edNCinESL.Value;
  I.Filter := TEMIFilter(Max(0, cbNFilt.ItemIndex));
  I.LAuto := chkNLAuto.Checked;
  I.Lf := edNLf.Value;
  I.LfDCR := edNLfDCR.Value;
  I.Cf := edNCf.Value;
  I.CfESR := edNCfESR.Value;
  I.CfESL := edNCfESL.Value;
  I.DampOn := chkNDamp.Checked;
  I.DampAuto := chkNDampAuto.Checked;
  I.DampN := edNDampN.Value;
  I.Rd := edNRd.Value;
  I.Cd := edNCd.Value;
  I.EMIClass := TCEClass(Max(0, cbNCls.ItemIndex));
  I.MarginDB := edNMar.Value;
  I.VinMin := edNVin.Value;
  I.POut := edNPout.Value;
  I.Eff := edNEff.Value / 100;
  I.StabMarginDB := edNStab.Value;
  FNIn := I;
  R := AnalyzeEMI(I);
  FN := R;
  if not R.OK then
  begin
    GridRow(gridN, ['Fejl', R.Msg]);
    Exit;
  end;
  if R.Msg <> '' then GridRow(gridN, ['Bemærk', R.Msg]);
  GridRow(gridN, ['Harmoniske i 150 kHz … 30 MHz', IntToStr(R.NHarm) + '  (' +
    Eng(R.HFreq[0], 'Hz') + ' … ' + Eng(R.HFreq[R.NHarm - 1], 'Hz') + ')']);
  GridRow(gridN, ['Indgangsstrøm middel / RMS', Eng(R.IinAvg, 'A') + ' / ' + Eng(R.IinRms, 'A')]);
  GridRow(gridN, ['Grundtone (RMS) / C_in-rippelstrøm', Eng(R.I1Rms, 'A') + ' / ' +
    Eng(R.ICinRms, 'A')]);
  QPm := R.HLimQP[R.UnfWorstIdx] - R.HUnf[R.UnfWorstIdx];
  GridRow(gridN, ['Kun C_in: værste margin AV / QP', DB(R.UnfWorstMargin) + ' / ' + DB(QPm) +
    ' ved ' + Eng(R.HFreq[R.UnfWorstIdx], 'Hz') + '  ' + OkStr(R.UnfWorstMargin >= 0, 'OK', 'dumper')]);
  GridRow(gridN, ['Nødvendig dæmpning (inkl. margin)', DB(R.ReqAttDB)]);
  if I.Filter <> efNone then
  begin
    GridRow(gridN, ['L_f' + OkStr(I.LAuto, ' (automatisk)', ''), Eng(R.LfUsed, 'H') +
      OkStr(R.LAutoFailed, '  – kravet kan ikke nås', '')]);
    GridRow(gridN, ['Resonans L_f-C_in / R0 = √(L_f/C_in)', Eng(R.F0, 'Hz') + ' / ' +
      Eng(R.R0, 'Ω')]);
    if I.DampOn then
      GridRow(gridN, ['Dæmpning R_d / C_d', Eng(R.RdUsed, 'Ω') + ' / ' + Eng(R.CdUsed, 'F') +
        OkStr(I.DampAuto, '  (n = ' + Num(I.DampN, 3) + ')', '')]);
  end;
  QPm := R.HLimQP[R.WorstIdx] - R.HFilt[R.WorstIdx];
  GridRow(gridN, [OkStr(I.Filter = efNone, 'Resultat', 'Med filter') + ': værste margin AV / QP', DB(R.WorstMargin) + ' / ' + DB(QPm) +
    ' ved ' + Eng(R.HFreq[R.WorstIdx], 'Hz') + '  ' + OkStr(R.Pass, 'OK', 'DUMPER')]);
  GridRow(gridN, ['|Z_in| konverter = V_in²·η/P', Eng(R.ZinMag, 'Ω')]);
  if not IsNan(R.StabMargin) then
  begin
    GridRow(gridN, ['|Z_o|max filter', Eng(R.ZoMax, 'Ω') + ' ved ' + Eng(R.FZoMax, 'Hz') +
      OkStr(not IsNan(R.ZoMaxErickson), '  (formel ' + Eng(R.ZoMaxErickson, 'Ω') + ')', '')]);
    GridRow(gridN, ['Middlebrook-margin', DB(R.StabMargin) + '  ' + OkStr(R.StabOK, 'OK',
      '- for lille: øg dæmpningen eller C_in')]);
  end
  else
    GridRow(gridN, ['Middlebrook', 'intet L_f – ingen filterresonans']);
  { fælles worst-case: L_f, C_in, C_f, C_d og R_d }
  EMIWorstCase(I, R, FGlobalWC, WV, WM, WS);
  if WM.OK then
    GridRow(gridN, ['Worst-case margin til AV', DB(WM.Min) + ' … ' + DB(WM.Max) + '  (mest ' +
      WCDominantText(WV, WM) + ')  ' + OkStr(WM.Min >= 0, 'OK', 'dumper i værste hjørne')]);
  if WS.OK then
    GridRow(gridN, ['Worst-case Middlebrook-margin', DB(WS.Min) + ' … ' + DB(WS.Max) +
      '  (mest ' + WCDominantText(WV, WS) + ')  ' + OkStr(WS.Min >= I.StabMarginDB, 'OK',
      '- under kravet i værste hjørne')]);
  SetSeriesData(sNQP, R.LimF, R.LimQP);
  SetSeriesData(sNAV, R.LimF, R.LimAV);
  SetSeriesData(sNUnf, R.HFreq, R.HUnf);
  SetSeriesData(sNFilt, R.HFreq, R.HFilt);
  { få harmoniske: kun punkter; mange: forbundet kurve }
  sNUnf.ShowPoints := R.NHarm <= 120;
  sNFilt.ShowPoints := R.NHarm <= 120;
  if R.NHarm <= 120 then
  begin
    sNUnf.LineType := ltNone;
    sNFilt.LineType := ltNone;
  end
  else
  begin
    sNUnf.LineType := ltFromPrevious;
    sNFilt.LineType := ltFromPrevious;
  end;
  if not IsNan(R.StabMargin) then
  begin
    SetSeriesData(sNZo, R.ZFreq, R.ZoDB);
    SetSeriesData(sNZin, R.ZFreq, R.ZinDB);
  end;
end;

function TMod4Frame.ReceiveData(Data: TJSONObject): Boolean;
begin
  Result := False;
  if Data = nil then Exit;
  if JSONGetStr(Data, 'kind', '') = 'xtalk' then
  begin
    { koblet geometri fra Modul 2 (SI-enheder) }
    FUpdating := True;
    try
      cbXS.ItemIndex := EnsureRange(JSONGetInt(Data, 'struct', 0), 0, 1);
      edXW.SetValue(JSONGetFloat(Data, 'w', edXW.Value * 1e-3) * 1e3);
      edXS.SetValue(JSONGetFloat(Data, 's', edXS.Value * 1e-3) * 1e3);
      edXH.SetValue(JSONGetFloat(Data, 'h', edXH.Value * 1e-3) * 1e3);
      if JSONGetFloat(Data, 'h2', 0) > 0 then
        edXH2.SetValue(JSONGetFloat(Data, 'h2', 0) * 1e3);
      edXT.SetValue(JSONGetFloat(Data, 't', edXT.Value * 1e-6) * 1e6);
      edXEr.SetValue(JSONGetFloat(Data, 'er', edXEr.Value));
      if JSONGetFloat(Data, 'len', 0) > 0 then
        edXLen.SetValue(JSONGetFloat(Data, 'len', 0) * 1e3);
    finally
      FUpdating := False;
    end;
    FPages.ActivePageIndex := 2;
    UpdateVisibility;
    Recalculate;
    Status('Modul 4: koblet geometri fra Modul 2 indsat i Crosstalk. Aggressor-sving og ' +
      'stigetid er uændrede.');
    Exit(True);
  end;
  if JSONGetStr(Data, 'kind', '') <> 'cond_emi' then Exit;
  FUpdating := True;
  try
    cbNWave.ItemIndex := EnsureRange(JSONGetInt(Data, 'wave', 0), 0, Ord(High(TEMIWave)));
    edNFsw.SetValue(JSONGetFloat(Data, 'fsw', edNFsw.Value));
    edND.SetValue(JSONGetFloat(Data, 'd', edND.Value));
    edND2.SetValue(JSONGetFloat(Data, 'd2', 0));
    edNIv.SetValue(JSONGetFloat(Data, 'ivalley', edNIv.Value));
    edNIp.SetValue(JSONGetFloat(Data, 'ipeak', edNIp.Value));
    edNTr.SetValue(JSONGetFloat(Data, 'tr', edNTr.Value));
    edNVin.SetValue(JSONGetFloat(Data, 'vinmin', edNVin.Value));
    edNPout.SetValue(JSONGetFloat(Data, 'pout', edNPout.Value));
    edNEff.SetValue(JSONGetFloat(Data, 'eff', edNEff.Value / 100) * 100);
  finally
    FUpdating := False;
  end;
  FPages.ActivePageIndex := 7;
  UpdateVisibility;
  Recalculate;
  Result := True;
end;

procedure TMod4Frame.CalcChoke;
var
  I: TChokeInput;
  R: TChokeResult;
  WV: TWCVarArray;
  WL, WS, WM: TWCResult;
begin
  GridClear(gridC);
  sCZ.Clear; sCIL.Clear;
  I := DefaultChoke;
  I.AL := edCAL.Value;
  I.N := seCN.Value;
  I.LLeakFrac := edCLk.Value / 100;
  I.Cw := edCCw.Value;
  I.Rp := edCRp.Value;
  I.Ae := edCAe.Value * 1e-6;
  I.Bsat := edCBs.Value;
  I.ICM := edCIcm.Value;
  I.IDM := edCIdm.Value;
  I.Zs := edCZs.Value;
  I.Zl := edCZl.Value;
  FCIn := I;
  R := AnalyzeChoke(I);
  FC := R;
  if not R.OK then
  begin
    GridRow(gridC, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridC, ['CM-induktans L = A_L·N²', Eng(R.L, 'H')]);
  GridRow(gridC, ['Lækinduktans (DM)', Eng(R.LLeak, 'H')]);
  GridRow(gridC, ['Egenresonans SRF', Eng(R.SRF, 'Hz')]);
  GridRow(gridC, ['B fra CM-strøm', Eng(R.BCM, 'T')]);
  GridRow(gridC, ['B fra DM-læk', Eng(R.BDM, 'T')]);
  GridRow(gridC, ['B samlet / B_sat', Eng(R.BTot, 'T') + ' / ' + Eng(I.Bsat, 'T') + '   ' +
    OkStr(not R.Saturates, Format('margin %s×', [Num(R.Margin, 3)]), 'MÆTTER')]);
  { fælles worst-case: A_L (L-tolerance) og C_w (C-tolerance) }
  ChokeWorstCase(I, FGlobalWC, WV, WL, WS, WM);
  if WL.OK then GridRow(gridC, ['Worst-case L', WCLineText(WV, WL, 'H')]);
  if WS.OK then GridRow(gridC, ['Worst-case SRF', WCLineText(WV, WS, 'Hz')]);
  if WM.OK then
    GridRow(gridC, ['Worst-case mætningsmargin', Num(WM.Min, 3) + '× … ' + Num(WM.Max, 3) + '×  ' +
      OkStr(WM.Min >= 1, '', '- MÆTTER i værste hjørne')]);
  SetSeriesData(sCZ, R.F, R.ZCM);
  SetSeriesData(sCIL, R.F, R.IL);
end;

procedure TMod4Frame.CalcESD;
var
  I: TESDInput;
  R: TESDResult;
  S: TSparkInput;
  G: TSparkResult;
  T: TDoubleDynArray;
begin
  GridClear(gridE);
  sEI.Clear; sEIT.Clear; sEIC.Clear; sEVA.Clear; sEVP.Clear; sEVmax.Clear;
  I := DefaultESD;
  I.Mode := TESDMode(Max(0, cbEMode.ItemIndex));
  I.Volt := edEV.Value;
  I.TEnd := edETEnd.Value;
  I.CA := edECA.Value;
  I.HasTVS := chkETvs.Checked;
  I.BiDir := chkEBi.Checked;
  I.VBr := edEVbr.Value;
  I.RDyn := edERd.Value;
  I.CTvs := edECt.Value;
  I.LTvs := edELt.Value;
  I.RTvs := edERt.Value;
  I.LTrace := edELtr.Value;
  I.RS := edERs.Value;
  I.CPin := edECp.Value;
  I.VIc := edEVic.Value;
  I.RIc := edERic.Value;
  I.VAbsMax := edEVmax.Value;
  FEIn := I;
  R := SimulateESD(I);
  FE := R;
  if not R.OK then
    GridRow(gridE, ['Fejl', R.Msg])
  else
  begin
    GridRow(gridE, ['Kilde: top / 30 ns / 60 ns', Eng(R.IPk, 'A') + ' / ' + Eng(R.I30, 'A') +
      ' / ' + Eng(R.I60, 'A') + Format('   (krav %s / %s / %s A)', [Num(R.IPkReq, 3),
      Num(R.I30Req, 3), Num(R.I60Req, 3)])]);
    GridRow(gridE, ['Kilde: stigetid 10-90 % / maks. dI/dt', Eng(R.TRise, 's') + ' / ' +
      Eng(R.DIdtMax, 'A/s')]);
    if I.Mode = emAir then
      GridRow(gridE, ['Bemærk', 'Luftudladning: standardens kontaktbølgeform skaleret - worst case']);
    GridRow(gridE, ['Spids ved stik/TVS (knude A)', Eng(R.VAPk, 'V')]);
    if I.HasTVS then
    begin
      GridRow(gridE, ['Analytisk: V_BR + R_dyn·I_pk + L·dI/dt', Eng(R.VEstimate, 'V')]);
      GridRow(gridE, ['TVS: spidsstrøm / energi', Eng(R.ITvsPk, 'A') + ' / ' + Eng(R.ETvs, 'J')]);
    end;
    GridRow(gridE, ['IC-ben: spids / ved 30 ns', Eng(R.VPPk, 'V') + ' / ' + Eng(R.VP30, 'V')]);
    GridRow(gridE, ['IC: spidsstrøm / energi', Eng(R.IIcPk, 'A') + ' / ' + Eng(R.EIc, 'J')]);
    GridRow(gridE, ['Vurdering', OkStr(R.PinOK, 'Benet holdes under abs. maks.',
      'Benet OVERSKRIDER abs. maks. - kortere TVS-forbindelse, lavere R_dyn eller R_s')]);
    T := Scaled(R.T, 1e9);
    SetSeriesData(sEI, T, R.IEsd);
    SetSeriesData(sEIT, T, R.ITvs);
    SetSeriesData(sEIC, T, R.IIc);
    SetSeriesData(sEVA, T, R.VA);
    SetSeriesData(sEVP, T, R.VP);
    sEVmax.AddXY(0, I.VAbsMax);
    sEVmax.AddXY(I.TEnd * 1e9, I.VAbsMax);
  end;
  S.Gap := edGGap.Value * 1e-3;
  S.AltitudeM := edGAlt.Value;
  S.Gamma := 0.01;
  S.Eta := edGEta.Value;
  S.VWork := edGVw.Value;
  S.Margin := edGMar.Value;
  S.VTarget := edGVt.Value;
  FGIn := S;
  G := AnalyzeSpark(S);
  FG := G;
  if not G.OK then
  begin
    GridRow(gridE, ['Gnistgab: fejl', G.Msg]);
    Exit;
  end;
  GridRow(gridE, ['Gnistgab: lufttryk', Eng(G.PressKPa * 1e3, 'Pa')]);
  GridRow(gridE, ['Gnistgab: tænder ved (uniform / med η)', Eng(G.VbUniform, 'V') + ' / ' +
    Eng(G.VFire, 'V')]);
  GridRow(gridE, ['Gnistgab: gab for ønsket tændspænding', Eng(G.GapForTarget, 'm')]);
  GridRow(gridE, ['Gnistgab: drift', OkStr(G.WorkOK, 'Tænder ikke ved driftsspænding × faktor',
    'TÆNDER ved driftsspænding × faktor - øg gabet') + '  (mindste gab ' +
    Eng(G.GapMinForWork, 'm') + ')']);
  if (I.Volt > 0) and not IsInfinite(G.VFire) then
    GridRow(gridE, ['Gnistgab ved testspændingen', OkStr(G.VFire < I.Volt, 'Tænder', 'Tænder ikke')]);
end;

{ ============================================================ tilstand }

procedure TMod4Frame.SaveState(Obj: TJSONObject);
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

procedure TMod4Frame.LoadState(Obj: TJSONObject);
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

procedure TMod4Frame.ResetToDefaults;
var
  K: TKneeInput;
  R: TRadInput;
  X: TXtalkInput;
  S: TShieldInput;
  B: TBeadInput;
  C: TChokeInput;
  E: TESDInput;
  G: TSparkInput;
  NI: TEMIInput;
begin
  NI := DefaultEMI;
  K := DefaultKnee;
  R := DefaultRad;
  X := DefaultXtalk;
  S := DefaultShield;
  B := DefaultBead;
  C := DefaultChoke;
  E := DefaultESD;
  G := DefaultSpark;
  FUpdating := True;
  try
    edKTr.SetValue(K.Tr); edKEps.SetValue(K.EpsEff); edKLen.SetValue(K.TraceLen);
    edKF.SetValue(K.Freq); edKD.SetValue(K.Duty); edKA.SetValue(K.Amp);
    edRI.SetValue(R.IPk); edRF.SetValue(R.Freq); edRD.SetValue(R.Duty); edRTr.SetValue(R.Tr);
    edRArea.SetValue(R.LoopArea * 1e6); edRCab.SetValue(R.CableLen); edRLg.SetValue(R.LGnd);
    edRZa.SetValue(R.ZAnt); edRDist.SetValue(R.Dist); cbRStd.ItemIndex := Ord(R.Std);
    cbRCls.ItemIndex := Ord(R.Cls); edRFMin.SetValue(R.FMin); edRFMax.SetValue(R.FMax);
    cbXS.ItemIndex := 0; edXW.SetValue(X.Geom.W * 1e3); edXS.SetValue(X.Geom.S * 1e3);
    edXH.SetValue(X.Geom.H * 1e3); edXH2.SetValue(X.Geom.H2 * 1e3);
    edXT.SetValue(X.Geom.T * 1e6); edXEr.SetValue(X.Geom.Er); edXLen.SetValue(X.Len * 1e3);
    edXVa.SetValue(X.Va); edXTr.SetValue(X.Tr); edXPH.SetValue(X.PlaneH * 1e3);
    cbSM.ItemIndex := Ord(S.Mat); edSSig.SetValue(S.SigmaR); edSMu.SetValue(S.MuR);
    edST.SetValue(S.Thick * 1e3); cbSF.ItemIndex := Ord(S.Field); edSDist.SetValue(S.Dist * 1e3);
    edSSlot.SetValue(S.SlotLen * 1e3); seSN.Value := S.NHoles; edSDepth.SetValue(S.SlotDepth * 1e3);
    edSFMax.SetValue(S.FMax); edSEr.SetValue(S.EpsR); edSTarget.SetValue(S.TargetSE);
    edBZ100.SetValue(B.Z100); edBZMax.SetValue(B.ZMax); edBFp.SetValue(B.FPeak);
    edBRdc.SetValue(B.Rdc); edBI50.SetValue(B.I50); edBIdc.SetValue(B.IDC);
    edBIr.SetValue(B.IRated); edBC.SetValue(B.CShunt); edBESR.SetValue(B.CESR);
    edBESL.SetValue(B.CESL); edBRs.SetValue(B.Rs); edBRL.SetValue(B.RL);
    edCAL.SetValue(C.AL); seCN.Value := C.N; edCLk.SetValue(C.LLeakFrac * 100);
    edCCw.SetValue(C.Cw); edCRp.SetValue(C.Rp); edCAe.SetValue(C.Ae * 1e6);
    edCBs.SetValue(C.Bsat); edCIcm.SetValue(C.ICM); edCIdm.SetValue(C.IDM);
    edCZs.SetValue(C.Zs); edCZl.SetValue(C.Zl);
    cbEMode.ItemIndex := Ord(E.Mode); cbELevel.ItemIndex := 3; edEV.SetValue(E.Volt);
    edETEnd.SetValue(E.TEnd); edECA.SetValue(E.CA); chkETvs.Checked := E.HasTVS;
    chkEBi.Checked := E.BiDir; edEVbr.SetValue(E.VBr); edERd.SetValue(E.RDyn);
    edECt.SetValue(E.CTvs); edELt.SetValue(E.LTvs); edERt.SetValue(E.RTvs);
    edELtr.SetValue(E.LTrace); edERs.SetValue(E.RS); edECp.SetValue(E.CPin);
    edEVic.SetValue(E.VIc); edERic.SetValue(E.RIc); edEVmax.SetValue(E.VAbsMax);
    edGGap.SetValue(G.Gap * 1e3); edGAlt.SetValue(G.AltitudeM); edGEta.SetValue(G.Eta);
    edGVw.SetValue(G.VWork); edGMar.SetValue(G.Margin); edGVt.SetValue(G.VTarget);
    cbNWave.ItemIndex := Ord(NI.Wave); edNFsw.SetValue(NI.Fsw); edND.SetValue(NI.D);
    edND2.SetValue(NI.D2); edNIv.SetValue(NI.IValley); edNIp.SetValue(NI.IPeak);
    edNTr.SetValue(NI.TRise); edNCin.SetValue(NI.Cin); edNCinESR.SetValue(NI.CinESR);
    edNCinESL.SetValue(NI.CinESL); cbNFilt.ItemIndex := Ord(NI.Filter);
    chkNLAuto.Checked := NI.LAuto; edNLf.SetValue(NI.Lf); edNLfDCR.SetValue(NI.LfDCR);
    edNCf.SetValue(NI.Cf); edNCfESR.SetValue(NI.CfESR); edNCfESL.SetValue(NI.CfESL);
    chkNDamp.Checked := NI.DampOn; chkNDampAuto.Checked := NI.DampAuto;
    edNDampN.SetValue(NI.DampN); edNRd.SetValue(NI.Rd); edNCd.SetValue(NI.Cd);
    cbNCls.ItemIndex := Ord(NI.EMIClass); edNMar.SetValue(NI.MarginDB);
    edNVin.SetValue(NI.VinMin); edNPout.SetValue(NI.POut); edNEff.SetValue(NI.Eff * 100);
    edNStab.SetValue(NI.StabMarginDB);
  finally
    FUpdating := False;
  end;
  UpdateVisibility;
  Recalculate;
end;

{ ============================================================== eksport }

procedure TMod4Frame.BuildSpice(N: TSpiceNetlist);
const
  NPWL = 1500;
var
  k: Integer;
  S, BiExpr: string;
  dt, t: Double;
begin
  N.Comment(ModuleTitle);
  if FE.OK then
  begin
    N.Comment(Format('Del 1: ESD-netværk, IEC 61000-4-2 %s %s (Heidler-strøm som PWL).',
      [ESDModeNames[FEIn.Mode], FormatEng(FEIn.Volt, 'V', 3)]));
    N.Comment('Knuder: a = stik/TVS-pad, t = TVS-chip, p = IC-ben. B-kilder = stykvis lineære klamper.');
    { tæt opløsning (10 ps) over flanken og den første top, derefter grovere }
    N.Line('IESD 0 a PWL(');
    S := '+';
    k := 0;
    t := 0;
    while True do
    begin
      S := S + ' ' + FormatSpice(t) + ' ' + FormatSpice(HeidlerESD(t, FEIn.Volt));
      Inc(k);
      if (k mod 6 = 0) then
      begin
        N.Line(S);
        S := '+';
      end;
      if t >= FEIn.TEnd * (1 - 1e-9) then Break;
      if t < 5e-9 then dt := 10e-12 else dt := FEIn.TEnd / NPWL;
      t := Min(t + dt, FEIn.TEnd);
    end;
    if S <> '+' then N.Line(S);
    N.Line('+ )');
    N.Capacitor('CA', 'a', '0', FEIn.CA, 'stik/pad');
    if FEIn.HasTVS then
    begin
      N.Inductor('LTVS', 'a', 't1', FEIn.LTvs, 'TVS-forbindelse');
      N.Resistor('RTVS', 't1', 't', Max(FEIn.RTvs, 1e-6));
      N.Capacitor('CTVS', 't', '0', FEIn.CTvs);
      if FEIn.BiDir then
        BiExpr := Format('(v(t)<-%s ? (v(t)+%s)/%s : 0)', [FormatSpice(FEIn.VBr),
          FormatSpice(FEIn.VBr), FormatSpice(FEIn.RDyn)])
      else
        BiExpr := Format('(v(t)<-0.7 ? (v(t)+0.7)/%s : 0)', [FormatSpice(FEIn.RDyn)]);
      N.Line(Format('BTVS t 0 I = v(t)>%s ? (v(t)-%s)/%s : %s', [FormatSpice(FEIn.VBr),
        FormatSpice(FEIn.VBr), FormatSpice(FEIn.RDyn), BiExpr]));
    end;
    N.Inductor('LTR', 'a', 'p1', FEIn.LTrace, 'spor til IC');
    N.Resistor('RS', 'p1', 'p', Max(FEIn.RS, 1e-6));
    N.Capacitor('CPIN', 'p', '0', FEIn.CPin);
    N.Line(Format('BIC p 0 I = v(p)>%s ? (v(p)-%s)/%s : (v(p)<-0.7 ? (v(p)+0.7)/%s : 0)',
      [FormatSpice(FEIn.VIc), FormatSpice(FEIn.VIc), FormatSpice(FEIn.RIc),
       FormatSpice(FEIn.RIc)]));
    N.AnalysisLine(Format('.tran 1p %s 0 1p', [FormatSpice(FEIn.TEnd)]));
  end
  else
    N.Comment('ESD: ugyldige indtastninger - udeladt');
  N.Blank;
  if FB.OK then
  begin
    N.Comment('Del 2: ferritperle-filter (R_dc + L||R||C) med shunt-C. V(bl) = lastspænding.');
    N.Line('VB bs 0 DC 0 AC 1');
    N.Resistor('RSB', 'bs', 'b1', Max(FBIn.Rs, 1e-6), 'kildeimpedans');
    N.Resistor('RDCB', 'b1', 'b2', Max(FBIn.Rdc, 1e-6), 'perle R_dc');
    N.Inductor('LFB', 'b2', 'bl', FB.L0 * FB.KBias, 'perle L (med DC-forspænding)');
    N.Resistor('RFB', 'b2', 'bl', FB.R0 * FB.KBias, 'perle R');
    N.Capacitor('CFB', 'b2', 'bl', FB.C0, 'perle C');
    if FBIn.CShunt > 0 then
    begin
      N.Capacitor('CSH', 'bl', 'c1', FBIn.CShunt, 'shunt-C');
      N.Resistor('RESR', 'c1', 'c2', Max(FBIn.CESR, 1e-6), 'ESR');
      N.Inductor('LESL', 'c2', '0', Max(FBIn.CESL, 1e-15), 'ESL');
    end;
    N.Resistor('RLB', 'bl', '0', FBIn.RL, 'last');
    N.ACAnalysis(50, FBIn.FMin, FBIn.FMax);
  end;
  N.Blank;
  if FN.OK then
  begin
    N.Comment('Del 3: DM-indgangsfilter med LISN (2 x 50 Ohm || (5 Ohm + 50 uH)). Strømkilde 1 A');
    N.Comment('ved konverterens indgang; V(rx)/1 A er overføringsimpedansen til måleren.');
    N.Line('INOISE 0 na DC 0 AC 1');
    N.Capacitor('CIN', 'na', 'cin1', FNIn.Cin);
    N.Resistor('RCIN', 'cin1', 'cin2', Max(FNIn.CinESR, 1e-6), 'ESR');
    N.Inductor('LCIN', 'cin2', '0', Max(FNIn.CinESL, 1e-15), 'ESL');
    if FNIn.DampOn and (FNIn.Filter <> efNone) and (FN.CdUsed > 0) then
    begin
      N.Resistor('RD', 'na', 'nd', Max(FN.RdUsed, 1e-6), 'dæmpning');
      N.Capacitor('CD', 'nd', '0', FN.CdUsed);
    end;
    if FNIn.Filter = efNone then
      N.Resistor('RLINK', 'na', 'nb', 1e-6)
    else
    begin
      N.Inductor('LF', 'na', 'lf1', Max(FN.LfUsed, 1e-15), 'DM-filter');
      N.Resistor('RLF', 'lf1', 'nb', Max(FNIn.LfDCR, 1e-6), 'DCR');
    end;
    if FNIn.Filter = efPi then
    begin
      N.Capacitor('CF', 'nb', 'cf1', FNIn.Cf);
      N.Resistor('RCF', 'cf1', 'cf2', Max(FNIn.CfESR, 1e-6), 'ESR');
      N.Inductor('LCF', 'cf2', '0', Max(FNIn.CfESL, 1e-15), 'ESL');
    end;
    N.Comment('LISN, plus-linje (rx = målerens 50 Ohm) og minus-linje i serie');
    N.Resistor('RRX', 'nb', 'mid', LISNR, 'måler (plus)');
    N.Resistor('RLS1', 'nb', 'ls1', LISNRs);
    N.Inductor('LLS1', 'ls1', 'mid', LISNL);
    N.Resistor('RRX2', 'mid', '0', LISNR, 'måler (minus)');
    N.Resistor('RLS2', 'mid', 'ls2', LISNRs);
    N.Inductor('LLS2', 'ls2', '0', LISNL);
    N.ACAnalysis(50, 1e4, EMIFMax);
  end;
  N.AnalysisLine('* tran: v(a), v(p), i(LTVS);  ac: vdb(bl);  EMI: vm(nb,mid) = V(måler)/1 A');
end;

procedure TMod4Frame.BuildBOM(var L: TBOMList);
const
  Grp = 'Modul 4';
  BiStr: array[Boolean] of string = ('unidirektionel', 'bidirektionel');
begin
  if FN.OK and (FNIn.Filter <> efNone) and (FN.LfUsed > 0) then
  begin
    BOMAdd(L, 'L410', 'Spole', FormatEng(FN.LfUsed, 'H', 3), FN.LfUsed, '', '',
      Format('DM-indgangsfilter, I_DC %s, I_RMS %s, DCR <= %s', [FormatEng(FN.IinAvg, 'A', 3),
      FormatEng(FN.IinRms, 'A', 3), FormatEng(FNIn.LfDCR, 'Ω', 3)]), Grp);
    if FNIn.Filter = efPi then
      BOMAdd(L, 'C411', 'Kondensator', FormatEng(FNIn.Cf, 'F', 3), FNIn.Cf, '', '',
        'DM-filter, linjeside (pi)', Grp);
    if FNIn.DampOn and (FN.CdUsed > 0) then
    begin
      BOMAdd(L, 'C412', 'Kondensator', FormatEng(FN.CdUsed, 'F', 3), FN.CdUsed, '', '',
        'Dæmpnings-C over C_in (fx elektrolyt)', Grp);
      if FN.RdUsed > 0 then
        BOMAdd(L, 'R410', 'Modstand', FormatEng(FN.RdUsed, 'Ω', 3), FN.RdUsed, '', '',
          'Dæmpnings-R i serie med C_d (eller C_d''s ESR)', Grp);
    end;
  end;
  if FN.OK then
    BOMAdd(L, 'C410', 'Kondensator', FormatEng(FNIn.Cin, 'F', 3), FNIn.Cin, '', '',
      Format('C_in ved konverteren, rippelstrøm %s RMS', [FormatEng(FN.ICinRms, 'A', 3)]), Grp);
  if FB.OK then
  begin
    BOMAdd(L, 'FB401', 'Ferritperle', FormatEng(FBIn.Z100, 'Ω', 3) + ' @ 100 MHz', FBIn.Z100,
      '', '', Format('R_dc %s, I_rated %s, drift %s', [FormatEng(FBIn.Rdc, 'Ω', 3),
      FormatEng(FBIn.IRated, 'A', 3), FormatEng(FBIn.IDC, 'A', 3)]), Grp);
    if FBIn.CShunt > 0 then
      BOMAdd(L, 'C401', 'Kondensator', FormatEng(FBIn.CShunt, 'F', 3), FBIn.CShunt, '', '',
        Format('Shunt-C efter perle, ESR %s, ESL %s', [FormatEng(FBIn.CESR, 'Ω', 3),
        FormatEng(FBIn.CESL, 'H', 3)]), Grp);
  end;
  if FC.OK then
    BOMAdd(L, 'L401', 'CM-drossel', FormatEng(FC.L, 'H', 3), FC.L, '', '',
      Format('N = %d, I_dm %s, B_tot %s (B_sat %s)', [FCIn.N, FormatEng(FCIn.IDM, 'A', 3),
      FormatEng(FC.BTot, 'T', 3), FormatEng(FCIn.Bsat, 'T', 3)]), Grp);
  if FE.OK and FEIn.HasTVS then
    BOMAdd(L, 'D401', 'TVS-diode', FormatEng(FEIn.VBr, 'V', 3), FEIn.VBr, '', '',
      Format('%s, R_dyn %s, C %s, I_pk %s (IEC 61000-4-2 %s)', [
      BiStr[FEIn.BiDir], FormatEng(FEIn.RDyn, 'Ω', 3), FormatEng(FEIn.CTvs, 'F', 3),
      FormatEng(FE.ITvsPk, 'A', 3), FormatEng(FEIn.Volt, 'V', 3)]), Grp);
  if FE.OK and (FEIn.RS > 0) then
    BOMAdd(L, 'R401', 'Modstand', FormatEng(FEIn.RS, 'Ω', 3), FEIn.RS, '', '',
      'Seriemodstand TVS -> IC (ESD-aflastning)', Grp);
end;

procedure TMod4Frame.BuildCHeader(H: TCHeaderWriter);
begin
  H.Section(ModuleTitle);
  if FK.OK then
  begin
    H.DefineFloat('EE_EMC_FKNEE_HZ', FK.FKnee, 'knæfrekvens 0.5/t_r');
    H.DefineFloat('EE_EMC_LCRIT_M', FK.LCrit, 'kritisk sporlængde');
  end;
  if FR.OK and not IsNan(FR.WorstMargin) then
    H.DefineFloat('EE_EMC_RAD_MARGIN_DB', FR.WorstMargin, 'mindste margin til grænsen');
  if FX.OK then
  begin
    H.DefineFloat('EE_XTALK_NEXT_V', FX.VNext);
    H.DefineFloat('EE_XTALK_FEXT_V', FX.VFext);
  end;
  if FS.OK then
    H.DefineFloat('EE_SHIELD_SE_DB', FS.TotAtFMax, 'samlet SE ved f_max');
  if FN.OK then
  begin
    H.DefineFloat('EE_EMI_FSW_HZ', FNIn.Fsw);
    H.DefineFloat('EE_EMI_MARGIN_AV_DB', FN.WorstMargin, 'mindste margin til AV-grænsen med filter');
    if FNIn.Filter <> efNone then
      H.DefineFloat('EE_EMI_LF_H', FN.LfUsed, 'DM-filterspole');
    if not IsNan(FN.StabMargin) then
      H.DefineFloat('EE_EMI_MIDDLEBROOK_DB', FN.StabMargin);
  end;
  if FE.OK then
  begin
    H.DefineFloat('EE_ESD_TEST_V', FEIn.Volt);
    H.DefineFloat('EE_ESD_VPIN_PK_V', FE.VPPk, 'spids på IC-benet');
    H.DefineFloat('EE_ESD_IPIN_PK_A', FE.IIcPk);
  end;
end;

procedure TMod4Frame.SetGlobalWorstCase(const S: TWCSettings);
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
