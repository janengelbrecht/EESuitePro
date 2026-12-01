{ ============================================================================
  EE-Suite Pro  -  uCore_ESeries.pas
  E-serie syntese- og optimeringsmotor (IEC 60063).

  * E6, E12, E24: historiske (ikke-geometrisk afrundede) tabeller.
  * E48, E96, E192: beregnes som round(10^(i/N), 2 decimaler) – dette
    reproducerer IEC 60063-tabellerne nøjagtigt (inkl. 9.20 i E192).
  * Nærmeste værdi (log-afstand), næste op/ned.
  * Optimal 2-komponent kombination (serie eller parallel) med mulighed
    for at låse den ene komponent, samt eksakt procentvis afvigelse.
  ============================================================================ }
unit uCore_ESeries;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Math, Types;

type
  TESeries = (esE6, esE12, esE24, esE48, esE96, esE192, esExact);

  TComponentKind = (ckResistor, ckCapacitor, ckInductor);

  { Kombinationstype set fra et elektrisk synspunkt }
  TCombiTopology = (ctSingle, ctSeries, ctParallel);

  TCombiMode = (cmSeriesOnly, cmParallelOnly, cmBoth);

  TDoubleArray = Types.TDoubleDynArray;

  TCombiResult = record
    Valid: Boolean;
    Topology: TCombiTopology;
    V1, V2: Double;        { komponentværdier (V2 = 0 ved ctSingle) }
    Achieved: Double;      { opnået samlet værdi }
    ErrorPct: Double;      { (Achieved-Target)/Target*100 }
    Description: string;   { menneskelæsbar beskrivelse }
  end;

const
  ESeriesNames: array[TESeries] of string =
    ('E6', 'E12', 'E24', 'E48', 'E96', 'E192', 'Eksakt');
  ESeriesTolerancePct: array[TESeries] of Double =
    (20.0, 10.0, 5.0, 2.0, 1.0, 0.5, 0.0);
  ESeriesCount: array[TESeries] of Integer =
    (6, 12, 24, 48, 96, 192, 0);

{ Returnerer mantisserne (1.0 <= v < 10) for en serie. }
function ESeriesMantissas(S: TESeries): TDoubleArray;

{ Nærmeste standardværdi i log-forstand (forholdsmæssig fejl). }
function ENearest(const X: Double; S: TESeries): Double;
{ Mindste standardværdi >= X (med 1e-9 relativ tolerance). }
function ENextUp(const X: Double; S: TESeries): Double;
{ Største standardværdi <= X. }
function ENextDown(const X: Double; S: TESeries): Double;

{ Procentvis afvigelse (Actual-Target)/Target*100. }
function DeviationPct(const Actual, Target: Double): Double;

{ Er X (inden for 0.01%) en værdi i serien S? }
function EIsStandard(const X: Double; S: TESeries): Boolean;

{ Kombinerer to værdier elektrisk ud fra komponenttype.
  Modstand/induktor: serie = sum, parallel = produkt/sum.
  Kondensator:       parallel = sum, serie = produkt/sum. }
function CombineValues(const V1, V2: Double; Kind: TComponentKind;
  Topo: TCombiTopology): Double;

{ Finder den bedste 2-komponent kombination til Target.
  LockedValue > 0 låser den ene komponent til netop den værdi (den låste
  værdi behøver ikke at være i serien). Mode begrænser topologien. }
function EBestCombination(const Target: Double; S: TESeries;
  Kind: TComponentKind; Mode: TCombiMode; const LockedValue: Double = 0): TCombiResult;

function ESeriesFromName(const Name: string; Default: TESeries): TESeries;
function ComponentKindName(Kind: TComponentKind): string;

implementation

uses
  uCore_UnitParser;

const
  TabE6: array[0..5] of Double = (1.0, 1.5, 2.2, 3.3, 4.7, 6.8);
  TabE12: array[0..11] of Double = (1.0, 1.2, 1.5, 1.8, 2.2, 2.7, 3.3, 3.9,
    4.7, 5.6, 6.8, 8.2);
  TabE24: array[0..23] of Double = (1.0, 1.1, 1.2, 1.3, 1.5, 1.6, 1.8, 2.0,
    2.2, 2.4, 2.7, 3.0, 3.3, 3.6, 3.9, 4.3, 4.7, 5.1, 5.6, 6.2, 6.8, 7.5, 8.2, 9.1);

var
  Cache: array[TESeries] of TDoubleArray;

function BuildSeries(S: TESeries): TDoubleArray;
var
  i, N: Integer;
begin
  Result := nil;
  case S of
    esE6:
      begin
        SetLength(Result, 6);
        for i := 0 to 5 do Result[i] := TabE6[i];
      end;
    esE12:
      begin
        SetLength(Result, 12);
        for i := 0 to 11 do Result[i] := TabE12[i];
      end;
    esE24:
      begin
        SetLength(Result, 24);
        for i := 0 to 23 do Result[i] := TabE24[i];
      end;
    esE48, esE96, esE192:
      begin
        N := ESeriesCount[S];
        SetLength(Result, N);
        for i := 0 to N - 1 do
          Result[i] := Round(Power(10.0, i / N) * 100.0) / 100.0;
        { IEC 60063 E192: position 185 er 9.20 (formlen giver 9.20 ved
          afrunding, men eksplicit sikring mod flydende-tals-afvigelse) }
        if S = esE192 then Result[185] := 9.20;
      end;
    esExact:
      SetLength(Result, 0);
  end;
end;

function ESeriesMantissas(S: TESeries): TDoubleArray;
begin
  if Cache[S] = nil then
    Cache[S] := BuildSeries(S);
  Result := Cache[S];
end;

procedure Decompose(const X: Double; out Mant: Double; out Dc: Integer);
begin
  Dc := Floor(Log10(X));
  Mant := X / IntPower(10, Dc);
  { Numerisk robusthed omkring dekadegrænser }
  if Mant >= 9.999999999 then
  begin
    Inc(Dc);
    Mant := Mant / 10;
  end
  else if Mant < 1.0 then
  begin
    Dec(Dc);
    Mant := Mant * 10;
  end;
end;

function ENearest(const X: Double; S: TESeries): Double;
var
  M, Best, BestErr, Err, Cand: Double;
  D, i: Integer;
  Arr: TDoubleArray;
begin
  if (S = esExact) or (X <= 0) or IsNan(X) or IsInfinite(X) then Exit(X);
  Arr := ESeriesMantissas(S);
  Decompose(X, M, D);
  Best := Arr[0];
  BestErr := MaxDouble;
  { Kandidater: alle mantisser i dekaden samt 10.0 (= 1.0 i næste dekade) }
  for i := 0 to High(Arr) + 1 do
  begin
    if i <= High(Arr) then Cand := Arr[i] else Cand := 10.0;
    Err := Abs(Ln(Cand / M));
    if Err < BestErr then
    begin
      BestErr := Err;
      Best := Cand;
    end;
  end;
  Result := Best * IntPower(10, D);
end;

function ENextUp(const X: Double; S: TESeries): Double;
var
  M: Double;
  D, i: Integer;
  Arr: TDoubleArray;
begin
  if (S = esExact) or (X <= 0) then Exit(X);
  Arr := ESeriesMantissas(S);
  Decompose(X, M, D);
  for i := 0 to High(Arr) do
    if Arr[i] >= M * (1 - 1e-9) then
      Exit(Arr[i] * IntPower(10, D));
  Result := IntPower(10, D + 1);
end;

function ENextDown(const X: Double; S: TESeries): Double;
var
  M: Double;
  D, i: Integer;
  Arr: TDoubleArray;
begin
  if (S = esExact) or (X <= 0) then Exit(X);
  Arr := ESeriesMantissas(S);
  Decompose(X, M, D);
  for i := High(Arr) downto 0 do
    if Arr[i] <= M * (1 + 1e-9) then
      Exit(Arr[i] * IntPower(10, D));
  Result := Arr[High(Arr)] * IntPower(10, D - 1);
end;

function DeviationPct(const Actual, Target: Double): Double;
begin
  if Target = 0 then
    Result := 0
  else
    Result := (Actual - Target) / Target * 100.0;
end;

function EIsStandard(const X: Double; S: TESeries): Boolean;
begin
  if S = esExact then Exit(True);
  Result := Abs(DeviationPct(ENearest(X, S), X)) < 0.01;
end;

function CombineValues(const V1, V2: Double; Kind: TComponentKind;
  Topo: TCombiTopology): Double;
var
  AddWhenSeries: Boolean;
begin
  if Topo = ctSingle then Exit(V1);
  AddWhenSeries := Kind <> ckCapacitor;
  if (Topo = ctSeries) = AddWhenSeries then
    Result := V1 + V2
  else if (V1 + V2) <> 0 then
    Result := V1 * V2 / (V1 + V2)
  else
    Result := 0;
end;

function TopoText(Kind: TComponentKind; Topo: TCombiTopology): string;
begin
  case Topo of
    ctSingle: Result := 'enkelt';
    ctSeries: Result := 'serie';
    ctParallel: Result := 'parallel';
  end;
end;

function UnitOf(Kind: TComponentKind): string;
begin
  case Kind of
    ckResistor: Result := #$CE#$A9;
    ckCapacitor: Result := 'F';
    ckInductor: Result := 'H';
  end;
end;

procedure ConsiderCandidate(var Best: TCombiResult; const Target, V1, V2: Double;
  Kind: TComponentKind; Topo: TCombiTopology);
var
  Ach, Err: Double;
begin
  if (V1 <= 0) or ((Topo <> ctSingle) and (V2 <= 0)) then Exit;
  Ach := CombineValues(V1, V2, Kind, Topo);
  Err := DeviationPct(Ach, Target);
  if Abs(Err) < 1e-9 then Err := 0;
  { Foretræk færre komponenter ved (næsten) lige god fejl }
  if (not Best.Valid) or (Abs(Err) < Abs(Best.ErrorPct) - 1e-12) or
     ((Abs(Abs(Err) - Abs(Best.ErrorPct)) <= 1e-12) and (Topo = ctSingle)) then
  begin
    Best.Valid := True;
    Best.Topology := Topo;
    Best.V1 := V1;
    if Topo = ctSingle then Best.V2 := 0 else Best.V2 := V2;
    Best.Achieved := Ach;
    Best.ErrorPct := Err;
  end;
end;

{ For et givet V1 beregnes det eksakt nødvendige V2 for hhv. "additiv" og
  "reciprok" kombination, og de nærmeste standardværdier omkring det
  afprøves. }
procedure TryPartner(var Best: TCombiResult; const Target, V1: Double; S: TESeries;
  Kind: TComponentKind; Mode: TCombiMode);
var
  Need: Double;
  TopoAdd, TopoRec: TCombiTopology;
begin
  if Kind = ckCapacitor then
  begin
    TopoAdd := ctParallel;
    TopoRec := ctSeries;
  end
  else
  begin
    TopoAdd := ctSeries;
    TopoRec := ctParallel;
  end;
  { Additiv kombination: V1 + V2 = Target }
  if ((TopoAdd = ctSeries) and (Mode in [cmSeriesOnly, cmBoth])) or
     ((TopoAdd = ctParallel) and (Mode in [cmParallelOnly, cmBoth])) then
  begin
    Need := Target - V1;
    if Need > Target * 1e-6 then
    begin
      ConsiderCandidate(Best, Target, V1, ENextDown(Need, S), Kind, TopoAdd);
      ConsiderCandidate(Best, Target, V1, ENextUp(Need, S), Kind, TopoAdd);
    end;
  end;
  { Reciprok kombination: 1/(1/V1 + 1/V2) = Target }
  if ((TopoRec = ctSeries) and (Mode in [cmSeriesOnly, cmBoth])) or
     ((TopoRec = ctParallel) and (Mode in [cmParallelOnly, cmBoth])) then
  begin
    if V1 > Target * (1 + 1e-9) then
    begin
      Need := 1.0 / (1.0 / Target - 1.0 / V1);
      ConsiderCandidate(Best, Target, V1, ENextDown(Need, S), Kind, TopoRec);
      ConsiderCandidate(Best, Target, V1, ENextUp(Need, S), Kind, TopoRec);
    end;
  end;
end;

function EBestCombination(const Target: Double; S: TESeries;
  Kind: TComponentKind; Mode: TCombiMode; const LockedValue: Double): TCombiResult;
var
  Arr: TDoubleArray;
  D, D0, i: Integer;
  V1: Double;
  U: string;
begin
  Result := Default(TCombiResult);
  Result.Valid := False;
  Result.ErrorPct := MaxDouble;
  if (Target <= 0) or IsNan(Target) or IsInfinite(Target) then
  begin
    Result.Description := 'Ugyldig målværdi';
    Exit;
  end;
  U := UnitOf(Kind);

  if S = esExact then
  begin
    Result.Valid := True;
    Result.Topology := ctSingle;
    Result.V1 := Target;
    Result.Achieved := Target;
    Result.ErrorPct := 0;
    Result.Description := FormatEng(Target, U) + ' (eksakt)';
    Exit;
  end;

  if LockedValue > 0 then
  begin
    { Låst komponent: kun partneren søges. Enkelt-komponent tæller hvis
      den låste værdi alene er bedst. }
    ConsiderCandidate(Result, Target, LockedValue, 0, Kind, ctSingle);
    TryPartner(Result, Target, LockedValue, S, Kind, Mode);
  end
  else
  begin
    { Enkelt standardværdi som reference }
    ConsiderCandidate(Result, Target, ENearest(Target, S), 0, Kind, ctSingle);
    Arr := ESeriesMantissas(S);
    D0 := Floor(Log10(Target));
    { V1 gennemløber 3 dekader under til 3 dekader over målet. Det dækker
      alle praktisk relevante kombinationer (en partner > 1000x giver
      < 0.1% bidrag og findes allerede via enkelt-værdien). }
    for D := D0 - 3 to D0 + 3 do
      for i := 0 to High(Arr) do
      begin
        V1 := Arr[i] * IntPower(10, D);
        TryPartner(Result, Target, V1, S, Kind, Mode);
      end;
  end;

  if Result.Valid then
  begin
    if Result.Topology = ctSingle then
      Result.Description := FormatEng(Result.V1, U) + ' (enkelt)'
    else
      Result.Description := FormatEng(Result.V1, U) + ' ' + TopoText(Kind, Result.Topology) +
        ' ' + FormatEng(Result.V2, U) + ' = ' + FormatEng(Result.Achieved, U, 6);
    Result.Description := Result.Description + Format('  (afvigelse %s %%)',
      [FloatToStrDot(Result.ErrorPct, 4)]);
  end
  else
    Result.Description := 'Ingen gyldig kombination fundet';
end;

function ESeriesFromName(const Name: string; Default: TESeries): TESeries;
var
  S: TESeries;
begin
  for S := Low(TESeries) to High(TESeries) do
    if SameText(ESeriesNames[S], Trim(Name)) then Exit(S);
  Result := Default;
end;

function ComponentKindName(Kind: TComponentKind): string;
begin
  case Kind of
    ckResistor: Result := 'Modstand';
    ckCapacitor: Result := 'Kondensator';
    ckInductor: Result := 'Spole';
  end;
end;

end.
