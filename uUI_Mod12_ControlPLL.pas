{ ============================================================================
  EE-Suite Pro  -  uUI_Mod12_ControlPLL.pas
  Modul 12 GUI: kontrolteori, PID-regulator og PLL-loopfilter.

  Faneblade:
    1. PID-regulator ........ P/PI/PID i parallel- eller standardform, analog
                              op-amp-realisering (E-serie), digital regulator
                              (Tustin/Backward Euler), step-respons og Bode
    2. PLL loop-filter ...... 2. og 3. ordens passivt filter til charge-pump-PLL
                              (Integer-N/Fractional-N), E-serie, marginer,
                              reference-spur og låsetid
  SPICE-eksporten følger den aktive fane.
  ============================================================================ }
unit uUI_Mod12_ControlPLL;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Controls, StdCtrls, ExtCtrls, ComCtrls, Graphics,
  Forms, Grids, Spin, fpjson,
  TAGraph, TASeries, TATypes,
  uCore_UnitParser, uCore_ESeries, uCore_Export, uCore_WorstCase, uUI_ModuleBase,
  uEngine_Mod12_ControlPLL;

type
  TM12StateItem = record
    Key: string;
    Ctl: TControl;
  end;

  TMod12Frame = class(TEEModuleFrame)
  private
    FPages: TPageControl;
    FTimer: TTimer;
    FUpdating: Boolean;
    FState: array of TM12StateItem;
    { PID }
    cbDForm, cbDType, cbDPlant, cbDDisc, cbDRSer, cbDCSer: TComboBox;
    edDKp, edDKi, edDKd, edDTi, edDTd, edDN, edDK, edDTau, edDFn, edDZeta, edDTheta, edDFs,
      edDR1, edDTsim, edDUMin, edDUMax: TEngEdit;
    chkDSat: TCheckBox;
    gridD: TStringGrid;
    chDStep, chDMag, chDPh: TChart;
    sDY, sDYD, sDYW, sDYA, sDRef, sDMC, sDMCD, sDMCA, sDML, sDMLD, sDPL, sDPLD, sD180: TLineSeries;
    FDIn: TPIDInput;
    FD: TPIDResult;
    { PLL }
    cbLOrder, cbLRSer, cbLCSer: TComboBox;
    edLIcp, edLKv, edLFpfd, edLFvco, edLFc, edLPM, edLT31, edLLeak, edLDf, edLTol: TEngEdit;
    gridL: TStringGrid;
    chLMag, chLPh, chLStep: TChart;
    sLML, sLMLI, sLMT, sLPh, sL180, sLF, sLTolHi, sLTolLo: TLineSeries;
    FLIn: TPLLInput;
    FL: TPLLResult;

    procedure Reg(const Key: string; C: TControl);
    function MakeLeft(Tab: TTabSheet): TPanel;
    function RightPanel(Tab: TTabSheet): TPanel;
    procedure AddSplitTop(AParent: TWinControl; Above: TControl);
    function MakeResGrid(AParent: TWinControl; AHeight: Integer): TStringGrid;
    function TopChart(AParent: TWinControl; Above: TControl; const ATitle, XT, YT: string;
      LogX: Boolean; AHeight: Integer): TChart;
    procedure BuildPIDTab(Tab: TTabSheet);
    procedure BuildPLLTab(Tab: TTabSheet);
    procedure SIMCClick(Sender: TObject);
    procedure UpdateVisibility;
    procedure InputChanged(Sender: TObject);
    procedure TimerFired(Sender: TObject);
    procedure ResetClick(Sender: TObject);
    procedure Recalculate;
    procedure CalcPID;
    procedure CalcPLL;
    procedure SpicePID(N: TSpiceNetlist);
    procedure SpicePLL(N: TSpiceNetlist);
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
  OrderItems: array[0..1] of string = ('2. orden (C1, C2, R2)', '3. orden (+ R3, C3)');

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

function GTxt(const V: Double): string;
begin
  if IsNan(V) or IsInfinite(V) then Exit(F2(V));
  Result := FloatToStrDot(V, 7);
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

procedure SetXY(S: TLineSeries; const X, Y: array of Double; XFac, YFac: Double);
var
  i, N: Integer;
begin
  S.BeginUpdate;
  try
    S.Clear;
    N := Min(Length(X), Length(Y));
    for i := 0 to N - 1 do
      if not (IsNan(Y[i]) or IsInfinite(Y[i]) or IsNan(X[i])) then
        S.AddXY(X[i] * XFac, Y[i] * YFac);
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

{ ========================================================== TMod12Frame == }

constructor TMod12Frame.Create(AOwner: TComponent);
var
  T: array[0..1] of TTabSheet;
  i: Integer;
const
  Captions: array[0..1] of string = ('PID-regulator', 'PLL loop-filter');
begin
  inherited Create(AOwner);
  FUpdating := True;
  FPages := TPageControl.Create(Self);
  FPages.Parent := Self;
  FPages.Align := alClient;
  for i := 0 to 1 do
  begin
    T[i] := FPages.AddTabSheet;
    T[i].Caption := Captions[i];
  end;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 300;
  FTimer.OnTimer := @TimerFired;
  BuildPIDTab(T[0]);
  BuildPLLTab(T[1]);
  MakePlain([edDKp, edDKi, edDKd, edDN, edDK, edDZeta, edLPM, edLT31]);
  FPages.ActivePageIndex := 0;
  FUpdating := False;
  UpdateVisibility;
  FTimer.Enabled := True;
end;

function TMod12Frame.ModuleID: string;
begin
  Result := 'mod12_controlpll';
end;

function TMod12Frame.ModuleTitle: string;
begin
  Result := 'Modul 12: Kontrolteori, PID og faselåst sløjfe (PLL)';
end;

function TMod12Frame.SupportsSpice: Boolean;
begin
  Result := True;
end;

function TMod12Frame.SupportsBOM: Boolean;
begin
  Result := True;
end;

function TMod12Frame.SupportsCHeader: Boolean;
begin
  Result := True;
end;

procedure TMod12Frame.Reg(const Key: string; C: TControl);
begin
  SetLength(FState, Length(FState) + 1);
  FState[High(FState)].Key := Key;
  FState[High(FState)].Ctl := C;
end;

function TMod12Frame.MakeLeft(Tab: TTabSheet): TPanel;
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

function TMod12Frame.RightPanel(Tab: TTabSheet): TPanel;
begin
  Result := TPanel.Create(Self);
  Result.Parent := Tab;
  Result.Align := alClient;
  Result.BevelOuter := bvNone;
  Result.Caption := '';
end;

procedure TMod12Frame.AddSplitTop(AParent: TWinControl; Above: TControl);
var
  Spl: TSplitter;
begin
  Spl := TSplitter.Create(Self);
  Spl.Parent := AParent;
  Spl.Align := alTop;
  Spl.Top := Above.Top + Above.Height + 1;
  Spl.Height := Px(5);
end;

function TMod12Frame.MakeResGrid(AParent: TWinControl; AHeight: Integer): TStringGrid;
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
  Result.ColWidths[1] := Px(460);
  Result.Cells[0, 0] := 'Størrelse';
  Result.Cells[1, 0] := 'Værdi';
end;

function TMod12Frame.TopChart(AParent: TWinControl; Above: TControl; const ATitle, XT,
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

{ -------------------------------------------------------------------- PID }

procedure TMod12Frame.BuildPIDTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TPIDInput;
  Items: TStringArray;
  k: Integer;
begin
  D := DefaultPID;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Regulator');
  cbDType := MakeCombo(G, 'Type', PIDTypeNames, Ord(D.Kind), @InputChanged);
  cbDForm := MakeCombo(G, 'Parametrisering', PIDFormNames, Ord(D.Form), @InputChanged);
  edDKp := MakeEngEdit(G, 'K_p', '', D.Kp, @InputChanged);
  edDKi := MakeEngEdit(G, 'K_i', '1/s', D.Ki, @InputChanged);
  edDKd := MakeEngEdit(G, 'K_d', 's', D.Kd, @InputChanged);
  edDTi := MakeEngEdit(G, 'T_i', 's', D.Ti, @InputChanged);
  edDTd := MakeEngEdit(G, 'T_d', 's', D.Td, @InputChanged);
  edDN := MakeEngEdit(G, 'Derivatfilter N', '', D.NFilt, @InputChanged);
  MakeButton(G, 'SIMC-tuning fra procesmodellen', @SIMCClick);
  MakeInfoLabel(G, 'SIMC (Skogestad 2003) med τ_c = θ: PI for 1. orden og PID for 2. orden. ' +
    'Underdæmpede processer (ζ < 1) tilnærmes med τ1 = τ2 = 1/ω_n.');
  Reg('d_type', cbDType); Reg('d_form', cbDForm); Reg('d_kp', edDKp); Reg('d_ki', edDKi);
  Reg('d_kd', edDKd); Reg('d_ti', edDTi); Reg('d_td', edDTd); Reg('d_n', edDN);
  G := MakeGroup(SB, 'Procesmodel');
  cbDPlant := MakeCombo(G, 'Model', PlantNames, Ord(D.Plant), @InputChanged);
  edDK := MakeEngEdit(G, 'Forstærkning K', '', D.K, @InputChanged);
  edDTau := MakeEngEdit(G, 'Tidskonstant τ', 's', D.Tau, @InputChanged);
  edDFn := MakeEngEdit(G, 'Egenfrekvens f_n', 'Hz', D.Fn, @InputChanged);
  edDZeta := MakeEngEdit(G, 'Dæmpning ζ', '', D.Zeta, @InputChanged);
  edDTheta := MakeEngEdit(G, 'Dødtid θ', 's', D.Theta, @InputChanged);
  Reg('d_plant', cbDPlant); Reg('d_k', edDK); Reg('d_tau', edDTau); Reg('d_fn', edDFn);
  Reg('d_zeta', edDZeta); Reg('d_theta', edDTheta);
  G := MakeGroup(SB, 'Digital regulator');
  edDFs := MakeEngEdit(G, 'Samplingfrekvens f_s', 'Hz', D.Fs, @InputChanged);
  Items := nil;
  SetLength(Items, 2);
  for k := 0 to 1 do Items[k] := DiscNames[TDiscMethod(k)];
  cbDDisc := MakeCombo(G, 'Diskretisering', Items, Ord(D.Disc), @InputChanged);
  Reg('d_fs', edDFs); Reg('d_disc', cbDDisc);
  chkDSat := MakeCheck(G, 'Aktuatorbegrænsning med anti-windup', D.Saturate, @InputChanged);
  edDUMin := MakeEngEdit(G, 'U_min (aktuator)', '', D.UMin, @InputChanged);
  edDUMax := MakeEngEdit(G, 'U_max (aktuator)', '', D.UMax, @InputChanged);
  MakeInfoLabel(G, 'Med begrænsning klippes u til [U_min, U_max], og integralet fryses, når det ' +
    'ville skubbe u længere ud i mætning (betinget integration). Step-plottet viser også ' +
    'forløbet uden anti-windup. C-headeren får grænserne og en færdig ee_ctrl_step().');
  Reg('d_sat', chkDSat); Reg('d_umin', edDUMin); Reg('d_umax', edDUMax);
  G := MakeGroup(SB, 'Analog op-amp-realisering');
  edDR1 := MakeEngEdit(G, 'R1201 (indgang)', 'Ω', D.R1, @InputChanged);
  cbDRSer := MakeCombo(G, 'E-serie R', ESeriesItems(False), Ord(D.RSeries), @InputChanged);
  cbDCSer := MakeCombo(G, 'E-serie C', ESeriesItems(False), Ord(D.CSeries), @InputChanged);
  MakeInfoLabel(G, 'Inverterende trin: Z_in = R1201 ∥ (R1203 + C1201), Z_f = R1202 + C1202, ' +
    'efterfulgt af en inverter (R1204 = R1205) så fortegnet bliver positivt.');
  Reg('d_r1', edDR1); Reg('d_rser', cbDRSer); Reg('d_cser', cbDCSer);
  G := MakeGroup(SB, 'Simulering');
  edDTsim := MakeEngEdit(G, 'Simuleringstid (0 = auto)', 's', D.TSim, @InputChanged);
  Reg('d_tsim', edDTsim);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridD := MakeResGrid(Right, Px(300));
  chDStep := TopChart(Right, gridD, 'Lukket sløjfe: enhedsstep i reference', 't', 'y', False,
    Px(240));
  sDRef := AddLine(chDStep, 'Reference', clD, 1, psDash);
  sDY := AddLine(chDStep, 'Analog (ideel)', clA, 2);
  sDYA := AddLine(chDStep, 'Analog (E-serie)', clC, 1, psDash);
  sDYD := AddLine(chDStep, 'Digital', clB, 2, psDot);
  sDYW := AddLine(chDStep, 'Digital uden anti-windup', clE, 1, psDashDot);
  chDMag := TopChart(Right, chDStep, 'Bode: amplitude', 'f', '|H| [dB]', True, Px(220));
  sDMC := AddLine(chDMag, 'Regulator C (ideel)', clA, 2);
  sDMCA := AddLine(chDMag, 'C (E-serie)', clC, 1, psDash);
  sDMCD := AddLine(chDMag, 'C (digital)', clB, 1, psDot);
  sDML := AddLine(chDMag, 'Åben sløjfe L = C·G', clE, 2);
  sDMLD := AddLine(chDMag, 'L digital (inkl. ZOH)', clD, 1, psDot);
  chDPh := TopChart(Right, chDMag, 'Bode: fase af åben sløjfe', 'f', '∠L [°]', True, 0);
  sD180 := AddLine(chDPh, '-180°', clD, 1, psDash);
  sDPL := AddLine(chDPh, '∠L (analog)', clE, 2);
  sDPLD := AddLine(chDPh, '∠L (digital)', clB, 1, psDot);
end;

procedure TMod12Frame.SIMCClick(Sender: TObject);
var
  I: TPIDInput;
  Kp, Ti, Td: Double;
begin
  I := DefaultPID;
  I.Plant := TPlantKind(EnsureRange(cbDPlant.ItemIndex, 0, 1));
  I.K := edDK.Value; I.Tau := edDTau.Value; I.Fn := edDFn.Value; I.Zeta := edDZeta.Value;
  I.Theta := edDTheta.Value;
  if (I.K = 0) or IsNan(I.K) or ((I.Plant = pkFirst) and not (I.Tau > 0)) or
    ((I.Plant = pkSecond) and not ((I.Fn > 0) and (I.Zeta > 0))) or not (I.Theta >= 0) then
  begin
    Status('SIMC: procesmodellen er ugyldig');
    Exit;
  end;
  SIMCTune(I, Kp, Ti, Td);
  FUpdating := True;
  try
    cbDForm.ItemIndex := Ord(pfStandard);
    edDKp.SetValue(Kp);
    edDTi.SetValue(Ti);
    edDTd.SetValue(Td);
    if Td > 0 then cbDType.ItemIndex := Ord(ptPID) else cbDType.ItemIndex := Ord(ptPI);
  finally
    FUpdating := False;
  end;
  UpdateVisibility;
  Status(Format('SIMC: K_p = %s, T_i = %s, T_d = %s', [FloatToStrDot(Kp, 4),
    FormatEng(Ti, 's'), FormatEng(Td, 's')]));
  InputChanged(nil);
end;

{ -------------------------------------------------------------------- PLL }

procedure TMod12Frame.BuildPLLTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TPLLInput;
begin
  D := DefaultPLL;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'PLL');
  cbLOrder := MakeCombo(G, 'Loop-filter', OrderItems, D.Order - 2, @InputChanged);
  edLIcp := MakeEngEdit(G, 'Charge-pump I_CP', 'A', D.ICP, @InputChanged);
  edLKv := MakeEngEdit(G, 'K_VCO', 'Hz/V', D.KVCO, @InputChanged);
  edLFpfd := MakeEngEdit(G, 'f_PFD (reference/R)', 'Hz', D.FPFD, @InputChanged);
  edLFvco := MakeEngEdit(G, 'f_VCO (udgang)', 'Hz', D.FVCO, @InputChanged);
  MakeInfoLabel(G, 'K_VCO i Hz/V: 30 MHz/V skrives 30M. N = f_VCO/f_PFD. Et ikke-helt N betyder Fractional-N: fraktional-spur ' +
    'ved brøkdelen·f_PFD vurderes også.');
  Reg('l_order', cbLOrder); Reg('l_icp', edLIcp); Reg('l_kv', edLKv); Reg('l_fpfd', edLFpfd);
  Reg('l_fvco', edLFvco);
  G := MakeGroup(SB, 'Design');
  edLFc := MakeEngEdit(G, 'Sløjfebåndbredde f_c', 'Hz', D.Fc, @InputChanged);
  edLPM := MakeEngEdit(G, 'Fasemargin φ_m', '°', D.PM, @InputChanged);
  edLT31 := MakeEngEdit(G, 'T31 = T3/T1 (3. orden)', '', D.T31, @InputChanged);
  cbLRSer := MakeCombo(G, 'E-serie R', ESeriesItems(False), Ord(D.RSeries), @InputChanged);
  cbLCSer := MakeCombo(G, 'E-serie C', ESeriesItems(False), Ord(D.CSeries), @InputChanged);
  MakeInfoLabel(G, 'Tommelfingerregel: f_c ≤ f_PFD/10. Større T31 dæmper reference-spurs ' +
    'mere, men giver mindre C3 og større R3 (støj).');
  Reg('l_fc', edLFc); Reg('l_pm', edLPM); Reg('l_t31', edLT31); Reg('l_rser', cbLRSer);
  Reg('l_cser', cbLCSer);
  G := MakeGroup(SB, 'Spur og låsetid');
  edLLeak := MakeEngEdit(G, 'CP-læk I_læk', 'A', D.ILeak, @InputChanged);
  edLDf := MakeEngEdit(G, 'Frekvensspring Δf', 'Hz', D.DeltaF, @InputChanged);
  edLTol := MakeEngEdit(G, 'Låsetolerance', 'Hz', D.FTol, @InputChanged);
  Reg('l_leak', edLLeak); Reg('l_df', edLDf); Reg('l_tol', edLTol);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridL := MakeResGrid(Right, Px(290));
  chLMag := TopChart(Right, gridL, 'Bode: åben og lukket sløjfe', 'f', '[dB]', True, Px(210));
  sLMLI := AddLine(chLMag, '|L| (beregnede værdier)', clD, 1, psDash);
  sLML := AddLine(chLMag, '|L| (E-serie)', clA, 2);
  sLMT := AddLine(chLMag, '|T| = |L/(1+L)| (lukket, normeret)', clC, 2);
  chLPh := TopChart(Right, chLMag, 'Fase af åben sløjfe', 'f', '∠L [°]', True, Px(160));
  sL180 := AddLine(chLPh, '-180°', clD, 1, psDash);
  sLPh := AddLine(chLPh, '∠L (E-serie)', clE, 2);
  chLStep := TopChart(Right, chLPh, 'Frekvensspring (lineær model)', 't', 'Δf_ud [Hz]', False, 0);
  sLTolHi := AddLine(chLStep, 'Δf ± tolerance', clD, 1, psDash);
  sLTolLo := AddLine(chLStep, '', clD, 1, psDash, False);
  sLF := AddLine(chLStep, 'f_ud(t) - f_start', clA, 2);
end;

procedure TMod12Frame.UpdateVisibility;
var
  Par, Kd, Ki, Sec: Boolean;
begin
  Par := cbDForm.ItemIndex = Ord(pfParallel);
  Ki := cbDType.ItemIndex <> Ord(ptP);
  Kd := cbDType.ItemIndex = Ord(ptPID);
  edDKi.Enabled := Par and Ki;
  edDKd.Enabled := Par and Kd;
  edDTi.Enabled := (not Par) and Ki;
  edDTd.Enabled := (not Par) and Kd;
  edDN.Enabled := Kd;
  Sec := cbDPlant.ItemIndex = Ord(pkSecond);
  edDTau.Enabled := not Sec;
  edDFn.Enabled := Sec;
  edDZeta.Enabled := Sec;
  edLT31.Enabled := cbLOrder.ItemIndex = 1;
  edDUMin.Enabled := chkDSat.Checked;
  edDUMax.Enabled := chkDSat.Checked;
  RestackGroups(Self);
end;

procedure TMod12Frame.InputChanged(Sender: TObject);
begin
  if FUpdating then Exit;
  if (Sender = cbDForm) or (Sender = cbDType) or (Sender = cbDPlant) or (Sender = cbLOrder) or
    (Sender = chkDSat) then
    UpdateVisibility;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TMod12Frame.TimerFired(Sender: TObject);
begin
  FTimer.Enabled := False;
  Recalculate;
end;

procedure TMod12Frame.ResetClick(Sender: TObject);
begin
  ResetToDefaults;
end;

procedure TMod12Frame.SetGlobalESeries(S: TESeries);
begin
  inherited SetGlobalESeries(S);
  if (S = esExact) or FUpdating then Exit;
  FUpdating := True;
  try
    cbDRSer.ItemIndex := Ord(S);
    cbLRSer.ItemIndex := Ord(S);
  finally
    FUpdating := False;
  end;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TMod12Frame.Recalculate;
begin
  CalcPID;
  CalcPLL;
end;

{ ============================================================ beregning }

procedure TMod12Frame.CalcPID;
var
  I: TPIDInput;
  R: TPIDResult;
  Fac: Double;
  U: string;
  WV: TWCVarArray;
  WKp, WKi, WKd, WPM: TWCResult;
begin
  GridClear(gridD);
  sDY.Clear; sDYD.Clear; sDYW.Clear; sDYA.Clear; sDRef.Clear; sDMC.Clear; sDMCD.Clear; sDMCA.Clear;
  sDML.Clear; sDMLD.Clear; sDPL.Clear; sDPLD.Clear; sD180.Clear;
  I := DefaultPID;
  I.Form := TPIDForm(EnsureRange(cbDForm.ItemIndex, 0, 1));
  I.Kind := TPIDType(EnsureRange(cbDType.ItemIndex, 0, 2));
  I.Kp := edDKp.Value; I.Ki := edDKi.Value; I.Kd := edDKd.Value; I.Ti := edDTi.Value;
  I.Td := edDTd.Value; I.NFilt := edDN.Value;
  I.Plant := TPlantKind(EnsureRange(cbDPlant.ItemIndex, 0, 1));
  I.K := edDK.Value; I.Tau := edDTau.Value; I.Fn := edDFn.Value; I.Zeta := edDZeta.Value;
  I.Theta := edDTheta.Value; I.Fs := edDFs.Value;
  I.Disc := TDiscMethod(EnsureRange(cbDDisc.ItemIndex, 0, 1));
  I.R1 := edDR1.Value; I.RSeries := SeriesFromCombo(cbDRSer); I.CSeries := SeriesFromCombo(cbDCSer);
  I.TSim := edDTsim.Value;
  I.Saturate := chkDSat.Checked;
  I.UMin := edDUMin.Value;
  I.UMax := edDUMax.Value;
  FDIn := I;
  R := AnalyzePID(I);
  FD := R;
  if not R.OK then
  begin
    GridRow(gridD, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridD, ['K_p / K_i / K_d', GTxt(R.Kp) + ' / ' + GTxt(R.Ki) + ' 1/s / ' + GTxt(R.Kd) + ' s']);
  GridRow(gridD, ['T_i / T_d / T_f', Eng(R.Ti, 's') + ' / ' + Eng(R.Td, 's') + ' / ' +
    Eng(R.Tf, 's')]);
  GridRow(gridD, [Format('Digital (%s, T = %s): b0, b1, b2', [DiscNames[I.Disc],
    FormatEng(1 / I.Fs, 's')]), GTxt(R.B[0]) + ', ' + GTxt(R.B[1]) + ', ' + GTxt(R.B[2])]);
  GridRow(gridD, ['Differensligning', 'u[k] = b0·e[k] + b1·e[k-1] + b2·e[k-2] - a1·u[k-1] - a2·u[k-2]']);
  GridRow(gridD, ['Digital: a1, a2', GTxt(R.A[1]) + ', ' +
    GTxt(R.A[2]) + OkTxt(R.DigitalStable, '',
    '  ADVARSEL: pol nær z = -1 (T_f < T/2) - hæv f_s eller brug Backward Euler')]);
  if R.AnalogOK then
  begin
    case I.Kind of
      ptP: GridRow(gridD, ['Analog: R1201 / R1202', Eng(R.R1, 'Ω') + ' / ' + Eng(R.R2, 'Ω')]);
      ptPI: GridRow(gridD, ['Analog: R1201 / R1202 / C1202', Eng(R.R1, 'Ω') + ' / ' +
        Eng(R.R2, 'Ω') + ' / ' + Eng(R.C2, 'F')]);
    else
      GridRow(gridD, ['Analog: R1201 / R1202 / R1203 / C1201 / C1202', Eng(R.R1, 'Ω') + ' / ' +
        Eng(R.R2, 'Ω') + ' / ' + Eng(R.Rd, 'Ω') + ' / ' + Eng(R.C1, 'F') + ' / ' + Eng(R.C2, 'F')]);
    end;
    GridRow(gridD, ['Analog: beregnede værdier', Eng(R.R2I, 'Ω') + OkTxt(I.Kind = ptPID,
      ' / ' + Eng(R.RdI, 'Ω') + ' / ' + Eng(R.C1I, 'F'), '') + OkTxt(I.Kind <> ptP,
      ' / ' + Eng(R.C2I, 'F'), '')]);
    GridRow(gridD, ['Analog med E-serie: K_p / K_i / K_d / T_f', GTxt(R.KpA) + ' / ' +
      GTxt(R.KiA) + ' / ' + GTxt(R.KdA) + ' / ' + Eng(R.TfA, 's')]);
    { fælles worst-case: E-serie-R og -C med tolerance + TK }
    PIDWorstCase(I, R, FGlobalWC, WV, WKp, WKi, WKd, WPM);
    if WKp.OK then
      GridRow(gridD, ['Worst-case K_p (analog)', GTxt(WKp.Min) + ' … ' + GTxt(WKp.Max) + '  (' +
        WCSpreadPct(WKp) + ')']);
    if WKi.OK then
      GridRow(gridD, ['Worst-case K_i (analog)', GTxt(WKi.Min) + ' … ' + GTxt(WKi.Max) + ' 1/s  (' +
        WCSpreadPct(WKi) + ')']);
    if WKd.OK then
      GridRow(gridD, ['Worst-case K_d (analog)', GTxt(WKd.Min) + ' … ' + GTxt(WKd.Max) + ' s  (' +
        WCSpreadPct(WKd) + ')']);
    if WPM.OK then
      GridRow(gridD, ['Worst-case fasemargin (analog, E-serie)', F2(WPM.Min, '0.0') + '° … ' +
        F2(WPM.Max, '0.0') + '°' + OkTxt(WPM.Min >= 45, '', OkTxt(WPM.Min > 0, '  (lav)',
        '  USTABIL i værste hjørne')) + '  (mest ' + WCDominantText(WV, WPM) + ')']);
  end
  else
    GridRow(gridD, ['Analog realisering', R.AnalogMsg]);
  GridRow(gridD, ['Krydsfrekvens / fasemargin (analog)', Eng(R.Wc / (2 * Pi), 'Hz') + ' / ' +
    F2(R.PM, '0.0') + '°' + OkTxt(R.PM >= 45, '', OkTxt(R.PM > 0, '  (lav)', '  USTABIL'))]);
  GridRow(gridD, ['Forstærkningsmargin (analog)', F2(R.GM, '0.0') + ' dB ved ' +
    Eng(R.W180 / (2 * Pi), 'Hz')]);
  GridRow(gridD, ['Fasemargin digital (inkl. ZOH) / E-serie', F2(R.PMD, '0.0') + '° / ' +
    F2(R.PMA, '0.0') + '°']);
  if R.Unstable then
    GridRow(gridD, ['Step-respons (analog)', 'USTABIL'])
  else
    GridRow(gridD, ['Step analog: oversving / t_r / t_s(2 %)', F2(R.OvershootPct, '0.0') + ' % / ' +
      Eng(R.TRise, 's') + ' / ' + Eng(R.TSettle, 's')]);
  if R.UnstableD then
    GridRow(gridD, ['Step-respons (digital)', 'USTABIL'])
  else
    GridRow(gridD, ['Step digital: oversving / t_r / t_s(2 %)', F2(R.OvershootD, '0.0') + ' % / ' +
      Eng(R.TRiseD, 's') + ' / ' + Eng(R.TSettleD, 's')]);
  GridRow(gridD, ['Slutværdi', F2(R.YFinal, '0.0000') + OkTxt(R.Ki > 0, ' (integralvirkning)',
    ' (P: statisk fejl)')]);
  if I.Saturate then
  begin
    GridRow(gridD, ['Aktuatorgrænser U_min / U_max', GTxt(I.UMin) + ' / ' + GTxt(I.UMax) +
      OkTxt(R.SatActive, '  (udgangen rammer grænsen)', '  (rammes ikke i dette step)')]);
    if not IsNan(R.OvershootW) then
      GridRow(gridD, ['Uden anti-windup: oversving / t_s(2 %)', F2(R.OvershootW, '0.0') + ' % / ' +
        Eng(R.TSettleW, 's')])
    else
      GridRow(gridD, ['Uden anti-windup', 'ustabil / indsvinger ikke']);
    if (I.K <> 0) and not IsNan(R.YFinal) and ((R.YFinal / I.K > I.UMax) or
      (R.YFinal / I.K < I.UMin)) then
      GridRow(gridD, ['ADVARSEL', 'Slutværdien kræver u = ' + GTxt(R.YFinal / I.K) +
        ' uden for grænserne – referencen kan ikke nås']);
  end;
  if Length(R.T) > 1 then
  begin
    TimeScale(R.T[High(R.T)], Fac, U);
    chDStep.BottomAxis.Title.Caption := 't [' + U + ']';
    HLine(sDRef, 0, R.T[High(R.T)] * Fac, 1);
    SetXY(sDY, R.T, R.Y, Fac, 1);
    SetXY(sDYD, R.T, R.YD, Fac, 1);
    if R.YW <> nil then SetXY(sDYW, R.T, R.YW, Fac, 1);
    if R.YA <> nil then SetXY(sDYA, R.T, R.YA, Fac, 1);
  end;
  SetXY(sDMC, R.F, R.MagC, 1, 1);
  SetXY(sDMCA, R.F, R.MagCA, 1, 1);
  SetXY(sDMCD, R.F, R.MagCD, 1, 1);
  SetXY(sDML, R.F, R.MagL, 1, 1);
  SetXY(sDMLD, R.F, R.MagLD, 1, 1);
  SetXY(sDPL, R.F, R.PhL, 1, 1);
  SetXY(sDPLD, R.F, R.PhLD, 1, 1);
  HLine(sD180, R.F[0], R.F[High(R.F)], -180);
end;

procedure TMod12Frame.CalcPLL;
var
  I: TPLLInput;
  R: TPLLResult;
  Fac, YF: Double;
  U, YU: string;
  WV: TWCVarArray;
  WFc, WPM: TWCResult;
begin
  GridClear(gridL);
  sLML.Clear; sLMLI.Clear; sLMT.Clear; sLPh.Clear; sL180.Clear; sLF.Clear; sLTolHi.Clear;
  sLTolLo.Clear;
  I := DefaultPLL;
  I.Order := EnsureRange(cbLOrder.ItemIndex, 0, 1) + 2;
  I.ICP := edLIcp.Value; I.KVCO := edLKv.Value; I.FPFD := edLFpfd.Value; I.FVCO := edLFvco.Value;
  I.Fc := edLFc.Value; I.PM := edLPM.Value; I.T31 := edLT31.Value; I.ILeak := edLLeak.Value;
  I.DeltaF := edLDf.Value; I.FTol := edLTol.Value;
  I.RSeries := SeriesFromCombo(cbLRSer); I.CSeries := SeriesFromCombo(cbLCSer);
  FLIn := I;
  R := AnalyzePLL(I);
  FL := R;
  if not R.OK then
  begin
    GridRow(gridL, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridL, ['N = f_VCO/f_PFD', FloatToStrDot(R.N, 9) + OkTxt(R.Frac > 1e-9,
    '  (Fractional-N)', '  (Integer-N)')]);
  GridRow(gridL, ['Tidskonstanter T1 / T2 / T3', Eng(R.T1, 's') + ' / ' + Eng(R.T2, 's') + ' / ' +
    Eng(R.T3, 's')]);
  GridRow(gridL, ['C1203 / C1204 / C1205 (beregnet)', Eng(R.C1I, 'F') + ' / ' + Eng(R.C2I, 'F') +
    OkTxt(I.Order = 3, ' / ' + Eng(R.C3I, 'F'), '')]);
  GridRow(gridL, ['R1206 / R1207 (beregnet)', Eng(R.R2I, 'Ω') + OkTxt(I.Order = 3, ' / ' +
    Eng(R.R3I, 'Ω'), '')]);
  GridRow(gridL, ['E-serie: C1203 / C1204 / C1205', Eng(R.C1, 'F') + ' / ' + Eng(R.C2, 'F') +
    OkTxt(I.Order = 3, ' / ' + Eng(R.C3, 'F'), '')]);
  GridRow(gridL, ['E-serie: R1206 / R1207', Eng(R.R2, 'Ω') + OkTxt(I.Order = 3, ' / ' +
    Eng(R.R3, 'Ω'), '')]);
  GridRow(gridL, ['Faktisk f_c / fasemargin (E-serie)', Eng(R.FcAct, 'Hz') + ' / ' +
    F2(R.PMAct, '0.0') + '°  (mål ' + Eng(I.Fc, 'Hz') + ' / ' + F2(I.PM, '0.0') + '°)']);
  { fælles worst-case: sløjfefiltrets R og C med tolerance + TK (I_CP og K_VCO som angivet) }
  PLLWorstCase(I, R, FGlobalWC, WV, WFc, WPM);
  if WFc.OK then
    GridRow(gridL, ['Worst-case f_c', WCLineText(WV, WFc, 'Hz')]);
  if WPM.OK then
    GridRow(gridL, ['Worst-case fasemargin', F2(WPM.Min, '0.0') + '° … ' + F2(WPM.Max, '0.0') +
      '°  (mest ' + WCDominantText(WV, WPM) + ')']);
  GridRow(gridL, ['Lukket sløjfe: -3 dB / peaking', Eng(R.F3dB, 'Hz') + ' / ' +
    F2(R.PeakingdB, '0.00') + ' dB']);
  GridRow(gridL, ['|L| ved f_PFD (filterdæmpning)', F2(R.LPFDdB, '0.0') + ' dB']);
  GridRow(gridL, ['Reference-spur fra læk', F2(R.SpurdBc, '0.0') + ' dBc  (|Z(f_PFD)| = ' +
    Eng(R.ZPFD, 'Ω') + ')']);
  if not IsNan(R.FFrac) then
    GridRow(gridL, ['Fraktional-spur: offset / |T| der', Eng(R.FFrac, 'Hz') + ' / ' +
      F2(R.FracGaindB, '0.0') + ' dB' + OkTxt(R.FFrac < R.F3dB,
      '  (INDEN FOR BÅNDBREDDEN: passerer udæmpet)', '')]);
  GridRow(gridL, ['Låsetid til ±' + Eng(I.FTol, 'Hz') + ' efter ' + Eng(I.DeltaF, 'Hz') + '-spring',
    Eng(R.TLock, 's') + '  (oversving ' + Eng(R.OvershootHz, 'Hz') + ')']);
  SetXY(sLMLI, R.F, R.MagLI, 1, 1);
  SetXY(sLML, R.F, R.MagL, 1, 1);
  SetXY(sLMT, R.F, R.MagT, 1, 1);
  SetXY(sLPh, R.F, R.PhL, 1, 1);
  HLine(sL180, R.F[0], R.F[High(R.F)], -180);
  if Length(R.T) > 1 then
  begin
    TimeScale(R.T[High(R.T)], Fac, U);
    chLStep.BottomAxis.Title.Caption := 't [' + U + ']';
    if I.DeltaF >= 2e6 then begin YF := 1e-6; YU := 'MHz'; end
    else if I.DeltaF >= 2e3 then begin YF := 1e-3; YU := 'kHz'; end
    else begin YF := 1; YU := 'Hz'; end;
    chLStep.LeftAxis.Title.Caption := 'Δf_ud [' + YU + ']';
    SetXY(sLF, R.T, R.Fout, Fac, YF);
    HLine(sLTolHi, 0, R.T[High(R.T)] * Fac, (I.DeltaF + I.FTol) * YF);
    HLine(sLTolLo, 0, R.T[High(R.T)] * Fac, (I.DeltaF - I.FTol) * YF);
  end;
end;

{ ================================================================ eksport }

procedure TMod12Frame.BuildSpice(N: TSpiceNetlist);
begin
  N.Comment(ModuleTitle);
  if FPages.ActivePageIndex = 1 then SpicePLL(N) else SpicePID(N);
end;

procedure TMod12Frame.SpicePID(N: TSpiceNetlist);
var
  I: TPIDInput;
  TEnd, wn, F1, F2_, YMax: Double;
  Sfx: string;
  k: Integer;
begin
  if not (FD.OK and FD.AnalogOK) then
  begin
    N.Comment('PID: ugyldige indtastninger eller ingen analog realisering - udeladt');
    Exit;
  end;
  I := FDIn;
  if Length(FD.T) > 1 then TEnd := FD.T[High(FD.T)]
  else TEnd := 10;
  N.Comment('Analog PID (E-serie) i lukket sløjfe med procesmodellen (.tran) og regulatoren');
  N.Comment('alene i et AC-testkredsløb (.ac). Op-amp: enkelt-pol makromodel, 10 MHz GBW.');
  N.Comment(Format('Motor (E-serie): K_p = %s, K_i = %s, K_d = %s, T_f = %s.',
    [FloatToStrDot(FD.KpA, 5), FloatToStrDot(FD.KiA, 5), FloatToStrDot(FD.KdA, 5),
    FormatEng(FD.TfA, 's')]));
  YMax := NaN;
  for k := 0 to High(FD.YA) do
    if not IsNan(FD.YA[k]) and (IsNan(YMax) or (FD.YA[k] > YMax)) then YMax := FD.YA[k];
  if not IsNan(YMax) then
    N.Comment(Format('Motor: step-respons med E-serie-regulatoren, y_max = %s (sammenlign med .meas ymax).',
      [FloatToStrDot(YMax, 5)]));
  N.DefineOpAmpModel('OPA', 1e6, 10e6, 10);
  for k := 0 to 1 do
  begin
    if k = 0 then Sfx := '' else Sfx := 'B';
    if k = 0 then
    begin
      N.Comment('--- lukket sløjfe ---');
      N.Line(Format('VREF ref 0 PULSE(0 1 %s 1n 1n 1e6 2e6)', [FormatSpice(TEnd * 1e-6)]));
      N.Line('EERR err 0 ref yd 1');
    end
    else
    begin
      N.Comment('--- AC-test af regulatoren: V(uB) = C(jω) ---');
      N.Line('VAC errB 0 DC 0 AC 1');
    end;
    N.Resistor('R1201' + Sfx, 'err' + Sfx, 'inv' + Sfx, FD.R1, 'Z_in');
    if I.Kind = ptPID then
    begin
      N.Resistor('R1203' + Sfx, 'err' + Sfx, 'dd' + Sfx, FD.Rd, 'derivatfilter');
      N.Capacitor('C1201' + Sfx, 'dd' + Sfx, 'inv' + Sfx, FD.C1, 'D-led');
    end;
    if I.Kind = ptP then
      N.Resistor('R1202' + Sfx, 'inv' + Sfx, 'o1' + Sfx, FD.R2, 'Z_f')
    else
    begin
      N.Resistor('R1202' + Sfx, 'inv' + Sfx, 'fz' + Sfx, FD.R2, 'Z_f');
      N.Capacitor('C1202' + Sfx, 'fz' + Sfx, 'o1' + Sfx, FD.C2, 'I-led');
    end;
    N.OpAmp('XU1' + Sfx, '0', 'inv' + Sfx, 'o1' + Sfx, 'OPA');
    N.Resistor('R1204' + Sfx, 'o1' + Sfx, 'inv2' + Sfx, 10e3, 'inverter');
    N.Resistor('R1205' + Sfx, 'inv2' + Sfx, 'u' + Sfx, 10e3, 'inverter');
    N.OpAmp('XU2' + Sfx, '0', 'inv2' + Sfx, 'u' + Sfx, 'OPA');
  end;
  N.Comment('--- procesmodel ---');
  if I.Plant = pkFirst then
  begin
    N.Line(Format('EPL p1 0 u 0 %s', [FloatToStrDot(I.K, 8)]));
    N.Resistor('RPL', 'p1', 'y', 1, 'τ = RPL·CPL');
    N.Capacitor('CPL', 'y', '0', I.Tau, '');
  end
  else
  begin
    wn := 2 * Pi * I.Fn;
    N.Line('GX1 0 y x2 0 1');
    N.Capacitor('CX1', 'y', '0', 1, 'x1 = y');
    N.Line(Format('BX2 0 x2 I=%s*(%s*V(u)-V(y))-%s*V(x2)', [FormatSpice(Sqr(wn), 8),
      FloatToStrDot(I.K, 8), FormatSpice(2 * I.Zeta * wn, 8)]));
    N.Capacitor('CX2', 'x2', '0', 1, 'x2 = dy/dt');
  end;
  if I.Theta > 0 then
  begin
    N.Line('EBUF yb 0 y 0 1');
    N.Line(Format('TDEL yb 0 yd 0 Z0=1 TD=%s', [FormatSpice(I.Theta)]));
    N.Resistor('RTD', 'yd', '0', 1, 'tilpasset afslutning af dødtidslinjen');
  end
  else
    N.Line('EBUF yd 0 y 0 1');
  N.AnalysisLine(Format('.tran %s %s 0 %s', [FormatSpice(TEnd / 4000), FormatSpice(TEnd),
    FormatSpice(TEnd / 4000)]));
  F1 := FD.F[0];
  F2_ := FD.F[High(FD.F)];
  N.AnalysisLine('.meas tran ymax MAX V(yd)');
  N.AnalysisLine(Format('.meas tran yend FIND V(yd) AT=%s', [FormatSpice(TEnd * 0.999)]));
  N.AnalysisLine('* AC-analyse af regulatoren (V(uB) = C(jω)): ngspice -b udfører kun .meas for én');
  N.AnalysisLine('* analysetype, så fjern "*" fra de to linjer herunder og sæt "*" foran .tran-linjerne.');
  N.AnalysisLine(Format('*.ac dec 50 %s %s', [FormatSpice(F1), FormatSpice(F2_)]));
  N.AnalysisLine(Format('*.meas ac cmag FIND vm(uB) AT=%s', [FormatSpice(FD.Wc / (2 * Pi))]));
  N.Probe('V(ref) V(yd) V(u) V(uB)');
end;

procedure TMod12Frame.SpicePLL(N: TSpiceNetlist);
var
  I: TPLLInput;
  TEnd, Kv: Double;
  k: Integer;
  Sfx, NOut: string;
begin
  if not FL.OK then
  begin
    N.Comment('PLL: ugyldige indtastninger - udeladt');
    Exit;
  end;
  I := FLIn;
  Kv := 2 * Pi * I.KVCO;
  if Length(FL.T) > 1 then TEnd := FL.T[High(FL.T)]
  else TEnd := 30 / (2 * Pi * I.Fc);
  N.Comment(Format('PLL-loopfilter (%d. orden, E-serie) i to kopier:', [I.Order]));
  N.Comment(' 1) .ac: V(vt) = Z(jω) med 1 A AC i charge-pump-noden;');
  N.Comment(' 2) .tran: lineær fasemodel (V = rad) af hele sløjfen efter et frekvensspring.');
  N.Comment(Format('Motor: f_c = %s, φ_m = %s°, |Z(f_PFD)| = %s, låsetid = %s, oversving = %s.',
    [FormatEng(FL.FcAct, 'Hz'), FloatToStrDot(FL.PMAct, 4), FormatEng(FL.ZPFD, 'Ω'),
    Eng(FL.TLock, 's'), Eng(FL.OvershootHz, 'Hz')]));
  for k := 0 to 1 do
  begin
    if k = 0 then Sfx := '' else Sfx := 'T';
    if I.Order = 3 then NOut := 'vt' + Sfx else NOut := 'cp' + Sfx;
    N.Capacitor('C1203' + Sfx, 'cp' + Sfx, '0', FL.C1, 'C1');
    N.Resistor('R1206' + Sfx, 'cp' + Sfx, 'z' + Sfx, FL.R2, 'R2');
    N.Capacitor('C1204' + Sfx, 'z' + Sfx, '0', FL.C2, 'C2');
    if I.Order = 3 then
    begin
      N.Resistor('R1207' + Sfx, 'cp' + Sfx, NOut, FL.R3, 'R3');
      N.Capacitor('C1205' + Sfx, NOut, '0', FL.C3, 'C3');
    end;
    if k = 0 then
    begin
      N.Line('IAC 0 cp DC 0 AC 1');
      if I.Order = 2 then N.Line('EVT vt 0 cp 0 1');
      N.Resistor('RDC', 'cp', '0', 1e12, 'DC-sti til arbejdspunktet (påvirker ikke Z)');
    end
    else
    begin
      N.Comment(Format('fasemodel: Δf_ref = Δf/N = %s', [FormatEng(I.DeltaF / FL.N, 'Hz')]));
      N.Line('VONE one 0 DC 1');
      N.Line(Format('GREF 0 thr one 0 %s', [FormatSpice(2 * Pi * I.DeltaF / FL.N, 8)]));
      N.Capacitor('CREF', 'thr', '0', 1, 'reference-fase [rad]');
      N.Line(Format('GVCO 0 thv %s 0 %s', [NOut, FormatSpice(Kv, 8)]));
      N.Capacitor('CVCO', 'thv', '0', 1, 'VCO-fase [rad]');
      N.Line(Format('EDIV thd 0 thv 0 %s', [FormatSpice(1 / FL.N, 10)]));
      N.Line(Format('GCP 0 cpT thr thd %s', [FormatSpice(I.ICP / (2 * Pi), 8)]));
      N.Line(Format('EF fout 0 %s 0 %s', [NOut, FormatSpice(I.KVCO, 8)]));
      N.Resistor('RDCT', 'cpT', '0', 1e12, 'DC-stier (integratorer)');
      N.Resistor('RDCR', 'thr', '0', 1e12, '');
      N.Resistor('RDCV', 'thv', '0', 1e12, '');
    end;
  end;
  N.AnalysisLine(Format('.tran %s %s 0 %s uic', [FormatSpice(TEnd / 5000), FormatSpice(TEnd),
    FormatSpice(TEnd / 5000)]));
  N.AnalysisLine('.meas tran fpeak MAX V(fout)');
  N.AnalysisLine(Format('.meas tran fend FIND V(fout) AT=%s', [FormatSpice(TEnd * 0.999)]));
  N.AnalysisLine('* AC-analyse af loopfilteret (V(vt) = Z(jω)): ngspice -b udfører kun .meas for én');
  N.AnalysisLine('* analysetype, så fjern "*" fra de tre linjer herunder og sæt "*" foran .tran-linjerne.');
  N.AnalysisLine(Format('*.ac dec 100 %s %s', [FormatSpice(FL.F[0]), FormatSpice(I.FPFD * 2)]));
  N.AnalysisLine(Format('*.meas ac zpfd FIND vm(vt) AT=%s', [FormatSpice(I.FPFD)]));
  N.AnalysisLine(Format('*.meas ac zfc FIND vm(vt) AT=%s', [FormatSpice(I.Fc)]));
  N.Probe('V(vt) V(fout)');
end;

procedure TMod12Frame.BuildBOM(var L: TBOMList);
var
  Grp: string;
begin
  if FD.OK and FD.AnalogOK then
  begin
    Grp := 'PID';
    BOMAdd(L, 'R1201', 'Modstand', FormatEng(FD.R1, 'Ω', 4), FD.R1, ESeriesNames[FDIn.RSeries],
      '0603', 'PID indgang (Z_in)', Grp);
    BOMAdd(L, 'R1202', 'Modstand', FormatEng(FD.R2, 'Ω', 4), FD.R2, ESeriesNames[FDIn.RSeries],
      '0603', 'PID feedback (Z_f)', Grp);
    if FDIn.Kind = ptPID then
    begin
      BOMAdd(L, 'R1203', 'Modstand', FormatEng(FD.Rd, 'Ω', 4), FD.Rd, ESeriesNames[FDIn.RSeries],
        '0603', 'Derivatfilter (T_f = R1203·C1201)', Grp);
      BOMAdd(L, 'C1201', 'Kondensator', FormatEng(FD.C1, 'F', 3), FD.C1,
        ESeriesNames[FDIn.CSeries], '0805', 'D-led, C0G/film', Grp);
    end;
    if FDIn.Kind <> ptP then
      BOMAdd(L, 'C1202', 'Kondensator', FormatEng(FD.C2, 'F', 3), FD.C2,
        ESeriesNames[FDIn.CSeries], '0805', 'I-led, C0G/film (lav læk)', Grp);
    BOMAdd(L, 'R1204', 'Modstand', '10 kΩ', 10e3, '0.1%', '0603', 'Inverter', Grp);
    BOMAdd(L, 'R1205', 'Modstand', '10 kΩ', 10e3, '0.1%', '0603', 'Inverter', Grp);
    BOMAdd(L, 'U1201', 'IC', 'Dobbelt op-amp', 0, '', 'SOIC-8', 'PID-trin + inverter', Grp);
  end;
  if FL.OK then
  begin
    Grp := 'PLL';
    BOMAdd(L, 'C1203', 'Kondensator', FormatEng(FL.C1, 'F', 3), FL.C1,
      ESeriesNames[FLIn.CSeries], '0402', 'Loop-filter C1 (C0G)', Grp);
    BOMAdd(L, 'C1204', 'Kondensator', FormatEng(FL.C2, 'F', 3), FL.C2,
      ESeriesNames[FLIn.CSeries], '0603', 'Loop-filter C2 (C0G/X7R, lav læk)', Grp);
    BOMAdd(L, 'R1206', 'Modstand', FormatEng(FL.R2, 'Ω', 4), FL.R2, ESeriesNames[FLIn.RSeries],
      '0402', 'Loop-filter R2', Grp);
    if FLIn.Order = 3 then
    begin
      BOMAdd(L, 'R1207', 'Modstand', FormatEng(FL.R3, 'Ω', 4), FL.R3,
        ESeriesNames[FLIn.RSeries], '0402', 'Loop-filter R3', Grp);
      BOMAdd(L, 'C1205', 'Kondensator', FormatEng(FL.C3, 'F', 3), FL.C3,
        ESeriesNames[FLIn.CSeries], '0402', 'Loop-filter C3 (C0G)', Grp);
    end;
  end;
end;

procedure TMod12Frame.BuildCHeader(H: TCHeaderWriter);
var
  c0, c1, da, db: Double;
begin
  H.Section(ModuleTitle);
  if FD.OK then
  begin
    H.DefineFloat('EE_CTRL_TS_S', 1 / FDIn.Fs, 'samplingperiode');
    H.DefineFloat('EE_CTRL_KP', FD.Kp);
    H.DefineFloat('EE_CTRL_KI', FD.Ki);
    H.DefineFloat('EE_CTRL_KD', FD.Kd);
    H.DefineFloat('EE_CTRL_TF_S', FD.Tf);
    H.DefineStr('EE_CTRL_DISCRETIZATION', DiscNames[FDIn.Disc]);
    H.RawLine('/* u[k] = B0*e[k] + B1*e[k-1] + B2*e[k-2] - A1*u[k-1] - A2*u[k-2] */');
    H.DefineFloat('EE_CTRL_B0', FD.B[0]);
    H.DefineFloat('EE_CTRL_B1', FD.B[1]);
    H.DefineFloat('EE_CTRL_B2', FD.B[2]);
    H.DefineFloat('EE_CTRL_A1', FD.A[1]);
    H.DefineFloat('EE_CTRL_A2', FD.A[2]);
    H.DefineFloat('EE_CTRL_PHASE_MARGIN_DEG', FD.PMD, 'digital sløjfe inkl. ZOH');
    H.RawLine('/* Aktuatorgrænser til anti-windup (samme enhed som u) */');
    if FDIn.Saturate then
    begin
      H.DefineFloat('EE_CTRL_U_MIN', FDIn.UMin);
      H.DefineFloat('EE_CTRL_U_MAX', FDIn.UMax);
    end
    else
    begin
      H.RawLine('/* Ingen grænser valgt i EE-Suite Pro – erstat med aktuatorens område */');
      H.DefineFloat('EE_CTRL_U_MIN', -1e30);
      H.DefineFloat('EE_CTRL_U_MAX', 1e30);
    end;
    PIDStepCoefs(FD.Ki, FD.Kd, FD.Tf, 1 / FDIn.Fs, FDIn.Disc, c0, c1, da, db);
    H.RawLine('/* Struktureret form til ee_ctrl_step(): i += I_C0*e + I_C1*e[k-1],');
    H.RawLine('   d = D_A*d + D_B*(e - e[k-1]), u = KP*e + i + d  (samme diskretisering som B/A) */');
    H.DefineFloat('EE_CTRL_I_C0', c0);
    H.DefineFloat('EE_CTRL_I_C1', c1);
    H.DefineFloat('EE_CTRL_D_A', da);
    H.DefineFloat('EE_CTRL_D_B', db);
    H.RawLine('');
    H.RawLine('/* Regulator-tilstand: nulstil med ee_ctrl_state_t s = {0}; */');
    H.RawLine('typedef struct { float i, d, e1; } ee_ctrl_state_t;');
    H.RawLine('');
    H.RawLine('/* Ét sample: e = reference - måling. Anti-windup ved betinget integration:');
    H.RawLine('   integralet fryses, når det ville skubbe u længere ud over U_MIN/U_MAX.');
    H.RawLine('   Uden mætning giver funktionen præcis samme u som differensligningen B/A. */');
    H.RawLine('static inline float ee_ctrl_step(ee_ctrl_state_t *s, float e)');
    H.RawLine('{');
    H.RawLine('    float i_new = s->i + EE_CTRL_I_C0 * e + EE_CTRL_I_C1 * s->e1;');
    H.RawLine('    float d = EE_CTRL_D_A * s->d + EE_CTRL_D_B * (e - s->e1);');
    H.RawLine('    float p = EE_CTRL_KP * e;');
    H.RawLine('    float u = p + i_new + d;');
    H.RawLine('    if ((u > EE_CTRL_U_MAX && i_new > s->i) || (u < EE_CTRL_U_MIN && i_new < s->i)) {');
    H.RawLine('        i_new = s->i;');
    H.RawLine('        u = p + i_new + d;');
    H.RawLine('    }');
    H.RawLine('    if (u > EE_CTRL_U_MAX) u = EE_CTRL_U_MAX;');
    H.RawLine('    else if (u < EE_CTRL_U_MIN) u = EE_CTRL_U_MIN;');
    H.RawLine('    s->i = i_new;');
    H.RawLine('    s->d = d;');
    H.RawLine('    s->e1 = e;');
    H.RawLine('    return u;');
    H.RawLine('}');
  end;
  if FL.OK then
  begin
    H.DefineFloat('EE_PLL_N', FL.N);
    H.DefineFloat('EE_PLL_F_PFD_HZ', FLIn.FPFD);
    H.DefineFloat('EE_PLL_ICP_A', FLIn.ICP);
    H.DefineFloat('EE_PLL_LOOP_BW_HZ', FL.FcAct);
    H.DefineFloat('EE_PLL_PHASE_MARGIN_DEG', FL.PMAct);
    if not IsInfinite(FL.TLock) then
      H.DefineFloat('EE_PLL_LOCK_TIME_S', FL.TLock, 'lineær model');
  end;
end;

{ ============================================================ tilstand }

procedure TMod12Frame.SaveState(Obj: TJSONObject);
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

procedure TMod12Frame.LoadState(Obj: TJSONObject);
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

procedure TMod12Frame.ResetToDefaults;
var
  D: TPIDInput;
  L: TPLLInput;

  function Ser(Def: TESeries): Integer;
  begin
    if FGlobalSeries = esExact then Result := Ord(Def) else Result := Ord(FGlobalSeries);
  end;

begin
  D := DefaultPID; L := DefaultPLL;
  FUpdating := True;
  try
    cbDType.ItemIndex := Ord(D.Kind); cbDForm.ItemIndex := Ord(D.Form);
    edDKp.SetValue(D.Kp); edDKi.SetValue(D.Ki); edDKd.SetValue(D.Kd); edDTi.SetValue(D.Ti);
    edDTd.SetValue(D.Td); edDN.SetValue(D.NFilt);
    cbDPlant.ItemIndex := Ord(D.Plant); edDK.SetValue(D.K); edDTau.SetValue(D.Tau);
    edDFn.SetValue(D.Fn); edDZeta.SetValue(D.Zeta); edDTheta.SetValue(D.Theta);
    edDFs.SetValue(D.Fs); cbDDisc.ItemIndex := Ord(D.Disc); edDR1.SetValue(D.R1);
    cbDRSer.ItemIndex := Ser(D.RSeries); cbDCSer.ItemIndex := Ord(D.CSeries);
    edDTsim.SetValue(D.TSim);
    chkDSat.Checked := D.Saturate; edDUMin.SetValue(D.UMin); edDUMax.SetValue(D.UMax);
    cbLOrder.ItemIndex := L.Order - 2; edLIcp.SetValue(L.ICP); edLKv.SetValue(L.KVCO);
    edLFpfd.SetValue(L.FPFD); edLFvco.SetValue(L.FVCO); edLFc.SetValue(L.Fc);
    edLPM.SetValue(L.PM); edLT31.SetValue(L.T31); edLLeak.SetValue(L.ILeak);
    edLDf.SetValue(L.DeltaF); edLTol.SetValue(L.FTol);
    cbLRSer.ItemIndex := Ser(L.RSeries); cbLCSer.ItemIndex := Ord(L.CSeries);
  finally
    FUpdating := False;
  end;
  UpdateVisibility;
  Recalculate;
end;

procedure TMod12Frame.SetGlobalWorstCase(const S: TWCSettings);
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
