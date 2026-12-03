{ ============================================================================
  EE-Suite Pro  -  uCore_Export.pas
  Eksport- og projektmotor (UI-uafhængig).

  * TSpiceNetlist   : simuleringsklar SPICE-netliste (.cir) til LTspice/ngspice
  * BOM             : stykliste med konsolidering, CSV- og Markdown-eksport
  * TCHeaderWriter  : C99 header (.h) med #define-konstanter og float-arrays
  * JSON            : gem/indlæs projekttilstand via fpjson/jsonparser
  ============================================================================ }
unit uCore_Export;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Types, fpjson, jsonparser;

const
  EESuiteAppName = 'EE-Suite Pro';
  EESuiteVersion = '1.0.0';
  EESuiteStage = 'Etape 17 – komponentdatabase og designrapport';
  EESuiteProjectFormat = 1;

type
  { ---------------------------------------------------------------- BOM -- }
  TBOMItem = record
    RefDes: string;       { fx 'R3' – ved konsolidering kommasepareret liste }
    Kind: string;         { 'Modstand', 'Kondensator', 'Op-amp' ... }
    Value: string;        { læsbar værdi, fx '4.7 kΩ' }
    NumValue: Double;     { numerisk værdi (SI) – 0 for ikke-passive }
    Tolerance: string;    { fx '1%' eller 'E96' }
    Package: string;      { fx '0603' }
    Description: string;
    Group: string;        { fx 'Trin 1' }
    Qty: Integer;
  end;
  TBOMList = array of TBOMItem;

  { ------------------------------------------------------------ SPICE ---- }
  TSpiceNetlist = class
  private
    FLines: TStringList;
    FTitle: string;
    FModels: TStringList;
    FAnalyses: TStringList;
  public
    constructor Create(const ATitle: string);
    destructor Destroy; override;
    procedure Comment(const S: string);
    procedure Blank;
    procedure Line(const S: string);
    procedure Resistor(const Name, N1, N2: string; const Value: Double; const Note: string = '');
    procedure Capacitor(const Name, N1, N2: string; const Value: Double; const Note: string = '');
    procedure Inductor(const Name, N1, N2: string; const Value: Double; const Note: string = '');
    { Op-amp instans af underkredsløbet OpAmpName: (in+, in-, out) }
    procedure OpAmp(const Name, NInP, NInN, NOut, OpAmpName: string);
    { Enkelt-pol op-amp makromodel: Aol [V/V], GBW [Hz], Rout [ohm]. }
    procedure DefineOpAmpModel(const OpAmpName: string; const Aol, GBW, Rout: Double);
    { Kilde med både AC 1 og PULSE trin }
    procedure InputSource(const Name, NPos, NNeg: string; const StepTime, PulseWidth: Double);
    procedure ACAnalysis(PointsPerDecade: Integer; const FStart, FStop: Double);
    procedure TranAnalysisCommented(const TStep, TStop: Double);
    procedure Probe(const Signals: string);
    { Fri .model-linje og fri analyse-linje (bruges af Modul 2+) }
    procedure ModelLine(const S: string);
    procedure AnalysisLine(const S: string);
    { Tabsbehæftet transmissionslinje som ligevægtig π-stige af NSeg
      RLGC-sektioner (pr.-meter-værdier). Virker i både ngspice og LTspice,
      også med G <> 0 (som LTRA i ngspice ikke understøtter). }
    procedure DefineRLGCLine(const SubName: string; const R, L, G, C, Len: Double;
      NSeg: Integer);
    function Text: string;
    procedure SaveToFile(const FileName: string);
    property Title: string read FTitle write FTitle;
  end;

  { --------------------------------------------------------- C-header ---- }
  TCHeaderWriter = class
  private
    FBody: TStringList;
    FGuard: string;
    FDescription: string;
  public
    constructor Create(const AGuard, ADescription: string);
    destructor Destroy; override;
    procedure Section(const Title: string);
    procedure DefineFloat(const Name: string; const Value: Double; const Comment: string = '');
    procedure DefineInt(const Name: string; Value: Int64; const Comment: string = '');
    procedure DefineStr(const Name, Value: string; const Comment: string = '');
    procedure FloatArray(const Name: string; const Values: array of Double;
      const Comment: string = ''; PerLine: Integer = 5);
    procedure RawLine(const S: string);
    function Text: string;
    procedure SaveToFile(const FileName: string);
  end;

{ --- BOM-funktioner --- }
procedure BOMAdd(var L: TBOMList; const RefDes, Kind, Value: string; const NumValue: Double;
  const Tolerance, Package, Description, Group: string);
{ Sammenlægger identiske linjer (Kind+Value+Tolerance+Package). }
function BOMConsolidate(const L: TBOMList): TBOMList;
function BOMToCSV(const L: TBOMList; Consolidated: Boolean): string;
function BOMToMarkdown(const L: TBOMList; const Title: string; Consolidated: Boolean): string;
procedure SaveTextFile(const FileName, Content: string);

{ --- C-identifikator --- }
function CIdentifier(const S: string): string;
function CFloatLiteral(const V: Double): string;

{ --- JSON --- }
function JSONGetFloat(Obj: TJSONObject; const Name: string; const Default: Double): Double;
function JSONGetInt(Obj: TJSONObject; const Name: string; const Default: Integer): Integer;
function JSONGetStr(Obj: TJSONObject; const Name: string; const Default: string): string;
function JSONGetBool(Obj: TJSONObject; const Name: string; const Default: Boolean): Boolean;
function JSONGetObject(Obj: TJSONObject; const Name: string): TJSONObject;
function JSONGetArray(Obj: TJSONObject; const Name: string): TJSONArray;
{ Opretter et nyt projekt-rodobjekt med metadata og tomt "modules"-objekt. }
function NewProjectJSON: TJSONObject;
procedure SaveJSONFile(Obj: TJSONObject; const FileName: string);
{ Indlæser og validerer. Kaster Exception med dansk tekst ved fejl.
  Kalderen ejer det returnerede objekt. }
function LoadJSONFile(const FileName: string): TJSONObject;

implementation

uses
  uCore_UnitParser;

{ ======================================================== TSpiceNetlist == }

constructor TSpiceNetlist.Create(const ATitle: string);
begin
  inherited Create;
  FTitle := ATitle;
  FLines := TStringList.Create;
  FModels := TStringList.Create;
  FAnalyses := TStringList.Create;
end;

destructor TSpiceNetlist.Destroy;
begin
  FLines.Free;
  FModels.Free;
  FAnalyses.Free;
  inherited Destroy;
end;

procedure TSpiceNetlist.Comment(const S: string);
begin
  FLines.Add('* ' + S);
end;

procedure TSpiceNetlist.Blank;
begin
  FLines.Add('');
end;

procedure TSpiceNetlist.Line(const S: string);
begin
  FLines.Add(S);
end;

function NoteSuffix(const Note: string): string;
begin
  { Kommentarer placeres på egen linje (*) for maksimal kompatibilitet
    mellem LTspice og ngspice – derfor ingen inline-suffiks. }
  if Note = '' then ;
  Result := '';
end;

procedure TSpiceNetlist.Resistor(const Name, N1, N2: string; const Value: Double; const Note: string);
var
  N: string;
begin
  if Note <> '' then FLines.Add('* ' + Note);
  N := Name;
  if UpCase(N[1]) <> 'R' then N := 'R' + N;
  FLines.Add(Format('%s %s %s %s%s', [N, N1, N2, FormatSpice(Value), NoteSuffix(Note)]));
end;

procedure TSpiceNetlist.Capacitor(const Name, N1, N2: string; const Value: Double; const Note: string);
var
  N: string;
begin
  if Note <> '' then FLines.Add('* ' + Note);
  N := Name;
  if UpCase(N[1]) <> 'C' then N := 'C' + N;
  FLines.Add(Format('%s %s %s %s%s', [N, N1, N2, FormatSpice(Value), NoteSuffix(Note)]));
end;

procedure TSpiceNetlist.Inductor(const Name, N1, N2: string; const Value: Double; const Note: string);
var
  N: string;
begin
  if Note <> '' then FLines.Add('* ' + Note);
  N := Name;
  if UpCase(N[1]) <> 'L' then N := 'L' + N;
  FLines.Add(Format('%s %s %s %s%s', [N, N1, N2, FormatSpice(Value), NoteSuffix(Note)]));
end;

procedure TSpiceNetlist.OpAmp(const Name, NInP, NInN, NOut, OpAmpName: string);
var
  N: string;
begin
  N := Name;
  if UpCase(N[1]) <> 'X' then N := 'X' + N;
  FLines.Add(Format('%s %s %s %s %s', [N, NInP, NInN, NOut, OpAmpName]));
end;

procedure TSpiceNetlist.DefineOpAmpModel(const OpAmpName: string; const Aol, GBW, Rout: Double);
var
  CPole: Double;
begin
  { Dominant-pol model: G1 driver strøm (gm=1 S) ind i Rp=Aol || Cp.
    DC-forstærkning = Aol, pol fp = GBW/Aol => Cp = 1/(2*pi*GBW).
    Udgangsbuffer E1 med serie Rout. Netop LTspice- og ngspice-kompatibel. }
  if FModels.IndexOf('.subckt ' + OpAmpName + ' inp inn out') >= 0 then Exit;
  CPole := 1.0 / (2.0 * Pi * GBW);
  FModels.Add('* Enkelt-pol op-amp makromodel: Aol=' + FloatToStrDot(Aol, 6) +
    ' V/V, GBW=' + FormatSpice(GBW) + 'Hz, Rout=' + FloatToStrDot(Rout, 4) + ' ohm');
  FModels.Add('.subckt ' + OpAmpName + ' inp inn out');
  FModels.Add('Rin inp inn 1T');
  FModels.Add('G1 0 int inp inn 1');
  FModels.Add('Rp int 0 ' + FormatSpice(Aol));
  FModels.Add('Cp int 0 ' + FormatSpice(CPole, 8));
  FModels.Add('E1 obuf 0 int 0 1');
  FModels.Add('Ro obuf out ' + FormatSpice(Max(Rout, 1e-3)));
  FModels.Add('.ends ' + OpAmpName);
end;

procedure TSpiceNetlist.InputSource(const Name, NPos, NNeg: string; const StepTime, PulseWidth: Double);
var
  N: string;
begin
  N := Name;
  if UpCase(N[1]) <> 'V' then N := 'V' + N;
  FLines.Add(Format('%s %s %s DC 0 AC 1 PULSE(0 1 %s %s %s %s %s)',
    [N, NPos, NNeg, FormatSpice(StepTime), FormatSpice(PulseWidth * 1e-4),
     FormatSpice(PulseWidth * 1e-4), FormatSpice(PulseWidth), FormatSpice(2 * PulseWidth)]));
end;

procedure TSpiceNetlist.ACAnalysis(PointsPerDecade: Integer; const FStart, FStop: Double);
begin
  FAnalyses.Add(Format('.ac dec %d %s %s', [PointsPerDecade, FormatSpice(FStart), FormatSpice(FStop)]));
end;

procedure TSpiceNetlist.TranAnalysisCommented(const TStep, TStop: Double);
begin
  FAnalyses.Add('* For step-respons: udkommentér .ac og aktivér linjen nedenfor');
  FAnalyses.Add(Format('*.tran %s %s', [FormatSpice(TStep), FormatSpice(TStop)]));
end;

procedure TSpiceNetlist.Probe(const Signals: string);
begin
  FAnalyses.Add('.probe ' + Signals);
end;

procedure TSpiceNetlist.ModelLine(const S: string);
begin
  FModels.Add(S);
end;

procedure TSpiceNetlist.AnalysisLine(const S: string);
begin
  FAnalyses.Add(S);
end;

procedure TSpiceNetlist.DefineRLGCLine(const SubName: string; const R, L, G, C,
  Len: Double; NSeg: Integer);
var
  i: Integer;
  Rs, Ls, Gs, Cs, F: Double;
  NodeA, NodeB, Mid: string;

  procedure Shunt(const Node: string; Idx: Integer; Frac: Double);
  begin
    FModels.Add(Format('C%d %s 0 %s', [Idx, Node, FormatSpice(Cs * Frac, 8)]));
    if Gs > 0 then
      FModels.Add(Format('RG%d %s 0 %s', [Idx, Node, FormatSpice(1.0 / (Gs * Frac), 8)]));
  end;

begin
  if NSeg < 1 then NSeg := 1;
  Rs := R * Len / NSeg;
  Ls := L * Len / NSeg;
  Gs := G * Len / NSeg;
  Cs := C * Len / NSeg;
  FModels.Add(Format('* RLGC-stige: %d sektioner, R=%s ohm/m, L=%sH/m, G=%sS/m, C=%sF/m, længde=%sm',
    [NSeg, FormatSpice(R), FormatSpice(L), FormatSpice(G), FormatSpice(C), FormatSpice(Len)]));
  FModels.Add('.subckt ' + SubName + ' in out');
  Shunt('in', 0, 0.5);
  for i := 1 to NSeg do
  begin
    if i = 1 then NodeA := 'in' else NodeA := 'n' + IntToStr(i - 1);
    if i = NSeg then NodeB := 'out' else NodeB := 'n' + IntToStr(i);
    Mid := 'm' + IntToStr(i);
    if Rs > 0 then
    begin
      FModels.Add(Format('R%d %s %s %s', [i, NodeA, Mid, FormatSpice(Rs, 8)]));
      FModels.Add(Format('L%d %s %s %s', [i, Mid, NodeB, FormatSpice(Ls, 8)]));
    end
    else
      FModels.Add(Format('L%d %s %s %s', [i, NodeA, NodeB, FormatSpice(Ls, 8)]));
    if i = NSeg then F := 0.5 else F := 1.0;
    Shunt(NodeB, i, F);
  end;
  FModels.Add('.ends ' + SubName);
end;

function TSpiceNetlist.Text: string;
var
  SL: TStringList;
begin
  SL := TStringList.Create;
  try
    SL.Add('* ' + FTitle);
    SL.Add('* Genereret af ' + EESuiteAppName + ' ' + EESuiteVersion + ' - ' +
      FormatDateTime('yyyy-mm-dd hh:nn', Now));
    SL.Add('* Kompatibel med LTspice og ngspice');
    SL.Add('');
    SL.AddStrings(FLines);
    SL.Add('');
    if FModels.Count > 0 then
    begin
      SL.AddStrings(FModels);
      SL.Add('');
    end;
    SL.AddStrings(FAnalyses);
    SL.Add('.end');
    Result := SL.Text;
  finally
    SL.Free;
  end;
end;

procedure TSpiceNetlist.SaveToFile(const FileName: string);
begin
  SaveTextFile(FileName, Text);
end;

{ ====================================================== TCHeaderWriter == }

function CIdentifier(const S: string): string;
var
  i: Integer;
  C: Char;
begin
  Result := '';
  for i := 1 to Length(S) do
  begin
    C := UpCase(S[i]);
    if C in ['A'..'Z', '0'..'9'] then
      Result := Result + C
    else if (Result <> '') and (Result[Length(Result)] <> '_') then
      Result := Result + '_';
  end;
  while (Result <> '') and (Result[Length(Result)] = '_') do
    SetLength(Result, Length(Result) - 1);
  if (Result = '') or (Result[1] in ['0'..'9']) then
    Result := 'EE_' + Result;
end;

function CFloatLiteral(const V: Double): string;
begin
  if IsNan(V) or IsInfinite(V) then
    Exit('0.0f /* ikke-endelig værdi */');
  Result := FloatToStrF(V, ffExponent, 9, 2, DotFormat);
  Result := Result + 'f';
end;

constructor TCHeaderWriter.Create(const AGuard, ADescription: string);
begin
  inherited Create;
  FGuard := CIdentifier(AGuard);
  FDescription := ADescription;
  FBody := TStringList.Create;
end;

destructor TCHeaderWriter.Destroy;
begin
  FBody.Free;
  inherited Destroy;
end;

procedure TCHeaderWriter.Section(const Title: string);
begin
  FBody.Add('');
  FBody.Add('/* ' + StringOfChar('-', 70) + ' */');
  FBody.Add('/* ' + Title + ' */');
  FBody.Add('/* ' + StringOfChar('-', 70) + ' */');
end;

function CommentSuffix(const C: string): string;
begin
  if C <> '' then Result := '  /* ' + StringReplace(C, '*/', '* /', [rfReplaceAll]) + ' */'
  else Result := '';
end;

procedure TCHeaderWriter.DefineFloat(const Name: string; const Value: Double; const Comment: string);
begin
  FBody.Add(Format('#define %-40s (%s)%s', [CIdentifier(Name), CFloatLiteral(Value), CommentSuffix(Comment)]));
end;

procedure TCHeaderWriter.DefineInt(const Name: string; Value: Int64; const Comment: string);
begin
  FBody.Add(Format('#define %-40s (%d)%s', [CIdentifier(Name), Value, CommentSuffix(Comment)]));
end;

procedure TCHeaderWriter.DefineStr(const Name, Value: string; const Comment: string);
var
  V: string;
begin
  V := StringReplace(Value, '\', '\\', [rfReplaceAll]);
  V := StringReplace(V, '"', '\"', [rfReplaceAll]);
  FBody.Add(Format('#define %-40s "%s"%s', [CIdentifier(Name), V, CommentSuffix(Comment)]));
end;

procedure TCHeaderWriter.FloatArray(const Name: string; const Values: array of Double;
  const Comment: string; PerLine: Integer);
var
  i: Integer;
  L: string;
begin
  if Comment <> '' then FBody.Add('/* ' + Comment + ' */');
  FBody.Add(Format('static const float %s[%d] = {', [CIdentifier(Name), Length(Values)]));
  L := '    ';
  for i := 0 to High(Values) do
  begin
    L := L + CFloatLiteral(Values[i]);
    if i < High(Values) then L := L + ', ';
    if ((i + 1) mod PerLine = 0) or (i = High(Values)) then
    begin
      FBody.Add(TrimRight(L));
      L := '    ';
    end;
  end;
  FBody.Add('};');
end;

procedure TCHeaderWriter.RawLine(const S: string);
begin
  FBody.Add(S);
end;

function TCHeaderWriter.Text: string;
var
  SL: TStringList;
begin
  SL := TStringList.Create;
  try
    SL.Add('/*');
    SL.Add(' * ' + FDescription);
    SL.Add(' * Genereret af ' + EESuiteAppName + ' ' + EESuiteVersion + ' – ' +
      FormatDateTime('yyyy-mm-dd hh:nn', Now));
    SL.Add(' * C99-kompatibel. Alle fysiske størrelser i SI-enheder.');
    SL.Add(' */');
    SL.Add('#ifndef ' + FGuard);
    SL.Add('#define ' + FGuard);
    SL.Add('');
    SL.Add('#ifdef __cplusplus');
    SL.Add('extern "C" {');
    SL.Add('#endif');
    SL.AddStrings(FBody);
    SL.Add('');
    SL.Add('#ifdef __cplusplus');
    SL.Add('}');
    SL.Add('#endif');
    SL.Add('');
    SL.Add('#endif /* ' + FGuard + ' */');
    Result := SL.Text;
  finally
    SL.Free;
  end;
end;

procedure TCHeaderWriter.SaveToFile(const FileName: string);
begin
  SaveTextFile(FileName, Text);
end;

{ ================================================================ BOM == }

procedure BOMAdd(var L: TBOMList; const RefDes, Kind, Value: string; const NumValue: Double;
  const Tolerance, Package, Description, Group: string);
var
  N: Integer;
begin
  N := Length(L);
  SetLength(L, N + 1);
  L[N].RefDes := RefDes;
  L[N].Kind := Kind;
  L[N].Value := Value;
  L[N].NumValue := NumValue;
  L[N].Tolerance := Tolerance;
  L[N].Package := Package;
  L[N].Description := Description;
  L[N].Group := Group;
  L[N].Qty := 1;
end;

function BOMConsolidate(const L: TBOMList): TBOMList;
var
  i, j, Found: Integer;
begin
  Result := nil;
  for i := 0 to High(L) do
  begin
    Found := -1;
    for j := 0 to High(Result) do
      if (Result[j].Kind = L[i].Kind) and (Result[j].Value = L[i].Value) and
         (Result[j].Tolerance = L[i].Tolerance) and (Result[j].Package = L[i].Package) then
      begin
        Found := j;
        Break;
      end;
    if Found < 0 then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := L[i];
      Result[High(Result)].Group := '';
    end
    else
    begin
      { Sammenlagte linjer: behold kun den fælles beskrivelse (før ' (') }
      if (Result[Found].Description <> L[i].Description) and
         (Pos(' (', Result[Found].Description) > 0) then
        Result[Found].Description := Copy(Result[Found].Description, 1,
          Pos(' (', Result[Found].Description) - 1);
      Result[Found].RefDes := Result[Found].RefDes + ', ' + L[i].RefDes;
      Inc(Result[Found].Qty, L[i].Qty);
    end;
  end;
end;

function CSVQuote(const S: string): string;
begin
  Result := '"' + StringReplace(S, '"', '""', [rfReplaceAll]) + '"';
end;

function BOMToCSV(const L: TBOMList; Consolidated: Boolean): string;
var
  SL: TStringList;
  B: TBOMList;
  i: Integer;
begin
  if Consolidated then B := BOMConsolidate(L) else B := L;
  SL := TStringList.Create;
  try
    SL.Add('Pos;Antal;Reference;Type;Værdi;Værdi_SI;Tolerance;Pakke;Beskrivelse;Gruppe');
    for i := 0 to High(B) do
      SL.Add(Format('%d;%d;%s;%s;%s;%s;%s;%s;%s;%s',
        [i + 1, B[i].Qty, CSVQuote(B[i].RefDes), CSVQuote(B[i].Kind), CSVQuote(B[i].Value),
         FloatToStrDot(B[i].NumValue, 6), CSVQuote(B[i].Tolerance), CSVQuote(B[i].Package),
         CSVQuote(B[i].Description), CSVQuote(B[i].Group)]));
    Result := SL.Text;
  finally
    SL.Free;
  end;
end;

function MDEscape(const S: string): string;
begin
  Result := StringReplace(S, '|', '\|', [rfReplaceAll]);
end;

function BOMToMarkdown(const L: TBOMList; const Title: string; Consolidated: Boolean): string;
var
  SL: TStringList;
  B: TBOMList;
  i, Total: Integer;
begin
  if Consolidated then B := BOMConsolidate(L) else B := L;
  SL := TStringList.Create;
  try
    SL.Add('# ' + Title);
    SL.Add('');
    SL.Add('_Genereret af ' + EESuiteAppName + ' ' + EESuiteVersion + ', ' +
      FormatDateTime('yyyy-mm-dd hh:nn', Now) + '_');
    SL.Add('');
    SL.Add('| Pos | Antal | Reference | Type | Værdi | Tolerance | Pakke | Beskrivelse | Gruppe |');
    SL.Add('|---:|---:|---|---|---|---|---|---|---|');
    Total := 0;
    for i := 0 to High(B) do
    begin
      SL.Add(Format('| %d | %d | %s | %s | %s | %s | %s | %s | %s |',
        [i + 1, B[i].Qty, MDEscape(B[i].RefDes), MDEscape(B[i].Kind), MDEscape(B[i].Value),
         MDEscape(B[i].Tolerance), MDEscape(B[i].Package), MDEscape(B[i].Description),
         MDEscape(B[i].Group)]));
      Inc(Total, B[i].Qty);
    end;
    SL.Add('');
    SL.Add(Format('**Komponenter i alt:** %d (%d linjer)', [Total, Length(B)]));
    Result := SL.Text;
  finally
    SL.Free;
  end;
end;

procedure SaveTextFile(const FileName, Content: string);
var
  FS: TFileStream;
begin
  FS := TFileStream.Create(FileName, fmCreate);
  try
    if Length(Content) > 0 then
      FS.WriteBuffer(Content[1], Length(Content));
  finally
    FS.Free;
  end;
end;

{ =============================================================== JSON == }

function JSONGetFloat(Obj: TJSONObject; const Name: string; const Default: Double): Double;
var
  D: TJSONData;
begin
  Result := Default;
  if Obj = nil then Exit;
  D := Obj.Find(Name);
  if (D <> nil) and (D.JSONType = jtNumber) then
    Result := D.AsFloat;
end;

function JSONGetInt(Obj: TJSONObject; const Name: string; const Default: Integer): Integer;
var
  D: TJSONData;
begin
  Result := Default;
  if Obj = nil then Exit;
  D := Obj.Find(Name);
  if (D <> nil) and (D.JSONType = jtNumber) then
    Result := Round(D.AsFloat);
end;

function JSONGetStr(Obj: TJSONObject; const Name: string; const Default: string): string;
var
  D: TJSONData;
begin
  Result := Default;
  if Obj = nil then Exit;
  D := Obj.Find(Name);
  if (D <> nil) and (D.JSONType = jtString) then
    Result := D.AsString;
end;

function JSONGetBool(Obj: TJSONObject; const Name: string; const Default: Boolean): Boolean;
var
  D: TJSONData;
begin
  Result := Default;
  if Obj = nil then Exit;
  D := Obj.Find(Name);
  if (D <> nil) and (D.JSONType = jtBoolean) then
    Result := D.AsBoolean;
end;

function JSONGetObject(Obj: TJSONObject; const Name: string): TJSONObject;
var
  D: TJSONData;
begin
  Result := nil;
  if Obj = nil then Exit;
  D := Obj.Find(Name);
  if (D <> nil) and (D.JSONType = jtObject) then
    Result := TJSONObject(D);
end;

function JSONGetArray(Obj: TJSONObject; const Name: string): TJSONArray;
var
  D: TJSONData;
begin
  Result := nil;
  if Obj = nil then Exit;
  D := Obj.Find(Name);
  if (D <> nil) and (D.JSONType = jtArray) then
    Result := TJSONArray(D);
end;

function NewProjectJSON: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('application', EESuiteAppName);
  Result.Add('version', EESuiteVersion);
  Result.Add('format', EESuiteProjectFormat);
  Result.Add('saved', FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now));
  Result.Add('modules', TJSONObject.Create);
end;

procedure SaveJSONFile(Obj: TJSONObject; const FileName: string);
begin
  SaveTextFile(FileName, Obj.FormatJSON([], 2));
end;

function LoadJSONFile(const FileName: string): TJSONObject;
var
  SL: TStringList;
  D: TJSONData;
begin
  if not FileExists(FileName) then
    raise Exception.CreateFmt('Filen findes ikke: %s', [FileName]);
  SL := TStringList.Create;
  try
    SL.LoadFromFile(FileName);
    try
      D := GetJSON(SL.Text);
    except
      on E: Exception do
        raise Exception.Create('Ugyldig JSON: ' + E.Message);
    end;
  finally
    SL.Free;
  end;
  if (D = nil) or (D.JSONType <> jtObject) then
  begin
    D.Free;
    raise Exception.Create('Projektfilen skal indeholde et JSON-objekt på øverste niveau');
  end;
  Result := TJSONObject(D);
  if JSONGetStr(Result, 'application', '') <> EESuiteAppName then
  begin
    Result.Free;
    raise Exception.Create('Filen er ikke et ' + EESuiteAppName + '-projekt');
  end;
end;

end.
