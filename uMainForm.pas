{ ============================================================================
  EE-Suite Pro  -  uMainForm.pas
  Hovedformular – 100 % programmatisk (ingen .lfm).

  * Hovedmenu: Fil (projekt + eksport), Værktøjer, Hjælp
  * Global værktøjslinje: Nyt / Åbn / Gem, E-serie vælger (modstande),
    SPICE / BOM CSV / BOM Markdown / C-header eksport
  * Faneblade for alle 12 moduler + værktøjsfane
  * Statuslinje med beskeder fra modulerne

  Alle moduler er TEEModuleFrame-efterkommere, som oprettes i BuildPages.
  JSON, eksport og global E-serie håndteres generisk via FModules, så et
  nyt modul (9-12) kun skal oprettes og registreres med AddModule – det
  får automatisk sin egen JSON-sektion (ModuleID), BOM- og header-bidrag.
  Ældre projektfiler uden en modulsektion indlæses med standardværdier.
  ============================================================================ }
unit uMainForm;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Forms, Controls, StdCtrls, ExtCtrls, ComCtrls, Menus,
  Dialogs, Graphics, LCLType, LCLIntf, fpjson,
  uCore_UnitParser, uCore_ESeries, uCore_Export, uCore_WorstCase,
  uUI_ModuleBase, uUI_Mod1_FilterOpAmp, uUI_Mod2_PCBSI, uUI_Mod3_PDNSMPS, uUI_Mod4_EMC,
  uUI_Mod5_HV, uUI_Mod6_RF, uUI_Mod7_MixedSignal, uUI_Mod8_Sensors, uUI_Mod9_Discrete,
  uUI_Mod10_DigitalIO, uUI_Mod11_Battery,
  uUI_Mod12_ControlPLL, uUI_Tools, uUI_Help, uCore_CompDB, uUI_CompDB, uUI_Report;

type
  TMainForm = class(TForm)
  private
    FMenu: TMainMenu;
    FToolbar: TPanel;
    FPages: TPageControl;
    FStatus: TStatusBar;
    FModules: array of TEEModuleFrame;
    FMod1: TMod1Frame;
    FMod2: TMod2Frame;
    FMod3: TMod3Frame;
    FMod4: TMod4Frame;
    FMod5: TMod5Frame;
    FMod6: TMod6Frame;
    FMod7: TMod7Frame;
    FMod8: TMod8Frame;
    FMod9: TMod9Frame;
    FMod10: TMod10Frame;
    FMod11: TMod11Frame;
    FMod12: TMod12Frame;
    FTools: TToolsFrame;
    cbSeries: TComboBox;
    btnWC: TButton;
    FWC: TWCSettings;
    FProjectFile: string;
    FModified: Boolean;
    FReportOpt: TReportOptions;
    procedure BuildMenu;
    procedure BuildToolbar;
    procedure BuildPages;
    procedure AddModule(M: TEEModuleFrame; const TabCaption: string);
    function ActiveModule: TEEModuleFrame;
    procedure SetStatus(const Msg: string);
    function ModuleSend(const TargetID: string; Data: TJSONObject): Boolean;
    procedure UpdateCaption;
    function AskSaveFile(const Title, Filter, DefExt, DefName: string; out FileName: string): Boolean;
    { handlers }
    procedure NewClick(Sender: TObject);
    procedure OpenClick(Sender: TObject);
    procedure SaveClick(Sender: TObject);
    procedure SaveAsClick(Sender: TObject);
    procedure ExportSpiceClick(Sender: TObject);
    procedure ExportBOMCSVClick(Sender: TObject);
    procedure ExportBOMMDClick(Sender: TObject);
    procedure ExportHeaderClick(Sender: TObject);
    procedure ExitClick(Sender: TObject);
    procedure ToolsClick(Sender: TObject);
    procedure AboutClick(Sender: TObject);
    procedure HelpClick(Sender: TObject);
    procedure HelpTOCClick(Sender: TObject);
    procedure SeriesChanged(Sender: TObject);
    procedure WorstCaseClick(Sender: TObject);
    procedure CompDBClick(Sender: TObject);
    procedure ReportClick(Sender: TObject);
    procedure ApplyWorstCase;
    procedure SaveProject(const FileName: string);
    procedure LoadProject(const FileName: string);
    function CollectBOM: TBOMList;
  public
    constructor Create(TheOwner: TComponent); override;
  end;

var
  MainForm: TMainForm;

implementation

{ Opretter formularen uden at lede efter en .lfm-ressource }
constructor TMainForm.Create(TheOwner: TComponent);
begin
  inherited CreateNew(TheOwner, 1);
  Caption := EESuiteAppName;
  Width := Min(Px(1440), Screen.WorkAreaWidth - Px(40));
  Height := Min(Px(900), Screen.WorkAreaHeight - Px(40));
  Position := poScreenCenter;
  Constraints.MinWidth := Px(900);
  Constraints.MinHeight := Px(600);
  FWC := DefaultWCSettings;
  FReportOpt := DefaultReportOptions;
  BuildMenu;
  BuildToolbar;
  FStatus := TStatusBar.Create(Self);
  FStatus.Parent := Self;
  FStatus.SimplePanel := True;
  BuildPages;
  SetStatus('Klar. Indtast værdier med ingeniørnotation (4k7, 2u2, 100n ...).');
  UpdateCaption;
end;

procedure TMainForm.BuildMenu;
var
  MFile, MTools, MHelp: TMenuItem;

  function Add(Parent: TMenuItem; const ACaption: string; AOnClick: TNotifyEvent;
    AShortCut: TShortCut = 0): TMenuItem;
  begin
    Result := TMenuItem.Create(FMenu);
    Result.Caption := ACaption;
    Result.OnClick := AOnClick;
    Result.ShortCut := AShortCut;
    Parent.Add(Result);
  end;

begin
  FMenu := TMainMenu.Create(Self);
  Menu := FMenu;
  MFile := TMenuItem.Create(FMenu);
  MFile.Caption := '&Fil';
  FMenu.Items.Add(MFile);
  Add(MFile, '&Nyt projekt', @NewClick, ShortCut(VK_N, [ssCtrl]));
  Add(MFile, '&Åbn projekt...', @OpenClick, ShortCut(VK_O, [ssCtrl]));
  Add(MFile, '&Gem projekt', @SaveClick, ShortCut(VK_S, [ssCtrl]));
  Add(MFile, 'Gem projekt &som...', @SaveAsClick, ShortCut(VK_S, [ssCtrl, ssShift]));
  Add(MFile, '-', nil);
  Add(MFile, 'Eksportér SPICE-netliste (.cir)...', @ExportSpiceClick, ShortCut(VK_E, [ssCtrl]));
  Add(MFile, 'Eksportér BOM som CSV...', @ExportBOMCSVClick);
  Add(MFile, 'Eksportér BOM som Markdown...', @ExportBOMMDClick);
  Add(MFile, 'Eksportér C99 header (.h)...', @ExportHeaderClick, ShortCut(VK_H, [ssCtrl]));
  Add(MFile, '-', nil);
  Add(MFile, 'Designrapport (HTML)...', @ReportClick, ShortCut(VK_R, [ssCtrl]));
  Add(MFile, '-', nil);
  Add(MFile, '&Afslut', @ExitClick, ShortCut(VK_Q, [ssCtrl]));
  MTools := TMenuItem.Create(FMenu);
  MTools.Caption := '&Værktøjer';
  FMenu.Items.Add(MTools);
  Add(MTools, 'Hurtigberegnere (enheder, dB, delere, filtre ...)', @ToolsClick, ShortCut(VK_F2, []));
  Add(MTools, 'Worst-case-indstillinger (tolerancer, TK, temperatur)...', @WorstCaseClick,
    ShortCut(VK_W, [ssCtrl]));
  Add(MTools, 'Komponentdatabase (op-amps, MOSFET''er, ADC''er ...)...', @CompDBClick,
    ShortCut(VK_K, [ssCtrl]));
  MHelp := TMenuItem.Create(FMenu);
  MHelp.Caption := '&Hjælp';
  FMenu.Items.Add(MHelp);
  Add(MHelp, '&Brugermanual', @HelpClick, ShortCut(VK_F1, []));
  Add(MHelp, '&Indholdsfortegnelse', @HelpTOCClick);
  Add(MHelp, '-', nil);
  Add(MHelp, '&Om ' + EESuiteAppName, @AboutClick);
end;

procedure TMainForm.BuildToolbar;

  function NextLeft: Integer;
  var
    k: Integer;
  begin
    Result := 0;
    for k := 0 to FToolbar.ControlCount - 1 do
      Result := Max(Result, FToolbar.Controls[k].Left + FToolbar.Controls[k].Width);
    Inc(Result, 1);
  end;

  function Btn(const ACaption, AHint: string; AOnClick: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Caption := ACaption;
    Result.Hint := AHint;
    Result.ShowHint := True;
    Result.OnClick := AOnClick;
    Result.AutoSize := True;
    Result.BorderSpacing.Around := Px(3);
    Result.Left := NextLeft;
    Result.Align := alLeft;
    Result.Parent := FToolbar;
  end;

  procedure Sep;
  var
    B: TBevel;
  begin
    B := TBevel.Create(Self);
    B.Shape := bsLeftLine;
    B.Width := Px(10);
    B.Left := NextLeft;
    B.Align := alLeft;
    B.BorderSpacing.Left := Px(6);
    B.BorderSpacing.Top := Px(4);
    B.BorderSpacing.Bottom := Px(4);
    B.Parent := FToolbar;
  end;

var
  L: TLabel;
  Items: TStringArray;
  i: Integer;
begin
  FToolbar := TPanel.Create(Self);
  FToolbar.Parent := Self;
  FToolbar.Align := alTop;
  FToolbar.Height := Px(38);
  FToolbar.BevelOuter := bvNone;
  FToolbar.BorderSpacing.Around := Px(2);
  Btn('Nyt', 'Nyt projekt (Ctrl+N)', @NewClick);
  Btn('Åbn...', 'Åbn projekt JSON (Ctrl+O)', @OpenClick);
  Btn('Gem', 'Gem projekt JSON (Ctrl+S)', @SaveClick);
  Sep;
  L := TLabel.Create(Self);
  L.Caption := 'E-serie (R):';
  L.Layout := tlCenter;
  L.Left := NextLeft;
  L.Align := alLeft;
  L.BorderSpacing.Left := Px(6);
  L.BorderSpacing.Right := Px(4);
  L.Parent := FToolbar;
  cbSeries := TComboBox.Create(Self);
  cbSeries.Style := csDropDownList;
  cbSeries.Width := Px(130);
  cbSeries.Left := NextLeft;
  cbSeries.Align := alLeft;
  cbSeries.BorderSpacing.Top := Px(5);
  cbSeries.BorderSpacing.Bottom := Px(5);
  cbSeries.Parent := FToolbar;
  Items := ESeriesItems(True);
  for i := 0 to High(Items) do cbSeries.Items.Add(Items[i]);
  cbSeries.ItemIndex := Ord(esE96);
  cbSeries.OnChange := @SeriesChanged;
  cbSeries.Hint := 'Global E-serie for modstande i alle moduler';
  cbSeries.ShowHint := True;
  btnWC := Btn('Worst-case...', '', @WorstCaseClick);
  btnWC.Hint := 'Fælles tolerancer, TK og temperaturområde (Ctrl+W):' + LineEnding +
    WCSettingsSummary(FWC);
  Sep;
  Btn('SPICE .cir', 'Eksportér simuleringsklar netliste for aktivt modul (Ctrl+E)', @ExportSpiceClick);
  Btn('BOM CSV', 'Eksportér samlet stykliste som CSV', @ExportBOMCSVClick);
  Btn('BOM MD', 'Eksportér samlet stykliste som Markdown', @ExportBOMMDClick);
  Btn('C-header', 'Eksportér C99 header med konstanter og koefficienter (Ctrl+H)', @ExportHeaderClick);
  Btn('Rapport', 'Designrapport (HTML) for aktivt modul eller hele projektet (Ctrl+R)', @ReportClick);
  Sep;
  Btn('Komponenter', 'Komponentdatabase: op-amps, MOSFET''er, ADC''er, TVS, krystaller, batterier (Ctrl+K)',
    @CompDBClick);
  Sep;
  Btn('Hjælp', 'Brugermanual for den aktive fane (F1)', @HelpClick);
end;

procedure TMainForm.AddModule(M: TEEModuleFrame; const TabCaption: string);
var
  T: TTabSheet;
begin
  T := FPages.AddTabSheet;
  T.Caption := TabCaption;
  M.Parent := T;
  M.Align := alClient;
  M.OnStatus := @SetStatus;
  M.OnSend := @ModuleSend;
  M.SetGlobalESeries(TESeries(cbSeries.ItemIndex));
  M.SetGlobalWorstCase(FWC);
  SetLength(FModules, Length(FModules) + 1);
  FModules[High(FModules)] := M;
end;

procedure TMainForm.BuildPages;
begin
  FPages := TPageControl.Create(Self);
  FPages.Parent := Self;
  FPages.Align := alClient;

  FMod1 := TMod1Frame.Create(Self);
  AddModule(FMod1, '1  Op-Amp && Filtre');

  FMod2 := TMod2Frame.Create(Self);
  AddModule(FMod2, '2  PCB && SI');

  FMod3 := TMod3Frame.Create(Self);
  AddModule(FMod3, '3  PDN && SMPS');

  FMod4 := TMod4Frame.Create(Self);
  AddModule(FMod4, '4  EMC/ESD');

  FMod5 := TMod5Frame.Create(Self);
  AddModule(FMod5, '5  HV && Isolation');

  FMod6 := TMod6Frame.Create(Self);
  AddModule(FMod6, '6  RF && Link');

  FMod7 := TMod7Frame.Create(Self);
  AddModule(FMod7, '7  Mixed-signal');

  FMod8 := TMod8Frame.Create(Self);
  AddModule(FMod8, '8  Sensorer');

  FMod9 := TMod9Frame.Create(Self);
  AddModule(FMod9, '9  Diskret');

  FMod10 := TMod10Frame.Create(Self);
  AddModule(FMod10, '10  Digital I/O');

  FMod11 := TMod11Frame.Create(Self);
  AddModule(FMod11, '11  Batteri');

  FMod12 := TMod12Frame.Create(Self);
  AddModule(FMod12, '12  PID && PLL');


  FTools := TToolsFrame.Create(Self);
  AddModule(FTools, 'Værktøjer');
  FPages.ActivePageIndex := 0;
end;

function TMainForm.ActiveModule: TEEModuleFrame;
var
  i: Integer;
begin
  Result := nil;
  if FPages.ActivePage = nil then Exit;
  for i := 0 to High(FModules) do
    if FModules[i].Parent = FPages.ActivePage then Exit(FModules[i]);
end;

procedure TMainForm.SetStatus(const Msg: string);
begin
  if FStatus <> nil then
    FStatus.SimpleText := Msg;
end;

function TMainForm.ModuleSend(const TargetID: string; Data: TJSONObject): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 0 to High(FModules) do
    if FModules[i].ModuleID = TargetID then
    begin
      FPages.ActivePage := TTabSheet(FModules[i].Parent);
      Result := FModules[i].ReceiveData(Data);
      Exit;
    end;
end;

procedure TMainForm.UpdateCaption;
var
  N: string;
begin
  if FProjectFile = '' then N := 'Unavngivet projekt' else N := ExtractFileName(FProjectFile);
  Caption := Format('%s %s – %s', [EESuiteAppName, EESuiteVersion, N]);
end;

function TMainForm.AskSaveFile(const Title, Filter, DefExt, DefName: string;
  out FileName: string): Boolean;
var
  D: TSaveDialog;
begin
  D := TSaveDialog.Create(Self);
  try
    D.Title := Title;
    D.Filter := Filter;
    D.DefaultExt := DefExt;
    D.FileName := DefName;
    D.Options := D.Options + [ofOverwritePrompt];
    Result := D.Execute;
    if Result then FileName := D.FileName else FileName := '';
  finally
    D.Free;
  end;
end;

{ ------------------------------------------------------------ projekt -- }

procedure TMainForm.NewClick(Sender: TObject);
var
  i: Integer;
begin
  if MessageDlg('Nyt projekt', 'Nulstil alle moduler til standardværdier?', mtConfirmation,
    [mbYes, mbNo], 0) <> mrYes then Exit;
  for i := 0 to High(FModules) do
    FModules[i].ResetToDefaults;
  FProjectFile := '';
  FReportOpt := DefaultReportOptions;
  UpdateCaption;
  SetStatus('Nyt projekt oprettet.');
end;

procedure TMainForm.SaveProject(const FileName: string);
var
  Root, Mods, Settings, Sub: TJSONObject;
  i: Integer;
begin
  Root := NewProjectJSON;
  try
    Settings := TJSONObject.Create;
    Settings.Add('rSeries', ESeriesNames[TESeries(cbSeries.ItemIndex)]);
    Settings.Add('activeTab', FPages.ActivePageIndex);
    Settings.Add('worstCase', WCSettingsToJSON(FWC));
    Sub := TJSONObject.Create;
    Sub.Add('title', FReportOpt.Title);
    Sub.Add('author', FReportOpt.Author);
    Sub.Add('notes', FReportOpt.Notes);
    Settings.Add('report', Sub);
    Root.Add('settings', Settings);
    Mods := JSONGetObject(Root, 'modules');
    for i := 0 to High(FModules) do
    begin
      Sub := TJSONObject.Create;
      FModules[i].SaveState(Sub);
      Mods.Add(FModules[i].ModuleID, Sub);
    end;
    SaveJSONFile(Root, FileName);
  finally
    Root.Free;
  end;
  FProjectFile := FileName;
  UpdateCaption;
  SetStatus('Projekt gemt: ' + FileName);
end;

procedure TMainForm.LoadProject(const FileName: string);
var
  Root, Mods, Settings: TJSONObject;
  i: Integer;
begin
  Root := LoadJSONFile(FileName);
  try
    Settings := JSONGetObject(Root, 'settings');
    if Settings <> nil then
    begin
      cbSeries.ItemIndex := Ord(ESeriesFromName(JSONGetStr(Settings, 'rSeries', 'E96'), esE96));
      SeriesChanged(nil);
    end;
    { worst-case-indstillinger (mangler i filer før Etape 14 -> standard) }
    FWC := WCSettingsFromJSON(JSONGetObject(Settings, 'worstCase'));
    { rapporttekster (findes fra Etape 17) }
    FReportOpt := DefaultReportOptions;
    if JSONGetObject(Settings, 'report') <> nil then
    begin
      FReportOpt.Title := JSONGetStr(JSONGetObject(Settings, 'report'), 'title', FReportOpt.Title);
      FReportOpt.Author := JSONGetStr(JSONGetObject(Settings, 'report'), 'author', '');
      FReportOpt.Notes := JSONGetStr(JSONGetObject(Settings, 'report'), 'notes', '');
    end;
    ApplyWorstCase;
    Mods := JSONGetObject(Root, 'modules');
    { Bagudkompatibilitet: hvert modul nulstilles først, så nøgler (eller
      hele modulsektioner, f.eks. Modul 7-8 i en Etape 5-fil), der mangler i
      filen, får standardværdier i stedet for at beholde de aktuelle. }
    for i := 0 to High(FModules) do
    begin
      FModules[i].ResetToDefaults;
      FModules[i].LoadState(JSONGetObject(Mods, FModules[i].ModuleID));
    end;
    if Settings <> nil then
      FPages.ActivePageIndex := EnsureRange(JSONGetInt(Settings, 'activeTab', 0), 0, FPages.PageCount - 1);
  finally
    Root.Free;
  end;
  FProjectFile := FileName;
  UpdateCaption;
  SetStatus('Projekt indlæst: ' + FileName);
end;

procedure TMainForm.OpenClick(Sender: TObject);
var
  D: TOpenDialog;
begin
  D := TOpenDialog.Create(Self);
  try
    D.Title := 'Åbn EE-Suite Pro projekt';
    D.Filter := 'EE-Suite projekt (*.eeproj.json;*.json)|*.eeproj.json;*.json|Alle filer|*';
    if not D.Execute then Exit;
    try
      LoadProject(D.FileName);
    except
      on E: Exception do
        MessageDlg('Fejl ved indlæsning', E.Message, mtError, [mbOK], 0);
    end;
  finally
    D.Free;
  end;
end;

procedure TMainForm.SaveClick(Sender: TObject);
begin
  if FProjectFile = '' then
    SaveAsClick(Sender)
  else
    try
      SaveProject(FProjectFile);
    except
      on E: Exception do
        MessageDlg('Fejl ved gem', E.Message, mtError, [mbOK], 0);
    end;
end;

procedure TMainForm.SaveAsClick(Sender: TObject);
var
  F: string;
begin
  if not AskSaveFile('Gem projekt', 'EE-Suite projekt (*.eeproj.json)|*.eeproj.json|JSON (*.json)|*.json',
    'eeproj.json', 'projekt.eeproj.json', F) then Exit;
  try
    SaveProject(F);
  except
    on E: Exception do
      MessageDlg('Fejl ved gem', E.Message, mtError, [mbOK], 0);
  end;
end;

{ ------------------------------------------------------------- eksport -- }

procedure TMainForm.ExportSpiceClick(Sender: TObject);
var
  M: TEEModuleFrame;
  N: TSpiceNetlist;
  F: string;
begin
  M := ActiveModule;
  if (M = nil) or not M.SupportsSpice then
  begin
    if FMod1.SupportsSpice then
    begin
      M := FMod1;
      SetStatus('Aktivt faneblad har ingen netliste – eksporterer Modul 1.');
    end
    else
    begin
      MessageDlg('SPICE', 'Der er intet gyldigt design at eksportere.', mtInformation, [mbOK], 0);
      Exit;
    end;
  end;
  if not AskSaveFile('Eksportér SPICE-netliste', 'SPICE netliste (*.cir)|*.cir|Alle filer|*',
    'cir', 'eesuite_' + M.ModuleID + '.cir', F) then Exit;
  N := TSpiceNetlist.Create(M.ModuleTitle);
  try
    M.BuildSpice(N);
    N.SaveToFile(F);
    SetStatus('SPICE-netliste gemt: ' + F);
  finally
    N.Free;
  end;
end;

function TMainForm.CollectBOM: TBOMList;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to High(FModules) do
    if FModules[i].SupportsBOM then
      FModules[i].BuildBOM(Result);
end;

procedure TMainForm.ExportBOMCSVClick(Sender: TObject);
var
  B: TBOMList;
  F: string;
begin
  B := CollectBOM;
  if Length(B) = 0 then
  begin
    MessageDlg('BOM', 'Ingen komponenter at eksportere.', mtInformation, [mbOK], 0);
    Exit;
  end;
  if not AskSaveFile('Eksportér BOM (CSV)', 'CSV (*.csv)|*.csv', 'csv', 'eesuite_bom.csv', F) then Exit;
  SaveTextFile(F, BOMToCSV(B, True));
  SetStatus(Format('BOM (CSV) gemt: %s – %d komponenter', [F, Length(B)]));
end;

procedure TMainForm.ExportBOMMDClick(Sender: TObject);
var
  B: TBOMList;
  F: string;
begin
  B := CollectBOM;
  if Length(B) = 0 then
  begin
    MessageDlg('BOM', 'Ingen komponenter at eksportere.', mtInformation, [mbOK], 0);
    Exit;
  end;
  if not AskSaveFile('Eksportér BOM (Markdown)', 'Markdown (*.md)|*.md', 'md', 'eesuite_bom.md', F) then Exit;
  SaveTextFile(F, BOMToMarkdown(B, EESuiteAppName + ' – Stykliste', True) + LineEnding +
    '## Pr. trin' + LineEnding + LineEnding +
    StringReplace(BOMToMarkdown(B, 'Detaljeret', False), '# Detaljeret', '', []));
  SetStatus(Format('BOM (Markdown) gemt: %s – %d komponenter', [F, Length(B)]));
end;

procedure TMainForm.ExportHeaderClick(Sender: TObject);
var
  H: TCHeaderWriter;
  F, Base: string;
  i: Integer;
begin
  if not AskSaveFile('Eksportér C99 header', 'C header (*.h)|*.h', 'h', 'eesuite_config.h', F) then Exit;
  Base := ChangeFileExt(ExtractFileName(F), '');
  H := TCHeaderWriter.Create(Base + '_H', EESuiteAppName + ' – konstanter og filterkoefficienter');
  try
    for i := 0 to High(FModules) do
      if FModules[i].SupportsCHeader then
        FModules[i].BuildCHeader(H);
    H.SaveToFile(F);
    SetStatus('C-header gemt: ' + F);
  finally
    H.Free;
  end;
end;

{ ------------------------------------------------------------- diverse -- }

procedure TMainForm.ExitClick(Sender: TObject);
begin
  Close;
end;

procedure TMainForm.ToolsClick(Sender: TObject);
begin
  FPages.ActivePage := TTabSheet(FTools.Parent);
end;

procedure TMainForm.AboutClick(Sender: TObject);
begin
  MessageDlg('Om ' + EESuiteAppName,
    EESuiteAppName + ' ' + EESuiteVersion + ' (' + EESuiteStage + ')' + LineEnding +
    'Hardware, Analog, RF & PCB Engineering Suite' + LineEnding + LineEnding +
    'Free Pascal / Lazarus (LCL, FCL, TAChart) – ingen tredjepartspakker.' + LineEnding +
    'Moduler:' + LineEnding +
    '  1  Op-amp & aktive filtre' + LineEnding +
    '  2  High-speed PCB & signalintegritet' + LineEnding +
    '  3  PDN & switch-mode-strømforsyninger' + LineEnding +
    '  4  EMC, EMI & ESD' + LineEnding +
    '  5  Højspænding & isolation' + LineEnding +
    '  6  RF, impedanstilpasning & link budget' + LineEnding +
    '  7  Mixed-signal / ADC-frontend' + LineEnding +
    '  8  Sensorer & signalkonditionering' + LineEnding +
    '  9  Diskrete halvledere, magnetik & tidskredsløb' + LineEnding +
    ' 10  Digitale interfaces, timing & logikniveauer' + LineEnding +
    ' 11  Batteri, energy harvesting & lavenergi-budget' + LineEnding +
    ' 12  Kontrolteori, PID & PLL' + LineEnding +
    'Værktøjer: 11 hurtigberegnere (enheder/AWG/dBm, dB, Y-Δ og dæmpningsled, spændings-' + LineEnding +
    '  og strømdeler, RC-attenuator, køling, batteri, RC/NE555, kabelfald, passive filtre)' + LineEnding + LineEnding +
    'Indtastning: ingeniørnotation 4k7, 2u2, 100n, 10M, 50m, 15p.' + LineEnding +
    'Brugermanual: Hjælp → Brugermanual eller F1.',
    mtInformation, [mbOK], 0);
end;

{ Brugermanualen åbnes ved kapitlet for den aktive fane (F1) }
procedure TMainForm.HelpClick(Sender: TObject);
begin
  ShowHelpManual(HelpSectionForPage(FPages.ActivePageIndex));
end;

procedure TMainForm.HelpTOCClick(Sender: TObject);
begin
  ShowHelpManual('toc');
end;

procedure TMainForm.SeriesChanged(Sender: TObject);
var
  i: Integer;
  S: TESeries;
begin
  S := TESeries(Max(0, cbSeries.ItemIndex));
  for i := 0 to High(FModules) do
    FModules[i].SetGlobalESeries(S);
  SetStatus('Global E-serie for modstande: ' + ESeriesNames[S]);
end;

procedure TMainForm.ApplyWorstCase;
var
  i: Integer;
begin
  btnWC.Hint := 'Fælles tolerancer, TK og temperaturområde (Ctrl+W):' + LineEnding +
    WCSettingsSummary(FWC);
  for i := 0 to High(FModules) do
    FModules[i].SetGlobalWorstCase(FWC);
end;

{ Dialog til de fælles worst-case-indstillinger (bygget i kode) }
procedure TMainForm.CompDBClick(Sender: TObject);
var
  M: TEEModuleFrame;
  Cat: TCompCategory;
begin
  { start i den kategori, der passer til det aktive modul }
  M := ActiveModule;
  Cat := ccOpAmp;
  if M = FMod9 then Cat := ccMOSFET
  else if M = FMod7 then Cat := ccADC
  else if M = FMod4 then Cat := ccTVS
  else if M = FMod11 then Cat := ccBattery;
  ShowCompDBManager(Cat);
end;

procedure TMainForm.ReportClick(Sender: TObject);
var
  Chosen: TModuleArray;
  All: TModuleArray;
  FN, Base, Dir: string;
  D: TSaveDialog;
  i: Integer;
begin
  All := Copy(FModules, 0, Length(FModules));
  if (FReportOpt.Title = '') or (FReportOpt.Title = 'Designrapport') then
  begin
    if FProjectFile <> '' then
      FReportOpt.Title := 'Designrapport – ' + StringReplace(ExtractFileName(FProjectFile),
        '.eeproj.json', '', [rfIgnoreCase])
    else
      FReportOpt.Title := 'Designrapport';
  end;
  if not ShowReportDialog(All, ActiveModule, FReportOpt, Chosen) then Exit;
  FReportOpt.ProjectFile := FProjectFile;
  FReportOpt.ESeriesName := ESeriesNames[TESeries(cbSeries.ItemIndex)];
  FReportOpt.WCSummary := StringReplace(WCSettingsSummary(FWC), LineEnding, '; ', [rfReplaceAll]);
  if FProjectFile <> '' then
  begin
    Dir := ExtractFilePath(FProjectFile);
    Base := ExtractFileName(FProjectFile);
    Base := StringReplace(Base, '.eeproj.json', '', [rfIgnoreCase]);
    Base := ChangeFileExt(Base, '');
  end
  else
  begin
    Dir := '';
    Base := 'EESuitePro';
  end;
  if Length(Chosen) = 1 then Base := Base + '_rapport_' + Chosen[0].ModuleID
  else Base := Base + '_rapport';
  D := TSaveDialog.Create(Self);
  try
    D.Title := 'Gem designrapport';
    D.Filter := 'HTML-rapport (*.html)|*.html|Alle filer|*';
    D.DefaultExt := 'html';
    D.FileName := Base + '.html';
    if Dir <> '' then D.InitialDir := Dir;
    D.Options := D.Options + [ofOverwritePrompt];
    if not D.Execute then Exit;
    FN := D.FileName;
  finally
    D.Free;
  end;
  Screen.Cursor := crHourGlass;
  try
    try
      SaveTextFile(FN, BuildReportHTML(Chosen, FReportOpt));
    except
      on E: Exception do
      begin
        Screen.Cursor := crDefault;
        MessageDlg('Designrapport', 'Rapporten kunne ikke gemmes: ' + E.Message, mtError, [mbOK], 0);
        Exit;
      end;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
  if Length(Chosen) = 1 then
    SetStatus('Designrapport for ' + Chosen[0].ModuleTitle + ' gemt: ' + FN)
  else
  begin
    i := Length(Chosen);
    SetStatus(Format('Designrapport for %d moduler gemt: %s', [i, FN]));
  end;
  if FReportOpt.OpenAfter then OpenDocument(FN);
end;

procedure TMainForm.WorstCaseClick(Sender: TObject);
var
  F: TForm;
  Col: TPanel;
  G: TGroupBox;
  edRT, edRTC, edCT, edCTC, edLT, edLTC, edVT, edRefT, edRefTC, edTMin, edTMax: TEngEdit;
  lblErr: TLabel;
  BP: TPanel;
  bOK, bCancel, bDef: TButton;
  S: TWCSettings;
  Msg: string;
  Done: Boolean;

  procedure Fill(const X: TWCSettings);
  begin
    edRT.SetValue(X.RTolPct); edRTC.SetValue(X.RTCppm);
    edCT.SetValue(X.CTolPct); edCTC.SetValue(X.CTCppm);
    edLT.SetValue(X.LTolPct); edLTC.SetValue(X.LTCppm);
    edVT.SetValue(X.VTolPct);
    edRefT.SetValue(X.RefTolPct); edRefTC.SetValue(X.RefTCppm);
    edTMin.SetValue(X.TMin); edTMax.SetValue(X.TMax);
  end;

  function Edit(AParent: TWinControl; const ACap, AUnit: string): TEngEdit;
  var
    j: Integer;
  begin
    Result := MakeEngEdit(AParent, ACap, AUnit, 0, nil);
    Result.Plain := True;
    { plads til "ppm/K" i enhedsfeltet }
    for j := 0 to Result.Parent.ControlCount - 1 do
      if (Result.Parent.Controls[j] is TLabel) and (Result.Parent.Controls[j].Align = alRight) then
        Result.Parent.Controls[j].Width := Px(64);
  end;

begin
  F := TForm.CreateNew(Self, 1);
  try
    F.Caption := 'Fælles worst-case-indstillinger';
    F.BorderStyle := bsDialog;
    F.Position := poMainFormCenter;
    F.Width := Px(520);
    F.Height := Px(650);
    BP := TPanel.Create(F);
    BP.Parent := F;
    BP.Align := alBottom;
    BP.Height := Px(44);
    BP.BevelOuter := bvNone;
    bCancel := TButton.Create(F);
    bCancel.Caption := 'Annullér';
    bCancel.ModalResult := mrCancel;
    bCancel.Cancel := True;
    bCancel.Width := Px(100);
    bCancel.Align := alRight;
    bCancel.BorderSpacing.Around := Px(6);
    bCancel.Parent := BP;
    bOK := TButton.Create(F);
    bOK.Caption := 'OK';
    bOK.ModalResult := mrOK;
    bOK.Default := True;
    bOK.Width := Px(100);
    bOK.Align := alRight;
    bOK.BorderSpacing.Around := Px(6);
    bOK.Parent := BP;
    bDef := TButton.Create(F);
    bDef.Caption := 'Standardværdier';
    bDef.ModalResult := mrRetry;
    bDef.AutoSize := True;
    bDef.Align := alLeft;
    bDef.BorderSpacing.Around := Px(6);
    bDef.Parent := BP;
    Col := TPanel.Create(F);
    Col.Parent := F;
    Col.Align := alClient;
    Col.BevelOuter := bvNone;
    Col.BorderSpacing.Around := Px(6);
    G := MakeGroup(Col, 'Modstande');
    edRT := Edit(G, 'Tolerance ±', '%');
    edRTC := Edit(G, 'TK ±', 'ppm/K');
    G := MakeGroup(Col, 'Kondensatorer');
    edCT := Edit(G, 'Tolerance ±', '%');
    edCTC := Edit(G, 'TK ±', 'ppm/K');
    G := MakeGroup(Col, 'Spoler');
    edLT := Edit(G, 'Tolerance ±', '%');
    edLTC := Edit(G, 'TK ±', 'ppm/K');
    G := MakeGroup(Col, 'Forsyning og referencer');
    edVT := Edit(G, 'Forsyning ±', '%');
    edRefT := Edit(G, 'Reference/tærskel ±', '%');
    edRefTC := Edit(G, 'Reference-TK ±', 'ppm/K');
    G := MakeGroup(Col, 'Omgivelsestemperatur');
    edTMin := Edit(G, 'T_min', '°C');
    edTMax := Edit(G, 'T_max', '°C');
    MakeInfoLabel(Col, 'Afvigelse ved T: d = tol + |TK|·|T - 25 °C|. Alle hjørner af ' +
      'tolerancerne gennemregnes ved T_min, 25 °C og T_max. Bruges af alle moduler og ' +
      'Værktøjer (se manualens afsnit 1.4). Komponent-specifikke felter (fx zenerens ' +
      'V_Z-tolerance) har forrang; moduler med egne tolerancefelter har afkrydsningen ' +
      '"Brug fælles worst-case-indstillinger".');
    lblErr := MakeInfoLabel(Col, '');
    lblErr.Font.Color := clRed;
    Fill(FWC);
    Done := False;
    repeat
      case F.ShowModal of
        mrRetry: Fill(DefaultWCSettings);
        mrOK:
          begin
            S.RTolPct := edRT.Value; S.RTCppm := edRTC.Value;
            S.CTolPct := edCT.Value; S.CTCppm := edCTC.Value;
            S.LTolPct := edLT.Value; S.LTCppm := edLTC.Value;
            S.VTolPct := edVT.Value;
            S.RefTolPct := edRefT.Value; S.RefTCppm := edRefTC.Value;
            S.TMin := edTMin.Value; S.TMax := edTMax.Value;
            if not (edRT.Valid and edRTC.Valid and edCT.Valid and edCTC.Valid and edLT.Valid and edLTC.Valid and edVT.Valid and
              edRefT.Valid and edRefTC.Valid and edTMin.Valid and edTMax.Valid) then
              lblErr.Caption := 'Et felt indeholder et ugyldigt tal (markeret med rødt).'
            else if ValidateWCSettings(S, Msg) then
            begin
              FWC := S;
              ApplyWorstCase;
              SetStatus('Worst-case: ' + WCSettingsSummary(FWC));
              Done := True;
            end
            else
              lblErr.Caption := Msg;
          end;
      else
        Done := True;
      end;
    until Done;
  finally
    F.Free;
  end;
end;

end.
