{ ============================================================================
  EE-Suite Pro  -  uUI_Tools.pas
  Værktøjsfane: interaktiv enhedsparser og E-serie syntese (kerne-demo).

  * Fortolker ingeniørnotation (4k7, 2u2, 100n, 10M, 15p ...)
  * Nærmeste / næste op / næste ned i valgt E-serie
  * Bedste 2-komponent serie/parallel kombination, valgfrit med låst
    komponent, og eksakt procentvis afvigelse
  * Tabel med afvigelse for alle E-serier
  ============================================================================ }
unit uUI_Tools;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Controls, StdCtrls, ExtCtrls, Forms, Graphics, Grids, fpjson,
  uCore_UnitParser, uCore_ESeries, uCore_Export, uUI_ModuleBase;

type
  TToolsFrame = class(TEEModuleFrame)
  private
    edValue, edLocked: TEngEdit;
    cbKind, cbSeries, cbMode: TComboBox;
    lblParsed: TLabel;
    gridOut, gridAll: TStringGrid;
    procedure Changed(Sender: TObject);
    procedure Recalc;
  public
    constructor Create(AOwner: TComponent); override;
    function ModuleID: string; override;
    function ModuleTitle: string; override;
    procedure SaveState(Obj: TJSONObject); override;
    procedure LoadState(Obj: TJSONObject); override;
    procedure ResetToDefaults; override;
  end;

implementation

const
  KindUnits: array[TComponentKind] of string = (#$CE#$A9, 'F', 'H');

constructor TToolsFrame.Create(AOwner: TComponent);
var
  PL: TScrollBox;
  PC: TPanel;
  G: TGroupBox;
  PR: TPanel;
  Spl: TSplitter;
  Items: TStringArray;
begin
  inherited Create(AOwner);
  PC := MakeScrollColumn(Self, Self, Px(380), PL);
  G := MakeGroup(PC, 'Enhedsparser & E-serie syntese');
  edValue := MakeEngEdit(G, 'Målværdi', '', 12345, @Changed);
  edValue.Text := '12k345';
  lblParsed := MakeInfoLabel(G, '');
  lblParsed.Font.Color := clWindowText;
  cbKind := MakeCombo(G, 'Komponenttype', ['Modstand', 'Kondensator', 'Spole'], 0, @Changed);
  Items := ESeriesItems(False);
  cbSeries := MakeCombo(G, 'E-serie', Items, Ord(esE24), @Changed);
  cbMode := MakeCombo(G, 'Kombination', ['Kun serie', 'Kun parallel', 'Serie eller parallel'], 2, @Changed);
  edLocked := MakeEngEdit(G, 'Låst komponent (0 = fri)', '', 0, @Changed);
  MakeInfoLabel(G, 'Eksempler: 4k7, 2u2, 100n, 10M, 50m, 15p, 4R7, 1.5e-3, 3,3 kΩ, 10meg. ' +
    'Ugyldig indtastning markeres rødt uden at programmet stopper.');

  Spl := TSplitter.Create(Self);
  Spl.Parent := Self;
  Spl.Align := alLeft;
  Spl.Left := PL.Width + 1;
  PR := TPanel.Create(Self);
  PR.Parent := Self;
  PR.Align := alClient;
  PR.BevelOuter := bvNone;
  gridAll := TStringGrid.Create(Self);
  gridAll.Parent := PR;
  gridAll.Align := alBottom;
  gridAll.Height := Px(190);
  gridAll.FixedCols := 0;
  gridAll.ColCount := 6;
  gridAll.RowCount := 7;
  gridAll.DefaultRowHeight := Px(22);
  gridAll.Cells[0, 0] := 'Serie';
  gridAll.Cells[1, 0] := 'Nærmeste';
  gridAll.Cells[2, 0] := 'Afvigelse';
  gridAll.Cells[3, 0] := 'Bedste kombination';
  gridAll.Cells[4, 0] := 'Afvigelse';
  gridAll.Cells[5, 0] := 'Tolerance';
  gridAll.ColWidths[0] := Px(60);
  gridAll.ColWidths[1] := Px(100);
  gridAll.ColWidths[2] := Px(90);
  gridAll.ColWidths[3] := Px(320);
  gridAll.ColWidths[4] := Px(90);
  gridAll.ColWidths[5] := Px(80);
  gridOut := TStringGrid.Create(Self);
  gridOut.Parent := PR;
  gridOut.Align := alClient;
  gridOut.FixedCols := 0;
  gridOut.ColCount := 2;
  gridOut.RowCount := 1;
  gridOut.DefaultRowHeight := Px(22);
  gridOut.Cells[0, 0] := 'Størrelse';
  gridOut.Cells[1, 0] := 'Værdi';
  gridOut.ColWidths[0] := Px(260);
  gridOut.ColWidths[1] := Px(420);
  Recalc;
end;

function TToolsFrame.ModuleID: string;
begin
  Result := 'tools_eseries';
end;

function TToolsFrame.ModuleTitle: string;
begin
  Result := 'Værktøjer: Enheder & E-serier';
end;

procedure TToolsFrame.Changed(Sender: TObject);
begin
  Recalc;
end;

procedure TToolsFrame.Recalc;
var
  V, Locked, Nr: Double;
  E, U: string;
  S: TESeries;
  K: TComponentKind;
  M: TCombiMode;
  R: TCombiResult;
  Row: Integer;

  procedure AddOut(const A, B: string);
  begin
    gridOut.RowCount := Row + 1;
    gridOut.Cells[0, Row] := A;
    gridOut.Cells[1, Row] := B;
    Inc(Row);
  end;

begin
  if (gridOut = nil) or (gridAll = nil) then Exit;
  Row := 1;
  gridOut.RowCount := 1;
  K := TComponentKind(Max(0, cbKind.ItemIndex));
  U := KindUnits[K];
  if not ParseEngEx(edValue.Text, V, E) then
  begin
    lblParsed.Caption := 'Fejl: ' + E;
    lblParsed.Font.Color := clRed;
    Exit;
  end;
  lblParsed.Font.Color := clWindowText;
  lblParsed.Caption := Format('Fortolket: %s  =  %s', [FloatToStrDot(V, 10), FormatEng(V, U, 6)]);
  if V <= 0 then
  begin
    AddOut('Bemærk', 'E-serie beregning kræver positiv værdi');
    Exit;
  end;
  S := TESeries(Max(0, cbSeries.ItemIndex));
  M := TCombiMode(Max(0, cbMode.ItemIndex));
  Locked := 0;
  if edLocked.Valid then Locked := Max(0, edLocked.Value);
  Nr := ENearest(V, S);
  AddOut('Værdi (SI)', FloatToStrDot(V, 10));
  AddOut('RKM-kode', FormatRKM(V, 4));
  AddOut('SPICE-notation', FormatSpice(V));
  AddOut('Nærmeste ' + ESeriesNames[S], FormatEng(Nr, U, 4) + Format('   (%s %%)',
    [FloatToStrDot(DeviationPct(Nr, V), 4)]));
  AddOut('Næste op', FormatEng(ENextUp(V, S), U, 4) + Format('   (%s %%)',
    [FloatToStrDot(DeviationPct(ENextUp(V, S), V), 4)]));
  AddOut('Næste ned', FormatEng(ENextDown(V, S), U, 4) + Format('   (%s %%)',
    [FloatToStrDot(DeviationPct(ENextDown(V, S), V), 4)]));
  R := EBestCombination(V, S, K, M, Locked);
  AddOut('Bedste kombination', R.Description);
  if R.Valid then
  begin
    AddOut('Opnået værdi', FormatEng(R.Achieved, U, 7));
    AddOut('Afvigelse', FloatToStrDot(R.ErrorPct, 5) + ' %');
  end;
  if Locked > 0 then
    AddOut('Låst komponent', FormatEng(Locked, U, 5));

  for S := esE6 to esE192 do
  begin
    Row := Ord(S) + 1;
    Nr := ENearest(V, S);
    R := EBestCombination(V, S, K, cmBoth, Locked);
    gridAll.Cells[0, Row] := ESeriesNames[S];
    gridAll.Cells[1, Row] := FormatEng(Nr, U, 4);
    gridAll.Cells[2, Row] := FloatToStrDot(DeviationPct(Nr, V), 3) + ' %';
    if R.Valid then
    begin
      if R.Topology = ctSingle then
        gridAll.Cells[3, Row] := FormatEng(R.V1, U, 4)
      else if R.Topology = ctSeries then
        gridAll.Cells[3, Row] := FormatEng(R.V1, U, 4) + ' + (serie) ' + FormatEng(R.V2, U, 4)
      else
        gridAll.Cells[3, Row] := FormatEng(R.V1, U, 4) + ' || ' + FormatEng(R.V2, U, 4);
      gridAll.Cells[4, Row] := FloatToStrDot(R.ErrorPct, 3) + ' %';
    end;
    gridAll.Cells[5, Row] := '±' + FloatToStrDot(ESeriesTolerancePct[S], 2) + ' %';
  end;
end;

procedure TToolsFrame.SaveState(Obj: TJSONObject);
begin
  inherited SaveState(Obj);
  Obj.Add('value', edValue.Text);
  Obj.Add('kind', cbKind.ItemIndex);
  Obj.Add('series', cbSeries.ItemIndex);
  Obj.Add('mode', cbMode.ItemIndex);
  Obj.Add('locked', edLocked.Text);
end;

procedure TToolsFrame.LoadState(Obj: TJSONObject);
begin
  if Obj = nil then Exit;
  edValue.Text := JSONGetStr(Obj, 'value', edValue.Text);
  cbKind.ItemIndex := EnsureRange(JSONGetInt(Obj, 'kind', 0), 0, 2);
  cbSeries.ItemIndex := EnsureRange(JSONGetInt(Obj, 'series', Ord(esE24)), 0, Ord(esE192));
  cbMode.ItemIndex := EnsureRange(JSONGetInt(Obj, 'mode', 2), 0, 2);
  edLocked.Text := JSONGetStr(Obj, 'locked', '0');
  Recalc;
end;

procedure TToolsFrame.ResetToDefaults;
begin
  edValue.Text := '12k345';
  cbKind.ItemIndex := 0;
  cbSeries.ItemIndex := Ord(esE24);
  cbMode.ItemIndex := 2;
  edLocked.Text := '0';
  Recalc;
end;

end.
