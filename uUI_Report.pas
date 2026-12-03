{ ============================================================================
  EE-Suite Pro  -  uUI_Report.pas
  Designrapport pr. modul (Etape 17).

  Rapporten bygges generisk ud fra modulernes brugerflade, så den altid
  viser præcis det, brugeren ser:
  * Indtastninger: alle synlige rækker (tekst, værdi og enhed) pr. gruppe.
  * Resultater: alle synlige resultattabeller (TStringGrid) og tekstfelter.
  * Advarsler: rækker der begynder med Fejl/Advarsel/Bemærk eller indeholder
    "IKKE"/"Ustabil" samles også i et sammendrag forrest.
  * Grafer: alle synlige diagrammer tegnes som PNG og indlejres (base64).
  * Stykliste: modulets BOM-bidrag.
  Under-faner (TPageControl) bliver underafsnit. Resultatet er én selvstændig
  HTML-fil med udskrivningsvenlig CSS (Udskriv → Gem som PDF i browseren).
  ============================================================================ }
unit uUI_Report;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Forms, Controls, StdCtrls, ExtCtrls, ComCtrls, Grids, Spin,
  Graphics, CheckLst, Dialogs, LCLType, base64,
  TAGraph, TACustomSeries,
  uCore_UnitParser, uCore_Export, uUI_ModuleBase;

type
  TReportOptions = record
    Title: string;
    Author: string;
    Notes: string;
    ProjectFile: string;
    ESeriesName: string;
    WCSummary: string;
    IncludeCharts: Boolean;
    IncludeBOM: Boolean;
    IncludeInputs: Boolean;
    OpenAfter: Boolean;
  end;

  TModuleArray = array of TEEModuleFrame;

function DefaultReportOptions: TReportOptions;
{ Bygger hele rapporten som HTML }
function BuildReportHTML(const Mods: TModuleArray; const Opt: TReportOptions): string;
{ Dialog: vælg moduler og tekster. Active = aktivt modul (kan være nil).
  Returnerer False ved Annuller. }
function ShowReportDialog(const All: TModuleArray; Active: TEEModuleFrame;
  var Opt: TReportOptions; out Chosen: TModuleArray): Boolean;
function HtmlEsc(const S: string): string;

implementation

function HtmlEsc(const S: string): string;
var
  i: Integer;
begin
  Result := '';
  for i := 1 to Length(S) do
    case S[i] of
      '&': Result := Result + '&amp;';
      '<': Result := Result + '&lt;';
      '>': Result := Result + '&gt;';
      '"': Result := Result + '&quot;';
      #10: Result := Result + '<br>';
      #13: ;
    else
      Result := Result + S[i];
    end;
end;

function DefaultReportOptions: TReportOptions;
begin
  Result.Title := 'Designrapport';
  Result.Author := '';
  Result.Notes := '';
  Result.ProjectFile := '';
  Result.ESeriesName := '';
  Result.WCSummary := '';
  Result.IncludeCharts := True;
  Result.IncludeBOM := True;
  Result.IncludeInputs := True;
  Result.OpenAfter := True;
end;

{ ------------------------------------------------------------ hjælpere }

function CleanCaption(const S: string): string;
begin
  { '&&' i fanetekster er LCL's måde at vise '&' på }
  Result := StringReplace(S, '&&', #1, [rfReplaceAll]);
  Result := StringReplace(Result, '&', '', [rfReplaceAll]);
  Result := StringReplace(Result, #1, '&', [rfReplaceAll]);
  Result := Trim(Result);
end;

{ Modulerne markerer problemer med ord i versaler (IKKE OK, OVER T_J,max,
  TERMISK RUNAWAY, NEJ ...) eller med rækker, der begynder med Fejl/Advarsel/Bemærk. }
function IsWarningText(const S: string): Boolean;
const
  Words: array[0..12] of string = ('IKKE', 'RUNAWAY', 'OVER', 'UNDER', 'OVERSKREDET',
    'OVERSKRIDER', 'OVERSTYRER', 'NEJ', 'ADVARSEL', 'FEJL', 'OVERLAPPER', 'REGULERER', 'NÅR');
var
  L, W: string;
  i, k: Integer;
begin
  L := Trim(S);
  if (L = 'Fejl') or (Pos('Fejl:', L) = 1) or (L = 'Advarsel') or (Pos('Advarsel:', L) = 1) or
    (L = 'Bemærk') or (Pos('Bemærk:', L) = 1) or
    (Pos('ustabil', LowerCase(L)) > 0) or (Pos('overskrid', LowerCase(L)) > 0) then Exit(True);
  W := '';
  for i := 1 to Length(L) + 1 do
    if (i <= Length(L)) and ((L[i] in ['A'..'Z', 'a'..'z']) or (Ord(L[i]) >= 128)) then
      W := W + L[i]
    else
    begin
      if W <> '' then
        for k := 0 to High(Words) do
          if W = Words[k] then Exit(True);
      W := '';
    end;
  Result := False;
end;

{ alle forfædre op til (ikke med) Stop skal være synlige }
function ShownUpTo(C: TControl; Stop: TWinControl): Boolean;
begin
  while (C <> nil) and (C <> Stop) do
  begin
    if not C.Visible then Exit(False);
    C := C.Parent;
  end;
  Result := True;
end;

function ChartHasData(Ch: TChart): Boolean;
var
  i: Integer;
begin
  for i := 0 to Ch.SeriesCount - 1 do
    if Ch.Series[i].Active and (Ch.Series[i] is TChartSeries) and
      (TChartSeries(Ch.Series[i]).Count > 0) then Exit(True);
  Result := False;
end;

function ChartPNGBase64(Ch: TChart): string;
var
  Png: TPortableNetworkGraphic;
  MS: TMemoryStream;
  W, H: Integer;
  S: string;
begin
  W := 900;
  if (Ch.Width > 50) and (Ch.Height > 50) then
    H := EnsureRange(Round(W * Ch.Height / Ch.Width), 320, 620)
  else
    H := 430;
  Png := TPortableNetworkGraphic.Create;
  MS := TMemoryStream.Create;
  try
    Png.SetSize(W, H);
    Png.Canvas.Brush.Color := clWhite;
    Png.Canvas.FillRect(0, 0, W, H);
    Ch.PaintOnCanvas(Png.Canvas, Rect(0, 0, W, H));
    Png.SaveToStream(MS);
    SetLength(S, MS.Size);
    if MS.Size > 0 then Move(MS.Memory^, S[1], MS.Size);
    Result := EncodeStringBase64(S);
  finally
    MS.Free;
    Png.Free;
  end;
end;

type
  TReportBuilder = class
  private
    FOut: TStringList;
    FWarn: TStringList;
    FOpt: TReportOptions;
    FModTitle: string;
    FPath: string;
    FFig: Integer;
    { opsamling for én side }
    FInputs: string;
    FInGroup: string;
    FInRows: string;
    FResults: string;
    FCharts: string;
    FSubs: TList;
    procedure FlushGroup;
    procedure AddInput(const ACaption, AValue: string; Disabled: Boolean);
    function RowInput(P: TWinControl): Boolean;
    procedure AddGrid(G: TStringGrid);
    procedure AddChart(Ch: TChart);
    procedure Collect(C: TWinControl; Page: TWinControl);
    procedure EmitPage(Page: TWinControl; const ATitle: string; Level: Integer);
  public
    constructor Create(const Opt: TReportOptions);
    destructor Destroy; override;
    procedure AddModule(M: TEEModuleFrame; Index: Integer);
    function Finish(const Mods: TModuleArray): string;
  end;

constructor TReportBuilder.Create(const Opt: TReportOptions);
begin
  inherited Create;
  FOpt := Opt;
  FOut := TStringList.Create;
  FWarn := TStringList.Create;
  FSubs := TList.Create;
end;

destructor TReportBuilder.Destroy;
begin
  FOut.Free;
  FWarn.Free;
  FSubs.Free;
  inherited Destroy;
end;

procedure TReportBuilder.FlushGroup;
begin
  if FInRows <> '' then
  begin
    FInputs := FInputs + '<table class="inp">';
    if FInGroup <> '' then
      FInputs := FInputs + '<caption>' + HtmlEsc(FInGroup) + '</caption>';
    FInputs := FInputs + FInRows + '</table>' + LineEnding;
  end;
  FInRows := '';
end;

procedure TReportBuilder.AddInput(const ACaption, AValue: string; Disabled: Boolean);
var
  Cls: string;
begin
  if Disabled then Cls := ' class="dis" title="Låst (fælles indstilling eller ikke i brug)"'
  else Cls := '';
  FInRows := FInRows + '<tr' + Cls + '><th>' + HtmlEsc(ACaption) + '</th><td>' +
    HtmlEsc(AValue) + '</td></tr>';
end;

{ En række fra MakeRow: TLabel (alLeft) + indtastning (+ enhed alRight) }
function TReportBuilder.RowInput(P: TWinControl): Boolean;
var
  i: Integer;
  Cap, Val, Un: string;
  Ed: TControl;
  C: TControl;
begin
  Result := False;
  Cap := '';
  Un := '';
  Ed := nil;
  for i := 0 to P.ControlCount - 1 do
  begin
    C := P.Controls[i];
    if not C.Visible then Continue;
    if (C is TLabel) and (C.Align = alLeft) and (Cap = '') then Cap := TLabel(C).Caption
    else if (C is TLabel) and (C.Align = alRight) then Un := Trim(TLabel(C).Caption)
    else if (C is TCustomEdit) or (C is TComboBox) or (C is TCustomSpinEdit) or
      (C is TCustomFloatSpinEdit) then
      Ed := C;
  end;
  if (Ed = nil) or (Cap = '') then Exit;
  if Ed is TComboBox then Val := TComboBox(Ed).Text
  else if Ed is TCustomSpinEdit then Val := IntToStr(TCustomSpinEdit(Ed).Value)
  else if Ed is TCustomFloatSpinEdit then Val := FloatToStr(TCustomFloatSpinEdit(Ed).Value)
  else Val := TCustomEdit(Ed).Text;
  { ingeniørnotation med SI-præfiks (48n, 200k) vises som 48 nC, 200 kHz }
  if (Ed is TEngEdit) and TEngEdit(Ed).Valid and (Un = 'V/s') then
    Val := FloatToStrDot(TEngEdit(Ed).Value * 1e-6, 6) + ' V/µs'
  else if (Ed is TEngEdit) and TEngEdit(Ed).Valid and (Un <> '') and (Length(Trim(Val)) > 1) and
    (Trim(Val)[Length(Trim(Val))] in ['f', 'p', 'n', 'u', 'm', 'k', 'M', 'G', 'T', #$B5]) then
    Val := FormatEng(TEngEdit(Ed).Value, Un, 6)
  else if (Un <> '') and not (Ed is TComboBox) then Val := Val + ' ' + Un;
  if (Ed is TEngEdit) and not TEngEdit(Ed).Valid then Val := Val + '  (ugyldig værdi)';
  AddInput(Cap, Val, not Ed.Enabled);
  Result := True;
end;

procedure TReportBuilder.AddGrid(G: TStringGrid);
var
  r, c, NonEmpty: Integer;
  S, Row, Cell: string;
  Warn: Boolean;
begin
  S := '<table class="res">';
  NonEmpty := 0;
  for r := 0 to G.RowCount - 1 do
  begin
    Row := '';
    Warn := False;
    Cell := '';
    for c := 0 to G.ColCount - 1 do
      Cell := Cell + G.Cells[c, r];
    if Trim(Cell) = '' then Continue;
    for c := 0 to G.ColCount - 1 do
    begin
      if (G.ColWidths[c] <= 0) then Continue;
      if r < G.FixedRows then
        Row := Row + '<th>' + HtmlEsc(G.Cells[c, r]) + '</th>'
      else
      begin
        Row := Row + '<td>' + HtmlEsc(G.Cells[c, r]) + '</td>';
        if IsWarningText(G.Cells[c, r]) then Warn := True;
      end;
    end;
    if r >= G.FixedRows then Inc(NonEmpty);
    if Warn then
    begin
      S := S + '<tr class="warn">' + Row + '</tr>';
      Cell := '';
      for c := 0 to G.ColCount - 1 do
        if Trim(G.Cells[c, r]) <> '' then
        begin
          if Cell <> '' then Cell := Cell + ': ';
          Cell := Cell + Trim(G.Cells[c, r]);
        end;
      FWarn.Add('<li><b>' + HtmlEsc(FModTitle) + '</b> · ' + HtmlEsc(FPath) + ' – ' +
        HtmlEsc(Cell) + '</li>');
    end
    else
      S := S + '<tr>' + Row + '</tr>';
  end;
  S := S + '</table>' + LineEnding;
  if NonEmpty > 0 then FResults := FResults + S;
end;

procedure TReportBuilder.AddChart(Ch: TChart);
var
  T: string;
begin
  if not FOpt.IncludeCharts then Exit;
  if not ChartHasData(Ch) then Exit;
  Inc(FFig);
  T := Trim(Ch.Title.Text.Text);
  if T = '' then T := FPath;
  try
    FCharts := FCharts + '<figure><img alt="' + HtmlEsc(T) + '" src="data:image/png;base64,' +
      ChartPNGBase64(Ch) + '"><figcaption>Figur ' + IntToStr(FFig) + '. ' + HtmlEsc(T) +
      '</figcaption></figure>' + LineEnding;
  except
    on E: Exception do
      FCharts := FCharts + '<p class="note">Grafen "' + HtmlEsc(T) +
        '" kunne ikke tegnes: ' + HtmlEsc(E.Message) + '</p>';
  end;
end;

procedure TReportBuilder.Collect(C: TWinControl; Page: TWinControl);
var
  i: Integer;
  X: TControl;
  OldGroup: string;
begin
  for i := 0 to C.ControlCount - 1 do
  begin
    X := C.Controls[i];
    if not X.Visible then Continue;
    if X is TPageControl then
      FSubs.Add(X)
    else if X is TChart then
      AddChart(TChart(X))
    else if X is TStringGrid then
      AddGrid(TStringGrid(X))
    else if X is TMemo then
    begin
      if Trim(TMemo(X).Text) <> '' then
        FResults := FResults + '<pre>' + HtmlEsc(TrimRight(TMemo(X).Text)) + '</pre>' + LineEnding;
    end
    else if X is TCheckBox then
    begin
      if TCheckBox(X).Checked then AddInput(TCheckBox(X).Caption, 'Ja', not X.Enabled)
      else AddInput(TCheckBox(X).Caption, 'Nej', not X.Enabled);
    end
    else if X is TRadioGroup then
    begin
      if TRadioGroup(X).ItemIndex >= 0 then
        AddInput(TRadioGroup(X).Caption, TRadioGroup(X).Items[TRadioGroup(X).ItemIndex],
          not X.Enabled);
    end
    else if X is TGroupBox then
    begin
      FlushGroup;
      OldGroup := FInGroup;
      FInGroup := CleanCaption(TGroupBox(X).Caption);
      Collect(TGroupBox(X), Page);
      FlushGroup;
      FInGroup := OldGroup;
    end
    else if (X is TPanel) and RowInput(TPanel(X)) then
      { række håndteret }
    else if X is TWinControl then
      Collect(TWinControl(X), Page);
  end;
end;

procedure TReportBuilder.EmitPage(Page: TWinControl; const ATitle: string; Level: Integer);
var
  Subs: TList;
  i, p: Integer;
  PC: TPageControl;
  OldPath: string;
  H: string;
begin
  FInputs := '';
  FInRows := '';
  FInGroup := '';
  FResults := '';
  FCharts := '';
  Subs := FSubs;
  FSubs := TList.Create;
  OldPath := FPath;
  try
    if ATitle <> '' then
    begin
      if FPath = '' then FPath := ATitle else FPath := FPath + ' › ' + ATitle;
    end;
    Collect(Page, Page);
    FlushGroup;
    H := 'h' + IntToStr(EnsureRange(Level, 2, 5));
    if ATitle <> '' then
      FOut.Add('<' + H + '>' + HtmlEsc(ATitle) + '</' + H + '>');
    if FOpt.IncludeInputs and (FInputs <> '') then
      FOut.Add('<div class="blk"><div class="lbl">Indtastninger</div><div class="cols">' +
        FInputs + '</div></div>');
    if FResults <> '' then
      FOut.Add('<div class="blk"><div class="lbl">Resultater</div>' + FResults + '</div>');
    if FCharts <> '' then
      FOut.Add('<div class="blk"><div class="lbl">Grafer</div>' + FCharts + '</div>');
    for i := 0 to FSubs.Count - 1 do
    begin
      PC := TPageControl(FSubs[i]);
      for p := 0 to PC.PageCount - 1 do
        if PC.Pages[p].TabVisible then
          EmitPage(PC.Pages[p], CleanCaption(PC.Pages[p].Caption), Level + 1);
    end;
  finally
    FSubs.Free;
    FSubs := Subs;
    FPath := OldPath;
  end;
end;

procedure TReportBuilder.AddModule(M: TEEModuleFrame; Index: Integer);
var
  L: TBOMList;
  i: Integer;
  S: string;
begin
  FModTitle := M.ModuleTitle;
  FPath := '';
  FOut.Add('<section class="mod" id="m' + IntToStr(Index) + '"><h1>' + HtmlEsc(FModTitle) +
    '</h1>');
  EmitPage(M, '', 1);
  if FOpt.IncludeBOM then
  begin
    L := nil;
    try
      M.BuildBOM(L);
    except
      L := nil;
    end;
    if Length(L) > 0 then
    begin
      S := '<div class="blk"><div class="lbl">Stykliste (modulets bidrag)</div><table class="res">' +
        '<tr><th>Ref.</th><th>Type</th><th>Værdi</th><th>Tolerance</th><th>Hus</th>' +
        '<th>Beskrivelse</th><th>Gruppe</th></tr>';
      for i := 0 to High(L) do
        S := S + '<tr><td>' + HtmlEsc(L[i].RefDes) + '</td><td>' + HtmlEsc(L[i].Kind) +
          '</td><td>' + HtmlEsc(L[i].Value) + '</td><td>' + HtmlEsc(L[i].Tolerance) +
          '</td><td>' + HtmlEsc(L[i].Package) + '</td><td>' + HtmlEsc(L[i].Description) +
          '</td><td>' + HtmlEsc(L[i].Group) + '</td></tr>';
      FOut.Add(S + '</table></div>');
    end;
  end;
  FOut.Add('</section>');
end;

const
  ReportCSS =
    ':root{--fg:#1d2430;--mut:#5b6575;--line:#d5dbe3;--bg:#fff;--head:#f2f5f9;--acc:#1f5fa8;' +
    '--warn:#fff1e6;--warnb:#d9822b;--dis:#8a929e}' +
    '@media (prefers-color-scheme:dark){:root{--fg:#e3e7ee;--mut:#9aa4b2;--line:#3a4250;' +
    '--bg:#161a20;--head:#202631;--acc:#7fb0ff;--warn:#3a2a1c;--warnb:#e0a060;--dis:#7b8390}' +
    'figure img{background:#fff;border-radius:4px}}' +
    'body{font:15px/1.45 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;color:var(--fg);' +
    'background:var(--bg);margin:0 auto;max-width:1080px;padding:24px 16px 60px}' +
    'h1{font-size:1.55em;border-bottom:2px solid var(--acc);padding-bottom:4px;margin-top:1.6em}' +
    'h2{font-size:1.25em;margin-top:1.6em;color:var(--acc)}h3{font-size:1.08em;margin-top:1.3em}' +
    'h4,h5{font-size:1em;margin-top:1.1em}' +
    '.cover h1{border:none;font-size:2em;margin:0}.cover{border-bottom:2px solid var(--acc);' +
    'padding-bottom:12px;margin-bottom:18px}.meta{color:var(--mut)}' +
    'table{border-collapse:collapse;margin:6px 0 12px;font-size:.92em}' +
    'th,td{border:1px solid var(--line);padding:3px 8px;text-align:left;vertical-align:top}' +
    'table.res th{background:var(--head)}table.inp th{font-weight:normal;color:var(--mut);' +
    'width:55%}table.inp{width:100%}caption{text-align:left;font-weight:600;padding:4px 0}' +
    '.cols{display:grid;grid-template-columns:repeat(auto-fill,minmax(320px,1fr));gap:0 18px}' +
    '.lbl{font-size:.78em;letter-spacing:.06em;text-transform:uppercase;color:var(--mut);' +
    'margin:12px 0 2px}tr.warn td{background:var(--warn)}tr.dis td,tr.dis th{color:var(--dis)}' +
    '.warnbox{border-left:4px solid var(--warnb);background:var(--warn);padding:8px 14px;' +
    'border-radius:4px}.warnbox ul{margin:4px 0;padding-left:20px}' +
    'figure{margin:10px 0 16px}figure img{max-width:100%;height:auto;border:1px solid var(--line)}' +
    'figcaption{color:var(--mut);font-size:.88em}pre{background:var(--head);padding:8px;' +
    'overflow:auto;font-size:.85em}.note{color:var(--mut);font-size:.9em}' +
    'nav ol{columns:2}a{color:var(--acc)}' +
    '@media (max-width:640px){nav ol{columns:1}.cols{grid-template-columns:1fr}}' +
    '@media print{body{max-width:none;padding:0;font-size:11pt}section.mod{break-before:page}' +
    'table,figure{break-inside:avoid}nav{break-after:page}a{color:inherit;text-decoration:none}}';

function TReportBuilder.Finish(const Mods: TModuleArray): string;
var
  H: TStringList;
  i: Integer;
  PName: string;
begin
  H := TStringList.Create;
  try
    if FOpt.ProjectFile <> '' then PName := ExtractFileName(FOpt.ProjectFile)
    else PName := 'Unavngivet projekt (ikke gemt)';
    H.Add('<!doctype html><html lang="da"><head><meta charset="utf-8">');
    H.Add('<meta name="viewport" content="width=device-width,initial-scale=1">');
    H.Add('<meta name="generator" content="' + EESuiteAppName + ' ' + EESuiteVersion + '">');
    H.Add('<title>' + HtmlEsc(FOpt.Title) + '</title><style>' + ReportCSS + '</style></head><body>');
    H.Add('<div class="cover"><h1>' + HtmlEsc(FOpt.Title) + '</h1>');
    H.Add('<p class="meta">Projekt: ' + HtmlEsc(PName));
    if FOpt.ProjectFile <> '' then
      H.Add('<br>Fil: ' + HtmlEsc(FOpt.ProjectFile));
    H.Add('<br>Dato: ' + FormatDateTime('yyyy-mm-dd hh:nn', Now));
    if FOpt.Author <> '' then H.Add('<br>Udarbejdet af: ' + HtmlEsc(FOpt.Author));
    H.Add('<br>Program: ' + EESuiteAppName + ' ' + EESuiteVersion + ' (' + HtmlEsc(EESuiteStage) +
      ')</p>');
    if Trim(FOpt.Notes) <> '' then
      H.Add('<p>' + HtmlEsc(FOpt.Notes) + '</p>');
    H.Add('<p class="meta">Fælles indstillinger: E-serie for modstande ' +
      HtmlEsc(FOpt.ESeriesName) + '. Worst-case: ' + HtmlEsc(FOpt.WCSummary) + '</p></div>');
    if Length(Mods) > 1 then
    begin
      H.Add('<nav><b>Indhold</b><ol>');
      for i := 0 to High(Mods) do
        H.Add('<li><a href="#m' + IntToStr(i) + '">' + HtmlEsc(Mods[i].ModuleTitle) + '</a></li>');
      H.Add('</ol></nav>');
    end;
    if FWarn.Count > 0 then
      H.Add('<div class="warnbox"><b>Advarsler og bemærkninger (' + IntToStr(FWarn.Count) +
        ')</b><ul>' + FWarn.Text + '</ul></div>')
    else
      H.Add('<div class="warnbox" style="border-color:#3a9a5b;background:transparent">' +
        '<b>Ingen advarsler</b> i de valgte moduler.</div>');
    H.AddStrings(FOut);
    H.Add('<hr><p class="note">Genereret af ' + EESuiteAppName + ' ' + EESuiteVersion +
      '. Tallene er ingeniørestimater ud fra de viste indtastninger og modellerne i ' +
      'brugermanualen. De erstatter ikke datablade, målinger eller godkendelse efter en ' +
      'standard. Rapporten kan gemmes som PDF med browserens Udskriv → Gem som PDF.</p>');
    H.Add('</body></html>');
    Result := H.Text;
  finally
    H.Free;
  end;
end;

function BuildReportHTML(const Mods: TModuleArray; const Opt: TReportOptions): string;
var
  B: TReportBuilder;
  i: Integer;
begin
  B := TReportBuilder.Create(Opt);
  try
    for i := 0 to High(Mods) do B.AddModule(Mods[i], i);
    Result := B.Finish(Mods);
  finally
    B.Free;
  end;
end;

{ ================================================================ dialog }

function ShowReportDialog(const All: TModuleArray; Active: TEEModuleFrame;
  var Opt: TReportOptions; out Chosen: TModuleArray): Boolean;
var
  Fm: TForm;
  rg: TRadioGroup;
  cl: TCheckListBox;
  edT, edA: TEdit;
  mm: TMemo;
  ckC, ckB, ckI, ckO: TCheckBox;
  BP, Top, PR: TPanel;
  B: TButton;
  i, ActIdx, TopN: Integer;

  function Lbl(AParent: TWinControl; const S: string): TLabel;
  begin
    Result := TLabel.Create(Fm);
    Result.Parent := AParent;
    Result.Caption := S;
    Result.Align := alTop;
    Inc(TopN, 100); Result.Top := TopN;
    Result.BorderSpacing.Top := Px(6);
    Result.BorderSpacing.Left := Px(8);
  end;

  function Ed(AParent: TWinControl; const S: string): TEdit;
  begin
    Result := TEdit.Create(Fm);
    Result.Parent := AParent;
    Result.Text := S;
    Result.Align := alTop;
    Inc(TopN, 100); Result.Top := TopN;
    Result.BorderSpacing.Left := Px(8);
    Result.BorderSpacing.Right := Px(8);
  end;

  function Ck(AParent: TWinControl; const S: string; V: Boolean): TCheckBox;
  begin
    Result := TCheckBox.Create(Fm);
    Result.Parent := AParent;
    Result.Caption := S;
    Result.Checked := V;
    Result.Align := alTop;
    Inc(TopN, 100); Result.Top := TopN;
    Result.BorderSpacing.Left := Px(8);
  end;

begin
  Result := False;
  Chosen := nil;
  ActIdx := -1;
  TopN := 0;
  for i := 0 to High(All) do
    if All[i] = Active then ActIdx := i;
  Fm := TForm.CreateNew(Application, 1);
  try
    Fm.Caption := 'Designrapport (HTML)';
    Fm.Position := poOwnerFormCenter;
    Fm.Width := Px(720);
    Fm.Height := Min(Px(640), Screen.WorkAreaHeight - Px(60));
    Fm.BorderIcons := [biSystemMenu];

    BP := TPanel.Create(Fm);
    BP.Parent := Fm;
    BP.Align := alBottom;
    BP.Height := Px(42);
    BP.BevelOuter := bvNone;
    B := TButton.Create(Fm);
    B.Parent := BP;
    B.Caption := 'Annuller';
    B.ModalResult := mrCancel;
    B.Cancel := True;
    B.Align := alRight;
    B.Width := Px(100);
    B.BorderSpacing.Around := Px(6);
    B := TButton.Create(Fm);
    B.Parent := BP;
    B.Caption := 'Lav rapport...';
    B.ModalResult := mrOK;
    B.Default := True;
    B.Align := alRight;
    B.Width := Px(130);
    B.BorderSpacing.Around := Px(6);

    Top := TPanel.Create(Fm);
    Top.Parent := Fm;
    Top.Align := alLeft;
    Top.Width := Px(300);
    Top.BevelOuter := bvNone;
    rg := TRadioGroup.Create(Fm);
    rg.Parent := Top;
    rg.Align := alTop;
    rg.Caption := 'Omfang';
    if ActIdx >= 0 then
      rg.Items.Add('Aktivt modul: ' + StringReplace(All[ActIdx].ModuleTitle, '&', '&&', [rfReplaceAll]))
    else rg.Items.Add('Aktivt modul');
    rg.Items.Add('Alle moduler');
    rg.Items.Add('Valgte moduler (afkryds nedenfor)');
    rg.Height := Px(110);
    rg.BorderSpacing.Around := Px(6);
    if ActIdx >= 0 then rg.ItemIndex := 0 else rg.ItemIndex := 1;
    cl := TCheckListBox.Create(Fm);
    cl.Parent := Top;
    cl.Align := alClient;
    cl.BorderSpacing.Around := Px(6);
    for i := 0 to High(All) do
    begin
      cl.Items.Add(All[i].ModuleTitle);
      cl.Checked[i] := i = ActIdx;
    end;

    PR := TPanel.Create(Fm);
    PR.Parent := Fm;
    PR.Align := alClient;
    PR.BevelOuter := bvNone;
    edT := nil;
    Lbl(PR, 'Rapportens titel');
    edT := Ed(PR, Opt.Title);
    Lbl(PR, 'Udarbejdet af');
    edA := Ed(PR, Opt.Author);
    Lbl(PR, 'Formål, revision og bemærkninger (vises på forsiden)');
    mm := TMemo.Create(Fm);
    mm.Parent := PR;
    mm.Align := alTop;
    Inc(TopN, 100); mm.Top := TopN;
    mm.Height := Px(150);
    mm.Text := Opt.Notes;
    mm.ScrollBars := ssAutoVertical;
    mm.BorderSpacing.Left := Px(8);
    mm.BorderSpacing.Right := Px(8);
    ckI := Ck(PR, 'Medtag indtastninger', Opt.IncludeInputs);
    ckC := Ck(PR, 'Medtag grafer (PNG i filen)', Opt.IncludeCharts);
    ckB := Ck(PR, 'Medtag stykliste pr. modul', Opt.IncludeBOM);
    ckO := Ck(PR, 'Åbn rapporten i browseren bagefter', Opt.OpenAfter);
    ckI.BorderSpacing.Top := Px(10);
    Lbl(PR, 'Gem som PDF: åbn rapporten og vælg Udskriv → Gem som PDF.').Font.Color := clGrayText;

    Fm.ActiveControl := edT;
    if Fm.ShowModal <> mrOK then Exit;
    Opt.Title := Trim(edT.Text);
    if Opt.Title = '' then Opt.Title := 'Designrapport';
    Opt.Author := Trim(edA.Text);
    Opt.Notes := mm.Text;
    Opt.IncludeInputs := ckI.Checked;
    Opt.IncludeCharts := ckC.Checked;
    Opt.IncludeBOM := ckB.Checked;
    Opt.OpenAfter := ckO.Checked;
    case rg.ItemIndex of
      0: if ActIdx >= 0 then Chosen := [All[ActIdx]];
      1: Chosen := Copy(All, 0, Length(All));
    else
      for i := 0 to High(All) do
        if cl.Checked[i] then
        begin
          SetLength(Chosen, Length(Chosen) + 1);
          Chosen[High(Chosen)] := All[i];
        end;
    end;
    if Length(Chosen) = 0 then
    begin
      MessageDlg('Designrapport', 'Vælg mindst ét modul.', mtInformation, [mbOK], 0);
      Exit;
    end;
    Result := True;
  finally
    Fm.Free;
  end;
end;

end.
