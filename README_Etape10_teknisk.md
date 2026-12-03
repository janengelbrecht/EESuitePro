# EE-Suite Pro – Etape 10 (Modul 1–12, Værktøjer og interaktiv brugermanual)

> **Etape 14-tillæg:** Ny kerneenhed `uCore_WorstCase` (`TWCSettings`, `TWCVar`, `WCAnalyze` med hjørner over tolerance og TK ved T_min/25 °C/T_max, følsomhed, dominerende bidrag og RSS; JSON under `settings.worstCase`). `TEEModuleFrame.SetGlobalWorstCase` og knappen *Worst-case...* (`Ctrl+W`) i hovedformen. Motorfunktioner: `VDivWorstCase` (uEngine_Tools), `I2CWorstCase` (Mod10), `T555WorstCase` og `ZenerWorstCase` (Mod9), `NTCWorstCase` (Mod8; nye felter `NTCTolPct`, `BetaTolPct`, nøgler `n_tol`, `n_btol`) og UVLO via `TChargeInput.WC`/`IHystTolPct` (Mod11, nøgle `c_itol`). Zenerens TK har nøglen `z_tc`. Se README.md, afsnit 5.4.
>
> **Etape 13-tillæg:** `uEngine_Mod1_FilterOpAmp`: `TFilterSpec` har nye felter (`SupplyMode`, `VPos`, `VNeg`, `VRefMode`, `VRefOwn`, `OutHeadLo/Hi`, `CMHeadLo/Hi`, `EnV`, `InA`, `FcEn`, `FcIn`, `TempC`, `NoiseAuto`, `NoiseF1/F2`, `RBias`, `FLow`; JSON-nøgler `supplyMode`, `vPos` … `fLow`). `AnalyzeFilterRobust` giver `TFilterRobust` (knudeforstærkninger, maks. indgangsamplitude, støj via adjungeret MNA, SNR, DR og bias-kondensatorer); `FilterRobustText` til rapporten. `uUI_Mod1_FilterOpAmp`: grupperne *Forsyning og udgangssving* og *Støjberegning* og resultatfanen *Støj & sving*. `uEngine_Mod9_Discrete`: `TSOAInput`, `AnalyzeSOA`, `SOAZth` (Z_th fra SOA, RK4-simulering og T_j-superposition); `uUI_Mod9_Discrete`: under-fanen *SOA & inrush* (nøgler `s_*`). Se README.md, afsnit 7.1.4, 7.9.7 og 10.
>
> **Etape 12-tillæg:** `uEngine_Tools`/`uUI_Tools`: 12. under-fane *Feedback-deler* (`TFBInput`, `AnalyzeFB`, `EvalFBPair`; JSON-nøgler `fb_*`). `uEngine_Mod7_MixedSignal`: `TAAInput`, `AnalyzeAA` (bruger `EstimateAllOrders` fra Modul 1); `uUI_Mod7_MixedSignal`: gruppen *Anti-aliasing-krav → filterorden* (nøgler `aa_*`) med *Send til Modul 1*. `uUI_ModuleBase`: `SendToModule`/`ReceiveData` og `TModuleSendEvent`; `uMainForm.ModuleSend` finder målmodulet ud fra `ModuleID`. `uUI_Mod1_FilterOpAmp.ReceiveData` tager `kind = 'orderreq'`. `uEngine_Mod12_ControlPLL`: `Saturate`, `UMin`, `UMax`, `PIDStepCoefs`, struktureret digital PID med betinget integration, `YW/UW` (uden anti-windup); C-headeren har `EE_CTRL_U_MIN/U_MAX`, `EE_CTRL_I_C0/I_C1/D_A/D_B` og `ee_ctrl_step()` (nøgler `d_sat`, `d_umin`, `d_umax`). `uEngine_Mod8_Sensors`: `TNTCParSource`, `ParT0C`, `ParOwn`, `RLinErrNone/RLinErrPar` (nøgler `n_parsrc`, `n_part0`, `n_parown`). `uEngine_Mod1_FilterOpAmp`: `LandenSeq` fører komplementet eksakt (elliptiske filtre korrekte op til mindst 160 dB). Se README.md, afsnit 6.12, 7.7.2, 7.8.2, 7.12.1 og 10.

> **Etape 11-tillæg:** `uEngine_Mod1_FilterOpAmp` har fået ordensberegning ud fra tolerance-skema (`TOrderReq`, `EstimateOrder`, `EstimateAllOrders`, `OrderAnalytic`, `OrderSelectivity`, `OrderReportText`, JSON-nøglen `krav` i Modul 1-sektionen). `uUI_Mod1_FilterOpAmp` har gruppen *Krav (tolerance-skema) → nødvendig orden*, overførsel til designet og tolerance-skema i Bode-plottet. Pasbånd-ripple er nu et frit tal i dB i stedet for en liste. Se README.md, afsnit 7.1 og 10.2.

Hardware, Analog, RF & PCB Engineering Suite i Free Pascal / Lazarus.
100 % kodebaseret GUI (ingen .lfm), kun LCL + FCL + TAChart.

## Filstruktur

| Fil | Indhold |
|---|---|
| `EESuitePro.lpi` | Lazarus-projekt (åbn denne) |
| `EESuitePro.lpr` | Program-entry, High-DPI (`Application.Scaled`) |
| `uCore_UnitParser.pas` | Parsing/formattering af ingeniørværdier (4k7, 4R7, 100n, 1Meg, µ/Ω, komma-decimal), SPICE-format |
| `uCore_ESeries.pas` | E6–E192, nærmeste/op/ned, afvigelse, bedste serie/parallel-kombination |
| `uCore_DSP.pas` | Kompleks matematik, polynomier og rødder, SOS-kaskader, sweep, group delay, step-respons, FFT, bilinear transform |
| `uCore_Export.pas` | SPICE-netliste, C-header-writer, BOM (CSV/Markdown), JSON-projektfiler |
| `uEngine_Mod1_FilterOpAmp.pas` | Modul 1 motor: filterprototyper, syntese af kredsløb, MNA-løser, Monte Carlo, eksport, op-amp-bibliotek |
| `uEngine_Mod2_FieldSolver.pas` | Modul 2: 2D Laplace-feltløser (ikke-uniformt gitter, SOR) for enkelt- og koblede linjer |
| `uEngine_Mod2_PCBSI.pas` | Modul 2: impedans (lukkede formler), tab/S-parametre, ruhed, fiber weave skew, meander, RLGC |
| `uEngine_Mod2_Thermal.pas` | Modul 2: IPC-2152/IPC-2221-strømbæreevne, Onderdonk fusing, vias, spiralspoler |
| `uUI_Mod2_PCBSI.pas` | Modul 2 GUI: seks faner (impedans, tab, timing, strøm, vias, spiralspole) |
| `uEngine_Mod3_PDN.pas` | Modul 3: målimpedans, kondensatorbanker, VRM, plan-par (lumped og kavitetsmodel), antiresonanser |
| `uEngine_Mod3_SMPS.pas` | Modul 3: buck/boost/buck-boost/flyback (CCM/DCM), små-signal-plant, Type II/III-kompensation |
| `uEngine_Mod3_Power.pas` | Modul 3: RC-snubber (måling eller L/C, ringe-simulering) og termisk kæde med Foster-netværk |
| `uUI_Mod3_PDNSMPS.pas` | Modul 3 GUI: fem faner (PDN, SMPS-effekttrin, kompensation, snubber, termik) |
| `uEngine_Mod4_EMC.pas` | Modul 4: knæfrekvens og trapez-spektrum, CISPR 32/FCC 15-grænser, DM/CM-udstråling, crosstalk (NEXT/FEXT), skærmning (Schelkunoff + åbninger), ferritperle, CM-drossel |
| `uEngine_Mod4_ESD.pas` | Modul 4: IEC 61000-4-2 Heidler-strømkilde, tidssimulering af ESD-netværk (TVS, spor, IC-pin), gnistgab |
| `uUI_Mod4_EMC.pas` | Modul 4 GUI: syv faner (knæfrekvens, udstråling, crosstalk, skærmning, ferritperle, CM-drossel, ESD) |
| `uEngine_Mod5_HV.pas` | Modul 5: creepage/clearance efter IEC 62368-1/60664-1, IEC 60601-1, IEC 61010-1 og IPC-2221B, højdekorrektion, slidser, Paschen |
| `uUI_Mod5_HV.pas` | Modul 5 GUI: tre faner (creepage & clearance, slids/fræsning, Paschen) |
| `uEngine_Mod6_Match.pas` | Modul 6: L-, Pi- og T-tilpasning fra kompleks Z_S til Z_L, E-serie, ABCD-frekvensrespons, Smith-vej |
| `uEngine_Mod6_Link.pas` | Modul 6: link budget (Friis, log-afstand, to-stråle) og kaskade (Friis' støjformel, IIP3/OIP3, SFDR) |
| `uUI_Mod6_RF.pas` | Modul 6 GUI: tre faner (impedanstilpasning med Smith-diagram, link budget, kaskade) |
| `uEngine_Mod7_MixedSignal.pas` | Modul 7: ENOB-budget (kvantisering, jitter, termisk støj, DNL/INL, SFDR), S&H-indsvingning (analytisk to-polet model), referencebudget, oversampling og dither |
| `uUI_Mod7_MixedSignal.pas` | Modul 7 GUI: fire faner (ENOB, S&H-indsvingning, reference, oversampling) |
| `uEngine_Mod8_Sensors.pas` | Modul 8: Wheatstone-bro, NTC (β og Steinhart-Hart), Pt100/Pt1000 (Callendar-Van Dusen), termoelementer (NIST ITS-90, type K/J/T/E/N), 4-20 mA-sløjfe, støj og lock-in |
| `uUI_Mod8_Sensors.pas` | Modul 8 GUI: fire faner (Wheatstone-bro, temperatur med NTC/Pt100/termoelement, 4-20 mA, støj & lock-in) |
| `uEngine_Mod9_Discrete.pas` | Modul 9: MOSFET-gate-drev og tab med termisk løbskhed, BJT-mætning, spoler (A_L eller kernegeometri, luftgab med fringing, J, skin-dybde og Litz), Pierce-oscillator, NE555/CMOS-555, Zener-shunt og LDO |
| `uUI_Mod9_Discrete.pas` | Modul 9 GUI: fire faner (MOSFET & BJT, spoler & magnetik, Pierce & 555, Zener & LDO) |
| `uEngine_Mod10_DigitalIO.pas` | Modul 10: I²C pull-up-vindue (Sm/Fm/Fm+), RS-485 fail-safe og CAN-terminering, logikniveauer og støjmargin, N-MOSFET-niveauskifter, RC-reset og debounce med Schmitt-trigger |
| `uUI_Mod10_DigitalIO.pas` | Modul 10 GUI: fire faner (I²C pull-up, RS-485/CAN, logikniveauer, reset & debounce) |
| `uEngine_Mod11_Battery.pas` | Modul 11: strømprofil med op til 10 tilstande, fem batterikemier med temperatur- og selvafladningsmodel, levetid, pulslast med bulk-/superkondensator (eksakt stykvis eksponentiel simulering), ladestrøm (R_prog), NTC-deler til JEITA og UVLO med hysterese |
| `uUI_Mod11_Battery.pas` | Modul 11 GUI: tre faner (strømprofil, pulslast, ladning/NTC/UVLO) |
| `uEngine_Mod12_ControlPLL.pas` | Modul 12: P/PI/PID (parallel- eller standardform, derivatfilter), analog op-amp-realisering i E-serie, Tustin/Backward Euler, lukket sløjfe mod 1./2. ordens proces med dødtid (RK4), Bode og marginer, SIMC-tuning; PLL-loopfilter 2. og 3. orden (Banerjee), spurs og låsetid |
| `uUI_Mod12_ControlPLL.pas` | Modul 12 GUI: to faner (PID, PLL) |
| `uUI_ModuleBase.pas` | Fælles basisklasse for moduler + DPI-hjælpere, edit-felter, TAChart-opsætning (log-akse) |
| `uUI_Mod1_FilterOpAmp.pas` | Modul 1 GUI: filterdesigner og op-amp-bibliotek |
| `uEngine_Tools.pas` | Værktøjsmotor (uden LCL): AWG-tabel, effekt- og niveauomregning, dB-typer, Y↔Δ (kompleks), Pi/T/Bridged-T/L-dæmpningsled med nodeløser, n-modstands spændingsdeler (Thomas-algoritme) og 2-R-optimering, strømdeler, RC-attenuator, effekttab/køleplade, batteri-hurtigestimat, RC-tid/Schmitt, NE555, kabelfald, passive RC/RL/LC-filtre |
| `uUI_Tools.pas` | Værktøjer-fanen: 11 hurtigberegnere i under-faner (enheder & E-serie, dB, Y-Δ & dæmpningsled, spændingsdeler, strømdeler, RC-attenuator, effekttab & køling, batterilevetid, RC-tid & NE555, kabelfald, passive filtre) |
| `uUI_Help.pas` | Interaktiv brugermanual: 15 kapitler med 56 sektioner, indholdstræ, læserude med overskrifter, formelbokse, noter, advarsler og tabeller, links med historik (Tilbage/Frem), fuldtekstsøgning og HTML-eksport |
| `uMainForm.pas` | Hovedvindue: menu, global toolbar, faner for alle 12 moduler, Hjælp-menu og F1 |

Motor-units (`uEngine_*`, `uCore_*`) har ingen afhængighed til LCL-GUI og kan genbruges i konsol-/testprogrammer.

## Opsætning i Lazarus

1. Lazarus 2.2 eller nyere (testet med Lazarus 3.0 / FPC 3.2.2).
2. Åbn `EESuitePro.lpi` (Projekt → Åbn projekt).
3. Tryk **F9**. Pakken `TAChartLazarusPkg` følger med Lazarus og er allerede angivet som afhængighed.
4. Lazarus genererer selv `EESuitePro.res` ved første build.

## Modul 1: Op-amp & aktive filtre

- Filtre: lavpas, højpas, båndpas og båndstop. Typer: Butterworth, Chebyshev I, Bessel, Invers Chebyshev og Elliptisk. Ordenen kan sættes manuelt eller beregnes ud fra specifikationen.
- Topologier: Sallen-Key, MFB, inverterende 1. orden, KHN state-variable, Tow-Thomas og Twin-T notch (med bootstrap-Q).
- Komponentværdier: lås C eller lås R, og afrund til den valgte E-serie. Q-sortering og fordeling af gain over trinene.
- Analyse: komponentværdierne simuleres i en MNA-løser, med ideel op-amp eller GBW-model. Der vises Bode-plot, group delay, step-respons og pol/nul-diagram.
- Monte Carlo: uniform eller gaussisk fordeling, vist som envelope i Bode-plottet.
- Eksport: SPICE (.cir med op-amp-subkredsløb), BOM, C-header med digitale biquads (standard- og CMSIS-format) og JSON-projektfil.
- Op-amp-bibliotek med 13 standardkoblinger: inverterende, ikke-inverterende, summerende, differens, instrumenteringsforstærker, TIA, current-sense, Howland, præcisionsensretter, peak-detektor, komparator med hysterese, støjberegning og Riso-stabilisering.

## Modul 2: High-Speed PCB & SI

- **Impedans**: microstrip, embedded microstrip, stripline, asymmetrisk stripline, edge-coupled (microstrip og stripline), broadside-coupled stripline og GCPW. Viser Z0/Zdiff, Z0e/Z0o, εeff og ps/mm.
  - Lukkede formler: Hammerstad-Jensen med Kirschning-Jansen-dispersion, Wheeler-stripline og Kirschning-Jansen til koblet microstrip. Koblet stripline bruger Cohn, og GCPW bruger konform afbildning. De er kalibreret mod feltløseren.
  - Knappen "Kør 2D feltløser" løser tværsnittet numerisk. Broadside bruger altid feltløseren.
  - Solder mask, kobberruhed (Hammerstad, Groisse, Huray) og syntese af bredden ud fra mål-impedansen.
- **Tab og S-parametre**: leder- og dielektrisk tab i dB/in op til 20 GHz. Ledertabet bruger Wheelers inkrementelle induktans med skin-effekt og ruhed. Dielektrikum bruger Djordjevic-Sarkar eller konstant tanδ. S21/S11 beregnes med RLGC → ABCD; differentielle par bruger odd-mode mod Zref/2.
- **Timing og skew**: fiber weave skew beregnes med Lichtenecker-blanding og rotationsvinkel. Meander-designeren giver antal U-sving og koblingsfejl.
- **Strøm (IPC-2152)**: grundformlen fra Brooks & Adam (2015), korrigeret for printtykkelse, kobbervægt, afstand til plan, substrat (FR-4, Rogers, PTFE, IMS, Al₂O₃) og luft/vakuum. Desuden ΔV, I²R-tab og Onderdonk fusing-strøm. IPC-2221 vises til sammenligning.
- **Vias**: L, C, resonans og TDR-impedans. Desuden stub-|S21|, antipad, stitching-afstand (λ/20), via-arrays (Grover gensidig induktans) og termiske vias.
- **Spiralspole**: cirkulær, kvadratisk og hexagonal. L beregnes med Mohan og Wheeler, Q med skin-effekt, og SRF ud fra kapacitansen til planet.
- **Eksport**: SPICE-netlisten har linjen som RLGC-stige med 20 sektioner pr. bølgelængde ved fmax. R, L, G og C er fastfrosset ved referencefrekvensen. Den kører i både ngspice og LTspice. C-header indeholder EE_PCB_*-defines.

### Nøjagtighed (lukket formel mod 2D-feltløser, εr = 4,2, w/h 0,5–4, t/h 0,05–0,2)

| Struktur | Største afvigelse |
|---|---|
| Microstrip | 1,4 % |
| Stripline | 1,1 % |
| Asymmetrisk stripline | 2,4 % |
| Embedded microstrip | 2,5 % |
| Koblet microstrip (Zdiff) | 2,1 % |
| Koblet stripline (Zdiff) | 5,2 % (ekstrem geometri, typisk < 2 %) |
| GCPW | 2,9 % |
| Med solder mask | 1,8–4,4 % |

Feltløseren selv konvergerer inden for ca. 0,3 %.

### Kilder til IPC-2152-modellen

- D. Brooks & J. Adam, *PCB Trace and Via Currents and Temperatures: The Complete Analysis* (2015), og deres artikler i PCD&F og Bodo's Power (2011).
- Brooks' kurver for afstand til plan er brugt til at kalibrere planmodellen: forholdet 0,355 og 0,505 gengives som 0,364 og 0,497.

## Modul 3: PDN & Power Electronics

- **PDN**: Z_target = VDD · ripple% / ΔI. Op til 12 kondensatorbanker i en redigerbar tabel (antal, C, ESR, ESL, monteringsinduktans) med SRF pr. bank. VRM-model (R + L). Plan-par som lumped kapacitans eller som kavitetsmodel (Okoshi/Lei dobbeltsum med dielektrisk tab og kobbertab), der giver cavity-resonanserne f_mn i Z(f). Plot af |Z| op til 1 GHz med Z_target, de enkelte banker og planet. Antiresonans-toppe og bånd hvor Z_target overskrides listes.
- **SMPS-effekttrin**: synkron buck, boost, inverterende buck-boost og flyback. L dimensioneres til CCM (ripple-forhold r ved værste Vin) eller DCM (faktor · L_krit), eller angives fast. For Vin min/nom/max beregnes tilstand (CCM/DCM), duty cycle med tab, I_L, ΔI, topstrøm, RMS for spole, kontakt, ensretter og kondensatorer, spændingsstress, ripple fra C, ESR og ESL, C_min/ESR_max/ESL_max og et tabsbudget. Flyback-omsætning kan beregnes ud fra D_max. Strømkurver vises for to perioder.
- **Kompensation**: spændingsstyret PWM med Type II eller Type III (K-faktor, Venable). Plant-modeller: eksakt gennemsnitsmodel for buck, kanonisk model med højreplan-nul for boost/buck-boost/flyback i CCM og reduceret orden i DCM. Komponenterne kan afrundes til E-serie, og sløjfens f_c, fasemargin og forstærkningsmargin aflæses af den faktiske kurve.
- **RC-snubber**: L_p og C_p fra to målinger (f0 og f1 med kendt C_add) eller direkte. R_s = k_R · Z0, C_s = k_C · C_p, tab C_s·V²·f_sw, dæmpning fra polerne og en tidssimulering med og uden snubber.
- **Termik**: T_J = T_A + P(R_θJC + R_θCS + R_θSA), krævet køleplade og maks. effekt. Pulserende last med 4-leds Foster-netværk (eksakt stationær topværdi for pulstog), Z_th-kurver for D = 0–0,5 og T_J(t).
- **Eksport**: SPICE-netliste med PDN-netværket (I-kilde, V(pdn) = Z) og kompensatoren med ideel fejlforstærker. BOM med spole, C_out, kompensations- og snubberkomponenter (R3xx/C3xx). C-header med EE_PDN_*, EE_SMPS_* og EE_THERM_*.

### Afprøvning af Modul 3 i ngspice

| Kontrol | Resultat |
|---|---|
| PDN-netværk (4 banker, VRM, plan) ved 6 frekvenser | identisk med motoren (7 betydende cifre) |
| Type III-kompensator Zf/Zin | 56,443 mod 56,444 V/V ved 100 Hz, ens ved alle frekvenser |
| Buck Gvd (gennemsnitsmodel) | identisk i amplitude og fase |
| Boost Gvd mod stor-signal-gennemsnitsmodel (B-kilder) | fase inden for 0,1°, amplitude inden for 0,8 % (kanonisk model ser bort fra DCR i DC-forstærkningen) |
| RC-snubber oversving | 65,86 V i ngspice mod 65,86 V i motoren (37,2 %) |
| Kavitetsmodel, konvergens | 0,2 % ændring ved 5,6 gange flere modes, går mod 1/(jωC) ved lave frekvenser |

## Modul 4: EMC, EMI & ESD

- **Knæfrekvens**: f_knee = 0,5/t_r, båndbredde (0,35/t_r), kritisk længde og trapez-spektrum med de to knæk (1/πτ og 1/πt_r) samt de enkelte harmoniske.
- **Udstråling**: differential-mode-udstråling fra sløjfeareal (E = 263·10⁻¹⁶·f²·A·I/r) og common-mode fra kabel (antennelængde begrænset til λ/4). Kurven sammenlignes med CISPR 32 / FCC 15 klasse A og B, omregnet til den valgte måleafstand. Største tilladte CM-strøm og værste margin vises.
- **Crosstalk**: NEXT og FEXT for koblet microstrip/stripline ud fra Lm/L og Cm/C (fra Modul 2's even/odd-impedanser). Kurve over afstand/bredde fra 0,25 til 6.
- **Skærmning**: Schelkunoff (absorption, refleksion, multirefleksion) for kobber, aluminium, stål, mu-metal m.fl., i nærfelt (E/H) og fjernfelt. Åbninger (slidser og hulmønstre) kombineres med pladen.
- **Ferritperle**: RLC-model fittet til Z_max, f_peak og Z ved 100 MHz. Impedansfald ved DC-bias, indsætningstab med kilde- og lastimpedans, LC-resonans med shunt-kondensatoren (Q og resonanstop) og tab i R_dc.
- **CM-drossel**: CM-induktans, SRF, lækinduktans som DM-filter og om kernen mættes ved DM-strøm.
- **ESD**: IEC 61000-4-2-strøm (Heidler-funktion, niveau 1–4, kontakt/luft) gennem TVS-diode med dynamisk modstand og ledningsinduktans, spor og IC-pin. Spænding og strøm over tid, energi i TVS og IC, og om pin-spændingen holder sig under maks. Gnistgab-beregning med feltforstærkning.
- **Eksport**: SPICE-netliste med ESD-netværket (PWL-kilde, TVS som B-kilde) og perlefilteret (.ac). BOM med R4xx/C4xx/L4xx/D4xx/FB4xx. C-header med EE_EMC_*, EE_XTALK_*, EE_SHIELD_SE_DB og EE_ESD_*.

### Afprøvning af Modul 4

| Kontrol | Resultat |
|---|---|
| ESD-kilde, 4 kV kontakt | 29,84 A top, 16,07 A ved 30 ns, 8,07 A ved 60 ns, stigetid 0,81 ns (standarden: 30/16/8 A, 0,8 ns ±25 %) |
| ESD-netværk mod ngspice (eksporteret netliste) | pin-top 17,90 mod 17,904 V; TVS-spænding 54,53 mod 54,495 V; TVS-strøm 25,35 mod 25,35 A; pin ved 30 ns 12,524 mod 12,524 V |
| Perlefilter mod ngspice (.ac) | −53,634 mod −53,634 dB |
| Skærmning, 1 mm Cu ved 1 MHz | R = 108,1 dB, A = 131,4 dB (teori 108 og 131,4 dB) |
| DM-udstråling, Otts eksempel | 44,9 dBµV/m (Ott: ca. 45) |

## Modul 5: High Voltage & Isolation

- **Creepage & clearance**: IEC 62368-1 (efter IEC 60664-1 tabel F.1, F.2 og F.4), IEC 60601-1 (MOOP efter 60664-1, MOPP efter tabel 12, 13, 14 og 15), IEC 61010-1 og IPC-2221B tabel 6-1 (B1–B4, A5–A7). Isolationsklasse funktionel, basis, supplerende og forstærket. Overspændingskategori, forureningsgrad, materialegruppe ud fra CTI, højdekorrektion (60664-1 tabel A.2 / 60601-1 tabel 8) og om afstanden ligger på printet. Resultatet viser grundlaget trin for trin og en kurve over krav mod spænding.
- **Slids / fræsning**: om en fræset slids eller rille tæller med i creepage (X-værdi 0,25/1,0/1,5 mm efter forureningsgrad), og hvor langt slidsen skal forlænges forbi kobberet for at nå kravet. Kravene kan hentes fra fanen creepage & clearance.
- **Paschen**: gennemslagsspænding for luft, N₂, SF₆, He, Ar, CO₂, H₂ og egen gas, ved tryk eller højde (ICAO-standardatmosfære op til 32 km). Paschen-minimum, og hvilket gab der giver en ønsket spænding.
- **Eksport**: C-header med EE_ISO_* og EE_PASCHEN_VB_V. Ingen SPICE eller BOM i dette modul.

### Afprøvning af Modul 5

| Kontrol | Resultat |
|---|---|
| IEC 62368-1, forstærket, 230 V netdel, OVC II | clearance 3,0 mm |
| IEC 60601-1, 2 MOPP, 250 V | 5 / 8 mm, faktor 1,14 ved 4000 m |
| IEC 61010-1, 5000 m | højdefaktor 1,48 |
| Slids-eksempel | forlængelse e = 3,162 mm, kontrolleret i hånden |
| Paschen, luft, 1 mm, 1 atm | 5035 V (målte værdier er typisk ca. 4,5 kV; formlen er konservativt høj i dette område) |

**Vigtigt om normtabellerne:** Tabellerne i Modul 5 er skrevet ind ud fra sekundære kilder (applikationsnoter og oversigter) og krydstjekket mod hinanden. De er ikke kontrolleret mod de købte standarder. Kontroller tallene mod den gældende udgave af standarden, før de bruges til godkendelse eller certificering.

## Modul 6: RF, impedanstilpasning & link budget

- **Impedanstilpasning**: L-, Pi- og T-netværk fra en kompleks kilde Z_S til en kompleks last Z_L (konjugeret tilpasning). L-netværket viser alle mulige løsninger (op til fire) og vælger automatisk den, der passer til lavpas eller højpas, eller den løsning du vælger. Pi og T dimensioneres ud fra et belastet Q over Q_min via en virtuel modstand. Komponenterne afrundes til den valgte E-serie, og afvigelsen vises. Frekvensrespons (transducer-forstærkning og |Γ|) for både ideelle og E-serie-værdier, med spole- og kondensator-Q, -3 dB-båndbredde, indsætningstab, returtab og VSWR. Smith-diagrammet viser vejen fra Z_L til Z_S* ved f0 og Z_in over frekvens.
- **Link budget**: EIRP, fri-rums-dæmpning (Friis), log-afstandsmodel og to-stråle-model med overgangsafstand, øvrige tab, effekt ved modtageren, systemstøjtemperatur, støjgulv, SNR, Eb/N0, følsomhed, fade margin, maks. rækkevidde med krævet margin og 1. Fresnel-zone. Støjtallet kan hentes direkte fra kaskaden.
- **Kaskade**: op til 10 trin i en redigerbar tabel (G, NF, OIP3). Samlet forstærkning, støjtal (Friis), støjtemperatur, IIP3/OIP3, hvert trins andel af støj og intermodulation, MDS, følsomhed, SFDR og et niveaudiagram for en to-tone-test (signal, støj og IM3 efter hvert trin).
- **Eksport**: SPICE-netliste for tilpasningsnetværket med E-serie-værdier, komponenttab og kilde/last (.ac). BOM med L6xx/C6xx. C-header med EE_RF_MATCH_*, EE_RF_LINK_* og EE_RF_CASC_*.

### Afprøvning af Modul 6

| Kontrol | Resultat |
|---|---|
| L-netværk 50 → 200 Ω (lærebogseksempel) | Q = 1,732 (= √3), X_serie = 86,60 Ω, B_shunt = 8,660 mS |
| Konjugeret tilpasning, T-netværk, Z_S = 50 + j25 Ω | Z_in = 50 − j25 Ω ved f0 |
| Eksporteret T-højpas-netliste mod ngspice (E24, tabsfri) | G_T ved 1 / 2 / 2,45 / 3 / 6 GHz: −31,160 / −5,290 / −0,068 / −1,936 / −1,042 dB, ens med motoren inden for 0,0001 dB |
| Eksporteret L-netværk med komponenttab mod ngspice ved f0 | −0,46004 dB mod motorens −0,46006 dB |
| FSPL, 2,44 GHz, 300 m | 89,74 dB (håndregnet 20·log10(4π·d/λ) = 89,74 dB) |
| Støjgulv, B = 1 MHz, NF = 6 dB | −107,98 dBm (−174 + 60 + 6) |
| Kaskade-eksempel (filter, LNA, mixer, IF) | NF 3,769 dB og IIP3 −0,88 dBm, kontrolleret i hånden med Friis' formler |

## Modul 7: Mixed-signal / ADC-frontend

- **ENOB-budget**: SNR fra kvantisering, aperture-jitter, termisk støj i driveren og DNL. SFDR fra INL eller fra databladet med knækfrekvens. SINAD og ENOB, både refereret til fuld skala og til signalniveauet. Sweep over indgangsfrekvens og jitter.
- **S&H-indsvingning**: driverens R_out, filteret R701/C701, kontaktens R_on og samplekondensatoren C_SH regnes som et eksakt to-polet net. Tid til ½ LSB, største tilladte R701 for den givne t_acq og spændingsdykket ved kontaktens lukning.
- **Reference**: initial tolerance, temperaturdrift, langtidsdrift, line/load-regulering og støj, både værste tilfælde og RSS, i ppm og LSB.
- **Oversampling**: ekstra bit, OSR og højreskift, ny datarate og den mindste dither-støj, der skal til.
- **Eksport**: SPICE-netliste (.tran) af S&H-kredsløbet med kontakt og samplepuls, BOM med R7xx/C7xx og C-header med EE_ADC_*.

## Modul 8: Sensor-interfacing

- **Wheatstone-bro**: kvart-, halv- og fuldbro, strain gauge (GF), ledningsmodstand (2-leder, 3-leder og sense), ulinearitet, nulpunktstrim og kalibreringsmodstand.
- **NTC**: β-model eller Steinhart-Hart (A, B, C fra tre kalibreringspunkter). Spændingsdeler med automatisk valg af R_serie (E96-værdien med mindst linearitetsfejl), valgfri R_par, selvopvarmning, ADC-opløsning og en opslagstabel (LUT) direkte til C.
- **Pt100/Pt1000**: Callendar-Van Dusen begge veje, klasse AA/A/B/C, 2-, 3- og 4-leder, selvopvarmning.
- **Termoelement**: NIST ITS-90-polynomier for type K, J, T, E og N, begge veje, med koldt loddested og Seebeck-koefficient.
- **4-20 mA**: shunt, compliance-spænding, sløjfebudget og NAMUR NE43-grænser.
- **Støj & lock-in**: 1/f- og hvid støj, SNR ved DC-måling og med lock-in (filterorden, τ og ENBW).
- **Eksport**: SPICE (.op for broen og .dc-temperatursweep for NTC-deleren), BOM med R8xx/RT801 og C-header med EE_SENS_*, inklusive Steinhart-Hart-koefficienter og LUT som `static const float`.

### Afprøvning af Modul 7 og 8

| Kontrol | Resultat |
|---|---|
| S&H-netliste i ngspice (16 bit, 4,096 V, R701 = 10 Ω, C701 = 1,5 nF) | Motor: ½ LSB efter 183,5 ns. ngspice: fejl 31 µV (0,25 LSB) ved 183,5 ns, 0 ved t_acq = 500 ns |
| Bro-netliste i ngspice | V(bp,bn) = 2,49394 mV, samme som motoren |
| NTC-deler i ngspice ved 25 °C | 1,31802 V, samme som motoren |
| Termoelement type K (NIST-tabel) | 100 °C: 4,096 mV, 500 °C: 20,644 mV, 1000 °C: 41,276 mV. J, T, E og N tjekket mod NIST-tabellen på samme måde |
| Pt100 ved 100 °C | 138,5055 Ω (IEC 60751) |
| Fuzz-test af alle 10 analyser med tilfældige og ugyldige værdier | 0 fejl og ingen FPU-undtagelser |

## Modul 9: Diskrete halvledere, magnetik og tidskredsløb

- **MOSFET**: gate-ladningen deles i tre afsnit (Q_gs, Q_gd og resten). Ud fra driverens spænding og R_out, R_g,ext og R_g,int beregnes plateau-strømmen, t_d(on), t_ri, t_fv, t_rv og t_fi. Programmet viser den gate-strøm, der skal til for den ønskede koblingstid, og den største R_g,ext, der overholder den. Tab: ledning med R_DS(on)(T_J), kobling, C_oss og gate. T_J findes som den laveste ligevægt mellem tab og R_thJA. Findes ingen ligevægt, meldes termisk løbskhed. Sløjfeforstærkningen R_thJA·dP/dT_J vises sammen med T_J over f_sw.
- **BJT**: R_B med tvungen β (10–20) over hele V_in- og β_min-området, valgfri R_BE, effekt i R_B og V_CE(sat).
- **Spoler & magnetik**: N ud fra A_L eller kernegeometri (A_e, l_e, μ_r). Luftgabet løses med fringing-faktor (McLyman), så B_pk < B_max ved I_pk. Strømtæthed, tråddiameter og AWG, skin-dybde og R_ac/R_dc for rund tråd (Kelvin-funktioner), Litz-anbefaling, kobberfyldning og kobbertab.
- **Pierce**: C_L1 og C_L2 i E-serie ud fra krystallets C_L og C_stray. Negativ modstand fra g_m (Vittoz-modellen med C0) og margin |−R|/ESR ≥ 5. Drive level, pulling i ppm og en startværdi for seriemodstanden.
- **555**: astabil (med eller uden diode over R_B) og monostabil, R_A, R_B og C i E-serie, faktisk frekvens, duty cycle og pulsbredde. NE555 og CMOS-555 har hver deres grænser.
- **Zener & LDO**: R_s i E-serie, mindste Zener-strøm ved V_in,min og I_L,max, største effekt i Zener og R_s ved V_in,max og I_L,min (med tolerance og r_z). LDO: effekt, T_J, dropout-margin, virkningsgrad og valgfri formodstand.
- **Eksport**: SPICE-netliste for den aktive fane (MOSFET-switchtrin, spole, Pierce-.ac, 555 med hysterese-kontakt, Zener-.dc-sweep). BOM med R9xx/C9xx/L9xx/Q9xx/D9xx/Y9xx/U9xx og C-header med EE_DISC_*.

## Modul 10: Digitale interfaces, timing og logikniveauer

- **I²C pull-up**: R_p,min = (V_DD − V_OL,max)/I_OL og R_p,max = t_r/(0,8473·C_b) for Sm, Fm og Fm+. Det tilladte vindue plottes over C_b fra 10 til 500 pF. Programmet anbefaler den største E-serie-værdi, der ligger mellem R_p,min og 80 % af R_p,max, og viser strøm og effekt i lav tilstand.
- **RS-485**: terminering i begge ender og fail-safe-bias med pull-up til V_CC og pull-down til GND, så tomgangs-V_AB > 200 mV med E-serie-værdier. Driverens samlede last (≥ 54 Ω), antal unit loads (≤ 32), største kabellængde ved den valgte bitrate og stub-længde.
- **CAN**: delt terminering med knækfrekvens, største busbelastning og største kabellængde ud fra samplepunkt og loop-forsinkelse.
- **Logikniveauer**: V_OH, V_OL, V_IH og V_IL for 1,2/1,8/2,5/3,3/5 V CMOS, 74LVC (5 V-tolerant) og TTL, NM_H og NM_L, kompatibilitetsmatrix og overspændingskontrol. Bidirektionel N-MOSFET-niveauskifter: pull-ups ud fra stigetid og bitrate og sænkestrøm.
- **Reset & debounce**: RC-debounce for trykknap eller relæ med V_T+ og V_T− (min og maks.), tryk- og sliptid og en tidssimulering med prellende kontakt. RC-reset med valgfri intern pull-up.
- **Eksport**: SPICE-netliste for I²C-bussen, RS-485 fail-safe (.op) eller CAN (.ac), niveauskifteren og RC-debounce/reset. BOM med R10xx/C10xx/Q10xx og C-header med EE_DIO_*.

### Afprøvning af Modul 9 og 10 i ngspice

| Kontrol | Motor | ngspice |
|---|---|---|
| MOSFET, Miller-fald 90–10 % / stigning 10–90 % (48 V, 10 A) | 8,77 ns / 10,30 ns | 8,87 ns / 10,43 ns |
| Spole 47 µH, strøm efter 10 µs | 5,984 A | 5,984 A |
| Pierce 16 MHz, 15 pF: negativ modstand | −573,8 Ω | −573,8 Ω |
| 555 astabil (30 k/56 k/10 n): t_høj / t_lav | 596,1 µs / 388,2 µs | 596,5 µs / 388,6 µs |
| Zener 5,1 V, V_out ved V_in,max | 5,1457 V | 5,145 V |
| I²C Fm, 150 pF, R_p = 1,87 kΩ: stigetid 30–70 % | 237,7 ns | 237,7 ns |
| RS-485 fail-safe (E96): tomgangs-V_AB | 252,82 mV | 252,8 mV |
| Niveauskifter 3,3/5 V, 400 kbit/s: stigetid høj side | 737 ns | 780 ns |
| RC-debounce med prellende kontakt (10 ms prel) | 2 skift | 2 skift (19,5 ms og 61,1 ms) |
| Fuzz-test af alle 11 analyser, 80 000 runder med tilfældige og ugyldige værdier | 0 fejl og ingen FPU-undtagelser | |

## Modul 11: Batteri, energy harvesting og lavenergi-budget

- **Strømprofil**: tabel med op til 10 driftstilstande (navn, strøm, varighed og interval). Interval 0 markerer grundtilstanden (fx deep sleep), som fylder resten af tiden. Resultat: I_avg på last- og batterisiden (lineær regulator eller switch-regulator med η og I_Q), energi pr. cyklus i µJ og mWh, og hver tilstands andel af ladningen som søjlediagram.
- **Kapacitet og levetid**: Li-ion, LiFePO4, LiSOCl2, NiMH og alkaline med nominel spænding, driftsområde og temperaturfaktor (interpoleret mellem −40 og 85 °C). Selvafladningen fordobles pr. 10 °C over 20 °C. Levetiden løses eksakt for konstant last plus eksponentiel selvafladning og vises i timer, dage og år sammen med en kurve over restladningen.
- **Pulslast**: ΔV = I_peak·R_int uden kondensator. Med kondensator findes mindste C og største ESR, så V_min holder sig over V_brownout, og den anbefalede værdi tager højde for tolerancen. En eksakt stykvis eksponentiel simulering af den stationære periode giver V_min, batteriets spidsstrøm og genopladningen.
- **Ladning**: R_prog for ladeIC'er med I = K/R_prog (MCP73831, TP4056, LTC4054, bq2407x eller egen K), effekt og T_J i IC'en. NTC-deler (R_T1 og R_T2) løses så skiftepunkterne ved 0/10/45/60 °C rammer IC'ens tærskler, og de faktiske skiftetemperaturer med E-serie-værdier vises. UVLO med hysterese som komparator med feedback-modstand, eller som EN-ben med hysterese-strømkilde eller -dræn, med værste tilfælde over R- og V_ref-tolerance.
- **Eksport**: SPICE (batteri med R_int og kondensator med ESR under pulslast, og NTC-deler som .dc-temperatursweep plus UVLO som .tran med rampe), BOM med R11xx/C11xx/U11xx/RT1101 og C-header med EE_BAT_*.

## Modul 12: Kontrolteori, PID og faselåst sløjfe (PLL)

- **PID**: P, PI eller PID fra K_p/K_i/K_d eller K_p/T_i/T_d, med derivatfilter T_f = T_d/N. Analog realisering med én op-amp (R1, R2, C1, C2 og R_d for derivatfilteret) plus inverter, løst eksakt og afrundet til E-serie; de realiserede K_p, K_i, K_d og T_f vises. Digital realisering med Tustin eller Backward Euler ved f_s, med koefficienter b0–b2 og a1–a2 klar til C. Lukket sløjfe mod 1. eller 2. ordens proces med dødtid: step-respons (analog, E-serie og digital med ZOH), oversving, stigetid og indsvingningstid, Bode-plot af regulator og sløjfe, fase- og forstærkningsmargin. SIMC-knappen foreslår en startindstilling.
- **PLL**: passivt loopfilter af 2. orden (C1, C2, R2) og 3. orden (+R3, C3) fra I_CP, K_VCO, f_PFD, f_VCO, ønsket f_c og fasemargin (Banerjees metode; i 3. orden vælges C1, så C3 bliver størst mulig). Afrunding til E-serie og den faktiske f_c og fasemargin med de afrundede værdier. Referencespur fra charge-pump-læk, fraktional-spur ved Fractional-N, åben og lukket sløjfe i Bode-plot, og låsetid efter et frekvensspring fra den lineære model af hele sløjfen.
- **Eksport**: SPICE af den analoge PID i lukket sløjfe (.tran) og regulatoren alene (.ac), og af PLL-loopfilteret (.ac for Z(jω)) og hele sløjfen som lineær fasemodel (.tran). BOM med R12xx/C12xx/U1201 og C-header med EE_CTRL_* og EE_PLL_*.

### Afprøvning af Modul 11 og 12 i ngspice

Alle værdier er programmets standardindstillinger.

| Kontrol | Motor | ngspice |
|---|---|---|
| Pulslast (3,3 V, R_int 15 Ω, 120 mA i 2 ms, 330 µF −20 %, ESR 100 mΩ): V_min | 2,582 V | 2,5818 V |
| Samme: batteriets spidsstrøm (V_oc − V_min)/R_int | 47,87 mA | 47,88 mA |
| NTC-deler (R_T1 5,11 k, R_T2 28,7 k, β 3435): V_TS/V_ref ved 0 °C / 60 °C | 73,74 % / 34,57 % | 73,744 % / 34,573 % |
| UVLO med komparator (1 M/604 k/10 M): start / stop | 3,3068 V / 3,0068 V | 3,3079 V / 3,0054 V (kontaktmodel med ±0,5 mV hysterese og tidsskridt) |
| PID i lukket sløjfe (E-serie, op-amp 10 MHz, dødtid 50 ms): y_max | 1,0006 | 1,00062 |
| PID-regulatoren alene: \|C(j·0,596 Hz)\| | 2,0880 (håndregning) | 2,0883 |
| PLL 3. orden (E96/E12): \|Z(f_PFD = 10 MHz)\| | 5,407 Ω | 5,407 Ω |
| PLL: sløjfeforstærkning ved 100 kHz ud fra ngspice' \|Z\| = 1001,7 Ω | f_c = 99,7 kHz | \|L\| = 0,997 ved 100 kHz |
| PLL: 10 MHz-spring, oversving / slutværdi | 2,864 MHz / 10 MHz | 2,864 MHz / 10,000 MHz |
| Fuzz-test af alle fem analyser, 4 × 20 000 runder med tilfældige og ugyldige værdier | 0 fejl og ingen FPU-undtagelser | |

ngspice i batch-tilstand (`ngspice -b`) udfører kun `.meas` for én analysetype pr. kørsel. Derfor er `.ac`-linjerne i Modul 12-netlisterne kommenteret ud; fjern `*` foran dem og sæt `*` foran `.tran`-linjerne for at køre AC-analysen. I LTspice er det også kun én analyse ad gangen.

## Værktøjer: hurtigberegnere (Etape 9)

Fanen **Værktøjer** har 11 under-faner. Alle felter forstår ingeniørnotation (4k7, 100n, 2u2, 1Meg), og den globale E-serie i toolbaren styrer modstandsserierne.

1. **Enheder & E-serie**: enhedsparser og E-serie-syntese (som før), præfikstabel, AWG 0000–40 ↔ mm², diameter (mm/mil), cmil og mΩ/m (Cu, 20 °C), samt omregning mellem dBm, dBW, W, mW, Vrms, Vpk, Vpp, dBV, dBu og dBµV ved Z0 = 50, 75, 600 Ω eller valgfri værdi.
2. **dB**: effekt- og spændingsforhold, dB ↔ lineært, inkohærent og kohærent sum af niveauer, dBm/dBV/dBu/dBµV/dBFS/dBc.
3. **Y-Δ & dæmpningsled**: kompleks Y↔Δ; Pi, T, Bridged-T og L-pad med E-serie, faktisk dæmpning, Z_in/Z_out, return loss og effekt i hver modstand (løst med nodeanalyse af de afrundede værdier).
4. **Spændingsdeler**: kæde af op til 12 modstande med last på hver knude, knudespændinger med og uden last, strøm og effekt pr. modstand; E-serie-optimering af en 2-R-deler (bedste par inden for 1/3–3 gange den ønskede sum).
5. **Strømdeler**: op til 12 parallelle grene fra strøm- eller spændingskilde.
6. **RC-attenuator**: n-sektions frekvenskompenseret deler (fx probe/scope-indgang) med E-serie for tilføjede C'er og plot af under- og overkompensering.
7. **Effekttab & køling**: lineær regulator, MOSFET (R_DS(on) med temperaturkoefficient, løst eksakt, med detektion af termisk løbskhed) eller fast effekt; T_J med og uden køleplade, P_max uden køleplade og største R_θSA.
8. **Batterilevetid**: hurtigestimat ud fra aktiv/sleep-profil. Modul 11 bruges til den detaljerede model.
9. **RC-tid & NE555**: opladning/afladning til en tærskel, Schmitt-oscillator, NE555 astabil og monostabil med E-serie og V_C(t)-plot.
10. **Kabelfald**: Cu/Al med temperaturkorrektion, DC/1-faset/3-faset, syntese af mindste mm² (IEC 60228) og AWG.
11. **Passive filtre**: RC, RL og LC lavpas/højpas med E-serie og Bode-plot (amplitude og fase).

Indstillingerne gemmes i projektfilen under `tools_eseries`. De gamle nøgler (`value`, `kind`, `series`, `mode`, `locked`) er bevaret, så projektfiler fra Etape 5–8 kan indlæses; nye felter starter med standardværdier.

### Afprøvning af Værktøjer

| Værktøj | Testtilfælde | Forventet (håndregning/lærebog) | Programmet |
|---|---|---|---|
| AWG | AWG 10 | 2,588 mm; 5,261 mm²; 3,277 mΩ/m | 2,588 mm; 5,261 mm²; 3,277 mΩ/m |
| Effektomregning | 0 dBm i 50 Ω | 223,6 mV rms | 223,6 mV rms |
| dB | Inkohærent sum af −10, −10 og −13 dB | −6,02 dB | −6,019 dB |
| Pi-dæmpningsled | 10 dB, 50 Ω | 96,25 Ω / 71,15 Ω | 96,248 Ω / 71,151 Ω; med E96: 10,067 dB, RL 53,8 dB |
| T-dæmpningsled | 10 dB, 50 Ω | 25,97 Ω / 35,14 Ω | 25,975 Ω / 35,136 Ω |
| Bridged-T | 10 dB, 50 Ω | 108,1 Ω / 23,12 Ω | 108,11 Ω / 23,12 Ω |
| Y→Δ | 10, 20, 30 Ω | 110 / 55 / 36,67 Ω | 110 / 55 / 36,667 Ω |
| Spændingsdeler | 12 V over 3 × 10 kΩ | 8 V og 4 V, 400 µA | 8 V og 4 V, 400 µA |
| RC-attenuator | 9 MΩ/1 pF over 1 MΩ/20 pF, E12 | τ = 20 µs; 1,222 pF ideelt | τ = 20 µs; 1,2 pF giver −0,079 dB HF-afvigelse |
| Lineær regulator | 12 → 5 V, 0,5 A, I_Q 5 mA, 13,5 K/W, T_A 50 °C | 3,56 W; T_J 98,1 °C; R_θSA,max 17,57 K/W | 3,56 W; 98,06 °C; 17,567 K/W |
| Batteri | 1000 mAh, 85 %, 20 mA i 1 s / 10 µA i 59 s | I_avg 343,2 µA; 2477 h | 343,17 µA; 2476,9 h |
| NE555 | Astabil 1 kHz, 60 %, 10 nF, E96 | R_A 28,85 kΩ, R_B 57,71 kΩ | 28,7 kΩ / 57,6 kΩ; 1,0026 kHz, 59,97 % |
| Kabelfald | Cu 20 °C, 10 m, 5 A, 1,5 mm², 24 V, maks. 3 % | ΔV 1,149 V; A_min 2,395 mm² | 1,1494 V; 2,3946 mm² → 2,5 mm² / AWG 13 |
| RC-filter | 1 kHz, C = 10 nF | R = 15,915 kΩ | 15,915 kΩ → 15,8 kΩ (E96), f_c 1,0073 kHz, −45,00° |
| LC-filter | 1 kHz, Q = 0,7071, C = 10 nF | L = 2,533 H, R = 22,51 kΩ, f_−3dB = f0 | 2,533 H, 22,508 kΩ, 999,99 Hz |
| Fuzz-test | 4 × 20 000 runder med tilfældige og ugyldige værdier i alle værktøjer | Ingen undtagelser | 0 fejl |

GUI'en er kørt med FPU-undtagelser slået til gennem alle 11 under-faner uden undtagelser. Projektfil-rundturen er testet: en Etape 8-fil indlæses uændret for Modul 1–12, og ændrede værktøjsværdier (inkl. tabellerne for spændingsdeler, strømdeler og RC-attenuator) gemmes og indlæses identisk.

## Brugermanual (Etape 10)

Manualen åbnes på tre måder:

- **F1** åbner manualen på kapitlet for den aktive fane (fx Modul 1 → kapitel 3, Værktøjer → kapitel 2).
- **Hjælp → Brugermanual** gør det samme, og **Hjælp → Indholdsfortegnelse** åbner forsiden.
- Knappen **Hjælp** i værktøjslinjen.

Manualvinduet har:

- Et indholdstræ til venstre med alle 15 kapitler og deres sektioner. Træet følger den viste side.
- En læserude med overskrifter, ombrudt tekst, formelbokse, noter, advarsler og tabeller.
- Blå, understregede links med håndmarkør. Hver kapitelside har en hurtig-indholdsfortegnelse med uddrag, og hver sektion har links til kapitlets øvrige sektioner, krydshenvisninger, "Til toppen ↑" samt Forrige/Næste.
- **← Tilbage / Frem →** (også Alt+←/→), **Indholdsfortegnelse**, **Søg** (Enter eller knap, Ctrl+F), **Åbn som HTML i browser** og **Gem HTML-manual...**.
- Søgningen kræver alle søgeord (AND) og viser en klikbar resultatliste med uddrag. ², ³ og µ matcher 2, 3 og u, så "i2c" finder "I²C".
- HTML-manualen er én offline-fil uden eksterne afhængigheder, med venstremenu og #ankre (fx `#sec-3-2`).

Hver sektion vises som sin egen side. GTK2/X11 tillader kun kontrolkoordinater op til 32767 px, og et helt kapitel som én side kunne overskride den grænse. Den højeste side er nu ca. 4900 px.

Manualen beskriver den faktiske implementering, herunder `TEEModuleFrame`, projektfilformatet, eksportformaterne og de kendte begrænsninger nedenfor. Kapitel 14.1 forklarer, hvordan man selv tilføjer anti-windup til den eksporterede C-header.

## Verifikations- og nøjagtighedsoversigt for Modul 7–12 og Værktøjer

| Modul | Hvad er beregnet | Kontrolleret mod | Opnået overensstemmelse | Hvad nøjagtigheden afhænger af |
|---|---|---|---|---|
| 7 ENOB-budget | SNR-bidrag (kvantisering, jitter, termisk, DNL), SINAD, ENOB | Lærebogsformler (SNR = 6,02·N + 1,76 dB; −20·log(2π·f·t_j)) | Eksakt | Datablad-værdierne for jitter, INL og DNL |
| 7 S&H-indsvingning | Tid til ½ LSB, største R701 | ngspice med kontakt og samplepuls | 0,25 LSB ved motorens tid, 0 ved t_acq | Lineær kontaktmodel; ladningsinjektion er ikke med |
| 7 Reference/oversampling | Værste tilfælde og RSS, ekstra bit og dither | Håndregning | Eksakt | Datablad-tolerancer |
| 8 Wheatstone-bro | Udgang, ulinearitet, trim | ngspice .op | 2,49394 mV begge steder | Ledningsmodstand og GF fra datablad |
| 8 NTC/Pt100/termoelement | Deler, Steinhart-Hart, CVD, NIST ITS-90 | ngspice .dc og NIST-/IEC 60751-tabeller | 1,31802 V begge steder; NIST-tabelværdier ramt på alle viste cifre | Sensorens β/tolerance; termoelementets koldt loddested |
| 9 MOSFET | Koblingstider, tab, T_J | ngspice med lineære kapaciteter | 1–2 % på faldtid og stigetid | Konstante kapaciteter; triode-halen afviger |
| 9 Spole/Pierce/555/Zener | N, luftgab, −R, f og duty, V_out | ngspice | 0,0–0,1 % | Kernedata og krystalparametre fra datablad |
| 10 I²C, RS-485, CAN | Pull-up-vindue, stigetid, fail-safe-bias | ngspice | 237,7 ns og 252,8 mV begge steder | Busens samlede kapacitet |
| 10 Niveauskifter, debounce | Stigetid, antal skift | ngspice | Motor er konservativ (737 mod 780 ns høj side, 747 mod 565 ns lav side); 2 skift begge steder | MOSFET'ens hjælp under opladning er ikke med i motoren |
| 11 Strømprofil og levetid | I_avg, energi, levetid | Håndregning (eksakt løsning af dQ/dt = −I − λQ) | Eksakt for modellen | Kemitabellens temperaturfaktor og selvafladning er typiske værdier; kapacitetens afhængighed af strømmens størrelse (Peukert) og ældning ud over reserven er ikke med |
| 11 Pulslast | C_min, ESR_max, V_min, spidsstrøm | ngspice .tran | 0,2 mV på V_min; motorens simulering ved C_min rammer V_brownout eksakt | Konstant R_int; i virkeligheden stiger R_int ved kulde og afladning |
| 11 NTC og UVLO | R_T1/R_T2, skiftetemperaturer, start/stop-spænding | ngspice .dc og .tran | 0,004 % på deleren; 1,5 mV på UVLO-tærsklerne | NTC-β og ladeIC'ens tærskeltolerance |
| 12 PID | Analog realisering, digitale koefficienter, step-respons, marginer | ngspice (op-amp 10 MHz) og håndregning | y_max 1,0006 begge steder; \|C\| 0,01 % | Lineær model: aktuatormætning og integrator-windup er ikke med |
| 12 PLL | Loopfilter, f_c, fasemargin, spurs, låsetid | ngspice .ac og .tran af fasemodellen | \|Z\| eksakt; oversving 2,864 MHz begge steder | Lineær fasemodel: cycle slips ved store spring, VCO-ulinearitet og CP-mismatch er ikke med; spur-estimatet tæller kun læk |

| Værktøjer | 11 hurtigberegnere | Lærebogsformler og håndregning (se tabellen ovenfor) | Eksakt på alle viste cifre | Ideelle komponenter; L-pad er kun tilpasset på indgangssiden; LC-filtret er ubelastet; batteriværktøjet er et hurtigestimat |

Fælles for alle seks moduler og Værktøjer: motorerne er fuzz-testet med tilfældige og ugyldige værdier (0 fejl), GUI'en er kørt med FPU-undtagelser slået til, og projektfiler, BOM og C-header er testet. C-headeren oversættes uden advarsler med `gcc -std=c99 -Wall -Wextra -pedantic`.

## Verifikation

- Etape 10 er bygget med `lazbuild -B` uden fejl og uden compiler-advarsler (kun hints/notes).
- Brugermanualen: alle 72 sider (forside, 15 kapitler, 56 sektioner) er vist én for én uden undtagelser. HTML-eksporten har 285 interne links og 0 brudte ankre. Søgetest: "i2c" og "I²C" finder 12.1, "anti-windup" finder 14.1. F1 er testet fra Modul 1 og fra PID-fanen. Links, Tilbage/Frem, indholdstræet og "Åbn som HTML i browser" er testet i GUI'en.
- Bygget uden fejl og uden compiler-advarsler med `lazbuild` (FPC 3.2.2, Lazarus 3.0, GTK2) på Linux. Ikke bygget på Windows.
- Alle tolv moduler er testet i GUI'en med FPU-undtagelser slået til (som på Windows), herunder ugyldige indtastninger, gem og indlæs af projektfil samt SPICE-, BOM- og C-header-eksport.
- 3600 kombinationer af type, orden, respons og topologi er testet. Den største afvigelse mellem det syntetiserede kredsløb og målet var 0,00055 dB.
- De eksporterede SPICE-netlister er kørt i ngspice. Resultaterne stemmer med motoren inden for 0,005 dB for alle topologier.
- GUI'en er startet, og der er taget skærmbilleder af Bode-plot, toolbar og faner.
- Modul 2: IPC-2152-grundformlen er tjekket: 5 A, 100 mil, 1 oz giver 19,98 °C, som ligningen foreskriver. En 50 Ω FR-4-microstrip har ved 10 GHz ca. 0,28 dB/in ledertab og 0,62 dB/in dielektrisk tab.
- Modul 2: den eksporterede SPICE-netliste er kørt i ngspice. Ved 1 GHz giver den −6,504 dB og 148,63° mod motorens −6,504 dB og 148,64°.
- Modul 2: alle seks faner, syntese af differentielt par og broadside er tjekket med skærmbilleder.

## Kendte begrænsninger

- **Fliege-notch er ikke implementeret.** Jeg kunne ikke verificere den præcise kobling ud fra kilderne, og jeg vil ikke levere en topologi, der måske er forkert. Notch-filtre laves i stedet med Twin-T (bootstrap-Q) eller med KHN/Tow-Thomas-biquad. Begge dele er verificeret i ngspice.
- Det tidligere CPU-problem er undersøgt. Det opstod kun i en virtuel X-skærm uden vindueshåndtering. Med en almindelig vindueshåndtering (Openbox, 1600×1000) bruger programmet 0 % CPU i hvile og vises korrekt. Venstrepanelerne har nu fast bredde i en scrollboks.
- SPICE-linjemodellen fastfryser R, L, G og C ved referencefrekvensen. Brug fanen "Tab" for frekvensafhængige tab.
- I kavitetsmodellen sidder alle kondensatorer ved observationsporten. Spredningsinduktansen til kondensatorer, der står længere væk, skal lægges i L_mount.
- Kompensationen gælder spændingsstyret PWM (voltage mode). Peak current mode er ikke modelleret.
- Programmet maskerer nu FPU-undtagelser på alle platforme, så Windows opfører sig som Linux. GUI'en er testet med undtagelserne slået til, som de er på Windows.
- Modul 4: udstrålingsmodellerne (DM-sløjfe og CM-kabel) er førsteordens estimater til at sammenligne designvalg. De erstatter ikke en måling i et EMC-laboratorium.
- Modul 4: ESD-kilden skalerer 4 kV-bølgeformen lineært med spændingen. Luftudladning bruger samme bølgeform; den reelle luftudladning varierer meget mere.
- Modul 5: normtabellerne skal kontrolleres mod de købte standarder (se ovenfor).
- Modul 6: kilde og last regnes som R i serie med en fast L eller C uden for f0. En målt S-parameterfil (Touchstone) kan ikke indlæses.
- Modul 6: komponent-Q regnes konstant over frekvens i programmet. SPICE-netlisten bruger serie-R beregnet ved f0, så de to stemmer eksakt ved f0 og tilnærmet ved andre frekvenser.
- Modul 6: to-stråle-modellen forudsætter plan, perfekt reflekterende jord og gælder langt fra antennerne.
- Modul 7: S&H-modellen er lineær. Kontaktens ladningsinjektion og den spændingsafhængige R_on er ikke med.
- Modul 8: NTC-selvopvarmningen regnes stationært ud fra dissipationskonstanten. Termisk tidskonstant er ikke modelleret.
- Modul 9: MOSFET-netlisten bruger konstante kapaciteter. Plateau og koblingstider passer, men den fulde 0–100 %-kurve afviger i triode-halen.
- Modul 9: magnetikken regner kun skin-effekt. Nærhedseffekt (proximity) og kernetab er ikke med, og mætning modelleres ikke i SPICE-netlisten.
- Modul 10: største kabellængde for RS-485 og CAN bygger på tommelfingerregler (bitrate·længde og loop-forsinkelse). Tjek altid transceiverens datablad.
- Modul 10: i niveauskifterens simulering hjælper MOSFET'en med at oplade lav side, når høj side drives. Motorens stigetid for lav side (747 ns) er derfor konservativ; ngspice giver 565 ns.
- Modul 11: kemitabellen bruger typiske værdier for temperaturfaktor og selvafladning. Kapacitetens afhængighed af afladestrømmen (Peukert) og ældning ud over reserveprocenten er ikke modelleret. R_int er konstant.
- Modul 12: PID-modellen er lineær. Aktuatormætning og integrator-windup er ikke med, og analogkredsløbet regnes med ideel op-amp i motoren (SPICE-netlisten har 10 MHz GBW).
- Modul 12: PLL-låsetiden kommer fra den lineære model. Ved store frekvensspring kan en rigtig PLL lave cycle slips og være længere om at låse. Spur-estimatet tæller kun charge-pump-læk, ikke mismatch.
- Værktøjer: L-pad er kun tilpasset på indgangssiden (udgangens return loss vises). Bridged-T kræver ens Z_in og Z_out.
- Værktøjer: de passive filtre regnes med ideel kilde og ubelastet udgang. Kabelfaldet er rent resistivt (ingen reaktans for AC-kabler).
- Værktøjer: batteriværktøjet er et hurtigestimat uden temperatur og selvafladning; brug Modul 11 til den detaljerede model.
- Ikke tilføjet i Etape 9: anti-windup-grænser i den eksporterede C-header for Modul 12 og en eksplicit R_par-formel i Modul 8.
- Projektfiler fra Etape 5, 6, 7 og 8 kan indlæses. Moduler, som filen ikke indeholder, starter med standardværdier.
