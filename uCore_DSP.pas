{ ============================================================================
  EE-Suite Pro  -  uCore_DSP.pas
  Kompleks matematik og simulering (bygger på FPC's uComplex).

  * Logaritmisk/lineær frekvensakse
  * Polynomier i s (stigende potenser), kaskade af 2.-ordens sektioner (SOS)
  * H(jw): magnitude [dB], fase [grader, udfoldet], group delay -dphi/dw
  * Numerisk step-respons (Tustin/bilineær diskretisering med oversampling)
  * Polynomie-rødder (Durand-Kerner + Newton-polering)
  * Radix-2 FFT/IFFT
  * Bilineær transformation (med frekvens-prewarp) til digitale biquads
  ============================================================================ }
unit uCore_DSP;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Math, Types, uComplex;

type
  TComplexArray = array of Complex;
  TPoly = Types.TDoubleDynArray;   { koefficienter, stigende potens af s }

  { Analog 2.-ordens sektion:  H(s) = (b2 s^2 + b1 s + b0) / (a2 s^2 + a1 s + a0)
    1.-ordens sektioner har a2 = b2 = 0. }
  TSOSection = record
    b0, b1, b2: Double;
    a0, a1, a2: Double;
  end;
  TSOSArray = array of TSOSection;

  { Digital biquad (normaliseret a0 = 1):
    y[n] = b0 x[n] + b1 x[n-1] + b2 x[n-2] - a1 y[n-1] - a2 y[n-2] }
  TDigitalBiquad = record
    b0, b1, b2, a1, a2: Double;
  end;
  TDigitalBiquadArray = array of TDigitalBiquad;

  TFreqResponse = record
    Freq: TDoubleDynArray;     { Hz }
    MagDB: TDoubleDynArray;    { dB }
    PhaseDeg: TDoubleDynArray; { grader, udfoldet }
    GroupDelay: TDoubleDynArray; { sekunder }
  end;

const
  TwoPi = 2.0 * Pi;

{ --- Frekvensakser --- }
function LogSpace(const FStart, FStop: Double; N: Integer): TDoubleDynArray;
function LinSpace(const A, B: Double; N: Integer): TDoubleDynArray;

{ --- Kompleks hjælp --- }
function CJ(const W: Double): Complex; inline;            { j*W }
function CMagDB(const Z: Complex): Double;
function CPhaseDeg(const Z: Complex): Double;

{ --- Polynomier --- }
function PolyEval(const P: TPoly; const S: Complex): Complex;
function PolyMul(const A, B: TPoly): TPoly;
function PolyRoots(const P: TPoly): TComplexArray;
function PolyFromRoots(const Roots: TComplexArray): TPoly; { reelle koef. }

{ --- Sektioner --- }
function MakeSOS(b2, b1, b0, a2, a1, a0: Double): TSOSection;
function SOSEval(const S: TSOSection; const SV: Complex): Complex;
function CascadeEvalS(const Sec: TSOSArray; const SV: Complex): Complex;
function CascadeEvalF(const Sec: TSOSArray; const F: Double): Complex;
function SOSIsFirstOrder(const S: TSOSection): Boolean;

{ --- Respons --- }
procedure UnwrapPhaseDeg(var Ph: TDoubleDynArray);
function GroupDelayFromPhase(const Freq, PhaseDegUnwrapped: TDoubleDynArray): TDoubleDynArray;
function SweepCascade(const Sec: TSOSArray; const Freq: TDoubleDynArray): TFreqResponse;
function SweepComplex(const Freq: TDoubleDynArray; const H: TComplexArray): TFreqResponse;

{ Første frekvens hvor MagDB krydser Level (lineær interpolation i log f).
  Søger fra StartIdx i retning Dir (+1/-1). Returnerer NaN hvis ingen. }
function FindLevelCrossing(const Freq, MagDB: TDoubleDynArray; const Level: Double;
  StartIdx, Dir: Integer): Double;

{ Numerisk step-respons af kaskaden. Tend [s], NOut output-punkter.
  Intern tidsskridt vælges <= 1/(40*w_max) for nøjagtighed. }
procedure StepResponse(const Sec: TSOSArray; const Tend: Double; NOut: Integer;
  out T, Y: TDoubleDynArray);

{ Foreslået simuleringstid ud fra langsomste pol: ~ (10*Q + 8)/w0 }
function SuggestStepTime(const Sec: TSOSArray): Double;

{ --- FFT --- }
procedure FFT(var Data: TComplexArray; Inverse: Boolean);

{ --- Bilineær transformation --- }
function BilinearSOS(const S: TSOSection; const Fs, FPrewarp: Double): TDigitalBiquad;
function DigitalBiquadEval(const D: TDigitalBiquad; const F, Fs: Double): Complex;

{ Pol-frekvens og Q for en sektion (2. orden). For 1. orden: Q = 0.5 notation -1 }
procedure SOSPoleParams(const S: TSOSection; out W0, Q: Double);

implementation

function LogSpace(const FStart, FStop: Double; N: Integer): TDoubleDynArray;
var
  i: Integer;
  L1, L2: Double;
begin
  Result := nil;
  if N < 2 then N := 2;
  SetLength(Result, N);
  L1 := Log10(Max(FStart, 1e-30));
  L2 := Log10(Max(FStop, 1e-30));
  for i := 0 to N - 1 do
    Result[i] := Power(10.0, L1 + (L2 - L1) * i / (N - 1));
end;

function LinSpace(const A, B: Double; N: Integer): TDoubleDynArray;
var
  i: Integer;
begin
  Result := nil;
  if N < 2 then N := 2;
  SetLength(Result, N);
  for i := 0 to N - 1 do
    Result[i] := A + (B - A) * i / (N - 1);
end;

function CJ(const W: Double): Complex;
begin
  Result.re := 0;
  Result.im := W;
end;

function CMagDB(const Z: Complex): Double;
var
  M: Double;
begin
  M := cmod(Z);
  if M < 1e-300 then
    Result := -6000.0
  else
    Result := 20.0 * Log10(M);
end;

function CPhaseDeg(const Z: Complex): Double;
begin
  Result := RadToDeg(ArcTan2(Z.im, Z.re));
end;

function PolyEval(const P: TPoly; const S: Complex): Complex;
var
  i: Integer;
begin
  Result := 0.0;
  for i := High(P) downto 0 do
    Result := Result * S + P[i];
end;

function PolyMul(const A, B: TPoly): TPoly;
var
  i, j: Integer;
begin
  Result := nil;
  if (Length(A) = 0) or (Length(B) = 0) then Exit;
  SetLength(Result, Length(A) + Length(B) - 1);
  for i := 0 to High(Result) do Result[i] := 0;
  for i := 0 to High(A) do
    for j := 0 to High(B) do
      Result[i + j] := Result[i + j] + A[i] * B[j];
end;

function PolyRoots(const P: TPoly): TComplexArray;
{ Durand-Kerner (Weierstrass) simultan iteration på normaliseret polynomium,
  efterfulgt af Newton-polering mod det originale polynomium. }
var
  N, i, j, Iter, Deg: Integer;
  A: TPoly;
  Z, ZNew: TComplexArray;
  Num, Den, Delta, dPv: Complex;
  MaxDelta, R: Double;
  DP: TPoly;
begin
  Result := nil;
  Deg := High(P);
  while (Deg > 0) and (P[Deg] = 0) do Dec(Deg);
  if Deg < 1 then Exit;
  N := Deg;
  SetLength(A, N + 1);
  for i := 0 to N do A[i] := P[i] / P[N];
  { Startgæt: punkter på cirkel med radius = Cauchy-grænse }
  R := 0;
  for i := 0 to N - 1 do R := Max(R, Power(Abs(A[i]), 1.0 / (N - i)));
  if R = 0 then R := 1;
  SetLength(Z, N);
  SetLength(ZNew, N);
  for i := 0 to N - 1 do
    Z[i] := R * cexp(cinit(0, TwoPi * i / N + 0.4));
  for Iter := 1 to 2000 do
  begin
    MaxDelta := 0;
    for i := 0 to N - 1 do
    begin
      Num := PolyEval(A, Z[i]);
      Den := 1.0;
      for j := 0 to N - 1 do
        if j <> i then Den := Den * (Z[i] - Z[j]);
      if cmod(Den) < 1e-300 then Den := cinit(1e-12, 1e-12);
      Delta := Num / Den;
      ZNew[i] := Z[i] - Delta;
      MaxDelta := Max(MaxDelta, cmod(Delta) / Max(1.0, cmod(Z[i])));
    end;
    for i := 0 to N - 1 do Z[i] := ZNew[i];
    if MaxDelta < 1e-15 then Break;
  end;
  { Newton-polering }
  SetLength(DP, N);
  for i := 1 to N do DP[i - 1] := A[i] * i;
  for i := 0 to N - 1 do
    for Iter := 1 to 5 do
    begin
      dPv := PolyEval(DP, Z[i]);
      if cmod(dPv) < 1e-300 then Break;
      Z[i] := Z[i] - PolyEval(A, Z[i]) / dPv;
    end;
  { Rens numerisk støj i imaginærdelen for reelle rødder }
  for i := 0 to N - 1 do
    if Abs(Z[i].im) < 1e-10 * Max(1.0, cmod(Z[i])) then Z[i].im := 0;
  Result := Z;
end;

function PolyFromRoots(const Roots: TComplexArray): TPoly;
var
  C: TComplexArray;
  i, j: Integer;
begin
  Result := nil;
  SetLength(C, Length(Roots) + 1);
  for i := 0 to High(C) do C[i] := 0.0;
  C[0] := 1.0;
  { (s - r) multiplikation, stigende potenser }
  for i := 0 to High(Roots) do
  begin
    for j := i + 1 downto 1 do
      C[j] := C[j - 1] - Roots[i] * C[j];
    C[0] := -Roots[i] * C[0];
  end;
  SetLength(Result, Length(C));
  for i := 0 to High(C) do Result[i] := C[i].re;
end;

function MakeSOS(b2, b1, b0, a2, a1, a0: Double): TSOSection;
begin
  Result.b0 := b0; Result.b1 := b1; Result.b2 := b2;
  Result.a0 := a0; Result.a1 := a1; Result.a2 := a2;
end;

function SOSEval(const S: TSOSection; const SV: Complex): Complex;
var
  N, D: Complex;
begin
  N := (S.b2 * SV + S.b1) * SV + S.b0;
  D := (S.a2 * SV + S.a1) * SV + S.a0;
  if cmod(D) < 1e-300 then
    Result := cinit(1e300, 0)
  else
    Result := N / D;
end;

function CascadeEvalS(const Sec: TSOSArray; const SV: Complex): Complex;
var
  i: Integer;
begin
  Result := 1.0;
  for i := 0 to High(Sec) do
    Result := Result * SOSEval(Sec[i], SV);
end;

function CascadeEvalF(const Sec: TSOSArray; const F: Double): Complex;
begin
  Result := CascadeEvalS(Sec, CJ(TwoPi * F));
end;

function SOSIsFirstOrder(const S: TSOSection): Boolean;
begin
  Result := (S.a2 = 0);
end;

procedure UnwrapPhaseDeg(var Ph: TDoubleDynArray);
var
  i: Integer;
  D, Offs: Double;
begin
  Offs := 0;
  for i := 1 to High(Ph) do
  begin
    Ph[i] := Ph[i] + Offs;
    D := Ph[i] - Ph[i - 1];
    while D > 180.0 do
    begin
      Ph[i] := Ph[i] - 360.0;
      Offs := Offs - 360.0;
      D := D - 360.0;
    end;
    while D < -180.0 do
    begin
      Ph[i] := Ph[i] + 360.0;
      Offs := Offs + 360.0;
      D := D + 360.0;
    end;
  end;
end;

function GroupDelayFromPhase(const Freq, PhaseDegUnwrapped: TDoubleDynArray): TDoubleDynArray;
{ tau_g = -dphi/dw. Central differens på ikke-ækvidistant gitter. }
var
  i, N: Integer;
  dPhi, dW: Double;
begin
  Result := nil;
  N := Length(Freq);
  SetLength(Result, N);
  if N < 2 then Exit;
  for i := 0 to N - 1 do
  begin
    if i = 0 then
    begin
      dPhi := PhaseDegUnwrapped[1] - PhaseDegUnwrapped[0];
      dW := Freq[1] - Freq[0];
    end
    else if i = N - 1 then
    begin
      dPhi := PhaseDegUnwrapped[N - 1] - PhaseDegUnwrapped[N - 2];
      dW := Freq[N - 1] - Freq[N - 2];
    end
    else
    begin
      dPhi := PhaseDegUnwrapped[i + 1] - PhaseDegUnwrapped[i - 1];
      dW := Freq[i + 1] - Freq[i - 1];
    end;
    if dW <> 0 then
      Result[i] := -(DegToRad(dPhi)) / (TwoPi * dW)
    else
      Result[i] := 0;
  end;
end;

function SweepComplex(const Freq: TDoubleDynArray; const H: TComplexArray): TFreqResponse;
var
  i, N: Integer;
begin
  N := Length(Freq);
  Result.Freq := Copy(Freq);
  SetLength(Result.MagDB, N);
  SetLength(Result.PhaseDeg, N);
  for i := 0 to N - 1 do
  begin
    Result.MagDB[i] := CMagDB(H[i]);
    Result.PhaseDeg[i] := CPhaseDeg(H[i]);
  end;
  UnwrapPhaseDeg(Result.PhaseDeg);
  Result.GroupDelay := GroupDelayFromPhase(Result.Freq, Result.PhaseDeg);
end;

function SweepCascade(const Sec: TSOSArray; const Freq: TDoubleDynArray): TFreqResponse;
var
  H: TComplexArray;
  i: Integer;
begin
  H := nil;
  SetLength(H, Length(Freq));
  for i := 0 to High(Freq) do
    H[i] := CascadeEvalF(Sec, Freq[i]);
  Result := SweepComplex(Freq, H);
end;

function FindLevelCrossing(const Freq, MagDB: TDoubleDynArray; const Level: Double;
  StartIdx, Dir: Integer): Double;
var
  i, j: Integer;
  t, L1, L2: Double;
begin
  Result := NaN;
  if Length(Freq) < 2 then Exit;
  StartIdx := EnsureRange(StartIdx, 0, High(Freq));
  i := StartIdx;
  while (i + Dir >= 0) and (i + Dir <= High(Freq)) do
  begin
    j := i + Dir;
    if ((MagDB[i] - Level) * (MagDB[j] - Level) <= 0) and (MagDB[i] <> MagDB[j]) then
    begin
      t := (Level - MagDB[i]) / (MagDB[j] - MagDB[i]);
      L1 := Log10(Freq[i]);
      L2 := Log10(Freq[j]);
      Exit(Power(10.0, L1 + t * (L2 - L1)));
    end;
    i := j;
  end;
end;

procedure SOSPoleParams(const S: TSOSection; out W0, Q: Double);
begin
  if S.a2 <> 0 then
  begin
    W0 := Sqrt(Abs(S.a0 / S.a2));
    if S.a1 <> 0 then
      Q := W0 * S.a2 / S.a1
    else
      Q := Infinity;
  end
  else if S.a1 <> 0 then
  begin
    W0 := Abs(S.a0 / S.a1);
    Q := -1;
  end
  else
  begin
    W0 := 0;
    Q := -1;
  end;
end;

function SuggestStepTime(const Sec: TSOSArray): Double;
var
  i: Integer;
  W0, Q, T: Double;
begin
  Result := 0;
  for i := 0 to High(Sec) do
  begin
    SOSPoleParams(Sec[i], W0, Q);
    if W0 <= 0 then Continue;
    if Q < 0 then
      T := 8.0 / W0
    else
      T := (10.0 * Q + 8.0) / W0;
    Result := Max(Result, T);
  end;
  if Result <= 0 then Result := 1e-3;
end;

function TustinCoeffs(const S: TSOSection; const K: Double): TDigitalBiquad;
{ s = K (z-1)/(z+1); K = 2/T eller prewarpet. Normaliseret med A0. }
var
  B0, B1, B2, A0, A1, A2, K2: Double;
begin
  K2 := K * K;
  B0 := S.b2 * K2 + S.b1 * K + S.b0;
  B1 := -2.0 * S.b2 * K2 + 2.0 * S.b0;
  B2 := S.b2 * K2 - S.b1 * K + S.b0;
  A0 := S.a2 * K2 + S.a1 * K + S.a0;
  A1 := -2.0 * S.a2 * K2 + 2.0 * S.a0;
  A2 := S.a2 * K2 - S.a1 * K + S.a0;
  if A0 = 0 then A0 := 1e-300;
  Result.b0 := B0 / A0;
  Result.b1 := B1 / A0;
  Result.b2 := B2 / A0;
  Result.a1 := A1 / A0;
  Result.a2 := A2 / A0;
end;

procedure StepResponse(const Sec: TSOSArray; const Tend: Double; NOut: Integer;
  out T, Y: TDoubleDynArray);
var
  WMax, W0, Q, DtOut, DtInt: Double;
  Sub, i, k, n, NS: Integer;
  D: TDigitalBiquadArray;
  X1, X2, Y1, Y2: array of Double;
  Xin, Yo: Double;
begin
  T := nil;
  Y := nil;
  if NOut < 2 then NOut := 2;
  SetLength(T, NOut);
  SetLength(Y, NOut);
  NS := Length(Sec);
  WMax := 0;
  for i := 0 to NS - 1 do
  begin
    SOSPoleParams(Sec[i], W0, Q);
    WMax := Max(WMax, W0);
    { Nuller kan også ligge højt (notch) – medtag dem i tidsskridtsvalg }
    if Sec[i].b2 <> 0 then
      WMax := Max(WMax, Sqrt(Abs(Sec[i].b0 / Sec[i].b2)));
  end;
  if WMax <= 0 then WMax := 1;
  DtOut := Tend / (NOut - 1);
  DtInt := 1.0 / (40.0 * WMax);
  Sub := Max(1, Ceil(DtOut / DtInt));
  { Begræns beregningsindsats (worst case ~ 4 mio. skridt) }
  if Int64(Sub) * NOut > 4000000 then Sub := Max(1, 4000000 div NOut);
  DtInt := DtOut / Sub;
  SetLength(D, NS);
  for i := 0 to NS - 1 do
    D[i] := TustinCoeffs(Sec[i], 2.0 / DtInt);
  SetLength(X1, NS); SetLength(X2, NS); SetLength(Y1, NS); SetLength(Y2, NS);
  for i := 0 to NS - 1 do
  begin
    X1[i] := 0; X2[i] := 0; Y1[i] := 0; Y2[i] := 0;
  end;
  T[0] := 0;
  Y[0] := 0;
  { Bemærk: for sektioner med direkte gennemgang (HP) giver y(0+) korrekt
    spring efter første skridt. }
  for n := 1 to NOut - 1 do
  begin
    for k := 1 to Sub do
    begin
      Xin := 1.0;
      for i := 0 to NS - 1 do
      begin
        Yo := D[i].b0 * Xin + D[i].b1 * X1[i] + D[i].b2 * X2[i]
              - D[i].a1 * Y1[i] - D[i].a2 * Y2[i];
        X2[i] := X1[i]; X1[i] := Xin;
        Y2[i] := Y1[i]; Y1[i] := Yo;
        Xin := Yo;
      end;
    end;
    T[n] := n * DtOut;
    Y[n] := Xin;
  end;
end;

procedure FFT(var Data: TComplexArray; Inverse: Boolean);
var
  N, i, j, k, M, Len: Integer;
  Ang: Double;
  W, WLen, U, V, Tmp: Complex;
begin
  N := Length(Data);
  if N < 2 then Exit;
  if (N and (N - 1)) <> 0 then
    raise Exception.Create('FFT: længden skal være en potens af 2');
  { Bit-reversal }
  j := 0;
  for i := 1 to N - 1 do
  begin
    M := N shr 1;
    while (j and M) <> 0 do
    begin
      j := j xor M;
      M := M shr 1;
    end;
    j := j or M;
    if i < j then
    begin
      Tmp := Data[i]; Data[i] := Data[j]; Data[j] := Tmp;
    end;
  end;
  Len := 2;
  while Len <= N do
  begin
    Ang := TwoPi / Len;
    if not Inverse then Ang := -Ang;
    WLen := cinit(Cos(Ang), Sin(Ang));
    i := 0;
    while i < N do
    begin
      W := 1.0;
      for k := 0 to (Len div 2) - 1 do
      begin
        U := Data[i + k];
        V := Data[i + k + Len div 2] * W;
        Data[i + k] := U + V;
        Data[i + k + Len div 2] := U - V;
        W := W * WLen;
      end;
      Inc(i, Len);
    end;
    Len := Len shl 1;
  end;
  if Inverse then
    for i := 0 to N - 1 do
      Data[i] := Data[i] / N;
end;

function BilinearSOS(const S: TSOSection; const Fs, FPrewarp: Double): TDigitalBiquad;
var
  K, Wp: Double;
begin
  if (FPrewarp > 0) and (FPrewarp < 0.5 * Fs) then
  begin
    Wp := TwoPi * FPrewarp;
    K := Wp / Tan(Wp / (2.0 * Fs));
  end
  else
    K := 2.0 * Fs;
  Result := TustinCoeffs(S, K);
end;

function DigitalBiquadEval(const D: TDigitalBiquad; const F, Fs: Double): Complex;
var
  Z1, Z2: Complex;
begin
  Z1 := cexp(cinit(0, -TwoPi * F / Fs));
  Z2 := Z1 * Z1;
  Result := (D.b0 + D.b1 * Z1 + D.b2 * Z2) / (1.0 + D.a1 * Z1 + D.a2 * Z2);
end;

end.
