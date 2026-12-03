{ ============================================================================
  EE-Suite Pro  -  uUI_Help.pas
  Interaktiv brugermanual – 100 % programmatisk (ingen .lfm, kun LCL/FCL).

  * THelpManual  : manualens indhold (15 kapitler med undersektioner) som
                   datastruktur uden LCL-afhængighed, søgning på tværs af
                   titler, nøgleord og brødtekst samt eksport til en
                   selvstændig offline HTML-fil med venstremenu og ankre.
  * THelpViewer  : læsepanel (TPanel), der kan indlejres i en fane eller et
                   vindue: indholdsfortegnelse i TTreeView, læsepanel i
                   TScrollBox med typografiske blokke (overskrifter, brødtekst,
                   formelbokse, bemærkninger, advarsler, tabeller og lister),
                   klikbare sektionslinks, historik (Tilbage/Frem), søgning og
                   HTML-eksport.
  * THelpForm    : ikke-modalt (eller modalt) vindue med en THelpViewer.
  * ShowHelpManual(SectionID) åbner manualen ved en bestemt sektion.

  Indholdsmarkup i teksten: [[id|tekst]] er en krydshenvisning til sektion
  id (fx [[3.2|afsnit 3.2]]). I læsepanelet vises den som "tekst (→ 3.2)"
  og som klikbart link under sektionen; i HTML som et <a href="#sec-3-2">.
  Tabeller: rækker adskilt af #10, celler af '|', første række er overskrift.
  ============================================================================ }
unit uUI_Help;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Types, Forms, Controls, StdCtrls, ExtCtrls, ComCtrls,
  Graphics, Dialogs, Grids, LCLType, LCLIntf, LazUTF8,
  uUI_ModuleBase, uCore_Export;

type
  THelpBlockKind = (hbPara, hbSub, hbFormula, hbNote, hbWarning, hbTable, hbBullets);

  THelpBlock = record
    Kind: THelpBlockKind;
    Text: string;
  end;

  { Et kapitel (IsChapter) eller en undersektion }
  THelpSection = class
  public
    ID: string;
    Title: string;
    Keywords: string;
    IsChapter: Boolean;
    ChapterIdx: Integer;
    Blocks: array of THelpBlock;
    BodyPlain: string;
    function Caption: string;
  end;

  THelpHit = record
    Index: Integer;
    Score: Integer;
    Excerpt: string;
  end;
  THelpHits = array of THelpHit;

  { Manualens indhold. Ingen LCL-afhængighed. }
  THelpManual = class
  private
    FItems: TFPList;
    FCur: THelpSection;
    procedure AddSection(const AID, ATitle, AKeywords: string; AChapter: Boolean);
    procedure AddBlock(AKind: THelpBlockKind; const S: string);
    procedure BlocksToHTML(SL: TStringList; Sec: THelpSection);
  public
    constructor Create;
    destructor Destroy; override;
    { opbygning }
    procedure Chapter(const AID, ATitle, AKeywords: string);
    procedure Section(const AID, ATitle, AKeywords: string);
    procedure Para(const S: string);
    procedure Sub(const S: string);
    procedure Formula(const S: string);
    procedure Note(const S: string);
    procedure Warning(const S: string);
    procedure Table(const S: string);
    procedure Bullets(const S: string);
    { opslag }
    function Count: Integer;
    function Item(Index: Integer): THelpSection;
    function IndexOf(const AID: string): Integer;
    function ChapterOf(Index: Integer): Integer;
    function NextChapter(ChIndex: Integer): Integer;
    function PrevChapter(ChIndex: Integer): Integer;
    function SectionsOf(ChIndex: Integer): TIntegerDynArray;
    function Search(const Query: string): THelpHits;
    function ToHTML: string;
  end;

  { Klikbart sektionslink }
  THelpLink = class(TLabel)
  public
    Target: string;
  end;

  { Læsepanel med indholdsfortegnelse, links, historik, søgning og HTML }
  THelpViewer = class(TPanel)
  private
    FManual: THelpManual;
    FBar: TPanel;
    FBottom: TPanel;
    FInfo: TLabel;
    btnBack, btnFwd, btnTOC, btnSearch, btnHTML, btnSaveHTML: TButton;
    edSearch: TEdit;
    FTree: TTreeView;
    FTOCNode: TTreeNode;
    FNodes: array of TTreeNode;
    FBox: TScrollBox;
    FContent: TPanel;
    FHistory: TStringList;
    FHistPos: Integer;
    FPage: string;
    FAnchors: TStringList;
    FTables: TFPList;
    FNextTop: Integer;
    FSyncTree: Boolean;
    FPendingNav: string;
    FPendingScroll: string;
    FMeasure: TBitmap;
    FBaseSize: Integer;
    procedure BuildToolbar;
    procedure BuildTree;
    function Btn(const ACaption, AHint: string; AOnClick: TNotifyEvent): TButton;
    procedure ClearContent;
    procedure Place(C: TControl);
    function AddText(const S: string; ASize: Integer; AStyle: TFontStyles; AColor: TColor;
      AIndent, ATopSpace: Integer): TLabel;
    function AddLink(const ACaption, ATarget: string; AIndent: Integer; ABold: Boolean = False): THelpLink;
    procedure AddBox(const S: string; AKind: THelpBlockKind);
    procedure AddTable(const S: string);
    procedure AddAnchor(const AID: string; C: TControl);
    procedure RenderBlocks(Sec: THelpSection; Links: TStringList);
    procedure RenderLinks(Links: TStringList);
    procedure RenderTOC;
    procedure RenderChapter(ChIndex: Integer);
    procedure RenderSection(Index: Integer);
    procedure RenderSearch(const Q: string);
    procedure LayoutTable(G: TStringGrid);
    function WrapLines(ACanvas: TCanvas; const S: string; AWidth: Integer): TStringArray;
    procedure ShowPage(const Key: string);
    procedure ScrollToAnchor(const AID: string);
    procedure SelectTreeFor(Index: Integer);
    procedure UpdateButtons;
    procedure SetInfo(const S: string);
    procedure AsyncNavigate(Data: PtrInt);
    procedure AsyncScroll(Data: PtrInt);
    { handlers }
    procedure LinkClick(Sender: TObject);
    procedure TreeChange(Sender: TObject; Node: TTreeNode);
    procedure BackClick(Sender: TObject);
    procedure FwdClick(Sender: TObject);
    procedure TOCClick(Sender: TObject);
    procedure SearchClick(Sender: TObject);
    procedure SearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure HTMLClick(Sender: TObject);
    procedure SaveHTMLClick(Sender: TObject);
    procedure BoxResize(Sender: TObject);
    procedure GridDrawCell(Sender: TObject; aCol, aRow: Integer; aRect: TRect; aState: TGridDrawState);
    procedure GridWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer;
      MousePos: TPoint; var Handled: Boolean);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure NavigateToSection(const TargetSectionID: string; AddToHistory: Boolean = True);
    procedure GoBack;
    procedure GoForward;
    procedure FocusSearch;
    procedure DoSearch(const Q: string);
    function ContentHeight: Integer;
    property Manual: THelpManual read FManual;
  end;

  { Vindue med manualen }
  THelpForm = class(TForm)
  private
    FViewer: THelpViewer;
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    property Viewer: THelpViewer read FViewer;
  end;

{ Fælles manual (oprettes ved første kald) }
function HelpManual: THelpManual;

{ Åbner manualvinduet ved sektionen SectionID ('' eller 'toc' = indholdsfortegnelse) }
procedure ShowHelpManual(const SectionID: string = ''; Modal: Boolean = False);

{ Sektion for hovedvinduets fane: 0..11 = Modul 1..12, 12 = Værktøjer }
function HelpSectionForPage(PageIndex: Integer): string;

{ Skriver hele manualen som HTML-fil }
procedure SaveHelpHTML(const FileName: string);

{ Hjælpefunktioner for linkmarkup (bruges også af tests) }
function HelpPlainText(const S: string; WithTargets: Boolean): string;
function HelpExtractLinks(const S: string; Links: TStrings): Integer;
function HelpHTMLEscape(const S: string): string;
function HelpAnchor(const AID: string): string;

implementation

const
  TOCKey = 'toc';
  SearchPrefix = 'search:';
  LinkColor = TColor($00CC6600);      { RGB(0,102,204) }
  MutedColor = TColor($00707070);
  FormulaBg = TColor($00FAF8F6);
  NoteBg = TColor($00FCF2E8);
  WarnBg = TColor($00E0F3FF);
  HeadBg = TColor($00F0EDEA);
  ManualTitle = 'Brugermanual';

var
  GManual: THelpManual = nil;
  GHelpForm: THelpForm = nil;

{ ============================================================ markup === }

function HelpAnchor(const AID: string): string;
begin
  if (AID = '') or (AID = TOCKey) then Exit(TOCKey);
  Result := 'sec-' + StringReplace(AID, '.', '-', [rfReplaceAll]);
end;

function HelpHTMLEscape(const S: string): string;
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
    else
      Result := Result + S[i];
    end;
end;

{ Fjerner [[id|tekst]]-markup. WithTargets: "tekst (→ id)" ellers "tekst" }
function HelpPlainText(const S: string; WithTargets: Boolean): string;
var
  p, q, b: Integer;
  Inner, ID, Txt: string;
begin
  Result := '';
  p := 1;
  while p <= Length(S) do
  begin
    if (p < Length(S)) and (S[p] = '[') and (S[p + 1] = '[') then
    begin
      q := Pos(']]', S, p + 2);
      if q > 0 then
      begin
        Inner := Copy(S, p + 2, q - p - 2);
        b := Pos('|', Inner);
        if b > 0 then
        begin
          ID := Copy(Inner, 1, b - 1);
          Txt := Copy(Inner, b + 1, MaxInt);
        end
        else
        begin
          ID := Inner;
          Txt := Inner;
        end;
        if WithTargets and (Pos(ID, Txt) = 0) then Result := Result + Txt + ' (→ ' + ID + ')'
        else Result := Result + Txt;
        p := q + 2;
        Continue;
      end;
    end;
    Result := Result + S[p];
    Inc(p);
  end;
end;

{ Lægger links som 'id=tekst' i Links (uden dubletter). Returnerer antal. }
function HelpExtractLinks(const S: string; Links: TStrings): Integer;
var
  p, q, b: Integer;
  Inner, ID, Txt: string;
begin
  Result := 0;
  p := Pos('[[', S);
  while p > 0 do
  begin
    q := Pos(']]', S, p + 2);
    if q = 0 then Break;
    Inner := Copy(S, p + 2, q - p - 2);
    b := Pos('|', Inner);
    if b > 0 then
    begin
      ID := Copy(Inner, 1, b - 1);
      Txt := Copy(Inner, b + 1, MaxInt);
    end
    else
    begin
      ID := Inner;
      Txt := Inner;
    end;
    if Links.IndexOfName(ID) < 0 then
    begin
      Links.Add(ID + '=' + Txt);
      Inc(Result);
    end;
    p := Pos('[[', S, q + 2);
  end;
end;

{ HTML-tekst med links }
function HTMLInline(const S: string): string;
var
  p, q, b: Integer;
  Inner, ID, Txt: string;
begin
  Result := '';
  p := 1;
  while p <= Length(S) do
  begin
    if (p < Length(S)) and (S[p] = '[') and (S[p + 1] = '[') then
    begin
      q := Pos(']]', S, p + 2);
      if q > 0 then
      begin
        Inner := Copy(S, p + 2, q - p - 2);
        b := Pos('|', Inner);
        if b > 0 then
        begin
          ID := Copy(Inner, 1, b - 1);
          Txt := Copy(Inner, b + 1, MaxInt);
        end
        else
        begin
          ID := Inner;
          Txt := Inner;
        end;
        Result := Result + '<a href="#' + HelpAnchor(ID) + '">' + HelpHTMLEscape(Txt) + '</a>';
        p := q + 2;
        Continue;
      end;
    end;
    Result := Result + HelpHTMLEscape(S[p]);
    Inc(p);
  end;
end;

function SplitChar(const S: string; C: Char): TStringArray;
var
  p, Start, n: Integer;
begin
  Result := nil;
  n := 0;
  Start := 1;
  for p := 1 to Length(S) + 1 do
    if (p > Length(S)) or (S[p] = C) then
    begin
      SetLength(Result, n + 1);
      Result[n] := Trim(Copy(S, Start, p - Start));
      Inc(n);
      Start := p + 1;
    end;
end;

{ Flytter en byte-position til starten af et UTF-8-tegn }
function HelpUtf8Start(const S: string; P: Integer): Integer;
begin
  Result := EnsureRange(P, 1, Length(S) + 1);
  while (Result > 1) and (Result <= Length(S)) and ((Ord(S[Result]) and $C0) = $80) do
    Dec(Result);
end;

{ ====================================================== THelpSection === }

function THelpSection.Caption: string;
begin
  Result := ID + '  ' + Title;
end;

{ ======================================================= THelpManual === }

procedure AddHelpChapter1(M: THelpManual); forward;
procedure AddHelpChapter2(M: THelpManual); forward;
procedure AddHelpChapter3(M: THelpManual); forward;
procedure AddHelpChapter4(M: THelpManual); forward;
procedure AddHelpChapter5(M: THelpManual); forward;
procedure AddHelpChapter6(M: THelpManual); forward;
procedure AddHelpChapter7(M: THelpManual); forward;
procedure AddHelpChapter8(M: THelpManual); forward;
procedure AddHelpChapter9(M: THelpManual); forward;
procedure AddHelpChapter10(M: THelpManual); forward;
procedure AddHelpChapter11(M: THelpManual); forward;
procedure AddHelpChapter12(M: THelpManual); forward;
procedure AddHelpChapter13(M: THelpManual); forward;
procedure AddHelpChapter14(M: THelpManual); forward;
procedure AddHelpChapter15(M: THelpManual); forward;

constructor THelpManual.Create;
begin
  inherited Create;
  FItems := TFPList.Create;
  AddHelpChapter1(Self);
  AddHelpChapter2(Self);
  AddHelpChapter3(Self);
  AddHelpChapter4(Self);
  AddHelpChapter5(Self);
  AddHelpChapter6(Self);
  AddHelpChapter7(Self);
  AddHelpChapter8(Self);
  AddHelpChapter9(Self);
  AddHelpChapter10(Self);
  AddHelpChapter11(Self);
  AddHelpChapter12(Self);
  AddHelpChapter13(Self);
  AddHelpChapter14(Self);
  AddHelpChapter15(Self);
end;

destructor THelpManual.Destroy;
var
  i: Integer;
begin
  for i := 0 to FItems.Count - 1 do
    THelpSection(FItems[i]).Free;
  FItems.Free;
  inherited Destroy;
end;

procedure THelpManual.AddSection(const AID, ATitle, AKeywords: string; AChapter: Boolean);
var
  S: THelpSection;
  i: Integer;
begin
  S := THelpSection.Create;
  S.ID := AID;
  S.Title := ATitle;
  S.Keywords := AKeywords;
  S.IsChapter := AChapter;
  S.ChapterIdx := FItems.Count;
  if not AChapter then
    for i := FItems.Count - 1 downto 0 do
      if THelpSection(FItems[i]).IsChapter then
      begin
        S.ChapterIdx := i;
        Break;
      end;
  FItems.Add(S);
  FCur := S;
end;

procedure THelpManual.AddBlock(AKind: THelpBlockKind; const S: string);
var
  n: Integer;
  T: string;
begin
  if FCur = nil then Exit;
  n := Length(FCur.Blocks);
  SetLength(FCur.Blocks, n + 1);
  FCur.Blocks[n].Kind := AKind;
  FCur.Blocks[n].Text := S;
  T := HelpPlainText(S, False);
  T := StringReplace(T, '|', ' ', [rfReplaceAll]);
  T := StringReplace(T, #10, ' ', [rfReplaceAll]);
  if FCur.BodyPlain <> '' then FCur.BodyPlain := FCur.BodyPlain + ' ';
  FCur.BodyPlain := FCur.BodyPlain + T;
end;

procedure THelpManual.Chapter(const AID, ATitle, AKeywords: string);
begin
  AddSection(AID, ATitle, AKeywords, True);
end;

procedure THelpManual.Section(const AID, ATitle, AKeywords: string);
begin
  AddSection(AID, ATitle, AKeywords, False);
end;

procedure THelpManual.Para(const S: string);
begin
  AddBlock(hbPara, S);
end;

procedure THelpManual.Sub(const S: string);
begin
  AddBlock(hbSub, S);
end;

procedure THelpManual.Formula(const S: string);
begin
  AddBlock(hbFormula, S);
end;

procedure THelpManual.Note(const S: string);
begin
  AddBlock(hbNote, S);
end;

procedure THelpManual.Warning(const S: string);
begin
  AddBlock(hbWarning, S);
end;

procedure THelpManual.Table(const S: string);
begin
  AddBlock(hbTable, S);
end;

procedure THelpManual.Bullets(const S: string);
begin
  AddBlock(hbBullets, S);
end;

function THelpManual.Count: Integer;
begin
  Result := FItems.Count;
end;

function THelpManual.Item(Index: Integer): THelpSection;
begin
  if (Index < 0) or (Index >= FItems.Count) then Exit(nil);
  Result := THelpSection(FItems[Index]);
end;

function THelpManual.IndexOf(const AID: string): Integer;
var
  i: Integer;
begin
  for i := 0 to FItems.Count - 1 do
    if THelpSection(FItems[i]).ID = AID then Exit(i);
  Result := -1;
end;

function THelpManual.ChapterOf(Index: Integer): Integer;
begin
  if (Index < 0) or (Index >= FItems.Count) then Exit(-1);
  Result := THelpSection(FItems[Index]).ChapterIdx;
end;

function THelpManual.NextChapter(ChIndex: Integer): Integer;
var
  i: Integer;
begin
  for i := ChIndex + 1 to FItems.Count - 1 do
    if THelpSection(FItems[i]).IsChapter then Exit(i);
  Result := -1;
end;

function THelpManual.PrevChapter(ChIndex: Integer): Integer;
var
  i: Integer;
begin
  for i := ChIndex - 1 downto 0 do
    if THelpSection(FItems[i]).IsChapter then Exit(i);
  Result := -1;
end;

function THelpManual.SectionsOf(ChIndex: Integer): TIntegerDynArray;
var
  i, n: Integer;
begin
  Result := nil;
  n := 0;
  for i := ChIndex + 1 to FItems.Count - 1 do
  begin
    if THelpSection(FItems[i]).IsChapter then Break;
    SetLength(Result, n + 1);
    Result[n] := i;
    Inc(n);
  end;
end;

function CountOccurrences(const Sub, S: string): Integer;
var
  p: Integer;
begin
  Result := 0;
  if Sub = '' then Exit;
  p := Pos(Sub, S);
  while p > 0 do
  begin
    Inc(Result);
    p := Pos(Sub, S, p + Length(Sub));
  end;
end;

{ Små bogstaver og ens stavemåde for ², ³ og µ, så "i2c" finder "I²C" }
function SearchNorm(const S: string): string;
begin
  Result := UTF8LowerCase(S);
  Result := StringReplace(Result, '²', '2', [rfReplaceAll]);
  Result := StringReplace(Result, '³', '3', [rfReplaceAll]);
  Result := StringReplace(Result, 'µ', 'u', [rfReplaceAll]);
  Result := StringReplace(Result, 'μ', 'u', [rfReplaceAll]);
end;

function MakeExcerpt(const Body, Term: string): string;
const
  Before = 70;
  After = 170;
var
  Src, BodyLow: string;
  p, a, b: Integer;
begin
  BodyLow := UTF8LowerCase(Body);
  if Length(Body) = Length(BodyLow) then Src := Body else Src := BodyLow;
  p := Pos(Term, BodyLow);
  if p = 0 then p := 1;
  a := HelpUtf8Start(Src, p - Before);
  b := HelpUtf8Start(Src, p + After);
  if a > 1 then
    while (a < p) and (Src[a] <> ' ') do Inc(a);
  if b <= Length(Src) then
    while (b > p) and (Src[b] <> ' ') do Dec(b);
  Result := Trim(Copy(Src, a, b - a));
  if a > 1 then Result := '… ' + Result;
  if b <= Length(Src) then Result := Result + ' …';
end;

function THelpManual.Search(const Query: string): THelpHits;
var
  Terms: TStringArray;
  i, k, n, Score, c: Integer;
  S: THelpSection;
  TitleLow, KeyLow, BodyLow: string;
  All: Boolean;
  Tmp: THelpHit;
  Raw: TStringArray;
begin
  Result := nil;
  Raw := SplitChar(SearchNorm(Trim(Query)), ' ');
  Terms := nil;
  for k := 0 to High(Raw) do
    if Raw[k] <> '' then
    begin
      SetLength(Terms, Length(Terms) + 1);
      Terms[High(Terms)] := Raw[k];
    end;
  if Length(Terms) = 0 then Exit;
  n := 0;
  for i := 0 to FItems.Count - 1 do
  begin
    S := THelpSection(FItems[i]);
    TitleLow := SearchNorm(S.ID + ' ' + S.Title);
    KeyLow := SearchNorm(S.Keywords);
    BodyLow := SearchNorm(S.BodyPlain);
    All := True;
    Score := 0;
    for k := 0 to High(Terms) do
    begin
      c := CountOccurrences(Terms[k], BodyLow);
      if Pos(Terms[k], TitleLow) > 0 then Inc(Score, 20);
      if Pos(Terms[k], KeyLow) > 0 then Inc(Score, 8);
      Inc(Score, Min(c, 10));
      if (c = 0) and (Pos(Terms[k], TitleLow) = 0) and (Pos(Terms[k], KeyLow) = 0) then
      begin
        All := False;
        Break;
      end;
    end;
    if not All then Continue;
    if not S.IsChapter then Inc(Score);
    SetLength(Result, n + 1);
    Result[n].Index := i;
    Result[n].Score := Score;
    Result[n].Excerpt := MakeExcerpt(S.BodyPlain, Terms[0]);
    Inc(n);
  end;
  { sortering efter score (stabil indsættelsessortering) }
  for i := 1 to n - 1 do
  begin
    Tmp := Result[i];
    k := i - 1;
    while (k >= 0) and (Result[k].Score < Tmp.Score) do
    begin
      Result[k + 1] := Result[k];
      Dec(k);
    end;
    Result[k + 1] := Tmp;
  end;
end;

procedure THelpManual.BlocksToHTML(SL: TStringList; Sec: THelpSection);
var
  i, r, c: Integer;
  Rows, Cells: TStringArray;
  Line: string;
begin
  for i := 0 to High(Sec.Blocks) do
    case Sec.Blocks[i].Kind of
      hbPara: SL.Add('<p>' + HTMLInline(Sec.Blocks[i].Text) + '</p>');
      hbSub: SL.Add('<h3>' + HTMLInline(Sec.Blocks[i].Text) + '</h3>');
      hbFormula: SL.Add('<pre class="formula">' + HelpHTMLEscape(Sec.Blocks[i].Text) + '</pre>');
      hbNote: SL.Add('<div class="note"><b>Bemærk:</b> ' + HTMLInline(Sec.Blocks[i].Text) + '</div>');
      hbWarning: SL.Add('<div class="warn"><b>Advarsel:</b> ' + HTMLInline(Sec.Blocks[i].Text) + '</div>');
      hbBullets:
        begin
          SL.Add('<ul>');
          Rows := SplitChar(Sec.Blocks[i].Text, #10);
          for r := 0 to High(Rows) do
            SL.Add('<li>' + HTMLInline(Rows[r]) + '</li>');
          SL.Add('</ul>');
        end;
      hbTable:
        begin
          SL.Add('<div class="tw"><table>');
          Rows := SplitChar(Sec.Blocks[i].Text, #10);
          for r := 0 to High(Rows) do
          begin
            Cells := SplitChar(Rows[r], '|');
            Line := '<tr>';
            for c := 0 to High(Cells) do
              if r = 0 then Line := Line + '<th>' + HTMLInline(Cells[c]) + '</th>'
              else Line := Line + '<td>' + HTMLInline(Cells[c]) + '</td>';
            SL.Add(Line + '</tr>');
          end;
          SL.Add('</table></div>');
        end;
    end;
end;

function THelpManual.ToHTML: string;
var
  SL: TStringList;
  i, j, Nx, Pv: Integer;
  S: THelpSection;
  Secs: TIntegerDynArray;
  Line: string;
begin
  SL := TStringList.Create;
  try
    SL.Add('<!DOCTYPE html>');
    SL.Add('<html lang="da"><head><meta charset="utf-8">');
    SL.Add('<meta name="viewport" content="width=device-width, initial-scale=1">');
    SL.Add('<title>' + HelpHTMLEscape(EESuiteAppName) + ' – ' + ManualTitle + '</title>');
    SL.Add('<style>');
    SL.Add(':root{--fg:#1f2328;--muted:#656d76;--bg:#ffffff;--side:#f6f8fa;--line:#d0d7de;' +
      '--link:#0066cc;--formula:#f6f8fa;--note:#e8f2fc;--warn:#fff3e0;--warnline:#e08a00}');
    SL.Add('*{box-sizing:border-box}');
    SL.Add('body{margin:0;font:15px/1.55 "Segoe UI",Roboto,"Helvetica Neue",Arial,sans-serif;' +
      'color:var(--fg);background:var(--bg)}');
    SL.Add('nav{position:fixed;top:0;left:0;bottom:0;width:300px;overflow-y:auto;background:var(--side);' +
      'border-right:1px solid var(--line);padding:16px 12px;font-size:13.5px}');
    SL.Add('nav h2{font-size:15px;margin:0 0 8px}nav ul{list-style:none;padding-left:0;margin:0}' +
      'nav ul ul{padding-left:14px;margin:2px 0 6px}nav li{margin:2px 0}');
    SL.Add('nav a{color:var(--fg);text-decoration:none}nav a:hover{color:var(--link);text-decoration:underline}');
    SL.Add('main{margin-left:300px;padding:24px 40px 80px;max-width:1080px}');
    SL.Add('h1{font-size:26px;margin:40px 0 8px;padding-top:8px;border-top:2px solid var(--line)}' +
      'section.chapter:first-of-type h1{border-top:none}');
    SL.Add('h2{font-size:20px;margin:32px 0 8px}h3{font-size:16px;margin:20px 0 6px}');
    SL.Add('a{color:var(--link)}p{margin:8px 0}');
    SL.Add('pre.formula{background:var(--formula);border:1px solid var(--line);border-radius:6px;' +
      'padding:10px 14px;font:13.5px/1.5 Consolas,"DejaVu Sans Mono",Menlo,monospace;white-space:pre-wrap}');
    SL.Add('.note{background:var(--note);border-left:4px solid var(--link);padding:8px 12px;margin:10px 0;border-radius:4px}');
    SL.Add('.warn{background:var(--warn);border-left:4px solid var(--warnline);padding:8px 12px;margin:10px 0;border-radius:4px}');
    SL.Add('.tw{overflow-x:auto;margin:10px 0}table{border-collapse:collapse;font-size:14px}' +
      'th,td{border:1px solid var(--line);padding:5px 9px;text-align:left;vertical-align:top}' +
      'th{background:var(--side)}');
    SL.Add('.minitoc{background:var(--side);border:1px solid var(--line);border-radius:6px;padding:8px 14px;margin:12px 0}' +
      '.minitoc ul{margin:4px 0;padding-left:18px}');
    SL.Add('.totop{margin-top:24px;font-size:13.5px;color:var(--muted)}');
    SL.Add('.meta{color:var(--muted)}');
    SL.Add('@media (max-width:800px){nav{position:static;width:auto;border-right:none;' +
      'border-bottom:1px solid var(--line)}main{margin-left:0;padding:16px}}');
    SL.Add('@media print{nav{display:none}main{margin-left:0}}');
    SL.Add('</style></head><body>');
    { venstremenu }
    SL.Add('<nav><h2>' + HelpHTMLEscape(EESuiteAppName) + ' ' + EESuiteVersion + '</h2><ul>');
    SL.Add('<li><a href="#' + TOCKey + '">Indholdsfortegnelse</a></li>');
    for i := 0 to FItems.Count - 1 do
    begin
      S := THelpSection(FItems[i]);
      if not S.IsChapter then Continue;
      SL.Add('<li><a href="#' + HelpAnchor(S.ID) + '"><b>' + HelpHTMLEscape(S.Caption) + '</b></a><ul>');
      Secs := SectionsOf(i);
      for j := 0 to High(Secs) do
        SL.Add('<li><a href="#' + HelpAnchor(Item(Secs[j]).ID) + '">' +
          HelpHTMLEscape(Item(Secs[j]).Caption) + '</a></li>');
      SL.Add('</ul></li>');
    end;
    SL.Add('</ul></nav><main>');
    { indholdsfortegnelse }
    SL.Add('<section class="chapter" id="' + TOCKey + '"><h1>' + HelpHTMLEscape(EESuiteAppName) + ' – ' +
      ManualTitle + '</h1>');
    SL.Add('<p class="meta">Version ' + EESuiteVersion + '. Offline udgave genereret ' +
      FormatDateTime('yyyy-mm-dd hh:nn', Now) + '.</p>');
    SL.Add('<p>Manualen dækker de tolv fagmoduler, de tolv hurtigberegnere i Værktøjer-fanen ' +
      'og eksportformaterne. Klik på et kapitel eller en sektion for at hoppe dertil.</p><ul>');
    for i := 0 to FItems.Count - 1 do
    begin
      S := THelpSection(FItems[i]);
      if not S.IsChapter then Continue;
      SL.Add('<li><a href="#' + HelpAnchor(S.ID) + '"><b>' + HelpHTMLEscape(S.Caption) + '</b></a><ul>');
      Secs := SectionsOf(i);
      for j := 0 to High(Secs) do
        SL.Add('<li><a href="#' + HelpAnchor(Item(Secs[j]).ID) + '">' +
          HelpHTMLEscape(Item(Secs[j]).Caption) + '</a></li>');
      SL.Add('</ul></li>');
    end;
    SL.Add('</ul></section>');
    { kapitler }
    for i := 0 to FItems.Count - 1 do
    begin
      S := THelpSection(FItems[i]);
      if not S.IsChapter then Continue;
      SL.Add('<section class="chapter" id="' + HelpAnchor(S.ID) + '">');
      SL.Add('<h1>Kapitel ' + HelpHTMLEscape(S.ID) + ': ' + HelpHTMLEscape(S.Title) + '</h1>');
      BlocksToHTML(SL, S);
      Secs := SectionsOf(i);
      if Length(Secs) > 0 then
      begin
        SL.Add('<div class="minitoc"><b>I dette kapitel:</b><ul>');
        for j := 0 to High(Secs) do
          SL.Add('<li><a href="#' + HelpAnchor(Item(Secs[j]).ID) + '">' +
            HelpHTMLEscape(Item(Secs[j]).Caption) + '</a></li>');
        SL.Add('</ul></div>');
      end;
      for j := 0 to High(Secs) do
      begin
        SL.Add('<section id="' + HelpAnchor(Item(Secs[j]).ID) + '">');
        SL.Add('<h2>' + HelpHTMLEscape(Item(Secs[j]).Caption) + '</h2>');
        BlocksToHTML(SL, Item(Secs[j]));
        SL.Add('</section>');
      end;
      Pv := PrevChapter(i);
      Nx := NextChapter(i);
      Line := '<p class="totop"><a href="#' + HelpAnchor(S.ID) + '">Til toppen ↑</a> · ' +
        '<a href="#' + TOCKey + '">Indholdsfortegnelse</a>';
      if Pv >= 0 then
        Line := Line + ' · <a href="#' + HelpAnchor(Item(Pv).ID) + '">← ' + HelpHTMLEscape(Item(Pv).Caption) + '</a>';
      if Nx >= 0 then
        Line := Line + ' · <a href="#' + HelpAnchor(Item(Nx).ID) + '">' + HelpHTMLEscape(Item(Nx).Caption) + ' →</a>';
      SL.Add(Line + '</p></section>');
    end;
    SL.Add('</main></body></html>');
    Result := SL.Text;
  finally
    SL.Free;
  end;
end;

{ ============================================================ globale === }

function HelpManual: THelpManual;
begin
  if GManual = nil then GManual := THelpManual.Create;
  Result := GManual;
end;

procedure SaveHelpHTML(const FileName: string);
var
  F: TFileStream;
  S: string;
begin
  S := HelpManual.ToHTML;
  F := TFileStream.Create(FileName, fmCreate);
  try
    if S <> '' then F.WriteBuffer(S[1], Length(S));
  finally
    F.Free;
  end;
end;

function HelpSectionForPage(PageIndex: Integer): string;
begin
  if (PageIndex >= 0) and (PageIndex <= 11) then Result := IntToStr(PageIndex + 3)
  else if PageIndex = 12 then Result := '2'
  else Result := TOCKey;
end;

procedure ShowHelpManual(const SectionID: string; Modal: Boolean);
var
  ID: string;
begin
  if GHelpForm = nil then
    GHelpForm := THelpForm.Create(Application);
  ID := SectionID;
  if ID = '' then ID := TOCKey;
  GHelpForm.Viewer.NavigateToSection(ID);
  if Modal then
  begin
    if GHelpForm.Visible then GHelpForm.Hide;
    GHelpForm.ShowModal;
  end
  else
  begin
    GHelpForm.Show;
    GHelpForm.BringToFront;
  end;
end;

{ ======================================================== THelpViewer === }

constructor THelpViewer.Create(AOwner: TComponent);
var
  Spl: TSplitter;
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  Caption := '';
  FManual := HelpManual;
  FBaseSize := 10;
  FHistory := TStringList.Create;
  FHistPos := -1;
  FAnchors := TStringList.Create;
  FTables := TFPList.Create;
  FMeasure := TBitmap.Create;
  FMeasure.SetSize(4, 4);
  BuildToolbar;
  FBottom := TPanel.Create(Self);
  FBottom.Parent := Self;
  FBottom.Align := alBottom;
  FBottom.Height := Px(22);
  FBottom.BevelOuter := bvNone;
  FBottom.Caption := '';
  FInfo := TLabel.Create(Self);
  FInfo.Parent := FBottom;
  FInfo.Align := alClient;
  FInfo.Layout := tlCenter;
  FInfo.BorderSpacing.Left := Px(8);
  FInfo.Font.Color := MutedColor;
  FInfo.Caption := '';
  FTree := TTreeView.Create(Self);
  FTree.Parent := Self;
  FTree.Align := alLeft;
  FTree.Width := Px(310);
  FTree.ReadOnly := True;
  FTree.HideSelection := False;
  FTree.RowSelect := True;
  FTree.ToolTips := True;
  FTree.OnChange := @TreeChange;
  Spl := TSplitter.Create(Self);
  Spl.Parent := Self;
  Spl.Align := alLeft;
  Spl.Left := FTree.Left + FTree.Width + 1;
  Spl.Width := Px(5);
  FBox := TScrollBox.Create(Self);
  FBox.Parent := Self;
  FBox.Align := alClient;
  FBox.Color := clWindow;
  FBox.ParentColor := False;
  FBox.HorzScrollBar.Visible := False;
  FBox.VertScrollBar.Tracking := True;
  FBox.VertScrollBar.Increment := Px(40);
  FBox.OnResize := @BoxResize;
  FContent := TPanel.Create(Self);
  FContent.Parent := FBox;
  FContent.Align := alTop;
  FContent.AutoSize := True;
  FContent.BevelOuter := bvNone;
  FContent.Caption := '';
  FContent.Color := clWindow;
  FContent.ParentColor := False;
  FContent.ChildSizing.TopBottomSpacing := Px(6);
  BuildTree;
  UpdateButtons;
end;

destructor THelpViewer.Destroy;
begin
  Application.RemoveAsyncCalls(Self);
  FreeAndNil(FHistory);
  FreeAndNil(FAnchors);
  FreeAndNil(FTables);
  FreeAndNil(FMeasure);
  inherited Destroy;
end;

function THelpViewer.Btn(const ACaption, AHint: string; AOnClick: TNotifyEvent): TButton;
var
  i, L: Integer;
begin
  L := 0;
  for i := 0 to FBar.ControlCount - 1 do
    L := Max(L, FBar.Controls[i].Left + FBar.Controls[i].Width);
  Result := TButton.Create(Self);
  Result.Caption := ACaption;
  Result.Hint := AHint;
  Result.ShowHint := True;
  Result.OnClick := AOnClick;
  Result.AutoSize := True;
  Result.BorderSpacing.Around := Px(3);
  Result.Left := L + 1;
  Result.Align := alLeft;
  Result.Parent := FBar;
end;

procedure THelpViewer.BuildToolbar;
var
  L: TLabel;
  i, X: Integer;
begin
  FBar := TPanel.Create(Self);
  FBar.Parent := Self;
  FBar.Align := alTop;
  FBar.Height := Px(38);
  FBar.BevelOuter := bvNone;
  FBar.Caption := '';
  btnBack := Btn('← Tilbage', 'Gå tilbage i historikken (Alt+←)', @BackClick);
  btnFwd := Btn('Frem →', 'Gå frem i historikken (Alt+→)', @FwdClick);
  btnTOC := Btn('Indholdsfortegnelse', 'Samlet klikbar oversigt over hele manualen', @TOCClick);
  X := 0;
  for i := 0 to FBar.ControlCount - 1 do
    X := Max(X, FBar.Controls[i].Left + FBar.Controls[i].Width);
  L := TLabel.Create(Self);
  L.Caption := 'Søg:';
  L.Layout := tlCenter;
  L.Left := X + 1;
  L.Align := alLeft;
  L.BorderSpacing.Left := Px(14);
  L.BorderSpacing.Right := Px(4);
  L.Parent := FBar;
  edSearch := TEdit.Create(Self);
  edSearch.Width := Px(220);
  edSearch.Left := L.Left + L.Width + 1;
  edSearch.Align := alLeft;
  edSearch.BorderSpacing.Top := Px(5);
  edSearch.BorderSpacing.Bottom := Px(5);
  edSearch.Hint := 'Søg i titler, nøgleord og brødtekst (Ctrl+F, Enter for at søge)';
  edSearch.ShowHint := True;
  edSearch.OnKeyDown := @SearchKeyDown;
  edSearch.Parent := FBar;
  btnSearch := Btn('Søg', 'Søg på tværs af alle kapitler', @SearchClick);
  btnHTML := Btn('Åbn som HTML i browser', 'Generér en offline HTML-manual og åbn den i standardbrowseren', @HTMLClick);
  btnSaveHTML := Btn('Gem HTML-manual...', 'Gem hele manualen som én selvstændig HTML-fil', @SaveHTMLClick);
  btnHTML.BorderSpacing.Left := Px(14);
end;

procedure THelpViewer.BuildTree;
var
  i, j: Integer;
  S: THelpSection;
  ChNode: TTreeNode;
  Secs: TIntegerDynArray;
begin
  FTree.Items.BeginUpdate;
  try
    FTree.Items.Clear;
    SetLength(FNodes, FManual.Count);
    FTOCNode := FTree.Items.Add(nil, 'Indholdsfortegnelse');
    FTOCNode.Data := Pointer(PtrInt(-1));
    for i := 0 to FManual.Count - 1 do
    begin
      S := FManual.Item(i);
      if not S.IsChapter then Continue;
      ChNode := FTree.Items.Add(nil, S.Caption);
      ChNode.Data := Pointer(PtrInt(i));
      FNodes[i] := ChNode;
      Secs := FManual.SectionsOf(i);
      for j := 0 to High(Secs) do
      begin
        FNodes[Secs[j]] := FTree.Items.AddChild(ChNode, FManual.Item(Secs[j]).Caption);
        FNodes[Secs[j]].Data := Pointer(PtrInt(Secs[j]));
      end;
    end;
  finally
    FTree.Items.EndUpdate;
  end;
end;

procedure THelpViewer.SetInfo(const S: string);
begin
  FInfo.Caption := S;
end;

procedure THelpViewer.UpdateButtons;
begin
  btnBack.Enabled := FHistPos > 0;
  btnFwd.Enabled := (FHistPos >= 0) and (FHistPos < FHistory.Count - 1);
end;

{ --------------------------------------------------------- rendering --- }

procedure THelpViewer.ClearContent;
begin
  FAnchors.Clear;
  FTables.Clear;
  while FContent.ControlCount > 0 do
    FContent.Controls[FContent.ControlCount - 1].Free;
  FNextTop := 0;
end;

procedure THelpViewer.Place(C: TControl);
begin
  Inc(FNextTop, 2);
  C.Top := FNextTop;
  C.Align := alTop;
  C.Parent := FContent;
end;

function THelpViewer.AddText(const S: string; ASize: Integer; AStyle: TFontStyles; AColor: TColor;
  AIndent, ATopSpace: Integer): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.WordWrap := True;
  Result.AutoSize := True;
  Result.Caption := S;
  Result.Font.Size := ASize;
  Result.Font.Style := AStyle;
  Result.Font.Color := AColor;
  Result.ShowAccelChar := False;
  Result.BorderSpacing.Left := Px(18) + AIndent;
  Result.BorderSpacing.Right := Px(18);
  Result.BorderSpacing.Top := ATopSpace;
  Place(Result);
end;

function THelpViewer.AddLink(const ACaption, ATarget: string; AIndent: Integer; ABold: Boolean): THelpLink;
begin
  Result := THelpLink.Create(Self);
  Result.Target := ATarget;
  Result.WordWrap := True;
  Result.AutoSize := True;
  Result.Caption := ACaption;
  Result.ShowAccelChar := False;
  Result.Font.Size := FBaseSize;
  Result.Font.Color := LinkColor;
  if ABold then Result.Font.Style := [fsUnderline, fsBold]
  else Result.Font.Style := [fsUnderline];
  Result.Cursor := crHandPoint;
  Result.Hint := 'Gå til ' + ATarget;
  Result.OnClick := @LinkClick;
  Result.BorderSpacing.Left := Px(18) + AIndent;
  Result.BorderSpacing.Right := Px(18);
  Result.BorderSpacing.Top := Px(2);
  Place(Result);
end;

procedure THelpViewer.AddAnchor(const AID: string; C: TControl);
begin
  FAnchors.AddObject(AID, C);
end;

procedure THelpViewer.AddBox(const S: string; AKind: THelpBlockKind);
var
  P: TPanel;
  L: TLabel;
  T: string;
begin
  P := TPanel.Create(Self);
  P.AutoSize := True;
  P.BevelOuter := bvNone;
  P.BorderStyle := bsSingle;
  P.Caption := '';
  P.ParentColor := False;
  case AKind of
    hbFormula: P.Color := FormulaBg;
    hbNote: P.Color := NoteBg;
  else
    P.Color := WarnBg;
  end;
  P.BorderSpacing.Left := Px(18);
  P.BorderSpacing.Right := Px(18);
  P.BorderSpacing.Top := Px(8);
  Place(P);
  L := TLabel.Create(Self);
  L.WordWrap := True;
  L.AutoSize := True;
  L.ShowAccelChar := False;
  L.Font.Size := FBaseSize;
  case AKind of
    hbFormula:
      begin
        L.Font.Name := {$IFDEF WINDOWS}'Consolas'{$ELSE}'Monospace'{$ENDIF};
        T := S;
      end;
    hbNote: T := 'Bemærk: ' + HelpPlainText(S, True);
  else
    T := 'Advarsel: ' + HelpPlainText(S, True);
  end;
  if AKind = hbWarning then L.Font.Color := TColor($00004080);
  L.Caption := StringReplace(T, #10, LineEnding, [rfReplaceAll]);
  L.BorderSpacing.Around := Px(8);
  L.Align := alTop;
  L.Parent := P;
end;

function THelpViewer.WrapLines(ACanvas: TCanvas; const S: string; AWidth: Integer): TStringArray;
var
  Words: TStringArray;
  Line: string;
  i, n: Integer;
begin
  Result := nil;
  n := 0;
  Words := SplitChar(S, ' ');
  Line := '';
  for i := 0 to High(Words) do
  begin
    if Words[i] = '' then Continue;
    if (Line <> '') and (ACanvas.TextWidth(Line + ' ' + Words[i]) > AWidth) then
    begin
      SetLength(Result, n + 1);
      Result[n] := Line;
      Inc(n);
      Line := Words[i];
    end
    else if Line = '' then Line := Words[i]
    else Line := Line + ' ' + Words[i];
  end;
  SetLength(Result, n + 1);
  Result[n] := Line;
end;

procedure THelpViewer.LayoutTable(G: TStringGrid);
var
  Avail, c, r, Total, W, Lines, LineH, PadX, PadY, H: Integer;
  Nat: array of Integer;
begin
  if G.ColCount < 1 then Exit;
  PadX := Px(6);
  PadY := Px(3);
  FMeasure.Canvas.Font.Assign(G.Font);
  Avail := FBox.ClientWidth - Px(40) - Px(4);
  if Avail < Px(320) then Avail := Px(320);
  SetLength(Nat, G.ColCount);
  Total := 0;
  for c := 0 to G.ColCount - 1 do
  begin
    Nat[c] := Px(40);
    for r := 0 to G.RowCount - 1 do
    begin
      if r = 0 then FMeasure.Canvas.Font.Style := [fsBold] else FMeasure.Canvas.Font.Style := [];
      Nat[c] := Max(Nat[c], FMeasure.Canvas.TextWidth(G.Cells[c, r]) + 2 * PadX + 2);
    end;
    Inc(Total, Nat[c]);
  end;
  if Total > Avail then
  begin
    { kolonner skaleres, men korte kolonner beholder deres naturlige bredde }
    W := 0;
    for c := 0 to G.ColCount - 1 do
    begin
      Nat[c] := Max(Min(Nat[c], Px(90)), Round(Nat[c] * Avail / Total));
      Inc(W, Nat[c]);
    end;
    c := 0;
    for r := 1 to G.ColCount - 1 do
      if Nat[r] > Nat[c] then c := r;
    Nat[c] := Max(Px(60), Nat[c] - (W - Avail));
  end;
  for c := 0 to G.ColCount - 1 do
    G.ColWidths[c] := Nat[c];
  LineH := FMeasure.Canvas.TextHeight('Ag') + 1;
  H := 0;
  for r := 0 to G.RowCount - 1 do
  begin
    if r = 0 then FMeasure.Canvas.Font.Style := [fsBold] else FMeasure.Canvas.Font.Style := [];
    Lines := 1;
    for c := 0 to G.ColCount - 1 do
      Lines := Max(Lines, Length(WrapLines(FMeasure.Canvas, G.Cells[c, r], G.ColWidths[c] - 2 * PadX)));
    G.RowHeights[r] := Lines * LineH + 2 * PadY + 1;
    Inc(H, G.RowHeights[r]);
  end;
  G.Height := H + Px(4);
end;

procedure THelpViewer.AddTable(const S: string);
var
  G: TStringGrid;
  Rows, Cells: TStringArray;
  r, c, NC: Integer;
begin
  Rows := SplitChar(S, #10);
  if Length(Rows) = 0 then Exit;
  NC := 1;
  for r := 0 to High(Rows) do
    NC := Max(NC, Length(SplitChar(Rows[r], '|')));
  G := TStringGrid.Create(Self);
  G.FixedCols := 0;
  G.RowCount := Max(2, Length(Rows));
  G.FixedRows := 1;
  G.ColCount := NC;
  G.Font.Size := FBaseSize;
  G.DefaultDrawing := False;
  G.Options := [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine];
  G.FocusRectVisible := False;
  G.TabStop := False;
  G.ScrollBars := ssNone;
  G.BorderStyle := bsSingle;
  G.Flat := True;
  G.OnDrawCell := @GridDrawCell;
  G.OnMouseWheel := @GridWheel;
  for r := 0 to High(Rows) do
  begin
    Cells := SplitChar(Rows[r], '|');
    for c := 0 to High(Cells) do
      G.Cells[c, r] := HelpPlainText(Cells[c], True);
  end;
  G.BorderSpacing.Left := Px(18);
  G.BorderSpacing.Right := Px(18);
  G.BorderSpacing.Top := Px(8);
  G.Anchors := [akLeft, akTop];
  Place(G);
  FTables.Add(G);
  LayoutTable(G);
end;

procedure THelpViewer.GridDrawCell(Sender: TObject; aCol, aRow: Integer; aRect: TRect;
  aState: TGridDrawState);
var
  G: TStringGrid;
  Lines: TStringArray;
  i, Y, LineH: Integer;
begin
  G := TStringGrid(Sender);
  if aRow = 0 then
  begin
    G.Canvas.Brush.Color := HeadBg;
    G.Canvas.Font.Style := [fsBold];
  end
  else
  begin
    G.Canvas.Brush.Color := clWindow;
    G.Canvas.Font.Style := [];
  end;
  G.Canvas.Font.Color := clWindowText;
  G.Canvas.FillRect(aRect);
  Lines := WrapLines(G.Canvas, G.Cells[aCol, aRow], aRect.Right - aRect.Left - 2 * Px(6));
  LineH := G.Canvas.TextHeight('Ag') + 1;
  Y := aRect.Top + Px(3);
  G.Canvas.Brush.Style := bsClear;
  for i := 0 to High(Lines) do
  begin
    G.Canvas.TextOut(aRect.Left + Px(6), Y, Lines[i]);
    Inc(Y, LineH);
  end;
  G.Canvas.Brush.Style := bsSolid;
end;

procedure THelpViewer.GridWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint; var Handled: Boolean);
begin
  FBox.VertScrollBar.Position := FBox.VertScrollBar.Position - WheelDelta div 120 * Px(60);
  Handled := True;
end;

procedure THelpViewer.BoxResize(Sender: TObject);
var
  i: Integer;
begin
  if (FTables = nil) or (FMeasure = nil) then Exit;
  for i := 0 to FTables.Count - 1 do
    LayoutTable(TStringGrid(FTables[i]));
end;

procedure THelpViewer.RenderLinks(Links: TStringList);
var
  i, Idx: Integer;
  ID: string;
begin
  if Links.Count = 0 then Exit;
  AddText('Krydshenvisninger:', FBaseSize - 1, [fsBold], MutedColor, 0, Px(8));
  for i := 0 to Links.Count - 1 do
  begin
    ID := Links.Names[i];
    Idx := FManual.IndexOf(ID);
    if Idx >= 0 then
      AddLink('→ ' + FManual.Item(Idx).Caption, ID, Px(12))
    else
      AddLink('→ ' + Links.ValueFromIndex[i], ID, Px(12));
  end;
end;

procedure THelpViewer.RenderBlocks(Sec: THelpSection; Links: TStringList);
var
  i, r: Integer;
  Rows: TStringArray;
  B: THelpBlock;
begin
  for i := 0 to High(Sec.Blocks) do
  begin
    B := Sec.Blocks[i];
    HelpExtractLinks(B.Text, Links);
    case B.Kind of
      hbPara: AddText(HelpPlainText(B.Text, True), FBaseSize, [], clWindowText, 0, Px(6));
      hbSub: AddText(HelpPlainText(B.Text, False), FBaseSize + 1, [fsBold], clWindowText, 0, Px(12));
      hbFormula, hbNote, hbWarning: AddBox(B.Text, B.Kind);
      hbTable: AddTable(B.Text);
      hbBullets:
        begin
          Rows := SplitChar(B.Text, #10);
          for r := 0 to High(Rows) do
            AddText('•  ' + HelpPlainText(Rows[r], True), FBaseSize, [], clWindowText, Px(14),
              IfThen(r = 0, Px(6), Px(2)));
        end;
    end;
  end;
end;

procedure THelpViewer.RenderTOC;
var
  i, j: Integer;
  S: THelpSection;
  Secs: TIntegerDynArray;
  L: TLabel;
begin
  FContent.DisableAutoSizing;
  try
    ClearContent;
    L := AddText(EESuiteAppName + ' – ' + ManualTitle, FBaseSize + 8, [fsBold], clWindowText, 0, Px(14));
    AddAnchor(TOCKey, L);
    AddText('Version ' + EESuiteVersion + '. Hardware, Analog, RF & PCB Engineering Suite.', FBaseSize,
      [], MutedColor, 0, Px(2));
    AddText('Manualen dækker de tolv fagmoduler, de tolv hurtigberegnere i Værktøjer-fanen og ' +
      'eksportformaterne. Klik på et kapitel eller en sektion nedenfor eller i træet til venstre. ' +
      'Brug Tilbage og Frem (Alt+← og Alt+→) til at bevæge dig i historikken, og søgefeltet (Ctrl+F) ' +
      'til at finde et emne på tværs af alle kapitler. F1 i hovedvinduet åbner manualen ved kapitlet ' +
      'for den aktive fane.', FBaseSize, [], clWindowText, 0, Px(10));
    for i := 0 to FManual.Count - 1 do
    begin
      S := FManual.Item(i);
      if not S.IsChapter then Continue;
      AddLink('Kapitel ' + S.ID + ': ' + S.Title, S.ID, 0, True).BorderSpacing.Top := Px(12);
      Secs := FManual.SectionsOf(i);
      for j := 0 to High(Secs) do
        AddLink(FManual.Item(Secs[j]).Caption, FManual.Item(Secs[j]).ID, Px(22));
    end;
    AddText(' ', FBaseSize, [], clWindowText, 0, Px(12));
  finally
    FContent.EnableAutoSizing;
  end;
  FPage := TOCKey;
end;

{ Kapitelside: titel, indledning og hurtig-indholdsfortegnelse med uddrag.
  Hver sektion vises på sin egen side, fordi GTK2/X11 ikke kan placere
  kontroller mere end 32767 pixel nede i et panel (et helt kapitel kan
  blive længere end det). }
procedure THelpViewer.RenderChapter(ChIndex: Integer);
var
  Ch: THelpSection;
  Secs: TIntegerDynArray;
  j, Pv, Nx: Integer;
  L: TLabel;
  Links: TStringList;
  Ex: string;
begin
  Ch := FManual.Item(ChIndex);
  if Ch = nil then Exit;
  Links := TStringList.Create;
  FContent.DisableAutoSizing;
  try
    ClearContent;
    AddLink('Indholdsfortegnelse', TOCKey, 0).Font.Size := FBaseSize - 1;
    L := AddText('Kapitel ' + Ch.ID + ': ' + Ch.Title, FBaseSize + 8, [fsBold], clWindowText, 0, Px(8));
    AddAnchor(Ch.ID, L);
    RenderBlocks(Ch, Links);
    Secs := FManual.SectionsOf(ChIndex);
    if Length(Secs) > 0 then
    begin
      AddText('I dette kapitel:', FBaseSize + 1, [fsBold], clWindowText, 0, Px(14));
      for j := 0 to High(Secs) do
      begin
        AddLink(FManual.Item(Secs[j]).Caption, FManual.Item(Secs[j]).ID, Px(12), True).BorderSpacing.Top := Px(8);
        Ex := FManual.Item(Secs[j]).BodyPlain;
        if Length(Ex) > 220 then
        begin
          Ex := Copy(Ex, 1, HelpUtf8Start(Ex, 220) - 1);
          Ex := Copy(Ex, 1, LastDelimiter(' ', Ex) - 1) + ' …';
        end;
        AddText(Ex, FBaseSize - 1, [], MutedColor, Px(26), Px(1));
      end;
    end;
    RenderLinks(Links);
    AddText(' ', FBaseSize, [], clWindowText, 0, Px(10));
    AddLink('Til toppen ↑', Ch.ID, 0);
    Pv := FManual.PrevChapter(ChIndex);
    Nx := FManual.NextChapter(ChIndex);
    if Pv >= 0 then AddLink('← Forrige kapitel: ' + FManual.Item(Pv).Caption, FManual.Item(Pv).ID, 0);
    if Nx >= 0 then AddLink('Næste kapitel: ' + FManual.Item(Nx).Caption + ' →', FManual.Item(Nx).ID, 0);
    AddLink('Indholdsfortegnelse', TOCKey, 0);
    AddText(' ', FBaseSize, [], clWindowText, 0, Px(16));
  finally
    FContent.EnableAutoSizing;
    Links.Free;
  end;
  FPage := Ch.ID;
end;

{ Sektionsside: kapitlets hurtig-indholdsfortegnelse øverst, sektionen og
  navigation (til toppen, forrige/næste, kapitel, indholdsfortegnelse) nederst }
procedure THelpViewer.RenderSection(Index: Integer);
var
  Ch, S: THelpSection;
  Secs: TIntegerDynArray;
  j: Integer;
  L: TLabel;
  Links: TStringList;
begin
  S := FManual.Item(Index);
  if (S = nil) or S.IsChapter then Exit;
  Ch := FManual.Item(S.ChapterIdx);
  Links := TStringList.Create;
  FContent.DisableAutoSizing;
  try
    ClearContent;
    AddLink('Kapitel ' + Ch.ID + ': ' + Ch.Title, Ch.ID, 0).Font.Size := FBaseSize - 1;
    Secs := FManual.SectionsOf(S.ChapterIdx);
    for j := 0 to High(Secs) do
      if Secs[j] = Index then
        AddText('▸ ' + FManual.Item(Secs[j]).Caption, FBaseSize - 1, [fsBold], clWindowText, Px(12), Px(2))
      else
        AddLink(FManual.Item(Secs[j]).Caption, FManual.Item(Secs[j]).ID, Px(12)).Font.Size := FBaseSize - 1;
    L := AddText(S.Caption, FBaseSize + 6, [fsBold], clWindowText, 0, Px(16));
    AddAnchor(S.ID, L);
    RenderBlocks(S, Links);
    RenderLinks(Links);
    AddText(' ', FBaseSize, [], clWindowText, 0, Px(10));
    AddLink('Til toppen ↑', S.ID, 0);
    if Index > 0 then
      AddLink('← Forrige: ' + FManual.Item(Index - 1).Caption, FManual.Item(Index - 1).ID, 0);
    if Index < FManual.Count - 1 then
      AddLink('Næste: ' + FManual.Item(Index + 1).Caption + ' →', FManual.Item(Index + 1).ID, 0);
    AddLink('Kapiteloversigt: ' + Ch.Caption, Ch.ID, 0);
    AddLink('Indholdsfortegnelse', TOCKey, 0);
    AddText(' ', FBaseSize, [], clWindowText, 0, Px(16));
  finally
    FContent.EnableAutoSizing;
    Links.Free;
  end;
  FPage := S.ID;
end;

procedure THelpViewer.RenderSearch(const Q: string);
var
  Hits: THelpHits;
  i, Ch: Integer;
  S: THelpSection;
  L: TLabel;
  Where: string;
begin
  Hits := FManual.Search(Q);
  FContent.DisableAutoSizing;
  try
    ClearContent;
    L := AddText('Søgeresultater for "' + Q + '"', FBaseSize + 6, [fsBold], clWindowText, 0, Px(14));
    AddAnchor(SearchPrefix + Q, L);
    if Length(Hits) = 0 then
      AddText('Ingen sektioner indeholder alle søgeordene. Prøv færre eller kortere ord, fx "i2c" ' +
        'i stedet for "i2c pull-up-modstand", eller brug indholdsfortegnelsen.', FBaseSize, [],
        clWindowText, 0, Px(8))
    else
      AddText(Format('%d sektioner fundet, bedste match først. Klik for at hoppe til sektionen.',
        [Length(Hits)]), FBaseSize, [], MutedColor, 0, Px(4));
    for i := 0 to High(Hits) do
    begin
      S := FManual.Item(Hits[i].Index);
      Ch := FManual.ChapterOf(Hits[i].Index);
      if S.IsChapter then Where := 'kapitel'
      else Where := 'i kapitel ' + FManual.Item(Ch).Caption;
      AddLink(S.Caption + '   (' + Where + ')', S.ID, 0, True).BorderSpacing.Top := Px(12);
      if Hits[i].Excerpt <> '' then
        AddText(Hits[i].Excerpt, FBaseSize - 1, [], MutedColor, Px(14), Px(2));
    end;
    AddText(' ', FBaseSize, [], clWindowText, 0, Px(16));
  finally
    FContent.EnableAutoSizing;
  end;
  FPage := SearchPrefix + Q;
  SetInfo(Format('Søgning: %d resultater for "%s".', [Length(Hits), Q]));
end;

{ -------------------------------------------------------- navigation --- }

procedure THelpViewer.SelectTreeFor(Index: Integer);
var
  N: TTreeNode;
begin
  if (Index >= 0) and (Index < Length(FNodes)) then N := FNodes[Index]
  else N := FTOCNode;
  if N = nil then Exit;
  FSyncTree := True;
  try
    if N.Parent <> nil then N.Parent.Expand(False)
    else if N <> FTOCNode then N.Expand(False);
    FTree.Selected := N;
    N.MakeVisible;
  finally
    FSyncTree := False;
  end;
end;

procedure THelpViewer.ScrollToAnchor(const AID: string);
var
  k: Integer;
  C: TControl;
begin
  k := FAnchors.IndexOf(AID);
  if k < 0 then
  begin
    FBox.VertScrollBar.Position := 0;
    Exit;
  end;
  C := TControl(FAnchors.Objects[k]);
  FBox.VertScrollBar.Position := Max(0, C.Top - C.BorderSpacing.Top);
end;

procedure THelpViewer.ShowPage(const Key: string);
var
  Idx: Integer;
begin
  if Copy(Key, 1, Length(SearchPrefix)) = SearchPrefix then
  begin
    if FPage <> Key then RenderSearch(Copy(Key, Length(SearchPrefix) + 1, MaxInt));
    FPendingScroll := Key;
    FSyncTree := True;
    try
      FTree.Selected := nil;
    finally
      FSyncTree := False;
    end;
  end
  else
  begin
    Idx := FManual.IndexOf(Key);
    if Idx < 0 then
    begin
      if FPage <> TOCKey then RenderTOC;
      FPendingScroll := TOCKey;
      SelectTreeFor(-1);
    end
    else
    begin
      if FPage <> Key then
      begin
        if FManual.Item(Idx).IsChapter then RenderChapter(Idx)
        else RenderSection(Idx);
      end;
      { hver side starter øverst, så hurtig-indholdsfortegnelsen ses }
      FPendingScroll := '';
      SelectTreeFor(Idx);
      SetInfo(FManual.Item(Idx).Caption);
    end;
  end;
  FBox.HandleNeeded;
  FContent.HandleNeeded;
  ScrollToAnchor(FPendingScroll);
  { igen når layoutet er færdigt (ombrudte etiketter får først endelig højde dér) }
  Application.QueueAsyncCall(@AsyncScroll, 0);
end;

procedure THelpViewer.AsyncScroll(Data: PtrInt);
begin
  if FPendingScroll <> '' then ScrollToAnchor(FPendingScroll);
end;

procedure THelpViewer.NavigateToSection(const TargetSectionID: string; AddToHistory: Boolean);
var
  Key: string;
begin
  Key := TargetSectionID;
  if (Key = '') or ((FManual.IndexOf(Key) < 0) and
    (Copy(Key, 1, Length(SearchPrefix)) <> SearchPrefix)) then Key := TOCKey;
  if AddToHistory then
  begin
    while FHistory.Count > FHistPos + 1 do
      FHistory.Delete(FHistory.Count - 1);
    if (FHistory.Count = 0) or (FHistory[FHistory.Count - 1] <> Key) then
      FHistory.Add(Key);
    FHistPos := FHistory.Count - 1;
  end;
  ShowPage(Key);
  UpdateButtons;
end;

function THelpViewer.ContentHeight: Integer;
begin
  Result := FContent.Height;
end;

procedure THelpViewer.GoBack;
begin
  if FHistPos <= 0 then Exit;
  Dec(FHistPos);
  ShowPage(FHistory[FHistPos]);
  UpdateButtons;
end;

procedure THelpViewer.GoForward;
begin
  if FHistPos >= FHistory.Count - 1 then Exit;
  Inc(FHistPos);
  ShowPage(FHistory[FHistPos]);
  UpdateButtons;
end;

procedure THelpViewer.FocusSearch;
begin
  if edSearch.CanFocus then edSearch.SetFocus;
  edSearch.SelectAll;
end;

procedure THelpViewer.DoSearch(const Q: string);
begin
  if Trim(Q) = '' then
  begin
    SetInfo('Skriv et eller flere søgeord.');
    Exit;
  end;
  NavigateToSection(SearchPrefix + Trim(Q));
end;

procedure THelpViewer.AsyncNavigate(Data: PtrInt);
begin
  if FPendingNav <> '' then NavigateToSection(FPendingNav);
  FPendingNav := '';
end;

procedure THelpViewer.LinkClick(Sender: TObject);
begin
  { Navigationen udskydes, fordi linket selv fjernes, når siden bygges om }
  FPendingNav := THelpLink(Sender).Target;
  Application.QueueAsyncCall(@AsyncNavigate, 0);
end;

procedure THelpViewer.TreeChange(Sender: TObject; Node: TTreeNode);
var
  Idx: PtrInt;
  Key: string;
begin
  if FSyncTree or (Node = nil) then Exit;
  Idx := PtrInt(Node.Data);
  if Idx < 0 then Key := TOCKey
  else Key := FManual.Item(Idx).ID;
  { en markering, der blot følger den viste side, må ikke afkorte historikken }
  if (FHistPos >= 0) and (FHistPos < FHistory.Count) and (FHistory[FHistPos] = Key) then Exit;
  NavigateToSection(Key);
end;

procedure THelpViewer.BackClick(Sender: TObject);
begin
  GoBack;
end;

procedure THelpViewer.FwdClick(Sender: TObject);
begin
  GoForward;
end;

procedure THelpViewer.TOCClick(Sender: TObject);
begin
  NavigateToSection(TOCKey);
end;

procedure THelpViewer.SearchClick(Sender: TObject);
begin
  DoSearch(edSearch.Text);
end;

procedure THelpViewer.SearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    DoSearch(edSearch.Text);
  end;
end;

procedure THelpViewer.HTMLClick(Sender: TObject);
var
  F: string;
begin
  F := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'EESuitePro_Brugermanual.html';
  try
    SaveHelpHTML(F);
  except
    on E: Exception do
    begin
      MessageDlg('HTML-manual', 'Kunne ikke skrive ' + F + ': ' + E.Message, mtError, [mbOK], 0);
      Exit;
    end;
  end;
  SetInfo('HTML-manual gemt: ' + F + ' (åbner browser ...)');
  Application.ProcessMessages;
  if OpenDocument(F) or OpenURL('file://' + StringReplace(F, '\', '/', [rfReplaceAll])) then
    SetInfo('HTML-manual åbnet i browseren: ' + F)
  else
    SetInfo('HTML-manualen er gemt, men browseren kunne ikke startes: ' + F);
end;

procedure THelpViewer.SaveHTMLClick(Sender: TObject);
var
  D: TSaveDialog;
begin
  D := TSaveDialog.Create(Self);
  try
    D.Title := 'Gem HTML-manual';
    D.Filter := 'HTML (*.html)|*.html|Alle filer|*';
    D.DefaultExt := 'html';
    D.FileName := 'EESuitePro_Brugermanual.html';
    D.Options := D.Options + [ofOverwritePrompt];
    if not D.Execute then Exit;
    try
      SaveHelpHTML(D.FileName);
      SetInfo('HTML-manual gemt: ' + D.FileName);
    except
      on E: Exception do
        MessageDlg('HTML-manual', 'Kunne ikke gemme: ' + E.Message, mtError, [mbOK], 0);
    end;
  finally
    D.Free;
  end;
end;

{ ========================================================== THelpForm === }

constructor THelpForm.Create(AOwner: TComponent);
begin
  inherited CreateNew(AOwner, 1);
  Caption := EESuiteAppName + ' – ' + ManualTitle;
  Width := Min(Px(1180), Screen.WorkAreaWidth - Px(60));
  Height := Min(Px(800), Screen.WorkAreaHeight - Px(60));
  Position := poScreenCenter;
  Constraints.MinWidth := Px(700);
  Constraints.MinHeight := Px(450);
  KeyPreview := True;
  OnKeyDown := @FormKeyDown;
  FViewer := THelpViewer.Create(Self);
  FViewer.Parent := Self;
  FViewer.Align := alClient;
end;

destructor THelpForm.Destroy;
begin
  if GHelpForm = Self then GHelpForm := nil;
  inherited Destroy;
end;

procedure THelpForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_LEFT) and (ssAlt in Shift) then
  begin
    FViewer.GoBack;
    Key := 0;
  end
  else if (Key = VK_RIGHT) and (ssAlt in Shift) then
  begin
    FViewer.GoForward;
    Key := 0;
  end
  else if (Key = VK_F) and (ssCtrl in Shift) then
  begin
    FViewer.FocusSearch;
    Key := 0;
  end
  else if (Key = VK_ESCAPE) and (Shift = []) then
  begin
    Key := 0;
    Close;
  end;
end;

{ ------------------------------------------------------ indhold ---- }

procedure AddHelpChapter1(M: THelpManual);
begin
  M.Chapter('1', 'Velkommen og hurtigstart', 'introduktion oversigt start');
  M.Para(
    'EE-Suite Pro er en samling ingeniørberegnere til svagstrøm, analog elektronik, RF,' +
    ' printdesign, effektelektronik og indlejrede systemer. Programmet samler de beregninger,' +
    ' man ellers laver i regneark, applikationsnoter og håndregning, i ét værktøj med fælles' +
    ' indtastning, fælles E-serie-afrunding og fælles eksport til SPICE, stykliste og C-header.');
  M.Para(
    'Dette kapitel forklarer, hvordan programmet er bygget op, hvordan en typisk opgave løses' +
    ' fra specifikation til færdige komponenter, og hvordan brugerfladen betjenes.');
  M.Section('1.1', 'Formål og opbygning af EE-Suite Pro', 'moduler faner opbygning arkitektur motor');
  M.Para(
    'Programmet består af tolv fagmoduler og en fane med tolv hurtigberegnere. Hvert modul' +
    ' ligger i sin egen fane i hovedvinduet og har sine egne under-faner. Modulerne er' +
    ' uafhængige af hinanden (bortset fra at Modul 7 kan sende et anti-aliasing-krav til Modul' +
    ' 1), men bruger de samme fælles kerner til talindtastning, E-serier, kompleks matematik og eksport.');
  M.Table(
    'Fane | Modul | Indhold | Kapitel' +
    #10 +
    'Værktøjer | Hurtigberegnere | Enheder, AWG, dBm, dB-typer, Y-Δ og dæmpningsled, delere,' +
    ' RC-attenuator, køling, batteri, RC-tid og NE555, kabelfald, passive filtre | 2' +
    #10 +
    '1 Op-Amp & Filtre | Modul 1 | Aktiv filtersyntese og op-amp-bibliotek med 13 koblinger | 3' +
    #10 +
    '2 PCB & SI | Modul 2 | Impedans, feltløser, tab og S-parametre, timing, IPC-2152, vias,' +
    ' spiralspoler | 4' +
    #10 +
    '3 PDN & SMPS | Modul 3 | PDN, switch-mode-effekttrin, kompensation, snubber, termik | 5' +
    #10 +
    '4 EMC/ESD | Modul 4 | Knæfrekvens, udstråling, crosstalk, skærmning, ferritperler,' +
    ' CM-drossel, ESD | 6' +
    #10 +
    '5 HV & Isolation | Modul 5 | Creepage og clearance, slidser, Paschen | 7' +
    #10 +
    '6 RF & Link | Modul 6 | Impedanstilpasning, link budget, kaskade | 8' +
    #10 +
    '7 Mixed-signal | Modul 7 | ENOB, S&H-indsvingning, referencedrift, oversampling | 9' +
    #10 +
    '8 Sensorer | Modul 8 | Wheatstone-bro, NTC, Pt100, termoelement, 4-20 mA, lock-in | 10' +
    #10 +
    '9 Diskret | Modul 9 | MOSFET, BJT, spoler, Pierce, 555, Zener og LDO | 11' +
    #10 +
    '10 Digital I/O | Modul 10 | I²C, RS-485, CAN, logikniveauer, debounce og reset | 12' +
    #10 +
    '11 Batteri | Modul 11 | Strømprofil og levetid, pulslast, ladning, NTC og UVLO | 13' +
    #10 +
    '12 PID & PLL | Modul 12 | PID-regulator og PLL-loopfilter | 14');
  M.Para(
    'Se [[2|Værktøjer-fanen]] for hurtigberegnerne og [[15|kapitel 15]] for eksportformater,' +
    ' projektfiler og verifikation.');
  M.Sub('Arkitektur');
  M.Para(
    'Hvert modul består af to dele. Motoren (filerne uEngine_*.pas og uCore_*.pas) indeholder' +
    ' al matematik og har ingen afhængighed til brugerfladen, så den kan genbruges i' +
    ' konsolprogrammer og testprogrammer. Brugerfladen (filerne uUI_*.pas) er en efterkommer' +
    ' af den fælles basisklasse TEEModuleFrame fra uUI_ModuleBase.pas. Basisklassen definerer,' +
    ' hvordan et modul gemmer og indlæser sin tilstand i projektfilen, hvordan det bidrager' +
    ' til SPICE-netliste, stykliste og C-header, og hvordan det modtager den globale E-serie.');
  M.Para(
    'Hele brugerfladen er bygget i kode uden .lfm-filer og bruger kun Lazarus'' egne' +
    ' komponentbiblioteker (LCL, FCL og TAChart). Programmet kan derfor oversættes uændret på' +
    ' Windows og Linux.');
  M.Sub('Automatisk genberegning');
  M.Para(
    'Du behøver ikke trykke på en beregn-knap. Når et felt ændres, starter en kort timer (ca.' +
    ' ¼ sekund), og derefter regnes modulet igen. Felter med ugyldigt indhold farves røde, og' +
    ' tooltippen viser fejlen. Et felt med gyldigt indhold viser den fortolkede værdi i' +
    ' tooltippen, fx 4,7 kΩ for 4k7.');
  M.Note(
    'Resultaterne er altid baseret på de værdier, der står i felterne lige nu. Et rødt felt' +
    ' bruger modulets standardværdi, indtil det er rettet, og resultattabellen viser en' +
    ' fejlmeddelelse, hvis en kombination af værdier ikke giver mening.');
  M.Section('1.2', 'Arbejdsgang: fra specifikation til komponentvalg, simulering og eksport', 'arbejdsgang workflow eksempel eksport simulering');
  M.Para(
    'En typisk opgave følger de samme trin, uanset modul. Eksemplet her er et 4. ordens' +
    ' Butterworth-lavpasfilter på 1 kHz, men fremgangsmåden er den samme for en PLL, en' +
    ' I²C-bus eller et dæmpningsled.');
  M.Bullets(
    'Skriv specifikationen ned: knækfrekvens, forstærkning, tilladt ripple, tolerance på' +
    ' komponenterne og hvilket signalniveau kredsløbet skal klare.' +
    #10 +
    'Vælg det modul, der dækker opgaven, og den rigtige under-fane. Hold markøren over et felt' +
    ' for at se, hvordan det tolkes.' +
    #10 +
    'Vælg E-serie. Den globale E-serie i værktøjslinjen styrer modstandene i alle moduler.' +
    ' Kondensatorer og spoler har deres egen serie i de moduler, hvor det er relevant, fordi' +
    ' de sjældent fås finere end E12 eller E24.' +
    #10 +
    'Læs resultattabellen og graferne. Sammenlign altid den ideelle værdi med E-serie-værdien.' +
    ' Afvigelsen vises enten direkte i tabellen eller som en ekstra kurve.' +
    #10 +
    'Kør en toleranceanalyse, hvor modulet har en (fx Monte Carlo i Modul 1), og vurdér, om' +
    ' resultatet holder over komponenternes tolerance.' +
    #10 +
    'Eksportér SPICE-netlisten (Ctrl+E) og kør den i ngspice eller LTspice som en uafhængig' +
    ' kontrol. Netlisten bruger de afrundede E-serie-værdier.' +
    #10 +
    'Eksportér styklisten (BOM) og C-headeren (Ctrl+H), og gem projektet (Ctrl+S), så designet' +
    ' kan genskabes senere.');
  M.Para(
    'Eksportfunktionerne er samlet i menuen Fil og i værktøjslinjen. SPICE-netlisten laves for' +
    ' den aktive fane, mens styklisten og C-headeren samler bidrag fra alle moduler.' +
    ' Detaljerne står i [[15.1|afsnit 15.1]] og [[15.2|afsnit 15.2]].');
  M.Warning(
    'Programmet er et beregningsværktøj. Det erstatter ikke databladet, en målt prototype' +
    ' eller en godkendelse efter en standard. Kontrollér altid kritiske værdier, især i' +
    ' [[7|Modul 5]] (sikkerhedsafstande), før de bruges i et produkt.');
  M.Section('1.3', 'Brugergrænseflade, High-DPI og tastaturgenveje', 'genveje tastatur f1 ctrl dpi skalering brugerflade statuslinje');
  M.Para(
    'Hovedvinduet har fra oven: menulinje, værktøjslinje, fanerne for modulerne og nederst en' +
    ' statuslinje. Værktøjslinjen har knapper til nyt projekt, åbn og gem, den globale E-serie' +
    ' for modstande, eksport (SPICE, BOM CSV, BOM Markdown og C-header) og knappen Hjælp, der' +
    ' åbner denne manual.');
  M.Para(
    'I hvert modul står indtastningerne i en venstre kolonne med fast bredde, som kan rulles' +
    ' lodret. Til højre står resultattabellen og graferne. Mellem dem sidder en splitter, som' +
    ' du kan trække i. Graferne kan zoomes ved at trække et rektangel med musen og nulstilles' +
    ' med et klik.');
  M.Sub('Tastaturgenveje');
  M.Table(
    'Genvej | Funktion' +
    #10 +
    'F1 | Åbn brugermanualen ved kapitlet for den aktive fane' +
    #10 +
    'F2 | Gå til Værktøjer-fanen' +
    #10 +
    'Ctrl+N | Nyt projekt (alle moduler nulstilles til standardværdier)' +
    #10 +
    'Ctrl+O | Åbn projektfil (.eeproj.json)' +
    #10 +
    'Ctrl+S | Gem projekt' +
    #10 +
    'Ctrl+Shift+S | Gem projekt som' +
    #10 +
    'Ctrl+E | Eksportér SPICE-netliste for den aktive fane' +
    #10 +
    'Ctrl+H | Eksportér C99-header for alle moduler' +
    #10 +
    'Ctrl+W | Fælles worst-case-indstillinger (tolerancer, TK og temperaturområde)' +
    #10 +
    'Ctrl+K | Komponentdatabase (op-amps, MOSFET''er, ADC''er, TVS-dioder, krystaller og batterier)' +
    #10 +
    'Ctrl+R | Designrapport (HTML) for det aktive modul, udvalgte moduler eller hele projektet' +
    #10 +
    'Ctrl+Q | Afslut' +
    #10 +
    'Alt+← / Alt+→ | Tilbage og frem i manualen' +
    #10 +
    'Ctrl+F | Gå til søgefeltet i manualen' +
    #10 +
    'Esc | Luk manualvinduet');
  M.Sub('High-DPI');
  M.Para(
    'Programmet bruger Application.Scaled og skalerer alle mål med funktionen Px fra' +
    ' uUI_ModuleBase.pas, som regner ud fra skærmens DPI i forhold til 96 DPI. Ved 150 %' +
    ' skalering på Windows bliver felter, kolonner og skrift derfor 1,5 gange større, uden at' +
    ' layoutet bryder. Programmet bruger 0 % CPU i hvile, fordi genberegning kun sker, når et' +
    ' felt ændres.');
  M.Sub('Talindtastning');
  M.Para(
    'Alle talfelter forstår ingeniørnotation. Se [[2.1|afsnit 2.1]] for den fulde syntaks.' +
    ' Kort sagt kan du skrive 4k7, 4R7, 100n, 2u2, 1Meg eller 1,5e-6, og både komma og punktum' +
    ' kan bruges som decimaltegn.');
  M.Sub('FPU-undtagelser');
  M.Para(
    'Programmet maskerer floating point-undtagelser (division med nul, overløb og ugyldige' +
    ' operationer) på alle platforme, så Windows og Linux opfører sig ens. Hver analyse' +
    ' kontrollerer selv sine resultater og viser en dansk fejlmeddelelse i stedet for at gå' +
    ' ned, hvis en indtastning er uden for modellens område.');
  M.Section('1.4', 'Fælles worst-case (min/typ/max)', 'worst case worst-case min typ max tolerance tk ppm temperaturkoefficient temperatur' + ' hjørne corner rss følsomhed bidrag dominerende omgivelsestemperatur');
  M.Para(
    'Knappen Worst-case... i værktøjslinjen (Ctrl+W, også i menuen Værktøjer) åbner de fælles' +
    ' indstillinger, som flere moduler bruger til at regne et min/typ/max-bånd ud ved siden af' +
    ' den nominelle værdi. Indstillingerne gemmes i projektfilen under settings → worstCase.' +
    ' Ældre projektfiler indlæses med standardværdierne.');
  M.Table(
    'Indstilling | Standard | Bruges til' +
    #10 +
    'Modstande: tolerance og TK | ±1 %, ±100 ppm/K | alle modstande i de berørte beregninger' +
    #10 +
    'Kondensatorer: tolerance og TK | ±5 %, ±200 ppm/K | alle kondensatorer i de berørte beregninger' +
    #10 +
    'Spoler: tolerance og TK | ±10 %, ±200 ppm/K | spoler, ferritperler og A_L' +
    #10 +
    'Forsyning | ±5 % | V_in, V_DD, V_CC og arbejdsspænding' +
    #10 +
    'Reference/tærskel: tolerance og TK | ±1 %, ±50 ppm/K | V_ref, tærskler og spændingsreferencer' +
    #10 +
    'Omgivelsestemperatur | −40 … 85 °C | temperaturhjørnerne');
  M.Sub('Metode');
  M.Formula('Afvigelse ved T: d(T) = tol/100 + |TK|·10⁻⁶·|T − 25 °C|');
  M.Para(
    'Hver variabel får værdierne Nom·(1 ± d(T)). Programmet gennemregner alle 2ⁿ' +
    ' fortegnskombinationer ved T_min, 25 °C og T_max (25 °C kun når den ligger i området).' +
    ' Ved mere end 12 variable bruges fortegnet af den partielle afledte i nominelpunktet i' +
    ' stedet; det er eksakt for monotone funktioner som en spændingsdeler. TK''ens fortegn er' +
    ' ukendt for en tilfældig komponent, så den lægges til tolerancen som et symmetrisk bånd.' +
    ' Afhænger resultatet direkte af temperaturen (zenerens TK eller diodens V_f), indgår det' +
    ' både i hjørnerne og som et særskilt bidrag med navnet temperatur.');
  M.Formula('Bidrag: S_i = (F(x_i+) − F(x_i−))/2,   RSS = √(ΣS_i²)');
  M.Para(
    'Kolonnen med største bidrag viser den variabel, der har størst andel af RSS-variansen,' +
    ' med andelen i procent. Det fortæller, hvilken komponent det betaler sig at stramme op.' +
    ' Hjørnerne er garanteret (for de angivne tolerancer); RSS er kun et statistisk estimat og' +
    ' vises ikke som grænse.');
  M.Sub('Hvor det bruges');
  M.Para(
    'Fra Etape 15 bruger alle tolv moduler og alle værktøjer de fælles indstillinger.' +
    ' Resultatet står som en ekstra række i modulets tabel eller rapport med teksten min … max' +
    ' (spredning; mest X), hvor X er det største bidrag.');
  M.Table(
    'Fane | Worst-case-resultat' +
    #10 +
    'Værktøjer | Spændingsdeler, strømdeler, RC-attenuator, køleplade (T_j ved T_max), RC-tid' +
    ' og NE555, kabelfald og passive filtre (f_c)' +
    #10 +
    'Værktøjer → Feedback-deler | V_out min … max med fælles R-tolerance, TK og ΔT (afsnit 2.10)' +
    #10 +
    'Modul 1 | Filterets forstærkning ved referencefrekvensen og f_c i rapporten; Monte Carlo' +
    ' kan bruge den fælles tolerance + TK' +
    #10 +
    'Modul 2 | Sporets temperatur, modstand, spændingsfald og I²R ved T_min og T_max' +
    #10 +
    'Modul 3 | SMPS-ripple og spidsstrøm over V_in, L og C_out; kompensatorens f_c og' +
    ' fasemargin; T_j ved T_min og T_max' +
    #10 +
    'Modul 4 | Ferritperlens dæmpning og CM-drosslens L, SRF og margin' +
    #10 +
    'Modul 5 | Clearance og creepage ved arbejdsspænding · (1 + forsyningstolerance)' +
    #10 +
    'Modul 6 | Indskudstab og return loss for tilpasningsnetværket ved f0' +
    #10 +
    'Modul 7 | S&H-indsvingning i LSB; referencedrift med fælles reference-tolerance og TK' +
    #10 +
    'Modul 8 | Broens nuloffset (mV/V og µε), NTC-målefejl og 4–20 mA-sløjfens compliance-margin' +
    #10 +
    'Modul 9 | Pierce-pulling og negativ modstand, 555, zener, LDO-T_j og SOA-T_j over T_min … T_max' +
    #10 +
    'Modul 10 | I²C, RS-485 fail-safe-spænding, debounce- og reset-tider' +
    #10 +
    'Modul 11 | Ladestrøm fra R_prog, lade-IC''ens T_j, pulslastens kondensator og UVLO' +
    #10 +
    'Modul 12 | PID-koefficienter og fasemargin; PLL-sløjfens f_c og fasemargin');
  M.Sub('Brug fælles indstillinger i et modul');
  M.Para(
    'Faner, der har deres egne tolerancefelter (feedback-deleren, referencedriften i Modul 7,' +
    ' pulslastens kondensator og UVLO i Modul 11 og Monte Carlo i Modul 1), har et' +
    ' afkrydsningsfelt Brug fælles worst-case-indstillinger, som er slået til som standard.' +
    ' Når det er slået til, er felterne gråtonede og viser de fælles værdier. Fjern fluebenet' +
    ' for at indtaste databladsværdier. Et projekt gemt før Etape 15 indlæses med fluebenet' +
    ' fjernet, så de gemte værdier bruges uændret.');
  M.Para(
    'Felter uden afkrydsningsfelt (zenerens V_Z-tolerance, UVLO''s I_hys-tolerance og NTC''ens' +
    ' R- og β-tolerance) har stadig forrang for tolerancen. TK og temperaturområde kommer' +
    ' altid fra de fælles indstillinger.');
  M.Note(
    'Referencedriften i Modul 7 bruger som standard den fælles reference-tolerance (1 %, 50' +
    ' ppm/K). En præcisionsreference er ofte langt bedre; fjern fluebenet og indtast' +
    ' databladets værdier.');
  M.Note(
    'Worst-case dækker kun de nævnte komponenter. Andre fejl, for eksempel op-ampens offset,' +
    ' ADC''ens INL eller ældning, skal lægges til. Kontrollér altid de tolerancer, du' +
    ' indtaster, mod databladet for de faktiske komponenter.');
  M.Para(
    'Verifikation: beregningerne er sammenlignet med en uafhængig Python-implementering, der' +
    ' gennemregner alle hjørner direkte. Afvigelsen er under 10⁻¹³ relativt. Alle nominelle' +
    ' værdier i worst-case-rækkerne er kontrolleret mod modulernes egne analyser, og filterets' +
    ' forstærkning ligger altid uden for Monte Carlo-spredningen. Fuzz-test (43.500 tilfælde i' +
    ' Etape 14 og 9.280 i Etape 15) gav ingen undtagelser.');
  M.Note(
    'Filterets f_c findes med fortegnsmetoden på et frekvensgitter. For Chebyshev og' +
    ' elliptiske filtre kan rippel i pasbåndet give spring, som metoden ikke fanger; rapporten' +
    ' skriver det.');
  M.Section('1.5', 'Komponentdatabase', 'komponentdatabase database komponent bibliotek op-amp mosfet adc tvs krystal batteri' + ' datablad vælg gem import eksport json ee_components');
  M.Para(
    'Komponentdatabasen samler databladsværdier for op-amps, MOSFET''er, ADC''er, TVS-dioder,' +
    ' krystaller og batterier. Den åbnes med knappen Komponenter i værktøjslinjen, med Ctrl+K' +
    ' eller fra menuen Værktøjer. Listen viser én kategori ad gangen med søgning i navn,' +
    ' producent og note, og under listen står alle felter for den valgte komponent.');
  M.Para(
    'Databasen har to slags komponenter. Indbyggede komponenter er eksempler med typiske' +
    ' databladsværdier og kan ikke ændres; brug Kopiér som ny for at lave en egen version.' +
    ' Egne komponenter oprettes med Ny..., kan redigeres og slettes og gemmes automatisk i' +
    ' ee_components.json i brugerens konfigurationsmappe (stien står nederst i vinduet).');
  M.Sub('Vælg en komponent i et modul');
  M.Para('Grupperne med databladsværdier har knapperne Vælg fra database... og Gem i database...:');
  M.Table(
    'Modul og fane | Gruppe | Felter, der udfyldes' +
    #10 +
    'Modul 1, Aktiv filtersyntese | Op-amp | GBW, A_OL, slew rate, e_n, i_n, 1/f-hjørner og' +
    ' udgangens og CM-områdets afstand til skinnerne' +
    #10 +
    'Modul 4, ESD | TVS-diode | V_BR, R_dyn, C_TVS og bidirektionel (TVS slås til)' +
    #10 +
    'Modul 7, ENOB-budget / S&H / Oversampling | ADC | Opløsning, V_FS, f_s, INL, DNL, SFDR,' +
    ' C_SH og R_switch' +
    #10 +
    'Modul 9, MOSFET | MOSFET (datablad) | V_th, V_gp, Q_g, Q_gs, Q_gd, R_g,int, C_oss,' +
    ' R_DS(on), α og T_J,max' +
    #10 +
    'Modul 9, Pierce | Krystal (datablad) | f, C_L, C0, C_m, ESR og drive level' +
    #10 +
    'Modul 11, Strømprofil / Pulslast | Batteri / Batteri og last | Kemi, kapacitet og' +
    ' selvafladning / R_int');
  M.Para(
    'Felter, som er ukendte i databasen (tomme), ændres ikke, og statuslinjen skriver hvor' +
    ' mange. Kontrollér dem. Gem i database... gemmer modulets aktuelle værdier som en egen' +
    ' komponent, så den kan genbruges i andre projekter.');
  M.Sub('Deling og projektmappe');
  M.Para(
    'Importér JSON... og Eksportér JSON... flytter egne komponenter mellem computere eller' +
    ' lægger en kopi i projektmappen. En import erstatter egne komponenter med samme navn og' +
    ' springer navne over, som allerede bruges af en indbygget komponent.');
  M.Warning(
    'De indbyggede værdier er typiske eller maksimale værdier fra producenternes datablade og' +
    ' er kun ment som udgangspunkt. Kontrollér altid mod det aktuelle datablad, især ved den' +
    ' driftsspænding, strøm og temperatur, du bruger (fx R_DS(on) ved din V_GS og C_TVS ved' +
    ' din spænding).');
  M.Section('1.6', 'Designrapport (HTML/PDF)', 'rapport designrapport dokumentation html pdf udskriv projektmappe advarsler grafer stykliste');
  M.Para(
    'Fil → Designrapport (HTML)... (Ctrl+R) eller knappen Rapport i værktøjslinjen laver en' +
    ' rapport, der dokumenterer beregningen. Vælg det aktive modul, alle moduler eller' +
    ' udvalgte moduler, og skriv titel, forfatter og en note om formål og revision. Titel,' +
    ' forfatter og note gemmes i projektfilen.');
  M.Para(
    'Rapporten er én selvstændig HTML-fil, som foreslås gemt i projektmappen ved siden af' +
    ' projektfilen. Den indeholder:');
  M.Bullets(
    'forside med projekt, dato, programversion og de fælles indstillinger (E-serie og worst-case)' +
    #10 +
    'et sammendrag af alle advarsler i de valgte moduler' +
    #10 +
    'for hver fane: indtastningerne pr. gruppe, resultattabellerne og graferne (som billeder i filen)' +
    #10 +
    'modulets stykliste');
  M.Para(
    'Rapporten viser præcis det, der står i programmet, så beregn og kontrollér først. Felter,' +
    ' der er låst (fx af de fælles worst-case-indstillinger), står med grå tekst. Gem som PDF' +
    ' ved at åbne rapporten i browseren og vælge Udskriv → Gem som PDF; hvert modul starter på' +
    ' en ny side.');
  M.Section('1.7', 'Forbindelser mellem moduler', 'send til modul overfør forbindelse modul 2 modul 3 modul 4 modul 7 modul 1 modul 9' + ' crosstalk ledningsbåren emi mosfet anti-aliasing');
  M.Para(
    'Knapperne Send til Modul X overfører resultater, så du ikke skal taste dem igen.' +
    ' Målmodulet åbnes, og statuslinjen fortæller, hvad der blev overført.');
  M.Table(
    'Fra | Til | Hvad' +
    #10 +
    'Modul 7, Anti-aliasing & S/H | Modul 1, Krav | Anti-aliasing-krav (pasbånd, stopbånd og' +
    ' dæmpning) til ordensberegningen' +
    #10 +
    'Modul 3, SMPS-effekttrin | Modul 4, Ledningsbåren EMI | Indgangsstrømmens bølgeform,' +
    ' f_sw, D, dal- og topstrøm, V_in,min, P_out og η' +
    #10 +
    'Modul 2, Impedans | Modul 4, Crosstalk | Kantkoblet microstrip eller stripline: W, S, H,' +
    ' H2, kobbertykkelse, ε_r og linjelængden fra fanen Tab & S-parametre' +
    #10 +
    'Modul 9, MOSFET | Modul 3, SMPS-effekttrin | R_DS(on) ved den beregnede T_J og en' +
    ' ækvivalent skiftetid (gennemsnit af tænd- og sluk-overlap)');
  M.Note(
    'Modul 9 regner skiftetiden ved sit eget arbejdspunkt (V_DS, I_D, gate-driver). Brug samme' +
    ' arbejdspunkt som i Modul 3, ellers passer skiftetiden ikke. Løber MOSFET''en termisk' +
    ' løbsk, sendes intet.');
end;

procedure AddHelpChapter2(M: THelpManual);
begin
  M.Chapter('2', 'Værktøjer-fanen: 12 hurtigberegnere og kernefunktioner', 'værktøjer hurtigberegner tools');
  M.Para(
    'Fanen Værktøjer samler de små beregninger, man laver mange gange om dagen. Den har tolv' +
    ' under-faner. Alle indstillinger gemmes i projektfilen under nøglen tools_eseries. Fanen' +
    ' har ingen SPICE-, BOM- eller header-eksport; brug de store moduler til det.');
  M.Para(
    'Den globale E-serie i værktøjslinjen styrer modstandsserien i spændingsdeleren,' +
    ' dæmpningsleddene, NE555, de passive filtre og feedback-deleren. Kondensator- og' +
    ' spoleserier vælges i hver under-fane.');
  M.Section('2.1', 'Enhedsparser og enhedskonvertering (AWG, dBm, W, V)', 'parser ingeniørnotation 4k7 4r7 awg mm2 dbm dbw vrms vpp z0 præfiks mil cmil');
  M.Para(
    'Enhedsparseren i uCore_UnitParser.pas bruges af alle talfelter i programmet. Den' +
    ' returnerer aldrig en undtagelse; et ugyldigt felt bliver blot rødt.');
  M.Table(
    'Skrivemåde | Betydning | Eksempel' +
    #10 +
    'SI-præfiks som suffiks | p n u µ m k M G T | 100n = 100·10⁻⁹, 50m = 0,05' +
    #10 +
    'Præfiks som decimaltegn (IEC 60062) | 4k7, 2u2, 1M5 | 4k7 = 4700, 2u2 = 2,2·10⁻⁶' +
    #10 +
    'R som decimaltegn | 4R7, R47 | 4,7 og 0,47' +
    #10 +
    'Mega | M, meg, MEG | 1Meg = 1M = 10⁶ (m er milli)' +
    #10 +
    'Mikro | u, µ eller μ | 10u = 10µ' +
    #10 +
    'Enhed efter tallet | Ohm, Ω, F, H, Hz, V, A, W, s, S | 4,7 kΩ og 4.7kOhm er det samme' +
    #10 +
    'Decimaltegn | komma eller punktum | 1,5 og 1.5' +
    #10 +
    'Videnskabelig notation | e eller E | 1.5e-6');
  M.Warning(
    'Store og små bogstaver betyder noget for præfikset: m er milli og M er mega. Skriv 1Meg,' +
    ' hvis du vil være helt sikker på mega.');
  M.Sub('Præfikstabel og E-serie-syntese');
  M.Para(
    'Under-fanen Enheder & E-serie viser den indtastede værdi med alle SI-præfikser og den' +
    ' nærmeste værdi i alle E-serier fra E6 til E192 med afvigelse og tolerance. Se' +
    ' [[2.2|afsnit 2.2]] for E-serie-syntesen.');
  M.Sub('AWG-tabel');
  M.Para(
    'AWG (American Wire Gauge) er en logaritmisk skala, hvor diameteren falder med en fast' +
    ' faktor pr. nummer. Tabellen går fra 0000 (4/0) til AWG 40. Du kan angive et AWG-nummer,' +
    ' et tværsnit eller en diameter, og programmet finder nærmeste AWG.');
  M.Formula(
    'd(n) = 0,127 mm · 92^((36 − n)/39)' +
    #10 +
    'A = π·d²/4        R'' = ρ_Cu / A   (ρ_Cu = 17,241 nΩ·m ved 20 °C)' +
    #10 +
    'cmil = (d / 1 mil)²   (1 mil = 25,4 µm)');
  M.Para('For 0000, 000 og 00 bruges n = −3, −2 og −1. AWG 10 giver 2,588 mm, 5,261 mm² og 3,277 mΩ/m.');
  M.Sub('Effekt- og spændingsniveauer');
  M.Para(
    'Omregningen mellem dBm, dBW, W, mW, Vrms, Vpk, Vpp, dBV, dBu og dBµV kræver en' +
    ' referenceimpedans Z0. Vælg 50 Ω (RF), 75 Ω (video og kabel-TV), 600 Ω (klassisk audio og' +
    ' telefoni) eller skriv din egen værdi. Omregningen forudsætter et sinussignal.');
  M.Formula(
    'P = 1 mW · 10^(dBm/10)        Vrms = √(P · Z0)' +
    #10 +
    'Vpk = √2 · Vrms        Vpp = 2√2 · Vrms' +
    #10 +
    'dBV = 20·log10(Vrms / 1 V)    dBu = 20·log10(Vrms / 0,7746 V)    dBµV = dBV + 120');
  M.Para(
    'Eksempel: 0 dBm i 50 Ω er 223,6 mV rms, 316,2 mV top og 632,5 mV top-top. I 600 Ω er 0' +
    ' dBm præcis 0 dBu.');
  M.Section('2.2', 'E-serie-lommeregner (E6–E192, serie/parallel og låst komponent)', 'e-serie e6 e12 e24 e48 e96 e192 serie parallel kombination låst tolerance iec 60063');
  M.Para(
    'E-serierne er defineret i IEC 60063. Hver serie deler en dekade i n logaritmisk lige' +
    ' store trin, så nabo-værdierne ligger tættere end komponenternes tolerance. E6 hører til' +
    ' ±20 %, E12 til ±10 %, E24 til ±5 %, E48 til ±2 %, E96 til ±1 % og E192 til ±0,5 % og' +
    ' bedre. E6–E24 har to betydende cifre og historisk afrundede værdier (fx 2,7 og 4,7);' +
    ' E48–E192 har tre cifre.');
  M.Formula('E-trin ≈ 10^(k/n), k = 0 … n−1, afrundet efter IEC 60063');
  M.Para(
    'Lommeregneren finder nærmeste værdi i den valgte serie og viser afvigelsen i procent. Med' +
    ' kombination kan den finde det bedste par af to komponenter i serie, i parallel eller' +
    ' begge dele. Det giver ofte en fejl på under 0,1 % med E24-dele, hvilket er nyttigt, når' +
    ' en præcisionsværdi skal laves af lagerkomponenter.');
  M.Formula(
    'Serie: R = R1 + R2        Parallel: R = R1·R2 / (R1 + R2)' +
    #10 +
    'Kondensatorer: serie og parallel bytter formel');
  M.Sub('Låst komponent');
  M.Para(
    'Feltet Låst komponent låser den ene af de to komponenter til en bestemt værdi, fx fordi' +
    ' du har en rulle 10 kΩ på hylden. Programmet finder så den bedste partner til netop den' +
    ' værdi. Skriv 0 for at lade begge komponenter være frie.');
  M.Note(
    'Den globale E-serie i værktøjslinjen påvirker kun modstandsfelter i modulerne.' +
    ' Kondensatorer og spoler har deres egen serie, fordi de sjældent fås i E96.');
  M.Section('2.3', 'Omregning mellem dB-typer', 'db dbm dbv dbu dbµv dbfs dbc kohærent inkohærent sum forhold');
  M.Para(
    'Decibel er et logaritmisk forhold. Effektforhold bruger 10·log10, spændings- og' +
    ' strømforhold bruger 20·log10. De to giver kun samme tal, når spændingerne måles over' +
    ' samme impedans.');
  M.Formula('Effekt: G = 10·log10(P2/P1)        Spænding: G = 20·log10(V2/V1)');
  M.Table(
    'Enhed | Reference | Bemærkning' +
    #10 +
    'dBm | 1 mW | RF- og telekomniveau' +
    #10 +
    'dBW | 1 W | dBW = dBm − 30' +
    #10 +
    'dBV | 1 Vrms | Uafhængig af impedans' +
    #10 +
    'dBu | 0,7746 Vrms | 1 mW i 600 Ω; dBu = dBV + 2,218' +
    #10 +
    'dBµV | 1 µVrms | EMC-målinger; i 50 Ω er dBµV = dBm + 106,99' +
    #10 +
    'dBFS | ADC/DAC fuld skala | 0 dBFS er en sinus med topværdi lig fuld skala' +
    #10 +
    'dBc | Bærebølgen | Spurs og harmoniske relativt til bærebølgen');
  M.Sub('Summering af niveauer');
  M.Para(
    'Uafhængige støjkilder eller signaler med forskellig frekvens adderes inkohærent' +
    ' (effekterne lægges sammen). Signaler med samme frekvens og fase adderes kohærent' +
    ' (spændingerne lægges sammen). Det kohærente resultat er værste tilfælde.');
  M.Formula(
    'Inkohærent: L = 10·log10( Σ 10^(Li/10) )' +
    #10 +
    'Kohærent (i fase): L = 20·log10( Σ 10^(Li/20) )');
  M.Para(
    'Eksempel: −10, −10 og −13 dB giver inkohærent −6,02 dB. To ens niveauer giver +3,01 dB' +
    ' inkohærent og +6,02 dB kohærent.');
  M.Para(
    'Skriv niveauerne i feltet adskilt af semikolon, fx −10; −10; −13. Feltet for dBFS tager' +
    ' fuldskala som sinussens topværdi, så 0 dBFS svarer til V_FS/√2 rms.');
  M.Section('2.4', 'Netværkskonvertering: Y ↔ Δ og dæmpningsled', 'stjerne trekant y delta wye pi t bridged l-pad dæmpningsled attenuator return loss');
  M.Para(
    'Under-fanen Y-Δ & dæmpningsled har to dele: omregning mellem stjerne og trekant og design' +
    ' af resistive dæmpningsled.');
  M.Sub('Stjerne ↔ trekant');
  M.Para(
    'Omregningen virker med komplekse impedanser, så den kan bruges til både modstande og' +
    ' reaktanser ved en bestemt frekvens. Indtast real- og imaginærdel for hver gren.');
  M.Formula(
    'Y → Δ:  Z_ab = (Za·Zb + Zb·Zc + Zc·Za) / Zc   (og cyklisk)' +
    #10 +
    'Δ → Y:  Za = Z_ab·Z_ca / (Z_ab + Z_bc + Z_ca)  (og cyklisk)');
  M.Para('Eksempel: en stjerne med 10, 20 og 30 Ω giver en trekant med 110, 55 og 36,67 Ω.');
  M.Sub('Dæmpningsled');
  M.Para(
    'Programmet designer Pi-, T-, Bridged-T- og L-led ud fra dæmpning A i dB og kilde- og' +
    ' lastimpedans. K er effektforholdet 10^(A/10). Pi- og T-led kan tilpasse mellem' +
    ' forskellige impedanser, men kræver da en mindste dæmpning.');
  M.Formula(
    'K = 10^(A/10)        K_min = (√r + √(r − 1))²,  r = Z_max/Z_min' +
    #10 +
    'T-led:  R3 = 2·√(K·Z1·Z2)/(K − 1),  R1 = Z1·(K+1)/(K−1) − R3,  R2 = Z2·(K+1)/(K−1) −' +
    ' R3' +
    #10 +
    'Pi-led: R3 = (K − 1)/2 · √(Z1·Z2/K),  1/R1 = (K+1)/(Z1·(K−1)) − 1/R3  (R2 tilsvarende)' +
    #10 +
    'Bridged-T (Z1 = Z2 = Z0):  R_bro = Z0·(√K − 1),  R_shunt = Z0/(√K − 1)');
  M.Para(
    'Eksempel: et 10 dB Pi-led i 50 Ω giver 96,25 Ω i shunt og 71,15 Ω i serie. Et T-led giver' +
    ' 25,97 Ω i serie og 35,14 Ω i shunt.');
  M.Para(
    'Efter afrunding til E-serie løser programmet leddet med en nodeanalyse og viser den' +
    ' faktiske dæmpning, Z_in, Z_out, return loss på begge sider og effekten i hver modstand' +
    ' ved den angivne indgangseffekt. Brug effekttallet til at vælge modstandenes effektklasse.');
  M.Note(
    'L-leddet er tilpasset på indgangssiden (kilden ser Z_in) med lasten Z_out. Udgangssiden' +
    ' er kun tilpasset i minimum-tab-tilfældet; return loss på udgangen vises, så du kan se,' +
    ' hvor godt den er. Bridged-T findes kun for ens impedanser.');
  M.Para('Til tilpasning uden tab skal du bruge reaktive netværk i [[8.1|Modul 6]].');
  M.Section('2.5', 'Spændingsdeler og strømdeler', 'spændingsdeler strømdeler deler knude last belastning n modstande e-serie optimering thomas');
  M.Para(
    'Spændingsdeleren er en kæde af op til 12 modstande fra V_in til jord, nummereret oppefra.' +
    ' Knude k ligger under R_k, og på hver knude kan der hænge en last til jord. Programmet' +
    ' løser kæden eksakt (tridiagonal ligning løst med Thomas-algoritmen) og viser for hver' +
    ' knude spændingen med og uden last, og for hver modstand spænding, strøm og effekt.');
  M.Formula(
    'Ubelastet: V_k = V_in · Σ(R_i, i > k) / Σ R_i' +
    #10 +
    'Belastet: G·V = I løses for alle knuder (G er en tridiagonal ledningsmatrix)');
  M.Para('Eksempel: 12 V over tre 10 kΩ giver 8 V og 4 V, 400 µA og 1,6 mW pr. modstand.');
  M.Sub('E-serie-optimering af en 2-R-deler');
  M.Para(
    'Den nederste gruppe finder de bedste par R1 (øverst) og R2 (nederst) i den valgte' +
    ' E-serie, der giver den ønskede udgangsspænding. Søgningen tillader en samlet modstand' +
    ' mellem 1/3 og 3 gange den angivne sum, fordi den rigtige sum sjældent er kritisk, mens' +
    ' forholdet er. De otte bedste par vises med udgangsspænding, fejl og sum.');
  M.Formula('V_out = V_in · R2 / (R1 + R2)');
  M.Sub('Strømdeler');
  M.Para(
    'Strømdeleren har op til 12 parallelle grene og fødes enten af en strømkilde I_in eller af' +
    ' en spændingskilde V_in. Den viser strøm, andel og effekt i hver gren.');
  M.Formula('I_k = I_in · G_k / Σ G_i,   G = 1/R');
  M.Note(
    'Hold lasten mindst 10 gange større end den nederste modstand, hvis delerforholdet skal' +
    ' holde inden for 1 %. Brug den belastede kolonne til at se den faktiske fejl.');
  M.Sub('Worst-case');
  M.Para(
    'Tabellen viser for hver knude V_k min … max med forsyningstolerancen og alle modstande' +
    ' (tolerance + TK over temperaturområdet) og derunder forholdet V_k/V_in med kun' +
    ' modstandene. Se [[1.4|afsnit 1.4]]. Eksempel: 12 V og tre gange 10 kΩ med' +
    ' standardindstillingerne giver V1 = 7,516 … 8,492 V (V_in står for 98 %) og forholdet' +
    ' 0,65929 … 0,67396 (R1 står for 67 %).');
  M.Section('2.6', 'Frekvenskompenseret RC-attenuator', 'rc attenuator probe oscilloskop kompensering trimmer underkompenseret overkompenseret');
  M.Para(
    'En resistiv deler med parasitkapacitet ændrer delingsforholdet med frekvensen. Hvis hver' +
    ' sektion får samme tidskonstant, bliver deleren frekvensuafhængig. Det er princippet i en' +
    ' 10:1-oscilloskopprobe: 9 MΩ i proben over 1 MΩ i scope-indgangen.');
  M.Formula(
    'Kompensation: R_k · C_k = τ for alle sektioner' +
    #10 +
    'DC-forhold = R_n / Σ R_i        HF-forhold = (1/C_n) / Σ (1/C_i)');
  M.Para(
    'Indtast R og strøkapacitet for hver sektion (op til 12), kapaciteten C_in over den' +
    ' nederste sektion og eventuelt en ønsket τ. Med τ = 0 vælger programmet den mindst mulige' +
    ' τ, så ingen sektion får negativ tilføjet kapacitet. Programmet viser den ideelle' +
    ' tilføjede kapacitet, E-serie-værdien og den resulterende HF/DC-afvigelse.');
  M.Para(
    'Eksempel: 9 MΩ med 1 pF over 1 MΩ med 20 pF giver τ = 20 µs. Den øverste sektion skal' +
    ' have 2,222 pF i alt, altså 1,222 pF ekstra. Med 1,2 pF fra E12 er afvigelsen −0,079 dB.');
  M.Para(
    'Grafen viser overføringen med E-serie-værdierne og med C1 for lille (underkompenseret: HF' +
    ' dæmpes mere, firkanter får afrundede forkanter) og for stor (overkompenseret: overshoot)' +
    ' med den valgte procentfejl.');
  M.Note('I praksis er den øverste kondensator en trimmer, som justeres med en firkantkalibrator.');
  M.Section('2.7', 'Effekttab og køleplader', 'køleplade termisk effekttab lineær regulator mosfet tj rth rθjc rθcs rθsa rθja løbskhed');
  M.Para(
    'Under-fanen Effekttab & køling regner effekten i en komponent og den resulterende' +
    ' junction-temperatur. Kilden kan være en lineær regulator, en MOSFET i ledning eller en' +
    ' fast effekt.');
  M.Formula(
    'Lineær regulator: P = (V_in − V_out)·I_last + V_in·I_Q' +
    #10 +
    'MOSFET: P = I_rms² · R_DS(on)(T_J),  R_DS(on)(T_J) = R_DS(on),25 · (1 + α·(T_J − 25 °C))' +
    #10 +
    'Termisk kæde: T_J = T_A + P · (R_θJC + R_θCS + R_θSA)' +
    #10 +
    'Uden køleplade: T_J = T_A + P · R_θJA        P_max = (T_J,max − T_A)/R_θJA' +
    #10 +
    'Største køleplade: R_θSA,max = (T_J,max − T_A)/P − R_θJC − R_θCS');
  M.Para(
    'For MOSFET''en løses ligningen eksakt, fordi tabet stiger med temperaturen. Hvis' +
    ' α·I²·R·R_θ ≥ 1, findes der ingen ligevægt, og programmet melder termisk løbskhed.');
  M.Para(
    'Eksempel: 12 V til 5 V ved 0,5 A og 5 mA hvilestrøm giver 3,56 W. Med 3 + 0,5 + 10 K/W og' +
    ' T_A = 50 °C bliver T_J = 98,1 °C. Uden køleplade (50 K/W) ville T_J være 228 °C, så' +
    ' kølepladen er nødvendig; den må højst være 17,57 K/W.');
  M.Para('Grafen viser T_J over effekt med og uden køleplade sammen med T_J,max og arbejdspunktet.');
  M.Para('For pulserende last med termisk tidskonstant, se [[5.4|termikken i Modul 3]].');
  M.Section('2.8', 'Batterilevetid, RC-tider og NE555', 'batteri levetid hurtigestimat rc opladning afladning schmitt ne555 555 astabil monostabil');
  M.Sub('Batterilevetid (hurtigestimat)');
  M.Para('Hurtigestimatet bruger en aktiv tilstand og en sleep-tilstand med hver sin strøm og varighed.');
  M.Formula(
    'I_avg = (I_a·t_a + I_s·t_s) / (t_a + t_s)' +
    #10 +
    'Levetid = C · udnyttelse / I_avg');
  M.Para(
    'Eksempel: 1000 mAh med 85 % udnyttelse, 20 mA i 1 s og 10 µA i 59 s giver I_avg = 343,2' +
    ' µA og 2477 timer (103 dage). Til flere tilstande, temperatur og selvafladning bruges' +
    ' [[13.1|Modul 11]].');
  M.Sub('RC-tid og Schmitt-oscillator');
  M.Formula(
    'V_C(t) = V_CC + (V_0 − V_CC)·e^(−t/τ),  τ = R·C' +
    #10 +
    'Opladning: t = τ·ln((V_CC − V_0)/(V_CC − V_th))        Afladning: t = τ·ln(V_CC/V_th)' +
    #10 +
    'Schmitt-oscillator: t_H = τ·ln((V_CC − V_T−)/(V_CC − V_T+)),  t_L = τ·ln(V_T+/V_T−)');
  M.Para('Tabellen viser desuden 1τ–5τ (63,2 % til 99,3 % af springet).');
  M.Sub('NE555');
  M.Para('Det ideelle 555 skifter ved 1/3 og 2/3 af V_CC.');
  M.Formula(
    'Astabil: t_H = ln2·(R_A + R_B)·C,  t_L = ln2·R_B·C,  f = 1/(t_H + t_L)' +
    #10 +
    'Monostabil: t = ln3·R·C ≈ 1,1·R·C');
  M.Para(
    'Programmet beregner R_A og R_B for den ønskede frekvens og duty cycle (over 50 %, fordi' +
    ' kondensatoren lader gennem R_A + R_B), afrunder til E-serie og viser den faktiske' +
    ' frekvens og duty cycle. Den første periode efter tænd er længere, fordi kondensatoren' +
    ' starter fra 0 V. Grafen viser V_C(t) og udgangen.');
  M.Para('For CMOS-555, dioder over R_B og ngspice-eksport, se [[11.3|Modul 9]].');
  M.Section('2.9', 'Spændingsfald i kabler og simple passive filtre', 'kabel spændingsfald kobber aluminium mm2 awg iec 60228 rc rl lc filter bode');
  M.Sub('Kabelfald');
  M.Formula(
    'ρ(T) = ρ20 · (1 + α·(T − 20 °C))' +
    #10 +
    'Cu: ρ20 = 17,241 nΩ·m, α = 0,00393/K     Al: ρ20 = 28,264 nΩ·m, α = 0,00403/K' +
    #10 +
    'DC og 1-faset: ΔV = 2·L·I·ρ/A        3-faset (linje-linje): ΔV = √3·L·I·ρ/A');
  M.Para(
    'L er kablets længde én vej. Synteseafsnittet finder det mindste tværsnit, der overholder' +
    ' et største fald (i volt eller procent af kilden), og runder op til næste' +
    ' standardtværsnit efter IEC 60228 (0,5–630 mm²) og til nærmeste AWG.');
  M.Para(
    'Eksempel: kobber ved 20 °C, 10 m, 5 A og 1,5 mm² giver 1,149 V fald. For højst 3 % af 24' +
    ' V kræves 2,395 mm², altså 2,5 mm² eller AWG 13.');
  M.Section('2.10', 'Feedback-deler til regulator (E-serie og worst-case)', 'feedback fb deler regulator ldo buck boost smps vref v_ref r1 r2 worst case rss tolerance' + ' tk ppm temperaturkoefficient i_fb bias udgangsspænding');
  M.Para(
    'Under-fanen Feedback-deler vælger R1 og R2 til en justerbar regulator (LDO eller' +
    ' switch-mode) og viser, hvor meget udgangsspændingen kan afvige i værste fald. R1 sidder' +
    ' mellem V_out og FB-benet, R2 mellem FB og jord.');
  M.Formula('V_out = V_ref · (1 + R1/R2) + I_FB · R1');
  M.Para(
    'Indtast den ønskede V_out, V_ref (V_FB) og dens tolerance over temperatur fra databladet' +
    ' samt den største bias-strøm I_FB. R2 vælges enten ud fra den ønskede strøm i deleren (R2' +
    ' = V_ref/I_deler) eller låses til databladets anbefaling. Programmet finder de bedste' +
    ' E-serie-par og sorterer dem efter worst-case afvigelse.');
  M.Sub('Worst case og RSS');
  M.Para(
    'Hver modstand kan afvige med e_R = tolerance + TK·ΔT. Når Brug fælles' +
    ' worst-case-indstillinger er slået til (standard), kommer tolerance, TK og ΔT = største' +
    ' |T − 25 °C| fra de fælles indstillinger i [[1.4|afsnit 1.4]], og felterne er gråtonede.' +
    ' V_ref-tolerancen er altid modulets egen. Eksemplet nedenfor er regnet med fluebenet' +
    ' fjernet (ΔT = 60 K). R1 og R2 regnes hver sin vej. Worst case findes eksakt ved at regne' +
    ' alle 16 hjørner af V_ref (±), R1 (±), R2 (±) og I_FB (±).');
  M.Formula(
    'e_R = tol_R + |TK|·ΔT        (fx 1 % + 100 ppm/K · 60 K = 1,6 %)' +
    #10 +
    'Følsomhed pr. modstand: k = R1/(R1 + R2) = 1 − V_ref/V_out' +
    #10 +
    'RSS: σ = √(t_ref² + 2·(k·e_R)² + (I_FB·R1/V_out)²)' +
    #10 +
    'Største R-tolerance for et krav: tol_R,max ≈ (krav − |E-fejl| − t_ref −' +
    ' I_FB-bidrag)/(2·k) − TK·ΔT');
  M.Para(
    'Tabellen viser for hver kandidat R1/R2, nominel V_out, E-seriefejlen, V_min…V_max, worst' +
    ' case og RSS i procent, strømmen i deleren og om kravet til V_out er opfyldt.' +
    ' Nøgletallene øverst viser forstærkning, følsomhed, effekt i R1 og R2, I_FB-bidraget og' +
    ' den største R-tolerance, der kan klare kravet. Et eget par (Eget R1 og Eget R2) vises' +
    ' nederst til kontrol. Grafen viser worst-case-båndet for hver kandidat sammen med kravgrænserne.');
  M.Para(
    'Eksempel: 3,3 V fra V_ref = 0,8 V ±1 %, I_FB = 50 nA, 50 µA i deleren, E96 1 % og 100' +
    ' ppm/K over 60 K giver R1 = 35,7 kΩ og R2 = 11,5 kΩ: 3,2835 V nominelt (−0,50 %),' +
    ' 3,1714–3,3997 V i værste fald (±3,90 %) og ±1,98 % RSS. Kravet ±5 % holder; med ±2 % er' +
    ' det umuligt, fordi V_ref-tolerancen, E-fejlen og TK·ΔT allerede bruger budgettet.');
  M.Note(
    'Følsomheden k er altid under 1, så en deler med høj forstærkning (V_out ≫ V_ref) arver' +
    ' næsten hele modstandstolerancen. Ved lav V_out tæt på V_ref dominerer V_ref-tolerancen.' +
    ' Worst case er kontrolleret mod en uafhængig hjørneberegning i 300 tilfældige tilfælde' +
    ' (1800 par) uden afvigelser.');
  M.Note('Beregningen er resistiv. For lange AC-kabler med stor strøm skal reaktansen også med.');
  M.Sub('Passive filtre');
  M.Para(
    'Under-fanen Passive filtre designer RC-, RL- og LC-filtre (lavpas og højpas) ud fra' +
    ' knækfrekvensen og en fast komponent. LC-filtret er et 2. ordens serie-R-L-C med Q fra feltet.');
  M.Formula(
    'RC: f_c = 1/(2π·R·C)        RL: f_c = R/(2π·L)' +
    #10 +
    'LC: f0 = 1/(2π·√(L·C)),  Q = √(L/C)/R,  ζ = 1/(2Q)');
  M.Para(
    'Programmet viser ideel og E-serie-værdi, den faktiske −3 dB-frekvens og fasen der, og et' +
    ' Bode-plot med amplitude og fase for begge. Med Q = 0,7071 (Butterworth) ligger −3' +
    ' dB-frekvensen præcis ved f0.');
  M.Note(
    'Filtrene regnes med ideel kilde og ubelastet udgang. Til aktive filtre af højere orden' +
    ' bruges [[3|Modul 1]].');
end;

procedure AddHelpChapter3(M: THelpManual);
begin
  M.Chapter('3', 'Modul 1: Op-amp og aktive filtre', 'filter op-amp aktive filtre modul 1');
  M.Para(
    'Modul 1 har to under-faner: Aktiv filtersyntese og Op-amp applikationsbibliotek.' +
    ' Filtersyntesen går fra en specifikation til et færdigt kredsløb med E-serie-værdier,' +
    ' analyserer det realiserede kredsløb og eksporterer det. Biblioteket regner 13 klassiske' +
    ' op-amp-koblinger.');
  M.Para(
    'Resultatfanerne for filtret er Bode, Group delay, Step-respons, Pol/nul, Trin &' +
    ' komponenter, Støj & sving og Rapport.');
  M.Section('3.1', 'Filtertyper og approksimationer', 'lavpas højpas båndpas båndstop notch butterworth chebyshev bessel invers elliptisk cauer' + ' orden ripple');
  M.Para(
    'Filtret designes først som en normaliseret lavpas-prototype med knækfrekvens 1 rad/s.' +
    ' Prototypen transformeres derefter til lavpas, højpas, båndpas eller båndstop ved den' +
    ' ønskede frekvens.');
  M.Table(
    'Approksimation | Pasbånd | Stopbånd | Typisk brug' +
    #10 +
    'Butterworth | Maksimalt flad | Monoton, 20·n dB/dekade | Generelt, anti-aliasing' +
    #10 +
    'Chebyshev I | Ripple (angives i dB) | Monoton, stejlere end Butterworth | Skarp overgang' +
    ' hvor ripple accepteres' +
    #10 +
    'Bessel | Flad group delay | Langsom | Pulser og step uden oversving' +
    #10 +
    'Invers Chebyshev | Flad | Ripple med nulpunkter, mindste dæmpning angives | Skarp' +
    ' overgang uden pasbåndsripple' +
    #10 +
    'Elliptisk (Cauer) | Ripple | Ripple med nulpunkter | Stejlest mulige overgang for en given orden');
  M.Para(
    'Bessel og invers Chebyshev normaliseres, så −3 dB-punktet ligger ved den angivne' +
    ' knækfrekvens. Det elliptiske filter beregnes med Landen-transformationen og Jacobis' +
    ' elliptiske funktioner (Orfanidis'' metode).');
  M.Formula(
    'Butterworth: |H(jω)|² = 1 / (1 + (ω/ωc)^(2n))' +
    #10 +
    'Chebyshev I: |H(jω)|² = 1 / (1 + ε²·T_n²(ω/ωc)),  ε = √(10^(R/10) − 1)');
  M.Para(
    'Ordenen kan sættes manuelt eller beregnes ud fra et tolerance-skema (A_p, A_s, pasbånds-' +
    ' og stopbåndskant), se [[3.6|afsnit 3.6]]. Båndpas og båndstop angives med centerfrekvens' +
    ' f0 og båndbredde; ordensfeltet er den samlede orden (et lige tal), og lavpas-prototypen' +
    ' har den halve orden.');
  M.Note(
    'En notch er et båndstopfilter med smal båndbredde. Det realiseres med Twin-T eller med en' +
    ' biquad (KHN eller Tow-Thomas), se [[3.2|afsnit 3.2]].');
  M.Section('3.2', 'Topologier', 'sallen-key mfb multiple feedback khn state variable tow-thomas twin-t notch bootstrap' + ' topologi 1. orden');
  M.Para(
    'Polerne deles i 1. og 2. ordens sektioner (pol-par), og hver sektion realiseres i den' +
    ' valgte topologi.');
  M.Table(
    'Topologi | Sektioner | Egenskaber' +
    #10 +
    'Sallen-Key | LP1, HP1, LP2, HP2 | Ikke-inverterende, få komponenter. Forstærkning via' +
    ' R_f/R_g, gain under 1 via indgangsdeler. Følsom over for gain ved høj Q.' +
    #10 +
    'MFB (Multiple Feedback) | LP1, HP1, LP2, HP2, BP2 | Inverterende, god til høj Q og' +
    ' båndpas (Deliyannis-Friend). Lav følsomhed.' +
    #10 +
    '1. orden inverterende | LP1, HP1 | Bruges til den reelle pol i ulige ordener.' +
    #10 +
    'KHN state-variable | LP2, HP2, BP2, Notch | Tre op-amps, uafhængig indstilling af f0 og' +
    ' Q. Notch via udgangssummer.' +
    #10 +
    'Tow-Thomas | LP2, BP2 direkte, HP2 og Notch via summer | Robust biquad med lav følsomhed,' +
    ' god til høj Q.' +
    #10 +
    'Twin-T | Notch | Passivt T-netværk med bootstrap for justerbar Q.');
  M.Para(
    'Med Lås C vælges kondensatorerne fra E-serien først, og modstandene beregnes. Med Lås R' +
    ' er det omvendt. Lås C er normalt bedst, fordi kondensatorer fås i grovere serier end modstande.');
  M.Formula(
    'Sallen-Key LP2 (enhedsforstærkning): ω0 = 1/√(R1·R2·C1·C2),  Q = √(R1·R2·C1·C2)/(C2·(R1 +' +
    ' R2))' +
    #10 +
    'MFB LP2: H0 = −R2/R1,  ω0 = 1/√(R2·R3·C1·C2)');
  M.Note(
    'Fliege-notch er ikke implementeret, fordi den præcise kobling ikke kunne verificeres.' +
    ' Brug Twin-T eller KHN/Tow-Thomas, som begge er verificeret i ngspice.');
  M.Section('3.3', 'E-serie-afrunding, Q-sortering, MNA-simulering og Monte Carlo', 'mna gbw monte carlo tolerance q-sortering gain fordeling afrunding simulering');
  M.Sub('Afrunding og Q-sortering');
  M.Para(
    'Hver komponent afrundes til den valgte E-serie, og resultattabellen viser både den' +
    ' ideelle og den afrundede værdi. Med Q-sortering placeres 1. ordens sektionen først og' +
    ' derefter 2. ordens sektionerne efter stigende Q. Det mindsker risikoen for klipning i de' +
    ' tidlige trin, fordi høj-Q-trinnene har en top i forstærkningen. Den samlede forstærkning' +
    ' fordeles ligeligt i dB over trinene.');
  M.Sub('MNA-analyse');
  M.Para(
    'Det færdige kredsløb analyseres med kompleks modified nodal analysis (MNA) med de' +
    ' faktiske komponentværdier. Op-amp''en kan være ideel eller have en GBW-model (enkeltpolet' +
    ' med A_OL og GBW). Det er samme netliste, der eksporteres til SPICE, så motor og' +
    ' simulator regner på samme kredsløb.');
  M.Formula('A(s) = A_OL / (1 + s·A_OL/(2π·GBW))');
  M.Para(
    'Resultatet vises som Bode-plot, group delay, step-respons og pol/nul-diagram.' +
    ' GBW-modellen viser, hvor meget en langsom op-amp flytter polerne, især i høj-Q-trin. En' +
    ' tommelfingerregel for Sallen-Key er GBW > 100·Q²·f0.');
  M.Sub('Monte Carlo');
  M.Para(
    'Monte Carlo-analysen varierer alle modstande og kondensatorer inden for deres tolerance' +
    ' (uniform fordeling eller gaussisk med toleransen som 3σ) og viser spredningen som en' +
    ' envelope om Bode-kurven. Antallet af kørsler kan vælges (standard 200).');
  M.Note(
    'Se efter, om envelope-kurven ligger inden for specifikationen. Hvis ikke, vælg en finere' +
    ' E-serie, en anden topologi eller lavere Q pr. trin.');
  M.Section('3.4', 'Digitalisering til biquad-koefficienter', 'digital biquad bilineær tustin prewarp cmsis dsp sos koefficienter c-header samplerate');
  M.Para(
    'Modulet laver en digital tvilling af filtret med den bilineære transformation og' +
    ' frekvens-prewarp ved knækfrekvensen (eller centerfrekvensen). Hver analog sektion bliver' +
    ' en biquad, og koefficienterne skrives i C-headeren.');
  M.Formula(
    's = (2/T)·(z − 1)/(z + 1)  med prewarp: ωa = (2/T)·tan(ωd·T/2)' +
    #10 +
    'Direkte form I: y[n] = b0·x[n] + b1·x[n−1] + b2·x[n−2] − a1·y[n−1] − a2·y[n−2]');
  M.Para(
    'Samplingfrekvensen angives i feltet Samplerate (C-header), standard 48 kHz. Headeren' +
    ' indeholder to arrays med fem koefficienter pr. trin.');
  M.Table(
    'Array | Format | Brug' +
    #10 +
    'FILTER_SOS | {b0, b1, b2, a1, a2} | Egen implementering efter formlen ovenfor' +
    #10 +
    'FILTER_SOS_CMSIS | {b0, b1, b2, −a1, −a2} | arm_biquad_cascade_df1_f32 i CMSIS-DSP, som' +
    ' forventer a-koefficienterne med modsat fortegn');
  M.Warning(
    'Koefficienterne skrives kun, hvis samplingfrekvensen er mere end dobbelt så høj som' +
    ' filtrets højeste relevante frekvens. Ellers skriver headeren en kommentar i stedet.');
  M.Para('Se [[15.2|afsnit 15.2]] for headerens opbygning.');
  M.Section('3.5', 'Op-amp-biblioteket med 13 standardkoblinger', 'op-amp bibliotek tia transimpedans instrumentering in-amp howland støj riso current sense' + ' ensretter peak komparator hysterese summerende differens');
  M.Para(
    'Biblioteket regner 13 koblinger. For hver kobling vælger du op-amp-parametre (GBW, slew' +
    ' rate, A_OL, offset, bias-strøm og støj) og kredsløbets komponenter. Resultatet er' +
    ' forstærkning, noise gain, båndbredde, effektbåndbredde, fejl fra offset og bias og en' +
    ' kort forklaring af formlen.');
  M.Table(
    'Kobling | Hovedformel' +
    #10 +
    'Inverterende | V_out = −(R_f/R_in)·V_in, noise gain 1 + R_f/R_in' +
    #10 +
    'Ikke-inverterende | V_out = (1 + R_f/R_g)·V_in' +
    #10 +
    'Summerende | V_out = −R_f·Σ(V_i/R_i)' +
    #10 +
    'Differens | V_out = (R2/R1)·(V2 − V1) ved R1/R2-matching' +
    #10 +
    'Instrumenteringsforstærker | G = (1 + 2R/R_G)·(R3/R2)' +
    #10 +
    'TIA (transimpedans) | V_out = −I·R_f, C_f ≈ √(C_in/(2π·R_f·GBW)) for 45° fasemargin' +
    #10 +
    'Current-sense | V_out = I·R_shunt·G' +
    #10 +
    'Howland-strømkilde | I_out = V_in/R (med matchede modstande)' +
    #10 +
    'Præcisionsensretter | Halvbølge med to dioder i tilbagekoblingen' +
    #10 +
    'Peak-detektor | Diode og holdekondensator, droop = I_lækage/C' +
    #10 +
    'Komparator med hysterese | V_T± fra positiv tilbagekobling' +
    #10 +
    'Støjberegning | e_n, i_n og 4kTR integreret over båndet med lukket-sløjfe-båndbredden' +
    #10 +
    'R_iso-stabilisering | Nul ved f_z = 1/(2π·R_iso·C_L) genvinder fasemargin med kapacitiv last');
  M.Formula(
    'Lukket-sløjfe-båndbredde: f_−3dB ≈ GBW / noise gain' +
    #10 +
    'Effektbåndbredde: f_p = SR / (2π·V_out,pk)');
  M.Note(
    'Noise gain og ikke signalforstærkningen bestemmer båndbredde, offset-fejl og støj. En' +
    ' inverterende forstærker med gain −1 har noise gain 2.');
  M.Section('3.6', 'Ordensberegning ud fra tolerance-skema', 'orden ordensberegning tolerance-skema tolerance skema ap as pasbåndskant stopbåndskant' + ' selektivitet nødvendig orden buttord cheb1ord ellipord krav');
  M.Para(
    'I praksis kender man kravene og ikke ordenen. Gruppen Krav (tolerance-skema) → nødvendig' +
    ' orden under Filterspecifikation regner den mindste orden ud for alle fem' +
    ' approksimationer på én gang.');
  M.Bullets(
    'A_p: den største dæmpning, der må være i pasbåndet (for Chebyshev I og elliptisk er det' +
    ' ripplen).' +
    #10 +
    'A_s: den mindste dæmpning, der kræves i stopbåndet.' +
    #10 +
    'Lavpas og højpas: pasbåndskant f_p og stopbåndskant f_s.' +
    #10 +
    'Båndpas: f_s1 < f_p1 < f_p2 < f_s2. Båndstop: f_p1 < f_s1 < f_s2 < f_p2. Kanterne byttes' +
    ' automatisk, når du skifter mellem båndpas og båndstop.');
  M.Para(
    'Kanterne omregnes først til en normaliseret selektivitet Ω_s for den tilsvarende' +
    ' lavpas-prototype. For båndpas og båndstop vælges den centerfrekvens f0 mellem kanterne,' +
    ' der giver størst Ω_s, så skævt placerede kanter ikke koster unødig orden.');
  M.Formula(
    'D = (10^(A_s/10) − 1) / (10^(A_p/10) − 1)' +
    #10 +
    'Butterworth: N ≥ log10(D) / (2·log10(Ω_s))' +
    #10 +
    'Chebyshev I og invers Chebyshev: N ≥ arcosh(√D) / arcosh(Ω_s)' +
    #10 +
    'Elliptisk: N ≥ K(k)·K''(k1) / (K''(k)·K(k1)),  k = 1/Ω_s,  k1 = 1/√D');
  M.Para(
    'Bessel har ingen lukket formel og findes numerisk. Hver orden kontrolleres desuden' +
    ' numerisk på programmets egne prototyper, så den viste orden og den viste f_c, f0 og BW' +
    ' altid opfylder skemaet. Ordenerne er sammenholdt med scipy.signal (buttord, cheb1ord,' +
    ' cheb2ord, ellipord) i 334 testtilfælde uden afvigelser.');
  M.Para(
    'Tabellen viser orden, f_c eller f0 og den opnåede dæmpning ved stopbåndskanten. Teksten' +
    ' under tabellen viser den teoretiske (ikke-afrundede) orden, BW og den opnåede dæmpning' +
    ' ved begge kanter. Dobbeltklik på en række, eller tryk Overfør valgt approksimation til' +
    ' design, så sættes approksimation, orden, f_c (eller f0 og BW), ripple og' +
    ' stopbåndsdæmpning i designfelterne.');
  M.Table(
    'Overskydende margin | Betydning' +
    #10 +
    'Pasbånd præcist | Pasbåndskanten rammes præcist, overskuddet fra oprundingen af N lægges' +
    ' i stopbåndet (standard)' +
    #10 +
    'Stopbånd præcist | Stopbåndskanten rammes præcist, overskuddet lægges i pasbåndet' +
    #10 +
    'Midt imellem | Geometrisk midt imellem, så begge kanter får margin');
  M.Para(
    'Med Vis tolerance-skema i Bode-plot tegnes kravene som grønne (pasbånd) og lilla' +
    ' (stopbånd) linjer i amplitudeplottet, regnet fra pasbåndets maksimum. Kurven skal holde' +
    ' sig over den grønne og under den lilla linje.');
  M.Warning(
    'E-serie-afrunding og komponenttolerancer flytter kanterne. Et design, der netop opfylder' +
    ' skemaet ideelt, kan overskride det med et par dB efter afrunding. Læg 2–3 dB ekstra i' +
    ' A_s eller vælg Midt imellem, og kontrollér med Monte Carlo.');
  M.Note(
    'Bessel vælges for lineær fase og step uden oversving, ikke for stejlhed. Selv moderate' +
    ' krav kræver ofte orden over 10, og så viser tabellen > 10.');
  M.Para(
    'Skemaet kan også fyldes fra [[9.2|Modul 7]], der regner anti-aliasing-kravet ud fra' +
    ' opløsning, samplefrekvens og f_max og sender det hertil med ét tryk. Elliptiske filtre' +
    ' er kontrolleret op til 160 dB stopbåndsdæmpning (480 ekstra tilfælde mod scipy inklusive' +
    ' fuldt design).');
  M.Section('3.7', 'Forsyning, udgangssving, single supply-bias og udgangsstøj', 'forsyning enkelt forsyning single supply dobbelt forsyning vref v_ref bias udgangssving' + ' klipning headroom common mode cm rail-to-rail rri rro støj udgangsstøj e_n i_n 1/f' + ' dynamisk område snr afkobling koblingskondensator');
  M.Para(
    'Et filter, der er korrekt på papiret, kan stadig klippe eller være for støjende på et 3,3' +
    ' V- eller 5 V-print. Gruppen Forsyning og udgangssving og fanen Støj & sving regner på' +
    ' det færdige kredsløb med E-serie-værdierne.');
  M.Sub('Forsyning og signalreference');
  M.Para(
    'Vælg dobbelt forsyning (V+ og V−, signalet ligger omkring 0 V) eller enkelt forsyning (V+' +
    ' og GND). Ved enkelt forsyning ligger signalet omkring V_ref, som kan være V+/2, midt i' +
    ' udgangssvinget eller en egen værdi. Alle steder, hvor diagrammet viser GND, skal så' +
    ' forbindes til V_ref.');
  M.Para(
    'Udgangens afstand til skinnerne (V_OH/V_OL ved den aktuelle last) og indgangens common' +
    ' mode-område læses i databladet. En negativ CM-afstand betyder, at indgangen kan gå ud' +
    ' over skinnen (rail-to-rail input).');
  M.Sub('Udgangssving og klipning');
  M.Para(
    'Programmet beregner forstærkningen fra filterets indgang til hver op-amp-udgang og til' +
    ' hver ikke-inverterende indgang over hele plotområdet med en fysisk op-amp-model (GBW og' +
    ' A_OL). Højeste top forfines mellem gitterpunkterne. Den største tilladte' +
    ' indgangsamplitude er det mindste af:');
  M.Formula(
    'A_ind,max = min( (V_ud,max − V_ref) , (V_ref − V_ud,min) ) / max|H_node(f)|   for alle udgange' +
    #10 +
    'A_ind,max = min( (V_CM,max − V_ref) , (V_ref − V_CM,min) ) / max|H_+ind(f)|   for alle +indgange');
  M.Para(
    'Tabellen viser hver node med maks. forstærkning, frekvens, DC-forstærkning og den' +
    ' amplitude, der får netop den node til at klippe. Interne knuder i KHN- og' +
    ' Tow-Thomas-trin og høj-Q-trin har ofte en top over pasbåndsforstærkningen. Den er tit' +
    ' den egentlige begrænsning og ses ikke på udgangen. Indgangsamplituden i op-amp-gruppen' +
    ' bruges både til slew rate-kontrollen og til klipningskontrollen.');
  M.Sub('Bias ved enkelt forsyning');
  M.Para(
    'Er der en DC-vej fra indgangen til en op-amp-udgang (lavpas, båndstop, KHN), skal' +
    ' indgangens DC-niveau være V_ref, ellers AC-kobles indgangen. V_ref laves med en deler på' +
    ' 2 × R_bias og afkobles. Programmet foreslår kondensatorer, der lægger hjørnefrekvensen' +
    ' en dekade under den laveste signalfrekvens f_L, rundet op til E6:');
  M.Formula('C_afk ≥ 1/(2π·(R_bias/2)·f_L/10)        C_ind ≥ 1/(2π·R_bias·f_L/10)');
  M.Note(
    'V_ref skal være et lavimpedant AC-stel: brug en spændingsfølger efter deleren. Alle R og' +
    ' C, der i diagrammet går til GND, returnerer signalstrøm til V_ref.');
  M.Sub('Udgangsstøj');
  M.Para(
    'Støjen regnes med samme MNA-netliste som frekvensresponsen. For hvert trin løses det' +
    ' adjungerede system Aᵀ·y = e_ud én gang pr. frekvens. Det giver overføringen fra alle' +
    ' støjkilder til trinets udgang på én gang, og bidraget føres videre gennem de' +
    ' efterfølgende trin. Kilderne er:');
  M.Table(
    'Kilde | Spektraltæthed | Indgår som' +
    #10 +
    'Modstand R | 4kT/R  [A²/Hz] | Strømkilde over modstanden' +
    #10 +
    'Op-amp e_n | e_n²·(1 + f_ce/f)  [V²/Hz] | I serie med +indgangen' +
    #10 +
    'Op-amp i_n | i_n²·(1 + f_ci/f)  [A²/Hz] | Fra hver indgang til stel (ukorreleret)');
  M.Para(
    'Kilderne er indbyrdes ukorrelerede og lægges sammen som effekt. RMS-værdien integreres' +
    ' over støjbåndet (som standard plotområdet) på et logaritmisk gitter med 600 punkter.' +
    ' Plottet viser den samlede spektraltæthed og bidragene fra modstande, e_n og i_n, og' +
    ' tabellen viser de fem største enkeltbidrag. Kilden ved filterets indgang regnes kortsluttet.');
  M.Formula(
    'SNR = 20·log10( (A_sig·G/√2) / e_ud,rms )        DR = 20·log10( (A_ind,max·G/√2) /' +
    ' e_ud,rms )');
  M.Para(
    'G er pasbåndsforstærkningen. Dynamisk område (DR) er forholdet mellem det største' +
    ' uforvrængede sinussignal og støjen.');
  M.Note(
    'Kontrol: Udgangsstøjen er sammenlignet med ngspice .noise for 32 filtre (LP, HP, BP og' +
    ' BS, alle fire topologier, Butterworth og Elliptic, 5. eller 4. orden, op-amp med GBW 5' +
    ' MHz, e_n 7 nV/√Hz og i_n 2 pA/√Hz). Største afvigelse i RMS-støj er 0,002 %, i' +
    ' spektraltæthed 0,5 % og i maks. knudeforstærkning 0,004 %.');
end;

procedure AddHelpChapter4(M: THelpManual);
begin
  M.Chapter('4', 'Modul 2: High-speed PCB og signalintegritet', 'pcb si signalintegritet modul 2 impedans');
  M.Para(
    'Modul 2 har seks under-faner: Impedans, Tab & S-parametre, Timing & skew, Strøm' +
    ' (IPC-2152), Vias og Spiralspole. Modulet regner med lukkede formler, som er kalibreret' +
    ' mod en indbygget 2D-feltløser, og kan altid kontrollere resultatet med feltløseren.' +
    ' Knappen Send til Modul 4 (crosstalk) under Impedans sender en kantkoblet geometri til' +
    ' crosstalk-fanen i Modul 4 (se [[1.7|afsnit 1.7]]).');
  M.Section('4.1', 'Kontrolleret impedans og breddesyntese', 'microstrip stripline differentialpar broadside gcpw z0 zdiff impedans syntese solder mask' + ' ruhed εeff');
  M.Para(
    'Strukturerne er microstrip, embedded microstrip, stripline, asymmetrisk stripline,' +
    ' edge-coupled microstrip og stripline, broadside-coupled stripline og GCPW (coplanar' +
    ' waveguide med jord). Resultatet er Z0 eller Zdiff, de lige og ulige impedanser Z0e og' +
    ' Z0o, den effektive dielektricitetskonstant εeff og udbredelsesforsinkelsen i ps/mm.');
  M.Table(
    'Struktur | Lukket formel' +
    #10 +
    'Microstrip | Hammerstad-Jensen med Kirschning-Jansen-dispersion' +
    #10 +
    'Stripline | Wheeler' +
    #10 +
    'Koblet microstrip | Kirschning-Jansen' +
    #10 +
    'Koblet stripline | Cohn' +
    #10 +
    'GCPW | Konform afbildning' +
    #10 +
    'Broadside | Altid feltløseren');
  M.Formula('Udbredelsesforsinkelse: t_pd = √εeff / c0        Zdiff = 2·Z0o');
  M.Para(
    'Solder mask over microstrip sænker impedansen nogle få ohm og er med i modellen.' +
    ' Kobberruhed (Hammerstad, Groisse eller Huray) påvirker tabet, se [[4.3|afsnit 4.3]].');
  M.Sub('Breddesyntese');
  M.Para(
    'Syntesen finder bredden (og for differentielle par afstanden), der giver den ønskede' +
    ' impedans, ved at løse den lukkede formel numerisk. Kontrollér resultatet med' +
    ' feltløseren, især for usædvanlige geometrier.');
  M.Note(
    'Fabrikantens stackup-værktøj kender de faktiske materialer og ætsefaktoren. Brug' +
    ' programmets værdi som startpunkt og bed om en impedanskontrolleret stackup.');
  M.Section('4.2', '2D Laplace-feltløseren', 'feltløser laplace sor gitter kapacitans numerisk lukket formel nøjagtighed');
  M.Para(
    'Knappen Kør 2D feltløser løser Laplace-ligningen for tværsnittet på et ikke-uniformt' +
    ' gitter med SOR (successive over-relaxation). Gitteret er tæt ved lederkanterne, hvor' +
    ' feltet ændrer sig hurtigt. Programmet finder kapacitansen pr. længde med og uden' +
    ' dielektrikum og regner impedans og εeff ud fra dem.');
  M.Formula('Z0 = 1 / (c0 · √(C·C_luft))        εeff = C / C_luft');
  M.Para(
    'For koblede linjer løses både lige og ulige tilstand. Feltløseren konvergerer inden for' +
    ' ca. 0,3 %.');
  M.Table(
    'Struktur (εr = 4,2, w/h 0,5–4) | Største afvigelse, lukket formel mod feltløser' +
    #10 +
    'Microstrip | 1,4 %' +
    #10 +
    'Stripline | 1,1 %' +
    #10 +
    'Asymmetrisk stripline | 2,4 %' +
    #10 +
    'Embedded microstrip | 2,5 %' +
    #10 +
    'Koblet microstrip (Zdiff) | 2,1 %' +
    #10 +
    'Koblet stripline (Zdiff) | 5,2 % i ekstrem geometri, typisk under 2 %' +
    #10 +
    'GCPW | 2,9 %' +
    #10 +
    'Med solder mask | 1,8–4,4 %');
  M.Note(
    'Feltløseren er kvasi-statisk. Den tager ikke højde for dispersion ved meget høje' +
    ' frekvenser, men det gør de lukkede formler for microstrip.');
  M.Section('4.3', 'Højfrekvenstab, kobberruhed og Djordjevic-Sarkar', 'tab s21 s11 s-parametre dielektrisk ledertab skin ruhed huray djordjevic-sarkar tanδ rlgc abcd');
  M.Para(
    'Fanen Tab & S-parametre regner leder- og dielektrisk tab i dB/in op til 20 GHz.' +
    ' Ledertabet bruger Wheelers inkrementelle induktansregel med skin-effekt og en' +
    ' ruhedsfaktor. Dielektrikum modelleres med Djordjevic-Sarkar (kausal, bredbåndet model)' +
    ' eller konstant tanδ.');
  M.Formula(
    'Skin-dybde: δ = √(ρ / (π·f·µ0))' +
    #10 +
    'Dielektrisk tab: α_d ≈ π·f·√εeff·tanδ / c0   (Np/m)' +
    #10 +
    'Hammerstad-ruhed: K = 1 + (2/π)·arctan(1,4·(Δ/δ)²)');
  M.Para(
    'S21 og S11 beregnes fra RLGC-parametrene via ABCD-matricen for linjen mellem kilde og' +
    ' last. Differentielle par regnes i ulige tilstand mod Zref/2. En 50 Ω FR-4-microstrip har' +
    ' ved 10 GHz ca. 0,28 dB/in ledertab og 0,62 dB/in dielektrisk tab.');
  M.Note(
    'Djordjevic-Sarkar er at foretrække over konstant tanδ, fordi den giver en fysisk korrekt' +
    ' (kausal) sammenhæng mellem εr og tab over frekvens.');
  M.Section('4.4', 'Timing, fiber weave skew og meander-længdematching', 'timing skew fiber weave glasfiber lichtenecker meander længdematching rotation');
  M.Para(
    'Glasvævet i FR-4 har en anden εr end harpiksen. Ligger det ene ben i et differentielt par' +
    ' over glasbundter og det andet over harpiks, bliver deres forsinkelse forskellig.' +
    ' Programmet beregner skew ud fra glasandel og vævstype med Lichteneckers logaritmiske' +
    ' blandingsregel og viser, hvordan en rotation af routingen (fx 10°) midler effekten.');
  M.Formula('Lichtenecker: ln εr,eff = v·ln εr,glas + (1 − v)·ln εr,harpiks');
  M.Para(
    'Meander-designeren beregner antal U-sving, der skal til for at forlænge et spor med en' +
    ' given længde, og den forsinkelsesfejl, som koblingen mellem meanderens ben giver. Hold' +
    ' afstanden mellem benene mindst 3–4 gange højden over planet for at holde koblingsfejlen lille.');
  M.Note(
    'Skew mellem benene i et differentielt par omdanner differential-mode til common-mode og' +
    ' øger udstrålingen, se [[6.2|afsnit 6.2]].');
  M.Section('4.5', 'Strømbæreevne, fusing, vias og spiralspoler', 'ipc-2152 ipc-2221 strøm temperaturstigning onderdonk fusing via induktans kapacitans stub' + ' stitching termisk via spiralspole wheeler mohan');
  M.Sub('Strøm (IPC-2152)');
  M.Para(
    'IPC-2152 erstatter de gamle IPC-2221-kurver. Programmet bruger grundformlen fra Brooks og' +
    ' Adam (2015) og korrigerer for printtykkelse, kobbervægt, afstand til et plan, substrat' +
    ' (FR-4, Rogers, PTFE, IMS, Al₂O₃) og omgivelse (luft eller vakuum). IPC-2221 vises til' +
    ' sammenligning og er typisk mere konservativ for indre lag.');
  M.Formula('IPC-2221: I = k · ΔT^0,44 · A^0,725   (A i mil², k = 0,048 ydre, 0,024 indre)');
  M.Para(
    'Desuden vises spændingsfald, I²R-tab og Onderdonks fusing-strøm (den strøm, der smelter' +
    ' sporet på en given tid). Kontrol: 5 A, 100 mil og 1 oz giver 19,98 °C med grundformlen.');
  M.Sub('Vias');
  M.Para(
    'Via-fanen regner induktans, kapacitans, resonans og TDR-impedans for en via,' +
    ' stub-dæmpning (|S21| fra den ubrugte del af viaen), antipad-størrelse, stitching-afstand' +
    ' (λ/20 ved den højeste frekvens), gensidig induktans i via-arrays (Grover) og termisk' +
    ' modstand for termiske vias.');
  M.Formula('L_via = 2·10⁻⁷·h·(ln(4h/d) + 1)  H  (h og d i meter, Johnson og Graham)');
  M.Sub('Spiralspole');
  M.Para(
    'Planare spiralspoler (cirkulær, kvadratisk og hexagonal) regnes med Mohans modificerede' +
    ' Wheeler-formel og den aktuelle-ark-tilnærmelse. Q beregnes med skin-effekt, og SRF ud' +
    ' fra kapacitansen til planet.');
  M.Formula(
    'Mohan: L = µ0·n²·d_avg·c1/2 · (ln(c2/ρ) + c3·ρ + c4·ρ²),  ρ = (d_ud − d_ind)/(d_ud +' +
    ' d_ind)');
end;

procedure AddHelpChapter5(M: THelpManual);
begin
  M.Chapter('5', 'Modul 3: PDN og effektelektronik', 'pdn smps effektelektronik modul 3 strømforsyning');
  M.Para(
    'Modul 3 har fem under-faner: PDN, SMPS-effekttrin, Kompensation, RC-snubber og Termik.' +
    ' Knappen Send til Modul 4 under SMPS-effekttrin sender indgangsstrømmen ved V_in,min til' +
    ' fanen Ledningsbåren EMI i Modul 4 (se [[6.5|afsnit 6.5]]). Knappen Send til Modul 3 i' +
    ' Modul 9''s MOSFET-fane udfylder R_DS(on) kontakt og skiftetiden (se [[1.7|afsnit 1.7]]).' +
    ' Modulet dækker hele vejen fra strømforsyningens effekttrin og regulering til' +
    ' forsyningsnettet på printet og den termiske dimensionering.');
  M.Section('5.1', 'PDN-målimpedans, kondensatorbanker og kavitetsmodel', 'pdn ztarget målimpedans afkobling kondensator esr esl srf antiresonans kavitet okoshi lei plan vrm');
  M.Para(
    'Et forsyningsnet (PDN) skal holde spændingen inden for tolerancen, mens lasten skifter' +
    ' strøm. Kravet udtrykkes som en målimpedans, som |Z(f)| set fra lasten skal ligge under' +
    ' op til den højeste relevante frekvens.');
  M.Formula('Z_target = V_DD · ripple% / ΔI');
  M.Para(
    'Op til 12 kondensatorbanker angives i en tabel med antal, C, ESR, ESL og' +
    ' monteringsinduktans. Programmet viser SRF for hver bank og den samlede impedans sammen' +
    ' med VRM''en (R + L) og planparret.');
  M.Formula('SRF = 1 / (2π·√(L_total·C)),  L_total = ESL + L_mount');
  M.Para(
    'Planparret kan regnes som en simpel kapacitans eller med kavitetsmodellen (Okoshi/Lei' +
    ' dobbeltsum over modes med dielektrisk tab og kobbertab). Kavitetsmodellen viser planets' +
    ' resonanser f_mn, som ofte er dér, hvor målimpedansen overskrides.');
  M.Formula('f_mn = c0/(2√εr) · √((m/a)² + (n/b)²)');
  M.Para('Antiresonanstoppe og frekvensbånd, hvor Z_target overskrides, listes i tabellen.');
  M.Note(
    'I kavitetsmodellen sidder alle kondensatorer ved observationsporten.' +
    ' Spredningsinduktansen til kondensatorer længere væk skal lægges i L_mount.');
  M.Section('5.2', 'SMPS-effekttrin', 'buck boost buck-boost flyback ccm dcm duty cycle ripple spole rms stress tab');
  M.Para(
    'Effekttrinnet regnes for synkron buck, boost, inverterende buck-boost og flyback. Spolen' +
    ' dimensioneres til CCM med et ripple-forhold r ved værste V_in, til DCM som en faktor' +
    ' gange den kritiske induktans, eller den kan angives fast. For V_in min, nom og max' +
    ' beregnes tilstand (CCM/DCM), duty cycle med tab, spolestrøm, ripple, topstrøm,' +
    ' RMS-strømme i spole, kontakt, ensretter og kondensatorer, spændingsstress og et tabsbudget.');
  M.Formula(
    'Buck (CCM): D = V_out/V_in,  ΔI_L = (V_in − V_out)·D/(f_sw·L)' +
    #10 +
    'Boost (CCM): D = 1 − V_in/V_out' +
    #10 +
    'Buck-boost (CCM): D = |V_out|/(V_in + |V_out|)' +
    #10 +
    'Flyback (CCM): V_out/V_in = (N_s/N_p)·D/(1 − D)' +
    #10 +
    'Udgangsripple: ΔV ≈ ΔI/(8·f_sw·C) + ΔI·ESR + ESL·di/dt');
  M.Para(
    'Programmet giver C_min, ESR_max og ESL_max for den tilladte ripple. For flyback kan' +
    ' omsætningsforholdet beregnes ud fra en ønsket største duty cycle. Strømkurverne vises' +
    ' for to perioder.');
  M.Note(
    'Ved den laveste last kan en buck gå i DCM, hvilket ændrer både duty cycle og' +
    ' overføringsfunktion. Se kolonnen Tilstand for hver V_in.');
  M.Section('5.3', 'Sløjfekompensation (Type II og Type III, voltage og peak current mode)', 'kompensation type ii type iii venable k-faktor fasemargin overkrydsningsfrekvens plant' + ' gvd voltage mode peak current mode strømstyret slope compensation ridley subharmonisk mc qp rsense');
  M.Para(
    'Kompensationsfanen designer fejlforstærkeren for spændingsstyret PWM (voltage mode).' +
    ' Plant-modellen er den eksakte gennemsnitsmodel for buck, den kanoniske model med' +
    ' højreplan-nul for boost, buck-boost og flyback i CCM, og en model af reduceret orden i DCM.');
  M.Formula(
    'K-faktor (Venable): Type II: K = tan(φ_boost/2 + 45°)        Type III: K = tan²(φ_boost/4' +
    ' + 45°)' +
    #10 +
    'φ_boost = PM_ønsket − 90° − ∠G_plant(f_c)');
  M.Para(
    'I Type II placeres nulpunktet ved f_c/K og polen ved f_c·K. I Type III placeres et' +
    ' dobbelt nulpunkt ved f_c/√K og en dobbelt pol ved f_c·√K. Type II giver op til 90°' +
    ' fasehævning og bruges ved plants med én dominerende pol (fx DCM eller current mode).' +
    ' Type III giver op til 180° og er nødvendig for en buck i CCM med LC-dobbeltpol.');
  M.Para(
    'Komponenterne kan afrundes til E-serie, og f_c, fasemargin og forstærkningsmargin aflæses' +
    ' af den faktiske sløjfekurve med de afrundede værdier.');
  M.Warning(
    'Hold f_c under en femtedel af f_sw og, for boost og flyback, under en tredjedel af' +
    ' højreplan-nullet. Højreplan-nullet kan ikke kompenseres væk.');
  M.Sub('Peak current mode (Etape 16)');
  M.Para(
    'Vælg Kontrolmetode = Peak current mode. Strømmålingen R_i er spændingen på' +
    ' strømkomparatorens indgang pr. ampere spolestrøm, altså R_sense gange strømforstærkerens' +
    ' forstærkning (primærstrømmen for flyback). Programmet bruger Ridleys model, hvor' +
    ' strømsløjfen lukkes om gennemsnitsmodellen med en samplingsfunktion, der giver en' +
    ' dobbeltpol ved f_sw/2.');
  M.Formula(
    'd = F_m·(v_c − R_i·H_e(s)·i_L + k_f·v_on + k_r·v_off),   F_m = 1/((S_n + S_e)·T_s)' +
    #10 +
    'H_e(s) = 1 + s/(ω_n·Q_z) + s²/ω_n²,   ω_n = π·f_sw,   Q_z = −2/π' +
    #10 +
    'k_f = −D·T_s·R_i/L·(1 − D/2),   k_r = D''²·T_s·R_i/(2L)' +
    #10 +
    'm_c = 1 + S_e/S_n,   Q_p = 1/(π·(m_c·D'' − 0,5))');
  M.Para(
    'S_n er hældningen af R_i·i_L i on-tiden og S_e er den eksterne rampe (slope compensation)' +
    ' på samme side. Uden rampe er strømsløjfen subharmonisk ustabil, når D > 0,5, fordi' +
    ' m_c·D'' ≤ 0,5. Med Slope compensation = Automatisk vælger programmet den mindste S_e, der' +
    ' holder Q_p under målet (standard 1) ved V_in,min, V_in,nom og V_in,max. Med Fast' +
    ' rampe-amplitude skriver du rampens spænding pr. periode fra controllerens datablad.');
  M.Para(
    'Tabellen viser S_e, S_n og S_f, m_c og Q_p ved de tre indgangsspændinger, plantens' +
    ' DC-forstærkning og fejlforstærkerens udgang V_c ved fuld last. Kompensatoren' +
    ' dimensioneres med samme K-faktor-metode som ved voltage mode; Type II er normalt nok,' +
    ' fordi planten kun har én dominerende pol. Worst-case-rækkerne tager også R_i (R_sense) med.');
  M.Para(
    'Eksempel (standard-buck 12 → 3,3 V, 5 A, 500 kHz, R_i = 0,1 V/A, Type II): S_e = 46,2' +
    ' kV/s (92,4 mV pr. periode), Q_p = 1 / 0,91 / 0,86, f_c = 49,3 kHz og fasemargin 55,6°.');
  M.Para(
    'Kontrol: modellen er sammenlignet med en cyklus-for-cyklus switching-simulering (eksakt' +
    ' stykvis lineær løsning med strømkomparator og rampe) for buck, boost, buck-boost og' +
    ' flyback. Afvigelsen er under 0,1 dB og 0,3° op til f_sw/10 og under 0,6 dB og 1° op til f_sw/6.');
  M.Note(
    'Modellen gælder CCM. I DCM opfører strømstyring sig som en enkelt pol; programmet melder' +
    ' fejl, hvis driftspunktet ved V_in,nom er DCM.');
  M.Section('5.4', 'RC-snubber og termisk kæde med Foster-netværk', 'snubber rc ringning parasitisk lp cp termik foster zth pulserende last tj køleplade');
  M.Sub('RC-snubber');
  M.Para(
    'En kontaktknude ringer med lækinduktansen L_p og knudens kapacitans C_p. L_p og C_p kan' +
    ' findes ud fra to målinger af ringefrekvensen: f0 uden og f1 med en kendt ekstra' +
    ' kondensator C_add. De kan også angives direkte.');
  M.Formula(
    'C_p = C_add / ((f0/f1)² − 1),  L_p = 1/((2π·f0)²·C_p)' +
    #10 +
    'Z0 = √(L_p/C_p),  R_s = k_R·Z0,  C_s = k_C·C_p,  P = C_s·V²·f_sw');
  M.Para(
    'Programmet viser dæmpningen fra polerne og en tidssimulering med og uden snubber. Kontrol' +
    ' mod ngspice: 65,86 V oversving i begge.');
  M.Sub('Termisk kæde');
  M.Para(
    'Stationært gælder T_J = T_A + P·(R_θJC + R_θCS + R_θSA). Ved pulserende last bruges et' +
    ' 4-leds Foster-netværk fra databladets Z_th-kurve, og programmet regner den eksakte' +
    ' stationære topværdi for et pulstog, viser Z_th-kurver for duty cycle 0–0,5 og T_J(t).');
  M.Formula(
    'Z_th(t) = Σ R_i·(1 − e^(−t/τ_i))' +
    #10 +
    'Pulstog (P_pk, t_p, periode T): ΔT_J,pk = P_pk · Σ R_i·(1 − e^(−t_p/τ_i)) / (1 −' +
    ' e^(−T/τ_i))');
  M.Para(
    'Netværket består af de fire J-C-led (deres R normaliseres, så summen er R_θJC), R_θCS som' +
    ' ren modstand uden tidskonstant og kølepladen R_θSA med sin egen tidskonstant τ_SA.');
  M.Note(
    'At lægge Foster-led i serie er en tilnærmelse, fordi et Foster-netværk ikke har fysiske' +
    ' knuder. Den er god, når kølepladens tidskonstant er meget længere end komponentens,' +
    ' hvilket næsten altid gælder.');
  M.Para('Til hurtige beregninger uden pulser, se [[2.7|Effekttab & køling]].');
end;

procedure AddHelpChapter6(M: THelpManual);
begin
  M.Chapter('6', 'Modul 4: EMC, EMI og ESD', 'emc emi esd modul 4 udstråling');
  M.Para(
    'Modul 4 har otte under-faner: Knæfrekvens, Udstråling, Crosstalk, Skærmning, Ferritperle,' +
    ' CM-drossel, ESD og Ledningsbåren EMI. Modellerne er førsteordens estimater, der er' +
    ' velegnede til at sammenligne designvalg tidligt i forløbet og til at forstå, hvilke' +
    ' parametre der betyder noget.');
  M.Warning(
    'Udstrålingsmodellerne erstatter ikke en måling i et akkrediteret EMC-laboratorium. Brug' +
    ' dem til at finde de største bidrag og til at vurdere margin, ikke til at erklære' +
    ' overensstemmelse.');
  M.Section('6.1', 'Knæfrekvens, kritisk længde og trapez-spektrum', 'knæfrekvens fknee stigetid båndbredde kritisk længde trapez spektrum harmoniske');
  M.Para(
    'Et digitalt signals spektrum bestemmes af stigetiden, ikke af klokfrekvensen.' +
    ' Knæfrekvensen er den frekvens, over hvilken energien falder hurtigt, og den bestemmer' +
    ' den båndbredde, et spor skal klare.');
  M.Formula(
    'f_knee = 0,5 / t_r        BW_−3dB ≈ 0,35 / t_r' +
    #10 +
    'Kritisk længde: l_krit ≈ t_r / (6·t_pd)   (over den længde skal sporet behandles som en' +
    ' transmissionslinje)');
  M.Para(
    'Trapez-spektret for et pulstog med periode T, pulsbredde τ og stigetid t_r har en flad' +
    ' del op til første knæk, falder med 20 dB/dekade op til andet knæk og derefter med 40 dB/dekade.');
  M.Formula(
    'Knæk 1: f1 = 1/(π·τ)        Knæk 2: f2 = 1/(π·t_r)' +
    #10 +
    'Harmonisk n: |c_n| = 2A·(τ/T)·|sinc(n·π·τ/T)|·|sinc(n·π·t_r/T)|');
  M.Para(
    'Programmet viser omhyllingskurven og de enkelte harmoniske. Et langsommere signal (større' +
    ' t_r) flytter andet knæk ned og sænker de høje harmoniske markant.');
  M.Section('6.2', 'Differential-mode- og common-mode-udstråling', 'udstråling dm cm differential common mode sløjfe kabel cispr 32 fcc 15 klasse a b margin');
  M.Para(
    'Differential-mode-udstråling kommer fra strømsløjfer på printet og stiger med f².' +
    ' Common-mode-udstråling kommer fra en lille common-mode-strøm på et kabel, der virker som' +
    ' antenne, og stiger med f, indtil kablet er en kvart bølgelængde langt. Common-mode er' +
    ' næsten altid det største problem, fordi få mikroampere er nok.');
  M.Formula(
    'DM (sløjfe, fjernfelt): E = 263·10⁻¹⁶ · f² · A · I / r   (V/m; f i Hz, A i m², I i A, r i' +
    ' m)' +
    #10 +
    'CM (kabel): E = 1,257·10⁻⁶ · f · L · I_CM / r   (L ≤ λ/4)');
  M.Para(
    'Kurverne sammenlignes med CISPR 32 og FCC Part 15, klasse A (industri) og B (bolig),' +
    ' omregnet til den valgte måleafstand (3 m eller 10 m med 20·log(r1/r2)). Programmet viser' +
    ' den største tilladte CM-strøm og den værste margin. Med Otts eksempel giver DM-modellen' +
    ' 44,9 dBµV/m mod bogens ca. 45.');
  M.Note(
    'Klasse B ligger ca. 10 dB under klasse A. Hvis den største tilladte CM-strøm er få µA, så' +
    ' planlæg filtrering eller skærmning af kablerne fra starten, se [[6.4|CM-drosler]].');
  M.Section('6.3', 'Crosstalk og elektromagnetisk skærmning', 'crosstalk next fext kobling skærmning schelkunoff absorption refleksion slids huller åbninger');
  M.Sub('Crosstalk');
  M.Para(
    'Crosstalk mellem to parallelle spor beregnes ud fra den induktive og kapacitive kobling,' +
    ' som findes fra de lige og ulige impedanser i [[4.1|Modul 2]]. Near-end crosstalk (NEXT)' +
    ' mættes ved en vis længde; far-end crosstalk (FEXT) vokser med længden og er nul i en' +
    ' homogen stripline, fordi den induktive og kapacitive kobling ophæver hinanden.');
  M.Formula(
    'K_b = ¼·(L_m/L + C_m/C)        NEXT = K_b (mætningsværdi)' +
    #10 +
    'FEXT = ½·(C_m/C − L_m/L)·l·t_pd/t_r');
  M.Para(
    'Kurven viser crosstalk som funktion af afstand/bredde fra 0,25 til 6. Tommelfingerreglen' +
    ' 3W (centerafstand mindst tre gange sporbredden) reducerer koblingen markant; brug kurven' +
    ' til at se, hvad den betyder i den aktuelle stackup.');
  M.Sub('Skærmning');
  M.Para(
    'Skærmningseffektiviteten beregnes med Schelkunoffs model som summen af absorption A,' +
    ' refleksion R og en korrektion B for multirefleksion i tynde skærme. Materialer: kobber,' +
    ' aluminium, stål, mu-metal m.fl. i nærfelt (E- eller H-felt) og fjernfelt.');
  M.Formula(
    'SE = A + R + B        A = 8,686·t/δ  dB' +
    #10 +
    'Fjernfelt: R = 168 − 10·log10(µr·f/σr)  dB');
  M.Para(
    'Åbninger reducerer skærmningen markant. En slids med længde l giver ca. SE =' +
    ' 20·log10(λ/(2l)), og et mønster af n huller forværrer det med 10·log10(n). Programmet' +
    ' kombinerer pladens og åbningernes skærmning. Kontrol: 1 mm kobber ved 1 MHz giver R =' +
    ' 108,1 dB og A = 131,4 dB.');
  M.Note(
    'Magnetiske nærfelter ved lave frekvenser er svære at skærme, fordi refleksionen er lille.' +
    ' Her hjælper kun tykt materiale med høj µr eller at mindske sløjfearealet.');
  M.Section('6.4', 'Ferritperler, CM-drosler og ESD-simulering', 'ferritperle ferrit rlc dc-bias cm-drossel common mode mætning esd iec 61000-4-2 heidler' + ' tvs gnistgab');
  M.Sub('Ferritperle');
  M.Para(
    'En ferritperle modelleres som et RLC-netværk, der fittes til databladets Z_max, f_peak og' +
    ' impedansen ved 100 MHz. Impedansen falder med DC-strømmen, og programmet regner faldet' +
    ' ud fra en DC-bias-faktor. Indsætningstabet beregnes med kilde- og lastimpedans, og' +
    ' LC-resonansen med en shunt-kondensator vises med Q og resonanstop.');
  M.Warning(
    'En ferritperle og en kondensator danner et LC-filter, som kan forstærke støj ved' +
    ' resonansen. Se resonanstoppen i resultatet, og tilføj dæmpning (fx en serie-R eller en' +
    ' elektrolyt med ESR), hvis toppen er stor.');
  M.Sub('CM-drossel');
  M.Para(
    'CM-drosslen regnes med CM-induktans, SRF, lækinduktans (som virker som DM-filter) og' +
    ' kontrol af, om kernen mættes ved DM-strøm. Lækinduktansen er typisk 0,5–2 % af CM-induktansen.');
  M.Sub('ESD (IEC 61000-4-2)');
  M.Para(
    'ESD-kilden er standardens strømform beskrevet med Heidler-funktionen for niveau 1–4 (2,' +
    ' 4, 6 og 8 kV kontakt; 2, 4, 8 og 15 kV luft). Strømmen ledes gennem en TVS-diode med' +
    ' dynamisk modstand og ledningsinduktans, et spor og IC-pinnen. Programmet viser spænding' +
    ' og strøm over tid, energien i TVS og IC, og om pin-spændingen holder sig under det tilladte.');
  M.Formula('Kontrol, 4 kV kontakt: 29,84 A top, 16,07 A ved 30 ns, 8,07 A ved 60 ns, stigetid 0,81 ns');
  M.Para(
    'Standardens værdier er 30, 16 og 8 A og 0,8 ns ±25 %. Gnistgab-beregningen bruger gabets' +
    ' afstand og en feltforstærkningsfaktor for spidse elektroder.');
  M.Note(
    'Kilden skalerer 4 kV-bølgeformen lineært med spændingen. Luftudladning bruger samme' +
    ' bølgeform; i virkeligheden varierer luftudladning meget mere. Hold TVS-dioden tæt på' +
    ' stikket, så ledningsinduktansen er lille: 1 nH giver 30 V ved 30 A/ns.');
  M.Section('6.5', 'Ledningsbåren EMI og SMPS-indgangsfilter', 'ledningsbåren emi conducted lisn cispr 32 dm differential mode indgangsfilter pi-filter' + ' l-filter dæmpning erickson middlebrook negativ indgangsimpedans stabilitet harmoniske dbµv qp av');
  M.Para(
    'Fanen Ledningsbåren EMI regner differential-mode-støjen fra en switch-mode konverter, som' +
    ' den måles med en LISN, og sammenligner den med CISPR 32. Støjkilden er strømmen ind i' +
    ' kontakten: pulserende for buck, buck-boost og flyback, kontinuert for boost. Knappen' +
    ' Send til Modul 4 i Modul 3 udfylder felterne fra driftspunktet ved V_in,min.');
  M.Formula(
    'c_n = 1/T · Σ [ y·e^(−jωt)/(−jω) + m/ω²·e^(−jωt) ] over bølgeformens lineære stykker,  ' +
    ' I_n,RMS = √2·|c_n|' +
    #10 +
    'Z_line = 50 Ω ∥ (5 Ω + jω·50 µH),   V_måler = I_LISN·Z_line');
  M.Para(
    'Hver harmonisk mellem 150 kHz og 30 MHz føres gennem netværket: C_in (med ESR og ESL) ved' +
    ' konverteren, eventuel dæmpning R_d + C_d over C_in, filterspolen L_f med DCR, eventuel' +
    ' C_f på linjesiden (pi-filter) og LISN''en med to linjer i serie. Fourierkoefficienterne' +
    ' er eksakte for den stykvis lineære bølgeform, så stige- og faldtiden er med.');
  M.Table(
    'Grænse (AV-netport) | 0,15–0,5 MHz | 0,5–5 MHz | 5–30 MHz' +
    #10 +
    'CISPR 32 klasse B, QP / AV | 66–56 / 56–46 dBµV | 56 / 46 dBµV | 60 / 50 dBµV' +
    #10 +
    'CISPR 32 klasse A, QP / AV | 79 / 66 dBµV | 73 / 60 dBµV | 73 / 60 dBµV');
  M.Para(
    'En stabil switchfrekvens giver rene sinustoner, som QP- og AV-detektoren aflæser ens.' +
    ' Kravet sættes derfor mod AV-grænsen med den ønskede margin. Med Find mindste L_f' +
    ' automatisk søger programmet den mindste L_f, der opfylder kravet ved alle harmoniske.');
  M.Sub('Dæmpning og Middlebrook-stabilitet');
  M.Para(
    'Filteret L_f-C_in har en resonans, og en reguleret konverter har negativ' +
    ' indgangsimpedans. Optimal dæmpning (Erickson) lægger R_d i serie med C_d = n·C_in over C_in:');
  M.Formula(
    'R0 = √(L_f/C_in),   R_d = R0·√((2+n)(4+3n)/(2n²(4+n))),   |Z_o|max = R0·√(2(2+n))/n' +
    #10 +
    '|Z_in| = V_in,min²·η/P_out,   Middlebrook-margin = 20·log(|Z_in|/|Z_o|max)');
  M.Para(
    'Filterets udgangsimpedans regnes med ideel kilde (0 Ω), som er værste tilfælde. Margin' +
    ' under ca. 6 dB kan give svingninger mellem filter og regulator.');
  M.Para(
    'Eksempel (standardværdier: buck-indgang 400 kHz, D = 0,33, 2,6–3,4 A, C_in = 10 µF,' +
    ' klasse B, 6 dB margin): kun C_in giver −39,0 dB margin ved 400 kHz. Pi-filteret med C_f' +
    ' = 2,2 µF kræver L_f = 12,5 µH; dæmpningen bliver R_d = 0,69 Ω og C_d = 40 µF, og' +
    ' Middlebrook-margin er 19,5 dB. Et rent L-filter kræver 6,4 mH, fordi C_in alene skal' +
    ' klare hele shunt-funktionen.');
  M.Para(
    'Kontrol: harmoniske og netværk er sammenlignet med en uafhængig Python-beregning (FFT af' +
    ' den samplede bølgeform) med 4 decimaler, og LISN- og filternetværket med ngspice (6' +
    ' cifre). Formlerne for optimal R_d og |Z_o|max er kontrolleret numerisk for n = 0,5–10.');
  M.Note(
    'Kun differential-mode. Common-mode-støj gennem kølepladens og transformerens kapacitet er' +
    ' ikke med; brug CM-drosslen i [[6.4|afsnit 6.4]]. C_in skal være den effektive kapacitet' +
    ' ved DC-spændingen.');
end;

procedure AddHelpChapter7(M: THelpManual);
begin
  M.Chapter('7', 'Modul 5: Højspænding og sikkerhedsisolation', 'højspænding hv isolation modul 5 sikkerhed');
  M.Para(
    'Modul 5 har tre under-faner: Creepage & clearance, Slids / fræsning og Paschen. Modulet' +
    ' eksporterer kun C-header (EE_ISO_* og EE_PASCHEN_VB_V); der er ingen SPICE-netliste' +
    ' eller stykliste.');
  M.Warning('Læs [[7.3|afsnit 7.3]], før tallene fra dette modul bruges i et produkt.');
  M.Section('7.1', 'Creepage og clearance', 'creepage clearance krybeafstand luftafstand iec 62368-1 iec 60664-1 iec 60601-1 moop mopp' + ' iec 61010-1 ipc-2221b ovc forureningsgrad cti højde');
  M.Para(
    'Clearance (luftafstand) er den korteste afstand gennem luft mellem to ledende dele. Den' +
    ' bestemmes af den højeste spænding, der kan forekomme, inklusive transienter fra nettet' +
    ' (overspændingskategori). Creepage (krybeafstand) er den korteste afstand langs' +
    ' overfladen af isolationsmaterialet. Den bestemmes af arbejdsspændingen (rms),' +
    ' forureningsgraden og materialegruppen.');
  M.Table(
    'Standard | Område | Grundlag i programmet' +
    #10 +
    'IEC 62368-1 | IT og audio/video | IEC 60664-1 tabel F.1, F.2 og F.4' +
    #10 +
    'IEC 60601-1 | Medicinsk udstyr | MOOP efter 60664-1; MOPP efter tabel 12–15' +
    #10 +
    'IEC 61010-1 | Måle- og laboratorieudstyr | Egne tabeller med højdekorrektion' +
    #10 +
    'IPC-2221B | Printdesign generelt | Tabel 6-1, B1–B4 og A5–A7');
  M.Para(
    'Isolationsklassen kan være funktionel, basis, supplerende eller forstærket. Forstærket' +
    ' isolation kræver dobbelt afstand i forhold til basis. Materialegruppen vælges ud fra CTI' +
    ' (comparative tracking index): gruppe I ≥ 600, II 400–599, IIIa 175–399 og IIIb 100–174.' +
    ' Over 2000 m korrigeres clearance med en højdefaktor (60664-1 tabel A.2 eller 60601-1 tabel 8).');
  M.Formula('Eksempel: IEC 60601-1, 2 MOPP ved 250 V: creepage 8 mm, clearance 5 mm; højdefaktor 1,14 ved 4000 m');
  M.Para(
    'Resultatet viser grundlaget trin for trin (hvilken tabel og række der er brugt) og en' +
    ' kurve over kravet som funktion af spændingen. Angiv, om afstanden ligger på printet,' +
    ' fordi nogle standarder har særlige værdier for belagte print.');
  M.Note(
    'Creepage kan aldrig være mindre end clearance. Programmet hæver selv creepage til' +
    ' clearance, hvis tabellen giver en mindre værdi.');
  M.Section('7.2', 'Printudfræsninger og Paschens lov', 'slids fræsning rille x-værdi paschen gennemslag gas højde tryk icao atmosfære');
  M.Sub('Slids og fræsning');
  M.Para(
    'En fræset slids i printet tvinger krybevejen ned i slidsen og op igen, men kun hvis' +
    ' slidsen er bred nok. Slidser smallere end X-værdien tæller ikke med: 0,25 mm ved' +
    ' forureningsgrad 1, 1,0 mm ved forureningsgrad 2 og 1,5 mm ved forureningsgrad 3.' +
    ' Programmet beregner, om slidsen tæller med, og hvor langt den skal forlænges forbi' +
    ' kobberet for at nå kravet. Kravene kan hentes direkte fra fanen creepage & clearance.');
  M.Sub('Paschen');
  M.Para(
    'Paschens lov giver gennemslagsspændingen i en gas som funktion af produktet af tryk og' +
    ' afstand. Den har et minimum, under hvilket gnister ikke kan opstå uanset feltstyrke (ca.' +
    ' 327 V for luft).');
  M.Formula('V_b = B·p·d / (ln(A·p·d) − ln(ln(1 + 1/γ)))');
  M.Para(
    'Gasser: luft, N₂, SF₆, He, Ar, CO₂, H₂ eller egne konstanter A, B og γ. Trykket kan' +
    ' angives direkte eller som højde over havet efter ICAO-standardatmosfæren op til 32 km.' +
    ' Programmet finder også det gab, der giver en ønsket spænding.');
  M.Note(
    'For luft ved 1 atm og 1 mm giver formlen 5035 V. Målte værdier er typisk ca. 4,5 kV, så' +
    ' formlen er konservativt høj i dette område. Brug den derfor til at sammenligne gasser og' +
    ' højder, ikke til at fastsætte en sikkerhedsafstand.');
  M.Section('7.3', 'Vigtigt sikkerheds- og certificeringsforbehold', 'forbehold certificering godkendelse normtabeller standard sikkerhed');
  M.Warning(
    'Normtabellerne i Modul 5 er skrevet ind ud fra sekundære kilder (applikationsnoter og' +
    ' oversigter) og krydstjekket mod hinanden. De er ikke kontrolleret mod de købte' +
    ' standarder. Kontrollér altid tallene mod den gældende udgave af standarden, før de' +
    ' bruges til konstruktion, godkendelse eller certificering.');
  M.Para(
    'Der er flere grunde til forsigtighed. Standarderne revideres løbende, og værdierne kan' +
    ' ændre sig mellem udgaver. Mange standarder har særregler for bestemte komponenter' +
    ' (optokoblere, transformere, Y-kondensatorer), som en generel tabel ikke dækker.' +
    ' Interpolation mellem tabelrækker er tilladt i nogle standarder og ikke i andre. Og en' +
    ' godkendelse afhænger af hele produktets konstruktion, ikke kun af afstande på printet.');
  M.Bullets(
    'Brug modulet til tidlig planlægning af layout og til at forstå, hvilke parametre' +
    ' (spænding, forureningsgrad, materialegruppe, højde) der driver kravet.' +
    #10 +
    'Læg en margin til, fx 10–20 %, fordi fræsetolerancer og lodning kan mindske afstanden i' +
    ' produktionen.' +
    #10 +
    'Få afstandene kontrolleret af testhuset eller en certificeringsansvarlig mod den købte' +
    ' standard, før printet frigives.');
  M.Para(
    'Programmets forfattere påtager sig intet ansvar for konstruktioner, der er baseret på' +
    ' tabellerne. Se også [[15.3|verifikationsoversigten]].');
end;

procedure AddHelpChapter8(M: THelpManual);
begin
  M.Chapter('8', 'Modul 6: RF, impedanstilpasning og link budget', 'rf impedanstilpasning link budget modul 6');
  M.Para(
    'Modul 6 har tre under-faner: Impedanstilpasning, Link budget og Kaskade (NF / IP3).' +
    ' Tilpasningsnetværket kan eksporteres som SPICE-netliste med tab, og støjtallet fra' +
    ' kaskaden kan hentes direkte ind i link budgettet.');
  M.Section('8.1', 'Impedanstilpasning, komponent-Q og Smith-diagram', 'tilpasning matching l-netværk pi t q smith konjugeret vswr return loss båndbredde');
  M.Para(
    'Tilpasningen går fra en kompleks kilde Z_S til en kompleks last Z_L, så kilden ser sin' +
    ' egen konjugerede impedans (konjugeret tilpasning giver maksimal effektoverførsel).');
  M.Sub('L-netværk');
  M.Para(
    'L-netværket har to komponenter, og dets Q er fastlagt af impedansforholdet. Der findes op' +
    ' til fire løsninger; programmet viser dem alle og vælger automatisk den, der passer til' +
    ' lavpas eller højpas, eller den du vælger.');
  M.Formula('Q = √(R_høj/R_lav − 1)        X_serie = Q·R_lav        X_shunt = R_høj/Q');
  M.Para(
    'Eksempel: 50 Ω til 200 Ω giver Q = √3 = 1,732, X_serie = 86,60 Ω og en shunt-susceptans' +
    ' på 8,660 mS.');
  M.Sub('Pi og T');
  M.Para(
    'Pi- og T-netværk har tre komponenter og et frit valgt belastet Q over Q_min. De' +
    ' dimensioneres via en virtuel modstand og bruges, når båndbredden skal være smallere' +
    ' (højere Q) end L-netværkets, eller når der skal undertrykkes harmoniske.');
  M.Formula('Båndbredde ≈ f0 / Q_belastet');
  M.Sub('Komponent-Q og frekvensrespons');
  M.Para(
    'Spolernes og kondensatorernes Q (konstant over frekvens) giver tab. Programmet afrunder' +
    ' til E-serie og viser transducer-forstærkning og |Γ| over frekvens for ideelle og' +
    ' afrundede værdier, −3 dB-båndbredde, indsætningstab, return loss og VSWR.');
  M.Formula('VSWR = (1 + |Γ|)/(1 − |Γ|)        RL = −20·log10|Γ|');
  M.Para(
    'Smith-diagrammet viser vejen fra Z_L til Z_S* ved f0, komponent for komponent, og Z_in' +
    ' over frekvens.');
  M.Note(
    'Kilde og last regnes som R i serie med en fast L eller C, så de er kun nøjagtige nær f0.' +
    ' En målt S-parameterfil (Touchstone) kan ikke indlæses.');
  M.Section('8.2', 'Trådløst link budget', 'link budget friis fspl log-afstand to-stråle two-ray fresnel eirp følsomhed fade margin' + ' rækkevidde støjgulv');
  M.Para(
    'Link budgettet følger signalet fra senderen til modtageren og sammenligner det med' +
    ' modtagerens følsomhed.');
  M.Formula(
    'EIRP = P_tx + G_tx − L_kabel,tx' +
    #10 +
    'Fri rum (Friis): FSPL = 20·log10(4π·d/λ)  dB' +
    #10 +
    'Log-afstand: PL(d) = PL(d0) + 10·n·log10(d/d0)' +
    #10 +
    'To-stråle: PL = 40·log10(d) − 20·log10(h_t·h_r) over d_c = 4π·h_t·h_r/λ' +
    #10 +
    'Støjgulv: N = −174 dBm/Hz + 10·log10(B) + NF' +
    #10 +
    '1. Fresnel-zone (midtpunkt): r = 17,32·√(d1·d2/(f·d)) m  (d i km, f i GHz)');
  M.Para(
    'Resultatet er modtaget effekt, systemstøjtemperatur, støjgulv, SNR, Eb/N0, følsomhed,' +
    ' fade margin og den største rækkevidde med den krævede margin. Eksempel: 2,44 GHz over' +
    ' 300 m giver FSPL = 89,74 dB; B = 1 MHz og NF = 6 dB giver støjgulv −107,98 dBm.');
  M.Note(
    'Hold mindst 60 % af den første Fresnel-zone fri for forhindringer. Ellers stiger' +
    ' dæmpningen hurtigt. To-stråle-modellen forudsætter plan, perfekt reflekterende jord og' +
    ' gælder langt fra antennerne.');
  M.Section('8.3', 'RF-kaskadeanalyse', 'kaskade friis støjtal nf iip3 oip3 mds sfdr to-tone intermodulation');
  M.Para(
    'Kaskaden har op til 10 trin i en tabel med forstærkning G, støjtal NF og OIP3 for hvert' +
    ' trin. Programmet beregner samlet forstærkning, støjtal, støjtemperatur, IIP3 og OIP3,' +
    ' hvert trins andel af støj og intermodulation, MDS, følsomhed og SFDR.');
  M.Formula(
    'Friis: F = F1 + (F2 − 1)/G1 + (F3 − 1)/(G1·G2) + …   (lineære størrelser)' +
    #10 +
    '1/IIP3 = 1/IIP3_1 + G1/IIP3_2 + G1·G2/IIP3_3 + …   (lineære effekter)' +
    #10 +
    'MDS = −174 + 10·log10(B) + NF  dBm        SFDR = ⅔·(IIP3 − MDS)  dB');
  M.Para(
    'Niveaudiagrammet viser en to-tone-test: signal, støj og tredjeordens intermodulation' +
    ' efter hvert trin. Det gør det tydeligt, hvor støjen dannes (oftest første trin) og hvor' +
    ' lineariteten begrænses (oftest sidste trin).');
  M.Para(
    'Eksempel (filter, LNA, mixer, IF): NF = 3,769 dB og IIP3 = −0,88 dBm, kontrolleret i' +
    ' hånden. Støjtallet kan overføres direkte til [[8.2|link budgettet]].');
  M.Note(
    'Et passivt trin før LNA''en (filter, kabel) lægger sit tab direkte til støjtallet. Flyt' +
    ' LNA''en så tæt på antennen som muligt.');
end;

procedure AddHelpChapter9(M: THelpManual);
begin
  M.Chapter('9', 'Modul 7: ADC, DAC og mixed-signal-grænseflader', 'adc dac mixed-signal modul 7');
  M.Para(
    'Modul 7 har fire under-faner: ENOB-budget, Anti-aliasing & S/H, Referencedrift og' +
    ' Oversampling. Modulet eksporterer en SPICE-netliste (.tran) af S&H-kredsløbet, en' +
    ' stykliste med R7xx/C7xx og en C-header med EE_ADC_*.');
  M.Section('9.1', 'ADC-dimensionering, ENOB-budget og aperture jitter', 'enob snr sinad sfdr jitter kvantisering dnl inl termisk støj adc');
  M.Para(
    'ENOB-budgettet samler alle støj- og forvrængningskilder i et ADC-system og viser, hvor' +
    ' mange effektive bit der er tilbage. Hvert bidrag regnes som en SNR, og bidragene lægges' +
    ' sammen som uafhængige effekter.');
  M.Formula(
    'Kvantisering: SNR_q = 6,02·N + 1,76 dB' +
    #10 +
    'Jitter: SNR_j = −20·log10(2π·f_in·t_j)' +
    #10 +
    'Samlet: SNR = −10·log10( Σ 10^(−SNR_i/10) )' +
    #10 +
    'SINAD = −10·log10(10^(−SNR/10) + 10^(−SFDR/10))        ENOB = (SINAD − 1,76)/6,02');
  M.Para(
    'Bidragene er kvantisering, aperture-jitter, termisk støj i driveren og DNL. SFDR kommer' +
    ' fra INL eller fra databladet med en knækfrekvens. Resultatet vises både refereret til' +
    ' fuld skala og til signalniveauet. Graferne viser ENOB over indgangsfrekvens og jitter.');
  M.Note(
    'Jitter bliver hurtigt dominerende ved høje frekvenser. 1 ps rms jitter begrænser SNR til' +
    ' 64 dB ved 100 MHz, svarende til ca. 10,3 bit.');
  M.Section('9.2', 'Anti-aliasing og sample-and-hold-indsvingning', 'anti-aliasing s&h sample hold kickback indsvingning settling lsb r701 c701 ron csh');
  M.Para(
    'Når S&H-kontakten lukker, deles ladningen på samplekondensatoren C_SH med' +
    ' filterkondensatoren C701. Det giver et spændingsdyk (kickback), og spændingen skal' +
    ' derefter falde til ro inden for ½ LSB, før kontakten åbner igen.');
  M.Para(
    'Programmet regner driverens R_out, filteret R701/C701, kontaktens R_on og C_SH som et' +
    ' eksakt to-polet netværk. Resultatet er tiden til ½ LSB, den største R701 for den givne' +
    ' acquisition-tid t_acq og størrelsen af spændingsdykket.');
  M.Formula(
    'Én pol: t_settle = τ·ln(2^(N+1))  (≈ 11,8·τ for 16 bit)' +
    #10 +
    'Dyk ved lukning: ΔV ≈ V·C_SH/(C701 + C_SH)');
  M.Para(
    'Tommelfingerreglen er C701 ≥ 20·C_SH, så dykket er lille, og R701 så lille, at R701·C701' +
    ' falder til ro i tide. Samtidig danner R701 og C701 et anti-aliasing-filter, som dæmper' +
    ' støj over Nyquist-frekvensen.');
  M.Para(
    'Kontrol i ngspice (16 bit, 4,096 V, R701 = 10 Ω, C701 = 1,5 nF): programmet giver ½ LSB' +
    ' efter 183,5 ns; ngspice viser 31 µV fejl (0,25 LSB) ved samme tid og 0 ved t_acq = 500 ns.');
  M.Note('Modellen er lineær. Kontaktens ladningsinjektion og den spændingsafhængige R_on er ikke med.');
  M.Sub('Anti-aliasing-krav → filterorden');
  M.Para(
    'Gruppen Anti-aliasing-krav → filterorden nederst i fanen regner det tolerance-skema, et' +
    ' anti-aliasing-filter skal opfylde, og den nødvendige orden for alle fem' +
    ' approksimationer. Et signal ved f_s − f_max foldes ned på f_max, så stopbåndet begynder' +
    ' ved f_stop = f_s − f_max, mens pasbåndet slutter ved f_max.');
  M.Formula(
    'f_stop = f_s − f_max' +
    #10 +
    '½ LSB: A = 20·log10(2^(N+1)) = 6,02·(N + 1) dB        Støjgulv: A = 6,02·N + 1,76 dB' +
    #10 +
    'A_s = A_kriterium + L_forstyrrer   (L i dBFS, ≤ 0)');
  M.Para(
    'N er opløsningen øverst i fanen. Forstyrrerniveauet er den kraftigste komponent over f_s' +
    ' − f_max i forhold til fuld skala; 0 dBFS er det sikre valg. A_p er den dæmpning, der må' +
    ' være ved f_max. Ordenen regnes med samme ordensberegning som i [[3.6|Modul 1]], og' +
    ' teksten under tabellen viser desuden, hvor meget RC-filteret R701/C701 ovenfor dæmper ved f_stop.');
  M.Para(
    'Vælg en approksimation i tabellen og tryk Send valgt approksimation til Modul 1 (eller' +
    ' dobbeltklik). Programmet skifter til Modul 1, sætter filtertypen til lavpas, fylder' +
    ' tolerance-skemaet med f_p = f_max, f_s = f_stop, A_p og A_s og overfører den valgte' +
    ' approksimation, orden og f_c til designet.');
  M.Para(
    'Eksempel: 12 bit, f_s = 100 kHz, f_max = 20 kHz, ½ LSB og en forstyrrer på −20 dBFS giver' +
    ' f_stop = 80 kHz og A_s = 58,3 dB. Det kræver Butterworth orden 6, Chebyshev I eller' +
    ' invers Chebyshev orden 4 og elliptisk orden 4.');
  M.Note(
    'Kravet er stejlt, fordi f_stop ligger tæt på f_max. Oversampling (højere f_s) flytter' +
    ' f_stop op og sænker ordenen markant; se [[9.3|afsnit 9.3]].');
  M.Section('9.3', 'Referencedrift, oversampling og dither', 'reference drift ppm rss worst case oversampling osr dither decimering ekstra bit');
  M.Sub('Referencebudget');
  M.Para(
    'Spændingsreferencen er ofte den største kilde til absolut fejl. Budgettet samler initial' +
    ' tolerance, temperaturdrift (ppm/°C · ΔT), langtidsdrift, line- og load-regulering og' +
    ' støj. Summen vises både som værste tilfælde (lineær sum) og som RSS (kvadratsum), i ppm' +
    ' og i LSB.');
  M.Formula(
    'Værste tilfælde: E = Σ|e_i|        RSS: E = √(Σ e_i²)' +
    #10 +
    '1 LSB = 10⁶ / 2^N ppm   (15,26 ppm ved 16 bit)');
  M.Para(
    'Fra Etape 15 er Brug fælles worst-case-indstillinger slået til som standard. Så kommer' +
    ' initial tolerance, TK og T_min/T_max fra de fælles indstillinger (reference: 1 %, 50' +
    ' ppm/K), se [[1.4|afsnit 1.4]]. Fjern fluebenet for at bruge databladets værdier for en' +
    ' præcisionsreference.');
  M.Sub('Oversampling og dither');
  M.Para(
    'Oversampling med faktor OSR og midling (decimering) giver ½ bit pr. fordobling af OSR,' +
    ' men kun hvis der er nok støj på signalet til at sløre kvantiseringstrinene. Ellers skal' +
    ' der tilføjes dither.');
  M.Formula(
    'Ekstra bit: ΔN = ½·log2(OSR)        OSR = 4^ΔN' +
    #10 +
    'Mindste gaussiske dither: σ_min = LSB · √( ln(2^(w+1)/π) / (2π²) )');
  M.Para(
    'Formlen kommer fra kravet om, at middelværdiens fejl skal være under ½ af den nye LSB (w' +
    ' ekstra bit). Alternativt kan der bruges ligefordelt dither på 1 LSB top-top, som giver' +
    ' en eksakt middelværdi. Programmet viser OSR, antal bit der skal skiftes til højre efter' +
    ' summering, den nye datarate, den krævede samlede støj og hvor meget dither der skal' +
    ' lægges til den eksisterende støj.');
  M.Note('Oversampling hjælper ikke på INL og andre systematiske fejl, kun på hvid støj og kvantisering.');
end;

procedure AddHelpChapter10(M: THelpManual);
begin
  M.Chapter('10', 'Modul 8: Sensorer, målebroer og signalkonditionering', 'sensorer målebro signalkonditionering modul 8');
  M.Para(
    'Modul 8 har fire under-faner: Wheatstone-bro, Temperatur (med under-fanerne NTC, Pt100 /' +
    ' Pt1000 og Termoelement), 4-20 mA og Støj & lock-in. Eksporten giver SPICE (.op for broen' +
    ' og .dc-temperatursweep for NTC-deleren), stykliste med R8xx og RT801 og C-header med' +
    ' EE_SENS_*, inklusive Steinhart-Hart-koefficienter og en opslagstabel som static const float.');
  M.Section('10.1', 'Wheatstone-bro og strain gauge', 'wheatstone bro strain gauge kvartbro halvbro fuldbro gf ledning 2-leder 3-leder sense' + ' nultrim kalibrering shunt');
  M.Para(
    'Broen har armene R1 (øverst venstre), R2 (nederst venstre), R3 (øverst højre) og R4' +
    ' (nederst højre). Udgangen er forskellen mellem de to delere.');
  M.Formula(
    'V_out = V_b · ( R2/(R1 + R2) − R4/(R3 + R4) )' +
    #10 +
    'Lineær tilnærmelse: V_out ≈ V_exc · GF · ε · k/4   (k = antal aktive arme)');
  M.Para(
    'En kvartbro har én aktiv gauge (R2). En halvbro til bøjning har to arme med modsat' +
    ' fortegn, og en fuldbro har fire. Flere aktive arme giver mere signal, mindre ulinearitet' +
    ' og temperaturkompensation.');
  M.Sub('Ledninger');
  M.Table(
    'Kobling | Virkning af ledningsmodstand R_L' +
    #10 +
    'Kvartbro, 2-leder | Gauge-armen får 2·R_L i serie: offset og temperaturdrift' +
    #10 +
    'Kvartbro, 3-leder | Gauge-armen og nabo-armen får hver R_L: kompenserer' +
    #10 +
    'Halvbro | Hver aktiv arm får R_L' +
    #10 +
    'Fuldbro uden sense | 2·R_L i serie med broen dæmper excitationen' +
    #10 +
    '4- eller 6-leder med sense | Excitationen måles ved broen: ingen dæmpning');
  M.Sub('Trim og kalibrering');
  M.Formula(
    'Nultrim (parallel over en arm): R_p = R0·(R0 − ΔR)/ΔR' +
    #10 +
    'Shunt-kalibrering (kvartbro): R_cal = R0/(GF·ε_cal) − R0');
  M.Para('Kontrol i ngspice: V(bp, bn) = 2,49394 mV, samme som programmet.');
  M.Section('10.2', 'Temperatursensorer: NTC, Pt100/Pt1000 og termoelementer', 'ntc steinhart-hart beta pt100 pt1000 callendar-van dusen iec 60751 termoelement type k j' + ' t e n nist its-90 cjc koldt loddested selvopvarmning lut');
  M.Sub('NTC');
  M.Formula(
    'β-model: R(T) = R0 · exp(β·(1/T − 1/T0))   (T i kelvin)' +
    #10 +
    'Steinhart-Hart: 1/T = A + B·ln R + C·(ln R)³');
  M.Para(
    'A, B og C kan beregnes ud fra tre kalibreringspunkter (T, R). NTC''en sidder fra V_ref i' +
    ' en deler med R_serie til jord. Auto-R_serie vælger den E96-værdi, der giver den mest' +
    ' lineære udgang over temperaturområdet. Med en parallelmodstand kan kurven lineariseres' +
    ' yderligere.');
  M.Sub('Linearisering med R_par (R808)');
  M.Formula('R_par = R(T0) · (β − 2·T0)/(β + 2·T0)   (T0 i kelvin)');
  M.Para(
    'Formlen giver NTC ∥ R_par en vendetangent i T0, så modstanden bliver næsten lineær' +
    ' omkring T0. Gruppen Linearisering med R_par vælger T0 som midten af området, en valgt' +
    ' temperatur (Vendepunkt T0) eller en egen R_par-værdi. Med β-modellen bruges β direkte;' +
    ' med Steinhart-Hart bruges den effektive β mellem T_min og T_max.');
  M.Para(
    'Tabellen viser R_par og den nærmeste E96-værdi, R-linearitetsfejlen for NTC''en alene og' +
    ' for NTC ∥ R_par (relevant ved strømexcitation) og, når Brug R_par parallelt med NTC i' +
    ' deleren er slået til, R_par i deleren og deler-fejlen med den.');
  M.Para(
    'Eksempel: 10 kΩ, β = 3435 K, −20…80 °C giver T0 = 303,15 K og R_par = 5,788 kΩ (E96 5,76' +
    ' kΩ). R-linearitetsfejlen falder fra 47,9 °C til −6,35 °C.');
  M.Note(
    'I en spændingsdeler lineariserer R_serie allerede kurven. R_par hjælper mest ved' +
    ' strømexcitation eller i en bro; i deleren kan den både forbedre og forværre resultatet,' +
    ' så sammenlign linearitetsfejlen med og uden.');
  M.Formula('Selvopvarmning: ΔT = P_NTC / δ   (δ = dissipationskonstant i mW/K)');
  M.Para(
    'Programmet viser ADC-opløsningen i °C og laver en opslagstabel (LUT), der kan kopieres' +
    ' direkte ind i firmware via C-headeren. Kontrol i ngspice: 1,31802 V ved 25 °C i begge.');
  M.Sub('Worst-case målefejl');
  M.Para(
    'Felterne R-tolerance og β-tolerance i gruppen NTC-model bruges sammen med R_serie og' +
    ' R_par (fælles R-tolerance og TK, se [[1.4|afsnit 1.4]]). Programmet regner ratiometrisk' +
    ' (ADC''en bruger samme V_ref som deleren) og aflæser temperaturen med den nominelle model.' +
    ' Tabellen viser fejlen ved T_eval og den største fejl i området, og grafen Linearitet' +
    ' viser fejlbåndet som stiplede kurver. Eksempel med standardværdierne: ±0,69 °C ved 25 °C' +
    ' (R_serie 73 %, R_NTC 27 %) og ±1,62 °C ved 80 °C. Selvopvarmning og ADC-kvantisering er' +
    ' ikke med.');
  M.Sub('Pt100 og Pt1000 (IEC 60751)');
  M.Formula(
    'T ≥ 0 °C: R = R0·(1 + A·T + B·T²)' +
    #10 +
    'T < 0 °C: R = R0·(1 + A·T + B·T² + C·(T − 100)·T³)' +
    #10 +
    'A = 3,9083·10⁻³, B = −5,775·10⁻⁷, C = −4,183·10⁻¹²');
  M.Para(
    'Tolerancer: klasse AA ±(0,1 + 0,0017·|t|), A ±(0,15 + 0,002·|t|), B ±(0,3 + 0,005·|t|) og' +
    ' C ±(0,6 + 0,01·|t|) °C. Ved 2-leder lægges ledningsmodstanden direkte til målingen;' +
    ' 3-leder kompenserer, når lederne er ens; 4-leder fjerner den helt. Pt100 ved 100 °C' +
    ' giver 138,5055 Ω.');
  M.Sub('Termoelementer');
  M.Para(
    'Type K, J, T, E og N beregnes med NIST ITS-90-polynomierne (NIST SRD 60). Den omvendte' +
    ' retning (temperatur fra spænding) løses med Newton-iteration på referencefunktionen, så' +
    ' de to retninger er indbyrdes konsistente.');
  M.Formula('V_målt = E(T_varm) − E(T_kold)');
  M.Para(
    'Koldt loddested (CJC): termoelementet måler kun forskellen mellem den varme og den kolde' +
    ' ende. Mål temperaturen ved klemmerne (fx med en NTC eller en Pt100), regn E(T_kold) og' +
    ' læg den til den målte spænding, før temperaturen findes. Type K ved 100, 500 og 1000 °C' +
    ' giver 4,096, 20,644 og 41,276 mV, som i NIST-tabellen.');
  M.Section('10.3', '4–20 mA strømsløjfe og lavniveau-støj med lock-in', '4-20 ma strømsløjfe shunt compliance namur ne43 støj 1/f lock-in synkrondetektion enbw');
  M.Sub('4–20 mA');
  M.Para(
    'En 4–20 mA-sløjfe er robust over lange kabler, fordi strømmen er den samme overalt i' +
    ' sløjfen. Transmitteren skal have nok spænding tilbage (compliance) ved den højeste strøm.');
  M.Formula(
    'R_sløjfe,max = (V_s,min − V_tx,min)/I_max' +
    #10 +
    'R_linje = 2·L·r        R_shunt ≤ R_sløjfe,max − R_linje − R_øvrige' +
    #10 +
    'P_tx = (V_s − I·R_total)·I        P_shunt = I²·R_shunt');
  M.Para(
    'NAMUR NE43 definerer måleområdet 3,8–20,5 mA. Strømme på højst 3,6 mA eller mindst 21 mA' +
    ' betyder fejl i transmitteren. Programmet viser grænserne og shunt-spændingerne.');
  M.Sub('Støj og lock-in');
  M.Para(
    'Støjtætheden er summen af termisk støj i kildemodstanden, forstærkerens spændings- og' +
    ' strømstøj og et 1/f-knæk f_c.');
  M.Formula(
    'e_n²(f) = (4kTR + e_amp² + (i_amp·R)²) · (1 + f_c/f)' +
    #10 +
    'Integreret: V² = e_w² · ((f_H − f_L) + f_c·ln(f_H/f_L))');
  M.Para(
    'En DC-måling samler hele 1/f-støjen op. En lock-in-forstærker modulerer signalet ved f_m' +
    ' langt over 1/f-knækket og demodulerer synkront, så kun støjen i en smal båndbredde' +
    ' omkring f_m tæller.');
  M.Formula(
    'ENBW (kaskade af RC-filtre): 1. orden 1/(4τ), 2. orden 1/(8τ), 3. orden 3/(32τ), 4. orden' +
    ' 5/(64τ)' +
    #10 +
    'Støj i lock-in: V_n = e_n(f_m) · √ENBW');
  M.Para(
    'Programmet sammenligner SNR for DC-måling og lock-in, så du kan se, hvor meget' +
    ' synkrondetektionen vinder.');
end;

procedure AddHelpChapter11(M: THelpManual);
begin
  M.Chapter('11', 'Modul 9: Diskrete halvledere, magnetik og tidskredsløb', 'diskret mosfet bjt magnetik spole tidskredsløb modul 9');
  M.Para(
    'Modul 9 har fire under-faner: MOSFET & BJT (med MOSFET, BJT og SOA & inrush), Spoler &' +
    ' magnetik, Pierce & 555 og Zener & LDO. SPICE-eksporten følger den aktive fane' +
    ' (MOSFET-switchtrin, spole, Pierce som .ac, 555 med hysterese-kontakt eller Zener som' +
    ' .dc-sweep). Styklisten bruger R9xx, C9xx, L9xx, Q9xx, D9xx, Y9xx og U9xx, og C-headeren EE_DISC_*.');
  M.Section('11.1', 'MOSFET gate-charge, switchtab og BJT-mætning', 'mosfet gate charge qg qgd miller plateau switchtab koblingstid gate driver rg termisk' + ' løbskhed bjt mætning forced beta rb');
  M.Sub('MOSFET');
  M.Para(
    'Gate-ladningskurven fra databladet deles i tre afsnit: op til plateauspændingen V_gp (C1' +
    ' = Q_gs/V_gp), Miller-plateauet (Q_gd ved konstant V_gp) og resten op til' +
    ' driverspændingen. Gate-kredsen har R_tot = R_drv + R_g,ext + R_g,int.');
  M.Formula(
    'Tænding: t_ri = τ1·ln((V_drv − V_th)/(V_drv − V_gp)),  τ1 = R_tot·C1' +
    #10 +
    'Miller: t_fv = Q_gd·R_tot/(V_drv − V_gp)' +
    #10 +
    'Slukning: t_rv = Q_gd·R_tot/V_gp,  t_fi = τ1·ln(V_gp/V_th)' +
    #10 +
    'Tab: P_cond = I_D²·D·R_DS(on)(T_J)' +
    #10 +
    'P_sw = ½·V_DS·I_D·(t_ri + t_fv + t_rv + t_fi)·f_sw + ½·C_oss·V_DS²·f_sw' +
    #10 +
    'P_gate = Q_g·V_drv·f_sw  (afsættes i modstandene, ikke i MOSFET''en)');
  M.Para(
    'R_DS(on) stiger med temperaturen: R_DS(on)(T_J) = R_DS(on),25·(1 + α/100)^(T_J − 25). T_J' +
    ' findes som den laveste ligevægt mellem tab og R_thJA. Findes ingen ligevægt under 400' +
    ' °C, eller er sløjfeforstærkningen R_thJA·dP/dT_J ≥ 1, melder programmet termisk' +
    ' løbskhed. Programmet viser også den gate-strøm, der skal til for en ønsket koblingstid,' +
    ' og den største R_g,ext, der overholder den.');
  M.Para('Kontrol mod ngspice (48 V, 10 A): Miller-fald 8,77 ns og stigning 10,30 ns mod 8,87 ns og 10,43 ns.');
  M.Para(
    'Knappen Vælg fra database... i gruppen MOSFET (datablad) udfylder databladsfelterne fra' +
    ' komponentdatabasen ([[1.5|afsnit 1.5]]). Knappen Send til Modul 3 sender R_DS(on) ved' +
    ' den beregnede T_J og den ækvivalente skiftetid ½·((t_ri + t_fv) + (t_rv + t_fi)) til' +
    ' SMPS-effekttrinnet i Modul 3, så Modul 3''s koblingstab svarer til dette arbejdspunkt' +
    ' ([[1.7|afsnit 1.7]]).');
  M.Note(
    'Netlisten bruger konstante kapaciteter. Plateauet og koblingstiderne passer, men den' +
    ' fulde 0–100 %-kurve afviger i triode-halen.');
  M.Sub('BJT som kontakt');
  M.Formula('I_B,krav = I_C/β_forced + V_BE(sat)/R_BE        R_B ≤ (V_in,min − V_BE)/I_B,krav');
  M.Para(
    'β_forced vælges typisk 10–20, så transistoren er sikkert mættet over hele β-spredningen.' +
    ' Programmet kontrollerer også overstyringen β_min·I_B/I_C ≥ 1 ved V_in,min og effekten i' +
    ' R_B ved V_in,max.');
  M.Section('11.2', 'Spoler og transformatorer: A_L, luftgab, mætning og Litz-tråd', 'spole transformator al luftgab fringing mclyman mætning bmax skin litz trådtykkelse awg' + ' kobberfyldning');
  M.Formula(
    'Flux: B_pk = L·I_pk/(N·A_e)   (uafhængig af luftgabet)' +
    #10 +
    'Med luftgab: L = F·µ0·N²·A_e/(l_g + l_e/µ_r)' +
    #10 +
    'Fringing (McLyman): F = 1 + (l_g/√A_e)·ln(2G/l_g),  G = vindueshøjde' +
    #10 +
    'A_L-metode: N = ⌈√(L/A_L)⌉');
  M.Para(
    'Programmet finder det mindste antal vindinger, der holder B_pk under B_max, og løser' +
    ' derefter luftgabet, så induktansen passer. Med A_L-metoden (købt kerne med fast gab)' +
    ' beregnes N direkte.');
  M.Sub('Tråd og skin-effekt');
  M.Formula('A_cu = I_rms/J        δ = √(ρ/(π·f·µ0))   (Cu: ca. 0,21 mm ved 100 kHz)');
  M.Para(
    'R_ac/R_dc for en rund leder regnes eksakt med Kelvin-funktionerne (ber og bei). Når' +
    ' tråddiameteren er større end ca. 2δ, anbefaler programmet Litz-tråd med strengdiameter' +
    ' højst δ. Kobberfyldningen viser, om viklingen kan være i kernens vindue. Kontrol: en 47' +
    ' µH-spole har 5,984 A efter 10 µs i både programmet og ngspice.');
  M.Note(
    'Kun skin-effekten er med. Nærhedseffekt (proximity) i flerlagsviklinger og kernetab er' +
    ' ikke modelleret, og mætning er ikke med i SPICE-netlisten.');
  M.Section('11.3', 'Pierce-oscillator, NE555 og Zener/LDO', 'pierce krystal oscillator cl c1 c2 negativ modstand drive level pulling 555 cmos-555' + ' zener ldo dropout');
  M.Sub('Pierce-oscillator');
  M.Formula(
    'C_L = C1·C2/(C1 + C2) + C_stray   (typisk C1 = C2 = 2·(C_L − C_stray))' +
    #10 +
    'R_neg = −g_m·C1·C2 / ((g_m·C0)² + ω²·(C1·C2 + C0·(C1 + C2))²)   (Vittoz)' +
    #10 +
    'g_m,crit = 4·ESR·ω²·(C0 + C_L)²        DL = ESR·(π·f·(C0 + C_L)·V_pp)²/2');
  M.Para(
    'Marginen |R_neg|/ESR og g_m/g_m,crit skal være mindst 5 for sikker start. Drive level' +
    ' skal holdes under krystallets maksimum, ellers ældes krystallet hurtigere; en' +
    ' seriemodstand mellem driverens udgang og krystallet sænker drive level. Pulling i ppm' +
    ' viser, hvor meget frekvensen flytter sig, hvis C_L afviger fra specifikationen. Kontrol:' +
    ' 16 MHz med 15 pF giver −573,8 Ω i både programmet og ngspice.');
  M.Sub('555');
  M.Formula('Astabil: t_H = R_H·C·ln((V_c − V_cc/3)/(V_c − 2V_cc/3)),  t_L = R_B·C·ln2');
  M.Para(
    'Uden diode er R_H = R_A + R_B og V_c = V_cc; med diode over R_B er R_H = R_A og V_c =' +
    ' V_cc − V_f, hvilket giver duty cycle under 50 %. NE555 (bipolar) og CMOS-555' +
    ' (TLC555/ICM7555) har hver deres grænser for strøm og frekvens. Kontrol (30 k/56 k/10 n):' +
    ' 596,1 µs og 388,2 µs mod 596,5 µs og 388,6 µs i ngspice. Se også [[2.8|hurtigberegneren]].');
  M.Sub('Zener og LDO');
  M.Formula(
    'V_Z = V_Z0 + r_z·I_Z        R_s,max = (V_in,min − V_Z,max)/(I_L,max + I_Z,min)' +
    #10 +
    'LDO: P = (V_in − V_out)·I_out + V_in·I_q,  T_J = T_a + R_thJA·P');
  M.Para(
    'Zener-shunten kontrolleres i begge yderpunkter: mindste Zener-strøm ved V_in,min og' +
    ' I_L,max, og største effekt i Zener og R_s ved V_in,max og I_L,min. For LDO''en vises' +
    ' dropout-margin, virkningsgrad og en valgfri formodstand, der flytter effekt væk fra regulatoren.');
  M.Sub('Worst-case for 555 og zener');
  M.Para(
    '555-timeren viser frekvens og duty (astabil) eller pulsbredde (monostabil) som min … max.' +
    ' Variablerne er R_A, R_B og C (fælles tolerance og TK), 555''ens egen tidsfejl og med' +
    ' diode også V_CC og V_f (±10 %, −2 mV/K). 555''ens tidsfejl er typiske databladsværdier:' +
    ' NE555 2,25 % og 150 ppm/K astabilt, 1 % og 50 ppm/K monostabilt; CMOS-typen 1 % og 100' +
    ' ppm/K astabilt, 1 % og 75 ppm/K monostabilt. Standardeksemplet (1 kHz, 60 %) giver 910,9' +
    ' Hz … 1,139 kHz, og C står for 77 %.');
  M.Para(
    'Zener-shunten har feltet TK for V_Z (mV/K, standard 2 mV/K for 5,1 V-klassen). Worst-case' +
    ' tager V_in og I_L over deres intervaller, V_Z med modulets tolerance og TK, og R_s med' +
    ' fælles tolerance og TK. Standardeksemplet giver I_Z,min = 748 µA, altså under kravet på' +
    ' 1 mA, selv om den nominelle beregning er OK. R_s er valgt som næste E-værdi under' +
    ' R_s,max, og det er ikke nok, når R_s selv har tolerance. Vælg en lavere R_s eller en' +
    ' E-serie med strammere tolerance. Se [[1.4|afsnit 1.4]].');
  M.Section('11.4', 'MOSFET-SOA og inrush ved kapacitiv last', 'soa safe operating area inrush indkobling kapacitiv last hot-swap soft-start dv/dt gate' + ' kondensator strømbegrænsning lineær drift zth transient termisk impedans superposition' + ' konstant effekt uvlo fejltimer i2t load switch');
  M.Para(
    'En load switch eller et hot-swap-kredsløb, der lader en stor kondensator op, arbejder i' +
    ' lineær drift. MOSFET''en får både høj V_DS og høj strøm på samme tid. Det er en klassisk' +
    ' årsag til fejl i felten, selv om den samlede energi er lille. Fanen SOA & inrush' +
    ' simulerer indkoblingen og regner junction-temperaturen.');
  M.Sub('Styring og last');
  M.Table(
    'Styring | Strøm under opladning | Typisk kredsløb' +
    #10 +
    'dV/dt-styring | I_D = C·V_in/t_ramp + I_last(V_ud) | Gate-kondensator, load switch med soft-start' +
    #10 +
    'Strømbegrænsning | I_D = I_lim | Hot-swap-controller med sense-modstand' +
    #10 +
    'Hård indkobling | I_D = (V_in − V_ud)/(R_DS(on) + R_path) | Ingen styring (sammenligning)');
  M.Para(
    'Lasten kan være ingen, en modstand, en konstant strøm eller en konstant effekt. De to' +
    ' sidste starter først over V_UVLO, som for en DC/DC-konverter. En konstant effekt-last er' +
    ' den farlige: under opstart trækker den P/V, og er strømgrænsen for lav, når V_ud aldrig' +
    ' op. Programmet melder det som stop.');
  M.Formula(
    'V_DS = V_in − V_ud − I_D·R_path        P_D = I_D·V_DS        C·dV_ud/dt = I_D −' +
    ' I_last(V_ud)');
  M.Para(
    'Strømbegrænsning og hård indkobling integreres med Runge-Kutta (4. orden) med 4000' +
    ' tidsskridt. Ved dV/dt-styring følger V_ud gate-rampen.');
  M.Sub('Z_th afledt af SOA-kurverne');
  M.Para(
    'Databladets SOA-kurver er angivet ved T_C = 25 °C, og hver kurve svarer til en enkelt' +
    ' rektangulær puls. Linjen for pulsbredden t ved V_DS giver derfor transient termisk impedans:');
  M.Formula('Z_th(t) = (T_j,max − 25 °C) / (V_DS·I_SOA(t))');
  M.Para(
    'Mellem punkterne interpoleres log-log. Under korteste punkt bruges Z_th ∝ √t' +
    ' (halvuendeligt legeme). DC-punktet er R_th,JC og lægges ved t = max(10 s, 10 × sidste' +
    ' punkt). Z_th gøres monoton.');
  M.Sub('Junction-temperatur ved superposition');
  M.Para(
    'Det faktiske effektforløb er ikke rektangulært (ved konstant strøm falder P_D lineært med' +
    ' V_DS). Programmet bruger derfor superposition af effekttrin med Z_th:');
  M.Formula('T_j(t) = T_C + Σ_k (P_k − P_(k−1))·Z_th(t − t_k)');
  M.Para(
    'Resultatet sammenlignes med T_j,max. Tabellen viser også den simple metode:' +
    ' middeleffekten over opladningstiden mod den tilladte effekt for en rektangulær puls af' +
    ' samme længde. Den simple metode er normalt for optimistisk ved konstant strøm og for' +
    ' pessimistisk ved dV/dt-styring.');
  M.Sub('Sikre valg og fejltimer');
  M.Para(
    'Ved dV/dt-styring finder programmet den korteste rampe, hvorfra alle langsommere ramper' +
    ' giver T_j ≤ T_j,max − 10 °C. Ved strømbegrænsning finder det det sikre I_lim-vindue: for' +
    ' lav I_lim giver stop eller timeout, og for høj I_lim overopheder MOSFET''en. Meget korte' +
    ' ramper og meget høje strømgrænser kan se sikre ud, fordi strømmen så kun begrænses af' +
    ' R_DS(on) + R_path. De tælles ikke med. Gate-kondensatoren for den valgte rampe er C_gate' +
    ' = I_G·t_ramp/V_in. I²t under opladningen bruges til at kontrollere stik og sikring.');
  M.Note(
    'Kontrol: Uden last giver strømbegrænsning t = C·V/I og en energi i MOSFET''en lig ½·C·V²' +
    ' minus tabet i R_path. Hård indkobling giver I_peak = V/(R_DS(on) + R_path), E =' +
    ' ½CV²·R_DS(on)/R_tot og I²t = V²C/(2R_tot). T_j-forløbet er kontrolleret mod en uafhængig' +
    ' Python-beregning med 40.000 tidsskridt. Største afvigelse er 0,01 °C.');
  M.Note(
    'SOA-kurver ved høj V_DS er ofte svagere end den rene termiske grænse (Spirito-effekten).' +
    ' Aflæs derfor kurverne ved den faktiske V_in og ikke ved en lav spænding.');
end;

procedure AddHelpChapter12(M: THelpManual);
begin
  M.Chapter('12', 'Modul 10: Digitale interfaces, timing og logikniveauer', 'digital interface i2c rs-485 can logik modul 10');
  M.Para(
    'Modul 10 har fire under-faner: I²C pull-up, RS-485 / CAN, Logikniveauer og Reset &' +
    ' debounce. Eksporten giver SPICE for I²C-bussen, RS-485 fail-safe (.op), CAN (.ac),' +
    ' niveauskifteren og RC-debounce/reset, stykliste med R10xx, C10xx og Q10xx og C-header med EE_DIO_*.');
  M.Section('12.1', 'I²C pull-up-dimensionering og buskapacitans', 'i2c pull-up rp buskapacitans stigetid standard fast fast-mode plus um10204');
  M.Para(
    'Pull-up-modstanden skal være stor nok til, at udgangene kan trække bussen lav, og lille' +
    ' nok til, at stigetiden holder (fra 30 % til 70 % af V_DD).');
  M.Formula(
    'R_p,min = (V_DD − V_OL,max)/I_OL' +
    #10 +
    'R_p,max = t_r/(0,8473·C_b)   (0,8473 = ln(0,7/0,3))');
  M.Table(
    'Tilstand | Bitrate | t_r,max | I_OL | C_b,max' +
    #10 +
    'Standard-mode | 100 kHz | 1000 ns | 3 mA | 400 pF' +
    #10 +
    'Fast-mode | 400 kHz | 300 ns | 3 mA | 400 pF' +
    #10 +
    'Fast-mode Plus | 1 MHz | 120 ns | 20 mA | 550 pF');
  M.Para(
    'V_OL,max er 0,4 V ved V_DD over 2 V, ellers 0,2·V_DD (NXP UM10204). Programmet plotter' +
    ' det tilladte vindue over C_b fra 10 til 500 pF og anbefaler den største E-serie-værdi' +
    ' mellem R_p,min og 80 % af R_p,max, så der er 20 % reserve på stigetiden. Kontrol: Fm med' +
    ' 150 pF og 1,87 kΩ giver 237,7 ns i både programmet og ngspice.');
  M.Note(
    'Buskapacitansen er summen af sporene, kablerne og alle tilsluttede pins (typisk 5–10 pF' +
    ' pr. enhed). Mål eller estimér den hellere for højt end for lavt.');
  M.Sub('Worst-case');
  M.Para(
    'To rækker viser stigetiden og strømmen i lav tilstand som min … max med V_DD (forsyning),' +
    ' R_p (tolerance + TK) og C_b (kondensator-tolerancen, her brugt som usikkerhed på' +
    ' skønnet). Hver række siger OK, hvis max holder sig under t_r,max eller I_OL. Se' +
    ' [[1.4|afsnit 1.4]].');
  M.Section('12.2', 'RS-485 og CAN: terminering, fail-safe og kabellængde', 'rs-485 can terminering fail-safe bias unit load kabellængde stub split termination iso 11898');
  M.Sub('RS-485');
  M.Para(
    'Termineringen i begge ender skal matche kablets Z0 (typisk 120 Ω). Når ingen driver er' +
    ' aktiv, skal modtagerne se en defineret tilstand. Fail-safe-bias med R_pu fra A til V_CC' +
    ' og R_pd fra B til GND sikrer, at tomgangsspændingen er over 200 mV.');
  M.Formula(
    'Tomgang: V_AB = V_CC·R_L/(2R_b + R_L),  R_L = R_T1 ∥ R_T2 ∥ R_rx' +
    #10 +
    'Tilpasset forspændt ende: R_T1 ∥ 2R_b = Z0' +
    #10 +
    'R_rx = 24 kΩ/UL_total (differentielt)');
  M.Para(
    'Driverens samlede last skal være mindst 54 Ω (TIA-485 testlast), og der må højst være 32' +
    ' unit loads. Kabellængden begrænses af tommelfingerreglen bitrate·længde ≤ 10⁸ bit·m/s og' +
    ' højst 1200 m. Stubbe skal være kortere end t_r·v/10. Kontrol: E96-værdier giver 252,82' +
    ' mV tomgang mod 252,8 mV i ngspice.');
  M.Sub('CAN');
  M.Formula(
    'Største længde: L_max = (SP·t_bit/2 − t_loop)/t_p' +
    #10 +
    'Delt terminering: 2 × Z0/2 med C_split,  f_c = 1/(2π·(Z0/4)·C_split)');
  M.Para(
    'SP er samplepunktet (typisk 75–87,5 %), t_loop er transceiverens loop-forsinkelse og t_p' +
    ' kablets forsinkelse pr. meter. Delt terminering sender common-mode-støj til jord gennem' +
    ' C_split (typisk 4,7 nF).');
  M.Note('Kabellængderne er tommelfingerregler. Tjek altid transceiverens datablad.');
  M.Section('12.3', 'Logikniveauer, N-MOSFET-niveauskifter og RC-debounce', 'logikniveau voh vol vih vil støjmargin kompatibilitet 1v2 1v8 3v3 5v niveauskifter level' + ' shifter debounce schmitt reset');
  M.Sub('Logikniveauer');
  M.Formula('NM_H = V_OH,min(driver) − V_IH,min(modtager)        NM_L = V_IL,max(modtager) − V_OL,max(driver)');
  M.Para(
    'To familier er kompatible, når begge støjmarginer er positive, og driverens V_OH,max ikke' +
    ' overstiger modtagerens tilladte indgang. Programmet har 1,2/1,8/2,5/3,3/5 V CMOS, 74LVC' +
    ' (5 V-tolerant) og TTL og viser en kompatibilitetsmatrix og en overspændingskontrol.');
  M.Note(
    '3,3 V CMOS kan typisk ikke drive 5 V CMOS sikkert (V_IH = 3,5 V), men kan drive TTL og' +
    ' 74HCT. Brug en niveauskifter eller en HCT-buffer.');
  M.Sub('Bidirektionel N-MOSFET-niveauskifter');
  M.Para(
    'Den klassiske skifter med gate på den lave forsyning kræver V_DD,L ≥ V_th,max + 0,4 V for' +
    ' lav R_DS(on). Pull-ups på hver side dimensioneres ud fra stigetid og bitrate.');
  M.Formula(
    'R ≤ t_r/(0,8473·C) på hver side        I_sink = V_DD,L/R_L + V_DD,H/R_H ≤ I_OL' +
    #10 +
    'V_OL på modsatte side = V_OL + I_sink·R_DS(on)');
  M.Para(
    'Kontrol (3,3/5 V, 400 kbit/s): programmets stigetid er konservativ, 737 ns mod 780 ns på' +
    ' høj side og 747 ns mod 565 ns på lav side i ngspice, fordi MOSFET''en hjælper med at' +
    ' oplade den lave side.');
  M.Sub('Debounce og reset');
  M.Para(
    'Debounce-kredsen har kontakten til GND, R1 som pull-up og R2 i serie med C til en' +
    ' Schmitt-trigger-indgang.');
  M.Formula(
    'Tryk: t_tryk = R2·C·ln(V_DD/V_T−)        Slip: t_slip = (R1 + R2)·C·ln(V_DD/(V_DD − V_T+))' +
    #10 +
    'RC-reset: t_reset = R·C·ln(V_DD/(V_DD − V_th)),  R = R_ext ∥ R_pu,int');
  M.Para(
    'Værste tilfælde bruger V_T−,max for tryk og V_T+,min for slip, og begge tider skal være' +
    ' længere end kontaktens prelletid. En tidssimulering med prellende kontakt viser, hvor' +
    ' mange skift udgangen laver. Kontrol: 2 skift i både programmet og ngspice med 10 ms prel.');
end;

procedure AddHelpChapter13(M: THelpManual);
begin
  M.Chapter('13', 'Modul 11: Batteri, energy harvesting og lavenergi-budget', 'batteri energy harvesting lavenergi modul 11');
  M.Para(
    'Modul 11 har tre under-faner: Strømprofil & levetid, Pulslast & peak-shaving og Ladning,' +
    ' NTC & UVLO. Eksporten giver SPICE (batteri med R_int og kondensator med ESR under' +
    ' pulslast, NTC-deler som .dc-temperatursweep og UVLO som .tran med rampe), stykliste med' +
    ' R11xx, C11xx, U11xx og RT1101 og C-header med EE_BAT_*.');
  M.Section('13.1', 'Strømprofil og batterikemier', 'strømprofil tilstande deep sleep i_avg levetid li-ion lifepo4 lisocl2 nimh alkaline' + ' temperatur selvafladning regulator');
  M.Para(
    'Strømprofilen har op til 10 driftstilstande med navn, strøm, varighed og interval.' +
    ' Tilstanden udføres én gang pr. interval. Én tilstand kan have interval 0; den er' +
    ' grundtilstanden (typisk deep sleep) og fylder resten af tiden.');
  M.Formula(
    'd_k = t_k/T_k        d_0 = 1 − Σ d_k        I_last,avg = Σ I_k·d_k' +
    #10 +
    'Lineær regulator: I_bat = I_last + I_Q' +
    #10 +
    'Switch-regulator: I_bat = I_last·V_last/(η·V_bat) + I_Q');
  M.Para(
    'Resultatet er gennemsnitsstrømmen på last- og batterisiden, energi pr. cyklus i µJ og mWh' +
    ' og hver tilstands andel af ladningen som søjlediagram. Søjlerne viser straks, hvilken' +
    ' tilstand der skal optimeres først.');
  M.Sub('Kapacitet og levetid');
  M.Para(
    'Kemierne er Li-ion, LiFePO4, LiSOCl2, NiMH og alkaline med nominel spænding, driftsområde' +
    ' og en temperaturfaktor (interpoleret mellem −40 og 85 °C). Selvafladningen er' +
    ' proportional med restladningen og fordobles for hver 10 °C over 20 °C.');
  M.Formula(
    'Q_0 = C_nom·N_p·k_T(T)·(1 − reserve)' +
    #10 +
    'dQ/dt = −I_bat − λ·Q        t_liv = ln(1 + λ·Q_0/I)/λ   (λ → 0: t_liv = Q_0/I)');
  M.Para('Levetiden vises i timer, dage og år sammen med en kurve over restladningen.');
  M.Note(
    'Kemitabellen bruger typiske værdier. Kapacitetens afhængighed af afladestrømmen (Peukert)' +
    ' og ældning ud over reserven er ikke modelleret, og R_int er konstant. For et hurtigt' +
    ' overslag, se [[2.8|Batterilevetid]] i Værktøjer.');
  M.Section('13.2', 'Pulslast og peak-shaving', 'pulslast spændingsdyk peak-shaving bulkkondensator superkondensator esr rint brownout');
  M.Para(
    'En radio- eller GSM-burst trækker en stor strøm i kort tid. Batteriets indre modstand' +
    ' giver et spændingsdyk, som kan nulstille mikrocontrolleren. En kondensator over lasten' +
    ' leverer pulsen og lader op igen i pausen.');
  M.Formula(
    'Uden kondensator: ΔV = I_peak·R_int' +
    #10 +
    'ΔV(t) = ΔI·[R_p + (R_int − R_p)·(1 − e^(−t/τ))],  R_p = R_int ∥ ESR,  τ = C·(R_int +' +
    ' ESR)');
  M.Para(
    'Programmet finder den mindste kapacitet og største ESR, der holder V_min over V_brownout' +
    ' ved slutningen af pulsen, og lægger kondensatorens tolerance til (C_nom ≥ C_min/(1 −' +
    ' tol)). En eksakt stykvis eksponentiel simulering af den stationære periode giver V_min,' +
    ' batteriets spidsstrøm og genopladningen.');
  M.Para(
    'Kontrol (3,3 V, R_int 15 Ω, 120 mA i 2 ms, 330 µF −20 %, ESR 100 mΩ): V_min = 2,582 V mod' +
    ' 2,5818 V i ngspice.');
  M.Para(
    'Fra Etape 15 er Brug fælles worst-case-indstillinger slået til som standard. Så er' +
    ' minus-tolerancen C-tolerance + |TK|·ΔT_max fra de fælles indstillinger (standard 5 % +' +
    ' 200 ppm/K · 65 K = 6,3 %). Fjern fluebenet for at skrive kondensatorens egen tolerance,' +
    ' fx −20 % for elektrolyt.');
  M.Note('R_int stiger ved kulde og ved lav ladetilstand. Dimensionér efter værste temperatur.');
  M.Section('13.3', 'Opladning, JEITA NTC-vinduer og UVLO', 'opladning rprog ladeic mcp73831 tp4056 ltc4054 bq2407x jeita ntc ts uvlo hysterese komparator enable');
  M.Sub('Ladestrøm');
  M.Formula('R_prog = K/I_lad   (fx MCP73831: K = 1000 V)');
  M.Para(
    'Programmet har MCP73831, TP4056, LTC4054 og bq2407x eller en egen K. Effekten og T_J i' +
    ' lade-IC''en vises, fordi en lineær lader afsætter (V_in − V_bat)·I_lad.');
  M.Sub('NTC-vindue (JEITA)');
  M.Para(
    'Lade-IC''ens TS-ben ser en deler med R_T1 fra V_ref til TS og R_T2 parallelt med NTC''en' +
    ' til GND. R_T1 og R_T2 løses, så skiftepunkterne ved 0, 10, 45 og 60 °C rammer IC''ens' +
    ' tærskler, og de faktiske skiftetemperaturer med E-serie-værdier vises.');
  M.Formula(
    'a = 1/k − 1  (k = V_TS/V_ref)        R_T1 = (a_k − a_v)/(1/R_k − 1/R_v)' +
    #10 +
    '1/R_T2 = a_k/R_T1 − 1/R_k   (k = kold grænse, v = varm grænse)');
  M.Sub('UVLO med hysterese');
  M.Para(
    'Underspændingsbeskyttelsen kan laves med en komparator med feedback-modstand eller med et' +
    ' EN-ben, der har en hysterese-strømkilde eller -dræn. Programmet regner værste tilfælde' +
    ' over modstandenes og referencens tolerance, over I_hys-tolerancen (EN-metoderne,' +
    ' standard 10 %) og fra Etape 14 også over den fælles TK for R og V_ref i hele' +
    ' temperaturområdet (se [[1.4|afsnit 1.4]]). Rækkerne viser desuden afvigelsen i procent' +
    ' og det største bidrag. Standardeksemplet (komparator) giver V_start = 3,195 … 3,422 V og' +
    ' V_stop = 2,899 … 3,118 V, og V_ref står for knap halvdelen.');
  M.Para(
    'Fra Etape 15 kommer UVLO''ens modstands- og V_ref-tolerance fra de fælles indstillinger,' +
    ' når Brug fælles worst-case-indstillinger er slået til (standard). Fjern fluebenet for at' +
    ' bruge egne værdier. I_hys-tolerancen er altid modulets egen.');
  M.Formula(
    'EN-ben: R1 = (V_start − V_stop)/I_hys' +
    #10 +
    'Kilde når aktiv: R2 = R1·V_th/(V_start − V_th)        Dræn når inaktiv: R2 =' +
    ' R1·V_th/(V_stop − V_th)');
  M.Para(
    'Kontrol (komparator, 1 M/604 k/10 M): start 3,3068 V og stop 3,0068 V mod 3,3079 V og' +
    ' 3,0054 V i ngspice.');
end;

procedure AddHelpChapter14(M: THelpManual);
begin
  M.Chapter('14', 'Modul 12: Kontrolteori, PID og faselåst sløjfe (PLL)', 'kontrolteori pid pll regulator modul 12');
  M.Para(
    'Modul 12 har to under-faner: PID-regulator og PLL loop-filter. Eksporten giver SPICE af' +
    ' den analoge PID i lukket sløjfe (.tran) og regulatoren alene (.ac) samt PLL-loopfilteret' +
    ' (.ac) og hele sløjfen som lineær fasemodel (.tran). Styklisten bruger R12xx, C12xx og' +
    ' U1201, og C-headeren EE_CTRL_* og EE_PLL_*.');
  M.Section('14.1', 'Analog og digital PID-regulator', 'pid pi p regulator tustin backward euler diskretisering anti-windup step-respons simc' + ' fasemargin op-amp realisering');
  M.Para(
    'Regulatoren kan være P, PI eller PID og angives i parallelform (K_p, K_i, K_d) eller' +
    ' standardform (K_p, T_i, T_d). Derivatleddet har et filter med T_f = T_d/N.');
  M.Formula(
    'Parallel: C(s) = K_p + K_i/s + K_d·s/(T_f·s + 1)' +
    #10 +
    'Standard: K_i = K_p/T_i,  K_d = K_p·T_d,  T_f = T_d/N');
  M.Para(
    'Processen er af 1. eller 2. orden med dødtid: G(s) = K/(τs + 1)·e^(−θs) eller K·ω_n²/(s²' +
    ' + 2ζω_n·s + ω_n²)·e^(−θs). SIMC-knappen foreslår en startindstilling efter Skogestads' +
    ' regler.');
  M.Sub('Analog realisering');
  M.Para(
    'Regulatoren realiseres med én inverterende op-amp (R1, R2, C1, C2 og R_d til' +
    ' derivatfilteret) plus en inverter. Komponenterne løses eksakt og afrundes til E-serie,' +
    ' og de realiserede K_p, K_i, K_d og T_f vises. Løsningen kræver reelle nulpunkter i regulatoren.');
  M.Formula('Z_in = R1 ∥ (R_d + 1/(sC1)),  Z_f = R2 + 1/(sC2)');
  M.Sub('Digital realisering');
  M.Para(
    'Regulatoren diskretiseres med Tustin (bilineær) eller Backward Euler ved' +
    ' samplingfrekvensen f_s. Koefficienterne skrives i C-headeren.');
  M.Formula(
    'Tustin: s = (2/T)·(1 − z⁻¹)/(1 + z⁻¹)        Backward Euler: s = (1 − z⁻¹)/T' +
    #10 +
    'u[k] = B0·e[k] + B1·e[k−1] + B2·e[k−2] − A1·u[k−1] − A2·u[k−2]');
  M.Para(
    'Step-responsen vises for den analoge, E-serie- og digitale regulator (med ZOH), sammen' +
    ' med oversving, stigetid og indsvingningstid. Bode-plottet viser regulatoren og den åbne' +
    ' sløjfe med fase- og forstærkningsmargin. Den digitale sløjfe medregner ZOH-forsinkelsen' +
    ' (1 − e^(−jωT))/(jωT).');
  M.Sub('Aktuatorbegrænsning og anti-windup');
  M.Para(
    'En rigtig aktuator mættes (PWM 0–100 %, en ventil der er helt åben). Uden anti-windup' +
    ' bliver integratoren ved med at vokse, mens udgangen står på grænsen, og når fejlen' +
    ' skifter fortegn, skal det ophobede integral først aflades. Det giver et stort oversving.');
  M.Para(
    'Slå Aktuatorbegrænsning med anti-windup til under Digital regulator, og indtast U_min og' +
    ' U_max. Den digitale simulering klipper så u til grænserne, og step-plottet viser både' +
    ' forløbet med anti-windup og det samme forløb uden (Digital uden anti-windup). Tabellen' +
    ' viser grænserne, om udgangen rammer dem, oversving og indsvingningstid uden anti-windup,' +
    ' og en advarsel hvis slutværdien kræver en u uden for grænserne.');
  M.Para(
    'Regulatoren køres på struktureret form med separate tilstande for I- og D-delen.' +
    ' Anti-windup er betinget integration: når u ligger uden for grænserne, og integraltrinnet' +
    ' ville skubbe den længere ud, beholdes det gamle integral. Til sidst klippes u.');
  M.Formula(
    'i[k] = i[k−1] + c0·e[k] + c1·e[k−1]          d[k] = d_A·d[k−1] + d_B·(e[k] − e[k−1])' +
    #10 +
    'u = K_p·e[k] + i[k] + d[k]' +
    #10 +
    'Tustin: c0 = c1 = K_i·T/2,  d_A = (2T_f − T)/(2T_f + T),  d_B = 2K_d/(2T_f + T)' +
    #10 +
    'Backward Euler: c0 = K_i·T,  c1 = 0,  d_A = T_f/(T_f + T),  d_B = K_d/(T_f + T)');
  M.Para(
    'Uden mætning giver formen præcis samme u som differensligningen med B og A (kontrolleret' +
    ' til 10⁻¹² for PI og PID med begge diskretiseringer). C-headeren indeholder' +
    ' EE_CTRL_U_MIN, EE_CTRL_U_MAX, EE_CTRL_I_C0, EE_CTRL_I_C1, EE_CTRL_D_A og EE_CTRL_D_B' +
    ' samt en færdig funktion:');
  M.Formula(
    'typedef struct { float i, d, e1; } ee_ctrl_state_t;   /* nulstil med = {0} */' +
    #10 +
    'static inline float ee_ctrl_step(ee_ctrl_state_t *s, float e);   /* e = reference − måling */');
  M.Para(
    'Er begrænsningen ikke slået til, skrives U_MIN/U_MAX som ±1e30 med en kommentar om, at de' +
    ' skal erstattes af aktuatorens område.');
  M.Para(
    'Eksempel (standardværdierne, 1. ordens proces med 50 ms dødtid, f_s = 200 Hz, 0 ≤ u ≤' +
    ' 1,5): uden anti-windup 3,83 % oversving og 1,68 s indsvingning; med anti-windup 0,21 %' +
    ' og 1,08 s. En C-test af ee_ctrl_step() mod en eksakt diskretiseret proces giver de samme tal.');
  M.Warning(
    'Grænserne gælder kun den digitale simulering. Den analoge op-amp-regulator mættes ved' +
    ' forsyningsspændingen og har brug for sin egen anti-windup (fx en zenerdiode over C2).');
  M.Para(
    'Kontrol: PID i lukket sløjfe med E-serie, op-amp på 10 MHz og 50 ms dødtid giver y_max =' +
    ' 1,0006 i både programmet og ngspice.');
  M.Section('14.2', 'PLL loop-filterdesign (Integer-N og Fractional-N)', 'pll loop filter charge pump kvco fpfd fasemargin banerjee 2. orden 3. orden reference' + ' spur fractional-n låsetid');
  M.Para(
    'Loopfilteret er passivt efter en charge pump. Programmet bruger Banerjees metode (PLL' +
    ' Performance, Simulation and Design, kap. 22–23). Indgangene er charge-pump-strømmen' +
    ' I_CP, VCO-forstærkningen K_VCO, f_PFD, f_VCO (som giver N = f_VCO/f_PFD), ønsket' +
    ' sløjfebåndbredde f_c og fasemargin φ.');
  M.Formula(
    'Åben sløjfe: L(s) = K_φ·K_VCO·Z(s)/(N·s)' +
    #10 +
    'Z(s) = (1 + sT2)/(s·(A2·s² + A1·s + A0)),  T2 = R2·C2' +
    #10 +
    '2. orden: T1 = (sec φ − tan φ)/ω_c,  T2 = 1/(ω_c²·T1),  C1 = A0·T1/T2,  C2 = A0 − C1,  R2' +
    ' = T2/C2');
  M.Para(
    '3. orden tilføjer R3 og C3, som dæmper referencespurs ekstra. Der er fire komponenter og' +
    ' tre ligninger, så programmet vælger det C1, der giver den største C3 (mindste R3 og' +
    ' dermed mindst termisk støj fra R3). Komponenterne afrundes til E-serie, og den faktiske' +
    ' f_c og fasemargin med de afrundede værdier vises.');
  M.Sub('Spurs og låsetid');
  M.Formula('Referencespur fra læk: spur = 20·log10(K_VCO·I_læk·|Z(jω_PFD)|/f_PFD)  dBc');
  M.Para(
    'Ved Fractional-N vises desuden en fraktional spur. Låsetiden findes ved at simulere et' +
    ' frekvensspring i den lineære model af hele sløjfen og måle, hvornår fejlen er under' +
    ' tolerancen. Bode-plottet viser åben og lukket sløjfe.');
  M.Para(
    'Tommelfingerregler: f_c bør være højst f_PFD/10, og fasemarginen typisk 45–60°. Højere' +
    ' f_c giver hurtigere låsning og mindre VCO-fasestøj tæt på bæreren, men dårligere' +
    ' dæmpning af referencespurs.');
  M.Note(
    'Modellen er lineær. Ved store frekvensspring kan en rigtig PLL lave cycle slips og være' +
    ' længere om at låse. Spur-estimatet tæller kun charge-pump-læk, ikke mismatch.');
  M.Para(
    'Kontrol: 3. orden med E96/E12 giver |Z(f_PFD)| = 5,407 Ω i både programmet og ngspice, og' +
    ' et spring på 10 MHz giver 2,864 MHz oversving i begge.');
end;

procedure AddHelpChapter15(M: THelpManual);
begin
  M.Chapter('15', 'Eksportformater, projektfiler, verifikation og begrænsninger', 'eksport projektfil verifikation begrænsninger');
  M.Para(
    'Dette kapitel beskriver de filer, programmet skriver, og samler verifikationen og de' +
    ' kendte begrænsninger.');
  M.Section('15.1', 'SPICE-netlister (.cir til LTspice og ngspice)', 'spice netliste cir ltspice ngspice simulering op-amp model meas ac tran');
  M.Para(
    'Fil → Eksportér SPICE-netliste (Ctrl+E) skriver en netliste for den aktive fane. Har' +
    ' fanen ingen netliste (Modul 5 og Værktøjer), eksporteres Modul 1 i stedet, og' +
    ' statuslinjen siger det. Netlisten er kompatibel med både LTspice og ngspice.');
  M.Bullets(
    'Hovedet er kommentarlinjer med titel, program, version og tidspunkt.' +
    #10 +
    'Komponenterne har de afrundede E-serie-værdier og refdes efter modulets nummerområde (fx' +
    ' R101 for første modstand i trin 1 i Modul 1 og R1201 i Modul 12).' +
    #10 +
    'Op-amps er en enkeltpolet makromodel med A_OL og GBW, defineret som subkredsløb i filen,' +
    ' så netlisten ikke kræver eksterne biblioteker.' +
    #10 +
    'Analysen er .ac, .tran, .op eller .dc afhængigt af modulet, og mange netlister har' +
    ' .meas-linjer, så resultatet kan sammenlignes direkte med programmet.');
  M.Para('Kør netlisten med ngspice -b fil.cir eller åbn den i LTspice.');
  M.Note(
    'ngspice i batch-tilstand udfører kun .meas for én analysetype pr. kørsel. I Modul 12 er' +
    ' .ac-linjerne derfor kommenteret ud; fjern * foran dem og sæt * foran .tran-linjerne for' +
    ' at køre AC-analysen. LTspice kører også kun én analyse ad gangen.');
  M.Warning(
    'Linjemodellen i Modul 2 fastfryser R, L, G og C ved referencefrekvensen. Brug fanen Tab &' +
    ' S-parametre til frekvensafhængige tab.');
  M.Section('15.2', 'Stykliste (BOM) og C99-headerfiler', 'bom stykliste csv markdown c header c99 define firmware refdes');
  M.Sub('Stykliste');
  M.Para(
    'BOM CSV og BOM MD samler komponenter fra alle moduler, der har et gyldigt design.' +
    ' CSV-filen bruger semikolon som skilletegn (så den åbner direkte i et dansk Excel) og har' +
    ' kolonnerne Pos, Antal, Reference, Type, Værdi, Værdi_SI, Tolerance, Pakke, Beskrivelse' +
    ' og Gruppe. Ens komponenter slås sammen på én linje med samlet antal.');
  M.Para(
    'Markdown-filen har en samlet tabel og en detaljeret tabel pr. trin, så den kan lægges' +
    ' direkte i et git-repository eller en wiki.');
  M.Sub('C99-header');
  M.Para(
    'Fil → Eksportér C99 header (Ctrl+H) samler konstanter fra alle moduler i én .h-fil med' +
    ' include-guard (filnavnet med _H). Hver værdi er et #define med parentes om og en' +
    ' kommentar med enheden; arrays er static const float. Navnene har et præfiks pr. modul.');
  M.Table(
    'Modul | Præfiks' +
    #10 +
    '1 | FILTER_* (orden, frekvenser, SOS-koefficienter)' +
    #10 +
    '2 | EE_PCB_*' +
    #10 +
    '3 | EE_PDN_*, EE_SMPS_*, EE_THERM_*' +
    #10 +
    '4 | EE_EMC_*, EE_XTALK_*, EE_SHIELD_SE_DB, EE_ESD_*' +
    #10 +
    '5 | EE_ISO_*, EE_PASCHEN_VB_V' +
    #10 +
    '6 | EE_RF_MATCH_*, EE_RF_LINK_*, EE_RF_CASC_*' +
    #10 +
    '7 | EE_ADC_*' +
    #10 +
    '8 | EE_SENS_* (inkl. Steinhart-Hart og LUT)' +
    #10 +
    '9 | EE_DISC_*' +
    #10 +
    '10 | EE_DIO_*' +
    #10 +
    '11 | EE_BAT_*' +
    #10 +
    '12 | EE_CTRL_* (inkl. U_MIN/U_MAX og ee_ctrl_step()), EE_PLL_*');
  M.Para(
    'Headeren er testet med gcc -std=c99 -Wall -Wextra -pedantic uden advarsler. Se' +
    ' [[3.4|afsnit 3.4]] for filterkoefficienterne og [[14.1|afsnit 14.1]] for PID-koefficienterne.');
  M.Section('15.3', 'JSON-projektfiler og verifikationsoversigt', 'json projektfil eeproj bagudkompatibel gem indlæs verifikation ngspice fuzz begrænsninger');
  M.Sub('Projektfilen');
  M.Para(
    'Projektet gemmes som JSON med filendelsen .eeproj.json. Filen har felterne application,' +
    ' version, format, saved, modules og settings. Under modules har hvert modul sin egen' +
    ' sektion navngivet efter modulets ID (fx mod1_filter_opamp, mod12_controlpll og' +
    ' tools_eseries for Værktøjer). Under settings gemmes den globale E-serie (rSeries), den' +
    ' aktive fane (activeTab), worst-case-indstillingerne (worstCase) og designrapportens' +
    ' titel, forfatter og note (report). Komponentdatabasen gemmes ikke i projektfilen, men i' +
    ' ee_components.json ([[1.5|afsnit 1.5]]).');
  M.Para(
    'Når en fil indlæses, nulstilles hvert modul først til standardværdier, og derefter' +
    ' indlæses de nøgler, filen har. Det gør formatet bagudkompatibelt: en fil fra en' +
    ' tidligere version indlæses, og moduler eller felter, der ikke fandtes dengang, starter' +
    ' med standardværdier.');
  M.Note(
    'Filen er almindelig tekst og kan sammenlignes i git. Rediger den kun med forsigtighed;' +
    ' ugyldige værdier erstattes af standardværdier ved indlæsning.');
  M.Sub('Verifikation');
  M.Table(
    'Område | Kontrol | Resultat' +
    #10 +
    'Modul 1 | 3600 kombinationer af type, orden, respons og topologi; netlister i ngspice |' +
    ' Største afvigelse 0,00055 dB; ngspice inden for 0,005 dB' +
    #10 +
    'Modul 1 støj og sving | 32 filtre mod ngspice .noise og .ac (alle topologier) | RMS-støj' +
    ' 0,002 %; knudeforstærkning 0,004 %' +
    #10 +
    'Modul 2 | Lukkede formler mod 2D-feltløser; netliste i ngspice ved 1 GHz | 1,1–2,9 %' +
    ' (typisk); −6,504 dB i begge' +
    #10 +
    'Modul 3 | PDN, kompensator, plant og snubber i ngspice; peak current mode mod' +
    ' switching-simulering (4 topologier) | Identisk til 7 cifre; snubber 65,86 V i begge; PCM' +
    ' < 0,1 dB op til f_sw/10' +
    #10 +
    'Modul 4 | ESD-kilde mod IEC 61000-4-2; ESD-netværk og perlefilter i ngspice;' +
    ' ledningsbåren EMI mod Python og ngspice | Inden for standardens tolerance; pin-top 17,90' +
    ' mod 17,904 V; EMI 4–6 cifre' +
    #10 +
    'Modul 5 | Tabelopslag kontrolleret i hånden | Se forbeholdet i afsnit 7.3' +
    #10 +
    'Modul 6 | Tilpasningsnetværk i ngspice; FSPL og kaskade i hånden | Inden for 0,0001 dB' +
    #10 +
    'Modul 7–8 | S&H, bro og NTC i ngspice; NIST- og IEC 60751-tabeller | Alle viste cifre' +
    #10 +
    'Modul 9–10 | MOSFET, spole, Pierce, 555, Zener, I²C, RS-485, niveauskifter og debounce i' +
    ' ngspice | 0,0–2 %, niveauskifteren konservativ' +
    #10 +
    'Modul 9 SOA | Inrush mod lukkede formler; T_j-superposition mod uafhængig' +
    ' Python-beregning | Formler eksakt; T_j inden for 0,01 °C' +
    #10 +
    'Modul 11–12 | Pulslast, NTC-deler, UVLO, PID og PLL i ngspice | 0,004–0,1 %' +
    #10 +
    'Fælles worst-case | Alle værktøjer og moduler mod uafhængig Python-hjørneberegning;' +
    ' nominelle værdier mod modulernes analyser (26 kontroller); Modul 1 mod Monte Carlo; fuzz' +
    ' 43 500 + 9 280 tilfælde | Under 10⁻¹³ relativt; 0 afvigelser; 0 undtagelser' +
    #10 +
    'Komponentdatabase og rapport | Alle indbyggede komponenter sat ind i alle bundne felter' +
    ' og læst tilbage; designrapport for alle 13 faner; Send-knapperne Modul 2 → 4 og Modul 9' +
    ' → 3 | 0 afvigelser; 0 undtagelser' +
    #10 +
    'Værktøjer | Håndregning og lærebogsformler; feedback-deler mod uafhængig hjørneberegning' +
    ' (1800 par) | Alle viste cifre; 0 afvigelser');
  M.Para(
    'Motorerne er fuzz-testet med tilfældige og ugyldige værdier uden fejl (fx 4 × 20 000' +
    ' runder for Modul 11–12 og Værktøjer og 80 000 runder for Modul 9–10), og GUI''en er kørt' +
    ' med FPU-undtagelser slået til. Projektfiler, BOM og C-header er testet i hver etape. Den' +
    ' fulde tabel med testværdier står i README.md.');
  M.Sub('Kendte begrænsninger');
  M.Bullets(
    'Modul 1: Fliege-notch er ikke implementeret; brug Twin-T eller KHN/Tow-Thomas.' +
    ' Udgangssvinget kontrolleres kun inden for plotområdet, og op-amp-modellen er enkeltpolet' +
    ' (ingen 1/f-hjørne i A_OL, ingen forvrængning før klipning).' +
    #10 +
    'Modul 2: SPICE-linjemodellen fastfryser R, L, G og C ved referencefrekvensen.' +
    #10 +
    'Modul 3: peak current mode bruger Ridleys model, som kun gælder i CCM. I kavitetsmodellen' +
    ' sidder alle kondensatorer ved observationsporten.' +
    #10 +
    'Modul 4: udstrålingsmodellerne er førsteordens estimater; ESD-kilden skaleres lineært fra' +
    ' 4 kV. Ledningsbåren EMI dækker kun differential-mode.' +
    #10 +
    'Modul 5: normtabellerne skal kontrolleres mod de købte standarder.' +
    #10 +
    'Modul 6: kilde og last regnes som R med fast L eller C; Touchstone-filer kan ikke' +
    ' indlæses; komponent-Q er konstant.' +
    #10 +
    'Modul 7: S&H-modellen er lineær uden ladningsinjektion.' +
    #10 +
    'Modul 8: NTC-selvopvarmningen regnes stationært.' +
    #10 +
    'Modul 9: MOSFET-netlisten bruger konstante kapaciteter; magnetikken har kun skin-effekt.' +
    ' SOA-beregningen afleder Z_th af SOA-kurverne ved én V_DS og regner med konstant T_C' +
    ' under indkoblingen; R_DS(on) er konstant.' +
    #10 +
    'Modul 10: kabellængder for RS-485 og CAN er tommelfingerregler.' +
    #10 +
    'Modul 11: Peukert-effekt og ældning er ikke modelleret; R_int er konstant.' +
    #10 +
    'Modul 12: aktuatormætning og anti-windup simuleres kun for den digitale regulator;' +
    ' PLL-modellen er lineær uden cycle slips.' +
    #10 +
    'Fælles worst-case: hjørnemetoden antager, at tolerancen og TK''en er symmetriske bånd;' +
    ' ældning, lodning og fugt er ikke med. 555''ens egen tidsfejl er typiske, ikke garanterede' +
    ' databladsværdier. Filterets f_c (Modul 1) og SOA-T_j (Modul 9) findes med tilnærmede' +
    ' metoder (fortegnsmetode og lineær T_C).' +
    #10 +
    'Værktøjer: L-pad er kun tilpasset på indgangssiden; passive filtre er ubelastede;' +
    ' kabelfaldet er resistivt; batteriværktøjet er et hurtigestimat.');
  M.Para(
    'Se [[7.3|afsnit 7.3]] for sikkerhedsforbeholdet og [[1.2|afsnit 1.2]] for den anbefalede' +
    ' arbejdsgang med uafhængig kontrol i SPICE.');
end;


finalization
  FreeAndNil(GManual);

end.
