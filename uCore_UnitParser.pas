{ ============================================================================
  EE-Suite Pro  -  uCore_UnitParser.pas
  Intelligent ingeniør-notations parser og formatter.

  Understøtter:
    * Standard decimaltal og videnskabelig notation:  4.7e3, 1,5E-6, -12
    * SI-præfiks som suffiks:                         100n, 10M, 50m, 15p, 2.2k
    * Præfiks som decimalkomma (RKM / IEC 60062):     4k7, 2u2, 1M5, 4R7, R47
    * Mikro som u, µ (U+00B5) eller μ (U+03BC)
    * SPICE "meg"/"MEG" for mega
    * Valgfri enhed efter tallet: Ohm, ohm, Ω, F, H, Hz, V, A, W, s, S
    * Komma eller punktum som decimalseparator

  Funktionerne crasher aldrig ved ugyldigt input – de returnerer False.
  ============================================================================ }
unit uCore_UnitParser;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Math;

{ Parser en ingeniør-streng. Returnerer True og Value ved succes,
  ellers False og Value = 0. }
function ParseEng(const S: string; out Value: Double): Boolean;

{ Som ParseEng men med fejlbesked (dansk) i ErrMsg. }
function ParseEngEx(const S: string; out Value: Double; out ErrMsg: string): Boolean;

{ Parser med standardværdi ved fejl. }
function ParseEngDef(const S: string; const Default: Double): Double;

{ Formaterer en værdi med SI-præfiks, fx 4700 -> '4.7 k'+UnitStr.
  Digits = antal betydende cifre. }
function FormatEng(const Value: Double; const UnitStr: string = '';
  Digits: Integer = 4): string;

{ Kompakt RKM-notation (4k7, 2u2, 100n) som bruges i BOM og SPICE-kommentarer. }
function FormatRKM(const Value: Double; Digits: Integer = 3): string;

{ SPICE-kompatibel værdi (bruger 'Meg' for 1e6, 'u' for mikro). }
function FormatSpice(const Value: Double; Digits: Integer = 6): string;

{ Ren talformatering med punktum som decimalseparator (locale-uafhængig). }
function FloatToStrDot(const Value: Double; Digits: Integer = 6): string;

{ Fast antal decimaler, punktum som separator. }
function FloatToFixDot(const Value: Double; Decimals: Integer): string;

var
  { Global formatindstilling med '.' som decimalseparator. }
  DotFormat: TFormatSettings;

implementation

const
  { Kendte enheds-suffikser, testes i rækkefølge (længste først). }
  KnownUnits: array[0..13] of string = (
    'ohms', 'ohm', 'Ohm', 'OHM', 'Hz', 'hz', 'HZ', 'F', 'H', 'V', 'A', 'W', 's', 'S');

function PrefixMultiplier(C: Char; out Mult: Double): Boolean;
begin
  Result := True;
  case C of
    'f': Mult := 1e-15;
    'p': Mult := 1e-12;
    'n': Mult := 1e-9;
    'u': Mult := 1e-6;
    'm': Mult := 1e-3;
    'k', 'K': Mult := 1e3;
    'M': Mult := 1e6;
    'G': Mult := 1e9;
    'T': Mult := 1e12;
    'R', 'r': Mult := 1.0;   { RKM-notation for ohm: 4R7 = 4.7 }
  else
    Result := False;
    Mult := 1.0;
  end;
end;

function NormalizeInput(const S: string): string;
begin
  Result := Trim(S);
  { UTF-8 mikro-tegn -> 'u' }
  Result := StringReplace(Result, #$C2#$B5, 'u', [rfReplaceAll]);  { µ  U+00B5 }
  Result := StringReplace(Result, #$CE#$BC, 'u', [rfReplaceAll]);  { μ  U+03BC }
  { UTF-8 Omega -> 'Ohm' }
  Result := StringReplace(Result, #$CE#$A9, 'Ohm', [rfReplaceAll]); { Ω  U+03A9 }
  Result := StringReplace(Result, #$E2#$84#$A6, 'Ohm', [rfReplaceAll]); { Ω U+2126 }
  Result := StringReplace(Result, ' ', '', [rfReplaceAll]);
  Result := StringReplace(Result, #9, '', [rfReplaceAll]);
  Result := StringReplace(Result, ',', '.', [rfReplaceAll]);
  Result := StringReplace(Result, '_', '', [rfReplaceAll]);
end;

function StripUnit(var S: string): Boolean;
var
  i: Integer;
  U: string;
begin
  Result := True;
  for i := Low(KnownUnits) to High(KnownUnits) do
  begin
    U := KnownUnits[i];
    if (Length(S) > Length(U)) and (Copy(S, Length(S) - Length(U) + 1, Length(U)) = U) then
    begin
      { Beskyt mod at 'm' i fx '50m' ikke er en enhed – kun egentlige enheder fjernes }
      SetLength(S, Length(S) - Length(U));
      Exit;
    end;
  end;
end;

function ParseEngEx(const S: string; out Value: Double; out ErrMsg: string): Boolean;
var
  T, NumPart, FracPart, Rest: string;
  i, n, Code: Integer;
  Mult, Base, FracVal: Double;
  HasDot, HasExp, Neg: Boolean;
  C: Char;
begin
  Result := False;
  Value := 0;
  ErrMsg := '';
  T := NormalizeInput(S);
  if T = '' then
  begin
    ErrMsg := 'Tom indtastning';
    Exit;
  end;

  { Enhed i slutningen fjernes (men ikke et enligt præfiks). }
  if not ((Length(T) = 1)) then
    StripUnit(T);
  if T = '' then
  begin
    ErrMsg := 'Kun enhed, intet tal';
    Exit;
  end;

  { Fortegn }
  Neg := False;
  i := 1;
  n := Length(T);
  if (T[1] = '+') or (T[1] = '-') then
  begin
    Neg := T[1] = '-';
    Inc(i);
  end;

  { Specialtilfælde: RKM med ledende R/præfiks, fx 'R47' eller 'u47' -> 0.47 / 0.47u }
  if (i <= n) and PrefixMultiplier(T[i], Mult) and (i < n) and (T[i + 1] in ['0'..'9']) then
  begin
    FracPart := Copy(T, i + 1, n - i);
    for C in FracPart do
      if not (C in ['0'..'9']) then
      begin
        ErrMsg := 'Ugyldige tegn efter præfiks: "' + FracPart + '"';
        Exit;
      end;
    Val('0.' + FracPart, FracVal, Code);
    if Code <> 0 then
    begin
      ErrMsg := 'Ugyldig RKM-værdi';
      Exit;
    end;
    Value := FracVal * Mult;
    if Neg then Value := -Value;
    Result := True;
    Exit;
  end;

  { Numerisk del: cifre, ét punktum, eksponent }
  NumPart := '';
  HasDot := False;
  HasExp := False;
  while i <= n do
  begin
    C := T[i];
    if C in ['0'..'9'] then
      NumPart := NumPart + C
    else if (C = '.') and not HasDot and not HasExp then
    begin
      NumPart := NumPart + C;
      HasDot := True;
    end
    else if (C in ['e', 'E']) and not HasExp and (NumPart <> '') and (i < n) and
      ((T[i + 1] in ['0'..'9']) or ((T[i + 1] in ['+', '-']) and (i + 1 < n) and
      (T[i + 2] in ['0'..'9']))) then
    begin
      NumPart := NumPart + 'E';
      HasExp := True;
      if T[i + 1] in ['+', '-'] then
      begin
        Inc(i);
        NumPart := NumPart + T[i];
      end;
    end
    else
      Break;
    Inc(i);
  end;

  if (NumPart = '') or (NumPart = '.') then
  begin
    ErrMsg := 'Intet tal fundet i "' + S + '"';
    Exit;
  end;

  Val(NumPart, Base, Code);
  if Code <> 0 then
  begin
    ErrMsg := 'Ugyldigt tal: "' + NumPart + '"';
    Exit;
  end;

  Rest := Copy(T, i, n - i + 1);
  Mult := 1.0;
  if Rest <> '' then
  begin
    { SPICE 'meg' }
    if (LowerCase(Copy(Rest, 1, 3)) = 'meg') then
    begin
      Mult := 1e6;
      Delete(Rest, 1, 3);
    end
    else if PrefixMultiplier(Rest[1], Mult) then
    begin
      Delete(Rest, 1, 1);
      { RKM: præfiks som decimalkomma, fx 4k7 }
      if (Rest <> '') and (Rest[1] in ['0'..'9']) then
      begin
        if HasDot or HasExp then
        begin
          ErrMsg := 'RKM-notation kan ikke kombineres med decimalpunkt/eksponent';
          Exit;
        end;
        FracPart := '';
        while (Rest <> '') and (Rest[1] in ['0'..'9']) do
        begin
          FracPart := FracPart + Rest[1];
          Delete(Rest, 1, 1);
        end;
        Val(NumPart + '.' + FracPart, Base, Code);
        if Code <> 0 then
        begin
          ErrMsg := 'Ugyldig RKM-værdi';
          Exit;
        end;
      end;
    end
    else
    begin
      ErrMsg := 'Ukendt præfiks/enhed: "' + Rest + '"';
      Exit;
    end;
    if Rest <> '' then
    begin
      ErrMsg := 'Uventede tegn til sidst: "' + Rest + '"';
      Exit;
    end;
  end;

  Value := Base * Mult;
  if Neg then Value := -Value;
  if IsNan(Value) or IsInfinite(Value) then
  begin
    Value := 0;
    ErrMsg := 'Værdi uden for gyldigt område';
    Exit;
  end;
  Result := True;
end;

function ParseEng(const S: string; out Value: Double): Boolean;
var
  E: string;
begin
  Result := ParseEngEx(S, Value, E);
end;

function ParseEngDef(const S: string; const Default: Double): Double;
begin
  if not ParseEng(S, Result) then
    Result := Default;
end;

function FloatToStrDot(const Value: Double; Digits: Integer): string;
begin
  if IsNan(Value) then Exit('NaN');
  if IsInfinite(Value) then
  begin
    if Value > 0 then Exit('Inf') else Exit('-Inf');
  end;
  Result := FloatToStrF(Value, ffGeneral, Digits, 0, DotFormat);
end;

function FloatToFixDot(const Value: Double; Decimals: Integer): string;
begin
  if IsNan(Value) then Exit('NaN');
  if IsInfinite(Value) then
  begin
    if Value > 0 then Exit('Inf') else Exit('-Inf');
  end;
  Result := FloatToStrF(Value, ffFixed, 18, Decimals, DotFormat);
end;

procedure SplitEng(const Value: Double; out Mant: Double; out Prefix: string;
  SpiceStyle: Boolean);
const
  PrefStd: array[-5..4] of string = ('f', 'p', 'n', #$C2#$B5, 'm', '', 'k', 'M', 'G', 'T');
  PrefSpi: array[-5..4] of string = ('f', 'p', 'n', 'u', 'm', '', 'k', 'Meg', 'G', 'T');
var
  E3: Integer;
  A: Double;
begin
  A := Abs(Value);
  if (A = 0) or IsNan(A) or IsInfinite(A) then
  begin
    Mant := Value;
    Prefix := '';
    Exit;
  end;
  E3 := Floor(Log10(A) / 3);
  { Afrund-korrektion: 999.99k -> 1M }
  if A / IntPower(10, 3 * E3) >= 999.9995 then Inc(E3);
  if E3 < -5 then E3 := -5;
  if E3 > 4 then E3 := 4;
  Mant := Value / IntPower(10, 3 * E3);
  if SpiceStyle then Prefix := PrefSpi[E3] else Prefix := PrefStd[E3];
end;

function FormatEng(const Value: Double; const UnitStr: string; Digits: Integer): string;
var
  M: Double;
  P: string;
begin
  if IsNan(Value) then Exit('—');
  if IsInfinite(Value) then
  begin
    if Value > 0 then Exit('∞ ' + UnitStr) else Exit('-∞ ' + UnitStr);
  end;
  SplitEng(Value, M, P, False);
  Result := FloatToStrF(M, ffGeneral, Digits, 0, DotFormat);
  if (P <> '') or (UnitStr <> '') then
    Result := Result + ' ' + P + UnitStr;
end;

function FormatRKM(const Value: Double; Digits: Integer): string;
var
  M: Double;
  P, S: string;
  DotPos: Integer;
begin
  if IsNan(Value) or IsInfinite(Value) then Exit('?');
  SplitEng(Value, M, P, False);
  S := FloatToStrF(M, ffGeneral, Digits, 0, DotFormat);
  if P = '' then P := 'R';
  DotPos := Pos('.', S);
  if DotPos > 0 then
    Result := Copy(S, 1, DotPos - 1) + P + Copy(S, DotPos + 1, Length(S))
  else
    Result := S + P;
  if (P = 'R') and (DotPos = 0) then
    Result := S;  { hele ohm: '100' frem for '100R' }
end;

function FormatSpice(const Value: Double; Digits: Integer): string;
var
  M: Double;
  P: string;
begin
  if IsNan(Value) or IsInfinite(Value) then Exit('0');
  SplitEng(Value, M, P, True);
  Result := FloatToStrF(M, ffGeneral, Digits, 0, DotFormat) + P;
end;

initialization
  DotFormat := DefaultFormatSettings;
  DotFormat.DecimalSeparator := '.';
  DotFormat.ThousandSeparator := #0;

end.
