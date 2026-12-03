{ ============================================================================
  EE-Suite Pro  -  uUI_ModuleBase.pas
  Fælles UI-infrastruktur for alle moduler:

  * TEEModuleFrame : basisklasse (TPanel) som hovedformularen kender.
                     Hvert modul overrider de virtuelle metoder for
                     JSON-tilstand, SPICE, BOM og C-header.
  * Layout-hjælpere : programmatisk opbygning af formular-rækker,
                     High-DPI skalering (Px), indtastningsfelter med
                     ingeniør-notation og validering.
  * Diagram-hjælpere: TChart med logaritmisk frekvensakse og SI-etiketter.
  ============================================================================ }
unit uUI_ModuleBase;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Controls, StdCtrls, ExtCtrls, Graphics, Forms, Grids,
  Spin, fpjson, LCLType, LCLIntf,
  TAGraph, TASeries, TATransformations, TAChartAxis, TAChartAxisUtils, TATypes, TALegend,
  TACustomSource,
  uCore_UnitParser, uCore_ESeries, uCore_Export, uCore_WorstCase;

type
  TStatusEvent = procedure(const Msg: string) of object;
  { Overførsel af data fra ét modul til et andet (fx Modul 7 -> Modul 1).
    Afsenderen ejer Data; modtageren må kun læse den. Returnerer True hvis
    målmodulet fandtes og tog imod data. }
  TModuleSendEvent = function(const TargetID: string; Data: TJSONObject): Boolean of object;

  { ---------------------------------------------------------------------- }
  TEEModuleFrame = class(TPanel)
  private
    FOnStatus: TStatusEvent;
    FOnSend: TModuleSendEvent;
  protected
    FGlobalSeries: TESeries;
    FGlobalWC: TWCSettings;
    procedure Status(const Msg: string);
    function SendToModule(const TargetID: string; Data: TJSONObject): Boolean;
  public
    constructor Create(AOwner: TComponent); override;
    function ModuleID: string; virtual;
    function ModuleTitle: string; virtual;
    { True hvis modulet har noget at eksportere }
    function SupportsSpice: Boolean; virtual;
    function SupportsBOM: Boolean; virtual;
    function SupportsCHeader: Boolean; virtual;
    procedure SaveState(Obj: TJSONObject); virtual;
    procedure LoadState(Obj: TJSONObject); virtual;
    procedure ResetToDefaults; virtual;
    procedure BuildSpice(N: TSpiceNetlist); virtual;
    procedure BuildBOM(var L: TBOMList); virtual;
    procedure BuildCHeader(H: TCHeaderWriter); virtual;
    procedure SetGlobalESeries(S: TESeries); virtual;
    { fælles worst-case-indstillinger (tolerancer, TK, temperaturområde) }
    procedure SetGlobalWorstCase(const S: TWCSettings); virtual;
    { data fra et andet modul; standard: ignoreres (False) }
    function ReceiveData(Data: TJSONObject): Boolean; virtual;
    property OnStatus: TStatusEvent read FOnStatus write FOnStatus;
    property OnSend: TModuleSendEvent read FOnSend write FOnSend;
  end;

  { Indtastningsfelt med ingeniør-notation }
  TEngEdit = class(TEdit)
  private
    FUnitStr: string;
    FValid: Boolean;
    FDefault: Double;
    FPlain: Boolean;
    procedure DoValidate;
  protected
    procedure Change; override;
  public
    constructor Create(AOwner: TComponent); override;
    function Value: Double;
    function TryValue(out V: Double): Boolean;
    procedure SetValue(const V: Double);
    property UnitStr: string read FUnitStr write FUnitStr;
    property Valid: Boolean read FValid;
    { True: SetValue skriver et almindeligt decimaltal (f.eks. 0.3) i stedet
      for SI-præfiks (300m) – til felter med enhed mm/mil/µm }
    property Plain: Boolean read FPlain write FPlain;
  end;

{ High-DPI: skalerer 96-dpi designmål til skærmens DPI }
function Px(V: Integer): Integer;

{ Layout: placerer kontrol nederst i en alTop-stak }
procedure StackTop(C: TControl; AParent: TWinControl; AHeight: Integer = 0);
{ Venstre indtastningskolonne: TScrollBox (alLeft) med et indre panel af fast
  bredde. Den faste bredde forhindrer en layout-løkke, hvor et lodret
  scrollbar ændrer klientbredden, ombrydningen af tekster og dermed højden
  (som igen skjuler/viser scrollbaren). Returnerer det indre panel. }
function MakeScrollColumn(AOwner: TComponent; AParent: TWinControl; AWidth: Integer;
  out Box: TScrollBox): TPanel;
{ Genopretter rækkefølgen af alTop-stablede kontroller (oprettelsesorden)
  i alle grupper og paneler under ARoot. Når en skjult alTop-række vises igen, kan LCL
  ellers placere den under efterfølgende rækker. }
procedure RestackGroups(ARoot: TWinControl);
function MakeGroup(AParent: TWinControl; const ACaption: string): TGroupBox;
function MakeRow(AParent: TWinControl; const ACaption: string; LabelWidth: Integer = 150): TPanel;
function MakeEngEdit(AParent: TWinControl; const ACaption, UnitStr: string;
  const V: Double; OnChange: TNotifyEvent): TEngEdit;
function MakeCombo(AParent: TWinControl; const ACaption: string; const Items: array of string;
  Index: Integer; OnChange: TNotifyEvent): TComboBox;
function MakeSpin(AParent: TWinControl; const ACaption: string; AMin, AMax, AValue: Integer;
  OnChange: TNotifyEvent): TSpinEdit;
function MakeCheck(AParent: TWinControl; const ACaption: string; Checked: Boolean;
  OnChange: TNotifyEvent): TCheckBox;
function MakeButton(AParent: TWinControl; const ACaption: string; OnClick: TNotifyEvent;
  AAlign: TAlign = alTop): TButton;
function MakeInfoLabel(AParent: TWinControl; const AText: string): TLabel;
function ESeriesItems(IncludeExact: Boolean): TStringArray;

{ Diagrammer }
function MakeChart(AOwner: TComponent; AParent: TWinControl; const ATitle, XTitle,
  YTitle: string; LogX: Boolean): TChart;
{ Logaritmisk venstre akse med SI-etiketter (alle Y-værdier skal være > 0) }
procedure MakeLogY(AChart: TChart; const UnitStr: string);
{ Skifter etiketterne på en logaritmisk X-akse (standard: SI-præfiks + 'Hz').
  Plain = True giver rene tal (til forholdstal uden enhed). }
procedure SetLogXLabels(AChart: TChart; const UnitStr: string; Plain: Boolean);
function AddLine(AChart: TChart; const ATitle: string; AColor: TColor; AWidth: Integer = 2;
  AStyle: TPenStyle = psSolid; InLegend: Boolean = True): TLineSeries;
function AddPoints(AChart: TChart; const ATitle: string; AColor: TColor;
  AStyle: TSeriesPointerStyle): TLineSeries;
procedure SetSeriesData(S: TLineSeries; const X, Y: array of Double; YScale: Double = 1.0);
procedure ClearChartSeries(AChart: TChart);

type
  { Hjælpeklasse til log-akse etiketter (SI-præfiks) }
  TAxisLabeler = class(TComponent)
  public
    UnitStr: string;
    Plain: Boolean;
    procedure GetMarkText(Sender: TObject; var AText: String; AMark: Double);
  end;

const
  clIdeal = TColor($00C06000);      { blå }
  clReal = TColor($002020D0);       { rød }
  clMC = TColor($00C8C8C8);         { lysegrå }
  clEnvelope = TColor($000080FF);   { orange }
  clInvalid = TColor($00D0D0FF);    { lys rød baggrund }

implementation

{ ========================================================== TEEModule == }

constructor TEEModuleFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  Caption := '';
  FGlobalSeries := esE96;
  FGlobalWC := DefaultWCSettings;
end;

procedure TEEModuleFrame.Status(const Msg: string);
begin
  if Assigned(FOnStatus) then FOnStatus(Msg);
end;

function TEEModuleFrame.SendToModule(const TargetID: string; Data: TJSONObject): Boolean;
begin
  Result := Assigned(FOnSend) and FOnSend(TargetID, Data);
end;

function TEEModuleFrame.ReceiveData(Data: TJSONObject): Boolean;
begin
  Result := False;
end;

function TEEModuleFrame.ModuleID: string;
begin
  Result := ClassName;
end;

function TEEModuleFrame.ModuleTitle: string;
begin
  Result := ClassName;
end;

function TEEModuleFrame.SupportsSpice: Boolean;
begin
  Result := False;
end;

function TEEModuleFrame.SupportsBOM: Boolean;
begin
  Result := False;
end;

function TEEModuleFrame.SupportsCHeader: Boolean;
begin
  Result := False;
end;

procedure TEEModuleFrame.SaveState(Obj: TJSONObject);
begin
  Obj.Add('module', ModuleID);
end;

procedure TEEModuleFrame.LoadState(Obj: TJSONObject);
begin
  { Basisklassen har ingen tilstand ud over modul-ID }
  if Obj = nil then Exit;
end;

procedure TEEModuleFrame.ResetToDefaults;
begin
  { Basisklassen har ingen tilstand at nulstille }
end;

procedure TEEModuleFrame.BuildSpice(N: TSpiceNetlist);
begin
  N.Comment(ModuleTitle + ': ingen SPICE-data');
end;

procedure TEEModuleFrame.BuildBOM(var L: TBOMList);
begin
  { Modulet bidrager ikke med komponenter }
  if Length(L) < 0 then ;
end;

procedure TEEModuleFrame.BuildCHeader(H: TCHeaderWriter);
begin
  H.Section(ModuleTitle);
  H.RawLine('/* (ingen konstanter fra dette modul) */');
end;

procedure TEEModuleFrame.SetGlobalESeries(S: TESeries);
begin
  FGlobalSeries := S;
end;

procedure TEEModuleFrame.SetGlobalWorstCase(const S: TWCSettings);
begin
  FGlobalWC := S;
end;

{ ============================================================ TEngEdit == }

constructor TEngEdit.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FValid := True;
  FDefault := 0;
end;

procedure TEngEdit.DoValidate;
var
  V: Double;
  E: string;
begin
  FValid := ParseEngEx(Text, V, E);
  if FValid then
  begin
    Color := clDefault;
    Hint := FormatEng(V, FUnitStr, 6);
  end
  else
  begin
    Color := clInvalid;
    Hint := 'Ugyldig værdi: ' + E;
  end;
  ShowHint := True;
end;

procedure TEngEdit.Change;
begin
  DoValidate;
  inherited Change;
end;

function TEngEdit.TryValue(out V: Double): Boolean;
begin
  Result := ParseEng(Text, V);
end;

function TEngEdit.Value: Double;
begin
  if not ParseEng(Text, Result) then
    Result := FDefault;
end;

procedure TEngEdit.SetValue(const V: Double);
var
  S: string;
begin
  FDefault := V;
  if FPlain then
  begin
    Text := FloatToStrDot(V, 6);
    DoValidate;
    Exit;
  end;
  S := FormatEng(V, '', 6);
  S := StringReplace(S, ' ', '', [rfReplaceAll]);
  S := StringReplace(S, #$C2#$B5, 'u', [rfReplaceAll]);
  Text := S;
  DoValidate;
end;

{ ============================================================== Layout == }

function Px(V: Integer): Integer;
begin
  Result := MulDiv(V, Screen.PixelsPerInch, 96);
end;

procedure StackTop(C: TControl; AParent: TWinControl; AHeight: Integer);
var
  i, MaxB: Integer;
begin
  MaxB := 0;
  for i := 0 to AParent.ControlCount - 1 do
    MaxB := Max(MaxB, AParent.Controls[i].Top + AParent.Controls[i].Height);
  C.Top := MaxB + 1;
  if AHeight > 0 then C.Height := AHeight;
  C.Align := alTop;
  C.Parent := AParent;
end;

function MakeScrollColumn(AOwner: TComponent; AParent: TWinControl; AWidth: Integer;
  out Box: TScrollBox): TPanel;
var
  W: Integer;
begin
  Box := TScrollBox.Create(AOwner);
  Box.Parent := AParent;
  Box.Align := alLeft;
  Box.Width := AWidth;
  Box.HorzScrollBar.Visible := False;
  Box.VertScrollBar.Tracking := True;
  Box.BorderStyle := bsNone;
  W := AWidth - Px(24);       { plads til scrollbaren }
  Result := TPanel.Create(AOwner);
  Result.Parent := Box;
  Result.BevelOuter := bvNone;
  Result.Caption := '';
  Result.Left := 0;
  Result.Top := 0;
  Result.Constraints.MinWidth := W;
  Result.Constraints.MaxWidth := W;
  Result.Width := W;
  Result.AutoSize := True;
end;

procedure RestackGroups(ARoot: TWinControl);
var
  i, Y: Integer;
  C: TControl;
begin
  if (ARoot is TGroupBox) or (ARoot is TPanel) then
  begin
    ARoot.DisableAlign;
    try
      Y := 0;
      for i := 0 to ARoot.ControlCount - 1 do
      begin
        C := ARoot.Controls[i];
        if C.Align = alTop then
        begin
          C.Top := Y;
          Inc(Y, C.Height + 1);
        end;
      end;
    finally
      ARoot.EnableAlign;
    end;
  end;
  for i := 0 to ARoot.ControlCount - 1 do
    if ARoot.Controls[i] is TWinControl then
      RestackGroups(TWinControl(ARoot.Controls[i]));
end;

function MakeGroup(AParent: TWinControl; const ACaption: string): TGroupBox;
begin
  Result := TGroupBox.Create(AParent);
  Result.Caption := ACaption;
  Result.AutoSize := True;
  Result.BorderSpacing.Around := Px(4);
  Result.ChildSizing.TopBottomSpacing := Px(2);
  StackTop(Result, AParent);
end;

function MakeRow(AParent: TWinControl; const ACaption: string; LabelWidth: Integer): TPanel;
var
  L: TLabel;
begin
  Result := TPanel.Create(AParent);
  Result.BevelOuter := bvNone;
  Result.Caption := '';
  StackTop(Result, AParent, Px(28));
  Result.BorderSpacing.Left := Px(4);
  Result.BorderSpacing.Right := Px(4);
  L := TLabel.Create(Result);
  L.Parent := Result;
  L.Align := alLeft;
  L.Width := Px(LabelWidth);
  L.AutoSize := False;
  L.Layout := tlCenter;
  L.Caption := ACaption;
end;

function MakeEngEdit(AParent: TWinControl; const ACaption, UnitStr: string;
  const V: Double; OnChange: TNotifyEvent): TEngEdit;
var
  Row: TPanel;
  U: TLabel;
begin
  Row := MakeRow(AParent, ACaption);
  U := TLabel.Create(Row);
  U.Parent := Row;
  U.Align := alRight;
  U.AutoSize := False;
  U.Width := Px(44);
  U.Layout := tlCenter;
  U.Caption := ' ' + UnitStr;
  Result := TEngEdit.Create(Row);
  Result.Parent := Row;
  Result.Align := alClient;
  Result.BorderSpacing.Top := Px(2);
  Result.BorderSpacing.Bottom := Px(2);
  Result.UnitStr := UnitStr;
  Result.SetValue(V);
  Result.OnChange := OnChange;
end;

function MakeCombo(AParent: TWinControl; const ACaption: string; const Items: array of string;
  Index: Integer; OnChange: TNotifyEvent): TComboBox;
var
  Row: TPanel;
  i: Integer;
begin
  Row := MakeRow(AParent, ACaption);
  Result := TComboBox.Create(Row);
  Result.Parent := Row;
  Result.Align := alClient;
  Result.Style := csDropDownList;
  Result.BorderSpacing.Top := Px(2);
  for i := 0 to High(Items) do Result.Items.Add(Items[i]);
  if (Index >= 0) and (Index < Result.Items.Count) then Result.ItemIndex := Index;
  Result.OnChange := OnChange;
end;

function MakeSpin(AParent: TWinControl; const ACaption: string; AMin, AMax, AValue: Integer;
  OnChange: TNotifyEvent): TSpinEdit;
var
  Row: TPanel;
begin
  Row := MakeRow(AParent, ACaption);
  Result := TSpinEdit.Create(Row);
  Result.Parent := Row;
  Result.Align := alClient;
  Result.BorderSpacing.Top := Px(2);
  Result.BorderSpacing.Bottom := Px(2);
  Result.MinValue := AMin;
  Result.MaxValue := AMax;
  Result.Value := AValue;
  Result.OnChange := OnChange;
end;

function MakeCheck(AParent: TWinControl; const ACaption: string; Checked: Boolean;
  OnChange: TNotifyEvent): TCheckBox;
begin
  Result := TCheckBox.Create(AParent);
  Result.Caption := ACaption;
  Result.Checked := Checked;
  Result.BorderSpacing.Left := Px(8);
  StackTop(Result, AParent, Px(24));
  Result.OnChange := OnChange;
end;

function MakeButton(AParent: TWinControl; const ACaption: string; OnClick: TNotifyEvent;
  AAlign: TAlign): TButton;
begin
  Result := TButton.Create(AParent);
  Result.Caption := ACaption;
  Result.OnClick := OnClick;
  Result.BorderSpacing.Around := Px(4);
  if AAlign = alTop then
    StackTop(Result, AParent, Px(30))
  else
  begin
    Result.Parent := AParent;
    Result.Align := AAlign;
    Result.AutoSize := True;
  end;
end;

function MakeInfoLabel(AParent: TWinControl; const AText: string): TLabel;
begin
  Result := TLabel.Create(AParent);
  Result.ShowAccelChar := False;   { '&' vises som tegn, ikke som genvej }
  Result.WordWrap := True;
  Result.AutoSize := True;
  Result.Caption := AText;
  Result.BorderSpacing.Around := Px(6);
  Result.Font.Color := clGrayText;
  StackTop(Result, AParent);
end;

function ESeriesItems(IncludeExact: Boolean): TStringArray;
var
  S: TESeries;
  N: Integer;
begin
  Result := nil;
  N := 0;
  for S := Low(TESeries) to High(TESeries) do
  begin
    if (S = esExact) and not IncludeExact then Continue;
    SetLength(Result, N + 1);
    if S = esExact then
      Result[N] := ESeriesNames[S]
    else
      Result[N] := Format('%s (%s %%)', [ESeriesNames[S], FloatToStrDot(ESeriesTolerancePct[S], 2)]);
    Inc(N);
  end;
end;

{ ============================================================ Diagram == }

procedure TAxisLabeler.GetMarkText(Sender: TObject; var AText: String; AMark: Double);
var
  FS: TFormatSettings;
begin
  if Plain then
  begin
    FS := DefaultFormatSettings;
    FS.DecimalSeparator := '.';
    AText := FloatToStrF(AMark, ffGeneral, 4, 0, FS);
    if UnitStr <> '' then AText := AText + ' ' + UnitStr;
  end
  else
    AText := FormatEng(AMark, UnitStr, 3);
end;

procedure SetLogXLabels(AChart: TChart; const UnitStr: string; Plain: Boolean);
var
  Lab: TAxisLabeler;
begin
  Lab := TAxisLabeler.Create(AChart);
  Lab.UnitStr := UnitStr;
  Lab.Plain := Plain;
  AChart.BottomAxis.OnGetMarkText := @Lab.GetMarkText;
end;

function MakeChart(AOwner: TComponent; AParent: TWinControl; const ATitle, XTitle,
  YTitle: string; LogX: Boolean): TChart;
var
  T: TChartAxisTransformations;
  L: TLogarithmAxisTransform;
  Lab: TAxisLabeler;
begin
  Result := TChart.Create(AOwner);
  Result.Parent := AParent;
  Result.Align := alClient;
  { Eksplicitte RGB-farver: systemfarver (clWindow) tegnes ikke korrekt af
    TAChart på alle widgetsets }
  Result.Color := clWhite;
  Result.BackColor := clWhite;
  Result.Title.Text.Text := ATitle;
  Result.Title.Visible := ATitle <> '';
  Result.Title.Font.Style := [fsBold];
  Result.BottomAxis.Title.Caption := XTitle;
  Result.BottomAxis.Title.Visible := True;
  Result.LeftAxis.Title.Caption := YTitle;
  Result.LeftAxis.Title.Visible := True;
  Result.BottomAxis.Grid.Color := TColor($E0E0E0);
  Result.LeftAxis.Grid.Color := TColor($E0E0E0);
  Result.BottomAxis.Grid.Style := psSolid;
  Result.LeftAxis.Grid.Style := psSolid;
  Result.Legend.Visible := True;
  Result.Legend.UseSidebar := False;
  Result.Legend.Alignment := laTopRight;
  Result.Legend.Frame.Color := clSilver;
  if LogX then
  begin
    T := TChartAxisTransformations.Create(Result);
    L := TLogarithmAxisTransform.Create(T);
    L.Transformations := T;
    L.Base := 10;
    Result.BottomAxis.Transformations := T;
    Result.BottomAxis.Intervals.Options := [aipGraphCoords, aipUseCount, aipUseMinLength,
      aipUseNiceSteps];
    Result.BottomAxis.Intervals.NiceSteps := '1';
    Result.BottomAxis.Intervals.Count := 10;
    Result.BottomAxis.Intervals.Tolerance := 5;
    Lab := TAxisLabeler.Create(Result);
    Lab.UnitStr := 'Hz';
    Result.BottomAxis.OnGetMarkText := @Lab.GetMarkText;
  end;
end;

procedure MakeLogY(AChart: TChart; const UnitStr: string);
var
  T: TChartAxisTransformations;
  L: TLogarithmAxisTransform;
  Lab: TAxisLabeler;
begin
  T := TChartAxisTransformations.Create(AChart);
  L := TLogarithmAxisTransform.Create(T);
  L.Transformations := T;
  L.Base := 10;
  AChart.LeftAxis.Transformations := T;
  AChart.LeftAxis.Intervals.Options := [aipGraphCoords, aipUseCount, aipUseMinLength,
    aipUseNiceSteps];
  AChart.LeftAxis.Intervals.NiceSteps := '1';
  AChart.LeftAxis.Intervals.Count := 8;
  AChart.LeftAxis.Intervals.Tolerance := 5;
  Lab := TAxisLabeler.Create(AChart);
  Lab.UnitStr := UnitStr;
  AChart.LeftAxis.OnGetMarkText := @Lab.GetMarkText;
end;

function AddLine(AChart: TChart; const ATitle: string; AColor: TColor; AWidth: Integer;
  AStyle: TPenStyle; InLegend: Boolean): TLineSeries;
begin
  Result := TLineSeries.Create(AChart);
  Result.Title := ATitle;
  Result.SeriesColor := AColor;
  Result.LinePen.Width := Px(AWidth);
  Result.LinePen.Style := AStyle;
  Result.Legend.Visible := InLegend;
  { Serien skal eksplicit knyttes til akserne for at akse-transformationer
    (logaritmisk frekvensakse) anvendes }
  Result.AxisIndexX := AChart.BottomAxis.Index;
  Result.AxisIndexY := AChart.LeftAxis.Index;
  AChart.AddSeries(Result);
end;

function AddPoints(AChart: TChart; const ATitle: string; AColor: TColor;
  AStyle: TSeriesPointerStyle): TLineSeries;
begin
  Result := TLineSeries.Create(AChart);
  Result.Title := ATitle;
  Result.LineType := ltNone;
  Result.ShowPoints := True;
  Result.Pointer.Style := AStyle;
  Result.Pointer.HorizSize := Px(5);
  Result.Pointer.VertSize := Px(5);
  Result.Pointer.Pen.Color := AColor;
  Result.Pointer.Pen.Width := Px(2);
  Result.Pointer.Brush.Style := bsClear;
  Result.SeriesColor := AColor;
  Result.AxisIndexX := AChart.BottomAxis.Index;
  Result.AxisIndexY := AChart.LeftAxis.Index;
  AChart.AddSeries(Result);
end;

procedure SetSeriesData(S: TLineSeries; const X, Y: array of Double; YScale: Double);
var
  i, N: Integer;
begin
  S.BeginUpdate;
  try
    S.Clear;
    N := Min(Length(X), Length(Y));
    for i := 0 to N - 1 do
      if not (IsNan(Y[i]) or IsInfinite(Y[i]) or IsNan(X[i])) then
        S.AddXY(X[i], Y[i] * YScale);
  finally
    S.EndUpdate;
  end;
end;

procedure ClearChartSeries(AChart: TChart);
begin
  while AChart.SeriesCount > 0 do
    AChart.Series[0].Free;
end;

end.
