{ ============================================================================
  EE-Suite Pro  -  uEngine_Mod3_PDN.pas
  Modul 3 motor: Power Distribution Network (PDN).

  * Målimpedans (Smith/Novak):  Z_target = VDD * ripple% / 100 / dI
  * VRM-model:   Z_vrm = R_out + j*w*L_out  (flad + induktiv udgang)
  * Kondensatorbank (N ens kondensatorer parallelt):
        Z_bank = ( ESR + j*w*(ESL + L_mount) + 1/(j*w*C) ) / N
        SRF = 1 / (2*pi*sqrt((ESL + L_mount)*C))
  * Plan-par (strøm/jord) med areal a x b, afstand d:
        C_plane = eps0*epsr*a*b/d
        - Lumped:  Z = 1 / (j*w*C*(1 - j*tan d))
        - Kavitetsmodel (Okoshi; Lei, Techentin & Gilbert, IEEE T-AdvP 1999):
            Z(w) = j*w*mu0*d/(a*b) * SUM_m SUM_n  X_m^2 X_n^2 *
                   cos^2(k_xm*x) cos^2(k_yn*y) sinc^2(k_xm*w/2) sinc^2(k_yn*w/2)
                   / (k_xm^2 + k_yn^2 - k^2)
            k_xm = m*pi/a,  k_yn = n*pi/b,  X_0 = 1, X_m>0 = sqrt(2)
            k^2  = w^2*mu0*eps0*epsr*(1 - j*(tan d + 2*Rs/(w*mu0*d)))
            Rs = 1/(sigma*delta_s*(1-exp(-t/delta_s))) (tykt kobber: delta_s/d);
            (0,0)-modens tab er kun tan d (ingen lateral planstrøm)
          (x, y) er portens position og w dens (kvadratiske) bredde.
        Kavitetsresonanser:  f_mn = c/(2*sqrt(epsr)) * sqrt((m/a)^2 + (n/b)^2)
  * Samlet impedans set fra portens position: alle grene i parallel
        1/Z = 1/Z_vrm + SUM 1/Z_bank + 1/Z_plane
    (kondensatorerne antages monteret ved observationspunktet; den
    rumlige spredningsinduktans til fjerne kondensatorer indgår i L_mount).
  * Antiresonans-toppe findes som lokale maksima af |Z| (parabelforfinet
    i log-log), og frekvensbånd hvor |Z| > Z_target rapporteres.
  ============================================================================ }
unit uEngine_Mod3_PDN;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Math, Types, uComplex;

const
  PDNMaxBanks = 12;
  PDN_C0 = 299792458.0;
  PDN_MU0 = 4e-7 * Pi;
  PDN_EPS0 = 1.0 / (PDN_MU0 * PDN_C0 * PDN_C0);

type
  TCapBank = record
    Enabled: Boolean;
    Name: string;
    Count: Integer;
    C: Double;          { F pr. kondensator }
    ESR: Double;        { ohm pr. kondensator }
    ESL: Double;        { H pr. kondensator (komponent) }
    LMount: Double;     { H pr. kondensator (pads, vias, spredning) }
  end;

  TPDNInput = record
    VDD: Double;
    RipplePct: Double;
    DeltaI: Double;
    FMin, FMax: Double;
    NPts: Integer;
    VRMR, VRML: Double;
    Banks: array[0..PDNMaxBanks - 1] of TCapBank;
    PlaneOn: Boolean;
    CavityModel: Boolean;
    PlaneA, PlaneB, PlaneD: Double;   { m }
    PlaneEr, PlaneTanD: Double;
    PlaneSigma: Double;               { S/m (planernes kobber) }
    PlaneCuT: Double;                 { m, kobbertykkelse pr. plan }
    PortX, PortY, PortW: Double;      { m }
  end;

  TPDNPeak = record
    F: Double;
    Z: Double;
  end;

  TPDNBand = record
    F1, F2: Double;
    ZMax: Double;
  end;

  TCavityMode = record
    M, N: Integer;
    F: Double;
  end;

  TPDNResult = record
    OK: Boolean;
    Msg: string;
    ZTarget: Double;
    Freq: TDoubleDynArray;
    ZTot: array of Complex;
    ZMag: TDoubleDynArray;
    ZBankMag: array[0..PDNMaxBanks - 1] of TDoubleDynArray;
    ZPlaneMag: TDoubleDynArray;
    ZVRMMag: TDoubleDynArray;
    BankSRF: array[0..PDNMaxBanks - 1] of Double;
    BankCTot: array[0..PDNMaxBanks - 1] of Double;
    BankZMin: array[0..PDNMaxBanks - 1] of Double;    { ESR/N ved SRF }
    Peaks: array of TPDNPeak;
    Bands: array of TPDNBand;
    Modes: array of TCavityMode;
    PlaneC: Double;
    PlaneModesUsed: Integer;
    CTotal: Double;
    ZMax: Double;
    FZMax: Double;
    FirstViolation: Double;   { NaN hvis ingen }
    LMaxAtFMax: Double;       { tilladt samlet induktans ved FMax: Zt/(2*pi*FMax) }
  end;

function DefaultPDN: TPDNInput;
function PDNTargetZ(const VDD, RipplePct, DeltaI: Double): Double;
function BankZ(const B: TCapBank; const F: Double): Complex;
function BankSRF(const B: TCapBank): Double;
function PlaneCapacitance(const A, B, D, Er: Double): Double;
function CavityModes(const A, B, Er, FMax: Double; MaxCount: Integer): TPDNResult;
function PlaneZLumped(const P: TPDNInput; const F: Double): Complex;
function AnalyzePDN(const P: TPDNInput): TPDNResult;

implementation

function C(const Re, Im: Double): Complex; inline;
begin
  Result.re := Re;
  Result.im := Im;
end;

function CInv(const Z: Complex): Complex;
var
  D: Double;
begin
  D := Z.re * Z.re + Z.im * Z.im;
  if D = 0 then
    Result := C(1e30, 0)
  else
    Result := C(Z.re / D, -Z.im / D);
end;

function CAbs(const Z: Complex): Double; inline;
begin
  Result := Hypot(Z.re, Z.im);
end;

function Sinc(const X: Double): Double; inline;
begin
  if Abs(X) < 1e-8 then Result := 1 else Result := Sin(X) / X;
end;

function DefaultPDN: TPDNInput;

  procedure SetBank(i: Integer; const AName: string; ACount: Integer;
    const ACap, AESR, AESL, AMount: Double);
  begin
    Result.Banks[i].Enabled := True;
    Result.Banks[i].Name := AName;
    Result.Banks[i].Count := ACount;
    Result.Banks[i].C := ACap;
    Result.Banks[i].ESR := AESR;
    Result.Banks[i].ESL := AESL;
    Result.Banks[i].LMount := AMount;
  end;

var
  i: Integer;
begin
  Result := Default(TPDNInput);
  Result.VDD := 1.0;
  Result.RipplePct := 3;
  Result.DeltaI := 5;
  Result.FMin := 1e3;
  Result.FMax := 1e9;
  Result.NPts := 400;
  Result.VRMR := 2e-3;
  Result.VRML := 20e-9;
  for i := 0 to PDNMaxBanks - 1 do
  begin
    Result.Banks[i].Enabled := False;
    Result.Banks[i].Name := Format('Bank %d', [i + 1]);
    Result.Banks[i].Count := 1;
    Result.Banks[i].C := 100e-9;
    Result.Banks[i].ESR := 20e-3;
    Result.Banks[i].ESL := 0.5e-9;
    Result.Banks[i].LMount := 0.5e-9;
  end;
  SetBank(0, 'Bulk polymer 470u', 2, 470e-6, 10e-3, 2.5e-9, 1.0e-9);
  SetBank(1, 'MLCC 22u 0805', 4, 22e-6, 3e-3, 0.6e-9, 0.6e-9);
  SetBank(2, 'MLCC 1u 0402', 8, 1e-6, 10e-3, 0.35e-9, 0.4e-9);
  SetBank(3, 'MLCC 100n 0201', 12, 100e-9, 25e-3, 0.2e-9, 0.3e-9);
  Result.PlaneOn := True;
  Result.CavityModel := True;
  Result.PlaneA := 0.10;
  Result.PlaneB := 0.08;
  Result.PlaneD := 0.1e-3;
  Result.PlaneEr := 4.3;
  Result.PlaneTanD := 0.02;
  Result.PlaneSigma := 5.8e7;
  Result.PlaneCuT := 35e-6;
  Result.PortX := 0.025;
  Result.PortY := 0.020;
  Result.PortW := 0.5e-3;
end;

function PDNTargetZ(const VDD, RipplePct, DeltaI: Double): Double;
begin
  if DeltaI <= 0 then Exit(NaN);
  Result := VDD * RipplePct / 100 / DeltaI;
end;

function BankZ(const B: TCapBank; const F: Double): Complex;
var
  W, N: Double;
begin
  W := 2 * Pi * F;
  N := Max(B.Count, 1);
  Result := C(B.ESR / N, (W * (B.ESL + B.LMount) - 1 / (W * B.C)) / N);
end;

function BankSRF(const B: TCapBank): Double;
var
  L: Double;
begin
  L := B.ESL + B.LMount;
  if (L <= 0) or (B.C <= 0) then Exit(Infinity);
  Result := 1 / (2 * Pi * Sqrt(L * B.C));
end;

function PlaneCapacitance(const A, B, D, Er: Double): Double;
begin
  if D <= 0 then Exit(0);
  Result := PDN_EPS0 * Er * A * B / D;
end;

{ Returnerer resonanserne i Result.Modes (sorteret), ikke-(0,0) }
function CavityModes(const A, B, Er, FMax: Double; MaxCount: Integer): TPDNResult;
var
  m, n, i, j, Cnt: Integer;
  F, K: Double;
  T: TCavityMode;
begin
  Result := Default(TPDNResult);
  if (A <= 0) or (B <= 0) or (Er <= 0) then Exit;
  K := PDN_C0 / (2 * Sqrt(Er));
  Cnt := 0;
  for m := 0 to 40 do
    for n := 0 to 40 do
    begin
      if (m = 0) and (n = 0) then Continue;
      F := K * Sqrt(Sqr(m / A) + Sqr(n / B));
      if F > FMax then Continue;
      SetLength(Result.Modes, Cnt + 1);
      Result.Modes[Cnt].M := m;
      Result.Modes[Cnt].N := n;
      Result.Modes[Cnt].F := F;
      Inc(Cnt);
    end;
  { indsættelsessortering }
  for i := 1 to Cnt - 1 do
  begin
    T := Result.Modes[i];
    j := i - 1;
    while (j >= 0) and (Result.Modes[j].F > T.F) do
    begin
      Result.Modes[j + 1] := Result.Modes[j];
      Dec(j);
    end;
    Result.Modes[j + 1] := T;
  end;
  if Cnt > MaxCount then SetLength(Result.Modes, MaxCount);
  Result.OK := True;
end;

function PlaneZLumped(const P: TPDNInput; const F: Double): Complex;
var
  Cp, W: Double;
begin
  Cp := PlaneCapacitance(P.PlaneA, P.PlaneB, P.PlaneD, P.PlaneEr);
  W := 2 * Pi * F;
  { Y = j*w*C*(1 - j*tan d) = w*C*tan d + j*w*C }
  Result := CInv(C(W * Cp * P.PlaneTanD, W * Cp));
end;

procedure FindPeaks(var R: TPDNResult);
var
  i, Cnt: Integer;
  y0, y1, y2, dx, Off, LF, LZ: Double;
begin
  Cnt := 0;
  R.Peaks := nil;
  for i := 1 to High(R.ZMag) - 1 do
    if (R.ZMag[i] > R.ZMag[i - 1]) and (R.ZMag[i] >= R.ZMag[i + 1]) then
    begin
      { parabel gennem log|Z| over log f (ens log-afstand) }
      y0 := Ln(R.ZMag[i - 1]);
      y1 := Ln(R.ZMag[i]);
      y2 := Ln(R.ZMag[i + 1]);
      dx := Ln(R.Freq[i + 1] / R.Freq[i]);
      if Abs(y0 - 2 * y1 + y2) > 1e-15 then
        Off := 0.5 * (y0 - y2) / (y0 - 2 * y1 + y2)
      else
        Off := 0;
      Off := EnsureRange(Off, -1, 1);
      LF := Ln(R.Freq[i]) + Off * dx;
      LZ := y1 - 0.25 * (y0 - y2) * Off;
      SetLength(R.Peaks, Cnt + 1);
      R.Peaks[Cnt].F := Exp(LF);
      R.Peaks[Cnt].Z := Exp(LZ);
      Inc(Cnt);
    end;
end;

procedure FindBands(var R: TPDNResult);
var
  i, Cnt: Integer;
  Inside: Boolean;
  F1, ZM: Double;

  function Cross(i0: Integer): Double;
  var
    a, b: Double;
  begin
    { log-interpolation af krydsningen mellem i0 og i0+1 }
    a := Ln(R.ZMag[i0] / R.ZTarget);
    b := Ln(R.ZMag[i0 + 1] / R.ZTarget);
    if a = b then Exit(R.Freq[i0]);
    Result := R.Freq[i0] * Power(R.Freq[i0 + 1] / R.Freq[i0], a / (a - b));
  end;

begin
  R.Bands := nil;
  R.FirstViolation := NaN;
  if IsNan(R.ZTarget) then Exit;
  Cnt := 0;
  Inside := R.ZMag[0] > R.ZTarget;
  F1 := R.Freq[0];
  ZM := R.ZMag[0];
  for i := 0 to High(R.ZMag) - 1 do
  begin
    if Inside then ZM := Max(ZM, R.ZMag[i]);
    if (not Inside) and (R.ZMag[i + 1] > R.ZTarget) then
    begin
      Inside := True;
      F1 := Cross(i);
      ZM := R.ZMag[i + 1];
    end
    else if Inside and (R.ZMag[i + 1] <= R.ZTarget) then
    begin
      Inside := False;
      SetLength(R.Bands, Cnt + 1);
      R.Bands[Cnt].F1 := F1;
      R.Bands[Cnt].F2 := Cross(i);
      R.Bands[Cnt].ZMax := ZM;
      Inc(Cnt);
    end;
  end;
  if Inside then
  begin
    ZM := Max(ZM, R.ZMag[High(R.ZMag)]);
    SetLength(R.Bands, Cnt + 1);
    R.Bands[Cnt].F1 := F1;
    R.Bands[Cnt].F2 := R.Freq[High(R.Freq)];
    R.Bands[Cnt].ZMax := ZM;
    Inc(Cnt);
  end;
  if Cnt > 0 then R.FirstViolation := R.Bands[0].F1;
end;

function AnalyzePDN(const P: TPDNInput): TPDNResult;
var
  i, b, m, n, NM, NN, K: Integer;
  F, W, Kx, Ky, Er, Loss, Skin, Rs, K2r, K2i, Den, Pre: Double;
  Y, Zb, Zp, Sum: Complex;
  GF, KK: array of Double;      { geometrifaktor og k_mn^2 pr. mode }
  UsePlane: Boolean;
  Modes: TPDNResult;
begin
  Result := Default(TPDNResult);
  Result.OK := False;
  if (P.FMin <= 0) or (P.FMax <= P.FMin) then
  begin
    Result.Msg := 'Frekvensområdet skal opfylde 0 < f_min < f_max';
    Exit;
  end;
  if P.NPts < 10 then
  begin
    Result.Msg := 'Mindst 10 frekvenspunkter';
    Exit;
  end;
  if (P.VRMR < 0) or (P.VRML < 0) then
  begin
    Result.Msg := 'VRM-modellens R og L må ikke være negative';
    Exit;
  end;
  for b := 0 to PDNMaxBanks - 1 do
    if P.Banks[b].Enabled then
      if (P.Banks[b].C <= 0) or (P.Banks[b].ESR < 0) or (P.Banks[b].ESL < 0) or
         (P.Banks[b].LMount < 0) or (P.Banks[b].Count < 1) then
      begin
        Result.Msg := Format('Bank %d: C > 0, antal >= 1 og ESR/ESL/L_mount >= 0 kræves', [b + 1]);
        Exit;
      end;
  UsePlane := P.PlaneOn;
  if UsePlane and ((P.PlaneA <= 0) or (P.PlaneB <= 0) or (P.PlaneD <= 0) or (P.PlaneEr < 1)) then
  begin
    Result.Msg := 'Plan: a, b og d skal være > 0 og eps_r >= 1';
    Exit;
  end;
  Result.ZTarget := PDNTargetZ(P.VDD, P.RipplePct, P.DeltaI);
  Result.LMaxAtFMax := Result.ZTarget / (2 * Pi * P.FMax);
  SetLength(Result.Freq, P.NPts);
  SetLength(Result.ZTot, P.NPts);
  SetLength(Result.ZMag, P.NPts);
  SetLength(Result.ZPlaneMag, P.NPts);
  SetLength(Result.ZVRMMag, P.NPts);
  Result.CTotal := 0;
  for b := 0 to PDNMaxBanks - 1 do
  begin
    Result.BankSRF[b] := NaN;
    Result.BankCTot[b] := 0;
    Result.BankZMin[b] := NaN;
    if not P.Banks[b].Enabled then Continue;
    SetLength(Result.ZBankMag[b], P.NPts);
    Result.BankSRF[b] := BankSRF(P.Banks[b]);
    Result.BankCTot[b] := P.Banks[b].C * P.Banks[b].Count;
    Result.BankZMin[b] := P.Banks[b].ESR / P.Banks[b].Count;
    Result.CTotal := Result.CTotal + Result.BankCTot[b];
  end;

  { forberedelse af kavitetsmodellen }
  NM := 0;
  NN := 0;
  if UsePlane then
  begin
    Result.PlaneC := PlaneCapacitance(P.PlaneA, P.PlaneB, P.PlaneD, P.PlaneEr);
    Result.CTotal := Result.CTotal + Result.PlaneC;
    Modes := CavityModes(P.PlaneA, P.PlaneB, P.PlaneEr, P.FMax * 3, 16);
    Result.Modes := Modes.Modes;
    if P.CavityModel then
    begin
      if (P.PortW <= 0) or (P.PortX < 0) or (P.PortX > P.PlaneA) or
         (P.PortY < 0) or (P.PortY > P.PlaneB) then
      begin
        Result.Msg := 'Kavitetsmodel: porten skal ligge inden for planet og have bredde > 0';
        Exit;
      end;
      { sinc^2(k*w/2) dæmper modes med k > ca. 2*pi/w; summér til k*w/2 = 6*pi }
      NM := Min(Ceil(12 * P.PlaneA / P.PortW), 600);
      NN := Min(Ceil(12 * P.PlaneB / P.PortW), 600);
      while (NM + 1) * (NN + 1) > 160000 do
      begin
        NM := (NM * 9) div 10;
        NN := (NN * 9) div 10;
      end;
      SetLength(GF, (NM + 1) * (NN + 1));
      SetLength(KK, (NM + 1) * (NN + 1));
      K := 0;
      for m := 0 to NM do
      begin
        Kx := m * Pi / P.PlaneA;
        for n := 0 to NN do
        begin
          Ky := n * Pi / P.PlaneB;
          GF[K] := IfThen(m = 0, 1.0, 2.0) * IfThen(n = 0, 1.0, 2.0) *
            Sqr(Cos(Kx * P.PortX)) * Sqr(Cos(Ky * P.PortY)) *
            Sqr(Sinc(Kx * P.PortW / 2)) * Sqr(Sinc(Ky * P.PortW / 2));
          KK[K] := Kx * Kx + Ky * Ky;
          Inc(K);
        end;
      end;
      Result.PlaneModesUsed := K;
    end;
  end;

  Er := P.PlaneEr;
  for i := 0 to P.NPts - 1 do
  begin
    F := P.FMin * Power(P.FMax / P.FMin, i / (P.NPts - 1));
    W := 2 * Pi * F;
    Result.Freq[i] := F;
    Zb := C(P.VRMR, W * P.VRML);
    Result.ZVRMMag[i] := CAbs(Zb);
    if CAbs(Zb) > 0 then Y := CInv(Zb) else Y := C(1e30, 0);
    for b := 0 to PDNMaxBanks - 1 do
      if P.Banks[b].Enabled then
      begin
        Zb := BankZ(P.Banks[b], F);
        Result.ZBankMag[b][i] := CAbs(Zb);
        Y := Y + CInv(Zb);
      end;
    if UsePlane then
    begin
      if P.CavityModel then
      begin
        { Lederetab: Rs pr. plan med tykkelsesbegrænsning,
          tab-faktor 2*Rs/(w*mu0*d) (= delta_s/d for tykt kobber).
          (0,0)-mode bærer ingen lateral planstrøm og får kun tan d. }
        if (P.PlaneSigma > 0) and (P.PlaneCuT > 0) then
        begin
          Skin := 1 / Sqrt(Pi * F * PDN_MU0 * P.PlaneSigma);
          Rs := 1 / (P.PlaneSigma * Skin * (1 - Exp(-P.PlaneCuT / Skin)));
          Loss := P.PlaneTanD + 2 * Rs / (W * PDN_MU0 * P.PlaneD);
        end
        else
          Loss := P.PlaneTanD;
        K2r := W * W * PDN_MU0 * PDN_EPS0 * Er;
        Sum := C(0, 0);
        for K := 0 to High(GF) do
        begin
          { GF/(KK - k^2) med k^2 = K2r + j*K2i }
          if K = 0 then K2i := -K2r * P.PlaneTanD else K2i := -K2r * Loss;
          Den := Sqr(KK[K] - K2r) + Sqr(K2i);
          Sum.re := Sum.re + GF[K] * (KK[K] - K2r) / Den;
          Sum.im := Sum.im + GF[K] * K2i / Den;
        end;
        Pre := W * PDN_MU0 * P.PlaneD / (P.PlaneA * P.PlaneB);
        { Z = j*Pre*Sum }
        Zp := C(-Pre * Sum.im, Pre * Sum.re);
      end
      else
        Zp := PlaneZLumped(P, F);
      Result.ZPlaneMag[i] := CAbs(Zp);
      Y := Y + CInv(Zp);
    end
    else
      Result.ZPlaneMag[i] := NaN;
    Result.ZTot[i] := CInv(Y);
    Result.ZMag[i] := CAbs(Result.ZTot[i]);
  end;
  Result.ZMax := 0;
  for i := 0 to P.NPts - 1 do
    if Result.ZMag[i] > Result.ZMax then
    begin
      Result.ZMax := Result.ZMag[i];
      Result.FZMax := Result.Freq[i];
    end;
  FindPeaks(Result);
  FindBands(Result);
  Result.OK := True;
end;

end.
