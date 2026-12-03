{ ============================================================================
  EE-Suite Pro  -  uCore_WorstCase.pas
  Fælles worst-case-motor (min/typ/max) for alle moduler.

  Globale indstillinger (værktøjslinjen "Worst-case..."):
    * modstande:   tolerance [%] og temperaturkoefficient [ppm/K]
    * kondensatorer: tolerance [%] og TK [ppm/K]
    * forsyning:   tolerance [%]
    * referencer/tærskler: tolerance [%] og TK [ppm/K]
    * temperaturområde T_min..T_max [°C]

  En variabel har en nominel værdi (ved 25 °C), en tolerance og en TK.
  Ved temperaturen T er den relative afvigelse

      d(T) = tol/100 + |TK|·1e-6·|T - 25 °C|

  (TK'ens fortegn er ukendt for en tilfældig komponent, så den lægges til
  tolerancen som et symmetrisk bånd). Funktionen F(X, T) evalueres i alle
  hjørner X_i = Nom_i·(1 ± d_i(T)) for T i (T_min, 25 °C, T_max) (25 °C kun
  når den ligger i området). Ved højst WCMaxFull variable gennemløbes alle 2^n
  fortegnskombinationer; ved flere bruges fortegnet af den partielle afledte
  i nominelpunktet (eksakt for monotone funktioner).

  F kan også afhænge direkte af T (fx zenerens TK eller en diodes V_f); det
  indgår så både i hjørnerne og som et selvstændigt bidrag "Temperatur".

  Følsomhed: S_i = (F(x_i+) - F(x_i-))/2 med de øvrige variable nominelle
  ved 25 °C og afvigelsen d_i ved den yderste temperatur. RSS-båndet er
  Nom ± sqrt(ΣS_i² + S_T²) (statistisk estimat; hjørnerne er garanteret).
  ============================================================================ }
unit uCore_WorstCase;

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}

interface

uses
  Classes, SysUtils, Math, Types, fpjson, uCore_UnitParser;

const
  WCMaxFull = 12;
  WCTRef = 25.0;

type
  TWCSettings = record
    RTolPct, RTCppm: Double;       { modstande }
    CTolPct, CTCppm: Double;       { kondensatorer }
    LTolPct, LTCppm: Double;       { spoler (Etape 15) }
    VTolPct: Double;               { forsyningsspænding }
    RefTolPct, RefTCppm: Double;   { reference- og tærskelspændinger }
    TMin, TMax: Double;            { omgivelsestemperatur [°C] }
  end;

  TWCVar = record
    Name: string;
    Nom: Double;
    TolPct: Double;
    TCppm: Double;
  end;
  TWCVarArray = array of TWCVar;

  TWCFunc = function(const X: TDoubleDynArray; TempC: Double): Double is nested;

  TWCResult = record
    OK: Boolean;
    Msg: string;
    Nom, Min, Max: Double;
    TAtMin, TAtMax: Double;        { temperatur i hjørnet med min/max }
    XAtMin, XAtMax: TDoubleDynArray;
    Sens: TDoubleDynArray;         { S_i pr. variabel }
    STemp: Double;                 { direkte temperaturbidrag }
    RSS: Double;
    Dominant: Integer;             { indeks i Vars, eller Length(Vars) = temperatur, -1 = ingen }
    NEval: Integer;
  end;

function DefaultWCSettings: TWCSettings;
function ValidateWCSettings(const S: TWCSettings; out Msg: string): Boolean;
function WCSettingsToJSON(const S: TWCSettings): TJSONObject;
function WCSettingsFromJSON(Obj: TJSONObject): TWCSettings;
function WCSettingsSummary(const S: TWCSettings): string;

{ variabel-konstruktører }
function WCVar(const AName: string; ANom, ATolPct, ATCppm: Double): TWCVar;
function WCRes(const AName: string; ANom: Double; const S: TWCSettings): TWCVar;
function WCCap(const AName: string; ANom: Double; const S: TWCSettings): TWCVar;
function WCInd(const AName: string; ANom: Double; const S: TWCSettings): TWCVar;
function WCSupply(const AName: string; ANom: Double; const S: TWCSettings): TWCVar;
function WCRef(const AName: string; ANom: Double; const S: TWCSettings): TWCVar;
{ interval [Lo, Hi] som Nom ± tol (ingen TK) }
function WCRange(const AName: string; Lo, Hi: Double): TWCVar;
procedure WCAdd(var V: TWCVarArray; const X: TWCVar);

{ relativ afvigelse ved temperaturen T }
function WCDev(const V: TWCVar; TempC: Double): Double;
{ største |T - 25 °C| i området }
function WCMaxDT(const S: TWCSettings): Double;
{ temperaturerne der gennemløbes }
function WCTemps(const S: TWCSettings): TDoubleDynArray;

function WCAnalyze(const Vars: TWCVarArray; const S: TWCSettings; F: TWCFunc): TWCResult;
{ som WCAnalyze, men med egen grænse for fuld hjørnegennemløbning (0 = altid fortegnsmetoden) }
function WCAnalyzeN(const Vars: TWCVarArray; const S: TWCSettings; F: TWCFunc;
  MaxFull: Integer): TWCResult;

{ "R2 (62 %)" – dominerende bidrag og dets andel af RSS-variansen }
function WCDominantText(const Vars: TWCVarArray; const R: TWCResult): string;
{ "+1,2 % / -0,9 %" relativt til nominel }
function WCSpreadPct(const R: TWCResult): string;
{ "3.007 V … 3.488 V" }
function WCMinMaxText(const R: TWCResult; const UnitStr: string; Digits: Integer = 4): string;
{ alle bidrag, sorteret efter størrelse: "R2 62 %, V_in 30 %, ..." }
function WCContribText(const Vars: TWCVarArray; const R: TWCResult; MaxItems: Integer = 4): string;
{ én celle: "3.007 V … 3.488 V  (+1,20 % / -0,90 %; mest R2 (62 %))" }
function WCLineText(const Vars: TWCVarArray; const R: TWCResult; const UnitStr: string;
  Digits: Integer = 4): string;

implementation

function Fin(const X: Double): Boolean; inline;
begin
  Result := not (IsNan(X) or IsInfinite(X));
end;

function DefaultWCSettings: TWCSettings;
begin
  Result.RTolPct := 1;
  Result.RTCppm := 100;
  Result.CTolPct := 5;
  Result.CTCppm := 200;
  Result.LTolPct := 10;
  Result.LTCppm := 200;
  Result.VTolPct := 5;
  Result.RefTolPct := 1;
  Result.RefTCppm := 50;
  Result.TMin := -40;
  Result.TMax := 85;
end;

function ValidateWCSettings(const S: TWCSettings; out Msg: string): Boolean;
begin
  Msg := '';
  if not (Fin(S.RTolPct) and Fin(S.RTCppm) and Fin(S.CTolPct) and Fin(S.CTCppm) and Fin(S.LTolPct) and Fin(S.LTCppm) and
    Fin(S.VTolPct) and Fin(S.RefTolPct) and Fin(S.RefTCppm) and Fin(S.TMin) and Fin(S.TMax)) then
    Msg := 'Ugyldigt tal.'
  else if (S.RTolPct < 0) or (S.RTolPct >= 50) or (S.CTolPct < 0) or (S.CTolPct >= 50) or
    (S.VTolPct < 0) or (S.VTolPct >= 50) or (S.RefTolPct < 0) or (S.RefTolPct >= 50) or
    (S.LTolPct < 0) or (S.LTolPct >= 50) then
    Msg := 'Tolerancer skal ligge i 0 ≤ tol < 50 %.'
  else if (S.RTCppm < 0) or (S.CTCppm < 0) or (S.RefTCppm < 0) or (S.RTCppm > 5000) or
    (S.CTCppm > 5000) or (S.RefTCppm > 5000) or (S.LTCppm < 0) or (S.LTCppm > 5000) then
    Msg := 'Temperaturkoefficienter skal ligge i 0-5000 ppm/K.'
  else if (S.TMin < -200) or (S.TMax > 300) or (S.TMin > S.TMax) then
    Msg := 'Kræver -200 °C ≤ T_min ≤ T_max ≤ 300 °C.'
  else if (S.TMax - S.TMin) * 1e-6 * Max(Max(S.RTCppm, S.LTCppm), Max(S.CTCppm, S.RefTCppm)) +
    Max(Max(Max(S.RTolPct, S.CTolPct), Max(S.VTolPct, S.RefTolPct)), S.LTolPct) / 100 >= 0.9 then
    Msg := 'Tolerance + temperaturdrift giver over 90 % afvigelse.';
  Result := Msg = '';
end;

function WCSettingsToJSON(const S: TWCSettings): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('rTolPct', S.RTolPct);
  Result.Add('rTCppm', S.RTCppm);
  Result.Add('cTolPct', S.CTolPct);
  Result.Add('cTCppm', S.CTCppm);
  Result.Add('lTolPct', S.LTolPct);
  Result.Add('lTCppm', S.LTCppm);
  Result.Add('vTolPct', S.VTolPct);
  Result.Add('refTolPct', S.RefTolPct);
  Result.Add('refTCppm', S.RefTCppm);
  Result.Add('tMin', S.TMin);
  Result.Add('tMax', S.TMax);
end;

function WCSettingsFromJSON(Obj: TJSONObject): TWCSettings;
var
  D: TWCSettings;
  Msg: string;

  function G(const Key: string; Def: Double): Double;
  var
    J: TJSONData;
  begin
    Result := Def;
    J := Obj.Find(Key);
    if (J <> nil) and (J.JSONType = jtNumber) then Result := J.AsFloat;
  end;

begin
  D := DefaultWCSettings;
  Result := D;
  if Obj = nil then Exit;
  Result.RTolPct := G('rTolPct', D.RTolPct);
  Result.RTCppm := G('rTCppm', D.RTCppm);
  Result.CTolPct := G('cTolPct', D.CTolPct);
  Result.CTCppm := G('cTCppm', D.CTCppm);
  Result.LTolPct := G('lTolPct', D.LTolPct);
  Result.LTCppm := G('lTCppm', D.LTCppm);
  Result.VTolPct := G('vTolPct', D.VTolPct);
  Result.RefTolPct := G('refTolPct', D.RefTolPct);
  Result.RefTCppm := G('refTCppm', D.RefTCppm);
  Result.TMin := G('tMin', D.TMin);
  Result.TMax := G('tMax', D.TMax);
  if not ValidateWCSettings(Result, Msg) then Result := D;
end;

function N2(X: Double): string;
var
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := ',';
  Result := FloatToStrF(X, ffGeneral, 4, 0, FS);
end;

function WCSettingsSummary(const S: TWCSettings): string;
begin
  Result := Format('R ±%s %%/%s ppm · C ±%s %%/%s ppm · L ±%s %%/%s ppm · V ±%s %% · ref ±%s %%/%s ppm · %s…%s °C',
    [N2(S.RTolPct), N2(S.RTCppm), N2(S.CTolPct), N2(S.CTCppm), N2(S.LTolPct), N2(S.LTCppm), N2(S.VTolPct), N2(S.RefTolPct),
     N2(S.RefTCppm), N2(S.TMin), N2(S.TMax)]);
end;

function WCVar(const AName: string; ANom, ATolPct, ATCppm: Double): TWCVar;
begin
  Result.Name := AName;
  Result.Nom := ANom;
  Result.TolPct := Abs(ATolPct);
  Result.TCppm := Abs(ATCppm);
end;

function WCRes(const AName: string; ANom: Double; const S: TWCSettings): TWCVar;
begin
  Result := WCVar(AName, ANom, S.RTolPct, S.RTCppm);
end;

function WCCap(const AName: string; ANom: Double; const S: TWCSettings): TWCVar;
begin
  Result := WCVar(AName, ANom, S.CTolPct, S.CTCppm);
end;

function WCInd(const AName: string; ANom: Double; const S: TWCSettings): TWCVar;
begin
  Result := WCVar(AName, ANom, S.LTolPct, S.LTCppm);
end;

function WCSupply(const AName: string; ANom: Double; const S: TWCSettings): TWCVar;
begin
  Result := WCVar(AName, ANom, S.VTolPct, 0);
end;

function WCRef(const AName: string; ANom: Double; const S: TWCSettings): TWCVar;
begin
  Result := WCVar(AName, ANom, S.RefTolPct, S.RefTCppm);
end;

function WCRange(const AName: string; Lo, Hi: Double): TWCVar;
var
  M: Double;
begin
  M := (Lo + Hi) / 2;
  if M <> 0 then Result := WCVar(AName, M, 100 * (Hi - Lo) / 2 / Abs(M), 0)
  else Result := WCVar(AName, 0, 0, 0);
end;

procedure WCAdd(var V: TWCVarArray; const X: TWCVar);
begin
  SetLength(V, Length(V) + 1);
  V[High(V)] := X;
end;

function WCDev(const V: TWCVar; TempC: Double): Double;
begin
  Result := V.TolPct / 100 + V.TCppm * 1e-6 * Abs(TempC - WCTRef);
end;

function WCMaxDT(const S: TWCSettings): Double;
begin
  Result := Max(Abs(S.TMin - WCTRef), Abs(S.TMax - WCTRef));
end;

function WCTemps(const S: TWCSettings): TDoubleDynArray;
begin
  Result := nil;
  if S.TMax - S.TMin < 1e-9 then
  begin
    SetLength(Result, 1);
    Result[0] := S.TMin;
    Exit;
  end;
  if (S.TMin < WCTRef) and (S.TMax > WCTRef) then
  begin
    SetLength(Result, 3);
    Result[0] := S.TMin;
    Result[1] := WCTRef;
    Result[2] := S.TMax;
  end
  else
  begin
    SetLength(Result, 2);
    Result[0] := S.TMin;
    Result[1] := S.TMax;
  end;
end;

function WCAnalyze(const Vars: TWCVarArray; const S: TWCSettings; F: TWCFunc): TWCResult;
begin
  Result := WCAnalyzeN(Vars, S, F, WCMaxFull);
end;

function WCAnalyzeN(const Vars: TWCVarArray; const S: TWCSettings; F: TWCFunc;
  MaxFull: Integer): TWCResult;
var
  R: TWCResult;
  n, i, j, c, NC: Integer;
  Temps: TDoubleDynArray;
  X, X0: TDoubleDynArray;
  T, Tw, V, Vp, Vm, d, Tot, TLo, THi: Double;
  Sg: array of Integer;
  Bad: Boolean;

  procedure Take(const XX: TDoubleDynArray; TT, VV: Double);
  begin
    if not Fin(VV) then
    begin
      Bad := True;
      Exit;
    end;
    if VV < R.Min then
    begin
      R.Min := VV;
      R.TAtMin := TT;
      R.XAtMin := Copy(XX);
    end;
    if VV > R.Max then
    begin
      R.Max := VV;
      R.TAtMax := TT;
      R.XAtMax := Copy(XX);
    end;
  end;

  function Eval(const XX: TDoubleDynArray; TT: Double): Double;
  begin
    Inc(R.NEval);
    Result := F(XX, TT);
  end;

begin
  R := Default(TWCResult);
  R.OK := False;
  R.Dominant := -1;
  n := Length(Vars);
  for i := 0 to n - 1 do
    if not (Fin(Vars[i].Nom) and Fin(Vars[i].TolPct) and Fin(Vars[i].TCppm)) then
    begin
      R.Msg := 'Ugyldig worst-case-variabel ' + Vars[i].Name + '.';
      Exit(R);
    end;
  Temps := WCTemps(S);
  SetLength(X0, n);
  for i := 0 to n - 1 do X0[i] := Vars[i].Nom;
  R.Nom := Eval(X0, WCTRef);
  if not Fin(R.Nom) then
  begin
    R.Msg := 'Nominelværdien kan ikke beregnes.';
    Exit(R);
  end;
  R.Min := Infinity;
  R.Max := -Infinity;
  Bad := False;
  SetLength(X, n);
  for j := 0 to High(Temps) do
  begin
    T := Temps[j];
    if n <= Math.Min(MaxFull, WCMaxFull) then
    begin
      NC := 1 shl n;
      for c := 0 to NC - 1 do
      begin
        for i := 0 to n - 1 do
        begin
          d := WCDev(Vars[i], T);
          if Odd(c shr i) then X[i] := Vars[i].Nom * (1 + d)
          else X[i] := Vars[i].Nom * (1 - d);
        end;
        Take(X, T, Eval(X, T));
        if Bad then Break;
      end;
    end
    else
    begin
      { fortegn af de partielle afledte ved denne temperatur }
      SetLength(Sg, n);
      for i := 0 to n - 1 do
      begin
        X := Copy(X0);
        d := Max(WCDev(Vars[i], T), 1e-6);
        X[i] := Vars[i].Nom * (1 + d);
        Vp := Eval(X, T);
        X[i] := Vars[i].Nom * (1 - d);
        Vm := Eval(X, T);
        if not (Fin(Vp) and Fin(Vm)) then
        begin
          Bad := True;
          Break;
        end;
        if Vp >= Vm then Sg[i] := 1 else Sg[i] := -1;
      end;
      if not Bad then
        for c := 0 to 1 do
        begin
          for i := 0 to n - 1 do
            X[i] := Vars[i].Nom * (1 + (2 * c - 1) * Sg[i] * WCDev(Vars[i], T));
          Take(X, T, Eval(X, T));
        end;
    end;
    if Bad then Break;
  end;
  if Bad then
  begin
    R.Msg := 'Funktionen kan ikke beregnes i alle hjørner (ugyldigt arbejdspunkt ved ' +
      'tolerancerne).';
    Exit(R);
  end;
  { nominel indgår altid i båndet }
  R.Min := Math.Min(R.Min, R.Nom);
  R.Max := Math.Max(R.Max, R.Nom);
  { følsomhed }
  Tw := Temps[0];
  for j := 0 to High(Temps) do
    if Abs(Temps[j] - WCTRef) > Abs(Tw - WCTRef) then Tw := Temps[j];
  SetLength(R.Sens, n);
  Tot := 0;
  for i := 0 to n - 1 do
  begin
    X := Copy(X0);
    d := WCDev(Vars[i], Tw);
    X[i] := Vars[i].Nom * (1 + d);
    Vp := Eval(X, WCTRef);
    X[i] := Vars[i].Nom * (1 - d);
    Vm := Eval(X, WCTRef);
    if Fin(Vp) and Fin(Vm) then R.Sens[i] := (Vp - Vm) / 2 else R.Sens[i] := 0;
    Tot := Tot + Sqr(R.Sens[i]);
  end;
  TLo := Infinity;
  THi := -Infinity;
  for j := 0 to High(Temps) do
  begin
    V := Eval(X0, Temps[j]);
    if Fin(V) then
    begin
      TLo := Math.Min(TLo, V);
      THi := Math.Max(THi, V);
    end;
  end;
  if Fin(TLo) and Fin(THi) then R.STemp := (THi - TLo) / 2 else R.STemp := 0;
  Tot := Tot + Sqr(R.STemp);
  R.RSS := Sqrt(Tot);
  if Tot > 0 then
  begin
    R.Dominant := 0;
    V := -1;
    for i := 0 to n - 1 do
      if Abs(R.Sens[i]) > V then
      begin
        V := Abs(R.Sens[i]);
        R.Dominant := i;
      end;
    if R.STemp > V then R.Dominant := n;
  end;
  R.OK := True;
  Result := R;
end;

function ContribName(const Vars: TWCVarArray; k: Integer): string;
begin
  if k = Length(Vars) then Result := 'temperatur' else Result := Vars[k].Name;
end;

function ContribVal(const Vars: TWCVarArray; const R: TWCResult; k: Integer): Double;
begin
  if k = Length(Vars) then Result := R.STemp else Result := R.Sens[k];
end;

function WCDominantText(const Vars: TWCVarArray; const R: TWCResult): string;
begin
  if (not R.OK) or (R.Dominant < 0) or (R.RSS <= 0) then Exit('—');
  { ingen reel spredning (fx gain = 0 dB uanset komponenterne): intet dominerende bidrag }
  if R.Max - R.Min <= 1e-9 * Math.Max(Abs(R.Nom), 1) then Exit('—');
  Result := Format('%s (%d %%)', [ContribName(Vars, R.Dominant),
    Round(100 * Sqr(ContribVal(Vars, R, R.Dominant)) / Sqr(R.RSS))]);
end;

function WCSpreadPct(const R: TWCResult): string;
begin
  if (not R.OK) or (R.Nom = 0) then Exit('');
  Result := Format('%s %% / %s %%', [FormatFloat('+0.00;-0.00;0.00', 100 * (R.Max / R.Nom - 1)),
    FormatFloat('+0.00;-0.00;0.00', 100 * (R.Min / R.Nom - 1))]);
  if R.Nom < 0 then
    Result := Format('%s %% / %s %%', [FormatFloat('+0.00;-0.00;0.00', 100 * (R.Min / R.Nom - 1)),
      FormatFloat('+0.00;-0.00;0.00', 100 * (R.Max / R.Nom - 1))]);
  Result := StringReplace(Result, '.', ',', [rfReplaceAll]);
end;

function WCMinMaxText(const R: TWCResult; const UnitStr: string; Digits: Integer): string;
begin
  if not R.OK then Exit('—');
  Result := FormatEng(R.Min, UnitStr, Digits) + ' … ' + FormatEng(R.Max, UnitStr, Digits);
end;

function WCLineText(const Vars: TWCVarArray; const R: TWCResult; const UnitStr: string;
  Digits: Integer): string;
var
  Sp, Dm: string;
begin
  if not R.OK then
  begin
    if R.Msg <> '' then Exit(R.Msg);
    Exit('—');
  end;
  Result := WCMinMaxText(R, UnitStr, Digits);
  Sp := WCSpreadPct(R);
  Dm := WCDominantText(Vars, R);
  if Dm = '—' then Dm := '' else Dm := 'mest ' + Dm;
  if (Sp <> '') and (Dm <> '') then Result := Result + '  (' + Sp + '; ' + Dm + ')'
  else if Sp + Dm <> '' then Result := Result + '  (' + Sp + Dm + ')';
end;

function WCContribText(const Vars: TWCVarArray; const R: TWCResult; MaxItems: Integer): string;
var
  n, i, j, k, Cnt: Integer;
  Idx: array of Integer;
  P: Integer;
begin
  Result := '';
  if (not R.OK) or (R.RSS <= 0) then Exit('—');
  n := Length(Vars);
  SetLength(Idx, n + 1);
  for i := 0 to n do Idx[i] := i;
  for i := 1 to n do
  begin
    k := Idx[i];
    j := i - 1;
    while (j >= 0) and (Abs(ContribVal(Vars, R, Idx[j])) < Abs(ContribVal(Vars, R, k))) do
    begin
      Idx[j + 1] := Idx[j];
      Dec(j);
    end;
    Idx[j + 1] := k;
  end;
  Cnt := 0;
  for i := 0 to n do
  begin
    P := Round(100 * Sqr(ContribVal(Vars, R, Idx[i])) / Sqr(R.RSS));
    if P <= 0 then Break;
    if Result <> '' then Result := Result + ', ';
    Result := Result + Format('%s %d %%', [ContribName(Vars, Idx[i]), P]);
    Inc(Cnt);
    if Cnt >= MaxItems then Break;
  end;
  if Result = '' then Result := '—';
end;

end.
