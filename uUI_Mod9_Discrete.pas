{ ============================================================================
  EE-Suite Pro  -  uUI_Mod9_Discrete.pas
  Modul 9 GUI: diskrete halvledere, magnetik og tidskredsløb.

  Faneblade:
    1. MOSFET & BJT ........ gate-ladning, koblingstider, tab, T_J, runaway;
                              BJT-mætning med forced β
    2. Spoler & magnetik ... vindingstal, luftgab, B_pk, tråd, skin, Litz
    3. Pierce & 555 ........ lastkondensatorer, negativ modstand, drive level;
                              astabil/monostabil 555 med E-serie
    4. Zener & LDO ......... formodstand, I_Z og P_Z worst case; LDO-tab og T_J
  SPICE-eksporten følger den aktive fane (MOSFET-trin, spole, Pierce/555,
  zener-regulator).
  ============================================================================ }
unit uUI_Mod9_Discrete;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Types, Controls, StdCtrls, ExtCtrls, ComCtrls, Graphics,
  Forms, Grids, Spin, fpjson,
  TAGraph, TASeries, TATypes,
  uCore_UnitParser, uCore_ESeries, uCore_Export, uCore_WorstCase, uUI_ModuleBase, uCore_CompDB, uUI_CompDB,
  uEngine_Mod9_Discrete;

type
  TM9StateItem = record
    Key: string;
    Ctl: TControl;
  end;

  TMod9Frame = class(TEEModuleFrame)
  private
    FPages, FSemiPages, FOscPages, FRegPages: TPageControl;
    FTimer: TTimer;
    FUpdating: Boolean;
    FState: array of TM9StateItem;
    { MOSFET }
    edMVds, edMId, edMD, edMFsw, edMVdrv, edMRdrv, edMRgx, edMTsw, edMVth, edMVgp, edMQg,
      edMVgsQ, edMQgs, edMQgd, edMRgi, edMCoss, edMRds, edMAlpha, edMRth, edMTa,
      edMTjMax: TEngEdit;
    gridM: TStringGrid;
    chM, chMT: TChart;
    sMVgs, sMVds, sMId, sMTj, sMTjMax, sMNow: TLineSeries;
    FMIn: TMOSInput;
    FM: TMOSResult;
    { SOA og inrush }
    cbSCtrl, cbSLoad: TComboBox;
    edSVin, edSC, edSTr, edSIlim, edSRds, edSRp, edSIg, edSRl, edSIl, edSPl, edSUvlo,
      edSVds, edSI0, edSI1, edSI2, edSI3, edSI4, edSTjMax, edSTc, edSTimer: TEngEdit;
    gridS: TStringGrid;
    chS, chSP, chST, chSZ: TChart;
    sSV, sSI, sSP, sSTj, sSTjMax, sSZ, sSZPts: TLineSeries;
    FSIn: TSOAInput;
    FS: TSOAResult;
    { BJT }
    edBVmin, edBVmax, edBIc, edBBmin, edBBf, edBVbe, edBVce, edBRbe: TEngEdit;
    cbBSer: TComboBox;
    gridB: TStringGrid;
    chB: TChart;
    sBBeta, sBBmin, sBBf: TLineSeries;
    FBIn: TBJTInput;
    FB: TBJTResult;
    { magnetik }
    edLL, edLIpk, edLIrms, edLF, edLAe, edLle, edLMu, edLAL, edLBsat, edLBfrac, edLG, edLAw,
      edLMLT, edLJ, edLT: TEngEdit;
    cbLMethod: TComboBox;
    gridL: TStringGrid;
    chL, chLR: TChart;
    sLB, sLBsat, sLBmax, sLNow, sLRs, sLRl, sLFNow: TLineSeries;
    FLIn: TMagInput;
    FL: TMagResult;
    { Pierce }
    edPF, edPCL, edPCs, edPC0, edPCm, edPESR, edPGm, edPRatio, edPVpp, edPDL: TEngEdit;
    FMosBinder: TCompBinder;
    cbPSer: TComboBox;
    gridP: TStringGrid;
    chP: TChart;
    sPR, sPReq, sPNow: TLineSeries;
    FPIn: TPierceInput;
    FP: TPierceResult;
    { 555 }
    cbTMode, cbTKind, cbTSer: TComboBox;
    edTVcc, edTF, edTD, edTT, edTC, edTVf: TEngEdit;
    chkTDiode: TCheckBox;
    gridT: TStringGrid;
    chT: TChart;
    sTVc, sTVo, sTHi, sTLo: TLineSeries;
    FTIn: T555Input;
    FT: T555Result;
    { Zener }
    edZTC,
    edZVmin, edZVmax, edZVz, edZTol, edZIzt, edZRz, edZIzMin, edZILmin, edZILmax,
      edZPmax: TEngEdit;
    cbZSer: TComboBox;
    gridZ: TStringGrid;
    chZ: TChart;
    sZLmin, sZLmax, sZImin, sZImax: TLineSeries;
    FZIn: TZenerInput;
    FZ: TZenerResult;
    { LDO }
    edDVmin, edDVmax, edDVout, edDIout, edDIq, edDVdo, edDRth, edDTa, edDTjMax: TEngEdit;
    chkDPre: TCheckBox;
    cbDSer: TComboBox;
    gridD: TStringGrid;
    chD: TChart;
    sDTj, sDTjR, sDTjMax, sDNow: TLineSeries;
    FDIn: TLDOInput;
    FD: TLDOResult;

    procedure Reg(const Key: string; C: TControl);
    function MakeLeft(Tab: TTabSheet): TPanel;
    function RightPanel(Tab: TTabSheet): TPanel;
    procedure AddSplitTop(AParent: TWinControl; Above: TControl);
    function MakeResGrid(AParent: TWinControl; AHeight: Integer): TStringGrid;
    function TopChart(AParent: TWinControl; Above: TControl; const ATitle, XT, YT: string;
      LogX: Boolean; AHeight: Integer): TChart;
    procedure BuildMOSTab(Tab: TTabSheet);
    procedure BuildBJTTab(Tab: TTabSheet);
    procedure BuildSOATab(Tab: TTabSheet);
    procedure CalcSOA;
    procedure BuildMagTab(Tab: TTabSheet);
    procedure BuildPierceTab(Tab: TTabSheet);
    procedure Build555Tab(Tab: TTabSheet);
    procedure BuildZenerTab(Tab: TTabSheet);
    procedure BuildLDOTab(Tab: TTabSheet);
    procedure UpdateVisibility;
    procedure InputChanged(Sender: TObject);
    procedure SendMosClick(Sender: TObject);
    procedure TimerFired(Sender: TObject);
    procedure ResetClick(Sender: TObject);
    procedure Recalculate;
    procedure CalcMOS;
    procedure CalcBJT;
    procedure CalcMag;
    procedure CalcPierce;
    procedure Calc555;
    procedure CalcZener;
    procedure CalcLDO;
    procedure SpiceMOS(N: TSpiceNetlist);
    procedure SpiceMag(N: TSpiceNetlist);
    procedure SpicePierce(N: TSpiceNetlist);
    procedure Spice555(N: TSpiceNetlist);
    procedure SpiceZener(N: TSpiceNetlist);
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
  { zenerens temperaturkoefficient (standard: 5,1 V-klassen, BZX55/BZX84 ca. ±2 mV/K) }
  ZenerTCDefault = 2.0;

const
  clA = TColor($00C06000);
  clB = TColor($000060E0);
  clC = TColor($00009000);
  clD = TColor($00808080);
  clE = TColor($00A000A0);
  MethodItems: array[0..1] of string = ('Kernegeometri (A_e, l_e, μ_r)', 'A_L-værdi (købt kerne)');
  ModeItems: array[0..1] of string = ('Astabil', 'Monostabil');
  KindItems: array[0..1] of string = ('NE555 (bipolar)', 'CMOS (TLC555/ICM7555)');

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

{ tidsakse: vælg enhed efter forløbets længde }
procedure TimeScale(TEnd: Double; out Fac: Double; out U: string);
begin
  if TEnd < 2e-6 then begin Fac := 1e9; U := 'ns'; end
  else if TEnd < 2e-3 then begin Fac := 1e6; U := 'µs'; end
  else if TEnd < 2 then begin Fac := 1e3; U := 'ms'; end
  else begin Fac := 1; U := 's'; end;
end;

procedure SetScaled(S: TLineSeries; const X, Y: array of Double; XFac: Double);
var
  i, N: Integer;
begin
  S.BeginUpdate;
  try
    S.Clear;
    N := Min(Length(X), Length(Y));
    for i := 0 to N - 1 do
      if not (IsNan(Y[i]) or IsInfinite(Y[i])) then S.AddXY(X[i] * XFac, Y[i]);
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

{ =========================================================== TMod9Frame == }

constructor TMod9Frame.Create(AOwner: TComponent);
var
  T: array[0..3] of TTabSheet;
  S: array[0..1] of TTabSheet;
  i: Integer;
const
  Captions: array[0..3] of string = ('MOSFET && BJT', 'Spoler && magnetik', 'Pierce && 555',
    'Zener && LDO');

  function Inner(Parent: TTabSheet; const C0, C1: string; out P: TPageControl): Boolean;
  begin
    P := TPageControl.Create(Self);
    P.Parent := Parent;
    P.Align := alClient;
    S[0] := P.AddTabSheet;
    S[0].Caption := C0;
    S[1] := P.AddTabSheet;
    S[1].Caption := C1;
    Result := True;
  end;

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
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 300;
  FTimer.OnTimer := @TimerFired;
  Inner(T[0], 'MOSFET', 'BJT', FSemiPages);
  BuildMOSTab(S[0]);
  BuildBJTTab(S[1]);
  S[0] := FSemiPages.AddTabSheet;
  S[0].Caption := 'SOA && inrush';
  BuildSOATab(S[0]);
  BuildMagTab(T[1]);
  Inner(T[2], 'Pierce-oscillator', '555-timer', FOscPages);
  BuildPierceTab(S[0]);
  Build555Tab(S[1]);
  Inner(T[3], 'Zener-shunt', 'LDO', FRegPages);
  BuildZenerTab(S[0]);
  BuildLDOTab(S[1]);
  MakePlain([edMD, edMAlpha, edMTa, edMTjMax, edBBmin, edBBf, edLMu, edLBfrac, edLAe, edLle,
    edLG, edLAw, edLMLT, edLJ, edLT, edPRatio, edTD, edZTol, edZTC, edDTa, edDTjMax]);
  FPages.ActivePageIndex := 0;
  FSemiPages.ActivePageIndex := 0;
  FOscPages.ActivePageIndex := 0;
  FRegPages.ActivePageIndex := 0;
  FUpdating := False;
  UpdateVisibility;
  FTimer.Enabled := True;
end;

function TMod9Frame.ModuleID: string;
begin
  Result := 'mod9_discrete';
end;

function TMod9Frame.ModuleTitle: string;
begin
  Result := 'Modul 9: Diskrete halvledere, magnetik og tidskredsløb';
end;

function TMod9Frame.SupportsSpice: Boolean;
begin
  Result := True;
end;

function TMod9Frame.SupportsBOM: Boolean;
begin
  Result := True;
end;

function TMod9Frame.SupportsCHeader: Boolean;
begin
  Result := True;
end;

procedure TMod9Frame.Reg(const Key: string; C: TControl);
begin
  SetLength(FState, Length(FState) + 1);
  FState[High(FState)].Key := Key;
  FState[High(FState)].Ctl := C;
end;

function TMod9Frame.MakeLeft(Tab: TTabSheet): TPanel;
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

function TMod9Frame.RightPanel(Tab: TTabSheet): TPanel;
begin
  Result := TPanel.Create(Self);
  Result.Parent := Tab;
  Result.Align := alClient;
  Result.BevelOuter := bvNone;
  Result.Caption := '';
end;

procedure TMod9Frame.AddSplitTop(AParent: TWinControl; Above: TControl);
var
  Spl: TSplitter;
begin
  Spl := TSplitter.Create(Self);
  Spl.Parent := AParent;
  Spl.Align := alTop;
  Spl.Top := Above.Top + Above.Height + 1;
  Spl.Height := Px(5);
end;

function TMod9Frame.MakeResGrid(AParent: TWinControl; AHeight: Integer): TStringGrid;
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

function TMod9Frame.TopChart(AParent: TWinControl; Above: TControl; const ATitle, XT,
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

{ ---------------------------------------------------------------- MOSFET }

procedure TMod9Frame.BuildMOSTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TMOSInput;
begin
  D := DefaultMOS;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Arbejdspunkt (klampet induktiv last)');
  edMVds := MakeEngEdit(G, 'V_DS (bus)', 'V', D.VDS, @InputChanged);
  edMId := MakeEngEdit(G, 'I_D (belastning)', 'A', D.ID, @InputChanged);
  edMD := MakeEngEdit(G, 'Duty D (ledetid)', '', D.Duty, @InputChanged);
  edMFsw := MakeEngEdit(G, 'Koblingsfrekvens f_sw', 'Hz', D.FSw, @InputChanged);
  Reg('m_vds', edMVds); Reg('m_id', edMId); Reg('m_d', edMD); Reg('m_fsw', edMFsw);
  G := MakeGroup(SB, 'Gate-driver');
  edMVdrv := MakeEngEdit(G, 'V_drv', 'V', D.VDrv, @InputChanged);
  edMRdrv := MakeEngEdit(G, 'Driverens R_out', 'Ω', D.RDrv, @InputChanged);
  edMRgx := MakeEngEdit(G, 'R_g,ext (R901)', 'Ω', D.RGExt, @InputChanged);
  edMTsw := MakeEngEdit(G, 'Ønsket koblingstid t_sw', 's', D.TSwTarget, @InputChanged);
  Reg('m_vdrv', edMVdrv); Reg('m_rdrv', edMRdrv); Reg('m_rgx', edMRgx); Reg('m_tsw', edMTsw);
  G := MakeGroup(SB, 'MOSFET (datablad)');
  edMVth := MakeEngEdit(G, 'V_GS(th)', 'V', D.Vth, @InputChanged);
  edMVgp := MakeEngEdit(G, 'Miller-plateau V_gp', 'V', D.Vgp, @InputChanged);
  edMQg := MakeEngEdit(G, 'Q_g (total)', 'C', D.Qg, @InputChanged);
  edMVgsQ := MakeEngEdit(G, 'V_GS for Q_g', 'V', D.VGSQ, @InputChanged);
  edMQgs := MakeEngEdit(G, 'Q_gs', 'C', D.Qgs, @InputChanged);
  edMQgd := MakeEngEdit(G, 'Q_gd (ved aktuel V_DS)', 'C', D.Qgd, @InputChanged);
  edMRgi := MakeEngEdit(G, 'R_g,int', 'Ω', D.RGInt, @InputChanged);
  edMCoss := MakeEngEdit(G, 'C_oss (energiækv.)', 'F', D.Coss, @InputChanged);
  edMRds := MakeEngEdit(G, 'R_DS(on) ved 25 °C', 'Ω', D.RDS25, @InputChanged);
  edMAlpha := MakeEngEdit(G, 'R_DS(on)-TK α', '%/K', D.AlphaPct, @InputChanged);
  MakeInfoLabel(G, 'V_gp aflæses på gate-ladningskurven ved det aktuelle I_D. α: typisk ' +
    '0,4-0,8 %/K (R_DS(on) ca. 1,6-2 × ved 125 °C).');
  Reg('m_vth', edMVth); Reg('m_vgp', edMVgp); Reg('m_qg', edMQg); Reg('m_vgsq', edMVgsQ);
  Reg('m_qgs', edMQgs); Reg('m_qgd', edMQgd); Reg('m_rgi', edMRgi); Reg('m_coss', edMCoss);
  Reg('m_rds', edMRds); Reg('m_alpha', edMAlpha);
  FMosBinder := MakeCompButtons(Self, G, ccMOSFET, @InputChanged);
  FMosBinder.Bind('vth', edMVth); FMosBinder.Bind('vgp', edMVgp); FMosBinder.Bind('qg', edMQg);
  FMosBinder.Bind('vgsq', edMVgsQ); FMosBinder.Bind('qgs', edMQgs); FMosBinder.Bind('qgd', edMQgd);
  FMosBinder.Bind('rgi', edMRgi); FMosBinder.Bind('coss', edMCoss); FMosBinder.Bind('rds', edMRds);
  FMosBinder.Bind('alpha', edMAlpha);
  G := MakeGroup(SB, 'Termik');
  edMRth := MakeEngEdit(G, 'R_thJA (inkl. køling)', 'K/W', D.RthJA, @InputChanged);
  edMTa := MakeEngEdit(G, 'T_a', '°C', D.TAmb, @InputChanged);
  edMTjMax := MakeEngEdit(G, 'T_J,max', '°C', D.TJMax, @InputChanged);
  Reg('m_rth', edMRth); Reg('m_ta', edMTa); Reg('m_tjmax', edMTjMax);
  FMosBinder.Bind('tjmax', edMTjMax);
  MakeButton(SB, 'Send til Modul 3 (SMPS-effekttrin)', @SendMosClick);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridM := MakeResGrid(Right, Px(300));
  chM := TopChart(Right, gridM, 'Tænding: V_GS, V_DS og I_D', 't [ns]', 'V / A', False, Px(250));
  sMVds := AddLine(chM, 'V_DS', clB, 2);
  sMId := AddLine(chM, 'I_D [A]', clC, 2, psDash);
  sMVgs := AddLine(chM, 'V_GS', clA, 2);
  chMT := TopChart(Right, chM, 'Junction-temperatur vs. f_sw', 'f_sw', 'T_J [°C]', True, 0);
  sMTjMax := AddLine(chMT, 'T_J,max', clB, 1, psDash);
  sMTj := AddLine(chMT, 'T_J', clA, 2);
  sMNow := AddPoints(chMT, 'Aktuel f_sw', clA, psCircle);
end;

{ ------------------------------------------------------------------- BJT }

procedure TMod9Frame.BuildSOATab(Tab: TTabSheet);
var
  SB, Right, P2: TPanel;
  G: TGroupBox;
  D: TSOAInput;
  CI: array of string;
  C: TInrushCtrl;
  L: TInrushLoad;
begin
  D := DefaultSOA;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Indkobling');
  edSVin := MakeEngEdit(G, 'Forsyning V_in', 'V', D.VIn, @InputChanged);
  edSC := MakeEngEdit(G, 'Kapacitiv last C', 'F', D.CLoad, @InputChanged);
  CI := nil;
  SetLength(CI, Ord(High(TInrushCtrl)) + 1);
  for C := Low(TInrushCtrl) to High(TInrushCtrl) do CI[Ord(C)] := InrushCtrlNames[C];
  cbSCtrl := MakeCombo(G, 'Styring', CI, Ord(D.Ctrl), @InputChanged);
  edSTr := MakeEngEdit(G, 'Rampetid 0 → V_in', 's', D.TRamp, @InputChanged);
  edSIg := MakeEngEdit(G, 'Gate-ladestrøm I_G', 'A', D.IGate, @InputChanged);
  edSIlim := MakeEngEdit(G, 'Strømgrænse I_lim', 'A', D.ILimit, @InputChanged);
  edSTimer := MakeEngEdit(G, 'Fejltimer (0 = ingen)', 's', D.TTimer, @InputChanged);
  edSRds := MakeEngEdit(G, 'R_DS(on) (varm)', 'Ω', D.RDSon, @InputChanged);
  edSRp := MakeEngEdit(G, 'Serie-R (kilde, ESR)', 'Ω', D.RPath, @InputChanged);
  Reg('s_vin', edSVin); Reg('s_c', edSC); Reg('s_ctrl', cbSCtrl); Reg('s_tr', edSTr);
  Reg('s_ig', edSIg); Reg('s_ilim', edSIlim); Reg('s_timer', edSTimer); Reg('s_rds', edSRds);
  Reg('s_rp', edSRp);
  G := MakeGroup(SB, 'Last under opstart');
  SetLength(CI, Ord(High(TInrushLoad)) + 1);
  for L := Low(TInrushLoad) to High(TInrushLoad) do CI[Ord(L)] := InrushLoadNames[L];
  cbSLoad := MakeCombo(G, 'Lasttype', CI, Ord(D.Load), @InputChanged);
  edSRl := MakeEngEdit(G, 'R_last', 'Ω', D.RLoad, @InputChanged);
  edSIl := MakeEngEdit(G, 'I_last', 'A', D.ILoad, @InputChanged);
  edSPl := MakeEngEdit(G, 'P_last', 'W', D.PLoad, @InputChanged);
  edSUvlo := MakeEngEdit(G, 'Last starter ved V_UVLO', 'V', D.VUVLO, @InputChanged);
  Reg('s_load', cbSLoad); Reg('s_rl', edSRl); Reg('s_il', edSIl); Reg('s_pl', edSPl);
  Reg('s_uvlo', edSUvlo);
  G := MakeGroup(SB, 'MOSFET-SOA (datablad, T_C = 25 °C)');
  edSVds := MakeEngEdit(G, 'Aflæst ved V_DS', 'V', D.SOAVds, @InputChanged);
  edSI0 := MakeEngEdit(G, 'I_D ved 100 µs', 'A', D.SOAI[0], @InputChanged);
  edSI1 := MakeEngEdit(G, 'I_D ved 1 ms', 'A', D.SOAI[1], @InputChanged);
  edSI2 := MakeEngEdit(G, 'I_D ved 10 ms', 'A', D.SOAI[2], @InputChanged);
  edSI3 := MakeEngEdit(G, 'I_D ved 100 ms', 'A', D.SOAI[3], @InputChanged);
  edSI4 := MakeEngEdit(G, 'I_D ved DC', 'A', D.SOAI[4], @InputChanged);
  edSTjMax := MakeEngEdit(G, 'T_j,max', '°C', D.TjMax, @InputChanged);
  edSTc := MakeEngEdit(G, 'T_C før indkobling', '°C', D.TCase, @InputChanged);
  MakeInfoLabel(G, 'Aflæs SOA-kurverne lodret ved én V_DS (helst den faktiske V_in). ' +
    'Ukendte punkter sættes til 0. Programmet afleder Z_th(t) af kurverne og regner ' +
    'T_j ved superposition af det faktiske effektforløb – ikke kun en rektangulær puls.');
  Reg('s_vds', edSVds); Reg('s_i0', edSI0); Reg('s_i1', edSI1); Reg('s_i2', edSI2);
  Reg('s_i3', edSI3); Reg('s_i4', edSI4); Reg('s_tjmax', edSTjMax); Reg('s_tc', edSTc);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridS := MakeResGrid(Right, Px(240));
  chS := TopChart(Right, gridS, 'Indkobling: V_out og I_D', 'Tid', 'V / A', False, Px(170));
  sSV := AddLine(chS, 'V_out [V]', clA, 2);
  sSI := AddLine(chS, 'I_D [A]', clB, 2);
  chSP := TopChart(Right, chS, 'Effekt i MOSFET', 'Tid', 'P_D [W]', False, Px(130));
  sSP := AddLine(chSP, 'P_D', clE, 2);
  P2 := TPanel.Create(Self);
  P2.BevelOuter := bvNone;
  AddSplitTop(Right, chSP);
  P2.Parent := Right;
  P2.Align := alClient;
  chSZ := MakeChart(Self, P2, 'Z_th(t) afledt af SOA', 'Pulsbredde', 'Z_th [K/W]', True);
  chSZ.Align := alRight;
  chSZ.Width := Px(360);
  SetLogXLabels(chSZ, 's', False);
  MakeLogY(chSZ, 'K/W');
  sSZ := AddLine(chSZ, 'Z_th', clA, 2);
  sSZPts := AddPoints(chSZ, 'SOA-punkter', clB, psCircle);
  chST := MakeChart(Self, P2, 'Junction-temperatur', 'Tid', 'T_j [°C]', False);
  sSTj := AddLine(chST, 'T_j', clB, 2);
  sSTjMax := AddLine(chST, 'T_j,max', clD, 1, psDash);
end;

procedure TMod9Frame.BuildBJTTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TBJTInput;
begin
  D := DefaultBJT;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Styresignal og last');
  edBVmin := MakeEngEdit(G, 'V_in,min (høj)', 'V', D.VInMin, @InputChanged);
  edBVmax := MakeEngEdit(G, 'V_in,max (høj)', 'V', D.VInMax, @InputChanged);
  edBIc := MakeEngEdit(G, 'I_C (last)', 'A', D.IC, @InputChanged);
  Reg('b_vmin', edBVmin); Reg('b_vmax', edBVmax); Reg('b_ic', edBIc);
  G := MakeGroup(SB, 'Transistor (datablad)');
  edBBmin := MakeEngEdit(G, 'β_min (worst case)', '', D.BetaMin, @InputChanged);
  edBBf := MakeEngEdit(G, 'Forced β (mætning)', '', D.BetaForced, @InputChanged);
  edBVbe := MakeEngEdit(G, 'V_BE(sat)', 'V', D.VBESat, @InputChanged);
  edBVce := MakeEngEdit(G, 'V_CE(sat)', 'V', D.VCESat, @InputChanged);
  edBRbe := MakeEngEdit(G, 'R_BE (R903, 0 = ingen)', 'Ω', D.RBE, @InputChanged);
  cbBSer := MakeCombo(G, 'E-serie', ESeriesItems(False), Ord(D.Series), @InputChanged);
  MakeInfoLabel(G, 'Forced β = 10-20 sikrer mætning over hele V_in- og β-området. R_BE ' +
    'holder transistoren slukket, når styrebenet er højimpedant (reset).');
  Reg('b_bmin', edBBmin); Reg('b_bf', edBBf); Reg('b_vbe', edBVbe); Reg('b_vce', edBVce);
  Reg('b_rbe', edBRbe); Reg('b_ser', cbBSer);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridB := MakeResGrid(Right, Px(300));
  chB := TopChart(Right, gridB, 'Effektiv forced β = I_C/I_B over V_in', 'V_in [V]', 'β', False, 0);
  sBBmin := AddLine(chB, 'β_min (transistor)', clB, 1, psDash);
  sBBf := AddLine(chB, 'Mål for forced β', clD, 1, psDot);
  sBBeta := AddLine(chB, 'I_C/I_B med valgt R_B', clA, 2);
end;

{ ---------------------------------------------------------------- magnetik }

procedure TMod9Frame.BuildMagTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TMagInput;
begin
  D := DefaultMag;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Krav');
  edLL := MakeEngEdit(G, 'Induktans L', 'H', D.L, @InputChanged);
  edLIpk := MakeEngEdit(G, 'I_peak', 'A', D.IPk, @InputChanged);
  edLIrms := MakeEngEdit(G, 'I_rms', 'A', D.IRms, @InputChanged);
  edLF := MakeEngEdit(G, 'Frekvens (skin)', 'Hz', D.Freq, @InputChanged);
  Reg('l_l', edLL); Reg('l_ipk', edLIpk); Reg('l_irms', edLIrms); Reg('l_f', edLF);
  G := MakeGroup(SB, 'Kerne');
  cbLMethod := MakeCombo(G, 'Metode', MethodItems, Ord(D.Method), @InputChanged);
  edLAe := MakeEngEdit(G, 'A_e', 'mm²', D.Ae * 1e6, @InputChanged);
  edLle := MakeEngEdit(G, 'l_e', 'mm', D.le * 1e3, @InputChanged);
  edLMu := MakeEngEdit(G, 'μ_r (μ_i)', '', D.MuR, @InputChanged);
  edLAL := MakeEngEdit(G, 'A_L', 'H', D.AL, @InputChanged);
  edLBsat := MakeEngEdit(G, 'B_sat (ved driftstemp.)', 'T', D.BSat, @InputChanged);
  edLBfrac := MakeEngEdit(G, 'B_max/B_sat', '%', D.BMaxFrac * 100, @InputChanged);
  edLG := MakeEngEdit(G, 'Vindueshøjde G', 'mm', D.WinH * 1e3, @InputChanged);
  MakeInfoLabel(G, 'Ferrit (N87/3C95) ved 100 °C: B_sat ≈ 0,39 T. G = 0 udelader fringing-' +
    'korrektionen af luftgabet.');
  Reg('l_method', cbLMethod); Reg('l_ae', edLAe); Reg('l_le', edLle); Reg('l_mu', edLMu);
  Reg('l_al', edLAL); Reg('l_bsat', edLBsat); Reg('l_bfrac', edLBfrac); Reg('l_g', edLG);
  G := MakeGroup(SB, 'Vikling');
  edLAw := MakeEngEdit(G, 'Vinduesareal A_w', 'mm²', D.Aw * 1e6, @InputChanged);
  edLMLT := MakeEngEdit(G, 'Vindingslængde MLT', 'mm', D.MLT * 1e3, @InputChanged);
  edLJ := MakeEngEdit(G, 'Strømtæthed J', 'A/mm²', D.J / 1e6, @InputChanged);
  edLT := MakeEngEdit(G, 'Tråd-temperatur', '°C', D.TWire, @InputChanged);
  Reg('l_aw', edLAw); Reg('l_mlt', edLMLT); Reg('l_j', edLJ); Reg('l_t', edLT);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridL := MakeResGrid(Right, Px(330));
  chL := TopChart(Right, gridL, 'Fluxtæthed B vs. strøm', 'I [A]', 'B [T]', False, Px(230));
  sLBsat := AddLine(chL, 'B_sat', clB, 1, psDash);
  sLBmax := AddLine(chL, 'B_max (design)', clD, 1, psDot);
  sLB := AddLine(chL, 'B = L·I/(N·A_e)', clA, 2);
  sLNow := AddPoints(chL, 'I_peak', clA, psCircle);
  chLR := TopChart(Right, chL, 'R_ac/R_dc (skin-effekt) vs. frekvens', 'f', 'R_ac/R_dc', True, 0);
  sLRs := AddLine(chLR, 'Massiv tråd', clA, 2);
  sLRl := AddLine(chLR, 'Litz-streng (d = δ ved f)', clC, 2);
  sLFNow := AddPoints(chLR, 'Aktuel f', clA, psCircle);
end;

{ ------------------------------------------------------------------ Pierce }

procedure TMod9Frame.BuildPierceTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TPierceInput;
begin
  D := DefaultPierce;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Krystal (datablad)');
  edPF := MakeEngEdit(G, 'Frekvens', 'Hz', D.F, @InputChanged);
  edPCL := MakeEngEdit(G, 'Specificeret C_L', 'F', D.CL, @InputChanged);
  edPC0 := MakeEngEdit(G, 'Shunt-kapacitet C0', 'F', D.C0, @InputChanged);
  edPCm := MakeEngEdit(G, 'Motional C1 (C_m)', 'F', D.Cm, @InputChanged);
  edPESR := MakeEngEdit(G, 'ESR (maks.)', 'Ω', D.ESR, @InputChanged);
  edPDL := MakeEngEdit(G, 'Maks. drive level', 'W', D.DLMax, @InputChanged);
  Reg('p_f', edPF); Reg('p_cl', edPCL); Reg('p_c0', edPC0); Reg('p_cm', edPCm);
  Reg('p_esr', edPESR); Reg('p_dl', edPDL);
  with MakeCompButtons(Self, G, ccCrystal, @InputChanged) do
  begin
    Bind('f', edPF); Bind('cl', edPCL); Bind('c0', edPC0); Bind('cm', edPCm);
    Bind('esr', edPESR); Bind('dl', edPDL);
  end;
  G := MakeGroup(SB, 'Oscillator og print');
  edPGm := MakeEngEdit(G, 'Inverterens g_m', 'A/V', D.Gm, @InputChanged);
  edPCs := MakeEngEdit(G, 'C_stray (ben + print)', 'F', D.CStray, @InputChanged);
  edPRatio := MakeEngEdit(G, 'Forhold C2/C1', '', D.Ratio, @InputChanged);
  edPVpp := MakeEngEdit(G, 'Svingning på XIN', 'Vpp', D.VPP, @InputChanged);
  cbPSer := MakeCombo(G, 'E-serie (C901/C902)', ESeriesItems(False), Ord(D.Series), @InputChanged);
  MakeInfoLabel(G, 'g_m fra MCU-databladet (ofte "g_m,crit max" eller "oscillator ' +
    'transconductance"). C_stray er typisk 2-5 pF. Margin |R_neg|/ESR ≥ 5 og g_m/g_m,crit ≥ 5.');
  Reg('p_gm', edPGm); Reg('p_cs', edPCs); Reg('p_ratio', edPRatio); Reg('p_vpp', edPVpp);
  Reg('p_ser', cbPSer);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridP := MakeResGrid(Right, Px(330));
  chP := TopChart(Right, gridP, '|R_neg| vs. C1 = C2', 'C', '|R_neg| [Ω]', True, 0);
  SetLogXLabels(chP, 'F', False);
  sPReq := AddLine(chP, '5 × ESR', clB, 1, psDash);
  sPR := AddLine(chP, '|R_neg|', clA, 2);
  sPNow := AddPoints(chP, 'Valgt C1/C2', clA, psCircle);
end;

{ --------------------------------------------------------------------- 555 }

procedure TMod9Frame.Build555Tab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: T555Input;
begin
  D := Default555;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Timer');
  cbTMode := MakeCombo(G, 'Funktion', ModeItems, Ord(D.Mode), @InputChanged);
  cbTKind := MakeCombo(G, 'Type', KindItems, Ord(D.Kind), @InputChanged);
  edTVcc := MakeEngEdit(G, 'V_CC', 'V', D.VCC, @InputChanged);
  Reg('t_mode', cbTMode); Reg('t_kind', cbTKind); Reg('t_vcc', edTVcc);
  G := MakeGroup(SB, 'Krav');
  edTF := MakeEngEdit(G, 'Frekvens (astabil)', 'Hz', D.FTarget, @InputChanged);
  edTD := MakeEngEdit(G, 'Duty høj (astabil)', '', D.DutyTarget, @InputChanged);
  edTT := MakeEngEdit(G, 'Pulsbredde (monostabil)', 's', D.TTarget, @InputChanged);
  chkTDiode := MakeCheck(G, 'Diode over R_B (duty ≤ 50 %)', D.UseDiode, @InputChanged);
  edTVf := MakeEngEdit(G, 'Diodens V_f', 'V', D.VF, @InputChanged);
  Reg('t_f', edTF); Reg('t_d', edTD); Reg('t_t', edTT); Reg('t_diode', chkTDiode);
  Reg('t_vf', edTVf);
  G := MakeGroup(SB, 'Komponenter');
  edTC := MakeEngEdit(G, 'Timing-C (C903)', 'F', D.C, @InputChanged);
  cbTSer := MakeCombo(G, 'E-serie', ESeriesItems(False), Ord(D.Series), @InputChanged);
  MakeInfoLabel(G, 'C afrundes til E-serien, og R_A/R_B beregnes til den værdi. Brug ' +
    'C0G/film til timing-C. Kontrolbenet (5) afkobles med 10 nF (C904).');
  Reg('t_c', edTC); Reg('t_ser', cbTSer);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridT := MakeResGrid(Right, Px(330));
  chT := TopChart(Right, gridT, 'Kondensatorspænding og udgang', 't', 'V', False, 0);
  sTHi := AddLine(chT, '2/3 V_CC', clD, 1, psDot);
  sTLo := AddLine(chT, '1/3 V_CC', clD, 1, psDot);
  sTVo := AddLine(chT, 'Udgang', clB, 2);
  sTVc := AddLine(chT, 'V_C (tærskel/trigger)', clA, 2);
end;

{ ------------------------------------------------------------------- Zener }

procedure TMod9Frame.BuildZenerTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TZenerInput;
begin
  D := DefaultZener;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Forsyning og last');
  edZVmin := MakeEngEdit(G, 'V_in,min', 'V', D.VInMin, @InputChanged);
  edZVmax := MakeEngEdit(G, 'V_in,max', 'V', D.VInMax, @InputChanged);
  edZILmin := MakeEngEdit(G, 'I_L,min', 'A', D.ILMin, @InputChanged);
  edZILmax := MakeEngEdit(G, 'I_L,max', 'A', D.ILMax, @InputChanged);
  Reg('z_vmin', edZVmin); Reg('z_vmax', edZVmax); Reg('z_ilmin', edZILmin);
  Reg('z_ilmax', edZILmax);
  G := MakeGroup(SB, 'Zenerdiode (datablad)');
  edZVz := MakeEngEdit(G, 'V_Z (nominel ved I_ZT)', 'V', D.VZ, @InputChanged);
  edZTol := MakeEngEdit(G, 'Tolerance', '%', D.TolPct, @InputChanged);
  edZTC := MakeEngEdit(G, 'TK for V_Z (±, maks.)', 'mV/K', ZenerTCDefault, @InputChanged);
  edZIzt := MakeEngEdit(G, 'I_ZT', 'A', D.IZT, @InputChanged);
  edZRz := MakeEngEdit(G, 'r_z (dynamisk ved I_ZT)', 'Ω', D.RZ, @InputChanged);
  edZIzMin := MakeEngEdit(G, 'I_Z,min (knæ)', 'A', D.IZMin, @InputChanged);
  edZPmax := MakeEngEdit(G, 'P_Z,max (derated)', 'W', D.PZMax, @InputChanged);
  cbZSer := MakeCombo(G, 'E-serie (R907)', ESeriesItems(False), Ord(D.Series), @InputChanged);
  Reg('z_vz', edZVz); Reg('z_tol', edZTol); Reg('z_tc', edZTC); Reg('z_izt', edZIzt); Reg('z_rz', edZRz);
  Reg('z_izmin', edZIzMin); Reg('z_pmax', edZPmax); Reg('z_ser', cbZSer);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridZ := MakeResGrid(Right, Px(370));
  chZ := TopChart(Right, gridZ, 'Zenerstrøm vs. V_in (nominel V_Z)', 'V_in [V]', 'I_Z [mA]',
    False, 0);
  sZImax := AddLine(chZ, 'I_Z ved P_Z,max', clB, 1, psDash);
  sZImin := AddLine(chZ, 'I_Z,min', clD, 1, psDot);
  sZLmin := AddLine(chZ, 'I_L,min', clA, 2);
  sZLmax := AddLine(chZ, 'I_L,max', clC, 2);
end;

{ --------------------------------------------------------------------- LDO }

procedure TMod9Frame.BuildLDOTab(Tab: TTabSheet);
var
  SB, Right: TPanel;
  G: TGroupBox;
  D: TLDOInput;
begin
  D := DefaultLDO;
  SB := MakeLeft(Tab);
  G := MakeGroup(SB, 'Spændinger og last');
  edDVmin := MakeEngEdit(G, 'V_in,min', 'V', D.VInMin, @InputChanged);
  edDVmax := MakeEngEdit(G, 'V_in,max', 'V', D.VInMax, @InputChanged);
  edDVout := MakeEngEdit(G, 'V_out', 'V', D.VOut, @InputChanged);
  edDIout := MakeEngEdit(G, 'I_out,max', 'A', D.IOut, @InputChanged);
  Reg('d_vmin', edDVmin); Reg('d_vmax', edDVmax); Reg('d_vout', edDVout); Reg('d_iout', edDIout);
  G := MakeGroup(SB, 'LDO (datablad)');
  edDIq := MakeEngEdit(G, 'Ground-strøm I_q', 'A', D.IQ, @InputChanged);
  edDVdo := MakeEngEdit(G, 'Dropout ved I_out,max', 'V', D.VDO, @InputChanged);
  edDRth := MakeEngEdit(G, 'R_thJA (layout)', 'K/W', D.RthJA, @InputChanged);
  edDTa := MakeEngEdit(G, 'T_a', '°C', D.TAmb, @InputChanged);
  edDTjMax := MakeEngEdit(G, 'T_J,max', '°C', D.TJMax, @InputChanged);
  chkDPre := MakeCheck(G, 'Formodstand R908 til at dele tabet', D.UsePreR, @InputChanged);
  cbDSer := MakeCombo(G, 'E-serie (R908)', ESeriesItems(False), Ord(D.Series), @InputChanged);
  Reg('d_iq', edDIq); Reg('d_vdo', edDVdo); Reg('d_rth', edDRth); Reg('d_ta', edDTa);
  Reg('d_tjmax', edDTjMax); Reg('d_pre', chkDPre); Reg('d_ser', cbDSer);
  MakeButton(SB, 'Nulstil modul', @ResetClick);

  Right := RightPanel(Tab);
  gridD := MakeResGrid(Right, Px(300));
  chD := TopChart(Right, gridD, 'Junction-temperatur vs. I_out (ved V_in,max)', 'I_out [A]',
    'T_J [°C]', False, 0);
  sDTjMax := AddLine(chD, 'T_J,max', clB, 1, psDash);
  sDTj := AddLine(chD, 'Uden formodstand', clA, 2);
  sDTjR := AddLine(chD, 'Med formodstand', clC, 2);
  sDNow := AddPoints(chD, 'I_out,max', clA, psCircle);
end;

{ ============================================================== styring }

procedure TMod9Frame.UpdateVisibility;
var
  Astable: Boolean;
begin
  Astable := cbTMode.ItemIndex = 0;
  edTF.Enabled := Astable;
  edTD.Enabled := Astable;
  chkTDiode.Enabled := Astable;
  edTVf.Enabled := Astable and chkTDiode.Checked;
  edTT.Enabled := not Astable;
  edLAL.Enabled := cbLMethod.ItemIndex = 1;
  edSTr.Parent.Visible := cbSCtrl.ItemIndex = Ord(icSlew);
  edSIg.Parent.Visible := cbSCtrl.ItemIndex = Ord(icSlew);
  edSIlim.Parent.Visible := cbSCtrl.ItemIndex = Ord(icCurrentLimit);
  edSTimer.Parent.Visible := cbSCtrl.ItemIndex = Ord(icCurrentLimit);
  edSRl.Parent.Visible := cbSLoad.ItemIndex = Ord(ilRes);
  edSIl.Parent.Visible := cbSLoad.ItemIndex = Ord(ilConstI);
  edSPl.Parent.Visible := cbSLoad.ItemIndex = Ord(ilConstP);
  edSUvlo.Parent.Visible := cbSLoad.ItemIndex in [Ord(ilConstI), Ord(ilConstP)];
  edLle.Enabled := cbLMethod.ItemIndex = 0;
  edLMu.Enabled := cbLMethod.ItemIndex = 0;
  edLG.Enabled := cbLMethod.ItemIndex = 0;
  RestackGroups(Self);
end;

procedure TMod9Frame.InputChanged(Sender: TObject);
begin
  if FUpdating then Exit;
  if (Sender = cbTMode) or (Sender = chkTDiode) or (Sender = cbLMethod) or (Sender = cbSCtrl) or
    (Sender = cbSLoad) then UpdateVisibility;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TMod9Frame.TimerFired(Sender: TObject);
begin
  FTimer.Enabled := False;
  Recalculate;
end;

procedure TMod9Frame.ResetClick(Sender: TObject);
begin
  ResetToDefaults;
end;

procedure TMod9Frame.SetGlobalESeries(S: TESeries);
begin
  inherited SetGlobalESeries(S);
  if (S = esExact) or FUpdating then Exit;
  FUpdating := True;
  try
    { kun modstandsserier; Pierce- og 555-serien gælder også kondensatorer }
    cbBSer.ItemIndex := Ord(S);
    cbZSer.ItemIndex := Ord(S);
    cbDSer.ItemIndex := Ord(S);
  finally
    FUpdating := False;
  end;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TMod9Frame.Recalculate;
begin
  CalcSOA;
  CalcMOS;
  CalcBJT;
  CalcMag;
  CalcPierce;
  Calc555;
  CalcZener;
  CalcLDO;
end;

{ ============================================================ beregning }

procedure TMod9Frame.CalcSOA;
var
  I: TSOAInput;
  R: TSOAResult;
  Fac, TMx: Double;
  U, Verdict: string;
  k: Integer;
  X: TDoubleDynArray;
  WV: TWCVarArray;
  WR: TWCResult;
begin
  GridClear(gridS);
  sSV.Clear; sSI.Clear; sSP.Clear; sSTj.Clear; sSTjMax.Clear; sSZ.Clear; sSZPts.Clear;
  I := DefaultSOA;
  I.VIn := edSVin.Value; I.CLoad := edSC.Value; I.Ctrl := TInrushCtrl(Max(0, cbSCtrl.ItemIndex));
  I.TRamp := edSTr.Value; I.IGate := edSIg.Value; I.ILimit := edSIlim.Value;
  I.TTimer := edSTimer.Value; I.RDSon := edSRds.Value; I.RPath := edSRp.Value;
  I.Load := TInrushLoad(Max(0, cbSLoad.ItemIndex)); I.RLoad := edSRl.Value;
  I.ILoad := edSIl.Value; I.PLoad := edSPl.Value; I.VUVLO := edSUvlo.Value;
  I.SOAVds := edSVds.Value;
  I.SOAI[0] := edSI0.Value; I.SOAI[1] := edSI1.Value; I.SOAI[2] := edSI2.Value;
  I.SOAI[3] := edSI3.Value; I.SOAI[4] := edSI4.Value;
  I.TjMax := edSTjMax.Value; I.TCase := edSTc.Value;
  FSIn := I;
  R := AnalyzeSOA(I);
  FS := R;
  if not R.OK then
  begin
    GridRow(gridS, ['Fejl', R.Msg]);
    Exit;
  end;
  if R.TjPeak > I.TjMax then Verdict := '  UDEN FOR SOA'
  else if R.TjMargin < 10 then Verdict := '  LILLE MARGIN'
  else Verdict := '  OK';
  GridRow(gridS, ['T_j,peak (superposition) / T_j,max', F2(R.TjPeak, '0.0') + ' °C / ' +
    F2(I.TjMax, '0') + ' °C' + Verdict]);
  { fælles worst-case: V_in (forsyning), C_last (C) og T_C = T_min..T_max }
  WR := SOAWorstCase(I, FGlobalWC, WV);
  if WR.OK then
    GridRow(gridS, [Format('Worst-case T_j,peak (T_C = %s … %s °C)', [F2(FGlobalWC.TMin, '0.#'),
      F2(FGlobalWC.TMax, '0.#')]), F2(WR.Min, '0.0') + ' … ' + F2(WR.Max, '0.0') + ' °C' +
      OkTxt(WR.Max <= I.TjMax, '  OK', '  UDEN FOR SOA i værste hjørne')]);
  if R.Stalled then
    GridRow(gridS, ['Opladning', 'NÅR IKKE OP – lasten trækker mere end strømgrænsen'])
  else
    GridRow(gridS, ['Opladningstid (99 % af slutværdi)', Eng(R.TCharge, 's')]);
  GridRow(gridS, ['I_D,peak / P_D,peak', Eng(R.IPeak, 'A') + ' / ' + Eng(R.PPeak, 'W')]);
  GridRow(gridS, ['Energi i MOSFET / ½·C·V²', Eng(R.EMos, 'J') + ' / ' + Eng(R.ECap, 'J')]);
  if not IsNan(R.PAvg) then
    GridRow(gridS, ['Rektangulær ækvivalent: P_middel / tilladt', Eng(R.PAvg, 'W') + ' / ' +
      Eng(R.PAllowed, 'W') + OkTxt(R.PAvg <= R.PAllowed, '  OK', '  FOR HØJ')]);
  GridRow(gridS, ['I²t under opladning (stik, sikring)', Eng(R.I2t, 'A²s')]);
  case I.Ctrl of
    icSlew:
      begin
        GridRow(gridS, ['C_gate for rampen (I_G·t_ramp/V_in)', Eng(R.CGate, 'F')]);
        case R.SafeKind of
          1: GridRow(gridS, ['Sikker rampe (T_j ≤ T_j,max - 10 °C)', '≥ ' + Eng(R.SafeParam, 's')]);
          2: GridRow(gridS, ['Sikker rampe (T_j ≤ T_j,max - 10 °C)', 'alle (≥ 1 µs)']);
        else
          GridRow(gridS, ['Sikker rampe (T_j ≤ T_j,max - 10 °C)', 'ingen op til 100 s']);
        end;
      end;
    icCurrentLimit:
      begin
        if I.TTimer > 0 then
          GridRow(gridS, ['Fejltimer / opladningstid', Eng(I.TTimer, 's') + ' / ' +
            Eng(R.TCharge, 's') + OkTxt(R.TimerOK, '  OK', '  TIMER UDLØBER')]);
        case R.SafeKind of
          1: GridRow(gridS, ['Sikkert I_lim-vindue (T_j ≤ T_j,max - 10 °C)', Eng(R.SafeMin, 'A') +
               ' … ' + Eng(R.SafeParam, 'A')]);
          2: GridRow(gridS, ['Sikkert I_lim-vindue (T_j ≤ T_j,max - 10 °C)', Eng(R.SafeMin, 'A') +
               ' … ≥ 10 kA']);
        else
          GridRow(gridS, ['Sikkert I_lim-vindue (T_j ≤ T_j,max - 10 °C)', 'intet mellem 1 mA og 10 kA']);
        end;
      end;
  end;
  GridRow(gridS, ['R_th,JC (DC-punktet)', F2(R.RthDC, '0.000') + ' K/W']);
  for k := 0 to High(R.Warnings) do GridRow(gridS, ['Advarsel', R.Warnings[k]]);

  TMx := R.T[High(R.T)];
  TimeScale(TMx, Fac, U);
  chS.BottomAxis.Title.Caption := 'Tid [' + U + ']';
  chSP.BottomAxis.Title.Caption := 'Tid [' + U + ']';
  chST.BottomAxis.Title.Caption := 'Tid [' + U + ']';
  SetScaled(sSV, R.T, R.VOut, Fac);
  SetScaled(sSI, R.T, R.ID, Fac);
  SetScaled(sSP, R.T, R.PD, Fac);
  X := nil;
  SetLength(X, Length(R.Tj));
  for k := 0 to High(X) do X[k] := k * TMx / High(R.Tj);
  SetScaled(sSTj, X, R.Tj, Fac);
  HLine(sSTjMax, 0, TMx * Fac, I.TjMax);
  SetSeriesData(sSZ, R.ZT, R.ZV);
  for k := 0 to 3 do
    if I.SOAI[k] > 0 then
      sSZPts.AddXY(SOATimes[k], (I.TjMax - 25) / (I.SOAVds * I.SOAI[k]));
end;

{ MOSFET-data til Modul 3: R_DS(on) ved driftstemperaturen og en
  ækvivalent skiftetid (gennemsnit af tænd- og sluk-overlap), så Modul 3's
  koblingstab ½·V·I·(t_r + t_f)·f_sw svarer til Modul 9's. }
procedure TMod9Frame.SendMosClick(Sender: TObject);
var
  Data: TJSONObject;
  TOnOv, TOffOv: Double;
begin
  CalcMOS;
  if not FM.OK then
  begin
    Status('Modul 9: MOSFET-beregningen er ikke gyldig – ' + FM.Msg);
    Exit;
  end;
  if FM.Runaway or IsNan(FM.RDSHot) or IsInfinite(FM.RDSHot) or (FM.RDSHot <= 0) then
  begin
    Status('Modul 9: MOSFET''en løber termisk løbsk ved dette arbejdspunkt (ingen ligevægt ' +
      'for T_J). Sænk R_thJA eller strømmen; der er ikke sendt noget til Modul 3.');
    Exit;
  end;
  TOnOv := FM.TRi + FM.TFv;
  TOffOv := FM.TRv + FM.TFi;
  Data := TJSONObject.Create;
  try
    Data.Add('kind', 'mosfet');
    Data.Add('rds', FM.RDSHot);
    Data.Add('ttr', 0.5 * (TOnOv + TOffOv));
    Data.Add('tj', FM.TJ);
    Data.Add('part', FMosBinder.LastPart);
    if SendToModule('mod3_pdn_smps', Data) then
      Status(Format('MOSFET sendt til Modul 3: R_DS(on) %s ved T_J %s °C, skiftetid %s ' +
        '(tænd %s, sluk %s ved Modul 9''s arbejdspunkt)', [Eng(FM.RDSHot, 'Ω'), Num(FM.TJ, 3),
        Eng(0.5 * (TOnOv + TOffOv), 's'), Eng(TOnOv, 's'), Eng(TOffOv, 's')]))
    else
      Status('Modul 3 blev ikke fundet');
  finally
    Data.Free;
  end;
end;

procedure TMod9Frame.CalcMOS;
var
  I: TMOSInput;
  R: TMOSResult;
  X: TDoubleDynArray;
  k: Integer;
begin
  GridClear(gridM);
  sMVgs.Clear; sMVds.Clear; sMId.Clear; sMTj.Clear; sMTjMax.Clear; sMNow.Clear;
  I := DefaultMOS;
  I.VDS := edMVds.Value; I.ID := edMId.Value; I.Duty := edMD.Value; I.FSw := edMFsw.Value;
  I.VDrv := edMVdrv.Value; I.RDrv := edMRdrv.Value; I.RGExt := edMRgx.Value;
  I.TSwTarget := edMTsw.Value; I.Vth := edMVth.Value; I.Vgp := edMVgp.Value;
  I.Qg := edMQg.Value; I.VGSQ := edMVgsQ.Value; I.Qgs := edMQgs.Value; I.Qgd := edMQgd.Value;
  I.RGInt := edMRgi.Value; I.Coss := edMCoss.Value; I.RDS25 := edMRds.Value;
  I.AlphaPct := edMAlpha.Value; I.RthJA := edMRth.Value; I.TAmb := edMTa.Value;
  I.TJMax := edMTjMax.Value;
  FMIn := I;
  R := AnalyzeMOS(I);
  FM := R;
  if not R.OK then
  begin
    GridRow(gridM, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridM, ['R_tot i gate-kredsen', Eng(R.RTot, 'Ω')]);
  GridRow(gridM, ['Q_g ved V_drv / gate-effekt', Eng(R.QgDrv, 'C') + ' / ' + Eng(R.PGate, 'W') +
    Format('  (driver: %s)', [Eng(R.PGateIC, 'W')])]);
  GridRow(gridM, ['Gate-strøm på plateau tænd / sluk', Eng(R.IgOn, 'A') + ' / ' + Eng(R.IgOff, 'A') +
    Format('  (top %s)', [Eng(R.IgPeak, 'A')])]);
  GridRow(gridM, ['Tænd: t_d(on) / t_ri / t_fv (Miller)', Eng(R.TdOn, 's') + ' / ' +
    Eng(R.TRi, 's') + ' / ' + Eng(R.TFv, 's')]);
  GridRow(gridM, ['Sluk: t_d(off) / t_rv (Miller) / t_fi', Eng(R.TdOff, 's') + ' / ' +
    Eng(R.TRv, 's') + ' / ' + Eng(R.TFi, 's')]);
  GridRow(gridM, ['Q_sw = Q_gs2 + Q_gd', Eng(R.Qsw, 'C')]);
  if R.RGExtMax >= 0 then
    GridRow(gridM, ['Krævet I_g for t_sw / maks. R_g,ext', Eng(R.IgReq, 'A') + ' / ' +
      Eng(R.RGExtMax, 'Ω')])
  else
    GridRow(gridM, ['Krævet I_g for t_sw / maks. R_g,ext', Eng(R.IgReq, 'A') +
      ' / umulig (driveren er for svag)']);
  GridRow(gridM, ['P_cond / P_sw / P_Coss', Eng(R.PCond, 'W') + ' / ' + Eng(R.PSw, 'W') + ' / ' +
    Eng(R.PEoss, 'W')]);
  GridRow(gridM, ['Samlet tab i MOSFET', Eng(R.PTot, 'W')]);
  if R.Runaway then
    GridRow(gridM, ['T_J', 'TERMISK RUNAWAY (ingen stabil ligevægt)'])
  else
  begin
    GridRow(gridM, ['T_J (ligevægt) / R_DS(on)(T_J)', F2(R.TJ, '0.0') + ' °C / ' +
      Eng(R.RDSHot, 'Ω')]);
    GridRow(gridM, ['Termisk sløjfeforstærkning R_th·dP/dT', F2(R.LoopGain, '0.000') +
      OkTxt(R.LoopGain < 0.5, '  (stabil)', '  (tæt på runaway)')]);
  end;
  GridRow(gridM, ['Status', OkTxt(not R.OverTJ, 'OK', 'T_J over T_J,max eller runaway')]);

  SetLength(X, Length(R.T));
  for k := 0 to High(R.T) do X[k] := R.T[k] * 1e9;
  SetSeriesData(sMVgs, X, R.VGS);
  SetSeriesData(sMVds, X, R.VDSw);
  SetSeriesData(sMId, X, R.IDw);
  SetSeriesData(sMTj, R.FSweep, R.TJSweep);
  HLine(sMTjMax, R.FSweep[0], R.FSweep[High(R.FSweep)], I.TJMax);
  if not R.Runaway then sMNow.AddXY(I.FSw, R.TJ);
end;

procedure TMod9Frame.CalcBJT;
var
  I: TBJTInput;
  R: TBJTResult;
begin
  GridClear(gridB);
  sBBeta.Clear; sBBmin.Clear; sBBf.Clear;
  I := DefaultBJT;
  I.VInMin := edBVmin.Value; I.VInMax := edBVmax.Value; I.IC := edBIc.Value;
  I.BetaMin := edBBmin.Value; I.BetaForced := edBBf.Value; I.VBESat := edBVbe.Value;
  I.VCESat := edBVce.Value; I.RBE := edBRbe.Value; I.Series := SeriesFromCombo(cbBSer);
  FBIn := I;
  R := AnalyzeBJT(I);
  FB := R;
  if not R.OK then
  begin
    GridRow(gridB, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridB, ['Krævet I_B = I_C/β_forced', Eng(R.IBReq, 'A')]);
  GridRow(gridB, ['R_B,max (ved V_in,min)', Eng(R.RBMax, 'Ω')]);
  GridRow(gridB, ['R_B (R902, ' + ESeriesNames[I.Series] + ', næste ned)', Eng(R.RBE, 'Ω')]);
  GridRow(gridB, ['I_B ved V_in,min / V_in,max', Eng(R.IBMin, 'A') + ' / ' + Eng(R.IBMax, 'A')]);
  GridRow(gridB, ['Effektiv forced β (min/maks)', F2(R.BetaFMin, '0.0') + ' / ' +
    F2(R.BetaFMax, '0.0')]);
  GridRow(gridB, ['Overstyring β_min·I_B/I_C (worst case)', F2(R.OverdriveMin, '0.00') +
    OkTxt(R.OverdriveMin >= 2, '  OK (mættet)', '  FOR LAV')]);
  GridRow(gridB, ['P i R_B (maks.) / R_BE', Eng(R.PRBMax, 'W') + ' / ' + Eng(R.PRBEMax, 'W')]);
  GridRow(gridB, ['P i transistor (V_CE(sat)·I_C + V_BE·I_B)', Eng(R.PQ, 'W')]);
  GridRow(gridB, ['Strøm fra styrebenet (maks.)', Eng(R.ISrcMax, 'A')]);
  SetSeriesData(sBBeta, R.VIn, R.BetaF);
  HLine(sBBmin, I.VInMin, I.VInMax, I.BetaMin);
  HLine(sBBf, I.VInMin, I.VInMax, I.BetaForced);
end;

procedure TMod9Frame.CalcMag;
var
  I: TMagInput;
  R: TMagResult;
begin
  GridClear(gridL);
  sLB.Clear; sLBsat.Clear; sLBmax.Clear; sLNow.Clear; sLRs.Clear; sLRl.Clear; sLFNow.Clear;
  I := DefaultMag;
  I.L := edLL.Value; I.IPk := edLIpk.Value; I.IRms := edLIrms.Value; I.Freq := edLF.Value;
  I.Method := TCoreMethod(EnsureRange(cbLMethod.ItemIndex, 0, 1));
  I.Ae := edLAe.Value * 1e-6; I.le := edLle.Value * 1e-3; I.MuR := edLMu.Value;
  I.AL := edLAL.Value; I.BSat := edLBsat.Value; I.BMaxFrac := edLBfrac.Value / 100;
  I.WinH := edLG.Value * 1e-3; I.Aw := edLAw.Value * 1e-6; I.MLT := edLMLT.Value * 1e-3;
  I.J := edLJ.Value * 1e6; I.TWire := edLT.Value;
  FLIn := I;
  R := AnalyzeMag(I);
  FL := R;
  if not R.OK then
  begin
    GridRow(gridL, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridL, ['Vindinger N (N_min for B_max)', IntToStr(R.N) + Format('  (%s)',
    [F2(R.NMin, '0.00')])]);
  GridRow(gridL, ['Opnået L / A_L', Eng(R.LActual, 'H') + ' / ' + Eng(R.ALNeeded, 'H') + '/N²']);
  GridRow(gridL, ['B_peak / B_max', Eng(R.BPk, 'T') + ' / ' + Eng(R.BMax, 'T') +
    OkTxt(R.SatOK, '  OK', '  MÆTTER')]);
  if I.Method = cmGeometry then
  begin
    if R.Lg > 0 then
      GridRow(gridL, ['Luftgab l_g (med / uden fringing)', F2(R.Lg * 1e3, '0.000') + ' mm / ' +
        F2(R.LgNoFringe * 1e3, '0.000') + Format(' mm  F = %s', [F2(R.Fringe, '0.000')])])
    else
      GridRow(gridL, ['Luftgab l_g', 'ikke nødvendigt']);
  end
  else if not R.SatOK then
    GridRow(gridL, ['Krav til kernen', 'A_L ≤ ' + Eng(R.ALMax, 'H') + '/N² (luftgabet kerne)']);
  GridRow(gridL, ['Lagret energi ½LI²', Eng(R.Energy, 'J')]);
  GridRow(gridL, ['Kobberareal / tråd Ø', F2(R.ACu * 1e6, '0.000') + ' mm² / ' +
    F2(R.DWire * 1e3, '0.000') + Format(' mm  (AWG %s)', [F2(R.AWG, '0.0')])]);
  GridRow(gridL, ['Skin-dybde δ / d/δ', F2(R.Delta * 1e3, '0.0000') + ' mm / ' +
    F2(R.DOverDelta, '0.00')]);
  GridRow(gridL, ['R_ac/R_dc (massiv, skin)', F2(R.RacRdc, '0.000')]);
  if R.UseLitz then
    GridRow(gridL, ['Litz anbefales', Format('%d × Ø%s mm (R_ac/R_dc = %s)', [R.LitzStrands,
      F2(R.LitzStrandD * 1e3, '0.000'), F2(R.LitzRacRdc, '0.000')])])
  else
    GridRow(gridL, ['Litz', 'ikke nødvendigt (d ≤ 2δ)']);
  GridRow(gridL, ['R_dc / P_Cu', Eng(R.Rdc, 'Ω') + ' / ' + Eng(R.PCu, 'W')]);
  if not IsNan(R.Fill) then
    GridRow(gridL, ['Fyldfaktor (Ø·1,1)²·N/A_w', F2(R.Fill * 100, '0.0') + ' %' +
      OkTxt(R.Fill <= 0.4, '  OK', '  FOR HØJ (> 40 %)')]);
  SetSeriesData(sLB, R.IB, R.B);
  HLine(sLBsat, 0, 1.5 * I.IPk, I.BSat);
  HLine(sLBmax, 0, 1.5 * I.IPk, R.BMax);
  sLNow.AddXY(I.IPk, R.BPk);
  SetSeriesData(sLRs, R.FAc, R.RacSolid);
  if R.UseLitz then SetSeriesData(sLRl, R.FAc, R.RacLitz);
  if I.Freq > 0 then sLFNow.AddXY(EnsureRange(I.Freq, 1e3, 1e7), RacRdcRound(R.DWire,
    SkinDepth(R.Rho, EnsureRange(I.Freq, 1e3, 1e7))));
end;

procedure TMod9Frame.CalcPierce;
var
  I: TPierceInput;
  R: TPierceResult;
  WV: TWCVarArray;
  WPl, WMg: TWCResult;
begin
  GridClear(gridP);
  sPR.Clear; sPReq.Clear; sPNow.Clear;
  I := DefaultPierce;
  I.F := edPF.Value; I.CL := edPCL.Value; I.CStray := edPCs.Value; I.C0 := edPC0.Value;
  I.Cm := edPCm.Value; I.ESR := edPESR.Value; I.Gm := edPGm.Value; I.Ratio := edPRatio.Value;
  I.VPP := edPVpp.Value; I.DLMax := edPDL.Value; I.Series := SeriesFromCombo(cbPSer);
  FPIn := I;
  R := AnalyzePierce(I);
  FP := R;
  if not R.OK then
  begin
    GridRow(gridP, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridP, ['C1 / C2 (beregnet)', Eng(R.C1Ideal, 'F') + ' / ' + Eng(R.C2Ideal, 'F')]);
  GridRow(gridP, ['C901 / C902 (' + ESeriesNames[I.Series] + ', C0G)', Eng(R.C1, 'F') + ' / ' +
    Eng(R.C2, 'F')]);
  GridRow(gridP, ['Faktisk C_L / frekvenstrækning', Eng(R.CLActual, 'F') + ' / ' +
    F2(R.PullPpm, '0.00') + ' ppm']);
  GridRow(gridP, ['Negativ modstand R_neg', Eng(R.RNeg, 'Ω')]);
  GridRow(gridP, ['Margin |R_neg|/ESR', F2(R.Margin, '0.0') + OkTxt(R.Margin >= 5,
    '  OK (≥ 5)', '  FOR LAV (< 5)')]);
  GridRow(gridP, ['g_m,crit / gain-margin (AN2867)', Eng(R.GmCrit, 'A/V') + ' / ' +
    F2(R.GainMargin, '0.0') + OkTxt(R.GainMargin >= 5, '  OK', '  FOR LAV')]);
  GridRow(gridP, ['Drive level / maks.', Eng(R.DL, 'W') + ' / ' + Eng(I.DLMax, 'W') +
    OkTxt(R.DLOK, '  OK', '  FOR HØJ: indsæt R_ext')]);
  GridRow(gridP, ['R_ext startværdi ≈ 1/(ωC2) (R904)', Eng(R.RExt, 'Ω')]);
  GridRow(gridP, ['Største |R_neg| (C1 = C2 = C_opt)', Eng(R.RNegMaxAbs, 'Ω') + ' ved ' +
    Eng(R.COpt, 'F')]);
  { fælles worst-case: C901/C902 med C-tolerance + TK }
  PierceWorstCase(I, R, FGlobalWC, WV, WPl, WMg);
  if WPl.OK then
    GridRow(gridP, ['Worst-case frekvenstrækning', F2(WPl.Min, '0.00') + ' … ' + F2(WPl.Max, '0.00') +
      ' ppm']);
  if WMg.OK then
    GridRow(gridP, ['Worst-case margin |R_neg|/ESR', F2(WMg.Min, '0.0') + ' … ' + F2(WMg.Max, '0.0') +
      OkTxt(WMg.Min >= 5, '  OK (≥ 5)', '  FOR LAV i værste hjørne')]);
  SetSeriesData(sPR, R.CSweep, R.RNegSweep);
  HLine(sPReq, R.CSweep[0], R.CSweep[High(R.CSweep)], 5 * I.ESR);
  if Abs(R.C1 - R.C2) < 1e-15 then sPNow.AddXY(R.C1, Abs(R.RNeg));
end;

procedure TMod9Frame.Calc555;
var
  I: T555Input;
  R: T555Result;
  Fac: Double;
  U: string;
  WV: TWCVarArray;
  WF, WD, WT: TWCResult;
begin
  GridClear(gridT);
  sTVc.Clear; sTVo.Clear; sTHi.Clear; sTLo.Clear;
  I := Default555;
  I.Mode := T555Mode(EnsureRange(cbTMode.ItemIndex, 0, 1));
  I.Kind := T555Type(EnsureRange(cbTKind.ItemIndex, 0, 1));
  I.VCC := edTVcc.Value; I.FTarget := edTF.Value; I.DutyTarget := edTD.Value;
  I.TTarget := edTT.Value; I.C := edTC.Value; I.UseDiode := chkTDiode.Checked;
  I.VF := edTVf.Value; I.Series := SeriesFromCombo(cbTSer);
  FTIn := I;
  R := Analyze555(I);
  FT := R;
  if not R.OK then
  begin
    GridRow(gridT, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridT, ['C903 (' + ESeriesNames[I.Series] + ')', Eng(R.CE, 'F')]);
  if I.Mode = tmAstable then
  begin
    GridRow(gridT, ['R_A / R_B (beregnet)', Eng(R.RAIdeal, 'Ω') + ' / ' + Eng(R.RBIdeal, 'Ω')]);
    GridRow(gridT, ['R905 (R_A) / R906 (R_B)', Eng(R.RA, 'Ω') + ' / ' + Eng(R.RB, 'Ω')]);
    GridRow(gridT, ['t_høj / t_lav', Eng(R.THigh, 's') + ' / ' + Eng(R.TLow, 's')]);
    GridRow(gridT, ['Frekvens (afvigelse)', Eng(R.Freq, 'Hz') + Format('  (%s %%)',
      [F2(R.FErrPct, '+0.00;-0.00')])]);
    GridRow(gridT, ['Duty (afvigelse)', F2(R.Duty * 100, '0.00') + Format(' %%  (%s %%-point)',
      [F2(R.DutyErr, '+0.00;-0.00')])]);
  end
  else
  begin
    GridRow(gridT, ['R (beregnet) / R905', Eng(R.RAIdeal, 'Ω') + ' / ' + Eng(R.RA, 'Ω')]);
    GridRow(gridT, ['Pulsvarighed T = 1,0986·R·C', Eng(R.TPulse, 's') + Format('  (%s %%)',
      [F2(R.TErrPct, '+0.00;-0.00')])]);
  end;
  GridRow(gridT, ['Maks. R (tærskelstrøm)', Eng(R.RMaxTotal, 'Ω')]);
  if R.Warn <> '' then GridRow(gridT, ['Advarsel', R.Warn]);
  { fælles worst-case: R og C (tolerance + TK), 555'ens egen tidsfejl, evt. V_CC og V_f }
  T555WorstCase(I, R, FGlobalWC, WV, WF, WD, WT);
  if I.Mode = tmAstable then
  begin
    if WF.OK then
    begin
      GridRow(gridT, ['Worst-case frekvens (min … max)', WCMinMaxText(WF, 'Hz') + '  (' +
        WCSpreadPct(WF) + ')']);
      GridRow(gridT, ['Worst-case duty (min … max)', F2(WD.Min * 100, '0.00') + ' … ' +
        F2(WD.Max * 100, '0.00') + ' %']);
      GridRow(gridT, ['Største bidrag til f', WCContribText(WV, WF)]);
    end
    else
      GridRow(gridT, ['Worst-case', WF.Msg]);
  end
  else if WT.OK then
  begin
    GridRow(gridT, ['Worst-case pulsbredde (min … max)', WCMinMaxText(WT, 's') + '  (' +
      WCSpreadPct(WT) + ')']);
    GridRow(gridT, ['Største bidrag til T', WCContribText(WV, WT)]);
  end
  else
    GridRow(gridT, ['Worst-case', WT.Msg]);
  TimeScale(R.T[High(R.T)], Fac, U);
  chT.BottomAxis.Title.Caption := 't [' + U + ']';
  SetScaled(sTVc, R.T, R.VCap, Fac);
  SetScaled(sTVo, R.T, R.VOut, Fac);
  HLine(sTHi, 0, R.T[High(R.T)] * Fac, 2 * I.VCC / 3);
  HLine(sTLo, 0, R.T[High(R.T)] * Fac, I.VCC / 3);
end;

procedure TMod9Frame.CalcZener;
var
  I: TZenerInput;
  R: TZenerResult;
  Y: TDoubleDynArray;
  k: Integer;
  IzP: Double;
  WV: TWCVarArray;
  WIz, WPz, WVo: TWCResult;
begin
  GridClear(gridZ);
  sZLmin.Clear; sZLmax.Clear; sZImin.Clear; sZImax.Clear;
  I := DefaultZener;
  I.VInMin := edZVmin.Value; I.VInMax := edZVmax.Value; I.VZ := edZVz.Value;
  I.TolPct := edZTol.Value; I.IZT := edZIzt.Value; I.RZ := edZRz.Value;
  I.IZMin := edZIzMin.Value; I.ILMin := edZILmin.Value; I.ILMax := edZILmax.Value;
  I.PZMax := edZPmax.Value; I.Series := SeriesFromCombo(cbZSer);
  FZIn := I;
  R := AnalyzeZener(I);
  FZ := R;
  if not R.OK then
  begin
    GridRow(gridZ, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridZ, ['R_s,max (V_in,min, I_L,max, V_Z,max)', Eng(R.RsMax, 'Ω')]);
  GridRow(gridZ, ['R907 (' + ESeriesNames[I.Series] + ', næste ned)', Eng(R.Rs, 'Ω')]);
  GridRow(gridZ, ['I_Z,min (worst case) / krav', Eng(R.IZLow, 'A') + ' / ' + Eng(I.IZMin, 'A') +
    OkTxt(R.IZLow >= I.IZMin * 0.999, '  OK', '  FOR LAV')]);
  GridRow(gridZ, ['I_Z,max (V_in,max, I_L,min)', Eng(R.IZHigh, 'A')]);
  GridRow(gridZ, ['P_Z,max (worst case) / rating', Eng(R.PZ, 'W') + ' / ' + Eng(I.PZMax, 'W') +
    OkTxt(R.PZOK, '  OK', '  FOR HØJ')]);
  GridRow(gridZ, ['P i R_s (maks.)', Eng(R.PRs, 'W')]);
  GridRow(gridZ, ['V_out (min - maks.)', Eng(R.VOutMin, 'V') + ' - ' + Eng(R.VOutMax, 'V')]);
  GridRow(gridZ, ['Linjeregulering ΔV_out/ΔV_in', F2(R.LineReg * 100, '0.00') + ' %']);
  GridRow(gridZ, ['Udgangsimpedans r_z ∥ R_s', Eng(R.ROut, 'Ω')]);
  { fælles worst-case: også R_s-tolerance + TK og zenerens TK over T_min..T_max }
  ZenerWorstCase(I, R, edZTC.Value, FGlobalWC, WV, WIz, WPz, WVo);
  if WIz.OK and WPz.OK and WVo.OK then
  begin
    GridRow(gridZ, ['Worst-case I_Z,min (+ R_s, TK) / krav', Eng(WIz.Min, 'A') + ' / ' +
      Eng(I.IZMin, 'A') + OkTxt(WIz.Min >= I.IZMin * 0.999, '  OK', '  FOR LAV')]);
    GridRow(gridZ, ['Worst-case P_Z,max (+ R_s, TK) / rating', Eng(WPz.Max, 'W') + ' / ' +
      Eng(I.PZMax, 'W') + OkTxt(WPz.Max <= I.PZMax, '  OK', '  FOR HØJ')]);
    GridRow(gridZ, ['Worst-case V_out (min … max)', WCMinMaxText(WVo, 'V')]);
    GridRow(gridZ, ['Største bidrag til I_Z,min', WCContribText(WV, WIz)]);
  end
  else
    GridRow(gridZ, ['Worst-case', 'kan ikke beregnes (tjek TK for V_Z)']);
  SetLength(Y, Length(R.VIn));
  for k := 0 to High(Y) do Y[k] := R.IZLmin[k] * 1e3;
  SetSeriesData(sZLmin, R.VIn, Y);
  for k := 0 to High(Y) do Y[k] := R.IZLmax[k] * 1e3;
  SetSeriesData(sZLmax, R.VIn, Y);
  HLine(sZImin, I.VInMin, I.VInMax, I.IZMin * 1e3);
  { I_Z ved P_Z,max vises kun, når den ligger i samme størrelsesorden som kurverne }
  IzP := I.PZMax / I.VZ;
  if IzP <= 2 * Max(R.IZHigh, I.IZMin) then HLine(sZImax, I.VInMin, I.VInMax, IzP * 1e3);
end;

procedure TMod9Frame.CalcLDO;
var
  I, IW: TLDOInput;
  R, RW: TLDOResult;
begin
  GridClear(gridD);
  sDTj.Clear; sDTjR.Clear; sDTjMax.Clear; sDNow.Clear;
  I := DefaultLDO;
  I.VInMin := edDVmin.Value; I.VInMax := edDVmax.Value; I.VOut := edDVout.Value;
  I.IOut := edDIout.Value; I.IQ := edDIq.Value; I.VDO := edDVdo.Value; I.RthJA := edDRth.Value;
  I.TAmb := edDTa.Value; I.TJMax := edDTjMax.Value; I.UsePreR := chkDPre.Checked;
  I.Series := SeriesFromCombo(cbDSer);
  FDIn := I;
  R := AnalyzeLDO(I);
  FD := R;
  if not R.OK then
  begin
    GridRow(gridD, ['Fejl', R.Msg]);
    Exit;
  end;
  GridRow(gridD, ['Dropout-margin V_in,min - V_out - V_DO', Eng(R.Margin, 'V') +
    OkTxt(R.Margin >= 0, '  OK', '  REGULERER IKKE')]);
  GridRow(gridD, ['Tab i LDO (V_in,max)', Eng(R.P, 'W')]);
  GridRow(gridD, ['T_J', F2(R.TJ, '0.0') + ' °C' + OkTxt(R.TJ <= I.TJMax, '  OK', '  FOR HØJ')]);
  GridRow(gridD, ['Virkningsgrad (V_in,max / V_in,min)', F2(R.Eff * 100, '0.0') + ' % / ' +
    F2(R.EffMin * 100, '0.0') + ' %']);
  GridRow(gridD, ['Maks. I_out (termisk, V_in,max)', Eng(R.IOutMaxThermal, 'A')]);
  { fælles worst-case: T_A = T_max og V_in,max + V-tolerance }
  IW := I;
  IW.TAmb := FGlobalWC.TMax;
  IW.VInMax := I.VInMax * (1 + FGlobalWC.VTolPct / 100);
  RW := AnalyzeLDO(IW);
  if RW.OK then
    GridRow(gridD, [Format('Worst-case T_J (T_A = %s °C, V_in,max +%s %%)', [F2(FGlobalWC.TMax, '0.#'),
      F2(FGlobalWC.VTolPct, '0.##')]), F2(RW.TJ, '0.0') + ' °C' + OkTxt(RW.TJ <= I.TJMax, '  OK',
      '  FOR HØJ')]);
  if I.UsePreR then
  begin
    if IsNan(R.RPre) then
      GridRow(gridD, ['Formodstand', 'ikke mulig (ingen dropout-margin)'])
    else
    begin
      GridRow(gridD, ['R908 (maks. ' + Eng(R.RPreMax, 'Ω') + ')', Eng(R.RPre, 'Ω') +
        Format('  (P = %s)', [Eng(R.PRPre, 'W')])]);
      GridRow(gridD, ['LDO-tab / T_J med R908', Eng(R.PLDOWithR, 'W') + ' / ' +
        F2(R.TJWithR, '0.0') + ' °C']);
    end;
  end;
  SetSeriesData(sDTj, R.IOutSweep, R.TJSweep);
  if I.UsePreR then SetSeriesData(sDTjR, R.IOutSweep, R.TJSweepR);
  HLine(sDTjMax, 0, R.IOutSweep[High(R.IOutSweep)], I.TJMax);
  if I.UsePreR and not IsNan(R.TJWithR) then sDNow.AddXY(I.IOut, R.TJWithR)
  else sDNow.AddXY(I.IOut, R.TJ);
end;

{ ================================================================ eksport }

procedure TMod9Frame.BuildSpice(N: TSpiceNetlist);
begin
  N.Comment(ModuleTitle);
  case FPages.ActivePageIndex of
    1: SpiceMag(N);
    2: if FOscPages.ActivePageIndex = 0 then SpicePierce(N) else Spice555(N);
    3: SpiceZener(N);
  else
    SpiceMOS(N);
  end;
end;

procedure TMod9Frame.SpiceMOS(N: TSpiceNetlist);
var
  I: TMOSInput;
  Cgd, Cgs, Kp, TStop, TP: Double;
begin
  if not FM.OK then
  begin
    N.Comment('MOSFET: ugyldige indtastninger - udeladt');
    Exit;
  end;
  I := FMIn;
  { konstant C_gd = Q_gd/V_DS giver nøjagtig Q_gd under plateauet;
    C_gs + C_gd = Q_gs/V_gp; K_p sætter plateauet ved I_D (ngspice/LTspice VDMOS:
    I_D = K_p/2·(V_GS - V_th)²) }
  Cgd := I.Qgd / I.VDS;
  Cgs := Max(I.Qgs / I.Vgp - Cgd, 1e-13);
  Kp := 2 * I.ID / Sqr(I.Vgp - I.Vth);
  TP := 1 / I.FSw * I.Duty;
  N.Comment('MOSFET-switchtrin med klampet induktiv last (konstant I_D og friløbsdiode).');
  N.Comment(Format('Motor: t_d(on) = %s, t_ri = %s, t_fv = %s; t_rv = %s, t_fi = %s.',
    [FormatEng(FM.TdOn, 's'), FormatEng(FM.TRi, 's'), FormatEng(FM.TFv, 's'),
    FormatEng(FM.TRv, 's'), FormatEng(FM.TFi, 's')]));
  N.Comment('Konstante kapaciteter: plateau og koblingstider passer; Q_g over plateauet ' +
    '(C3) modelleres ikke.');
  N.Line('VBUS bus 0 DC ' + FloatToStrDot(I.VDS, 9));
  N.Line('ILOAD bus d DC ' + FloatToStrDot(I.ID, 9));
  N.Line('DFW d bus DFREE');
  N.Line(Format('VDRV drv 0 PULSE(0 %s 0 1n 1n %s %s)', [FloatToStrDot(I.VDrv, 6),
    FormatSpice(TP), FormatSpice(1 / I.FSw)]));
  N.Resistor('RDRV', 'drv', 'g1', Max(I.RDrv, 1e-3), 'driverens R_out');
  N.Resistor('R901', 'g1', 'g', Max(I.RGExt, 1e-3), 'R_g,ext');
  N.Line('M901 d g 0 QSW');
  N.ModelLine(Format('.model QSW VDMOS(Vto=%s Kp=%s Rd=%s Rg=%s Cgs=%s Cgdmax=%s Cgdmin=%s a=1 ' +
    'Cjo=1p)', [FloatToStrDot(I.Vth, 6), FormatSpice(Kp), FormatSpice(I.RDS25),
    FormatSpice(Max(I.RGInt, 1e-3)), FormatSpice(Cgs), FormatSpice(Cgd), FormatSpice(Cgd)]));
  N.ModelLine('.model DFREE D(Is=1e-12 Rs=1m Cjo=10p Tt=0)');
  TStop := Min(1 / I.FSw, TP + 3 * (FM.TdOff + FM.TOff) + 50e-9);
  N.AnalysisLine(Format('.tran %s %s 0 %s', [FormatSpice(TStop / 4000), FormatSpice(TStop),
    FormatSpice(TStop / 4000)]));
  N.Probe('V(g) V(d) I(ILOAD)');
end;

procedure TMod9Frame.SpiceMag(N: TSpiceNetlist);
var
  V, TStop: Double;
begin
  if not FL.OK then
  begin
    N.Comment('Spole: ugyldige indtastninger - udeladt');
    Exit;
  end;
  { strømramp: V/L-hældning til I_pk; V vælges så I_pk nås på 10 µs }
  V := FL.LActual * FLIn.IPk / 10e-6;
  TStop := 15e-6;
  N.Comment(Format('Spole L901: N = %d, L = %s, R_dc = %s. Lineær model (mætning ikke ' +
    'modelleret).', [FL.N, FormatEng(FL.LActual, 'H'), FormatEng(FL.Rdc, 'Ω')]));
  N.Comment(Format('Med V = %s V nås I_pk = %s A efter ca. 10 µs; B_pk = %s T.',
    [FloatToStrDot(V, 5), FloatToStrDot(FLIn.IPk, 5), FloatToStrDot(FL.BPk, 4)]));
  N.Line(Format('VTEST in 0 PULSE(0 %s 0 1n 1n %s %s)', [FloatToStrDot(V, 6),
    FormatSpice(10e-6), FormatSpice(40e-6)]));
  N.Resistor('RDC', 'in', 'l', Max(FL.Rdc, 1e-6), 'viklingens R_dc');
  N.Inductor('L901', 'l', '0', FL.LActual, Format('%d vdg.', [FL.N]));
  N.AnalysisLine(Format('.tran %s %s', [FormatSpice(TStop / 3000), FormatSpice(TStop)]));
  N.Probe('I(L901)');
end;

procedure TMod9Frame.SpicePierce(N: TSpiceNetlist);
var
  I: TPierceInput;
begin
  if not FP.OK then
  begin
    N.Comment('Pierce: ugyldige indtastninger - udeladt');
    Exit;
  end;
  I := FPIn;
  N.Comment('Pierce-oscillatorens negative modstand set fra krystallet (småsignal, .ac).');
  N.Comment('Krystallets motionelle gren erstattes af en 1 A AC-strømkilde mellem xin og xout;');
  N.Comment(Format('Re(V(xout,xin)) = R_neg. Motor: R_neg = %s Ω ved %s Hz.',
    [FloatToStrDot(FP.RNeg, 6), FloatToStrDot(I.F, 8)]));
  N.Line('IAC xout xin AC 1');
  N.Line(Format('GINV xout 0 xin 0 %s', [FormatSpice(I.Gm)]));
  N.Capacitor('C901', 'xin', '0', FP.C1, 'C_L1 (XIN)');
  N.Capacitor('C902', 'xout', '0', FP.C2, 'C_L2 (XOUT)');
  N.Capacitor('C0', 'xin', 'xout', I.C0 + I.CStray, 'C0 + C_stray');
  N.Resistor('RBIAS', 'xin', 'xout', 1e9, 'inverterens bias-modstand');
  N.AnalysisLine(Format('.ac lin 201 %s %s', [FormatSpice(I.F * 0.9), FormatSpice(I.F * 1.1)]));
  N.Probe('Re(V(xout,xin))');
end;

procedure TMod9Frame.Spice555(N: TSpiceNetlist);
var
  I: T555Input;
  Vcc, TStop: Double;
begin
  if not FT.OK then
  begin
    N.Comment('555: ugyldige indtastninger - udeladt');
    Exit;
  end;
  I := FTIn;
  Vcc := I.VCC;
  N.Comment('555 som adfærdsmodel: tærskel/trigger-komparatorerne og SR-latchen er en');
  N.Comment('spændingsstyret kontakt med hysterese (tænder ved 2/3 V_CC, slukker ved 1/3 V_CC).');
  N.Line('VCC vcc 0 DC ' + FloatToStrDot(Vcc, 6));
  N.ModelLine(Format('.model S555 SW(Ron=10 Roff=1G Vt=%s Vh=%s)', [FloatToStrDot(Vcc / 2, 8),
    FloatToStrDot(Vcc / 6, 8)]));
  N.ModelLine(Format('.model SOUT SW(Ron=1 Roff=1G Vt=%s Vh=%s)', [FloatToStrDot(Vcc / 2, 8),
    FloatToStrDot(Vcc / 6, 8)]));
  if I.Mode = tmAstable then
  begin
    N.Comment(Format('Astabil: motor f = %s Hz, duty = %s %%.', [FloatToStrDot(FT.Freq, 6),
      FloatToStrDot(FT.Duty * 100, 5)]));
    N.Resistor('R905', 'vcc', 'dis', FT.RA, 'R_A');
    N.Resistor('R906', 'dis', 'thr', FT.RB, 'R_B');
    if I.UseDiode then
    begin
      N.Line('D901 dis thr DCH');
      N.ModelLine(Format('.model DCH D(Is=1e-9 N=1 Rs=0.1)  ; V_f ≈ %s V ved mA',
        [FloatToStrDot(I.VF, 3)]));
    end;
    N.Capacitor('C903', 'thr', '0', FT.CE, 'timing-C');
    N.Comment('Afladningstransistor (ben 7) og udgang (ben 3, høj når kontakten er åben)');
    N.Line('SDIS dis 0 thr 0 S555');
    N.Line('SOUT out 0 thr 0 SOUT');
    N.Resistor('ROUT', 'vcc', 'out', 1e3, 'udgangens pull-up (adfærdsmodel)');
    N.Line(Format('.ic V(thr)=%s', [FloatToStrDot(Vcc / 3, 8)]));
    TStop := 3 * (FT.THigh + FT.TLow);
  end
  else
  begin
    N.Comment(Format('Monostabil: motor T = %s s. Trigger ved t = 0 starter pulsen.',
      [FloatToStrDot(FT.TPulse, 6)]));
    N.Comment('Latch: kontrolspænding y = 0,4 V_CC + 0,4 V(thr) - V_CC·u(V_CC/3 - V(trig))');
    N.Resistor('R905', 'vcc', 'thr', FT.RA, 'R');
    N.Capacitor('C903', 'thr', '0', FT.CE, 'timing-C');
    N.Line(Format('VTRIG trig 0 PULSE(%s 0 0 1n 1n %s %s)', [FloatToStrDot(Vcc, 6),
      FormatSpice(FT.TPulse / 100), FormatSpice(10 * FT.TPulse)]));
    N.Line(Format('BY y 0 V=%s+0.4*V(thr)-%s*u(%s-V(trig))', [FloatToStrDot(0.4 * Vcc, 8),
      FloatToStrDot(Vcc, 8), FloatToStrDot(Vcc / 3, 8)]));
    N.Line('SDIS thr 0 y 0 S555');
    N.Line('SOUT out 0 y 0 SOUT');
    N.Resistor('ROUT', 'vcc', 'out', 1e3, 'udgangens pull-up (adfærdsmodel)');
    N.Line('.ic V(thr)=0');
    TStop := 1.6 * FT.TPulse;
  end;
  N.AnalysisLine(Format('.tran %s %s 0 %s uic', [FormatSpice(TStop / 5000), FormatSpice(TStop),
    FormatSpice(TStop / 5000)]));
  N.Probe('V(thr) V(out)');
end;

procedure TMod9Frame.SpiceZener(N: TSpiceNetlist);
var
  I: TZenerInput;
  BV, RzS: Double;
begin
  if not FZ.OK then
  begin
    N.Comment('Zener: ugyldige indtastninger - udeladt');
    Exit;
  end;
  I := FZIn;
  { diodens gennembrud: V = BV + V_T·ln(I/IBV) + Rs·I. BV og Rs kalibreres, så
    V(I_ZT) = V_Z og dV/dI(I_ZT) = r_z (V_T = 25,865 mV ved 27 °C). }
  BV := I.VZ - I.RZ * I.IZT - 0.025865 * Ln(I.IZT / 1e-6);
  RzS := Max(I.RZ - 0.025865 / I.IZT, 1e-3);
  BV := BV + (I.RZ - RzS) * I.IZT;
  N.Comment('Zener-shuntregulator, .dc-sweep af V_in ved I_L,max (nominel V_Z).');
  N.Comment(Format('Kalibreret så V_Z = %s V ved I_ZT = %s og r_z = %s Ω. Motor ved V_in,max: ' +
    'V_out = %s V.', [FloatToStrDot(I.VZ, 6), FormatEng(I.IZT, 'A'), FloatToStrDot(I.RZ, 6),
    FloatToStrDot((I.VZ - I.RZ * I.IZT) + I.RZ * Max(0, ((I.VInMax - (I.VZ - I.RZ * I.IZT)) / FZ.Rs -
    I.ILMax) / (1 + I.RZ / FZ.Rs)), 6)]));
  N.Line('VIN in 0 DC ' + FloatToStrDot(I.VInMax, 6));
  N.Resistor('R907', 'in', 'out', FZ.Rs, 'formodstand R_s');
  N.Line('D902 0 out DZ');
  N.ModelLine(Format('.model DZ D(Is=1e-14 N=1 BV=%s IBV=1u Rs=%s)', [FloatToStrDot(BV, 8),
    FormatSpice(RzS)]));
  N.Line('ILOAD out 0 DC ' + FloatToStrDot(I.ILMax, 9));
  N.AnalysisLine(Format('.dc VIN %s %s %s', [FloatToStrDot(I.VInMin, 6),
    FloatToStrDot(I.VInMax, 6), FloatToStrDot((I.VInMax - I.VInMin) / 50, 6)]));
  N.Probe('V(out) I(VIN)');
end;

procedure TMod9Frame.BuildBOM(var L: TBOMList);
var
  Grp: string;
begin
  if FM.OK then
  begin
    Grp := 'MOSFET-trin';
    BOMAdd(L, 'Q901', 'N-MOSFET', Format('Q_g %s, R_DS(on) %s', [FormatEng(FMIn.Qg, 'C', 3),
      FormatEng(FMIn.RDS25, 'Ω', 3)]), 0, '', 'D2PAK/PQFN',
      Format('V_DS ≥ %s V, T_J = %s °C', [FloatToStrDot(1.25 * FMIn.VDS, 3),
      F2(FM.TJ, '0')]), Grp);
    BOMAdd(L, 'R901', 'Modstand', FormatEng(FMIn.RGExt, 'Ω', 3), FMIn.RGExt, '1%', '0603',
      'Gate-modstand R_g,ext', Grp);
  end;
  if FB.OK then
  begin
    Grp := 'BJT-switch';
    BOMAdd(L, 'Q902', 'NPN', Format('β_min %s', [FloatToStrDot(FBIn.BetaMin, 3)]), 0, '', 'SOT-23',
      Format('I_C = %s, V_CE(sat) = %s V', [FormatEng(FBIn.IC, 'A', 3),
      FloatToStrDot(FBIn.VCESat, 3)]), Grp);
    BOMAdd(L, 'R902', 'Modstand', FormatEng(FB.RBE, 'Ω', 4), FB.RBE, ESeriesNames[FBIn.Series],
      '0603', Format('Basismodstand, forced β %s', [FloatToStrDot(FBIn.BetaForced, 3)]), Grp);
    if FBIn.RBE > 0 then
      BOMAdd(L, 'R903', 'Modstand', FormatEng(FBIn.RBE, 'Ω', 3), FBIn.RBE, '5%', '0603',
        'Base-emitter pull-down', Grp);
  end;
  if FL.OK then
    BOMAdd(L, 'L901', 'Spole', FormatEng(FL.LActual, 'H', 4), FL.LActual, '', 'egenviklet',
      Format('%d vdg., l_g = %s mm, I_pk = %s A, B_pk = %s T, tråd Ø%s mm', [FL.N,
      F2(FL.Lg * 1e3, '0.000'), FloatToStrDot(FLIn.IPk, 3), F2(FL.BPk, '0.000'),
      F2(FL.DWire * 1e3, '0.00')]), 'Magnetik');
  if FP.OK then
  begin
    Grp := 'Krystaloscillator';
    BOMAdd(L, 'Y901', 'Krystal', FormatEng(FPIn.F, 'Hz', 6), FPIn.F, '', 'SMD',
      Format('C_L = %s, ESR ≤ %s Ω', [FormatEng(FPIn.CL, 'F', 3), FloatToStrDot(FPIn.ESR, 4)]), Grp);
    BOMAdd(L, 'C901', 'Kondensator', FormatEng(FP.C1, 'F', 3), FP.C1, ESeriesNames[FPIn.Series],
      '0402', 'C0G/NP0, lastkondensator XIN', Grp);
    BOMAdd(L, 'C902', 'Kondensator', FormatEng(FP.C2, 'F', 3), FP.C2, ESeriesNames[FPIn.Series],
      '0402', 'C0G/NP0, lastkondensator XOUT', Grp);
    if not FP.DLOK then
      BOMAdd(L, 'R904', 'Modstand', FormatEng(ENearest(FP.RExt, esE24), 'Ω', 3),
        ENearest(FP.RExt, esE24), 'E24', '0402', 'Seriemodstand R_ext (drive level)', Grp);
  end;
  if FT.OK then
  begin
    Grp := '555-timer';
    if FTIn.Kind = ttNE555 then
      BOMAdd(L, 'U901', 'IC', 'NE555', 0, '', 'SOIC-8', '555-timer (bipolar)', Grp)
    else
      BOMAdd(L, 'U901', 'IC', 'TLC555', 0, '', 'SOIC-8', '555-timer (CMOS)', Grp);
    BOMAdd(L, 'R905', 'Modstand', FormatEng(FT.RA, 'Ω', 4), FT.RA, ESeriesNames[FTIn.Series],
      '0603', OkTxt(FTIn.Mode = tmAstable, 'R_A', 'R (monostabil)'), Grp);
    if FTIn.Mode = tmAstable then
      BOMAdd(L, 'R906', 'Modstand', FormatEng(FT.RB, 'Ω', 4), FT.RB, ESeriesNames[FTIn.Series],
        '0603', 'R_B', Grp);
    BOMAdd(L, 'C903', 'Kondensator', FormatEng(FT.CE, 'F', 3), FT.CE, ESeriesNames[FTIn.Series],
      '0805', 'Timing-C, C0G eller film', Grp);
    BOMAdd(L, 'C904', 'Kondensator', '10 nF', 10e-9, 'E6', '0603', 'Afkobling af kontrolben 5', Grp);
    if (FTIn.Mode = tmAstable) and FTIn.UseDiode then
      BOMAdd(L, 'D901', 'Diode', '1N4148', 0, '', 'SOD-123', 'Bypass af R_B under opladning', Grp);
  end;
  if FZ.OK then
  begin
    Grp := 'Zener-regulator';
    BOMAdd(L, 'D902', 'Zenerdiode', FormatEng(FZIn.VZ, 'V', 3), FZIn.VZ, '', 'SOD-123',
      Format('P_Z ≥ %s', [FormatEng(FZ.PZ, 'W', 3)]), Grp);
    BOMAdd(L, 'R907', 'Modstand', FormatEng(FZ.Rs, 'Ω', 4), FZ.Rs, ESeriesNames[FZIn.Series],
      '1206', Format('Formodstand, P = %s', [FormatEng(FZ.PRs, 'W', 3)]), Grp);
  end;
  if FD.OK then
  begin
    Grp := 'LDO';
    BOMAdd(L, 'U902', 'LDO', FormatEng(FDIn.VOut, 'V', 3), FDIn.VOut, '', 'SOT-223',
      Format('I_out %s, V_DO ≤ %s V, P = %s', [FormatEng(FDIn.IOut, 'A', 3),
      FloatToStrDot(FDIn.VDO, 3), FormatEng(FD.P, 'W', 3)]), Grp);
    if FDIn.UsePreR and not IsNan(FD.RPre) then
      BOMAdd(L, 'R908', 'Modstand', FormatEng(FD.RPre, 'Ω', 4), FD.RPre, ESeriesNames[FDIn.Series],
        '2512', Format('Formodstand, P = %s', [FormatEng(FD.PRPre, 'W', 3)]), Grp);
  end;
end;

procedure TMod9Frame.BuildCHeader(H: TCHeaderWriter);
begin
  H.Section(ModuleTitle);
  if FM.OK then
  begin
    H.DefineFloat('EE_DISC_MOS_RG_EXT_OHM', FMIn.RGExt, 'R901');
    H.DefineFloat('EE_DISC_MOS_T_ON_S', FM.TOn);
    H.DefineFloat('EE_DISC_MOS_T_OFF_S', FM.TOff);
    H.DefineFloat('EE_DISC_MOS_DEADTIME_MIN_S', FM.TdOff + FM.TOff - FM.TdOn,
      'mindste dødtid i halvbro');
    H.DefineFloat('EE_DISC_MOS_P_TOTAL_W', FM.PTot);
    if not FM.Runaway then H.DefineFloat('EE_DISC_MOS_TJ_C', FM.TJ);
    H.DefineInt('EE_DISC_MOS_THERMAL_OK', Ord(not FM.OverTJ));
  end;
  if FB.OK then
  begin
    H.DefineFloat('EE_DISC_BJT_RB_OHM', FB.RBE, 'R902');
    H.DefineFloat('EE_DISC_BJT_IB_MIN_A', FB.IBMin);
  end;
  if FL.OK then
  begin
    H.DefineInt('EE_DISC_IND_TURNS', FL.N, 'L901');
    H.DefineFloat('EE_DISC_IND_L_H', FL.LActual);
    H.DefineFloat('EE_DISC_IND_GAP_M', FL.Lg);
    H.DefineFloat('EE_DISC_IND_BPK_T', FL.BPk);
    H.DefineFloat('EE_DISC_IND_I_SAT_A', FLIn.IPk * FLIn.BSat / FL.BPk, 'strøm ved B_sat');
  end;
  if FP.OK then
  begin
    H.DefineFloat('EE_DISC_XTAL_HZ', FPIn.F);
    H.DefineFloat('EE_DISC_XTAL_CL1_F', FP.C1, 'C901');
    H.DefineFloat('EE_DISC_XTAL_CL2_F', FP.C2, 'C902');
    H.DefineFloat('EE_DISC_XTAL_PULL_PPM', FP.PullPpm);
    H.DefineFloat('EE_DISC_XTAL_NEG_R_MARGIN', FP.Margin);
  end;
  if FT.OK then
  begin
    if FTIn.Mode = tmAstable then
    begin
      H.DefineFloat('EE_DISC_555_FREQ_HZ', FT.Freq);
      H.DefineFloat('EE_DISC_555_DUTY', FT.Duty);
    end
    else
      H.DefineFloat('EE_DISC_555_PULSE_S', FT.TPulse);
  end;
  if FZ.OK then
  begin
    H.DefineFloat('EE_DISC_ZENER_RS_OHM', FZ.Rs, 'R907');
    H.DefineFloat('EE_DISC_ZENER_VOUT_MIN_V', FZ.VOutMin);
    H.DefineFloat('EE_DISC_ZENER_VOUT_MAX_V', FZ.VOutMax);
  end;
  if FD.OK then
  begin
    H.DefineFloat('EE_DISC_LDO_P_W', FD.P);
    H.DefineFloat('EE_DISC_LDO_TJ_C', FD.TJ);
    H.DefineFloat('EE_DISC_LDO_IOUT_MAX_A', FD.IOutMaxThermal, 'termisk grænse');
  end;
end;

{ ============================================================ tilstand }

procedure TMod9Frame.SaveState(Obj: TJSONObject);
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
  Obj.Add('page_semi', FSemiPages.ActivePageIndex);
  Obj.Add('page_osc', FOscPages.ActivePageIndex);
  Obj.Add('page_reg', FRegPages.ActivePageIndex);
end;

procedure TMod9Frame.LoadState(Obj: TJSONObject);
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
    FSemiPages.ActivePageIndex := EnsureRange(JSONGetInt(Obj, 'page_semi', 0), 0, 1);
    FOscPages.ActivePageIndex := EnsureRange(JSONGetInt(Obj, 'page_osc', 0), 0, 1);
    FRegPages.ActivePageIndex := EnsureRange(JSONGetInt(Obj, 'page_reg', 0), 0, 1);
  finally
    FUpdating := False;
  end;
  UpdateVisibility;
  Recalculate;
end;

procedure TMod9Frame.ResetToDefaults;
var
  M: TMOSInput;
  B: TBJTInput;
  L: TMagInput;
  P: TPierceInput;
  T: T555Input;
  Z: TZenerInput;
  D: TLDOInput;
  SA: TSOAInput;

  function Ser(Def: TESeries): Integer;
  begin
    if FGlobalSeries = esExact then Result := Ord(Def) else Result := Ord(FGlobalSeries);
  end;

begin
  M := DefaultMOS; B := DefaultBJT; L := DefaultMag; P := DefaultPierce; T := Default555;
  Z := DefaultZener; D := DefaultLDO; SA := DefaultSOA;
  FUpdating := True;
  try
    edSVin.SetValue(SA.VIn); edSC.SetValue(SA.CLoad); cbSCtrl.ItemIndex := Ord(SA.Ctrl);
    edSTr.SetValue(SA.TRamp); edSIg.SetValue(SA.IGate); edSIlim.SetValue(SA.ILimit);
    edSTimer.SetValue(SA.TTimer); edSRds.SetValue(SA.RDSon); edSRp.SetValue(SA.RPath);
    cbSLoad.ItemIndex := Ord(SA.Load); edSRl.SetValue(SA.RLoad); edSIl.SetValue(SA.ILoad);
    edSPl.SetValue(SA.PLoad); edSUvlo.SetValue(SA.VUVLO); edSVds.SetValue(SA.SOAVds);
    edSI0.SetValue(SA.SOAI[0]); edSI1.SetValue(SA.SOAI[1]); edSI2.SetValue(SA.SOAI[2]);
    edSI3.SetValue(SA.SOAI[3]); edSI4.SetValue(SA.SOAI[4]); edSTjMax.SetValue(SA.TjMax);
    edSTc.SetValue(SA.TCase);
    edMVds.SetValue(M.VDS); edMId.SetValue(M.ID); edMD.SetValue(M.Duty); edMFsw.SetValue(M.FSw);
    edMVdrv.SetValue(M.VDrv); edMRdrv.SetValue(M.RDrv); edMRgx.SetValue(M.RGExt);
    edMTsw.SetValue(M.TSwTarget); edMVth.SetValue(M.Vth); edMVgp.SetValue(M.Vgp);
    edMQg.SetValue(M.Qg); edMVgsQ.SetValue(M.VGSQ); edMQgs.SetValue(M.Qgs);
    edMQgd.SetValue(M.Qgd); edMRgi.SetValue(M.RGInt); edMCoss.SetValue(M.Coss);
    edMRds.SetValue(M.RDS25); edMAlpha.SetValue(M.AlphaPct); edMRth.SetValue(M.RthJA);
    edMTa.SetValue(M.TAmb); edMTjMax.SetValue(M.TJMax);
    edBVmin.SetValue(B.VInMin); edBVmax.SetValue(B.VInMax); edBIc.SetValue(B.IC);
    edBBmin.SetValue(B.BetaMin); edBBf.SetValue(B.BetaForced); edBVbe.SetValue(B.VBESat);
    edBVce.SetValue(B.VCESat); edBRbe.SetValue(B.RBE); cbBSer.ItemIndex := Ser(B.Series);
    edLL.SetValue(L.L); edLIpk.SetValue(L.IPk); edLIrms.SetValue(L.IRms); edLF.SetValue(L.Freq);
    cbLMethod.ItemIndex := Ord(L.Method); edLAe.SetValue(L.Ae * 1e6); edLle.SetValue(L.le * 1e3);
    edLMu.SetValue(L.MuR); edLAL.SetValue(L.AL); edLBsat.SetValue(L.BSat);
    edLBfrac.SetValue(L.BMaxFrac * 100); edLG.SetValue(L.WinH * 1e3); edLAw.SetValue(L.Aw * 1e6);
    edLMLT.SetValue(L.MLT * 1e3); edLJ.SetValue(L.J / 1e6); edLT.SetValue(L.TWire);
    edPF.SetValue(P.F); edPCL.SetValue(P.CL); edPCs.SetValue(P.CStray); edPC0.SetValue(P.C0);
    edPCm.SetValue(P.Cm); edPESR.SetValue(P.ESR); edPGm.SetValue(P.Gm); edPRatio.SetValue(P.Ratio);
    edPVpp.SetValue(P.VPP); edPDL.SetValue(P.DLMax); cbPSer.ItemIndex := Ord(P.Series);
    cbTMode.ItemIndex := Ord(T.Mode); cbTKind.ItemIndex := Ord(T.Kind); edTVcc.SetValue(T.VCC);
    edTF.SetValue(T.FTarget); edTD.SetValue(T.DutyTarget); edTT.SetValue(T.TTarget);
    edTC.SetValue(T.C); chkTDiode.Checked := T.UseDiode; edTVf.SetValue(T.VF);
    cbTSer.ItemIndex := Ord(T.Series);
    edZVmin.SetValue(Z.VInMin); edZVmax.SetValue(Z.VInMax); edZVz.SetValue(Z.VZ);
    edZTol.SetValue(Z.TolPct); edZTC.SetValue(ZenerTCDefault); edZIzt.SetValue(Z.IZT); edZRz.SetValue(Z.RZ);
    edZIzMin.SetValue(Z.IZMin); edZILmin.SetValue(Z.ILMin); edZILmax.SetValue(Z.ILMax);
    edZPmax.SetValue(Z.PZMax); cbZSer.ItemIndex := Ser(Z.Series);
    edDVmin.SetValue(D.VInMin); edDVmax.SetValue(D.VInMax); edDVout.SetValue(D.VOut);
    edDIout.SetValue(D.IOut); edDIq.SetValue(D.IQ); edDVdo.SetValue(D.VDO);
    edDRth.SetValue(D.RthJA); edDTa.SetValue(D.TAmb); edDTjMax.SetValue(D.TJMax);
    chkDPre.Checked := D.UsePreR; cbDSer.ItemIndex := Ser(D.Series);
  finally
    FUpdating := False;
  end;
  UpdateVisibility;
  Recalculate;
end;

procedure TMod9Frame.SetGlobalWorstCase(const S: TWCSettings);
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
