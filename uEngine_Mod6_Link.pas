{ ============================================================================
  EE-Suite Pro  -  uEngine_Mod6_Link.pas
  Modul 6 motor: RF link budget og kaskadekoblet modtagerkæde.

  Link budget
  -----------
    λ = c/f
    EIRP [dBm]  = P_tx - L_kabel,tx + G_tx
    FSPL [dB]   = 20·log10(4π·d/λ)                     (Friis, fjernfelt)
    Log-afstand = FSPL(d0 = 1 m) + 10·n·log10(d/d0)
    To-stråle   = FSPL for d <= d_c, ellers 40·log10(d) - 20·log10(h_t·h_r)
                  med d_c = 4π·h_t·h_r/λ (overgangsafstanden; kurven er
                  kontinuert i d_c)
    P_rx [dBm]  = EIRP - L_bane - L_øvrige + G_rx - L_kabel,rx
    Støjgulv    = 10·log10(k·T_sys·B) + 30,  T_sys = T_ant + T0·(F - 1),
                  T0 = 290 K.  Med T_ant = 290 K giver det -174 dBm/Hz + NF.
    SNR         = P_rx - støjgulv
    Følsomhed   = støjgulv + SNR_krævet
    Fade margin = P_rx - følsomhed
    Eb/N0       = SNR + 10·log10(B/R_b)
    1. Fresnel-zones radius midt på strækningen: r1 = sqrt(λ·d/4).
  Maks. rækkevidde findes ved bisektion på log(d), så P_rx = følsomhed +
  krævet fade margin.

  Kaskade (Friis' støjformel og IP3)
  ----------------------------------
    F_tot = F1 + (F2-1)/G1 + (F3-1)/(G1·G2) + ...       (lineære størrelser)
    1/IIP3_tot = 1/IIP3_1 + G1/IIP3_2 + G1·G2/IIP3_3 + ... [mW]
    OIP3_tot = IIP3_tot + G_tot
    IIP3_i = OIP3_i - G_i (pr. trin)
    To-tone-test: P_out = P_in + G,  IM3_out = 3·P_out - 2·OIP3
    MDS (indgangsrefereret støjgulv) = -174 + 10·log10(B) + NF_tot
    SFDR = 2/3·(IIP3_tot - MDS)
  ============================================================================ }
unit uEngine_Mod6_Link;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Math, Types;

const
  KBoltz = 1.380649e-23;
  T0Ref = 290.0;
  CLight = 299792458.0;
  CascadeMaxStages = 10;

type
  TPropModel = (pmFreeSpace, pmLogDistance, pmTwoRay);

  TLinkInput = record
    F: Double;            { Hz }
    PtxDBm: Double;
    LtxDB: Double;        { kabel/connector-tab tx }
    GtxDBi: Double;
    GrxDBi: Double;
    LrxDB: Double;
    DistM: Double;
    Model: TPropModel;
    PLExp: Double;        { n for log-afstand }
    HtxM, HrxM: Double;   { antennehøjder for to-stråle }
    LMiscDB: Double;      { øvrige tab: atmosfære, regn, polarisering, krop ... }
    NFdB: Double;
    BW: Double;           { Hz }
    TAntK: Double;
    SNRReqDB: Double;
    RateBps: Double;      { 0 = vis ikke Eb/N0 }
    FadeReqDB: Double;
  end;

  TLinkResult = record
    OK: Boolean;
    Msg: string;
    Lambda: Double;
    EIRPdBm: Double;
    FSPLdB: Double;
    PathLossDB: Double;
    PrxAntDBm: Double;    { ved modtagerantennens klemmer (før G_rx) }
    PrxDBm: Double;       { ved modtagerindgangen }
    TSysK: Double;
    NoiseDBm: Double;
    NoiseDensDBmHz: Double;
    SNRdB: Double;
    SensDBm: Double;
    FadeMarginDB: Double;
    EbN0dB: Double;
    MaxRangeM: Double;    { NaN hvis ingen; Infinity hvis > søgegrænsen }
    Fresnel1M: Double;
    CrossoverM: Double;   { to-stråle d_c }
    Dist, Prx: TDoubleDynArray;
  end;

  TStage = record
    Name: string;
    Enabled: Boolean;
    GdB: Double;
    NFdB: Double;
    HasIP3: Boolean;
    OIP3dBm: Double;
  end;
  TStageArray = array of TStage;

  TCascadeInput = record
    Stages: TStageArray;
    BW: Double;
    SNRReqDB: Double;
    PinDBm: Double;       { to-tone, pr. tone }
    TAntK: Double;
  end;

  TStageResult = record
    Name: string;
    GCum, NFCum, IIP3Cum, OIP3Cum: Double;  { dBm/dB; Infinity = ideel }
    IIP3Stage: Double;
    NFContribPct, IP3ContribPct: Double;
    PoutDBm, NoiseOutDBm, IM3OutDBm: Double;
  end;

  TCascadeResult = record
    OK: Boolean;
    Msg: string;
    N: Integer;
    St: array of TStageResult;
    GTot, NFTot, TeK, IIP3Tot, OIP3Tot: Double;
    MDSdBm, SensDBm, SFDRdB: Double;
    NoiseInDBm: Double;          { kildestøj ved indgangen i B }
  end;

const
  PropModelNames: array[TPropModel] of string = ('Fri rum (Friis)', 'Log-afstand (eksponent n)',
    'To-stråle (plan jord)');

function DefaultLink: TLinkInput;
function LinkPathLoss(const I: TLinkInput; D: Double): Double;
function AnalyzeLink(const I: TLinkInput): TLinkResult;
function FSPL(F, D: Double): Double;

function DefaultCascade: TCascadeInput;
function AnalyzeCascade(const I: TCascadeInput): TCascadeResult;

function DBToLin(dB: Double): Double;
function LinToDB(X: Double): Double;

implementation

function DBToLin(dB: Double): Double;
begin
  Result := Power(10, dB / 10);
end;

function LinToDB(X: Double): Double;
begin
  if X <= 0 then Exit(-Infinity);
  if IsInfinite(X) then Exit(Infinity);
  Result := 10 * Log10(X);
end;

function FSPL(F, D: Double): Double;
begin
  Result := 20 * Log10(4 * Pi * D * F / CLight);
end;

function DefaultLink: TLinkInput;
begin
  Result.F := 2.44e9;
  Result.PtxDBm := 10;
  Result.LtxDB := 0.5;
  Result.GtxDBi := 2;
  Result.GrxDBi := 2;
  Result.LrxDB := 0.5;
  Result.DistM := 300;
  Result.Model := pmFreeSpace;
  Result.PLExp := 3;
  Result.HtxM := 2;
  Result.HrxM := 1.5;
  Result.LMiscDB := 3;
  Result.NFdB := 6;
  Result.BW := 1e6;
  Result.TAntK := 290;
  Result.SNRReqDB := 10;
  Result.RateBps := 1e6;
  Result.FadeReqDB := 15;
end;

function LinkPathLoss(const I: TLinkInput; D: Double): Double;
var
  Lam, Dc: Double;
begin
  Lam := CLight / I.F;
  case I.Model of
    pmLogDistance:
      if D <= 1 then Result := FSPL(I.F, D)
      else Result := FSPL(I.F, 1) + 10 * I.PLExp * Log10(D);
    pmTwoRay:
      begin
        Dc := 4 * Pi * I.HtxM * I.HrxM / Lam;
        if D <= Dc then Result := FSPL(I.F, D)
        else Result := 40 * Log10(D) - 20 * Log10(I.HtxM * I.HrxM);
      end;
  else
    Result := FSPL(I.F, D);
  end;
end;

function AnalyzeLink(const I: TLinkInput): TLinkResult;
var
  Fl, Gain, Need, Lo, Hi, Mid, D: Double;
  k: Integer;
begin
  Result := Default(TLinkResult);
  Result.MaxRangeM := NaN;
  Result.EbN0dB := NaN;
  Result.CrossoverM := NaN;
  if not ((I.F > 0) and (I.DistM > 0) and (I.BW > 0) and (I.NFdB >= 0) and (I.TAntK >= 0)) then
  begin
    Result.Msg := 'Kræver f > 0, afstand > 0, B > 0, NF >= 0 dB og T_ant >= 0 K.';
    Exit;
  end;
  if (I.Model = pmLogDistance) and not (I.PLExp > 0) then
  begin
    Result.Msg := 'Eksponenten n skal være > 0.';
    Exit;
  end;
  if (I.Model = pmTwoRay) and not ((I.HtxM > 0) and (I.HrxM > 0)) then
  begin
    Result.Msg := 'Antennehøjderne skal være > 0.';
    Exit;
  end;
  Result.Lambda := CLight / I.F;
  Result.EIRPdBm := I.PtxDBm - I.LtxDB + I.GtxDBi;
  Result.FSPLdB := FSPL(I.F, I.DistM);
  Result.PathLossDB := LinkPathLoss(I, I.DistM);
  Result.PrxAntDBm := Result.EIRPdBm - Result.PathLossDB - I.LMiscDB;
  Result.PrxDBm := Result.PrxAntDBm + I.GrxDBi - I.LrxDB;
  Fl := DBToLin(I.NFdB);
  Result.TSysK := I.TAntK + T0Ref * (Fl - 1);
  if Result.TSysK <= 0 then
  begin
    Result.Msg := 'Systemets støjtemperatur er 0 K (T_ant = 0 og NF = 0 dB).';
    Exit;
  end;
  Result.NoiseDensDBmHz := 10 * Log10(KBoltz * Result.TSysK) + 30;
  Result.NoiseDBm := Result.NoiseDensDBmHz + 10 * Log10(I.BW);
  Result.SNRdB := Result.PrxDBm - Result.NoiseDBm;
  Result.SensDBm := Result.NoiseDBm + I.SNRReqDB;
  Result.FadeMarginDB := Result.PrxDBm - Result.SensDBm;
  if I.RateBps > 0 then Result.EbN0dB := Result.SNRdB + 10 * Log10(I.BW / I.RateBps);
  Result.Fresnel1M := Sqrt(Result.Lambda * I.DistM / 4);
  if I.Model = pmTwoRay then Result.CrossoverM := 4 * Pi * I.HtxM * I.HrxM / Result.Lambda;

  { maks. rækkevidde: P_rx(d) = følsomhed + krævet margin }
  Gain := Result.EIRPdBm - I.LMiscDB + I.GrxDBi - I.LrxDB;
  Need := Result.SensDBm + I.FadeReqDB;
  Lo := 1e-3;
  Hi := 1e9;
  if Gain - LinkPathLoss(I, Hi) >= Need then Result.MaxRangeM := Infinity
  else if Gain - LinkPathLoss(I, Lo) < Need then Result.MaxRangeM := 0
  else
  begin
    for k := 1 to 200 do
    begin
      Mid := Sqrt(Lo * Hi);
      if Gain - LinkPathLoss(I, Mid) >= Need then Lo := Mid else Hi := Mid;
      if Hi / Lo < 1 + 1e-10 then Break;
    end;
    Result.MaxRangeM := Sqrt(Lo * Hi);
  end;

  { kurve P_rx(d) fra d/100 til 100·d (mindst 0,1 m) }
  SetLength(Result.Dist, 301);
  SetLength(Result.Prx, 301);
  Lo := Max(I.DistM / 100, 0.1);
  Hi := Max(I.DistM * 100, Lo * 10);
  if (not IsNan(Result.MaxRangeM)) and (not IsInfinite(Result.MaxRangeM)) and
     (Result.MaxRangeM > 0) then
    Hi := Max(Hi, Result.MaxRangeM * 3);
  for k := 0 to 300 do
  begin
    D := Exp(Ln(Lo) + (Ln(Hi) - Ln(Lo)) * k / 300);
    Result.Dist[k] := D;
    Result.Prx[k] := Gain - LinkPathLoss(I, D);
  end;
  Result.OK := True;
end;

{ ------------------------------------------------------------- kaskade }

function DefaultCascade: TCascadeInput;

  function S(const N: string; G, NF: Double; Has: Boolean; OIP3: Double): TStage;
  begin
    Result := Default(TStage);
    Result.Name := N;
    Result.Enabled := True;
    Result.GdB := G;
    Result.NFdB := NF;
    Result.HasIP3 := Has;
    Result.OIP3dBm := OIP3;
  end;

begin
  Result := Default(TCascadeInput);
  SetLength(Result.Stages, 5);
  Result.Stages[0] := S('Båndpasfilter', -1.5, 1.5, False, 0);
  Result.Stages[1] := S('LNA', 15, 1.2, True, 25);
  Result.Stages[2] := S('Mixer', -7, 7, True, 8);
  Result.Stages[3] := S('IF-forstærker', 20, 4, True, 30);
  Result.Stages[4] := S('IF-filter', -3, 3, False, 0);
  Result.BW := 1e6;
  Result.SNRReqDB := 10;
  Result.PinDBm := -50;
  Result.TAntK := 290;
end;

function AnalyzeCascade(const I: TCascadeInput): TCascadeResult;
var
  k, n: Integer;
  GLin, FTot, InvIIP3, Gi, Fi, IIP3i, Contrib, SumIP3, Pin: Double;
  FC, IC: array of Double;
begin
  Result := Default(TCascadeResult);
  if not (I.BW > 0) then
  begin
    Result.Msg := 'Båndbredden skal være > 0.';
    Exit;
  end;
  n := 0;
  for k := 0 to High(I.Stages) do
    if I.Stages[k].Enabled then Inc(n);
  if n = 0 then
  begin
    Result.Msg := 'Ingen aktive trin.';
    Exit;
  end;
  for k := 0 to High(I.Stages) do
    if I.Stages[k].Enabled then
    begin
      if IsNan(I.Stages[k].GdB) or IsNan(I.Stages[k].NFdB) or
         (I.Stages[k].HasIP3 and IsNan(I.Stages[k].OIP3dBm)) then
      begin
        Result.Msg := Format('Trin "%s" har en ugyldig værdi.', [I.Stages[k].Name]);
        Exit;
      end;
      if I.Stages[k].NFdB < 0 then
      begin
        Result.Msg := Format('Trin "%s": NF kan ikke være negativ.', [I.Stages[k].Name]);
        Exit;
      end;
    end;
  Result.N := n;
  SetLength(Result.St, n);
  SetLength(FC, n);
  SetLength(IC, n);
  GLin := 1;
  FTot := 1;
  InvIIP3 := 0;
  n := 0;
  for k := 0 to High(I.Stages) do
  begin
    if not I.Stages[k].Enabled then Continue;
    Gi := DBToLin(I.Stages[k].GdB);
    Fi := DBToLin(I.Stages[k].NFdB);
    FC[n] := (Fi - 1) / GLin;
    FTot := FTot + FC[n];
    if I.Stages[k].HasIP3 then
    begin
      IIP3i := DBToLin(I.Stages[k].OIP3dBm - I.Stages[k].GdB);
      IC[n] := GLin / IIP3i;
      InvIIP3 := InvIIP3 + IC[n];
      Result.St[n].IIP3Stage := I.Stages[k].OIP3dBm - I.Stages[k].GdB;
    end
    else
    begin
      IC[n] := 0;
      Result.St[n].IIP3Stage := Infinity;
    end;
    GLin := GLin * Gi;
    with Result.St[n] do
    begin
      Name := I.Stages[k].Name;
      GCum := LinToDB(GLin);
      NFCum := LinToDB(FTot);
      if InvIIP3 > 0 then IIP3Cum := -LinToDB(InvIIP3) else IIP3Cum := Infinity;
      if IsInfinite(IIP3Cum) then OIP3Cum := Infinity else OIP3Cum := IIP3Cum + GCum;
    end;
    Inc(n);
  end;
  Result.GTot := LinToDB(GLin);
  Result.NFTot := LinToDB(FTot);
  Result.TeK := T0Ref * (FTot - 1);
  if InvIIP3 > 0 then
  begin
    Result.IIP3Tot := -LinToDB(InvIIP3);
    Result.OIP3Tot := Result.IIP3Tot + Result.GTot;
  end
  else
  begin
    Result.IIP3Tot := Infinity;
    Result.OIP3Tot := Infinity;
  end;
  SumIP3 := InvIIP3;
  for k := 0 to n - 1 do
  begin
    if FTot > 1 then Result.St[k].NFContribPct := 100 * FC[k] / (FTot - 1)
    else Result.St[k].NFContribPct := 0;
    if SumIP3 > 0 then Result.St[k].IP3ContribPct := 100 * IC[k] / SumIP3
    else Result.St[k].IP3ContribPct := 0;
  end;
  { støj ved indgangen (kilde ved T_ant) og gennem kæden }
  Result.NoiseInDBm := 10 * Log10(KBoltz * I.TAntK * I.BW) + 30;
  if I.TAntK <= 0 then Result.NoiseInDBm := -Infinity;
  Result.MDSdBm := 10 * Log10(KBoltz * (I.TAntK + Result.TeK) * I.BW) + 30;
  if I.TAntK + Result.TeK <= 0 then Result.MDSdBm := -Infinity;
  Result.SensDBm := Result.MDSdBm + I.SNRReqDB;
  if IsInfinite(Result.IIP3Tot) or IsInfinite(Result.MDSdBm) then Result.SFDRdB := Infinity
  else Result.SFDRdB := 2 / 3 * (Result.IIP3Tot - Result.MDSdBm);
  { niveaudiagram }
  Pin := I.PinDBm;
  for k := 0 to n - 1 do
  begin
    Result.St[k].PoutDBm := Pin + Result.St[k].GCum;
    { udgangsstøj = (T_ant + T_e,kum)·k·B·G_kum }
    Contrib := DBToLin(Result.St[k].NFCum);
    Result.St[k].NoiseOutDBm := 10 * Log10(KBoltz * Max(I.TAntK + T0Ref * (Contrib - 1), 1e-30) *
      I.BW) + 30 + Result.St[k].GCum;
    if IsInfinite(Result.St[k].OIP3Cum) then Result.St[k].IM3OutDBm := -Infinity
    else Result.St[k].IM3OutDBm := 3 * Result.St[k].PoutDBm - 2 * Result.St[k].OIP3Cum;
  end;
  Result.OK := True;
end;

end.
