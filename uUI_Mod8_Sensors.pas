{ ============================================================================
  EE-Suite Pro  -  uUI_Mod8_Sensors.pas
  Modul 8 GUI: sensorer, målebroer og signalkonditionering.

  Faneblade:
    1. Wheatstone-bro ....... kvart-/halv-/fuldbro, ulinearitet, ledninger,
                               nul-trim og shunt-kalibrering
    2. Temperatur ........... NTC (β / Steinhart-Hart), Pt100/Pt1000 (CVD) og
                               termoelementer K/J/T/E/N (NIST ITS-90)
    3. 4-20 mA ............... compliance, R_sløjfe,max, shunt og ADC-område
    4. Støj .................. Johnson-støj, 1/f-hjørne og lock-in ENBW
  ============================================================================ }
unit uUI_Mod8_Sensors;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Types, Controls, StdCtrls, ExtCtrls, ComCtrls, Graphics,
  Forms, Grids, Spin, fpjson,
  TAGraph, TASeries, TATypes, TACustomSource, TASources,
  uCore_UnitParser, uCore_ESeries, uCore_Export, uCore_WorstCase, uUI_ModuleBase,
  uEngine_Mod8_Sensors;

type
  TM8StateItem = record
    Key: string;
    Ctl: TControl;
  end;

  TMod8Frame = class(TEEModuleFrame)
  private
    FPages, FTempPages: TPageControl;
    FTimer: TTimer;
    FUpdating: Boolean;
    FState: array of TM8StateItem;
    { bro }
    edBV, edBR0, edBGF, edBEps, edBRL, edBOff, edBCal, edBMax: TEngEdit;
    cbBCfg, cbBWire: TComboBox;
    gridB: TStringGrid;
    chB, chBErr: TChart;
    sBV, sBLin, sBNow, sBErr: TLineSeries;
    FBIn: TBridgeInput;
    FB: TBridgeResult;
    { NTC }
    cbNModel: TComboBox;
    edNR0, edNT0, edNBeta, edNA, edNB, edNC, edNT1, edNR1, edNT2, edNR2, edNT3, edNR3,
      edNTMin, edNTMax, edNTE, edNRE, edNVref, edNRSer, edNDelta, edNParT0, edNParOwn,
      edNTol, edNBTol: TEngEdit;
    chkNPar: TCheckBox;
    cbNParSrc: TComboBox;
    spNBits, spNLUT: TSpinEdit;
    gridN: TStringGrid;
    chN, chNLin: TChart;
    sNR, sNRBeta, sNNow, sNLin, sNWLo, sNWHi: TLineSeries;
    srcNY, srcSY: TListChartSource;
    FNIn: TNTCInput;
    FN: TNTCResult;
    { RTD }
    cbPType, cbPWire, cbPClass: TComboBox;
    edPTE, edPRE, edPRL, edPMis, edPI, edPDelta, edPTMin, edPTMax: TEngEdit;
    gridP: TStringGrid;
    chP: TChart;
    sP2, sP3, sP4, sPTolP, sPTolN: TLineSeries;
    FPIn: TRTDInput;
    FP: TRTDResult;
    { termoelement }
    cbTType, cbTDir: TComboBox;
    edTHot, edTV, edTCJ, edTCJErr: TEngEdit;
    gridT: TStringGrid;
    chT, chTLin: TChart;
    sTE, sTNow, sTLin: TLineSeries;
    FTIn: TTCInput;
    FT: TTCResult;
    { 4-20 mA }
    edLVmin, edLVmax, edLVtx, edLIlo, edLIhi, edLIf, edLLen, edLRpm, edLRo, edLVadc,
      edLRsh: TEngEdit;
    spLBits: TSpinEdit;
    gridL: TStringGrid;
    chL: TChart;
    sLAvail, sLMin, sLNow: TLineSeries;
    FLIn: TLoopInput;
    FL: TLoopResult;
    { støj }
    edSR, edST, edSEn, edSIn, edSFc, edSFl, edSFh, edSFm, edSTau, edSSig: TEngEdit;
    spSOrd: TSpinEdit;
    gridS: TStringGrid;
    chS: TChart;
    sSDens, sSWhite, sSMod: TLineSeries;
    FSIn: TNoiseInput;
    FS: TNoiseResult;

    procedure Reg(const Key: string; C: TControl);
    function MakeLeft(Tab: TTabSheet): TPanel;
    function RightPanel(Tab: TTabSheet): TPanel;
    procedure AddSplitTop(AParent: TWinControl; Above: TControl);
    function MakeResGrid(AParent: TWinControl; AHeight: Integer): TStringGrid;
    procedure BuildBridgeTab(Tab: TTabSheet);
    procedure BuildNTCTab(Tab: TTabSheet);
    procedure BuildRTDTab(Tab: TTabSheet);
    procedure BuildTCTab(Tab: TTabSheet);
    procedure BuildLoopTab(Tab: TTabSheet);
    procedure BuildNoiseTab(Tab: TTabSheet);
    procedure UpdateVisibility;
    procedure InputChanged(Sender: TObject);
    procedure TimerFired(Sender: TObject);
    procedure ResetClick(Sender: TObject);
    procedure Recalculate;
    procedure CalcBridge;
    procedure CalcNTC;
    procedure CalcRTD;
    procedure CalcTC;
    procedure CalcLoop;
    procedure CalcNoise;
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
  clA = TColor($00C06000);
  clB = TColor($000060E0);
  clC = TColor($00009000);
  clD = TColor($00808080);
  RTDTypeItems: array[0..1] of string = ('Pt100 (R0 = 100 Ω)', 'Pt1000 (R0 = 1000 Ω)');
  TCDirItems: array[0..1] of string = ('Temperatur -> spænding', 'Målt spænding -> temperatur');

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

function F2(const V: Double; const Fmt: string = '0.00'): string;
begin
  if IsNan(V) then Exit('—');
  if IsInfinite(V) then
  begin
    if V > 0 then Exit('∞') else Exit('-∞');
  end;
  Result := FormatFloat(Fmt, V);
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

function DegC(const V: Double; const Fmt: string = '0.000'): string;
begin
  Result := F2(V, Fmt) + ' °C';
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

{ 1-2-5-mærker på en logaritmisk akse med smalt område }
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
        if (v >= A * 0.999) and (v <= B * 1.001) then Src.Add(v, v);
      end;
    end
    else
      for m := 0 to High(Coarse) do
      begin
        v := Coarse[m] * Power(10, k);
        if (v >= A * 0.999) and (v <= B * 1.001) then Src.Add(v, v);
      end;
end;

{ som SetValue, men med 10 betydende cifre (modstande med 0,1 mΩ-opløsning) }
procedure SetPrecise(E: TEngEdit; const V: Double);
begin
  E.SetValue(V);
  E.Text := FloatToStrDot(V, 10);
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

{ =========================================================== TMod8Frame == }

constructor TMod8Frame.Create(AOwner: TComponent);
var
  T: array[0..3] of TTabSheet;
  TT: array[0..2] of TTabSheet;
  i: Integer;
const
  Captions: array[0..3] of string = ('Wheatstone-bro', 'Temperatur', '4-20 mA', 'Støj && lock-in');
  TCaptions: array[0..2] of string = ('NTC', 'Pt100 / Pt1000', 'Termoelement');
begin
  inherited Create(AOwner);
  FUpdating := True;
  FPages := TPageControl.Create(Self);
  FPages.Parent := Self;
  FPages.Align := alClient;
  for i := 0 to 3 do
  begin
    T[i] := FPages.AddTabSheet;
    T[i].Caption := Captions[i];
  end;
  FTempPages := TPageControl.Create(Self);
  FTempPages.Parent := T[1];
  FTempPages.Align := alClient;
  for i := 0 to 2 do
  begin
    TT[i] := FTempPages.AddTabSheet;
    TT[i].Caption := TCaptions[i];
  end;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 300;
  FTimer.OnTimer := @TimerFired;
  BuildBridgeTab(T[0]);
  BuildNTCTab(TT[0]);
  BuildRTDTab(TT[1]);
  BuildTCTab(TT[2]);
  BuildLoopTab(T[2]);
  BuildNoiseTab(T[3]);
  MakePlain([edBGF, edBEps, edBOff, edBCal, edBMax, edNT0, edNBeta, edNT1, edNT2, edNT3,
    edNTMin, edNTMax, edNTE, edPTE, edPMis, edPTMin, edPTMax, edTHot, edTV, edTCJ, edTCJErr,
    edLLen, edST]);
  SetPrecise(edPRE, DefaultRTD.REval);
  FPages.ActivePageIndex := 0;
  FTempPages.ActivePageIndex := 0;
  FUpdating := False;
  UpdateVisibility;
  FTimer.Enabled := True;
end;

function TMod8Frame.ModuleID: string;
begin
  Result := 'mod8_sensors';
end;

function TMod8Frame.ModuleTitle: string;
begin
  Result := 'Modul 8: Sensorer & signalkonditionering';
end;

function TMod8Frame.SupportsSpice: Boolean;
begin
  Result := True;
end;

function TMod8Frame.SupportsBOM: Boolean;
begin
  Result := True;
end;

function TMod8Frame.SupportsCHeader: Boolean;
begin
  Result := True;
end;

procedure TMod8Frame.Reg(const Key: string; C: TControl);
begin
  SetLength(FState, Length(FState) + 1);
  FState[High(FState)].Key := Key;
  FState[High(FState)].Ctl := C;
end;

function TMod8Frame.MakeLeft(Tab: TTabSheet): TPanel;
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

function TMod8Frame.RightPanel(Tab: TTabSheet): TPanel;
begin
  Result := TPanel.Create(Self);
  Result.Parent := Tab;
  Result.Align := alClient;
  Result.BevelOuter := bvNone;
  Result.Caption := '';
end;

procedure TMod8Frame.AddSplitTop(AParent: TWinControl; Above: TControl);
var
  Spl: TSplitter;
begin
  Spl := TSplitter.Create(Self);
  Spl.Parent := AParent;
  Spl.Align := alTop;
  Spl.Top := Above.Top + Above.Height + 1;
  Spl.Height := Px(5);
end;

function TMod8Frame.MakeResGrid(AParent: TWinControl; AHeight: Integer): TStringGrid;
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

{ -------------------------------------------------------------------- bro }

procedure TMod8Frame.BuildBridgeTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TBridgeInput;
  Ch: TChart;
begin
  D := DefaultBridge;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Bro og strain gauge');
  cbBCfg := MakeCombo(G, 'Konfiguration', BridgeConfigNames, Ord(D.Config), @InputChanged);
  edBV := MakeEngEdit(G, 'Excitation V_exc', 'V', D.VExc, @InputChanged);
  edBR0 := MakeEngEdit(G, 'R0 (gauge/arm)', 'Ω', D.R0, @InputChanged);
  edBGF := MakeEngEdit(G, 'Gauge factor GF', '', D.GF, @InputChanged);
  edBEps := MakeEngEdit(G, 'Tøjning ε', 'µε', D.StrainUE, @InputChanged);
  edBMax := MakeEngEdit(G, 'Kurveområde ±', 'µε', D.StrainMaxUE, @InputChanged);
  MakeInfoLabel(G, 'Halv- og fuldbro antager bøjning (aktive arme med modsat fortegn), ' +
    'hvilket både fjerner ulineariteten og kompenserer temperatur.');
  Reg('b_cfg', cbBCfg); Reg('b_v', edBV); Reg('b_r0', edBR0); Reg('b_gf', edBGF);
  Reg('b_eps', edBEps); Reg('b_max', edBMax);
  G := MakeGroup(SB, 'Ledninger');
  cbBWire := MakeCombo(G, 'Tilslutning', BridgeWiringNames, Ord(D.Wiring), @InputChanged);
  edBRL := MakeEngEdit(G, 'R_ledning pr. leder', 'Ω', D.RLead, @InputChanged);
  MakeInfoLabel(G, 'Kvartbro 3-leder: én leder i gauge-armen og én i naboarmen, så ' +
    'ledningsmodstanden balanceres ud. Fuldbro med sense (6-leder) måler excitationen ved broen.');
  Reg('b_wire', cbBWire); Reg('b_rl', edBRL);
  G := MakeGroup(SB, 'Nul-trim og kalibrering');
  edBOff := MakeEngEdit(G, 'Målt nul-ubalance', 'mV/V', D.OffsetMVV, @InputChanged);
  edBCal := MakeEngEdit(G, 'Shunt-kal. tøjning', 'µε', D.CalStrainUE, @InputChanged);
  Reg('b_off', edBOff); Reg('b_cal', edBCal);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridB := MakeResGrid(Right, Px(300));
  AddSplitTop(Right, gridB);
  Ch := MakeChart(Self, Right, 'Broens udgang vs. tøjning', 'ε [µε]', 'V_out [mV]', False);
  FixLinX(Ch);
  Ch.Align := alTop;
  Ch.Top := gridB.Top + gridB.Height + Px(10);
  Ch.Height := Px(240);
  chB := Ch;
  sBLin := AddLine(chB, 'Lineær (V·GF·ε·k/4)', clD, 1, psDash);
  sBV := AddLine(chB, 'Eksakt inkl. ledninger', clA, 2);
  sBNow := AddPoints(chB, 'Aktuel ε', clA, psCircle);
  AddSplitTop(Right, chB);
  chBErr := MakeChart(Self, Right, 'Afvigelse fra lineær (ulinearitet + ledninger)', 'ε [µε]',
    'fejl [µε]', False);
  FixLinX(chBErr);
  sBErr := AddLine(chBErr, 'Fejl', clB, 2);
end;

{ -------------------------------------------------------------------- NTC }

procedure TMod8Frame.BuildNTCTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TNTCInput;
begin
  D := DefaultNTC;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'NTC-model');
  cbNModel := MakeCombo(G, 'Model', NTCModelNames, Ord(D.Model), @InputChanged);
  edNR0 := MakeEngEdit(G, 'R0 (ved T0)', 'Ω', D.R0, @InputChanged);
  edNT0 := MakeEngEdit(G, 'T0', '°C', D.T0C, @InputChanged);
  edNBeta := MakeEngEdit(G, 'β', 'K', D.Beta, @InputChanged);
  edNA := MakeEngEdit(G, 'A', '', D.A, @InputChanged);
  edNB := MakeEngEdit(G, 'B', '', D.B, @InputChanged);
  edNC := MakeEngEdit(G, 'C', '', D.C, @InputChanged);
  edNT1 := MakeEngEdit(G, 'Punkt 1: T1', '°C', D.PT1, @InputChanged);
  edNR1 := MakeEngEdit(G, 'Punkt 1: R1', 'Ω', D.PR1, @InputChanged);
  edNT2 := MakeEngEdit(G, 'Punkt 2: T2', '°C', D.PT2, @InputChanged);
  edNR2 := MakeEngEdit(G, 'Punkt 2: R2', 'Ω', D.PR2, @InputChanged);
  edNT3 := MakeEngEdit(G, 'Punkt 3: T3', '°C', D.PT3, @InputChanged);
  edNR3 := MakeEngEdit(G, 'Punkt 3: R3', 'Ω', D.PR3, @InputChanged);
  MakeInfoLabel(G, 'Steinhart-Hart: 1/T = A + B·ln R + C·(ln R)³ (T i kelvin). Tre ' +
    'kalibreringspunkter (fx 0, 25 og 85 °C fra databladets R/T-tabel) giver A, B og C.');
  Reg('n_model', cbNModel); Reg('n_r0', edNR0); Reg('n_t0', edNT0); Reg('n_beta', edNBeta);
  Reg('n_a', edNA); Reg('n_b', edNB); Reg('n_c', edNC); Reg('n_t1', edNT1); Reg('n_r1', edNR1);
  Reg('n_t2', edNT2); Reg('n_r2', edNR2); Reg('n_t3', edNT3); Reg('n_r3', edNR3);
  edNTol := MakeEngEdit(G, 'R-tolerance (ved T0)', '%', D.NTCTolPct, @InputChanged);
  edNBTol := MakeEngEdit(G, 'β-tolerance', '%', D.BetaTolPct, @InputChanged);
  edNTol.Plain := True;
  edNBTol.Plain := True;
  edNTol.SetValue(D.NTCTolPct);
  edNBTol.SetValue(D.BetaTolPct);
  MakeInfoLabel(G, 'Bruges i worst-case-målefejlen sammen med R_serie/R_par (fælles ' +
    'R-tolerance og TK over omgivelsestemperaturen, værktøjslinjen "Worst-case...").');
  Reg('n_tol', edNTol); Reg('n_btol', edNBTol);
  G := MakeGroup(SB, 'Område og evaluering');
  edNTMin := MakeEngEdit(G, 'T_min', '°C', D.TMinC, @InputChanged);
  edNTMax := MakeEngEdit(G, 'T_max', '°C', D.TMaxC, @InputChanged);
  edNTE := MakeEngEdit(G, 'Evaluer ved T', '°C', D.TEvalC, @InputChanged);
  edNRE := MakeEngEdit(G, 'Evaluer ved R', 'Ω', D.REval, @InputChanged);
  Reg('n_tmin', edNTMin); Reg('n_tmax', edNTMax); Reg('n_te', edNTE); Reg('n_re', edNRE);
  G := MakeGroup(SB, 'Spændingsdeler og ADC');
  edNVref := MakeEngEdit(G, 'V_ref (deler og ADC)', 'V', D.VRef, @InputChanged);
  edNRSer := MakeEngEdit(G, 'R807 (0 = auto)', 'Ω', D.RSeries, @InputChanged);
  edNDelta := MakeEngEdit(G, 'Dissipation δ', 'W/K', D.Delta, @InputChanged);
  spNBits := MakeSpin(G, 'ADC-opløsning [bit]', 4, 24, D.ADCBits, @InputChanged);
  spNLUT := MakeSpin(G, 'LUT-punkter', 2, 1025, D.LUTPoints, @InputChanged);
  MakeInfoLabel(G, 'Topologi: V_ref - NTC(||R_par) - V_out - R_serie - GND, så V_out stiger ' +
    'med temperaturen. Auto-R_serie = den E96-værdi, der giver mindst linearitetsfejl. ' +
    'R_par lineariserer selve modstanden (til strømexcitation); i en deler giver ' +
    'R_serie alene normalt det bedste resultat.');
  Reg('n_vref', edNVref); Reg('n_rser', edNRSer);
  Reg('n_delta', edNDelta); Reg('n_bits', spNBits); Reg('n_lut', spNLUT);
  G := MakeGroup(SB, 'Linearisering med R_par (R808)');
  chkNPar := MakeCheck(G, 'Brug R_par parallelt med NTC i deleren', D.UsePar, @InputChanged);
  cbNParSrc := MakeCombo(G, 'R_par-værdi', ['Formel, midt i området', 'Formel ved valgt T0',
    'Egen værdi'], Ord(D.ParSource), @InputChanged);
  edNParT0 := MakeEngEdit(G, 'Vendepunkt T0', '°C', D.ParT0C, @InputChanged);
  edNParOwn := MakeEngEdit(G, 'Egen R_par', 'Ω', D.ParOwn, @InputChanged);
  MakeInfoLabel(G, 'R_par = R(T0)·(β - 2·T0)/(β + 2·T0) med T0 i kelvin giver NTC || R_par en ' +
    'vendetangent i T0, så modstanden bliver næsten lineær omkring T0. Tabellen viser ' +
    'R-linearitetsfejlen med og uden R_par (strømexcitation) og deler-fejlen med det valgte.');
  Reg('n_par', chkNPar); Reg('n_parsrc', cbNParSrc); Reg('n_part0', edNParT0);
  Reg('n_parown', edNParOwn);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridN := MakeResGrid(Right, Px(300));
  AddSplitTop(Right, gridN);
  chN := MakeChart(Self, Right, 'NTC-modstand vs. temperatur', 'T [°C]', 'R', False);
  FixLinX(chN);
  chN.Align := alTop;
  chN.Top := gridN.Top + gridN.Height + Px(10);
  chN.Height := Px(230);
  MakeLogY(chN, 'Ω');
  srcNY := TListChartSource.Create(Self);
  chN.LeftAxis.Marks.Source := srcNY;
  chN.LeftAxis.Intervals.Options := [];
  sNRBeta := AddLine(chN, 'β-model (β_eff)', clD, 1, psDash);
  sNR := AddLine(chN, 'Valgt model', clA, 2);
  sNNow := AddPoints(chN, 'Evalueringspunkt', clA, psCircle);
  AddSplitTop(Right, chN);
  chNLin := MakeChart(Self, Right, 'Linearitet af V_out (fejl ift. ret linje)', 'T [°C]',
    'fejl [°C]', False);
  FixLinX(chNLin);
  sNLin := AddLine(chNLin, 'Linearitetsfejl', clB, 2);
  sNWHi := AddLine(chNLin, 'Worst-case målefejl (max)', clReal, 1, psDash);
  sNWLo := AddLine(chNLin, 'Worst-case målefejl (min)', clReal, 1, psDash, False);
end;

{ -------------------------------------------------------------------- RTD }

procedure TMod8Frame.BuildRTDTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TRTDInput;
begin
  D := DefaultRTD;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Sensor (IEC 60751)');
  cbPType := MakeCombo(G, 'Type', RTDTypeItems, 0, @InputChanged);
  cbPClass := MakeCombo(G, 'Toleranceklasse', RTDClassNames, Ord(D.Cls), @InputChanged);
  edPTE := MakeEngEdit(G, 'Temperatur T', '°C', D.TEvalC, @InputChanged);
  edPRE := MakeEngEdit(G, 'Målt modstand R', 'Ω', D.REval, @InputChanged);
  MakeInfoLabel(G, 'Callendar-Van Dusen: A = 3,9083e-3, B = -5,775e-7, C = -4,183e-12 ' +
    '(C kun under 0 °C). R -> T: lukket løsning over 0 °C, Newton under.');
  Reg('p_type', cbPType); Reg('p_cls', cbPClass); Reg('p_te', edPTE); Reg('p_re', edPRE);
  G := MakeGroup(SB, 'Tilslutning og måling');
  cbPWire := MakeCombo(G, 'Ledere', RTDWiringNames, Ord(D.Wiring), @InputChanged);
  edPRL := MakeEngEdit(G, 'R_ledning pr. leder', 'Ω', D.RLead, @InputChanged);
  edPMis := MakeEngEdit(G, '3-leder ubalance', '%', D.LeadMismatchPct, @InputChanged);
  edPI := MakeEngEdit(G, 'Målestrøm', 'A', D.IExc, @InputChanged);
  edPDelta := MakeEngEdit(G, 'Dissipation δ', 'W/K', D.Delta, @InputChanged);
  edPTMin := MakeEngEdit(G, 'Kurve T_min', '°C', D.TMinC, @InputChanged);
  edPTMax := MakeEngEdit(G, 'Kurve T_max', '°C', D.TMaxC, @InputChanged);
  Reg('p_wire', cbPWire); Reg('p_rl', edPRL); Reg('p_mis', edPMis); Reg('p_i', edPI);
  Reg('p_delta', edPDelta); Reg('p_tmin', edPTMin); Reg('p_tmax', edPTMax);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridP := MakeResGrid(Right, Px(300));
  AddSplitTop(Right, gridP);
  chP := MakeChart(Self, Right, 'Ledningsfejl og toleranceklasse vs. temperatur', 'T [°C]',
    'fejl [°C]', False);
  FixLinX(chP);
  sPTolP := AddLine(chP, 'Toleranceklasse ±', clD, 1, psDash);
  sPTolN := AddLine(chP, '', clD, 1, psDash, False);
  sP2 := AddLine(chP, '2-leder', clB, 2);
  sP3 := AddLine(chP, '3-leder', clA, 2);
  sP4 := AddLine(chP, '4-leder', clC, 2);
end;

{ ----------------------------------------------------------- termoelement }

procedure TMod8Frame.BuildTCTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TTCInput;
begin
  D := DefaultTC;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Termoelement (NIST ITS-90)');
  cbTType := MakeCombo(G, 'Type', TCTypeNames, Ord(D.TCType), @InputChanged);
  cbTDir := MakeCombo(G, 'Retning', TCDirItems, Ord(D.Direction), @InputChanged);
  edTHot := MakeEngEdit(G, 'Målested T_varm', '°C', D.THotC, @InputChanged);
  edTV := MakeEngEdit(G, 'Målt spænding', 'mV', D.VMeasMV, @InputChanged);
  Reg('t_type', cbTType); Reg('t_dir', cbTDir); Reg('t_hot', edTHot); Reg('t_v', edTV);
  G := MakeGroup(SB, 'Koldloddested (CJC)');
  edTCJ := MakeEngEdit(G, 'T_kold (terminal)', '°C', D.TCJC, @InputChanged);
  edTCJErr := MakeEngEdit(G, 'Usikkerhed på T_kold', '°C', D.CJErrC, @InputChanged);
  MakeInfoLabel(G, 'V_målt = E(T_varm) - E(T_kold). T_varm = E⁻¹(V_målt + E(T_kold)), hvor ' +
    'E⁻¹ løses numerisk på NIST-referencefunktionen (bedre end de inverse polynomier).');
  Reg('t_cj', edTCJ); Reg('t_cjerr', edTCJErr);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridT := MakeResGrid(Right, Px(280));
  AddSplitTop(Right, gridT);
  chT := MakeChart(Self, Right, 'Termospænding E(T) (reference 0 °C)', 'T [°C]', 'E [mV]', False);
  FixLinX(chT);
  chT.Align := alTop;
  chT.Top := gridT.Top + gridT.Height + Px(10);
  chT.Height := Px(240);
  sTE := AddLine(chT, 'E(T)', clA, 2);
  sTNow := AddPoints(chT, 'Aktuelt punkt', clB, psCircle);
  AddSplitTop(Right, chT);
  chTLin := MakeChart(Self, Right, 'Fejl ved lineær omregning med Seebeck-koef. ved T_kold',
    'T [°C]', 'fejl [°C]', False);
  FixLinX(chTLin);
  sTLin := AddLine(chTLin, 'Fejl', clB, 2);
end;

{ ---------------------------------------------------------------- 4-20 mA }

procedure TMod8Frame.BuildLoopTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TLoopInput;
begin
  D := DefaultLoop;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Forsyning og transmitter');
  edLVmin := MakeEngEdit(G, 'V_forsyning min', 'V', D.VSupMin, @InputChanged);
  edLVmax := MakeEngEdit(G, 'V_forsyning maks', 'V', D.VSupMax, @InputChanged);
  edLVtx := MakeEngEdit(G, 'V_tx,min (lift-off)', 'V', D.VTxMin, @InputChanged);
  edLIlo := MakeEngEdit(G, 'I_lav', 'A', D.ILow, @InputChanged);
  edLIhi := MakeEngEdit(G, 'I_høj', 'A', D.IHigh, @InputChanged);
  edLIf := MakeEngEdit(G, 'I_fejl (NE43)', 'A', D.IFault, @InputChanged);
  Reg('l_vmin', edLVmin); Reg('l_vmax', edLVmax); Reg('l_vtx', edLVtx); Reg('l_ilo', edLIlo);
  Reg('l_ihi', edLIhi); Reg('l_if', edLIf);
  G := MakeGroup(SB, 'Kabel og modtager');
  edLLen := MakeEngEdit(G, 'Kabellængde (én vej)', 'm', D.LineLen, @InputChanged);
  edLRpm := MakeEngEdit(G, 'Ledermodstand', 'Ω/m', D.ROhmPerM, @InputChanged);
  edLRo := MakeEngEdit(G, 'R_øvrig (barriere)', 'Ω', D.ROther, @InputChanged);
  edLVadc := MakeEngEdit(G, 'ADC fuld skala', 'V', D.VADCFS, @InputChanged);
  spLBits := MakeSpin(G, 'ADC-opløsning [bit]', 4, 32, D.ADCBits, @InputChanged);
  edLRsh := MakeEngEdit(G, 'Shunt R809 (0=auto)', 'Ω', D.RShuntUser, @InputChanged);
  MakeInfoLabel(G, '0,5 mm² Cu ≈ 0,0365 Ω/m, 0,75 mm² ≈ 0,0243 Ω/m, 0,25 mm² ≈ 0,073 Ω/m ' +
    '(20 °C). Auto-shunt: største E96-værdi, hvor I_fejl stadig er inden for ADC''ens område ' +
    'og compliance overholdes.');
  Reg('l_len', edLLen); Reg('l_rpm', edLRpm); Reg('l_ro', edLRo); Reg('l_vadc', edLVadc);
  Reg('l_bits', spLBits); Reg('l_rsh', edLRsh);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridL := MakeResGrid(Right, Px(330));
  AddSplitTop(Right, gridL);
  chL := MakeChart(Self, Right, 'Spænding tilbage ved transmitteren (V_s,min)', 'I [mA]', 'V', False);
  FixLinX(chL);
  sLAvail := AddLine(chL, 'Tilgængelig spænding', clA, 2);
  sLMin := AddLine(chL, 'Transmitterens minimum', clB, 1, psDash);
  sLNow := AddPoints(chL, 'I_fejl', clB, psCircle);
end;

{ ------------------------------------------------------------------ støj }

procedure TMod8Frame.BuildNoiseTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TNoiseInput;
begin
  D := DefaultNoise;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Kilde og forstærker');
  edSR := MakeEngEdit(G, 'Kildemodstand R', 'Ω', D.R, @InputChanged);
  edST := MakeEngEdit(G, 'Temperatur', '°C', D.TempC, @InputChanged);
  edSEn := MakeEngEdit(G, 'Forstærker e_n (hvid)', 'V/√Hz', D.EAmp, @InputChanged);
  edSIn := MakeEngEdit(G, 'Forstærker i_n (hvid)', 'A/√Hz', D.IAmp, @InputChanged);
  edSFc := MakeEngEdit(G, '1/f-hjørnefrekvens', 'Hz', D.FCorner, @InputChanged);
  edSSig := MakeEngEdit(G, 'Signal (RMS)', 'V', D.VSig, @InputChanged);
  Reg('s_r', edSR); Reg('s_t', edST); Reg('s_en', edSEn); Reg('s_in', edSIn);
  Reg('s_fc', edSFc); Reg('s_sig', edSSig);
  G := MakeGroup(SB, 'DC-måling');
  edSFl := MakeEngEdit(G, 'f_L (1/måletid)', 'Hz', D.FLow, @InputChanged);
  edSFh := MakeEngEdit(G, 'f_H (filter)', 'Hz', D.FHigh, @InputChanged);
  Reg('s_fl', edSFl); Reg('s_fh', edSFh);
  G := MakeGroup(SB, 'Lock-in (synkron detektion)');
  edSFm := MakeEngEdit(G, 'Modulation f_m', 'Hz', D.FMod, @InputChanged);
  edSTau := MakeEngEdit(G, 'Tidskonstant τ', 's', D.Tau, @InputChanged);
  spSOrd := MakeSpin(G, 'Filterorden n', 1, 4, D.Order, @InputChanged);
  MakeInfoLabel(G, 'Lock-in flytter målingen op til f_m, væk fra 1/f-støjen, og båndbredden ' +
    'sættes af ENBW for lavpasfiltrene: 1/(4τ), 1/(8τ), 3/(32τ), 5/(64τ) for orden 1-4.');
  Reg('s_fm', edSFm); Reg('s_tau', edSTau); Reg('s_ord', spSOrd);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridS := MakeResGrid(Right, Px(330));
  AddSplitTop(Right, gridS);
  chS := MakeChart(Self, Right, 'Støjspektraltæthed (input-refereret)', 'f', 'V/√Hz', True);
  MakeLogY(chS, 'V/√Hz');
  srcSY := TListChartSource.Create(Self);
  chS.LeftAxis.Marks.Source := srcSY;
  chS.LeftAxis.Intervals.Options := [];
  sSWhite := AddLine(chS, 'Hvidt niveau', clD, 1, psDash);
  sSDens := AddLine(chS, 'e_n,total(f)', clA, 2);
  sSMod := AddPoints(chS, 'f_m', clB, psCircle);
end;

{ ---------------------------------------------------------- styring }

procedure TMod8Frame.UpdateVisibility;
var
  M: TNTCModel;
  Dir: TTCDirection;
begin
  M := TNTCModel(Max(0, cbNModel.ItemIndex));
  edNR0.Parent.Visible := M = nmBeta;
  edNT0.Parent.Visible := M = nmBeta;
  edNBeta.Parent.Visible := M = nmBeta;
  edNA.Parent.Visible := M = nmSHCoef;
  edNB.Parent.Visible := M = nmSHCoef;
  edNC.Parent.Visible := M = nmSHCoef;
  edNT1.Parent.Visible := M = nmSH3Point;
  edNR1.Parent.Visible := M = nmSH3Point;
  edNT2.Parent.Visible := M = nmSH3Point;
  edNR2.Parent.Visible := M = nmSH3Point;
  edNT3.Parent.Visible := M = nmSH3Point;
  edNR3.Parent.Visible := M = nmSH3Point;
  edNParT0.Parent.Visible := cbNParSrc.ItemIndex = Ord(psT0);
  edNParOwn.Parent.Visible := cbNParSrc.ItemIndex = Ord(psOwn);
  edPMis.Parent.Visible := cbPWire.ItemIndex = Ord(rw3);
  Dir := TTCDirection(Max(0, cbTDir.ItemIndex));
  edTHot.Parent.Visible := Dir = tdTempToEMF;
  edTV.Parent.Visible := Dir = tdEMFToTemp;
  RestackGroups(Self);
end;

procedure TMod8Frame.InputChanged(Sender: TObject);
begin
  if FUpdating then Exit;
  if (Sender = cbNModel) or (Sender = cbPWire) or (Sender = cbTDir) or (Sender = cbNParSrc) then
    UpdateVisibility;
  if Sender = cbPType then
  begin
    { skift Pt100 <-> Pt1000: skalér den indtastede modstand og ledningsfejlen følger }
    FUpdating := True;
    try
      if cbPType.ItemIndex = 1 then SetPrecise(edPRE, CVDRes(1000, edPTE.Value))
      else SetPrecise(edPRE, CVDRes(100, edPTE.Value));
    finally
      FUpdating := False;
    end;
  end;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TMod8Frame.TimerFired(Sender: TObject);
begin
  FTimer.Enabled := False;
  Recalculate;
end;

procedure TMod8Frame.ResetClick(Sender: TObject);
begin
  ResetToDefaults;
end;

procedure TMod8Frame.Recalculate;
begin
  CalcBridge;
  CalcNTC;
  CalcRTD;
  CalcTC;
  CalcLoop;
  CalcNoise;
end;

{ ============================================================ beregning }

procedure TMod8Frame.CalcBridge;
var
  I: TBridgeInput;
  R: TBridgeResult;
  Y: TDoubleDynArray;
  k: Integer;
  WV: TWCVarArray;
  WR: TWCResult;
begin
  GridClear(gridB);
  sBV.Clear; sBLin.Clear; sBNow.Clear; sBErr.Clear;
  I := DefaultBridge;
  I.Config := TBridgeConfig(Max(0, cbBCfg.ItemIndex));
  I.Wiring := TBridgeWiring(Max(0, cbBWire.ItemIndex));
  I.VExc := edBV.Value;
  I.R0 := edBR0.Value;
  I.GF := edBGF.Value;
  I.StrainUE := edBEps.Value;
  I.StrainMaxUE := edBMax.Value;
  I.RLead := edBRL.Value;
  I.OffsetMVV := edBOff.Value;
  I.CalStrainUE := edBCal.Value;
  FBIn := I;
  R := AnalyzeBridge(I);
  FB := R;
  if not R.OK then
  begin
    GridRow(gridB, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridB, ['Armmodstande R1 / R2 / R3 / R4 (inkl. ledn.)', Format('%s / %s / %s / %s',
    [Num(R.R1, 6), Num(R.R2, 6), Num(R.R3, 6), Num(R.R4, 6)]) + ' Ω']);
  GridRow(gridB, ['Spænding over broen', Eng(R.VBridge, 'V', 6)]);
  GridRow(gridB, ['V_out (eksakt, inkl. ledninger)', Eng(R.VOut, 'V', 6) + Format('  = %s mV/V',
    [F2(1e3 * R.VOut / I.VExc, '0.00000')])]);
  GridRow(gridB, ['V_out lineær (V·GF·ε·k/4)', Eng(R.VLin, 'V', 6)]);
  GridRow(gridB, ['Følsomhed', F2(R.SensMVV, '0.000') + ' mV/V pr. 1000 µε']);
  GridRow(gridB, ['Ulinearitet (uden ledninger)', F2(R.NonLinPct, '0.0000') + ' %']);
  GridRow(gridB, ['Ledninger: følsomhedstab', F2(R.LeadGainErrPct, '0.0000') + ' %']);
  GridRow(gridB, ['Ledninger: tilsyneladende nul-tøjning', F2(R.LeadOffsetUE, '0.0') + ' µε']);
  if IsInfinite(R.TrimRp) then
    GridRow(gridB, ['Nul-trim', R.TrimArm])
  else
  begin
    GridRow(gridB, ['Nul-trim: arm', R.TrimArm]);
    GridRow(gridB, ['Nul-trim: ΔR / R_p (R805)', Eng(R.TrimDeltaR, 'Ω') + ' / ' +
      Eng(R.TrimRp, 'Ω') + '  -> E96 ' + Eng(R.TrimRpE, 'Ω')]);
    GridRow(gridB, ['Rest-ubalance med E96', F2(R.TrimResidualMVV, '0.00000') + ' mV/V']);
  end;
  GridRow(gridB, ['Shunt-kal. R_cal (R806) over R2', Eng(R.RCal, 'Ω') + '  -> E96 ' +
    Eng(R.RCalE, 'Ω')]);
  { fælles worst-case: faste kompletteringsmodstande (R-tolerance + TK) }
  WR := BridgeWorstCase(I, FGlobalWC, WV);
  if WR.OK then
  begin
    GridRow(gridB, ['Worst-case nul-ubalance (faste arme)', F2(WR.Min, '0.00000') + ' … ' +
      F2(WR.Max, '0.00000') + ' mV/V  (mest ' + WCDominantText(WV, WR) + ')']);
    if R.SensMVV > 0 then
      GridRow(gridB, ['   som tilsyneladende tøjning', F2(WR.Min / R.SensMVV * 1000, '0.0') + ' … ' +
        F2(WR.Max / R.SensMVV * 1000, '0.0') + ' µε']);
  end
  else if WR.Msg <> '' then
    GridRow(gridB, ['Worst-case nul-ubalance', WR.Msg]);
  SetLength(Y, Length(R.VCurve));
  for k := 0 to High(Y) do Y[k] := R.VCurve[k] * 1e3;
  SetSeriesData(sBV, R.Strain, Y);
  for k := 0 to High(Y) do Y[k] := R.VLinCurve[k] * 1e3;
  SetSeriesData(sBLin, R.Strain, Y);
  sBNow.AddXY(I.StrainUE, R.VOut * 1e3);
  SetSeriesData(sBErr, R.Strain, R.ErrCurve);
end;

procedure TMod8Frame.CalcNTC;
var
  I: TNTCInput;
  R: TNTCResult;
  k: Integer;
  Lo, Hi: Double;
  W: TNTCWorstCase;
begin
  GridClear(gridN);
  sNR.Clear; sNRBeta.Clear; sNNow.Clear; sNLin.Clear; sNWLo.Clear; sNWHi.Clear;
  I := DefaultNTC;
  I.Model := TNTCModel(Max(0, cbNModel.ItemIndex));
  I.R0 := edNR0.Value;
  I.T0C := edNT0.Value;
  I.Beta := edNBeta.Value;
  I.A := edNA.Value;
  I.B := edNB.Value;
  I.C := edNC.Value;
  I.PT1 := edNT1.Value; I.PR1 := edNR1.Value;
  I.PT2 := edNT2.Value; I.PR2 := edNR2.Value;
  I.PT3 := edNT3.Value; I.PR3 := edNR3.Value;
  I.TMinC := edNTMin.Value;
  I.TMaxC := edNTMax.Value;
  I.TEvalC := edNTE.Value;
  I.REval := edNRE.Value;
  I.VRef := edNVref.Value;
  I.RSeries := edNRSer.Value;
  I.UsePar := chkNPar.Checked;
  I.ParSource := TNTCParSource(EnsureRange(cbNParSrc.ItemIndex, 0, Ord(High(TNTCParSource))));
  I.ParT0C := edNParT0.Value;
  I.ParOwn := edNParOwn.Value;
  I.Delta := edNDelta.Value;
  I.ADCBits := spNBits.Value;
  I.LUTPoints := spNLUT.Value;
  I.NTCTolPct := edNTol.Value;
  I.BetaTolPct := edNBTol.Value;
  FNIn := I;
  R := AnalyzeNTC(I);
  FN := R;
  if not R.OK then
  begin
    GridRow(gridN, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridN, ['Steinhart-Hart A / B / C', Format('%s / %s / %s',
    [FloatToStrDot(R.A, 10), FloatToStrDot(R.B, 10), FloatToStrDot(R.C, 10)])]);
  GridRow(gridN, ['β_eff mellem T_min og T_max', F2(R.BetaEff, '0.0') + ' K']);
  GridRow(gridN, [Format('R ved %s °C', [F2(I.TEvalC, '0.0#')]), Eng(R.RAtT, 'Ω', 6)]);
  GridRow(gridN, [Format('T ved %s', [Eng(I.REval, 'Ω')]), DegC(R.TAtR)]);
  if I.ParSource = psOwn then
    GridRow(gridN, ['R_par (egen værdi)', Eng(R.RParE, 'Ω')])
  else if IsNan(R.RPar) then
    GridRow(gridN, ['R_par = R_T0·(β-2T0)/(β+2T0)', 'negativ (β < 2·T0) – ingen gyldig R_par'])
  else
    GridRow(gridN, ['R_par = R_T0·(β-2T0)/(β+2T0)', Eng(R.RPar, 'Ω') + '  -> E96 ' +
      Eng(R.RParE, 'Ω') + Format('  (T0 = %s K = %s °C)', [F2(R.RParTK, '0.0'),
      F2(R.RParTK - 273.15, '0.0')])]);
  if IsNan(R.RLinErrPar) then
    GridRow(gridN, ['R-linearitet (NTC alene)', DegC(R.RLinErrNone, '0.00')])
  else
    GridRow(gridN, ['R-linearitet: NTC alene / NTC || R_par', DegC(R.RLinErrNone, '0.00') + ' / ' +
      DegC(R.RLinErrPar, '0.00')]);
  if R.RParUsed > 0 then
    GridRow(gridN, ['R_par i deleren (R808)', Eng(R.RParUsed, 'Ω')]);
  GridRow(gridN, ['R_serie (R807)', Eng(R.RSer, 'Ω')]);
  GridRow(gridN, ['Største linearitetsfejl', DegC(R.LinErrMaxC, '0.00')]);
  GridRow(gridN, [Format('V_out ved %s °C', [F2(I.TEvalC, '0.0#')]), Eng(R.VOutAtT, 'V')]);
  GridRow(gridN, ['Følsomhed', F2(R.SensMVperC, '0.000') + ' mV/°C' + Format('  (%s LSB/°C)',
    [F2(R.SensMVperC * 1e-3 / I.VRef * Power(2, I.ADCBits), '0.0')])]);
  GridRow(gridN, ['Effekt i NTC / selvopvarmning', Eng(R.PNTC, 'W') + ' / ' +
    DegC(R.SelfHeatC, '0.0000')]);
  { fælles worst-case: NTC-tolerance (R, β) + R_serie/R_par (tolerance + TK) }
  W := NTCWorstCase(I, R, FGlobalWC);
  if W.OK then
  begin
    GridRow(gridN, [Format('Worst-case målefejl ved %s °C', [F2(I.TEvalC, '0.0#')]),
      DegC(W.AtEval.Min, '0.00') + ' … ' + DegC(W.AtEval.Max, '0.00') + '  (ratiometrisk ADC)']);
    GridRow(gridN, ['Største worst-case målefejl i området', '±' + DegC(W.ErrMax, '0.00') +
      Format('  ved %s °C', [F2(W.ErrMaxAt, '0.0')])]);
    GridRow(gridN, ['Største bidrag (ved T_eval)', WCContribText(W.Vars, W.AtEval)]);
  end
  else
    GridRow(gridN, ['Worst-case målefejl', W.Msg]);
  GridRow(gridN, ['LUT: første kode / kodeskridt', F2(R.LUTCodeMin, '0.00') + ' / ' +
    F2(R.LUTCodeStep, '0.000')]);
  for k := 0 to High(R.LUTTemp) do
    GridRow(gridN, [Format('  LUT[%d]  (kode %s)', [k, F2(R.LUTCodeMin + k * R.LUTCodeStep,
      '0.0')]), DegC(R.LUTTemp[k], '0.00')]);
  Lo := Infinity;
  Hi := 0;
  for k := 0 to High(R.T) do
  begin
    if (not IsNan(R.RBeta[k])) and (R.RBeta[k] > 0) then
    begin
      Lo := Min(Lo, R.RBeta[k]);
      Hi := Max(Hi, R.RBeta[k]);
    end;
    if (I.Model <> nmBeta) and (not IsNan(R.RSH[k])) and (R.RSH[k] > 0) then
    begin
      Lo := Min(Lo, R.RSH[k]);
      Hi := Max(Hi, R.RSH[k]);
    end;
  end;
  FillLogMarks(srcNY, Lo, Hi);
  if I.Model = nmBeta then SetSeriesData(sNR, R.T, R.RBeta)
  else
  begin
    SetSeriesData(sNR, R.T, R.RSH);
    SetSeriesData(sNRBeta, R.T, R.RBeta);
  end;
  if (not IsNan(R.RAtT)) and (R.RAtT > 0) and (I.TEvalC >= I.TMinC) and (I.TEvalC <= I.TMaxC) then
    sNNow.AddXY(I.TEvalC, R.RAtT);
  SetSeriesData(sNLin, R.T, R.LinErr);
  if W.OK then
  begin
    SetSeriesData(sNWHi, W.T, W.ErrHi);
    SetSeriesData(sNWLo, W.T, W.ErrLo);
  end;
end;

procedure TMod8Frame.CalcRTD;
var
  I: TRTDInput;
  R: TRTDResult;
  Y: TDoubleDynArray;
  k: Integer;
begin
  GridClear(gridP);
  sP2.Clear; sP3.Clear; sP4.Clear; sPTolP.Clear; sPTolN.Clear;
  I := DefaultRTD;
  if cbPType.ItemIndex = 1 then I.R0 := 1000 else I.R0 := 100;
  I.Cls := TRTDClass(Max(0, cbPClass.ItemIndex));
  I.Wiring := TRTDWiring(Max(0, cbPWire.ItemIndex));
  I.TEvalC := edPTE.Value;
  I.REval := edPRE.Value;
  I.RLead := edPRL.Value;
  I.LeadMismatchPct := edPMis.Value;
  I.IExc := edPI.Value;
  I.Delta := edPDelta.Value;
  I.TMinC := edPTMin.Value;
  I.TMaxC := edPTMax.Value;
  FPIn := I;
  R := AnalyzeRTD(I);
  FP := R;
  if not R.OK then
  begin
    GridRow(gridP, ['Fejl', R.Msg]);
    Exit;
  end;
  if R.Msg <> '' then GridRow(gridP, ['Advarsel', R.Msg]);
  GridRow(gridP, [Format('R(%s °C)', [F2(I.TEvalC, '0.0##')]), Num(R.RAtT, 7) + ' Ω']);
  GridRow(gridP, [Format('T(%s Ω)', [Num(I.REval, 7)]), DegC(R.TAtR, '0.0000')]);
  GridRow(gridP, ['α = (R100 - R0)/(100·R0)', FloatToStrDot(R.Alpha, 7) + ' /°C']);
  GridRow(gridP, ['Følsomhed dR/dT', F2(R.Slope, '0.00000') + ' Ω/°C']);
  GridRow(gridP, ['Ledningsfejl (' + RTDWiringNames[I.Wiring] + ')', F2(R.LeadErrOhm, '0.0000') +
    ' Ω = ' + DegC(R.LeadErrC, '0.000')]);
  GridRow(gridP, ['Selvopvarmning I²R/δ', DegC(R.SelfHeatC, '0.0000')]);
  GridRow(gridP, [RTDClassNames[I.Cls] + ' tolerance', '±' + DegC(R.TolC, '0.000') +
    Format(' = ±%s Ω', [F2(R.TolOhm, '0.0000')])]);
  GridRow(gridP, ['Måle-spænding over sensor', Eng(I.IExc * R.RAtT, 'V')]);
  SetSeriesData(sP2, R.T, R.Err2);
  SetSeriesData(sP3, R.T, R.Err3);
  SetSeriesData(sP4, R.T, R.Err4);
  SetSeriesData(sPTolP, R.T, R.TolBand);
  SetLength(Y, Length(R.TolBand));
  for k := 0 to High(Y) do Y[k] := -R.TolBand[k];
  SetSeriesData(sPTolN, R.T, Y);
end;

procedure TMod8Frame.CalcTC;
var
  I: TTCInput;
  R: TTCResult;
begin
  GridClear(gridT);
  sTE.Clear; sTNow.Clear; sTLin.Clear;
  I := DefaultTC;
  I.TCType := TTCType(Max(0, cbTType.ItemIndex));
  I.Direction := TTCDirection(Max(0, cbTDir.ItemIndex));
  I.THotC := edTHot.Value;
  I.VMeasMV := edTV.Value;
  I.TCJC := edTCJ.Value;
  I.CJErrC := edTCJErr.Value;
  FTIn := I;
  R := AnalyzeTC(I);
  FT := R;
  if not R.OK then
  begin
    GridRow(gridT, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridT, ['Referencefunktionens område', Format('%s .. %s °C', [F2(R.RangeLo, '0'),
    F2(R.RangeHi, '0')])]);
  GridRow(gridT, ['T_varm', DegC(R.THotC, '0.000')]);
  GridRow(gridT, ['E(T_varm) (ift. 0 °C)', F2(R.EHot, '0.0000') + ' mV']);
  GridRow(gridT, ['E(T_kold) - kompensation', F2(R.ECJ, '0.0000') + ' mV']);
  GridRow(gridT, ['Målt spænding V = E(T_varm) - E(T_kold)', F2(R.VMeas, '0.0000') + ' mV']);
  GridRow(gridT, ['Seebeck-koef. ved T_varm / T_kold', F2(R.SeebeckHot, '0.00') + ' / ' +
    F2(R.SeebeckCJ, '0.00') + ' µV/°C']);
  GridRow(gridT, ['Fejl i T_varm fra CJC-usikkerhed', '±' + DegC(R.THotErrFromCJ, '0.000')]);
  GridRow(gridT, ['Fejl ved lineær omregning (konst. S)', DegC(R.LinApproxErrC, '0.00')]);
  SetSeriesData(sTE, R.T, R.E);
  sTNow.AddXY(R.THotC, R.EHot);
  SetSeriesData(sTLin, R.T, R.LinErr);
end;

procedure TMod8Frame.CalcLoop;
var
  I: TLoopInput;
  R: TLoopResult;
  X: TDoubleDynArray;
  k: Integer;
  WV: TWCVarArray;
  WM, WF: TWCResult;
begin
  GridClear(gridL);
  sLAvail.Clear; sLMin.Clear; sLNow.Clear;
  I := DefaultLoop;
  I.VSupMin := edLVmin.Value;
  I.VSupMax := edLVmax.Value;
  I.VTxMin := edLVtx.Value;
  I.ILow := edLIlo.Value;
  I.IHigh := edLIhi.Value;
  I.IFault := edLIf.Value;
  I.LineLen := edLLen.Value;
  I.ROhmPerM := edLRpm.Value;
  I.ROther := edLRo.Value;
  I.VADCFS := edLVadc.Value;
  I.ADCBits := spLBits.Value;
  I.RShuntUser := edLRsh.Value;
  FLIn := I;
  R := AnalyzeLoop(I);
  FL := R;
  if not R.OK then
  begin
    GridRow(gridL, ['Fejl', R.Msg]);
    if Length(R.I) = 0 then Exit;
  end;
  GridRow(gridL, ['R_sløjfe,max = (V_s,min - V_tx)/I_fejl', Eng(R.RLoopMax, 'Ω')]);
  GridRow(gridL, ['Kabelmodstand (2 ledere)', Eng(R.RLine, 'Ω')]);
  GridRow(gridL, ['Plads til shunt', Eng(R.RShuntMax, 'Ω')]);
  GridRow(gridL, ['Ideel shunt V_ADC/I_fejl', Eng(R.RShuntIdeal, 'Ω')]);
  GridRow(gridL, ['Valgt shunt (R809)', Eng(R.RShunt, 'Ω')]);
  GridRow(gridL, ['ADC-spænding ved I_lav / I_høj / I_fejl', Format('%s / %s / %s',
    [Eng(R.VLow, 'V'), Eng(R.VHigh, 'V'), Eng(R.VFault, 'V')])]);
  if R.VFault > I.VADCFS then
    GridRow(gridL, ['ADC-område', 'OVERSTYRER ved I_fejl'])
  else
    GridRow(gridL, ['ADC-område udnyttet (I_høj)', F2(100 * R.VHigh / I.VADCFS, '0.0') + ' %']);
  if R.ComplianceMargin >= 0 then
    GridRow(gridL, ['Compliance-margin ved I_fejl', Eng(R.ComplianceMargin, 'V') + ' - OK'])
  else
    GridRow(gridL, ['Compliance-margin ved I_fejl', Eng(R.ComplianceMargin, 'V') +
      ' - TRANSMITTEREN FÅR FOR LIDT SPÆNDING']);
  { fælles worst-case: shunt (R), V_s,min (V-tolerance), kobber ved T_min..T_max }
  LoopWorstCase(I, R, FGlobalWC, WV, WM, WF);
  if WM.OK then
  begin
    if WM.Min >= 0 then
      GridRow(gridL, ['Worst-case compliance-margin', Eng(WM.Min, 'V') + ' … ' + Eng(WM.Max, 'V') + ' - OK'])
    else
      GridRow(gridL, ['Worst-case compliance-margin', Eng(WM.Min, 'V') + ' … ' + Eng(WM.Max, 'V') +
        ' - FOR LIDT i værste hjørne (mest ' + WCDominantText(WV, WM) + ')']);
  end;
  if WF.OK then
  begin
    if WF.Max > I.VADCFS then
      GridRow(gridL, ['Worst-case ADC-spænding ved I_fejl', WCMinMaxText(WF, 'V') + ' - OVERSTYRER'])
    else
      GridRow(gridL, ['Worst-case ADC-spænding ved I_fejl', WCMinMaxText(WF, 'V') + ' - OK']);
  end;
  GridRow(gridL, ['Maks. kabellængde', Eng(R.LMax, 'm')]);
  GridRow(gridL, ['Effekt i shunt (I_fejl)', Eng(R.PShuntMax, 'W') + Format('  (vælg ≥ %s)',
    [Eng(2 * R.PShuntMax, 'W')])]);
  GridRow(gridL, ['Maks. effekt i transmitter (V_s,max)', Eng(R.PTxMax, 'W')]);
  GridRow(gridL, ['Opløsning', F2(R.UALSB, '0.000') + ' µA/LSB = ' +
    F2(R.PctLSB, '0.0000') + ' % af spændet']);
  SetLength(X, Length(R.I));
  for k := 0 to High(X) do X[k] := R.I[k] * 1e3;
  SetSeriesData(sLAvail, X, R.VTxAvail);
  if Length(X) > 0 then
  begin
    sLMin.AddXY(X[0], I.VTxMin);
    sLMin.AddXY(X[High(X)], I.VTxMin);
    sLNow.AddXY(I.IFault * 1e3, I.VSupMin - I.IFault * (R.RLine + I.ROther + R.RShunt));
  end;
end;

procedure TMod8Frame.CalcNoise;
var
  I: TNoiseInput;
  R: TNoiseResult;
begin
  GridClear(gridS);
  sSDens.Clear; sSWhite.Clear; sSMod.Clear;
  I := DefaultNoise;
  I.R := edSR.Value;
  I.TempC := edST.Value;
  I.EAmp := edSEn.Value;
  I.IAmp := edSIn.Value;
  I.FCorner := edSFc.Value;
  I.FLow := edSFl.Value;
  I.FHigh := edSFh.Value;
  I.FMod := edSFm.Value;
  I.Tau := edSTau.Value;
  I.Order := spSOrd.Value;
  I.VSig := edSSig.Value;
  FSIn := I;
  R := AnalyzeNoise(I);
  FS := R;
  if not R.OK then
  begin
    GridRow(gridS, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridS, ['Johnson-støj √(4kTR)', Eng(R.EJohnson, 'V/√Hz')]);
  GridRow(gridS, ['Hvid støj i alt (R + e_n + i_n·R)', Eng(R.EWhite, 'V/√Hz')]);
  GridRow(gridS, ['Johnson-støj i f_L..f_H √(4kTRB)', Eng(R.VnJohnsonDC, 'V') + ' RMS']);
  GridRow(gridS, ['DC-måling: støj i alt', Eng(R.VnDC, 'V') + ' RMS' + Format('  (1/f-del %s)',
    [Eng(R.Vn1fPart, 'V')])]);
  GridRow(gridS, ['DC-måling: SNR', DB(R.SNRDC)]);
  GridRow(gridS, ['Lock-in ENBW', Eng(R.ENBW, 'Hz')]);
  GridRow(gridS, ['Lock-in: støj', Eng(R.VnLockIn, 'V') + ' RMS']);
  GridRow(gridS, ['Lock-in: SNR', DB(R.SNRLockIn)]);
  GridRow(gridS, ['SNR-forbedring med lock-in', DB(R.Improvement)]);
  GridRow(gridS, ['Indsvingning (99 %)', Eng(R.Settle, 's')]);
  FillLogMarks(srcSY, 0.9 * R.EWhite, Max(R.Dens[0], 1.2 * R.EWhite));
  SetSeriesData(sSDens, R.F, R.Dens);
  sSWhite.AddXY(R.F[0], R.EWhite);
  sSWhite.AddXY(R.F[High(R.F)], R.EWhite);
  sSMod.AddXY(I.FMod, R.EWhite * Sqrt(1 + I.FCorner / I.FMod));
end;

{ ============================================================ eksport }

procedure TMod8Frame.BuildSpice(N: TSpiceNetlist);
var
  RA, RB, RC, RD, RS, RPar, T0K, TStep: Double;
  Expr: string;
begin
  N.Comment(ModuleTitle);
  if FB.OK then
  begin
    N.Comment(Format('Wheatstone-bro: %s, %s, ε = %s µε (armværdier inkl. ledninger).',
      [BridgeConfigNames[FBIn.Config], BridgeWiringNames[FBIn.Wiring],
      FloatToStrDot(FBIn.StrainUE, 6)]));
    N.Comment(Format('Forventet V(bp,bn) = %s V (.op)', [FloatToStrDot(FB.VOut, 8)]));
    N.Line('VEXC ex 0 DC ' + FloatToStrDot(FBIn.VExc, 9));
    if (FBIn.Config = bcFull) and (FBIn.Wiring <> bwSense) and (FBIn.RLead > 0) then
    begin
      N.Resistor('RLEADP', 'ex', 'bt', FBIn.RLead, 'ledning til broens top');
      N.Resistor('RLEADN', 'bb', '0', FBIn.RLead, 'ledning fra broens bund');
    end
    else
    begin
      N.Line('VTOP ex bt DC 0');
      N.Line('VBOT bb 0 DC 0');
    end;
    N.Resistor('R801', 'bt', 'bp', FB.R1, 'R1 (øverst venstre)');
    N.Resistor('R802', 'bp', 'bb', FB.R2, 'R2 (nederst venstre, aktiv gauge)');
    N.Resistor('R803', 'bt', 'bn', FB.R3, 'R3 (øverst højre)');
    N.Resistor('R804', 'bn', 'bb', FB.R4, 'R4 (nederst højre)');
    N.AnalysisLine('.op');
    N.AnalysisLine('* .op: V(bp)-V(bn)');
  end;
  if FN.OK then
  begin
    RS := FN.RSer;
    if FNIn.UsePar and (not IsNan(FN.RParE)) and (FN.RParE > 0) then RPar := FN.RParE else RPar := 0;
    N.Blank;
    N.Comment('NTC-spændingsdeler: V(t) = temperatur i °C (DC-sweep).');
    N.Comment('NTC modelleret som adfærdsmæssig strømkilde I = V/R_NTC(T).');
    N.Line('VNREF nref 0 DC ' + FloatToStrDot(FNIn.VRef, 9));
    N.Line('VTEMP t 0 DC ' + FloatToStrDot(FNIn.TEvalC, 6));
    if FNIn.Model = nmBeta then
    begin
      T0K := FNIn.T0C + 273.15;
      Expr := Format('%s*exp(%s*(1/(V(t)+273.15)-1/%s))', [FormatSpice(FNIn.R0),
        FloatToStrDot(FNIn.Beta, 9), FloatToStrDot(T0K, 9)]);
    end
    else
    begin
      { Steinhart-Hart invers: x = (A-1/T)/C, y = sqrt((B/(3C))^3 + x^2/4) }
      RA := FN.A; RB := FN.B; RC := FN.C;
      if RC = 0 then
        Expr := Format('exp((1/(V(t)+273.15)-%s)/%s)', [FloatToStrDot(RA, 12),
          FloatToStrDot(RB, 12)])
      else
      begin
        RD := Power(RB / (3 * RC), 3);
        Expr := Format('exp(pow(sqrt(%s+pow((%s-1/(V(t)+273.15))/%s,2)/4)-(%s-1/(V(t)+273.15))/(2*%s),1/3)' +
          '-pow(sqrt(%s+pow((%s-1/(V(t)+273.15))/%s,2)/4)+(%s-1/(V(t)+273.15))/(2*%s),1/3))',
          [FloatToStrDot(RD, 12), FloatToStrDot(RA, 12), FloatToStrDot(RC, 12),
          FloatToStrDot(RA, 12), FloatToStrDot(RC, 12),
          FloatToStrDot(RD, 12), FloatToStrDot(RA, 12), FloatToStrDot(RC, 12),
          FloatToStrDot(RA, 12), FloatToStrDot(RC, 12)]);
      end;
    end;
    N.Comment('RT801 (NTC)');
    N.Line('BRT801 nref nout I=V(nref,nout)/(' + Expr + ')');
    if RPar > 0 then N.Resistor('R808', 'nref', 'nout', RPar, 'linearisering R_par');
    N.Resistor('R807', 'nout', '0', RS, 'R_serie');
    TStep := Max((FNIn.TMaxC - FNIn.TMinC) / 200, 1e-3);
    N.AnalysisLine(Format('.dc VTEMP %s %s %s', [FloatToStrDot(FNIn.TMinC, 6),
      FloatToStrDot(FNIn.TMaxC, 6), FloatToStrDot(TStep, 6)]));
    N.AnalysisLine(Format('* .dc: V(nout) vs. T; forventet %s V ved %s °C',
      [FloatToStrDot(FN.VOutAtT, 6), FloatToStrDot(FNIn.TEvalC, 4)]));
  end;
end;

procedure TMod8Frame.BuildBOM(var L: TBOMList);
var
  Grp: string;
begin
  if FB.OK then
  begin
    Grp := 'Wheatstone-bro';
    case FBIn.Config of
      bcQuarter:
        begin
          BOMAdd(L, 'R801', 'Modstand', FormatEng(FBIn.R0, 'Ω', 4), FBIn.R0, '0,1 %', '0805',
            'Brokomplettering, ±5 ppm/°C', Grp);
          BOMAdd(L, 'R803', 'Modstand', FormatEng(FBIn.R0, 'Ω', 4), FBIn.R0, '0,1 %', '0805',
            'Brokomplettering, ±5 ppm/°C', Grp);
          BOMAdd(L, 'R804', 'Modstand', FormatEng(FBIn.R0, 'Ω', 4), FBIn.R0, '0,1 %', '0805',
            'Brokomplettering, ±5 ppm/°C', Grp);
        end;
      bcHalf:
        begin
          BOMAdd(L, 'R803', 'Modstand', FormatEng(FBIn.R0, 'Ω', 4), FBIn.R0, '0,1 %', '0805',
            'Brokomplettering, ±5 ppm/°C', Grp);
          BOMAdd(L, 'R804', 'Modstand', FormatEng(FBIn.R0, 'Ω', 4), FBIn.R0, '0,1 %', '0805',
            'Brokomplettering, ±5 ppm/°C', Grp);
        end;
    end;
    if (not IsNan(FB.TrimRpE)) and (not IsInfinite(FB.TrimRpE)) then
      BOMAdd(L, 'R805', 'Modstand', FormatEng(FB.TrimRpE, 'Ω', 4), FB.TrimRpE, 'E96', '0805',
        'Nul-trim parallelt med ' + Copy(FB.TrimArm, 1, 2), Grp);
    if (not IsNan(FB.RCalE)) and (FB.RCalE > 0) then
      BOMAdd(L, 'R806', 'Modstand', FormatEng(FB.RCalE, 'Ω', 4), FB.RCalE, 'E96', '0805',
        Format('Shunt-kalibrering (%s µε) over R2', [FloatToStrDot(FBIn.CalStrainUE, 5)]), Grp);
  end;
  if FN.OK then
  begin
    Grp := 'NTC-indgang';
    if FNIn.Model = nmBeta then
      BOMAdd(L, 'RT801', 'NTC', FormatEng(FNIn.R0, 'Ω', 4), FNIn.R0, '1 %', '0603',
        Format('NTC, β = %s K', [FloatToStrDot(FNIn.Beta, 5)]), Grp)
    else
      BOMAdd(L, 'RT801', 'NTC', FormatEng(SHRes(FN.A, FN.B, FN.C, 25), 'Ω', 4),
        SHRes(FN.A, FN.B, FN.C, 25), '1 %', '0603', 'NTC, Steinhart-Hart (se header)', Grp);
    BOMAdd(L, 'R807', 'Modstand', FormatEng(FN.RSer, 'Ω', 4), FN.RSer, 'E96', '0603',
      'NTC-deler R_serie, 0,1 % / 25 ppm anbefales', Grp);
    if FNIn.UsePar and (not IsNan(FN.RParE)) and (FN.RParE > 0) then
      BOMAdd(L, 'R808', 'Modstand', FormatEng(FN.RParE, 'Ω', 4), FN.RParE, 'E96', '0603',
        'NTC-linearisering R_par', Grp);
  end;
  if FL.OK and (FL.RShunt > 0) then
    BOMAdd(L, 'R809', 'Modstand', FormatEng(FL.RShunt, 'Ω', 4), FL.RShunt, 'E96', '1206',
      Format('4-20 mA shunt, 0,1 %%, >= %s', [FormatEng(2 * FL.PShuntMax, 'W', 3)]), '4-20 mA');
end;

procedure TMod8Frame.BuildCHeader(H: TCHeaderWriter);
begin
  H.Section(ModuleTitle);
  if FB.OK then
  begin
    H.DefineFloat('EE_SENS_BRIDGE_VEXC_V', FBIn.VExc);
    H.DefineFloat('EE_SENS_BRIDGE_GF', FBIn.GF);
    H.DefineInt('EE_SENS_BRIDGE_ACTIVE_ARMS', Ord(FBIn.Config = bcQuarter) +
      2 * Ord(FBIn.Config = bcHalf) + 4 * Ord(FBIn.Config = bcFull));
    H.DefineFloat('EE_SENS_BRIDGE_MVV_PER_1000UE', FB.SensMVV);
    H.DefineFloat('EE_SENS_BRIDGE_LEAD_GAIN_ERR_PCT', FB.LeadGainErrPct);
  end;
  if FN.OK then
  begin
    H.DefineFloat('EE_SENS_NTC_SH_A', FN.A, 'Steinhart-Hart: 1/T = A + B ln R + C (ln R)^3');
    H.DefineFloat('EE_SENS_NTC_SH_B', FN.B);
    H.DefineFloat('EE_SENS_NTC_SH_C', FN.C);
    H.DefineFloat('EE_SENS_NTC_BETA_EFF_K', FN.BetaEff);
    H.DefineFloat('EE_SENS_NTC_RSERIES_OHM', FN.RSer, 'R807, NTC fra V_ref, R807 til GND');
    if FNIn.UsePar and (not IsNan(FN.RParE)) and (FN.RParE > 0) then
      H.DefineFloat('EE_SENS_NTC_RPAR_OHM', FN.RParE, 'R808 parallelt med NTC');
    H.DefineFloat('EE_SENS_NTC_VREF_V', FNIn.VRef);
    H.DefineInt('EE_SENS_NTC_ADC_BITS', FNIn.ADCBits);
    H.DefineInt('EE_SENS_NTC_LUT_SIZE', Length(FN.LUTTemp));
    H.DefineFloat('EE_SENS_NTC_LUT_CODE_MIN', FN.LUTCodeMin, 'ADC-kode for LUT[0]');
    H.DefineFloat('EE_SENS_NTC_LUT_CODE_STEP', FN.LUTCodeStep, 'lineær interpolation imellem');
    H.FloatArray('ee_sens_ntc_lut_degc', FN.LUTTemp,
      'Temperatur [°C] for lige store ADC-kodetrin: T = LUT[i] ved kode = MIN + i*STEP');
  end;
  if FP.OK then
  begin
    H.DefineFloat('EE_SENS_RTD_R0_OHM', FPIn.R0);
    H.DefineFloat('EE_SENS_RTD_CVD_A', CVD_A);
    H.DefineFloat('EE_SENS_RTD_CVD_B', CVD_B);
    H.DefineFloat('EE_SENS_RTD_CVD_C', CVD_C);
    H.DefineFloat('EE_SENS_RTD_IEXC_A', FPIn.IExc);
  end;
  if FT.OK then
  begin
    H.DefineStr('EE_SENS_TC_TYPE', Copy(TCTypeNames[FTIn.TCType], 6, 1));
    H.DefineFloat('EE_SENS_TC_SEEBECK_CJ_UV_PER_C', FT.SeebeckCJ, 'ved T_kold');
  end;
  if FL.OK then
  begin
    H.DefineFloat('EE_SENS_LOOP_RSHUNT_OHM', FL.RShunt);
    H.DefineFloat('EE_SENS_LOOP_I_LOW_A', FLIn.ILow);
    H.DefineFloat('EE_SENS_LOOP_I_HIGH_A', FLIn.IHigh);
    H.DefineFloat('EE_SENS_LOOP_V_LOW_V', FL.VLow);
    H.DefineFloat('EE_SENS_LOOP_V_HIGH_V', FL.VHigh);
    H.DefineFloat('EE_SENS_LOOP_I_UNDER_A', 3.6e-3, 'NAMUR NE43: fejl under 3,6 mA');
    H.DefineFloat('EE_SENS_LOOP_I_OVER_A', 21e-3, 'NAMUR NE43: fejl over 21 mA');
  end;
  if FS.OK then
  begin
    H.DefineFloat('EE_SENS_LOCKIN_FMOD_HZ', FSIn.FMod);
    H.DefineFloat('EE_SENS_LOCKIN_TAU_S', FSIn.Tau);
    H.DefineInt('EE_SENS_LOCKIN_ORDER', FSIn.Order);
    H.DefineFloat('EE_SENS_LOCKIN_ENBW_HZ', FS.ENBW);
  end;
end;

{ ============================================================ tilstand }

procedure TMod8Frame.SaveState(Obj: TJSONObject);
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

procedure TMod8Frame.LoadState(Obj: TJSONObject);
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

procedure TMod8Frame.ResetToDefaults;
var
  B: TBridgeInput;
  N: TNTCInput;
  P: TRTDInput;
  T: TTCInput;
  L: TLoopInput;
  S: TNoiseInput;
begin
  B := DefaultBridge;
  N := DefaultNTC;
  P := DefaultRTD;
  T := DefaultTC;
  L := DefaultLoop;
  S := DefaultNoise;
  FUpdating := True;
  try
    cbBCfg.ItemIndex := Ord(B.Config); edBV.SetValue(B.VExc); edBR0.SetValue(B.R0);
    edBGF.SetValue(B.GF); edBEps.SetValue(B.StrainUE); edBMax.SetValue(B.StrainMaxUE);
    cbBWire.ItemIndex := Ord(B.Wiring); edBRL.SetValue(B.RLead); edBOff.SetValue(B.OffsetMVV);
    edBCal.SetValue(B.CalStrainUE);
    cbNModel.ItemIndex := Ord(N.Model); edNR0.SetValue(N.R0); edNT0.SetValue(N.T0C);
    edNBeta.SetValue(N.Beta); edNA.SetValue(N.A); edNB.SetValue(N.B); edNC.SetValue(N.C);
    edNT1.SetValue(N.PT1); edNR1.SetValue(N.PR1); edNT2.SetValue(N.PT2); edNR2.SetValue(N.PR2);
    edNT3.SetValue(N.PT3); edNR3.SetValue(N.PR3); edNTMin.SetValue(N.TMinC);
    edNTMax.SetValue(N.TMaxC); edNTE.SetValue(N.TEvalC); edNRE.SetValue(N.REval);
    edNVref.SetValue(N.VRef); edNRSer.SetValue(N.RSeries); chkNPar.Checked := N.UsePar;
    cbNParSrc.ItemIndex := Ord(N.ParSource); edNParT0.SetValue(N.ParT0C);
    edNParOwn.SetValue(N.ParOwn);
    edNDelta.SetValue(N.Delta); spNBits.Value := N.ADCBits; spNLUT.Value := N.LUTPoints;
    edNTol.SetValue(N.NTCTolPct); edNBTol.SetValue(N.BetaTolPct);
    cbPType.ItemIndex := 0; cbPClass.ItemIndex := Ord(P.Cls); edPTE.SetValue(P.TEvalC);
    SetPrecise(edPRE, P.REval); cbPWire.ItemIndex := Ord(P.Wiring); edPRL.SetValue(P.RLead);
    edPMis.SetValue(P.LeadMismatchPct); edPI.SetValue(P.IExc); edPDelta.SetValue(P.Delta);
    edPTMin.SetValue(P.TMinC); edPTMax.SetValue(P.TMaxC);
    cbTType.ItemIndex := Ord(T.TCType); cbTDir.ItemIndex := Ord(T.Direction);
    edTHot.SetValue(T.THotC); edTV.SetValue(T.VMeasMV); edTCJ.SetValue(T.TCJC);
    edTCJErr.SetValue(T.CJErrC);
    edLVmin.SetValue(L.VSupMin); edLVmax.SetValue(L.VSupMax); edLVtx.SetValue(L.VTxMin);
    edLIlo.SetValue(L.ILow); edLIhi.SetValue(L.IHigh); edLIf.SetValue(L.IFault);
    edLLen.SetValue(L.LineLen); edLRpm.SetValue(L.ROhmPerM); edLRo.SetValue(L.ROther);
    edLVadc.SetValue(L.VADCFS); spLBits.Value := L.ADCBits; edLRsh.SetValue(L.RShuntUser);
    edSR.SetValue(S.R); edST.SetValue(S.TempC); edSEn.SetValue(S.EAmp); edSIn.SetValue(S.IAmp);
    edSFc.SetValue(S.FCorner); edSFl.SetValue(S.FLow); edSFh.SetValue(S.FHigh);
    edSFm.SetValue(S.FMod); edSTau.SetValue(S.Tau); spSOrd.Value := S.Order;
    edSSig.SetValue(S.VSig);
  finally
    FUpdating := False;
  end;
  UpdateVisibility;
  Recalculate;
end;

procedure TMod8Frame.SetGlobalWorstCase(const S: TWCSettings);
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
