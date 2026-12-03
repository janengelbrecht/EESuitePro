{ ============================================================================
  EE-Suite Pro  -  uCore_CompDB.pas
  Komponentdatabase (Etape 17): op-amps, MOSFET'er, ADC'er, TVS-dioder,
  krystaller og batterier.

  * Hver kategori har en fast liste af felter (nøgle, tekst, enhed). Værdierne
    gemmes i samme enhed som det tilsvarende indtastningsfelt i modulerne,
    så en komponent kan sættes direkte ind (fx A_OL i dB, α i %/K, T i °C).
  * Ukendte værdier er NaN; de overskriver ikke modulets felter.
  * Indbyggede eksempler er skrivebeskyttede og ligger i koden. Egne
    komponenter gemmes i ee_components.json i brugerens konfigurationsmappe
    og kan eksporteres/importeres som JSON (fx til projektmappen).
  Ren beregnings-/dataenhed uden LCL.
  ============================================================================ }
unit uCore_CompDB;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, fpjson, jsonparser, uCore_UnitParser;

type
  TCompCategory = (ccOpAmp, ccMOSFET, ccADC, ccTVS, ccCrystal, ccBattery);

  TCompFieldKind = (cfNumber, cfInteger, cfBool, cfChoice);

  TCompField = record
    Key: string;
    Caption: string;
    UnitStr: string;
    Kind: TCompFieldKind;
    Choices: string;       { '|'-separeret (cfChoice) }
    Summary: Boolean;      { vises som kolonne i listen }
  end;
  TCompFieldArray = array of TCompField;

  TCompPart = record
    Cat: TCompCategory;
    Name: string;
    Maker: string;
    Note: string;
    Builtin: Boolean;
    V: array of Double;    { pr. felt i CompFields(Cat); NaN = ukendt }
  end;
  TCompPartArray = array of TCompPart;
  TIntArray = array of Integer;

const
  CompCategoryNames: array[TCompCategory] of string = (
    'Op-amps', 'MOSFET''er', 'ADC''er', 'TVS-dioder', 'Krystaller', 'Batterier');
  CompCategorySingular: array[TCompCategory] of string = (
    'op-amp', 'MOSFET', 'ADC', 'TVS-diode', 'krystal', 'batteri');
  CompCategoryIDs: array[TCompCategory] of string = (
    'opamp', 'mosfet', 'adc', 'tvs', 'crystal', 'battery');
  { Kemi-valg i samme rækkefølge som TChemistry i uEngine_Mod11_Battery }
  CompBatteryChemistries = 'Li-ion / Li-polymer|LiFePO4|Li-SOCl2 (primær)|NiMH|Alkaline (primær)';

function CompFields(Cat: TCompCategory): TCompFieldArray;
function CompFieldIndex(Cat: TCompCategory; const Key: string): Integer;
function CompCategoryFromID(const ID: string; out Cat: TCompCategory): Boolean;
function NewPart(Cat: TCompCategory): TCompPart;
function PartGet(const P: TCompPart; const Key: string): Double;
procedure PartSet(var P: TCompPart; const Key: string; const V: Double);
{ True for enheder, der vises som almindelige tal uden SI-præfiks (dB, °C, %/K ...) }
function IsPlainUnit(const U: string): Boolean;
function PartValueText(const P: TCompPart; FieldIdx: Integer): string;
{ kort beskrivelse med de vigtigste felter (Summary) }
function PartSummary(const P: TCompPart): string;
function PartCopy(const P: TCompPart): TCompPart;
function PartToJSON(const P: TCompPart): TJSONObject;
function PartFromJSON(O: TJSONObject; out P: TCompPart; out Err: string): Boolean;
{ True hvis delen er brugbar: navn og mindst ét kendt tal }
function PartValid(const P: TCompPart; out Err: string): Boolean;

type
  TCompDB = class
  private
    FParts: TCompPartArray;
    FFileName: string;
    FLoadError: string;
    procedure AddBuiltin(Cat: TCompCategory; const AName, AMaker, ANote: string;
      const Vals: array of Double);
    procedure LoadBuiltins;
  public
    constructor Create(const AFileName: string);
    { indlæser egne dele fra FileName (manglende fil = ingen egne dele) }
    procedure LoadUser;
    procedure SaveUser;
    function Count: Integer;
    function Part(Index: Integer): TCompPart;
    function IndexOf(Cat: TCompCategory; const AName: string): Integer;
    { indeks for kategorien, filtreret på tekst (navn, producent, note), sorteret efter navn }
    function Filter(Cat: TCompCategory; const Text: string): TIntArray;
    function CountOf(Cat: TCompCategory; UserOnly: Boolean): Integer;
    { tilføjer eller erstatter en egen del med samme kategori og navn.
      Et navn, der allerede bruges af en indbygget del, giver en undtagelse. }
    function AddOrReplace(const P: TCompPart): Integer;
    procedure Delete(Index: Integer);
    { eksporterer (egne eller alle) dele; returnerer antal }
    function ExportToFile(const AFileName: string; OnlyUser: Boolean): Integer;
    { importerer dele fra en JSON-fil; indbyggede navne springes over }
    procedure ImportFromFile(const AFileName: string; out Added, Replaced, Skipped: Integer);
    property FileName: string read FFileName;
    property LoadError: string read FLoadError;
  end;

function DefaultCompDBFile: string;
{ global database (oprettes og indlæses ved første kald) }
function CompDB: TCompDB;
{ til test: brug en anden fil (frigiver en eksisterende global database) }
procedure SetCompDBFile(const AFileName: string);

implementation

var
  GDB: TCompDB = nil;
  GDBFile: string = '';

function F(const AKey, ACaption, AUnit: string; ASummary: Boolean = False;
  AKind: TCompFieldKind = cfNumber; const AChoices: string = ''): TCompField;
begin
  Result.Key := AKey;
  Result.Caption := ACaption;
  Result.UnitStr := AUnit;
  Result.Kind := AKind;
  Result.Choices := AChoices;
  Result.Summary := ASummary;
end;

function CompFields(Cat: TCompCategory): TCompFieldArray;
begin
  case Cat of
    ccOpAmp:
      Result := [
        F('gbw', 'GBW', 'Hz', True),
        F('aol', 'A_OL (DC)', 'dB'),
        F('sr', 'Slew rate', 'V/s', True),
        F('en', 'Spændingsstøj e_n', 'V/√Hz', True),
        F('in', 'Strømstøj i_n', 'A/√Hz'),
        F('fcen', '1/f-hjørne for e_n', 'Hz'),
        F('fcin', '1/f-hjørne for i_n', 'Hz'),
        F('vsmin', 'Forsyning min (V+ − V−)', 'V', True),
        F('vsmax', 'Forsyning max (V+ − V−)', 'V', True),
        F('ohlo', 'Ud: afstand til V−', 'V'),
        F('ohhi', 'Ud: afstand til V+', 'V'),
        F('cmlo', 'CM: afstand til V−', 'V'),
        F('cmhi', 'CM: afstand til V+', 'V'),
        F('vos', 'Offset V_os', 'V'),
        F('iq', 'Hvilestrøm pr. forstærker', 'A')];
    ccMOSFET:
      Result := [
        F('vds', 'V_DS max', 'V', True),
        F('id', 'I_D (25 °C)', 'A', True),
        F('rds', 'R_DS(on) ved 25 °C', 'Ω', True),
        F('vgsr', 'V_GS for R_DS(on)', 'V'),
        F('vth', 'V_GS(th)', 'V'),
        F('vgp', 'Miller-plateau V_gp', 'V'),
        F('qg', 'Q_g (total)', 'C', True),
        F('vgsq', 'V_GS for Q_g', 'V'),
        F('qgs', 'Q_gs', 'C'),
        F('qgd', 'Q_gd', 'C'),
        F('rgi', 'R_g,int', 'Ω'),
        F('coss', 'C_oss', 'F'),
        F('alpha', 'R_DS(on)-TK α', '%/K'),
        F('rthjc', 'R_thJC', 'K/W'),
        F('tjmax', 'T_J,max', '°C')];
    ccADC:
      Result := [
        F('bits', 'Opløsning N', 'bit', True, cfInteger),
        F('vfs', 'Fuld skala V_FS (p-p)', 'V', True),
        F('fs', 'Samplerate f_s (maks.)', 'Hz', True),
        F('inl', 'INL (maks.)', 'LSB'),
        F('dnl', 'DNL (maks.)', 'LSB'),
        F('sfdr', 'SFDR', 'dBc'),
        F('fk', 'SFDR-knæk f_k', 'Hz'),
        F('snr', 'SNR', 'dB', True),
        F('csh', 'C_SH (sample/hold)', 'F'),
        F('rsw', 'R_switch (R_on)', 'Ω')];
    ccTVS:
      Result := [
        F('vrwm', 'V_RWM (standoff)', 'V', True),
        F('vbr', 'V_BR (min.)', 'V', True),
        F('vc', 'V_C ved I_pp', 'V', True),
        F('ipp', 'I_pp', 'A'),
        F('rdyn', 'R_dyn (dynamisk)', 'Ω'),
        F('ctvs', 'Kapacitans C_TVS', 'F', True),
        F('bidir', 'Bidirektionel', '', False, cfBool)];
    ccCrystal:
      Result := [
        F('f', 'Frekvens', 'Hz', True),
        F('cl', 'Specificeret C_L', 'F', True),
        F('c0', 'Shunt-kapacitet C0', 'F'),
        F('cm', 'Motional C1 (C_m)', 'F'),
        F('esr', 'ESR (maks.)', 'Ω', True),
        F('dl', 'Maks. drive level', 'W'),
        F('tol', 'Tolerance (25 °C)', 'ppm'),
        F('stab', 'Temperaturstabilitet', 'ppm')];
    ccBattery:
      Result := [
        F('chem', 'Kemi', '', True, cfChoice, CompBatteryChemistries),
        F('vnom', 'Nominel spænding', 'V', True),
        F('cap', 'Kapacitet', 'Ah', True),
        F('rint', 'Indre modstand R_int', 'Ω', True),
        F('vmax', 'Ladespænding / maks.', 'V'),
        F('vcut', 'Afbrydespænding', 'V'),
        F('imax', 'Maks. kontinuerlig strøm', 'A'),
        F('self', 'Selvafladning ved 20 °C', '%/md.')];
  end;
end;

function CompFieldIndex(Cat: TCompCategory; const Key: string): Integer;
var
  A: TCompFieldArray;
  i: Integer;
begin
  A := CompFields(Cat);
  for i := 0 to High(A) do
    if A[i].Key = Key then Exit(i);
  Result := -1;
end;

function CompCategoryFromID(const ID: string; out Cat: TCompCategory): Boolean;
var
  C: TCompCategory;
begin
  for C := Low(TCompCategory) to High(TCompCategory) do
    if SameText(CompCategoryIDs[C], ID) then
    begin
      Cat := C;
      Exit(True);
    end;
  Cat := ccOpAmp;
  Result := False;
end;

function NewPart(Cat: TCompCategory): TCompPart;
var
  i: Integer;
begin
  Result.Cat := Cat;
  Result.Name := '';
  Result.Maker := '';
  Result.Note := '';
  Result.Builtin := False;
  SetLength(Result.V, Length(CompFields(Cat)));
  for i := 0 to High(Result.V) do Result.V[i] := NaN;
end;

function PartCopy(const P: TCompPart): TCompPart;
begin
  Result := P;
  Result.V := Copy(P.V, 0, Length(P.V));
end;

function PartGet(const P: TCompPart; const Key: string): Double;
var
  k: Integer;
begin
  k := CompFieldIndex(P.Cat, Key);
  if (k < 0) or (k > High(P.V)) then Exit(NaN);
  Result := P.V[k];
end;

procedure PartSet(var P: TCompPart; const Key: string; const V: Double);
var
  k: Integer;
begin
  k := CompFieldIndex(P.Cat, Key);
  if k < 0 then raise Exception.CreateFmt('Ukendt felt "%s"', [Key]);
  if Length(P.V) <> Length(CompFields(P.Cat)) then SetLength(P.V, Length(CompFields(P.Cat)));
  P.V[k] := V;
end;

function ChoiceText(const Choices: string; Index: Integer): string;
var
  SL: TStringList;
begin
  SL := TStringList.Create;
  try
    SL.Delimiter := '|';
    SL.StrictDelimiter := True;
    SL.DelimitedText := Choices;
    if (Index >= 0) and (Index < SL.Count) then Result := SL[Index]
    else Result := IntToStr(Index);
  finally
    SL.Free;
  end;
end;

function IsPlainUnit(const U: string): Boolean;
begin
  Result := (U = 'dB') or (U = 'dBc') or (U = '°C') or (U = '%/K') or (U = 'ppm') or
    (U = 'LSB') or (U = '%/md.') or (U = 'Ah') or (U = 'K/W') or (U = 'bit') or (U = '');
end;

function PartValueText(const P: TCompPart; FieldIdx: Integer): string;
var
  A: TCompFieldArray;
  V: Double;
begin
  A := CompFields(P.Cat);
  if (FieldIdx < 0) or (FieldIdx > High(A)) or (FieldIdx > High(P.V)) then Exit('');
  V := P.V[FieldIdx];
  if IsNan(V) then Exit('–');
  case A[FieldIdx].Kind of
    cfInteger: Result := IntToStr(Round(V)) + ' ' + A[FieldIdx].UnitStr;
    cfBool: if V <> 0 then Result := 'Ja' else Result := 'Nej';
    cfChoice: Result := ChoiceText(A[FieldIdx].Choices, Round(V));
  else
    if A[FieldIdx].UnitStr = 'V/s' then
      Result := FloatToStrDot(V * 1e-6, 4) + ' V/µs'
    else if IsPlainUnit(A[FieldIdx].UnitStr) then
      Result := FloatToStrDot(V, 4) + ' ' + A[FieldIdx].UnitStr
    else
      Result := FormatEng(V, A[FieldIdx].UnitStr, 5);
  end;
  Result := Trim(Result);
end;

function PartSummary(const P: TCompPart): string;
var
  A: TCompFieldArray;
  i: Integer;
begin
  Result := '';
  A := CompFields(P.Cat);
  for i := 0 to High(A) do
    if A[i].Summary and (i <= High(P.V)) and not IsNan(P.V[i]) then
    begin
      if Result <> '' then Result := Result + ', ';
      Result := Result + A[i].Caption + ' ' + PartValueText(P, i);
    end;
end;

function PartValid(const P: TCompPart; out Err: string): Boolean;
var
  i: Integer;
begin
  Err := '';
  if Trim(P.Name) = '' then
  begin
    Err := 'Komponenten skal have et navn.';
    Exit(False);
  end;
  for i := 0 to High(P.V) do
    if not IsNan(P.V[i]) then Exit(True);
  Err := 'Mindst én værdi skal være udfyldt.';
  Result := False;
end;

function PartToJSON(const P: TCompPart): TJSONObject;
var
  A: TCompFieldArray;
  Vals: TJSONObject;
  i: Integer;
begin
  A := CompFields(P.Cat);
  Result := TJSONObject.Create;
  Result.Add('category', CompCategoryIDs[P.Cat]);
  Result.Add('name', P.Name);
  Result.Add('maker', P.Maker);
  Result.Add('note', P.Note);
  Vals := TJSONObject.Create;
  for i := 0 to High(A) do
    if (i <= High(P.V)) and not IsNan(P.V[i]) and not IsInfinite(P.V[i]) then
      Vals.Add(A[i].Key, P.V[i]);
  Result.Add('values', Vals);
end;

function PartFromJSON(O: TJSONObject; out P: TCompPart; out Err: string): Boolean;
var
  Cat: TCompCategory;
  Vals: TJSONObject;
  A: TCompFieldArray;
  D: TJSONData;
  i: Integer;
begin
  Result := False;
  Err := '';
  P := NewPart(ccOpAmp);
  if O = nil then
  begin
    Err := 'Tomt element';
    Exit;
  end;
  if not CompCategoryFromID(O.Get('category', ''), Cat) then
  begin
    Err := 'Ukendt kategori "' + O.Get('category', '') + '"';
    Exit;
  end;
  P := NewPart(Cat);
  P.Name := Trim(O.Get('name', ''));
  P.Maker := O.Get('maker', '');
  P.Note := O.Get('note', '');
  A := CompFields(Cat);
  D := O.Find('values');
  if (D <> nil) and (D.JSONType = jtObject) then
  begin
    Vals := TJSONObject(D);
    for i := 0 to High(A) do
    begin
      D := Vals.Find(A[i].Key);
      if (D <> nil) and (D.JSONType = jtNumber) then
        P.V[i] := D.AsFloat;
    end;
  end;
  Result := PartValid(P, Err);
end;

{ ============================================================ database }

constructor TCompDB.Create(const AFileName: string);
begin
  inherited Create;
  FFileName := AFileName;
  LoadBuiltins;
end;

procedure TCompDB.AddBuiltin(Cat: TCompCategory; const AName, AMaker, ANote: string;
  const Vals: array of Double);
var
  P: TCompPart;
  i: Integer;
begin
  P := NewPart(Cat);
  if Length(Vals) <> Length(P.V) then
    raise Exception.CreateFmt('Indbygget del %s: %d værdier, forventet %d',
      [AName, Length(Vals), Length(P.V)]);
  P.Name := AName;
  P.Maker := AMaker;
  P.Note := ANote;
  P.Builtin := True;
  for i := 0 to High(Vals) do P.V[i] := Vals[i];
  SetLength(FParts, Length(FParts) + 1);
  FParts[High(FParts)] := P;
end;

procedure TCompDB.LoadBuiltins;
var
  X: Double;   { ukendt værdi }
begin
  X := NaN;
  { ---------------------------------------------------------- op-amps
    gbw, aol, sr, en, in, fcen, fcin, vsmin, vsmax, ohlo, ohhi, cmlo, cmhi, vos, iq }
  AddBuiltin(ccOpAmp, 'TL072', 'Texas Instruments',
    'JFET-indgang, klassisk. CM-området når ikke V−. Typiske værdier ved ±15 V.',
    [3e6, 106, 13e6, 18e-9, 0.01e-12, X, X, 10, 36, 1.5, 1.5, 3, 0, 3e-3, 1.4e-3]);
  AddBuiltin(ccOpAmp, 'NE5532', 'Texas Instruments',
    'Lavstøjs bipolar audio-op-amp. Typiske værdier ved ±15 V.',
    [10e6, 100, 9e6, 5e-9, 0.7e-12, X, X, 10, 44, 2, 2, 2, 2, 0.5e-3, 4e-3]);
  AddBuiltin(ccOpAmp, 'LM358', 'Texas Instruments',
    'Single supply, CM og udgang når ned til V−, ikke V+.',
    [0.7e6, 100, 0.3e6, 40e-9, X, X, X, 3, 32, 0.02, 1.5, 0, 2, 2e-3, 0.35e-3]);
  AddBuiltin(ccOpAmp, 'MCP6002', 'Microchip',
    'CMOS rail-to-rail ind/ud, 1,8–6 V.',
    [1e6, 112, 0.6e6, 28e-9, 0.6e-15, X, X, 1.8, 6, 0.025, 0.025, 0, 0, 4.5e-3, 100e-6]);
  AddBuiltin(ccOpAmp, 'OPA2134', 'Texas Instruments',
    'FET-indgang, audio. Typiske værdier ved ±15 V.',
    [8e6, 120, 20e6, 8e-9, 3e-15, X, X, 5, 36, 1, 1, 2.5, 2.5, 0.5e-3, 4e-3]);
  AddBuiltin(ccOpAmp, 'OPA1612', 'Texas Instruments',
    'Meget lav støj, bipolar indgang. Typiske værdier ved ±15 V.',
    [40e6, 130, 27e6, 1.1e-9, 1.7e-12, X, X, 4.5, 36, 0.8, 0.8, 2, 2, 0.1e-3, 3.6e-3]);
  AddBuiltin(ccOpAmp, 'OPA333', 'Texas Instruments',
    'Zero-drift (chopper), rail-to-rail, ingen 1/f-støj. V_os er maks.',
    [350e3, 130, 0.16e6, 55e-9, 100e-15, 0, 0, 1.8, 5.5, 0.03, 0.03, 0, 0, 10e-6, 17e-6]);
  AddBuiltin(ccOpAmp, 'LT1028', 'Analog Devices',
    'Ultralav spændingsstøj; stor strømstøj, så brug lave kildeimpedanser.',
    [75e6, 140, 11e6, 0.85e-9, 1e-12, 3.5, 250, 8, 44, 2, 2, 2, 2, 10e-6, 7.4e-3]);
  AddBuiltin(ccOpAmp, 'TLV9062', 'Texas Instruments',
    'CMOS rail-to-rail, 1,8–5,5 V, 10 MHz.',
    [10e6, 115, 6.5e6, 10e-9, X, X, X, 1.8, 5.5, 0.02, 0.02, 0, 0, 0.3e-3, 0.54e-3]);
  AddBuiltin(ccOpAmp, 'AD8628', 'Analog Devices',
    'Zero-drift, rail-to-rail, 2,7–5,5 V. V_os er maks.',
    [2.5e6, 145, 1e6, 22e-9, 5e-15, 0, 0, 2.7, 5.5, 0.01, 0.01, 0, 0, 5e-6, 0.85e-3]);

  { --------------------------------------------------------- MOSFET'er
    vds, id, rds, vgsr, vth, vgp, qg, vgsq, qgs, qgd, rgi, coss, alpha, rthjc, tjmax }
  AddBuiltin(ccMOSFET, 'IRLZ44N', 'Infineon (IR)',
    'Logic level, TO-220. Q-værdier er databladets maks.; V_gp aflæst af gate-ladningskurven.',
    [55, 47, 0.022, 10, 1.5, 3.0, 48e-9, 5, 8.6e-9, 25e-9, X, 400e-12, 0.6, 1.4, 175]);
  AddBuiltin(ccMOSFET, 'IRFZ44N', 'Infineon (IR)',
    'TO-220. Q-værdier er databladets maks.; V_gp aflæst af gate-ladningskurven.',
    [55, 49, 0.0175, 10, 3, 5.0, 63e-9, 10, 14e-9, 23e-9, X, 360e-12, 0.6, 1.5, 175]);
  AddBuiltin(ccMOSFET, 'IRF540N', 'Infineon (IR)',
    'TO-220. Q-værdier er databladets maks.; V_gp aflæst af gate-ladningskurven.',
    [100, 33, 0.044, 10, 3, 5.5, 71e-9, 10, 14e-9, 21e-9, X, 250e-12, 0.7, 1.15, 175]);
  AddBuiltin(ccMOSFET, 'IRF530N', 'Infineon (IR)',
    'TO-220. Q-værdier er databladets maks.; V_gp aflæst af gate-ladningskurven.',
    [100, 17, 0.09, 10, 3, 5.5, 37e-9, 10, 7.2e-9, 11e-9, X, 130e-12, 0.7, 2.15, 175]);
  AddBuiltin(ccMOSFET, 'IRF3205', 'Infineon (IR)',
    'TO-220, stor strøm. Q-værdier er databladets maks.; V_gp aflæst af gate-ladningskurven.',
    [55, 110, 0.008, 10, 3, 5.0, 146e-9, 10, 35e-9, 54e-9, X, 781e-12, 0.6, 0.75, 175]);
  AddBuiltin(ccMOSFET, 'IRF740', 'Vishay',
    'Højspænding, TO-220. Q-værdier er databladets maks.',
    [400, 10, 0.55, 10, 3, 5.5, 63e-9, 10, 9e-9, 32e-9, X, 330e-12, 0.9, 1.0, 150]);
  AddBuiltin(ccMOSFET, 'IRFP460', 'Vishay',
    'Højspænding, TO-247. Q-værdier er databladets maks.',
    [500, 20, 0.27, 10, 3, 6.0, 210e-9, 10, 29e-9, 110e-9, X, 480e-12, 0.9, 0.45, 150]);

  { ---------------------------------------------------------- ADC'er
    bits, vfs, fs, inl, dnl, sfdr, fk, snr, csh, rsw }
  AddBuiltin(ccADC, 'MCP3008', 'Microchip',
    '10 bit SAR, 8 kanaler, SPI. f_s ved 5 V; V_FS = V_ref = 5 V.',
    [10, 5, 200e3, 1, 1, X, X, X, 20e-12, 1e3]);
  AddBuiltin(ccADC, 'MCP3208', 'Microchip',
    '12 bit SAR, 8 kanaler, SPI. f_s ved 5 V; INL for B-grade.',
    [12, 5, 100e3, 1, 1, X, X, X, 20e-12, 1e3]);
  AddBuiltin(ccADC, 'ADS1115', 'Texas Instruments',
    '16 bit delta-sigma, I²C. V_FS ved PGA ±2,048 V. Ingen synlig S/H (indbygget filter).',
    [16, 4.096, 860, 1, X, X, X, X, X, X]);
  AddBuiltin(ccADC, 'ADS1256', 'Texas Instruments',
    '24 bit delta-sigma. V_FS ±2·V_ref med V_ref = 2,5 V og PGA 1.',
    [24, 10, 30e3, X, X, X, X, X, X, X]);
  AddBuiltin(ccADC, 'STM32F4 (intern ADC)', 'STMicroelectronics',
    '12 bit SAR i MCU. R_ADC og INL/DNL er databladets maks.; C_ADC typisk.',
    [12, 3.3, 2.4e6, 3, 2, X, X, X, 4e-12, 6e3]);
  AddBuiltin(ccADC, 'ATmega328P (intern ADC)', 'Microchip',
    '10 bit SAR i MCU. Fuld opløsning ved ADC-ur ≤ 200 kHz; R er øvre grænse (1–100 kΩ).',
    [10, 5, 15e3, 0.5, 0.25, X, X, X, 14e-12, 100e3]);

  { ------------------------------------------------------- TVS-dioder
    vrwm, vbr, vc, ipp, rdyn, ctvs, bidir.  R_dyn = (V_C − V_BR)/I_pp (10/1000 µs);
    C er omtrentlig ved 0 V. }
  AddBuiltin(ccTVS, 'SMAJ5.0A', 'Littelfuse', '400 W (10/1000 µs), SMA. C omtrentlig.',
    [5, 6.4, 9.2, 43.5, 0.064, 2.5e-9, 0]);
  AddBuiltin(ccTVS, 'SMAJ12A', 'Littelfuse', '400 W (10/1000 µs), SMA. C omtrentlig.',
    [12, 13.3, 19.9, 20.1, 0.33, 1.0e-9, 0]);
  AddBuiltin(ccTVS, 'SMAJ24A', 'Littelfuse', '400 W (10/1000 µs), SMA. C omtrentlig.',
    [24, 26.7, 38.9, 10.3, 1.18, 0.5e-9, 0]);
  AddBuiltin(ccTVS, 'SMBJ5.0A', 'Littelfuse', '600 W (10/1000 µs), SMB. C omtrentlig.',
    [5, 6.4, 9.2, 65.2, 0.043, 4e-9, 0]);
  AddBuiltin(ccTVS, 'SMBJ12A', 'Littelfuse', '600 W (10/1000 µs), SMB. C omtrentlig.',
    [12, 13.3, 19.9, 30.2, 0.22, 1.5e-9, 0]);
  AddBuiltin(ccTVS, 'SMBJ24A', 'Littelfuse', '600 W (10/1000 µs), SMB. C omtrentlig.',
    [24, 26.7, 38.9, 15.4, 0.79, 0.7e-9, 0]);
  AddBuiltin(ccTVS, 'SMBJ15CA', 'Littelfuse', '600 W (10/1000 µs), SMB, bidirektionel. C omtrentlig.',
    [15, 16.7, 24.4, 24.6, 0.31, 1.0e-9, 1]);

  { ------------------------------------------------------- krystaller
    f, cl, c0, cm, esr, dl, tol, stab.  Generiske typiske værdier. }
  AddBuiltin(ccCrystal, '32,768 kHz stemmegaffel, C_L 12,5 pF', 'Generisk',
    'Typisk urkrystal. Kontrollér MCU''ens g_m-krav (lav-effekt-oscillatorer er svage).',
    [32768, 12.5e-12, 1.3e-12, 3e-15, 70e3, 1e-6, 20, X]);
  AddBuiltin(ccCrystal, '32,768 kHz stemmegaffel, C_L 6 pF', 'Generisk',
    'Lav C_L til lav-effekt-RTC.',
    [32768, 6e-12, 1.0e-12, 2.5e-15, 70e3, 0.5e-6, 20, X]);
  AddBuiltin(ccCrystal, '8 MHz HC-49/S, C_L 18 pF', 'Generisk',
    'Typisk gennemhulskrystal.',
    [8e6, 18e-12, 5e-12, 15e-15, 80, 100e-6, 30, 30]);
  AddBuiltin(ccCrystal, '16 MHz 3225, C_L 12 pF', 'Generisk',
    'Typisk SMD-krystal til MCU.',
    [16e6, 12e-12, 3e-12, 6e-15, 60, 100e-6, 20, 20]);
  AddBuiltin(ccCrystal, '25 MHz 3225, C_L 18 pF', 'Generisk',
    'Typisk krystal til Ethernet-PHY.',
    [25e6, 18e-12, 3e-12, 6e-15, 40, 100e-6, 20, 20]);
  AddBuiltin(ccCrystal, '24 MHz 2016, C_L 8 pF', 'Generisk',
    'Lille SMD-krystal; lav drive level.',
    [24e6, 8e-12, 1.5e-12, 3e-15, 80, 100e-6, 10, 10]);

  { --------------------------------------------------------- batterier
    chem, vnom, cap, rint, vmax, vcut, imax, self }
  AddBuiltin(ccBattery, '18650 Li-ion 3,0 Ah', 'Generisk',
    'Cylindrisk celle; R_int ved stuetemperatur (DC, ny celle).',
    [0, 3.6, 3.0, 0.04, 4.2, 2.5, 10, 2]);
  AddBuiltin(ccBattery, 'Li-polymer 1000 mAh', 'Generisk',
    'Pouch-celle med beskyttelseskreds; maks. strøm ca. 2C.',
    [0, 3.7, 1.0, 0.1, 4.2, 3.0, 2, 2]);
  AddBuiltin(ccBattery, 'LiFePO4 26650 2,5 Ah', 'Generisk',
    'Høj strømevne, flad afladekurve.',
    [1, 3.2, 2.5, 0.015, 3.65, 2.5, 30, 2]);
  AddBuiltin(ccBattery, 'Li-SOCl2 AA bobbin 2,4 Ah', 'Generisk',
    'Primærcelle med meget lav selvafladning, men høj R_int: kan ikke levere radiopulser alene.',
    [2, 3.6, 2.4, 20, 3.67, 2.0, 0.1, 0.08]);
  AddBuiltin(ccBattery, 'NiMH AA LSD 2,0 Ah', 'Generisk',
    'Lav selvafladning (LSD).',
    [3, 1.2, 2.0, 0.03, 1.45, 1.0, 4, 1.3]);
  AddBuiltin(ccBattery, 'Alkaline AA', 'Generisk',
    'Kapaciteten falder kraftigt ved høj strøm og kulde.',
    [4, 1.5, 2.5, 0.2, 1.6, 0.9, 1, 0.2]);
end;

function TCompDB.Count: Integer;
begin
  Result := Length(FParts);
end;

function TCompDB.Part(Index: Integer): TCompPart;
begin
  if (Index < 0) or (Index > High(FParts)) then
    raise Exception.CreateFmt('Komponentindeks %d uden for området', [Index]);
  Result := PartCopy(FParts[Index]);
end;

function TCompDB.IndexOf(Cat: TCompCategory; const AName: string): Integer;
var
  i: Integer;
begin
  for i := 0 to High(FParts) do
    if (FParts[i].Cat = Cat) and SameText(Trim(FParts[i].Name), Trim(AName)) then Exit(i);
  Result := -1;
end;

function TCompDB.CountOf(Cat: TCompCategory; UserOnly: Boolean): Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to High(FParts) do
    if (FParts[i].Cat = Cat) and not (UserOnly and FParts[i].Builtin) then Inc(Result);
end;

function TCompDB.Filter(Cat: TCompCategory; const Text: string): TIntArray;
var
  i, j, t: Integer;
  T0: string;
begin
  Result := nil;
  T0 := LowerCase(Trim(Text));
  for i := 0 to High(FParts) do
    if (FParts[i].Cat = Cat) and ((T0 = '') or
      (Pos(T0, LowerCase(FParts[i].Name)) > 0) or (Pos(T0, LowerCase(FParts[i].Maker)) > 0) or
      (Pos(T0, LowerCase(FParts[i].Note)) > 0)) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := i;
    end;
  { indsættelsessortering efter navn (små lister) }
  for i := 1 to High(Result) do
  begin
    t := Result[i];
    j := i - 1;
    while (j >= 0) and (CompareText(FParts[Result[j]].Name, FParts[t].Name) > 0) do
    begin
      Result[j + 1] := Result[j];
      Dec(j);
    end;
    Result[j + 1] := t;
  end;
end;

function TCompDB.AddOrReplace(const P: TCompPart): Integer;
var
  Err: string;
  Q: TCompPart;
begin
  if not PartValid(P, Err) then raise Exception.Create(Err);
  Q := PartCopy(P);
  Q.Name := Trim(Q.Name);
  Q.Builtin := False;
  if Length(Q.V) <> Length(CompFields(Q.Cat)) then SetLength(Q.V, Length(CompFields(Q.Cat)));
  Result := IndexOf(Q.Cat, Q.Name);
  if Result >= 0 then
  begin
    if FParts[Result].Builtin then
      raise Exception.CreateFmt('"%s" er en indbygget komponent. Vælg et andet navn.', [Q.Name]);
    FParts[Result] := Q;
  end
  else
  begin
    SetLength(FParts, Length(FParts) + 1);
    Result := High(FParts);
    FParts[Result] := Q;
  end;
end;

procedure TCompDB.Delete(Index: Integer);
var
  i: Integer;
begin
  if (Index < 0) or (Index > High(FParts)) then Exit;
  if FParts[Index].Builtin then
    raise Exception.Create('Indbyggede komponenter kan ikke slettes.');
  for i := Index to High(FParts) - 1 do FParts[i] := FParts[i + 1];
  SetLength(FParts, Length(FParts) - 1);
end;

function BuildFileJSON(const Parts: TCompPartArray; OnlyUser: Boolean; out N: Integer): TJSONObject;
var
  Arr: TJSONArray;
  i: Integer;
begin
  Result := TJSONObject.Create;
  Result.Add('format', 'EE-Suite Pro komponentdatabase');
  Result.Add('version', 1);
  Arr := TJSONArray.Create;
  N := 0;
  for i := 0 to High(Parts) do
    if not (OnlyUser and Parts[i].Builtin) then
    begin
      Arr.Add(PartToJSON(Parts[i]));
      Inc(N);
    end;
  Result.Add('parts', Arr);
end;

procedure WriteUTF8(const AFileName, S: string);
var
  FS: TFileStream;
begin
  ForceDirectories(ExtractFileDir(ExpandFileName(AFileName)));
  FS := TFileStream.Create(AFileName, fmCreate);
  try
    if S <> '' then FS.WriteBuffer(S[1], Length(S));
  finally
    FS.Free;
  end;
end;

function ReadUTF8(const AFileName: string): string;
var
  FS: TFileStream;
begin
  FS := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  try
    SetLength(Result, FS.Size);
    if FS.Size > 0 then FS.ReadBuffer(Result[1], FS.Size);
  finally
    FS.Free;
  end;
end;

procedure TCompDB.SaveUser;
var
  O: TJSONObject;
  N: Integer;
begin
  if FFileName = '' then Exit;
  O := BuildFileJSON(FParts, True, N);
  try
    WriteUTF8(FFileName, O.FormatJSON);
  finally
    O.Free;
  end;
end;

function TCompDB.ExportToFile(const AFileName: string; OnlyUser: Boolean): Integer;
var
  O: TJSONObject;
begin
  O := BuildFileJSON(FParts, OnlyUser, Result);
  try
    WriteUTF8(AFileName, O.FormatJSON);
  finally
    O.Free;
  end;
end;

{ læser alle dele i en fil; fejlbehæftede elementer tælles i Skipped }
function ReadPartsFile(const AFileName: string; out Skipped: Integer): TCompPartArray;
var
  D, E: TJSONData;
  Arr: TJSONArray;
  P: TCompPart;
  Err: string;
  i: Integer;
begin
  Result := nil;
  Skipped := 0;
  D := GetJSON(ReadUTF8(AFileName));
  if D = nil then raise Exception.Create('Filen er tom.');
  try
    if D.JSONType = jtObject then E := TJSONObject(D).Find('parts')
    else E := D;
    if (E = nil) or (E.JSONType <> jtArray) then
      raise Exception.Create('Filen indeholder ingen komponentliste ("parts").');
    Arr := TJSONArray(E);
    for i := 0 to Arr.Count - 1 do
      if (Arr.Items[i].JSONType = jtObject) and
        PartFromJSON(TJSONObject(Arr.Items[i]), P, Err) then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := P;
      end
      else
        Inc(Skipped);
  finally
    D.Free;
  end;
end;

procedure TCompDB.LoadUser;
var
  L: TCompPartArray;
  i, Sk: Integer;
begin
  FLoadError := '';
  { fjern eksisterende egne dele }
  for i := High(FParts) downto 0 do
    if not FParts[i].Builtin then Delete(i);
  if (FFileName = '') or not FileExists(FFileName) then Exit;
  try
    L := ReadPartsFile(FFileName, Sk);
    for i := 0 to High(L) do
      if (IndexOf(L[i].Cat, L[i].Name) < 0) or not FParts[IndexOf(L[i].Cat, L[i].Name)].Builtin then
        AddOrReplace(L[i])
      else
        Inc(Sk);
    if Sk > 0 then
      FLoadError := Format('%d element(er) i %s kunne ikke læses og blev sprunget over.',
        [Sk, FFileName]);
  except
    on E: Exception do
    begin
      FLoadError := 'Komponentdatabasen ' + FFileName + ' kunne ikke læses: ' + E.Message;
      { gem en kopi, så egne data ikke overskrives ved næste gem }
      try
        WriteUTF8(FFileName + '.bak', ReadUTF8(FFileName));
        FLoadError := FLoadError + ' En kopi er gemt som ' + FFileName + '.bak.';
      except
        { kopien er kun en sikkerhed }
      end;
    end;
  end;
end;

procedure TCompDB.ImportFromFile(const AFileName: string; out Added, Replaced, Skipped: Integer);
var
  L: TCompPartArray;
  i, k: Integer;
begin
  Added := 0;
  Replaced := 0;
  L := ReadPartsFile(AFileName, Skipped);
  for i := 0 to High(L) do
  begin
    k := IndexOf(L[i].Cat, L[i].Name);
    if (k >= 0) and FParts[k].Builtin then
    begin
      { identisk med en indbygget del (fx eksport af "alle"): spring over }
      Inc(Skipped);
      Continue;
    end;
    AddOrReplace(L[i]);
    if k >= 0 then Inc(Replaced) else Inc(Added);
  end;
end;

{ ============================================================ global }

function DefaultCompDBFile: string;
begin
  Result := IncludeTrailingPathDelimiter(GetAppConfigDir(False)) + 'ee_components.json';
end;

function CompDB: TCompDB;
begin
  if GDB = nil then
  begin
    if GDBFile = '' then GDBFile := DefaultCompDBFile;
    GDB := TCompDB.Create(GDBFile);
    GDB.LoadUser;
  end;
  Result := GDB;
end;

procedure SetCompDBFile(const AFileName: string);
begin
  FreeAndNil(GDB);
  GDBFile := AFileName;
end;

finalization
  FreeAndNil(GDB);
end.
