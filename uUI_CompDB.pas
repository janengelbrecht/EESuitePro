{ ============================================================================
  EE-Suite Pro  -  uUI_CompDB.pas
  Komponentdatabase, brugerflade (Etape 17).

  * TCompDBForm: liste over komponenter i én kategori med søgning, detaljer,
    Ny / Kopiér / Redigér / Slet og import/eksport (JSON). I valgtilstand
    (PickComponent) returneres den valgte komponent.
  * TCompEditForm: redigering af én komponent (tomt felt = ukendt).
  * TCompBinder: knytter databasens felter til et moduls indtastningsfelter.
    MakeCompButtons laver knapperne "Vælg fra database..." og "Gem i
    database..." i en gruppe. Ukendte værdier (NaN) overskriver ikke feltet.
  Alt oprettes i kode (ingen .lfm).
  ============================================================================ }
unit uUI_CompDB;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Forms, Controls, StdCtrls, ExtCtrls, Grids, Spin, Dialogs,
  Graphics, LCLType,
  uCore_UnitParser, uCore_CompDB, uUI_ModuleBase;

type
  TCompBinder = class(TComponent)
  private
    FCat: TCompCategory;
    FKeys: array of string;
    FCtrls: array of TControl;
    FFrame: TEEModuleFrame;
    FOnApplied: TNotifyEvent;
    FLastPart: string;
    procedure Say(const Msg: string);
  public
    constructor CreateFor(AFrame: TEEModuleFrame; ACat: TCompCategory; AOnApplied: TNotifyEvent);
    procedure Bind(const Key: string; C: TControl);
    { sætter de kendte værdier ind; returnerer antal satte felter }
    function Apply(const P: TCompPart; out Unknown: Integer): Integer;
    { læser de bundne felter til en ny komponent (navn tomt) }
    function ReadPart: TCompPart;
    { sætter P ind, kalder OnApplied og skriver en statusbesked }
    procedure ApplyPart(const P: TCompPart);
    procedure PickClick(Sender: TObject);
    procedure SaveClick(Sender: TObject);
    property Category: TCompCategory read FCat;
    property LastPart: string read FLastPart;
  end;

{ Opretter en knaprække "Vælg fra database..." / "Gem i database..." nederst i
  AParent og returnerer binderen, som felterne skal knyttes til med Bind. }
function MakeCompButtons(AFrame: TEEModuleFrame; AParent: TWinControl; ACat: TCompCategory;
  AOnApplied: TNotifyEvent): TCompBinder;

{ Modal vælger; True og P hvis brugeren valgte en komponent }
function PickComponent(ACat: TCompCategory; out P: TCompPart): Boolean;
{ Modal administration af databasen (alle kategorier) }
procedure ShowCompDBManager(ACat: TCompCategory);
{ Redigér en komponent; True ved OK }
function EditComponent(var P: TCompPart; const ATitle: string): Boolean;

implementation

uses
  LCLIntf;

type
  TCompDBForm = class(TForm)
  private
    FPick: Boolean;
    FCat: TCompCategory;
    FIdx: TIntArray;
    cbCat: TComboBox;
    edFind: TEdit;
    Grid: TStringGrid;
    mmDetail: TMemo;
    lbInfo: TLabel;
    btnOK, btnNew, btnCopy, btnEdit, btnDel, btnImp, btnExp: TButton;
    procedure Fill;
    function SelIndex: Integer;
    procedure ShowDetail;
    procedure SaveDB;
    procedure CatChange(Sender: TObject);
    procedure FindChange(Sender: TObject);
    procedure GridSelect(Sender: TObject; aCol, aRow: Integer);
    procedure GridDblClick(Sender: TObject);
    procedure NewClick(Sender: TObject);
    procedure CopyClick(Sender: TObject);
    procedure EditClick(Sender: TObject);
    procedure DelClick(Sender: TObject);
    procedure ImpClick(Sender: TObject);
    procedure ExpClick(Sender: TObject);
    procedure SelectByName(const AName: string);
  public
    constructor CreateDB(AOwner: TComponent; ACat: TCompCategory; APick: Boolean);
  end;

  TCompEditForm = class(TForm)
  private
    FPart: TCompPart;
    FFields: TCompFieldArray;
    edName, edMaker, edNote: TEdit;
    FEdits: array of TWinControl;
    procedure OKClick(Sender: TObject);
    procedure EditChange(Sender: TObject);
  public
    constructor CreateEdit(AOwner: TComponent; const P: TCompPart; const ATitle: string);
    property Part: TCompPart read FPart;
  end;

function SplitChoices(const S: string): TStringList;
begin
  Result := TStringList.Create;
  Result.Delimiter := '|';
  Result.StrictDelimiter := True;
  Result.DelimitedText := S;
end;

function FieldHeading(const Fd: TCompField): string;
begin
  Result := Fd.Caption;
  if Fd.UnitStr = 'V/s' then Result := Result + ' [V/µs]'
  else if (Fd.UnitStr <> '') and (Fd.Kind = cfNumber) then Result := Result + ' [' + Fd.UnitStr + ']';
end;

{ ====================================================== redigeringsform }

constructor TCompEditForm.CreateEdit(AOwner: TComponent; const P: TCompPart; const ATitle: string);
var
  Box: TScrollBox;
  Inner, Row, BP: TPanel;
  L: TLabel;
  i, k: Integer;
  E: TEdit;
  C: TComboBox;
  SL: TStringList;
  B: TButton;
  TopN: Integer;

  function NewRow(const ACaption: string): TPanel;
  begin
    Result := TPanel.Create(Self);
    Result.BevelOuter := bvNone;
    Result.Height := Px(28);
    Result.Align := alTop;
    Inc(TopN, 100); Result.Top := TopN;
    Result.Parent := Inner;
    L := TLabel.Create(Self);
    L.Parent := Result;
    L.Align := alLeft;
    L.AutoSize := False;
    L.Width := Px(230);
    L.Layout := tlCenter;
    L.Caption := ACaption;
    L.BorderSpacing.Left := Px(6);
  end;

  function NewEdit(ARow: TPanel; const AText: string): TEdit;
  begin
    Result := TEdit.Create(Self);
    Result.Parent := ARow;
    Result.Align := alClient;
    Result.BorderSpacing.Top := Px(2);
    Result.BorderSpacing.Bottom := Px(2);
    Result.BorderSpacing.Right := Px(6);
    Result.Text := AText;
  end;

begin
  inherited CreateNew(AOwner, 1);
  TopN := 0;
  FPart := PartCopy(P);
  FFields := CompFields(P.Cat);
  Caption := ATitle;
  Position := poOwnerFormCenter;
  Width := Px(560);
  Height := Min(Px(720), Screen.WorkAreaHeight - Px(60));
  BorderIcons := [biSystemMenu];

  BP := TPanel.Create(Self);
  BP.Parent := Self;
  BP.Align := alBottom;
  BP.Height := Px(42);
  BP.BevelOuter := bvNone;
  B := TButton.Create(Self);
  B.Parent := BP;
  B.Caption := 'Annuller';
  B.ModalResult := mrCancel;
  B.Cancel := True;
  B.Align := alRight;
  B.Width := Px(100);
  B.BorderSpacing.Around := Px(6);
  B := TButton.Create(Self);
  B.Parent := BP;
  B.Caption := 'OK';
  B.Default := True;
  B.OnClick := @OKClick;
  B.Align := alRight;
  B.Width := Px(100);
  B.BorderSpacing.Around := Px(6);

  Box := TScrollBox.Create(Self);
  Box.Parent := Self;
  Box.Align := alClient;
  Box.HorzScrollBar.Visible := False;
  Inner := TPanel.Create(Self);
  Inner.Parent := Box;
  Inner.BevelOuter := bvNone;
  Inner.Align := alTop;
  Inner.AutoSize := True;

  Row := NewRow('Navn / typebetegnelse');
  edName := NewEdit(Row, P.Name);
  Row := NewRow('Producent');
  edMaker := NewEdit(Row, P.Maker);
  Row := NewRow('Note (kilde, betingelser)');
  edNote := NewEdit(Row, P.Note);

  SetLength(FEdits, Length(FFields));
  for i := 0 to High(FFields) do
  begin
    Row := NewRow(FieldHeading(FFields[i]));
    case FFields[i].Kind of
      cfBool, cfChoice:
        begin
          C := TComboBox.Create(Self);
          C.Parent := Row;
          C.Align := alClient;
          C.Style := csDropDownList;
          C.BorderSpacing.Top := Px(2);
          C.BorderSpacing.Right := Px(6);
          C.Items.Add('– (ukendt)');
          if FFields[i].Kind = cfBool then
          begin
            C.Items.Add('Nej');
            C.Items.Add('Ja');
          end
          else
          begin
            SL := SplitChoices(FFields[i].Choices);
            try
              for k := 0 to SL.Count - 1 do C.Items.Add(SL[k]);
            finally
              SL.Free;
            end;
          end;
          if IsNan(P.V[i]) then C.ItemIndex := 0
          else C.ItemIndex := EnsureRange(Round(P.V[i]) + 1, 0, C.Items.Count - 1);
          FEdits[i] := C;
        end;
    else
      begin
        if IsNan(P.V[i]) then E := NewEdit(Row, '')
        else if FFields[i].UnitStr = 'V/s' then E := NewEdit(Row, FloatToStrDot(P.V[i] * 1e-6, 6))
        else if FFields[i].Kind = cfInteger then E := NewEdit(Row, IntToStr(Round(P.V[i])))
        else if IsPlainUnit(FFields[i].UnitStr) then E := NewEdit(Row, FloatToStrDot(P.V[i], 6))
        else E := NewEdit(Row, StringReplace(StringReplace(FormatEng(P.V[i], '', 6), ' ', '',
          [rfReplaceAll]), #$C2#$B5, 'u', [rfReplaceAll]));
        E.OnChange := @EditChange;
        E.Hint := 'Ingeniørnotation (4k7, 2u2, 100n). Tomt felt = ukendt.';
        E.ShowHint := True;
        FEdits[i] := E;
      end;
    end;
  end;
  L := TLabel.Create(Self);
  L.Parent := Inner;
  L.Align := alTop;
  Inc(TopN, 100); L.Top := TopN;
  L.WordWrap := True;
  L.AutoSize := True;
  L.BorderSpacing.Around := Px(6);
  ActiveControl := edName;
  L.Caption := 'Tomme felter er ukendte og ændrer ikke modulets værdi, når komponenten ' +
    'sættes ind. Slew rate skrives i V/µs; øvrige værdier i den viste enhed.';
end;

procedure TCompEditForm.EditChange(Sender: TObject);
var
  V: Double;
  E: TEdit;
begin
  E := TEdit(Sender);
  if (Trim(E.Text) = '') or ParseEng(E.Text, V) then E.Color := clDefault
  else E.Color := clInvalid;
end;

procedure TCompEditForm.OKClick(Sender: TObject);
var
  i: Integer;
  V: Double;
  S, Err: string;
begin
  FPart.Name := Trim(edName.Text);
  FPart.Maker := Trim(edMaker.Text);
  FPart.Note := Trim(edNote.Text);
  for i := 0 to High(FFields) do
  begin
    if FEdits[i] is TComboBox then
    begin
      if TComboBox(FEdits[i]).ItemIndex <= 0 then FPart.V[i] := NaN
      else FPart.V[i] := TComboBox(FEdits[i]).ItemIndex - 1;
      Continue;
    end;
    S := Trim(TEdit(FEdits[i]).Text);
    if S = '' then
    begin
      FPart.V[i] := NaN;
      Continue;
    end;
    if not ParseEngEx(S, V, Err) then
    begin
      MessageDlg('Ugyldig værdi', FFields[i].Caption + ': ' + Err, mtError, [mbOK], 0);
      ActiveControl := FEdits[i];
      Exit;
    end;
    if FFields[i].UnitStr = 'V/s' then V := V * 1e6;
    if FFields[i].Kind = cfInteger then V := Round(V);
    FPart.V[i] := V;
  end;
  if not PartValid(FPart, Err) then
  begin
    MessageDlg('Komponent', Err, mtError, [mbOK], 0);
    Exit;
  end;
  ModalResult := mrOK;
end;

function EditComponent(var P: TCompPart; const ATitle: string): Boolean;
var
  Fm: TCompEditForm;
begin
  Fm := TCompEditForm.CreateEdit(Application, P, ATitle);
  try
    Result := Fm.ShowModal = mrOK;
    if Result then P := PartCopy(Fm.Part);
  finally
    Fm.Free;
  end;
end;

{ ============================================================ listeform }

constructor TCompDBForm.CreateDB(AOwner: TComponent; ACat: TCompCategory; APick: Boolean);
var
  PTop, BP, Right: TPanel;
  L: TLabel;
  C: TCompCategory;
  B: TButton;
  Spl: TSplitter;
  TopN: Integer;

  function Btn(AParent: TWinControl; const ACaption: string; AOnClick: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := AParent;
    Result.Caption := ACaption;
    Result.OnClick := AOnClick;
    Result.Align := alTop;
    Inc(TopN, 100); Result.Top := TopN;
    Result.Height := Px(30);
    Result.BorderSpacing.Around := Px(3);
  end;

begin
  inherited CreateNew(AOwner, 1);
  TopN := 0;
  FPick := APick;
  FCat := ACat;
  if APick then Caption := 'Vælg ' + CompCategorySingular[ACat] + ' fra komponentdatabasen'
  else Caption := 'Komponentdatabase';
  Position := poOwnerFormCenter;
  Width := Min(Px(1100), Screen.WorkAreaWidth - Px(60));
  Height := Min(Px(640), Screen.WorkAreaHeight - Px(60));

  PTop := TPanel.Create(Self);
  PTop.Parent := Self;
  PTop.Align := alTop;
  PTop.Height := Px(36);
  PTop.BevelOuter := bvNone;
  L := TLabel.Create(Self);
  L.Parent := PTop;
  L.Caption := 'Kategori:';
  L.Align := alLeft;
  L.Layout := tlCenter;
  L.BorderSpacing.Left := Px(6);
  L.BorderSpacing.Right := Px(4);
  cbCat := TComboBox.Create(Self);
  cbCat.Parent := PTop;
  cbCat.Style := csDropDownList;
  for C := Low(TCompCategory) to High(TCompCategory) do cbCat.Items.Add(CompCategoryNames[C]);
  cbCat.ItemIndex := Ord(ACat);
  cbCat.Width := Px(160);
  cbCat.Left := Px(100);
  cbCat.Align := alLeft;
  cbCat.BorderSpacing.Around := Px(4);
  cbCat.OnChange := @CatChange;
  cbCat.Enabled := not APick;
  L := TLabel.Create(Self);
  L.Parent := PTop;
  L.Caption := 'Søg:';
  L.Left := Px(300);
  L.Align := alLeft;
  L.Layout := tlCenter;
  L.BorderSpacing.Left := Px(12);
  L.BorderSpacing.Right := Px(4);
  edFind := TEdit.Create(Self);
  edFind.Parent := PTop;
  edFind.Left := Px(400);
  edFind.Width := Px(220);
  edFind.Align := alLeft;
  edFind.BorderSpacing.Around := Px(4);
  edFind.OnChange := @FindChange;
  edFind.TextHint := 'navn, producent eller note';
  lbInfo := TLabel.Create(Self);
  lbInfo.Parent := PTop;
  lbInfo.Left := Px(700);
  lbInfo.Align := alClient;
  lbInfo.Layout := tlCenter;
  lbInfo.BorderSpacing.Left := Px(12);

  BP := TPanel.Create(Self);
  BP.Parent := Self;
  BP.Align := alBottom;
  BP.Height := Px(42);
  BP.BevelOuter := bvNone;
  B := TButton.Create(Self);
  B.Parent := BP;
  if APick then B.Caption := 'Annuller' else B.Caption := 'Luk';
  B.ModalResult := mrCancel;
  B.Cancel := True;
  B.Align := alRight;
  B.Width := Px(110);
  B.BorderSpacing.Around := Px(6);
  if APick then
  begin
    btnOK := TButton.Create(Self);
    btnOK.Parent := BP;
    btnOK.Caption := 'Sæt ind i modulet';
    btnOK.ModalResult := mrOK;
    btnOK.Default := True;
    btnOK.Align := alRight;
    btnOK.Width := Px(160);
    btnOK.BorderSpacing.Around := Px(6);
  end;
  L := TLabel.Create(Self);
  L.Parent := BP;
  L.Align := alClient;
  L.Layout := tlCenter;
  L.WordWrap := True;
  L.BorderSpacing.Left := Px(8);
  L.Caption := 'Indbyggede komponenter er eksempler med typiske databladsværdier og kan ' +
    'ikke ændres. Kontrollér altid mod producentens aktuelle datablad. Egne komponenter ' +
    'gemmes i ' + CompDB.FileName;

  Right := TPanel.Create(Self);
  Right.Parent := Self;
  Right.Align := alRight;
  Right.Width := Px(150);
  Right.BevelOuter := bvNone;
  btnNew := Btn(Right, 'Ny...', @NewClick);
  btnCopy := Btn(Right, 'Kopiér som ny...', @CopyClick);
  btnEdit := Btn(Right, 'Redigér...', @EditClick);
  btnDel := Btn(Right, 'Slet', @DelClick);
  btnImp := Btn(Right, 'Importér JSON...', @ImpClick);
  btnExp := Btn(Right, 'Eksportér JSON...', @ExpClick);
  btnImp.BorderSpacing.Top := Px(20);

  mmDetail := TMemo.Create(Self);
  mmDetail.Parent := Self;
  mmDetail.Align := alBottom;
  mmDetail.Height := Px(170);
  mmDetail.ReadOnly := True;
  mmDetail.ScrollBars := ssAutoVertical;
  Spl := TSplitter.Create(Self);
  Spl.Parent := Self;
  Spl.Align := alBottom;
  Spl.Top := mmDetail.Top - 1;

  Grid := TStringGrid.Create(Self);
  Grid.Parent := Self;
  Grid.Align := alClient;
  Grid.FixedCols := 0;
  Grid.Options := Grid.Options + [goRowSelect, goColSizing, goThumbTracking] - [goRangeSelect];
  Grid.OnSelection := @GridSelect;
  Grid.OnDblClick := @GridDblClick;
  Grid.DefaultRowHeight := Px(24);
  Fill;
  ActiveControl := Grid;
end;

procedure TCompDBForm.Fill;
var
  Fl: TCompFieldArray;
  Cols: array of Integer;
  i, k, c: Integer;
  P: TCompPart;
begin
  FIdx := CompDB.Filter(FCat, edFind.Text);
  Fl := CompFields(FCat);
  Cols := nil;
  for i := 0 to High(Fl) do
    if Fl[i].Summary then
    begin
      SetLength(Cols, Length(Cols) + 1);
      Cols[High(Cols)] := i;
    end;
  Grid.ColCount := 3 + Length(Cols);
  Grid.RowCount := Max(2, Length(FIdx) + 1);
  Grid.Cells[0, 0] := 'Navn';
  Grid.Cells[1, 0] := 'Producent';
  Grid.Cells[2, 0] := 'Kilde';
  Grid.ColWidths[0] := Px(230);
  Grid.ColWidths[1] := Px(140);
  Grid.ColWidths[2] := Px(80);
  for c := 0 to High(Cols) do
  begin
    Grid.Cells[3 + c, 0] := FieldHeading(Fl[Cols[c]]);
    Grid.ColWidths[3 + c] := Px(110);
  end;
  for k := 1 to Grid.RowCount - 1 do
    for c := 0 to Grid.ColCount - 1 do Grid.Cells[c, k] := '';
  for k := 0 to High(FIdx) do
  begin
    P := CompDB.Part(FIdx[k]);
    Grid.Cells[0, k + 1] := P.Name;
    Grid.Cells[1, k + 1] := P.Maker;
    if P.Builtin then Grid.Cells[2, k + 1] := 'Indbygget' else Grid.Cells[2, k + 1] := 'Egen';
    for c := 0 to High(Cols) do
      Grid.Cells[3 + c, k + 1] := PartValueText(P, Cols[c]);
  end;
  lbInfo.Caption := Format('%d komponenter (%d egne)', [Length(FIdx),
    CompDB.CountOf(FCat, True)]);
  if Grid.RowCount > 1 then Grid.Row := 1;
  ShowDetail;
end;

function TCompDBForm.SelIndex: Integer;
begin
  if (Grid.Row >= 1) and (Grid.Row <= Length(FIdx)) then Result := FIdx[Grid.Row - 1]
  else Result := -1;
end;

procedure TCompDBForm.ShowDetail;
var
  k, i: Integer;
  P: TCompPart;
  Fl: TCompFieldArray;
begin
  mmDetail.Lines.BeginUpdate;
  try
    mmDetail.Lines.Clear;
    k := SelIndex;
    if k < 0 then
    begin
      mmDetail.Lines.Add('Ingen komponenter matcher.');
      if btnOK <> nil then btnOK.Enabled := False;
      btnEdit.Enabled := False;
      btnDel.Enabled := False;
      btnCopy.Enabled := False;
      Exit;
    end;
    P := CompDB.Part(k);
    if btnOK <> nil then btnOK.Enabled := True;
    btnEdit.Enabled := not P.Builtin;
    btnDel.Enabled := not P.Builtin;
    btnCopy.Enabled := True;
    mmDetail.Lines.Add(P.Name + '  (' + P.Maker + ')');
    if P.Note <> '' then mmDetail.Lines.Add(P.Note);
    Fl := CompFields(P.Cat);
    for i := 0 to High(Fl) do
      mmDetail.Lines.Add('  ' + Fl[i].Caption + ': ' + PartValueText(P, i));
  finally
    mmDetail.Lines.EndUpdate;
  end;
  mmDetail.SelStart := 0;
end;

procedure TCompDBForm.SaveDB;
begin
  try
    CompDB.SaveUser;
  except
    on E: Exception do
      MessageDlg('Komponentdatabase', 'Databasen kunne ikke gemmes: ' + E.Message,
        mtError, [mbOK], 0);
  end;
end;

procedure TCompDBForm.SelectByName(const AName: string);
var
  k: Integer;
begin
  for k := 0 to High(FIdx) do
    if SameText(CompDB.Part(FIdx[k]).Name, AName) then
    begin
      Grid.Row := k + 1;
      ShowDetail;
      Exit;
    end;
end;

procedure TCompDBForm.CatChange(Sender: TObject);
begin
  FCat := TCompCategory(EnsureRange(cbCat.ItemIndex, 0, Ord(High(TCompCategory))));
  Fill;
end;

procedure TCompDBForm.FindChange(Sender: TObject);
begin
  Fill;
end;

procedure TCompDBForm.GridSelect(Sender: TObject; aCol, aRow: Integer);
begin
  ShowDetail;
end;

procedure TCompDBForm.GridDblClick(Sender: TObject);
begin
  if SelIndex < 0 then Exit;
  if FPick then ModalResult := mrOK
  else if btnEdit.Enabled then EditClick(Sender)
  else CopyClick(Sender);
end;

procedure TCompDBForm.NewClick(Sender: TObject);
var
  P: TCompPart;
begin
  P := NewPart(FCat);
  if not EditComponent(P, 'Ny ' + CompCategorySingular[FCat]) then Exit;
  try
    if (CompDB.IndexOf(P.Cat, P.Name) >= 0) and
      (MessageDlg('Komponentdatabase', '"' + P.Name + '" findes. Erstat den?',
       mtConfirmation, [mbYes, mbNo], 0) <> mrYes) then Exit;
    CompDB.AddOrReplace(P);
    SaveDB;
  except
    on E: Exception do
    begin
      MessageDlg('Komponentdatabase', E.Message, mtError, [mbOK], 0);
      Exit;
    end;
  end;
  edFind.Text := '';
  Fill;
  SelectByName(P.Name);
end;

procedure TCompDBForm.CopyClick(Sender: TObject);
var
  P: TCompPart;
begin
  if SelIndex < 0 then Exit;
  P := CompDB.Part(SelIndex);
  P.Builtin := False;
  P.Name := P.Name + ' (egen)';
  if not EditComponent(P, 'Kopiér ' + CompCategorySingular[FCat]) then Exit;
  try
    if (CompDB.IndexOf(P.Cat, P.Name) >= 0) and
      (MessageDlg('Komponentdatabase', '"' + P.Name + '" findes. Erstat den?',
       mtConfirmation, [mbYes, mbNo], 0) <> mrYes) then Exit;
    CompDB.AddOrReplace(P);
    SaveDB;
  except
    on E: Exception do
    begin
      MessageDlg('Komponentdatabase', E.Message, mtError, [mbOK], 0);
      Exit;
    end;
  end;
  edFind.Text := '';
  Fill;
  SelectByName(P.Name);
end;

procedure TCompDBForm.EditClick(Sender: TObject);
var
  P: TCompPart;
  OldName: string;
  k: Integer;
begin
  k := SelIndex;
  if k < 0 then Exit;
  P := CompDB.Part(k);
  if P.Builtin then Exit;
  OldName := P.Name;
  if not EditComponent(P, 'Redigér ' + CompCategorySingular[FCat]) then Exit;
  try
    if not SameText(OldName, P.Name) then
    begin
      if (CompDB.IndexOf(P.Cat, P.Name) >= 0) and
        (MessageDlg('Komponentdatabase', '"' + P.Name + '" findes. Erstat den?',
         mtConfirmation, [mbYes, mbNo], 0) <> mrYes) then Exit;
      CompDB.AddOrReplace(P);
      k := CompDB.IndexOf(P.Cat, OldName);
      if k >= 0 then CompDB.Delete(k);
    end
    else
      CompDB.AddOrReplace(P);
    SaveDB;
  except
    on E: Exception do
    begin
      MessageDlg('Komponentdatabase', E.Message, mtError, [mbOK], 0);
      Exit;
    end;
  end;
  Fill;
  SelectByName(P.Name);
end;

procedure TCompDBForm.DelClick(Sender: TObject);
var
  k: Integer;
begin
  k := SelIndex;
  if k < 0 then Exit;
  if CompDB.Part(k).Builtin then Exit;
  if MessageDlg('Komponentdatabase', 'Slet "' + CompDB.Part(k).Name + '"?', mtConfirmation,
    [mbYes, mbNo], 0) <> mrYes then Exit;
  CompDB.Delete(k);
  SaveDB;
  Fill;
end;

procedure TCompDBForm.ImpClick(Sender: TObject);
var
  D: TOpenDialog;
  A, R, S: Integer;
begin
  D := TOpenDialog.Create(Self);
  try
    D.Title := 'Importér komponenter';
    D.Filter := 'Komponentdatabase (*.json)|*.json|Alle filer|*';
    if not D.Execute then Exit;
    try
      CompDB.ImportFromFile(D.FileName, A, R, S);
      SaveDB;
      MessageDlg('Importér komponenter', Format('%d tilføjet, %d erstattet, %d sprunget over ' +
        '(indbyggede navne eller ugyldige elementer).', [A, R, S]), mtInformation, [mbOK], 0);
    except
      on E: Exception do
        MessageDlg('Importér komponenter', E.Message, mtError, [mbOK], 0);
    end;
  finally
    D.Free;
  end;
  Fill;
end;

procedure TCompDBForm.ExpClick(Sender: TObject);
var
  D: TSaveDialog;
  N: Integer;
  All: Boolean;
begin
  case MessageDlg('Eksportér komponenter', 'Eksportér kun egne komponenter?' + LineEnding +
    '(Nej = også de indbyggede eksempler)', mtConfirmation, [mbYes, mbNo, mbCancel], 0) of
    mrYes: All := False;
    mrNo: All := True;
  else
    Exit;
  end;
  D := TSaveDialog.Create(Self);
  try
    D.Title := 'Eksportér komponenter';
    D.Filter := 'Komponentdatabase (*.json)|*.json|Alle filer|*';
    D.DefaultExt := 'json';
    D.FileName := 'ee_components.json';
    D.Options := D.Options + [ofOverwritePrompt];
    if not D.Execute then Exit;
    try
      N := CompDB.ExportToFile(D.FileName, not All);
      MessageDlg('Eksportér komponenter', Format('%d komponenter gemt i %s', [N, D.FileName]),
        mtInformation, [mbOK], 0);
    except
      on E: Exception do
        MessageDlg('Eksportér komponenter', E.Message, mtError, [mbOK], 0);
    end;
  finally
    D.Free;
  end;
end;

function PickComponent(ACat: TCompCategory; out P: TCompPart): Boolean;
var
  Fm: TCompDBForm;
  k: Integer;
begin
  P := NewPart(ACat);
  Fm := TCompDBForm.CreateDB(Application, ACat, True);
  try
    Result := (Fm.ShowModal = mrOK);
    if Result then
    begin
      k := Fm.SelIndex;
      Result := k >= 0;
      if Result then P := CompDB.Part(k);
    end;
  finally
    Fm.Free;
  end;
end;

procedure ShowCompDBManager(ACat: TCompCategory);
var
  Fm: TCompDBForm;
begin
  if CompDB.LoadError <> '' then
    MessageDlg('Komponentdatabase', CompDB.LoadError, mtWarning, [mbOK], 0);
  Fm := TCompDBForm.CreateDB(Application, ACat, False);
  try
    Fm.ShowModal;
  finally
    Fm.Free;
  end;
end;

{ ================================================================ binder }

constructor TCompBinder.CreateFor(AFrame: TEEModuleFrame; ACat: TCompCategory;
  AOnApplied: TNotifyEvent);
begin
  inherited Create(AFrame);
  FFrame := AFrame;
  FCat := ACat;
  FOnApplied := AOnApplied;
end;

procedure TCompBinder.Say(const Msg: string);
begin
  if (FFrame <> nil) and Assigned(FFrame.OnStatus) then FFrame.OnStatus(Msg);
end;

procedure TCompBinder.Bind(const Key: string; C: TControl);
begin
  if CompFieldIndex(FCat, Key) < 0 then
    raise Exception.CreateFmt('Komponentfelt "%s" findes ikke i kategorien %s',
      [Key, CompCategoryIDs[FCat]]);
  SetLength(FKeys, Length(FKeys) + 1);
  FKeys[High(FKeys)] := Key;
  SetLength(FCtrls, Length(FCtrls) + 1);
  FCtrls[High(FCtrls)] := C;
end;

function TCompBinder.Apply(const P: TCompPart; out Unknown: Integer): Integer;
var
  i: Integer;
  V: Double;
  C: TControl;
begin
  Result := 0;
  Unknown := 0;
  for i := 0 to High(FKeys) do
  begin
    V := PartGet(P, FKeys[i]);
    if IsNan(V) or IsInfinite(V) then
    begin
      Inc(Unknown);
      Continue;
    end;
    C := FCtrls[i];
    if C is TEngEdit then TEngEdit(C).SetValue(V)
    else if C is TSpinEdit then
      TSpinEdit(C).Value := EnsureRange(Round(V), TSpinEdit(C).MinValue, TSpinEdit(C).MaxValue)
    else if C is TCheckBox then TCheckBox(C).Checked := V <> 0
    else if C is TComboBox then
    begin
      if (Round(V) < 0) or (Round(V) >= TComboBox(C).Items.Count) then
      begin
        Inc(Unknown);
        Continue;
      end;
      TComboBox(C).ItemIndex := Round(V);
    end
    else
      Continue;
    Inc(Result);
  end;
end;

function TCompBinder.ReadPart: TCompPart;
var
  i: Integer;
  C: TControl;
  V: Double;
begin
  Result := NewPart(FCat);
  for i := 0 to High(FKeys) do
  begin
    C := FCtrls[i];
    V := NaN;
    if C is TEngEdit then
    begin
      if not TEngEdit(C).TryValue(V) then V := NaN;
    end
    else if C is TSpinEdit then V := TSpinEdit(C).Value
    else if C is TCheckBox then V := Ord(TCheckBox(C).Checked)
    else if C is TComboBox then
    begin
      if TComboBox(C).ItemIndex >= 0 then V := TComboBox(C).ItemIndex;
    end;
    PartSet(Result, FKeys[i], V);
  end;
end;

procedure TCompBinder.PickClick(Sender: TObject);
var
  P: TCompPart;
begin
  if PickComponent(FCat, P) then ApplyPart(P);
end;

procedure TCompBinder.ApplyPart(const P: TCompPart);
var
  N, U: Integer;
begin
  N := Apply(P, U);
  FLastPart := P.Name;
  if Assigned(FOnApplied) then FOnApplied(Self);
  if U > 0 then
    Say(Format('%s sat ind fra komponentdatabasen: %d felter. %d felter er ukendte i ' +
      'databasen og er uændrede – kontrollér dem.', [P.Name, N, U]))
  else
    Say(Format('%s sat ind fra komponentdatabasen: %d felter.', [P.Name, N]));
end;

procedure TCompBinder.SaveClick(Sender: TObject);
var
  P: TCompPart;
begin
  P := ReadPart;
  P.Name := FLastPart;
  if (P.Name <> '') and (CompDB.IndexOf(FCat, P.Name) >= 0) and
    CompDB.Part(CompDB.IndexOf(FCat, P.Name)).Builtin then
    P.Name := P.Name + ' (egen)';
  if not EditComponent(P, 'Gem ' + CompCategorySingular[FCat] + ' i komponentdatabasen') then Exit;
  try
    if (CompDB.IndexOf(P.Cat, P.Name) >= 0) and
      (MessageDlg('Komponentdatabase', '"' + P.Name + '" findes. Erstat den?',
       mtConfirmation, [mbYes, mbNo], 0) <> mrYes) then Exit;
    CompDB.AddOrReplace(P);
    CompDB.SaveUser;
    FLastPart := P.Name;
    Say(P.Name + ' gemt i komponentdatabasen (' + CompDB.FileName + ')');
  except
    on E: Exception do
      MessageDlg('Komponentdatabase', E.Message, mtError, [mbOK], 0);
  end;
end;

function MakeCompButtons(AFrame: TEEModuleFrame; AParent: TWinControl; ACat: TCompCategory;
  AOnApplied: TNotifyEvent): TCompBinder;
var
  Row: TPanel;
  B: TButton;
begin
  Result := TCompBinder.CreateFor(AFrame, ACat, AOnApplied);
  Row := TPanel.Create(AParent);
  Row.BevelOuter := bvNone;
  Row.Caption := '';
  StackTop(Row, AParent, Px(32));
  Row.BorderSpacing.Left := Px(4);
  Row.BorderSpacing.Right := Px(4);
  B := TButton.Create(Row);
  B.Parent := Row;
  B.Caption := 'Gem i database...';
  B.Hint := 'Gem de aktuelle værdier som en egen ' + CompCategorySingular[ACat] +
    ' i komponentdatabasen';
  B.ShowHint := True;
  B.Align := alRight;
  B.Width := Px(140);
  B.BorderSpacing.Around := Px(2);
  B.OnClick := @Result.SaveClick;
  B := TButton.Create(Row);
  B.Parent := Row;
  B.Caption := 'Vælg fra database...';
  B.Hint := 'Sæt en ' + CompCategorySingular[ACat] + ' fra komponentdatabasen ind ' +
    '(Værktøjer → Komponentdatabase)';
  B.ShowHint := True;
  B.Align := alClient;
  B.BorderSpacing.Around := Px(2);
  B.OnClick := @Result.PickClick;
end;

end.
