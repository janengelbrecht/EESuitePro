# EE-Suite Pro – Teknisk overblik og funktionsbeskrivelse

> **Hardware, Analog, RF & PCB Engineering Suite**  
> **Version:** 1.0.0 (Etape 17) | **Afvikling:** 100 % offline | **Platforme:** Windows (Win32/Win64), Linux (GTK2), macOS (Cocoa)

---

## 1. Overordnet beskrivelse af EE-Suite Pro

**EE-Suite Pro** er en integreret ingeniør-værktøjskasse, der samler beregninger, syntese, toleranceanalyse og kode-/netlistegenerering i ét program. Hvor traditionelle lommeregnere og små værktøjer blot giver en teoretisk, ideel talværdi, tager EE-Suite Pro skridtet videre: Programmet afrunder komponenter til indkøbbare E-serier (E6–E192), efterberegner kredsløbets faktiske ydeevne med de afrundede værdier, analyserer worst-case-afvigelser over temperatur og tolerancer og eksporterer hele designet direkte til simulering, indkøb og firmware.

### Arkitektur og nøgleegenskaber

* **Teknisk opbygning:** Udviklet i Object Pascal (Free Pascal 3.2.2 / Lazarus 3.0) med 40 Pascal-units uden `.lfm`-filer (hele brugerfladen opbygges dynamisk i kode med High-DPI-skalering).
* **Platforme:** Primært rettet mod Windows (Win32/Win64) og Linux (GTK2), med teoretisk understøttelse af macOS (Cocoa).
* **100 % offline og deterministisk:** Programmet indeholder ingen netværkskode eller eksterne afhængigheder. Det sikrer beskyttelse af intellektuel ejendom (IP), fuld funktionalitet i air-gappede laboratorier/EMC-kamre samt deterministisk reproducerbarhed ved CE- og IEC-audits.
* **Verificeret præcision:** Alle matematiske motorer er krydstjekket mod `ngspice`, en indbygget 2D-feltløser, `scipy.signal`, NIST- og IEC-standardtabeller samt udsat for omfattende fuzz-tests uden FPU-undtagelser.

---

## 2. Detaljeret gennemgang af funktioner

Programmet er opdelt i **12 fagspecifikke hovedmoduler**, en **Værktøjer-fane med 12 hurtigberegnere**, en **fælles worst-case-motor**, en **komponentdatabase**, en **indbygget interaktiv brugermanual (`F1`)** samt en **sammenhængende eksportkæde**.

### A. De 12 fagspecifikke moduler

| Nr. | Modul | Område | Kernefunktioner og analyser |
|---:|---|---|---|
| **1** | **Op-Amp & Filtre** | Aktive filtre og analoge koblinger | Syntese af lavpas, højpas, båndpas og båndstop (Butterworth, Chebyshev I/II, Bessel, Elliptisk) ud fra ordensberegning/tolerance-skema. Topologier: Sallen-Key, MFB, KHN, Tow-Thomas, Twin-T. MNA-simulation med GBW/A_OL, Monte Carlo-toleranceanalyse, beregning af udgangssving/klipning ved enkelt/dobbelt forsyning, termisk/1/f-støjanalyse samt bibliotek med 13 klassiske op-amp-koblinger (fx TIA, Howland, instrumenteringsforstærker). |
| **2** | **High-Speed PCB & SI** | Signalintegritet og printlayout | Impedansberegning og breddesyntese (microstrip, stripline, edge/broadside-coupled, GCPW) med indbygget **2D-feltløser**, solder mask og kobberruhed (Hammerstad, Groisse, Huray). Tab & S-parametre op til 20 GHz (Djordjevic-Sarkar), fiber weave skew og meander-design, strømbæreevne (IPC-2152 vs. IPC-2221), via-parasitics/arrays samt planare spiralspoler. |
| **3** | **PDN & Power Electronics** | Strømforsyninger og afkobling | PDN-målimpedans med op til 12 kondensatorbanker og 2D kavitetsmodel for plan-resonanser. SMPS-effekttrin (synkron buck, boost, buck-boost, flyback i CCM/DCM) med tabsbudget. Type II/III-kompensation (voltage mode og Ridleys peak current mode med slope compensation), RC-snubber-dimensionering ud fra målinger samt 4-leds Foster-netværk til transient termik. |
| **4** | **EMC, EMI & ESD** | Elektromagnetisk kompatibilitet | Knæfrekvens og trapezspektrum, førsteordens DM- og CM-udstråling mod CISPR 32 / FCC Part 15, NEXT/FEXT crosstalk, Schelkunoff-skærmningsdæmpning inkl. ventilationsslidser, ferritperle-resonans ved DC-bias, CM-drossel, IEC 61000-4-2 ESD-simulering med TVS-diode og PCB-gnistgab samt ledningsbåren DM-EMI ved LISN med Erickson-dæmpning og Middlebrook-stabilitet. |
| **5** | **High Voltage & Isolation** | Højspænding og krybestrækning | Creepage- og clearance-krav efter IEC 62368-1, IEC 60601-1 (MOOP/MOPP), IEC 61010-1 og IPC-2221B inkl. forureningsgrad, CTI og højdekorrektion. Beregning af fræsede slidser på print samt Paschen-gennemslagsspænding for gasser ved tryk eller flyvehøjde. |
| **6** | **RF & Link** | Højfrekvens og trådløs kommunikation | Konjugeret impedanstilpasning (L-, Pi- og T-netværk) med E-serie-afrunding, komponent-Q og interaktivt **Smith-diagram**. Link budget (Friis, log-afstand, to-stråle-model, 1. Fresnel-zone) samt RF-kaskadeanalyse (op til 10 trin) for samlet støjtal (NF), IIP3/OIP3, MDS og SFDR. |
| **7** | **Mixed-signal** | ADC-frontend og konvertering | ENOB-budget (kvantisering, aperture-jitter, termisk støj, INL/DNL), eksakt topolet S&H-indsvingningsanalyse og anti-aliasing-filterkrav (med direkte overførsel til Modul 1), referencedrift (ppm og LSB) samt oversampling og minimum dither-støj. |
| **8** | **Sensorer** | Måleteknik og signalbehandling | Wheatstone-broer (kvart/halv/fuld, 2/3/4/6-leder, shunt-kalibrering), NTC-linearisering (beta og Steinhart-Hart, automatisk R_serie og R_par, C-opslagstabel), Pt100/Pt1000 (Callendar-Van Dusen), termoelementer (NIST ITS-90 med koldt loddested), 4–20 mA sløjfebudget (NAMUR NE43) samt støj/SNR ved lock-in-detektion. |
| **9** | **Diskret** | Halvledere, magnetik og timere | MOSFET-gatedrev, koblingstider, tab og termisk løbskhed; BJT-mætningsberegning; spoler og magnetik (vindingstal, luftgab, skindybde, Litz-anbefaling); Pierce-krystaloscillator (Vittoz-model og negativ modstand); NE555/CMOS-555; Zener/LDO samt **MOSFET SOA & inrush**-simulering ved kapacitiv opstart. |
| **10** | **Digital I/O** | Digitale busser og logik | I2C pull-up-vindue (Sm, Fm, Fm+), RS-485 fail-safe-bias og CAN delt terminering/kabellængde, logikniveau-kompatibilitetsmatrix og bidirektionel N-MOSFET-niveauskifter samt RC-reset og kontakt-debounce med prel-simulering. |
| **11** | **Batteri** | Lavenergibudget og opladning | Multi-tilstands strømprofil (op til 10 tilstande) med regulatorvirkningsgrad og temperaturafhængig selvafladning, pulslast og peak-shaving med bufferkondensator (brown-out-kontrol) samt lade-IC (R_prog), JEITA NTC-temperaturvindue og UVLO med hysterese. |
| **12** | **PID & PLL** | Regulering og frekvenssyntese | Analog og digital PID-regulator (SIMC-tuning, Tustin/Backward Euler, aktuatorbegrænsning med betinget integration/anti-windup) samt 2. og 3. ordens passive PLL-loopfiltre (Banerjees metode) med spur- og låsetidsberegning. |

### B. Værktøjer-fanen (12 hurtigberegnere)

Til hurtige hverdagsberegninger indeholder programmet desuden 12 dedikerede værktøjer:

1. **Enheder & E-serie:** Enhedsparser, præfikstabel, 2-komponent serie/parallel-syntese med valgfri låst lagerkomponent og AWG-tabeller.
2. **dB-beregner:** Effekt- og spændingsforhold, kohærent og inkohærent sum samt omregning mellem dBm, dBV, dBu, dBµV, dBFS og dBc.
3. **Y-Δ & dæmpningsled:** Kompleks stjerne/trekant-omregning samt Pi, T, Bridged-T og L-pad med E-serie-afrunding og nodeløser.
4. **Spændingsdeler:** Kæde af op til 12 modstande med knudebelastning samt 2-R E-serie-optimering.
5. **Strømdeler:** Fordeling over op til 12 parallelle grene fra strøm- eller spændingskilde.
6. **RC-attenuator:** Frekvenskompenserede delere (fx 10:1 oscilloskopprober) med plot af under- og overkompensering.
7. **Effekttab & køling:** Lineær regulator, MOSFET med temperaturkoefficient og kontrol for termisk løbskhed samt beregning af maksimal køleplademodstand (R_theta_SA,max).
8. **Batterilevetid:** Hurtigt aktiv/sleep-overslag ud fra kapacitet og udnyttelsesgrad.
9. **RC-tid & NE555:** RC-opladning til tærskel, Schmitt-trigger-oscillator samt astabil og monostabil NE555.
10. **Kabelfald:** Temperaturkorrigeret spændingsfald for Cu/Al (DC, 1-faset og 3-faset) samt syntese af mindste tværsnit efter IEC 60228 og AWG.
11. **Passive filtre:** 1. ordens RC/RL og 2. ordens LC (lavpas/højpas) med E-serie-værdier og Bode-plot.
12. **Feedback-deler:** Valg af R1/R2 til justerbare regulatorer med 16-hjørners worst-case og RSS-fejlbudget.

### C. Tværgående kernefunktioner og eksport

* **Fælles Worst-Case-motor (`Ctrl+W`):** Definer globalt modstands-, kondensator-, spole-, forsynings- og referencetolerancer samt temperaturkoefficienter (TK) og temperaturområde (T_min til T_max). Programmet gennemregner automatisk hjørnekombinationerne på tværs af alle moduler og udpeger den komponent, der bidrager mest til spredningen.
* **Tværmodulære forbindelser:** Parametre kan sendes direkte mellem modulerne (fx anti-aliasing-krav fra Modul 7 til filterdesign i Modul 1, eller SMPS-driftspunkt fra Modul 3 til EMI-filterdimensionering i Modul 4).
* **Komplet eksportkæde med ensartede referencer (`refdes`):**
  * **SPICE-netliste (`.cir`):** Kompatibel med både LTspice og ngspice med afrundede E-serie-værdier, makromodeller og `.meas`-linjer.
  * **Stykliste (BOM):** Eksporteres som semikolonsepareret `.csv` (klar til dansk Excel/ERP) og `.md` (Markdown).
  * **C99-header (`.h`):** Genererer kompilerbar C-kode (`gcc -std=c99 -Wall -Wextra -pedantic`) med fysiske konstanter i SI-enheder, CMSIS-DSP biquad-arrays, NTC-opslagstabeller og en færdig `ee_ctrl_step()` PID-regulatorfunktion med anti-windup.
  * **HTML-designrapport (`Ctrl+R`) & JSON-projektfil (`.eeproj.json`):** Almindelig tekstbaseret JSON-fil, der egner sig direkte til `git diff` og versionsstyring sammen med skema og firmware.

---

## 3. Målgruppe

EE-Suite Pro henvender sig til praktikere og undervisere inden for elektronik og indlejrede systemer:

1. **Hardware- og analogingeniører:** Til hurtig dimensionering af aktive filtre, ADC-frontends, sensorinterfaces og diskrete halvlederkredsløb med fuldt overblik over støj, klipning og tolerancer.
2. **Power-ingeniører:** Til beregning af SMPS-effekttrin, loop-kompensation, RC-snubbere, PDN-afkobling, MOSFET-SOA ved hot-swap og transient termik.
3. **PCB- og Signal Integrity-ingeniører:** Til stackup- og impedansberegning, tab/skew-vurdering og strømbæreevne før layout i CAD-værktøjet.
4. **RF-ingeniører:** Til hurtig syntese af LC-tilpasningsnetværk i Smith-diagrammet, link budgets og modtagerkaskader.
5. **Embedded- og firmwareudviklere:** Som har brug for at dimensionere I2C/RS-485/CAN-interfaces, lave batteribudgetter eller eksportere verificerede filterkoefficienter, NTC-tabeller og PID-algoritmer direkte til C-koden.
6. **Compliance-, test- og sikkerhedsingeniører:** Til præ-compliance-estimater (EMC/EMI/ESD) og tidlig planlægning af creepage/clearance-afstande efter IEC-standarder.
7. **Ingeniørstuderende og undervisere:** Da alle formler, standardreferencer og mellemregninger er dokumenteret åbent i manualen og kan efterprøves direkte i SPICE.
8. **Virksomheder med strenge sikkerhedskrav:** Fx inden for forsvar, medico og energi, hvor cloud- og webbaserede værktøjer er blokeret af IT-sikkerhedspolitikker eller air-gappede miljøer.

---

## 4. Hvad målgruppen bruger i dag i stedet

I dag findes der intet enkelt, udbredt offline-program, der dækker hele denne bredde med fælles E-serie-syntese, worst-case-analyse og C99/SPICE-eksport. Målgruppen bruger i stedet et fragmenteret kludetæppe af værktøjer:

* **Hjemmelavede Excel-ark og Python/MATLAB-scripts:** Ingeniører opbygger egne regneark til spændingsdelere, I2C pull-ups, NTC-tabeller, kabelfald og termiske kæder. Ulempen er manglende vedligeholdelse, skjulte formelfejl, besværlig E-serie-optimering og mangel på grafisk respons.
* **Halvlederproducenternes webbaserede designværktøjer:** Fx TI WEBENCH, Analog Devices Filter Wizard / Photodiode Wizard / EE-Sim eller ST eDesignSuite. De er stærke til producentens egne IC'er, men kræver internetadgang, lækker designparametre til eksterne servere, låser brugeren til én leverandørs komponenter og kan ændre sig eller lukke uden varsel.
* **Fragmenterede online-beregnere og smartphone-apps:** Fx DigiKey/Mouser-beregnere, EEWeb, ElectroDroid eller diverse GitHub-JavaScript-sider til 555-timere, dæmpningsled og PCB-banebredder. Formlerne er ofte udokumenterede, mangler tolerance-/temperaturanalyse og kan ikke eksportere til SPICE eller C.
* **Specialiserede standalone-værktøjer:** Fx Saturn PCB Toolkit (til PCB/via/strøm på Windows), AppCAD (til RF/dæmpningsled), Iowa Hills / Elsie (til filtre) og SimSmith (til Smith-diagrammer). Her skal ingeniøren skifte mellem 5–6 forskellige programmer med hver sin brugerflade og manuelt overføre tal mellem dem.
* **Fuldskala SPICE-simulatorer og EM-feltløsere:** Fx LTspice, QSPICE, ngspice, Ansys HFSS eller Keysight ADS. Disse er uundværlige til dybdegående verifikation, men de er *analyseværktøjer*, ikke *synteseværktøjer* – de fortæller ikke, hvilke E96-modstande eller hvilken filterorden der opfylder kravspecifikationen, før man selv har regnet dem ud på forhånd.

# EE-Suite Pro – Brugermanual

**Hardware, Analog, RF & PCB Engineering Suite i Free Pascal / Lazarus**
Komplet brugermanual for version 1.0.0, Etape 17

| Felt | Værdi |
|---|---|
| Produkt | EE-Suite Pro – Hardware, Analog, RF & PCB Engineering Suite |
| Version | 1.0.0, Etape 17 (Modul 1–12, Værktøjer med 12 hurtigberegnere, interaktiv brugermanual, ordensberegning i Modul 1, feedback-deler, anti-aliasing-krav, anti-windup, R_par, støj og sving i aktive filtre, MOSFET-SOA og inrush, fælles worst-case i alle moduler, peak current mode, ledningsbåren EMI, komponentdatabase, designrapport og modulforbindelser) |
| Platforme | Windows (Win32/Win64), Linux (GTK2, testet), macOS (Cocoa, ikke testet) |
| Netværk | Ingen. Programmet kører 100 % offline |
| Eksport | SPICE-netliste (`.cir`), stykliste (`.csv`, `.md`), C99-header (`.h`), JSON-projektfil (`.eeproj.json`) og offline HTML-manual |
| Denne manual | `manual.md` (Markdown) og `readme.html` (selvstændig HTML-udgave med samme indhold) |

> **BEMÆRK:** Manualen beskriver programmet, som det ser ud i Etape 17. Alle tal i eksemplerne er enten programmets egne verificerede resultater eller håndregninger med programmets formler. Håndregnede tal er markeret som *håndregning*, og programmet kan vise flere decimaler eller vælge en anden, lige så god E-serie-kombination.

<a id="toc"></a>
## Indholdsfortegnelse

- [1. Indledning: Hvilken glæde har ingeniører af EE-Suite Pro?](#kap1)
  - [1.1 Fem grunde til at bruge EE-Suite Pro](#s1-1)
  - [1.2 Konkret hverdagsnytte og arbejdsflow](#s1-2)
  - [1.3 Hvorfor 100 % offline-afvikling er essentielt](#s1-3)
  - [1.4 Samlet overblik over værktøjskassen](#s1-4)
  - [1.5 Hvordan kan du stole på tallene?](#s1-5)
  - [1.6 Sådan bruger du manualen](#s1-6)
- [2. Fælles betjening, worst-case og eksport](#kap2)
  - [2.1 Hovedvindue, global værktøjslinje og tastaturgenveje](#s2-1)
  - [2.2 Indtastningsregler og ingeniørnotation](#s2-2)
  - [2.3 Grafer, redigerbare tabeller og kredsløbsdiagrammer](#s2-3)
  - [2.4 Fælles worst-case (min/typ/max)](#s2-4)
  - [2.5 Eksportmatrix for Modul 1–12 og Værktøjer](#s2-5)
  - [2.6 SPICE-netliste (.cir)](#s2-6)
  - [2.7 Stykliste (BOM) som CSV og Markdown](#s2-7)
  - [2.8 C99-header (.h)](#s2-8)
  - [2.9 Projektfiler (.eeproj.json) og bagudkompatibilitet](#s2-9)
  - [2.10 Den indbyggede brugermanual (F1)](#s2-10)
- [3. Værktøjer-fanen: tolv hurtigberegnere](#kap3)
  - [3.1 Enheder & E-serie](#s3-1)
  - [3.2 dB](#s3-2)
  - [3.3 Y-Δ & dæmpningsled](#s3-3)
  - [3.4 Spændingsdeler](#s3-4)
  - [3.5 Strømdeler](#s3-5)
  - [3.6 RC-attenuator](#s3-6)
  - [3.7 Effekttab & køling](#s3-7)
  - [3.8 Batterilevetid](#s3-8)
  - [3.9 RC-tid & NE555](#s3-9)
  - [3.10 Kabelfald](#s3-10)
  - [3.11 Passive filtre](#s3-11)
  - [3.12 Feedback-deler](#s3-12)
  - [3.13 Nøjagtighed og verifikation](#s3-13)
- [4. Modul 1: Op-amp & aktive filtre](#kap4)
  - [4.1 Funktioner](#s4-1)
  - [4.2 Felter i Aktiv filtersyntese](#s4-2)
  - [4.3 Arbejdsgang trin for trin](#s4-3)
  - [4.4 Forsyning, udgangssving og støj (Etape 13)](#s4-4)
  - [4.5 Op-amp applikationsbibliotek](#s4-5)
  - [4.6 Nøjagtighed og verifikation](#s4-6)
- [5. Modul 2: High-Speed PCB & SI](#kap5)
  - [5.1 Impedans](#s5-1)
  - [5.2 Tab & S-parametre](#s5-2)
  - [5.3 Timing & skew](#s5-3)
  - [5.4 Strøm (IPC-2152)](#s5-4)
  - [5.5 Vias](#s5-5)
  - [5.6 Spiralspole](#s5-6)
  - [5.7 Eksport](#s5-7)
  - [5.8 Nøjagtighed og verifikation](#s5-8)
- [6. Modul 3: PDN & Power Electronics](#kap6)
  - [6.1 PDN](#s6-1)
  - [6.2 SMPS-effekttrin](#s6-2)
  - [6.3 Kompensation](#s6-3)
  - [6.4 RC-snubber](#s6-4)
  - [6.5 Termik](#s6-5)
  - [6.6 Eksport](#s6-6)
  - [6.7 Nøjagtighed og verifikation](#s6-7)
- [7. Modul 4: EMC, EMI & ESD](#kap7)
  - [7.1 Knæfrekvens](#s7-1)
  - [7.2 Udstråling](#s7-2)
  - [7.3 Crosstalk](#s7-3)
  - [7.4 Skærmning](#s7-4)
  - [7.5 Ferritperle](#s7-5)
  - [7.6 CM-drossel](#s7-6)
  - [7.7 ESD](#s7-7)
  - [7.8 Ledningsbåren EMI (Etape 16)](#s7-8)
  - [7.9 Eksport](#s7-9)
  - [7.10 Nøjagtighed og verifikation](#s7-10)
- [8. Modul 5: High Voltage & Isolation](#kap8)
  - [8.1 Creepage & clearance](#s8-1)
  - [8.2 Slids / fræsning](#s8-2)
  - [8.3 Paschen](#s8-3)
  - [8.4 Eksport](#s8-4)
  - [8.5 Nøjagtighed og verifikation](#s8-5)
- [9. Modul 6: RF, impedanstilpasning & link budget](#kap9)
  - [9.1 Impedanstilpasning](#s9-1)
  - [9.2 Link budget](#s9-2)
  - [9.3 Kaskade (NF / IP3)](#s9-3)
  - [9.4 Eksport](#s9-4)
  - [9.5 Nøjagtighed og verifikation](#s9-5)
- [10. Modul 7: Mixed-signal / ADC-frontend](#kap10)
  - [10.1 ENOB-budget](#s10-1)
  - [10.2 Anti-aliasing & S/H (S&H-indsvingning)](#s10-2)
  - [10.3 Referencedrift](#s10-3)
  - [10.4 Oversampling](#s10-4)
  - [10.5 Eksport](#s10-5)
  - [10.6 Nøjagtighed og verifikation](#s10-6)
- [11. Modul 8: Sensor-interfacing](#kap11)
  - [11.1 Wheatstone-bro](#s11-1)
  - [11.2 Temperatur: NTC](#s11-2)
  - [11.3 Temperatur: Pt100/Pt1000](#s11-3)
  - [11.4 Temperatur: Termoelement](#s11-4)
  - [11.5 4-20 mA](#s11-5)
  - [11.6 Støj & lock-in](#s11-6)
  - [11.7 Eksport](#s11-7)
  - [11.8 Nøjagtighed og verifikation](#s11-8)
- [12. Modul 9: Diskrete halvledere, magnetik og tidskredsløb](#kap12)
  - [12.1 MOSFET](#s12-1)
  - [12.2 BJT](#s12-2)
  - [12.3 Spoler & magnetik](#s12-3)
  - [12.4 Pierce-oscillator](#s12-4)
  - [12.5 555](#s12-5)
  - [12.6 Zener & LDO](#s12-6)
  - [12.7 SOA & inrush (Etape 13)](#s12-7)
  - [12.8 Eksport](#s12-8)
  - [12.9 Nøjagtighed og verifikation](#s12-9)
- [13. Modul 10: Digitale interfaces, timing og logikniveauer](#kap13)
  - [13.1 I²C pull-up](#s13-1)
  - [13.2 RS-485 / CAN](#s13-2)
  - [13.3 Logikniveauer](#s13-3)
  - [13.4 Reset & debounce](#s13-4)
  - [13.5 Eksport](#s13-5)
  - [13.6 Nøjagtighed og verifikation](#s13-6)
- [14. Modul 11: Batteri, energy harvesting og lavenergibudget](#kap14)
  - [14.1 Strømprofil og levetid](#s14-1)
  - [14.2 Pulslast & peak-shaving](#s14-2)
  - [14.3 Ladning, NTC & UVLO](#s14-3)
  - [14.4 Eksport](#s14-4)
  - [14.5 Nøjagtighed og verifikation](#s14-5)
- [15. Modul 12: Kontrolteori, PID og faselåst sløjfe (PLL)](#kap15)
  - [15.1 PID-regulator](#s15-1)
  - [15.2 PLL loop-filter](#s15-2)
  - [15.3 Eksport](#s15-3)
  - [15.4 Nøjagtighed og verifikation](#s15-4)
- [16. Kendte begrænsninger](#kap16)
  - [16.1 Sikkerheds- og certificeringsforbehold](#s16-1)
  - [16.2 Bevidste udeladelser](#s16-2)
  - [16.3 Modelantagelser og kompromisser pr. modul](#s16-3)
  - [16.4 Platform og brugerflade](#s16-4)
  - [16.5 Anbefalede arbejdsgange](#s16-5)
  - [16.6 Fejlfinding under brug](#s16-6)
- [17. Installation og kompilering](#kap17)
  - [17.1 Fælles forudsætninger](#s17-1)
  - [17.2 Kompilering på Windows (Win32 / Win64)](#s17-2)
  - [17.3 Kompilering på Linux (GTK2 / Qt5 / Qt6)](#s17-3)
  - [17.4 Kompilering på macOS (Cocoa) – ikke testet](#s17-4)
  - [17.5 Kontrol af, at du kører den rigtige version](#s17-5)
  - [17.6 Fejlfinding ved kompilering](#s17-6)
- [18. Ofte stillede spørgsmål](#kap18)
- [19. Normativ litteraturliste](#kap19)

---

<a id="kap1"></a>
## 1. Indledning: Hvilken glæde har ingeniører af EE-Suite Pro?

En elektronikingeniør regner de samme ting igen og igen: en spændingsdeler med E96-værdier, en pull-up til en I²C-bus, en målimpedans for et forsyningsnet, en creepage-afstand, et loopfilter til en PLL. Beregningerne ligger typisk spredt i regneark, applikationsnoter, gamle håndnotater og webberegnere af ukendt kvalitet. Hver gang skal man finde den rigtige formel igen, kontrollere enhederne og afrunde til komponenter, man faktisk kan købe.

EE-Suite Pro samler disse beregninger i ét program med fælles talindtastning, fælles E-serie-afrunding og fælles eksport. Resultatet er ikke blot et tal: det er et realiseret kredsløb med indkøbbare komponenter, en netliste, der kan kontrolleres i en uafhængig simulator, en stykliste og en C-header, som firmwaren kan inkludere direkte.

<a id="s1-1"></a>
### 1.1 Fem grunde til at bruge EE-Suite Pro

Elektronikudvikling består af en lang række små beslutninger, der hver kræver en beregning: Hvilken modstand giver præcis 3,0 V til ADC'en? Kan regulatoren klare sig uden køleplade? Hvor bred skal en 50 Ω-bane være på netop dette print? Hvor mange afkoblingskondensatorer skal der til? Holder I²C-bussen stigetiden med 150 pF? Hver af beregningerne er overkommelig, men tilsammen æder de timer, og de fejl, der slipper igennem, bliver først fundet, når prototypen ligger på bordet.

EE-Suite Pro er skrevet til netop den hverdag. Programmet giver ingeniøren fem konkrete glæder:

**1. Fra krav til komponent på få sekunder.** Du skriver kravene, og programmet svarer med komponenter, du kan købe: E-serie-værdier, refdes, afvigelse fra den ideelle værdi og den faktiske ydelse med de afrundede værdier. Det gælder alt fra et 8. ordens elliptisk filter til en pull-up-modstand.

**2. Tal, du kan stole på og dokumentere.** Formlerne står i manualen og i kildekoden, og resultaterne er kontrolleret mod ngspice, en 2D-feltløser, NIST- og IEC-tabeller, `scipy.signal` og håndregning (se afsnittene *Nøjagtighed og verifikation* i hvert modulkapitel). Samme projektfil giver samme resultat om fem år, hvilket er guld værd ved en CE- eller IEC-audit.

**3. Robust design fra starten.** Programmet nøjes ikke med den nominelle værdi. Monte Carlo i Modul 1, den fælles worst-case-motor (min/typ/max over tolerance, temperaturkoefficient og temperaturområde), SOA-kontrol af MOSFET'er, klippekontrol i aktive filtre og termisk løbskhed viser, om designet også holder med de komponenter, du faktisk får.

**4. Én sammenhængende kæde fra beregning til firmware.** Beregningen ender ikke som et tal på en lap papir: Den bliver en SPICE-netliste til uafhængig kontrol, en stykliste til indkøb og en C99-header med konstanter, biquad-koefficienter, NTC-opslagstabeller og en færdig PID-funktion, som firmwaren kan inkludere direkte. Refdes er de samme i alle filer.

**5. Ro i maven ved fortrolige projekter.** Programmet har ingen netværkskode. Designparametre forlader aldrig computeren, og programmet virker lige godt i et air-gappet laboratorium, i et EMC-kammer og på en bærbar ved prøvestanden.

**Hvem har glæde af programmet?**

| Rolle | Typisk brug |
|---|---|
| Analogingeniør | Aktive filtre med ordensberegning, støj og udgangssving (Modul 1), ADC-frontend og ENOB (Modul 7), sensorer og målebroer (Modul 8) |
| Power-ingeniør | SMPS-effekttrin, kompensation, snubber og PDN (Modul 3), MOSFET-tab, SOA og inrush (Modul 9), køling (Værktøjer) |
| PCB- og SI-ingeniør | Impedans, tab, skew, strømbæreevne og vias (Modul 2), crosstalk og udstråling (Modul 4), isolationsafstande (Modul 5) |
| RF-ingeniør | Tilpasningsnetværk med Smith-diagram, link budget og kaskadeanalyse (Modul 6) |
| Embedded-/firmwareudvikler | I²C, RS-485, CAN og logikniveauer (Modul 10), batteribudget (Modul 11), digital PID med anti-windup og CMSIS-DSP-biquads direkte i C-headeren (Modul 1 og 12) |
| Test- og compliance-ingeniør | ESD-simulering, skærmning og præ-compliance-estimater (Modul 4), creepage og clearance (Modul 5) |
| Studerende og undervisere | Alle formler står i manualen, og hvert resultat kan kontrolleres i SPICE, så programmet er også et opslagsværk |

<a id="s1-2"></a>
### 1.2 Konkret hverdagsnytte og arbejdsflow

Programmet følger den samme arbejdsgang i alle moduler, fra specifikation til færdigt underlag:

```text
 Specifikation ──► Modul og under-fane ──► E-serie-afrunding ──► Analyse og grafer
                                                                       │
        ┌──────────────────────────────────────────────────────────────┘
        ▼
 Toleranceanalyse ──► SPICE-kontrol (ngspice/LTspice) ──► BOM + C-header ──► Projektfil (.eeproj.json)
```

**Trin 1 – Specifikation.** Skriv kravene ned: knækfrekvens, forstærkning, tilladt ripple, spændinger, strømme, temperaturområde, tolerancer og hvilket signalniveau kredsløbet skal klare.

**Trin 2 – Modul og under-fane.** Vælg det modul, der dækker opgaven. Hold musemarkøren over et felt for at se, hvordan værdien tolkes.

**Trin 3 – E-serie.** Den globale E-serie i værktøjslinjen styrer modstandene i alle moduler. Kondensatorer og spoler har deres egen serie i de moduler, hvor det er relevant, fordi de sjældent fås finere end E12 eller E24.

**Trin 4 – Resultater.** Læs resultattabellen og graferne. Sammenlign altid den ideelle værdi med E-serie-værdien. Afvigelsen vises direkte i tabellen eller som en ekstra kurve.

**Trin 5 – Tolerancer.** Kør en toleranceanalyse, hvor modulet har en (fx Monte Carlo i Modul 1), og vurdér, om resultatet holder over komponenternes tolerance.

**Trin 6 – Uafhængig kontrol.** Eksportér SPICE-netlisten (`Ctrl+E`) og kør den i ngspice eller LTspice. Netlisten bruger de afrundede E-serie-værdier, så simulatoren regner på det kredsløb, du faktisk bygger.

**Trin 7 – Dokumentation og firmware.** Eksportér styklisten (BOM) og C-headeren (`Ctrl+H`), og gem projektet (`Ctrl+S`), så designet kan genskabes og revideres senere.

Eksempler på, hvad det betyder i praksis:

| Opgave | Uden EE-Suite Pro | Med EE-Suite Pro |
|---|---|---|
| 4. ordens anti-aliasing-filter | Tabelopslag, håndregning af to Sallen-Key-trin, afrunding, separat simulering | Modul 1: specifikation ind, E96/E12-værdier ud, Bode, Monte Carlo, netliste, BOM og biquad-koefficienter til CMSIS-DSP |
| I²C-bus med 150 pF | Formel fra UM10204, regneark, gæt på E-serie | Modul 10: tilladt vindue over $C_b$, anbefalet E-serie-værdi med 20 % reserve, SPICE-kontrol |
| Køleplade til en lineær regulator | Regneark med termisk kæde | Værktøjer: $T_J$ med og uden køleplade og største $R_{\theta SA}$ på få sekunder |
| PID til firmware | Håndudledt Tustin-diskretisering | Modul 12: koefficienter `EE_CTRL_B0…A2` direkte i C-headeren |

<a id="s1-3"></a>
### 1.3 Hvorfor 100 % offline-afvikling er essentielt

EE-Suite Pro indeholder ingen netværkskode. Kildekoden bruger ingen HTTP-klient, ingen sockets og ingen eksterne tjenester, og programmet gemmer ikke indstillinger i registreringsdatabasen eller i skjulte konfigurationsfiler. Alt, hvad programmet ved om dit design, står i de felter, du ser, og i de filer, du selv gemmer. Det har fem konkrete fordele.

**Beskyttelse af IP og designparametre.** Filterkoefficienter, PDN-målimpedanser, isolationsafstande og PLL-parametre er forretningshemmeligheder. En webberegner sender dem til en server, hvor de kan blive logget, analyseret eller lække. EE-Suite Pro sender intet nogen steder hen.

**Air-gappede laboratorier og EMC-kamre.** Udviklingsnet i forsvars-, medico- og energisektoren er ofte fysisk adskilt fra internettet, og en bærbar computer i et EMC-kammer eller ved en prøvestand har sjældent forbindelse. Programmet virker fuldt ud uden netværk, inklusive den indbyggede manual og HTML-eksporten, som ikke henter skrifttyper, scripts eller billeder udefra.

**Deterministisk reproducerbarhed ved CE- og IEC-audits.** En auditor kan bede om dokumentation for, hvordan en værdi er fremkommet. Samme programversion og samme projektfil giver samme resultat, også om fem år. En webtjeneste kan ændre formel, tabel eller afrunding uden varsel, og den gamle version kan ikke genskabes. Gem den eksekverbare fil og projektfilen sammen med designdokumentationen.

**Uafhængighed af eksterne servere.** En tjeneste kan lukke, kræve abonnement eller være nede den dag, du skal frigive et print. EE-Suite Pro kræver kun den eksekverbare fil.

**Ingen uverificerede web-scripts.** Mange online-beregnere bygger på JavaScript, hvis formler og enheder ikke er dokumenteret. EE-Suite Pros formler står i kildekoden og i denne manual, og resultaterne er kontrolleret mod ngspice, feltløser, standardtabeller og håndregning (se [1.5](#s1-5) og afsnittene *Nøjagtighed og verifikation*).

> **BEMÆRK:** Programmet åbner kun én ekstern ressource, og kun når du beder om det: knappen **Åbn som HTML i browser** i manualvinduet skriver en lokal HTML-fil i systemets midlertidige mappe og beder operativsystemet åbne den i standardbrowseren. Filen indeholder kun manualen og ingen designdata.

<a id="s1-4"></a>
### 1.4 Samlet overblik over værktøjskassen

| Fane | Modul | Under-faner | Kapitel |
|---|---|---|---|
| 1 Op-Amp & Filtre | Modul 1 | Aktiv filtersyntese; Op-amp applikationsbibliotek (13 koblinger) | [kapitel 4](#kap4) |
| 2 PCB & SI | Modul 2 | Impedans; Tab & S-parametre; Timing & skew; Strøm (IPC-2152); Vias; Spiralspole | [kapitel 5](#kap5) |
| 3 PDN & SMPS | Modul 3 | PDN; SMPS-effekttrin; Kompensation; RC-snubber; Termik | [kapitel 6](#kap6) |
| 4 EMC/ESD | Modul 4 | Knæfrekvens; Udstråling; Crosstalk; Skærmning; Ferritperle; CM-drossel; ESD; Ledningsbåren EMI | [kapitel 7](#kap7) |
| 5 HV & Isolation | Modul 5 | Creepage & clearance; Slids / fræsning; Paschen | [kapitel 8](#kap8) |
| 6 RF & Link | Modul 6 | Impedanstilpasning; Link budget; Kaskade (NF / IP3) | [kapitel 9](#kap9) |
| 7 Mixed-signal | Modul 7 | ENOB-budget; Anti-aliasing & S/H; Referencedrift; Oversampling | [kapitel 10](#kap10) |
| 8 Sensorer | Modul 8 | Wheatstone-bro; Temperatur (NTC, Pt100/Pt1000, termoelement); 4-20 mA; Støj & lock-in | [kapitel 11](#kap11) |
| 9 Diskret | Modul 9 | MOSFET & BJT; Spoler & magnetik; Pierce & 555; Zener & LDO | [kapitel 12](#kap12) |
| 10 Digital I/O | Modul 10 | I²C pull-up; RS-485 / CAN; Logikniveauer; Reset & debounce | [kapitel 13](#kap13) |
| 11 Batteri | Modul 11 | Strømprofil & levetid; Pulslast & peak-shaving; Ladning, NTC & UVLO | [kapitel 14](#kap14) |
| 12 PID & PLL | Modul 12 | PID-regulator; PLL loop-filter | [kapitel 15](#kap15) |
| Værktøjer | Hurtigberegnere | 12 under-faner (se nedenfor) | [kapitel 3](#kap3) |

De tolv hurtigberegnere i Værktøjer-fanen:

| Nr. | Under-fane | Indhold |
|---:|---|---|
| 1 | Enheder & E-serie | Enhedsparser, præfikstabel, AWG 0000–40 ↔ mm²/mil/cmil/mΩ/m, dBm/dBW/W/mW/Vrms/Vpk/Vpp/dBV/dBu/dBµV, 1- og 2-komponent E-serie-syntese med låst komponent |
| 2 | dB | Effekt- og spændingsforhold, dB ↔ lineært, inkohærent og kohærent sum, dBm/dBV/dBu/dBµV/dBFS/dBc |
| 3 | Y-Δ & dæmpningsled | Kompleks Y↔Δ samt Pi, T, Bridged-T og L-pad med E-serie og nodeløser |
| 4 | Spændingsdeler | Kæde af op til 12 modstande med knudebelastning samt 2-R E-serie-optimering |
| 5 | Strømdeler | Op til 12 parallelle grene fra strøm- eller spændingskilde |
| 6 | RC-attenuator | $n$-sektions frekvenskompenseret deler og plot af under- og overkompensering |
| 7 | Effekttab & køling | Lineær regulator, MOSFET med temperaturkoefficient og termisk løbskhed, fast effekt, $R_{\theta SA,\max}$ |
| 8 | Batterilevetid | Hurtigestimat ud fra aktiv/sleep-cyklus |
| 9 | RC-tid & NE555 | Opladning/afladning til tærskel, Schmitt-oscillator, NE555 astabil og monostabil med $V_C(t)$-plot |
| 10 | Kabelfald | Cu/Al temperaturkorrigeret, DC/1-faset/3-faset, syntese af mindste mm² efter IEC 60228 og AWG |
| 11 | Passive filtre | RC, RL og LC lavpas/højpas med E-serie og Bode-plot |
| 12 | Feedback-deler | R1/R2 til regulator i E-serie med worst-case (V_ref-tolerance, R-tolerance + TK·ΔT, I_FB) og RSS, krav til V_out og største tilladte R-tolerance (Etape 12) |

Dertil kommer den indbyggede brugermanual med 15 kapitler og 58 sektioner, som åbnes med `F1` (se [2.10](#s2-10)).

<a id="s1-5"></a>
### 1.5 Hvordan kan du stole på tallene?

Alle beregninger er kontrolleret, før de blev leveret. Dette afsnit beskriver metoden; tallene for hvert modul står i afsnittet *Nøjagtighed og verifikation* sidst i hvert modulkapitel, for Værktøjer i [3.13](#s3-13) og for worst-case i [2.4](#s2-4).

**Byggestatus**

- Etape 10–15 er bygget med `lazbuild -B` uden fejl og uden compiler-advarsler (kun hints/notes).
- Bygget uden fejl og uden compiler-advarsler med `lazbuild` (FPC 3.2.2, Lazarus 3.0, GTK2) på Linux. Ikke bygget på Windows.
- En ren udpakning af `EESuitePro_Etape10.zip` bygger uden fejl og advarsler.

**Testmetode**

| Metode | Bruges til |
|---|---|
| ngspice | De eksporterede netlister køres og sammenlignes med motoren (Modul 1–4 og 6–12) |
| 2D-feltløser | Kalibrering og kontrol af de lukkede impedansformler i Modul 2 |
| Standarder og tabeller | IEC 61000-4-2 (ESD-kilde), NIST ITS-90 (termoelementer), IEC 60751 (Pt100), IEC 60228 (kabeltværsnit), Brooks' IPC-2152-kurver |
| Lærebogseksempler | Fx Otts DM-eksempel, L-netværk 50 → 200 Ω, kaskadeeksempel med Friis' formler |
| Håndregning | Alle 11 hurtigberegnere og en række moduleksempler |
| Fuzz-test | Tilfældige og ugyldige værdier direkte mod motorerne |
| GUI-test med FPU-undtagelser slået til | Alle moduler og under-faner, som på Windows |
| Uafhængig hjørneberegning (Etape 14–15) | Den fælles worst-case-motor og alle steder, den bruges, mod Python ([3.13](#s3-13)) |

**Generelle resultater**

- Alle tolv moduler er testet i GUI'en med FPU-undtagelser slået til (som på Windows), herunder ugyldige indtastninger, gem og indlæs af projektfil samt SPICE-, BOM- og C-header-eksport.
- GUI'en er startet, og der er taget skærmbilleder af Bode-plot, værktøjslinje og faner.
- Fælles for alle seks moduler og Værktøjer (Modul 7–12 og Værktøjer): motorerne er fuzz-testet med tilfældige og ugyldige værdier (0 fejl), GUI'en er kørt med FPU-undtagelser slået til, og projektfiler, BOM og C-header er testet. C-headeren oversættes uden advarsler med `gcc -std=c99 -Wall -Wextra -pedantic`.

<a id="s1-6"></a>
### 1.6 Sådan bruger du manualen

Kapitel 2 forklarer det, der er fælles for hele programmet: hovedvinduet, talindtastning, grafer, worst-case og eksport. Læs det først. Kapitel 3 beskriver Værktøjer-fanens tolv hurtigberegnere, og kapitel 4–15 beskriver Modul 1–12 ét modul pr. kapitel. Kapitel 16 samler alle kendte begrænsninger, og kapitel 17–19 indeholder installation, ofte stillede spørgsmål og litteraturliste.

Hvert funktionsafsnit er bygget ens:

1. **Formål og indhold**: hvad funktionen kan, og hvilke under-faner den har.
2. **Felter**: en tabel over indtastningsfelterne, grupperet som i programmet.
3. **Trin for trin**: arbejdsgangen fra indtastning til aflæsning, med formlerne programmet bruger.
4. **Eksempel på brug**: en konkret opgave fra hverdagen med indtastning, resultat og vurdering.
5. **Nøjagtighed og verifikation** (i slutningen af hvert modulkapitel): hvad resultaterne er kontrolleret imod, og hvor godt de passer.

Typografiske markeringer:

> **TIP:** Gode råd, der sparer tid eller giver et bedre design.

> **BEMÆRK:** Forhold, du skal kende for at bruge resultatet rigtigt.

> **ADVARSEL:** Forhold, hvor et forkert valg kan give et usikkert eller ikke-godkendeligt produkt.

Feltnavne og knapper står med **fed**, tastaturgenveje og filnavne med `fast bredde`, og formler er skrevet med matematisk notation. Tal skrives med dansk decimalkomma, som i programmet.

---

<a id="kap2"></a>
## 2. Fælles betjening, worst-case og eksport

Dette kapitel beskriver alt det, der virker ens i hele programmet. Læs det, før du går i gang med de enkelte moduler.

<a id="s2-1"></a>
### 2.1 Hovedvindue, global værktøjslinje og tastaturgenveje

Hovedvinduet har fra oven: menulinje, værktøjslinje, fanerne for modulerne og nederst en statuslinje.

```text
┌ Fil  Værktøjer  Hjælp ─────────────────────────────────────────────────────────┐
│ [Nyt][Åbn...][Gem] │ E-serie (R): [E96 ▾] [Worst-case...] │ [SPICE .cir][BOM CSV][BOM MD][C-header] │ [Hjælp] │
├────────────────────────────────────────────────────────────────────────────────┤
│ 1 Op-Amp & Filtre │ 2 PCB & SI │ 3 PDN & SMPS │ … │ 12 PID & PLL │ Værktøjer      │
├──────────────────────┬─────────────────────────────────────────────────────────┤
│ Indtastning          │  Resultattabel, grafer og under-faner                   │
│ (fast bredde,        │                                                         │
│  lodret rulning)     │                                                         │
├──────────────────────┴─────────────────────────────────────────────────────────┤
│ Statuslinje: seneste handling, fx "C-header gemt: …"                           │
└────────────────────────────────────────────────────────────────────────────────┘
```

**Værktøjslinjen**

| Knap/felt | Funktion |
|---|---|
| Nyt | Nyt projekt: alle moduler nulstilles til standardværdier (`Ctrl+N`) |
| Åbn... | Åbn en projektfil (`.eeproj.json`) (`Ctrl+O`) |
| Gem | Gem projektet (`Ctrl+S`) |
| E-serie (R) | Global E-serie for modstande i alle moduler (E6, E12, E24, E48, E96, E192 eller eksakt). Standard er E96 |
| Worst-case... | Fælles tolerancer, temperaturkoefficienter og temperaturområde for worst-case-rækkerne (`Ctrl+W`), se [2.4](#s2-4). Tooltippen viser de aktuelle værdier |
| SPICE .cir | Netliste for den aktive fane (`Ctrl+E`) |
| BOM CSV / BOM MD | Samlet stykliste fra alle moduler som CSV eller Markdown |
| C-header | Samlet C99-header fra alle moduler (`Ctrl+H`) |
| Rapport | Designrapport (HTML) for aktivt modul, udvalgte eller alle moduler (`Ctrl+R`), se [5.6](#s5-6) |
| Komponenter | Komponentdatabasen (`Ctrl+K`), se [5.5](#s5-5) |
| Hjælp | Brugermanualen ved kapitlet for den aktive fane (`F1`) |

**Menuer**

- **Fil:** Nyt projekt, Åbn projekt..., Gem projekt, Gem projekt som..., Eksportér SPICE-netliste (.cir)..., Eksportér BOM som CSV..., Eksportér BOM som Markdown..., Eksportér C99 header (.h)..., Afslut.
- **Værktøjer:** Hurtigberegnere (enheder, dB, delere, filtre ...) – skifter til Værktøjer-fanen (`F2`). Worst-case-indstillinger (tolerancer, TK, temperatur)... (`Ctrl+W`).
- **Hjælp:** Brugermanual (`F1`), Indholdsfortegnelse, Om EE-Suite Pro.

**Tastaturgenveje**

| Genvej | Funktion |
|---|---|
| `F1` | Åbn brugermanualen ved kapitlet for den aktive fane |
| `F2` | Gå til Værktøjer-fanen |
| `Ctrl+N` | Nyt projekt |
| `Ctrl+O` | Åbn projektfil |
| `Ctrl+S` | Gem projekt |
| `Ctrl+Shift+S` | Gem projekt som |
| `Ctrl+E` | Eksportér SPICE-netliste for den aktive fane |
| `Ctrl+H` | Eksportér C99-header for alle moduler |
| `Ctrl+W` | Fælles worst-case-indstillinger |
| `Ctrl+K` | Komponentdatabase |
| `Ctrl+R` | Designrapport (HTML) |
| `Ctrl+Q` | Afslut |
| `Alt+←` / `Alt+→` | Tilbage og frem i manualen |
| `Ctrl+F` | Gå til søgefeltet i manualen |
| `Esc` | Luk manualvinduet |

**Automatisk genberegning.** Der er ingen beregn-knap, du skal huske. Når et felt ændres, starter en kort timer (ca. ¼ sekund), og derefter regnes modulet igen. Felter med ugyldigt indhold farves røde, og tooltippen viser fejlen. Et felt med gyldigt indhold viser den fortolkede værdi i tooltippen, fx 4,7 kΩ for `4k7`. Modul 1 har desuden knapperne **Beregn nu** og **Kør Monte Carlo**, og alle moduler har **Nulstil modul**.

> **BEMÆRK:** Resultaterne er altid baseret på de værdier, der står i felterne lige nu. Et rødt felt bruger modulets standardværdi, indtil det er rettet, og resultattabellen viser en fejlmeddelelse, hvis en kombination af værdier ikke giver mening.

**High-DPI.** Alle mål skaleres med skærmens DPI i forhold til 96 DPI (funktionen `Px`). Indtastningskolonnen har fast bredde og ruller lodret; mellem den og resultaterne sidder en splitter, du kan trække i.

<a id="s2-2"></a>
### 2.2 Indtastningsregler og ingeniørnotation

Alle talfelter i programmet bruger enhedsparseren i `uCore_UnitParser.pas`. Parseren kaster aldrig en undtagelse; et ugyldigt felt bliver blot rødt.

| Skrivemåde | Betydning | Eksempel |
|---|---|---|
| SI-præfiks som suffiks | `p n u µ m k M G T` | `100n` = $100\cdot10^{-9}$, `50m` = 0,05 |
| Præfiks som decimaltegn (IEC 60062) | `4k7`, `2u2`, `1M5` | `4k7` = 4700, `2u2` = $2{,}2\cdot10^{-6}$ |
| R som decimaltegn | `4R7`, `R47` | 4,7 og 0,47 |
| Mega | `M`, `meg`, `MEG` | `1Meg` = `1M` = $10^6$ (`m` er milli) |
| Mikro | `u`, `µ` eller `μ` | `10u` = `10µ` |
| Enhed efter tallet | `Ohm`, `Ω`, `F`, `H`, `Hz`, `V`, `A`, `W`, `s`, `S` | `4,7 kΩ` og `4.7kOhm` er det samme |
| Decimaltegn | komma eller punktum | `1,5` og `1.5` |
| Videnskabelig notation | `e` eller `E` | `1.5e-6` |

> **ADVARSEL:** Store og små bogstaver betyder noget for præfikset: `m` er milli og `M` er mega. Skriv `1Meg`, hvis du vil være helt sikker på mega. I SPICE gælder det modsatte problem: SPICE skelner ikke mellem store og små bogstaver, så `1M` er 1 milli i en SPICE-netliste. Programmet skriver derfor altid `Meg` i eksporterede netlister (fx `GBW=10MegHz`).

**Enheder i resultaterne.** Resultater vises med SI-præfiks og dansk decimalkomma, fx `16,9 kΩ` eller `237,7 ns`. I eksporterede filer (SPICE, C-header, JSON og BOM-kolonnen `Værdi_SI`) bruges punktum som decimaltegn, så filerne kan læses af andre programmer.

<a id="s2-3"></a>
### 2.3 Grafer, redigerbare tabeller og kredsløbsdiagrammer

**Grafer (TAChart).** Graferne bruger lineære eller logaritmiske akser efter størrelsen: frekvensakser er næsten altid logaritmiske (dekader med 1-2-5-mærker), amplitude i dB er lineær, og impedans eller strøm over mange dekader vises med logaritmisk Y-akse.

- **Zoom:** træk et rektangel med musen fra øverste venstre til nederste højre hjørne.
- **Nulstil zoom:** klik i grafen (eller træk et rektangel den modsatte vej).
- **Signaturforklaring:** viser hver kurve; ideelle værdier og E-serie-værdier har hver deres farve, og grænser (fx $Z_{target}$, CISPR-grænse, $T_{J,\max}$) er stiplede.
- Under-faner med flere grafer (fx Bode, Group delay, Step-respons og Pol/nul i Modul 1) deler samme beregning; skift fane for at se de andre.

**Redigerbare tabeller (TStringGrid).** Flere værktøjer har tabeller, du skriver direkte i: kondensatorbanker (Modul 3, op til 12 rækker), kaskadetrin (Modul 6, op til 10), strømprofilens tilstande (Modul 11, op til 10), spændingsdelerens og strømdelerens modstande (Værktøjer, op til 12) og RC-attenuatorens sektioner (Værktøjer, op til 12).

1. Klik i en celle, og skriv værdien med ingeniørnotation.
2. Tryk `Enter` eller `Tab` for at gå videre; beregningen opdateres automatisk.
3. Brug feltet for antal rækker (eller knapperne **Tilføj tilstand** og **Fjern markeret tilstand** i Modul 11) for at ændre tabellens størrelse.
4. I Værktøjer-fanen fyldes nye, tomme rækker automatisk med standardværdier, når antallet øges.

**Kredsløbsdiagrammer.** Moduler med et realiseret kredsløb viser komponenterne i en tabel (fx **Trin & komponenter** i Modul 1) med refdes, ideel værdi, E-serie-værdi og afvigelse. Refdes følger modulets nummerområde: R101 er første modstand i trin 1 i Modul 1, R301 hører til Modul 3, og R1201 hører til Modul 12. Samme refdes bruges i SPICE-netlisten, styklisten og C-headeren, så du kan følge en komponent gennem alle eksportfiler.

<a id="s2-4"></a>
### 2.4 Fælles worst-case (min/typ/max)

En nominel beregning siger, hvad kredsløbet gør med de værdier, der står på tegningen. En worst-case-beregning siger, hvad det gør med de komponenter, du faktisk får: modstande på ±1 %, der også driver med temperaturen, en forsyning på ±5 % og en reference med tolerance. Fra Etape 14 har programmet én fælles motor til det (`uCore_WorstCase.pas`) og én fælles indstilling i værktøjslinjen.

**Trin 1 – Indstillinger.** Klik **Worst-case...** i værktøjslinjen (eller `Ctrl+W`). Dialogen har fem grupper:

| Gruppe | Felter | Standard |
|---|---|---|
| Modstande | Tolerance ±, TK ± | 1 %, 100 ppm/K |
| Kondensatorer | Tolerance ±, TK ± | 5 %, 200 ppm/K |
| Spoler (Etape 15) | Tolerance ±, TK ± | 10 %, 200 ppm/K |
| Forsyning og referencer | Forsyning ±, reference/tærskel ±, reference-TK ± | 5 %, 1 %, 50 ppm/K |
| Omgivelsestemperatur | T_min, T_max | −40 °C, 85 °C |

**Standardværdier** fylder standarden ind igen. **OK** kontrollerer felterne (tolerancer 0–50 %, TK 0–5000 ppm/K, −200 °C ≤ T_min ≤ T_max ≤ 300 °C) og skriver en rød fejltekst i dialogen, hvis noget er galt. Alle berørte faner regnes straks igen. Indstillingerne gemmes i projektfilen under `settings` → `worstCase`; en fil fra Etape 13 eller ældre indlæses med standardværdierne.

**Trin 2 – Metoden.** Hver variabel har en nominel værdi ved 25 °C, en tolerance og en TK. Ved temperaturen $T$ er den relative afvigelse

$$d(T) = \frac{tol}{100} + |TK|\cdot 10^{-6}\cdot|T - 25\,°C|$$

Programmet sætter hver variabel til $Nom\cdot(1 \pm d)$ og gennemregner alle $2^n$ fortegnskombinationer ved $T_{min}$, 25 °C og $T_{max}$ (25 °C kun når den ligger i området). Ved mere end 12 variable bruges fortegnet af den partielle afledte i nominelpunktet; det er eksakt for monotone funktioner som en spændingsdeler (kontrolleret med 14 variable mod fuld gennemregning). TK'ens fortegn er ukendt for en tilfældig komponent, så den lægges til tolerancen som et symmetrisk bånd. Når resultatet også afhænger direkte af temperaturen (zenerens TK, diodens $V_f$), indgår det i hjørnerne og som et særskilt bidrag med navnet *temperatur*.

**Trin 3 – Aflæsning.** Hver worst-case-række viser min … max, afvigelsen i procent fra nominel og det største bidrag:

$$S_i = \frac{F(x_i^+) - F(x_i^-)}{2} \qquad RSS = \sqrt{\textstyle\sum S_i^2} \qquad \text{andel}_i = S_i^2/RSS^2$$

Hjørnerne er en garanteret grænse for de angivne tolerancer. RSS bruges kun til at rangordne bidragene. Det største bidrag fortæller, hvilken komponent det betaler sig at stramme op.

**Hvor det bruges**

| Fane | Worst-case-rækker | Variabler |
|---|---|---|
| Værktøjer → Spændingsdeler ([3.4](#s3-4)) | $V_k$ min … max og forholdet $V_k/V_{in}$ med kun R | $V_{in}$, alle R og belastende $R_L$ |
| Modul 8 → NTC ([11.2](#s11-2)) | Målefejl i °C ved T_eval og største fejl i området; fejlbånd i grafen | NTC-R og β (egne felter), R_serie, R_par |
| Modul 9 → 555 ([12.5](#s12-5)) | Frekvens og duty eller pulsbredde | R_A, R_B, C, 555'ens egen tidsfejl, $V_{CC}$ og $V_f$ med diode |
| Modul 9 → Zener ([12.6](#s12-6)) | $I_{Z,min}$, $P_{Z,max}$, $V_{out}$ | $V_{in}$- og $I_L$-interval, $V_Z$ med tolerance og TK (eget felt), R_s |
| Modul 10 → I²C ([13.1](#s13-1)) | Stigetid og strøm i lav tilstand med OK-markering | $V_{DD}$, R_p, C_b |
| Modul 11 → UVLO ([14.3](#s14-3)) | $V_{start}$ og $V_{stop}$ med overlap-kontrol | R1, R2, R3, $V_{ref}$, $I_{hys}$ (egne tolerancer) |

**Etape 15: alle moduler.** Fra Etape 15 har alle moduler worst-case-rækker. De står under modulets egne resultater som min … max (spredning; mest X).

| Fane | Worst-case-rækker (Etape 15) | Variabler |
|---|---|---|
| Værktøjer | Strømdeler, RC-attenuator, køleplade ($T_j$ ved $T_{max}$), RC-tid og NE555, kabelfald, passive filtre ($f_c$) | R, C, L, forsyning og temperatur |
| Værktøjer → Feedback-deler ([3.12](#s3-12)) | $V_{out}$ min … max og RSS som før | R-tolerance, TK og ΔT fra de fælles indstillinger, når afkrydsningsfeltet er slået til |
| Modul 1 | Forstærkning ved referencefrekvensen (alle hjørner) og $f_c$ (fortegnsmetode) i rapporten; Monte Carlo kan bruge tolerance + TK·ΔT | Alle R og C i filteret |
| Modul 2 → Strøm | Sporets temperatur, R, ΔV og I²R ved $T_{A}$ = $T_{min}$ og $T_{max}$ | Omgivelsestemperatur |
| Modul 3 | SMPS-ripple og $I_{pk}$; kompensatorens $f_c$ og fasemargin (advarsel under 30°); $T_j$ og puls-$T_j$ | L, $C_{out}$, $V_{in}$-område, R1–R3, C1–C3, $T_A$ |
| Modul 4 | Ferritperlens dæmpning; CM-drosslens L, SRF og margin | Z-skala (spole-tolerance), $C_{shunt}$, $A_L$, $C_w$ |
| Modul 5 | Clearance og creepage | Arbejdsspænding · (1 + forsyningstolerance) |
| Modul 6 | Indskudstab og return loss ved $f_0$ | Netværkets L og C |
| Modul 7 | S&H-fejl i LSB ved $t_{acq}$; referencedrift med fælles reference-tolerance og TK | $R_{filt}$, $C_{filt}$, reference |
| Modul 8 | Broens nuloffset (mV/V og µε); 4–20 mA compliance-margin og $V_{fault}$ | Kompletteringsmodstande; $R_{shunt}$, $V_{s,min}$, kobber ved $T$ |
| Modul 9 | Pierce-pulling (ppm) og $|R_{neg}|$/ESR; SOA-$T_j$ over $T_{min}$ … $T_{max}$; LDO-$T_j$ ved $T_{max}$ og $V_{in,max}$ | C1, C2; $V_{in}$, $C_{last}$, $T_C$ |
| Modul 10 | RS-485 fail-safe-spænding; debounce- og reset-tider | $V_{CC}$, bias- og termineringsmodstande; R, C, $V_{DD}$, $V_{th}$ |
| Modul 11 | Ladestrøm fra $R_{prog}$ og lade-IC'ens $T_j$; pulslastens C og UVLO med fælles tolerancer | $R_{prog}$, $T_A$; C-tolerance + TK; UVLO-R og $V_{ref}$ |
| Modul 12 | PID: $K_p$, $K_i$, $K_d$ og fasemargin; PLL: $f_c$ og fasemargin | Op-amp-realiseringens R og C; loop-filterets R og C |

**Afkrydsningsfeltet *Brug fælles worst-case-indstillinger*.** Feedback-deleren, referencedriften i Modul 7, pulslastens kondensator og UVLO i Modul 11 og Monte Carlo i Modul 1 har egne tolerancefelter. De har nu et afkrydsningsfelt, som er slået til som standard. Når det er slået til, er felterne gråtonede og viser de fælles værdier (fx feedback-delerens ΔT = største $|T-25\,°C|$). Fjern fluebenet for at indtaste databladsværdier. Et projekt gemt før Etape 15 indlæses med fluebenet fjernet, så de gemte værdier bruges uændret.

> **BEMÆRK:** Felter uden afkrydsningsfelt (zenerens $V_Z$-tolerance, UVLO's $I_{hys}$-tolerance, NTC'ens R- og β-tolerance) har stadig forrang for tolerancen. TK og temperaturområde kommer altid fra de fælles indstillinger.

> **BEMÆRK:** Referencedriften i Modul 7 bruger som standard den fælles reference-tolerance (1 %, 50 ppm/K). En præcisionsreference er ofte meget bedre; fjern fluebenet og indtast databladets værdier.

> **ADVARSEL:** Worst-case dækker kun de nævnte komponenter. Op-amp-offset, ADC-fejl, ældning, lodning og fugt skal lægges til. Kontrollér de indtastede tolerancer mod databladene for de komponenter, du faktisk bruger.

**Verifikation.** Alle seks beregninger er sammenlignet med en uafhængig Python-implementering, der gennemregner alle hjørner direkte: 47 tilfælde, største relative afvigelse under $10^{-13}$. En fuzz-test med 43 500 tilfældige kombinationer af indstillinger og indtastninger gav ingen undtagelser (FPU-undtagelser slået til) og altid min ≤ nominel ≤ max. Etape 15: alle nye beregninger mod uafhængig Python (største afvigelse $5\cdot10^{-14}$), alle nominelle værdier mod modulernes egne analyser (26 kontroller, 0 afvigelser), filterets forstærkning mod Monte Carlo (hjørnerne omslutter altid Monte Carlo) og fuzz med 9 280 resultater uden undtagelser.

<a id="s2-5"></a>
### 2.5 Eksportmatrix for Modul 1–12 og Værktøjer

| Modul | SPICE `.cir` (aktiv fane) | BOM (refdes) | C-header (præfiks) |
|---|---|---|---|
| 1 Op-amp & filtre | .ac (og .tran for step), op-amp-subkredsløb | R1xx, C1xx, U1xx | `FILTER_*` (orden, frekvenser, komponenter, `FILTER_SOS`, `FILTER_SOS_CMSIS`) |
| 2 PCB & SI | RLGC-stige, 20 sektioner pr. bølgelængde ved fmax | – | `EE_PCB_*` |
| 3 PDN & SMPS | PDN-netværk (I-kilde, V(pdn) = Z) og kompensator med ideel fejlforstærker | R3xx, C3xx, L301 | `EE_PDN_*`, `EE_SMPS_*`, `EE_THERM_*` |
| 4 EMC, EMI & ESD | ESD-netværk (PWL-kilde, TVS som B-kilde) og perlefilter (.ac) | R4xx, C4xx, L4xx, D4xx, FB4xx | `EE_EMC_*`, `EE_XTALK_*`, `EE_SHIELD_SE_DB`, `EE_ESD_*` |
| 5 HV & isolation | – (Modul 1 eksporteres i stedet) | – | `EE_ISO_*`, `EE_PASCHEN_VB_V` |
| 6 RF | Tilpasningsnetværk med E-serie-værdier, komponenttab og kilde/last (.ac) | L6xx, C6xx | `EE_RF_MATCH_*`, `EE_RF_LINK_*`, `EE_RF_CASC_*` |
| 7 Mixed-signal | S&H-kredsløb med kontakt og samplepuls (.tran) | R7xx, C7xx | `EE_ADC_*` |
| 8 Sensorer | Bro (.op) og NTC-deler (.dc-temperatursweep) | R8xx, RT801 | `EE_SENS_*` (inkl. Steinhart-Hart og LUT) |
| 9 Diskret | Efter aktiv fane: MOSFET-switchtrin, spole, Pierce (.ac), 555 med hysteresekontakt, Zener (.dc) | R9xx, C9xx, L9xx, Q9xx, D9xx, Y9xx, U9xx | `EE_DISC_*` |
| 10 Digital I/O | I²C-bus, RS-485 fail-safe (.op) eller CAN (.ac), niveauskifter, RC-debounce/reset | R10xx, C10xx, Q10xx | `EE_DIO_*` |
| 11 Batteri | Batteri med R_int og kondensator med ESR under pulslast; NTC-deler (.dc) og UVLO (.tran med rampe) | R11xx, C11xx, U11xx, RT1101 | `EE_BAT_*` |
| 12 PID & PLL | PID i lukket sløjfe (.tran) og regulator alene (.ac); PLL-loopfilter (.ac for Z(jω)) og hele sløjfen som lineær fasemodel (.tran) | R12xx, C12xx, U1201 | `EE_CTRL_*`, `EE_PLL_*` |
| Værktøjer | – (Modul 1 eksporteres i stedet) | – | – |

- **SPICE** laves for den aktive fane. Har fanen ingen netliste (Modul 5 og Værktøjer), eksporteres Modul 1 i stedet, og statuslinjen siger det.
- **BOM** og **C-header** samler bidrag fra alle moduler, der har et gyldigt design.
- Standardfilnavne: `eesuite_<modul-id>.cir`, `eesuite_bom.csv`, `eesuite_bom.md` og `eesuite_config.h`.

<a id="s2-6"></a>
### 2.6 SPICE-netliste (.cir)

**Fil → Eksportér SPICE-netliste (.cir)...** (`Ctrl+E`). Netlisten er kompatibel med både LTspice og ngspice og kræver ingen eksterne biblioteker.

- Hovedet er kommentarlinjer med titel, program, version og tidspunkt.
- Komponenterne har de afrundede E-serie-værdier og refdes efter modulets nummerområde.
- Op-amps er en enkeltpolet makromodel med $A_{OL}$ og GBW, defineret som subkredsløb i filen.
- Analysen er `.ac`, `.tran`, `.op` eller `.dc` afhængigt af modulet, og mange netlister har `.meas`-linjer, så resultatet kan sammenlignes direkte med programmet.
- Mega skrives altid som `Meg`, fordi SPICE ikke skelner mellem `M` og `m`.

Eksempel: standarddesignet i Modul 1 (4. ordens Butterworth-lavpas, 1 kHz, Sallen-Key, R E96, C E12), som programmet eksporterer det:

```spice
* Modul 1: Op-Amp & Aktiv Filter-syntese
* Genereret af EE-Suite Pro 1.0.0 - 2026-12-02 13:02
* Kompatibel med LTspice og ngspice

* Aktivt filter: Butterworth Lavpas (LP), orden 4, 2 trin, 2 op-amps
* fc = 1kHz
* Komponentværdier: E-serie (R E96, C E12)

VIN in 0 DC 0 AC 1 PULSE(0 1 0 335.27n 335.27n 3.3527m 6.7054m)

* Trin 1: LP 2.o, Sallen-Key LP2, f0=1kHz, Q=0.5412, K=1
R101 in s1_a 16.9k
R102 s1_a s1_b 12.4k
C101 s1_a n1 12n
C102 s1_b 0 10n
XU101 s1_b n1 n1 OPAMP_EE

* Trin 2: LP 2.o, Sallen-Key LP2, f0=1kHz, Q=1.3066, K=1
R201 n1 s2_a 8.66k
R202 s2_a s2_b 3.57k
C201 s2_a out 82n
C202 s2_b 0 10n
XU201 s2_b out out OPAMP_EE

* Enkelt-pol op-amp makromodel: Aol=316228 V/V, GBW=10MegHz, Rout=10 ohm
.subckt OPAMP_EE inp inn out
Rin inp inn 1T
G1 0 int inp inn 1
Rp int 0 316.228k
Cp int 0 15.915494n
E1 obuf 0 int 0 1
Ro obuf out 10
.ends OPAMP_EE

.ac dec 100 10 100k
* For step-respons: udkommentér .ac og aktivér linjen nedenfor
*.tran 1.67635u 3.3527m
.end
```

Kørsel:

```bash
# ngspice i batch-tilstand
ngspice -b eesuite_mod1_filter_opamp.cir
# ngspice interaktivt med plot
ngspice eesuite_mod1_filter_opamp.cir
ngspice 1 -> run
ngspice 2 -> plot vdb(out)
```

I LTspice åbnes `.cir`-filen med **File → Open** (vælg filtypen *Netlists*) og køres med **Run**.

> **BEMÆRK – `.ac` mod `.tran` i batch:** ngspice i batch-tilstand (`ngspice -b`) udfører kun `.meas` for én analysetype pr. kørsel. I Modul 12 er `.ac`-linjerne derfor kommenteret ud; fjern `*` foran dem og sæt `*` foran `.tran`-linjerne for at køre AC-analysen. I Modul 1 er det omvendt: `.ac` er aktiv, og `.tran` til step-responsen er kommenteret ud. LTspice kører også kun én analyse ad gangen.

> **ADVARSEL:** Linjemodellen i Modul 2 fastfryser R, L, G og C ved referencefrekvensen. Brug fanen *Tab & S-parametre* til frekvensafhængige tab.

<a id="s2-7"></a>
### 2.7 Stykliste (BOM) som CSV og Markdown

**BOM CSV** og **BOM MD** samler komponenter fra alle moduler, der har et gyldigt design. Ens komponenter slås sammen på én linje med samlet antal og alle refdes.

**CSV** bruger semikolon som skilletegn (så den åbner direkte i et dansk Excel) og har kolonnerne `Pos`, `Antal`, `Reference`, `Type`, `Værdi`, `Værdi_SI`, `Tolerance`, `Pakke`, `Beskrivelse` og `Gruppe`. Uddrag af en rigtig eksport:

```text
Pos;Antal;Reference;Type;Værdi;Værdi_SI;Tolerance;Pakke;Beskrivelse;Gruppe
1;1;"R101";"Modstand";"16.9 kΩ";16900;"1% E96";"0603";"Tyndfilm, frekvens/Q-bestemmende (ideel 16.967 kΩ)";""
2;1;"R102";"Modstand";"12.4 kΩ";12400;"1% E96";"0603";"Tyndfilm, frekvens/Q-bestemmende (ideel 12.441 kΩ)";""
3;1;"C101";"Kondensator";"12 nF";1.2E-8;"5% E12";"0805";"C0G/NP0, frekvens/Q-bestemmende (ideel 12 nF)";""
4;2;"C102, C202";"Kondensator";"10 nF";1E-8;"5% E12";"0805";"C0G/NP0, frekvens/Q-bestemmende (ideel 10 nF)";""
5;1;"U101";"Op-amp";"GBW >= 54.1 kHz";0;"-";"SOIC-8/SOT-23-5";"Op-amp, GBW valgt 10 MHz, SR 10 V/µs";""
```

Kolonnen `Værdi_SI` har tallet i SI-enheder med punktum, så den kan bruges til sortering og opslag i et ERP- eller PLM-system.

**Markdown** har en samlet tabel og en detaljeret tabel pr. trin, så den kan lægges direkte i et git-repository eller en wiki:

```markdown
# EE-Suite Pro – Stykliste

_Genereret af EE-Suite Pro 1.0.0, 2026-12-02 13:02_

| Pos | Antal | Reference | Type | Værdi | Tolerance | Pakke | Beskrivelse | Gruppe |
|---:|---:|---|---|---|---|---|---|---|
| 1 | 1 | R101 | Modstand | 16.9 kΩ | 1% E96 | 0603 | Tyndfilm, frekvens/Q-bestemmende (ideel 16.967 kΩ) |  |
| 10 | 1 | L301 | Spole | 3.406 µH |  |  | Effekttrin-spole (Synkron buck), I_pk 5.75 A, I_rms 5.02 A |  |
```

<a id="s2-8"></a>
### 2.8 C99-header (.h)

**Fil → Eksportér C99 header (.h)...** (`Ctrl+H`) samler konstanter fra alle moduler i én `.h`-fil:

- Include-guard efter filnavnet (fx `EESUITE_CONFIG_H`) og `extern "C"` til C++.
- Hver værdi er et `#define` med parentes om og en kommentar med enheden; alle fysiske størrelser er i SI-enheder og skrevet som `float`-literaler (`f`-suffiks).
- Arrays (filterkoefficienter, NTC-LUT) er `static const float`.
- Navnene har et præfiks pr. modul (se [2.5](#s2-5)).
- Headeren er testet med `gcc -std=c99 -Wall -Wextra -pedantic` uden advarsler.

Uddrag af en rigtig eksport:

```c
/*
 * EE-Suite Pro – konstanter og filterkoefficienter
 * Genereret af EE-Suite Pro 1.0.0 – 2026-12-02 13:02
 * C99-kompatibel. Alle fysiske størrelser i SI-enheder.
 */
#ifndef EESUITE_CONFIG_H
#define EESUITE_CONFIG_H

#ifdef __cplusplus
extern "C" {
#endif

/* ---------------------------------------------------------------------- */
/* Modul 1: Aktivt filter – overordnede parametre */
/* ---------------------------------------------------------------------- */
#define FILTER_APPROX                            "Butterworth"
#define FILTER_RESPONSE                          "Lavpas (LP)"
#define FILTER_ORDER                             (4)
#define FILTER_NUM_STAGES                        (2)
#define FILTER_FC_HZ                             (1.00000000E+03f)  /* knækfrekvens */

/* Trin 1: LP 2.o – Sallen-Key LP2 */
#define FILTER_STAGE1_Q                          (5.41196100E-01f)
#define FILTER_STAGE1_R101_OHM                   (1.69000006E+04f)  /* ideel 16967.1 */

/* ---------------------------------------------------------------------- */
/* Modul 12: Kontrolteori, PID og faselåst sløjfe (PLL) */
/* ---------------------------------------------------------------------- */
#define EE_CTRL_TS_S                             (5.00000000E-03f)  /* samplingperiode */
#define EE_CTRL_KP                               (2.00000000E+00f)
#define EE_CTRL_KI                               (4.00000000E+00f)
#define EE_CTRL_KD                               (1.00000000E-01f)
#define EE_CTRL_TF_S                             (5.00000000E-03f)
#define EE_CTRL_DISCRETIZATION                   "Tustin (bilineær)"
/* u[k] = B0*e[k] + B1*e[k-1] + B2*e[k-2] - A1*u[k-1] - A2*u[k-2] */
#define EE_CTRL_B0                               (1.53433333E+01f)
#define EE_CTRL_B1                               (-2.93266667E+01f)
#define EE_CTRL_B2                               (1.39966667E+01f)
#define EE_CTRL_A1                               (-1.33333333E+00f)
#define EE_CTRL_A2                               (3.33333333E-01f)

#ifdef __cplusplus
}
#endif

#endif /* EESUITE_CONFIG_H */
```

Brug i firmwaren, fx med CMSIS-DSP:

```c
#include "arm_math.h"
#include "eesuite_config.h"

#define NUM_STAGES FILTER_NUM_STAGES
static float32_t state[4 * NUM_STAGES];
static arm_biquad_casd_df1_inst_f32 lp;

void filter_init(void)
{
    /* FILTER_SOS_CMSIS har a1 og a2 med modsat fortegn, som CMSIS forventer */
    arm_biquad_cascade_df1_init_f32(&lp, NUM_STAGES, (float32_t *)FILTER_SOS_CMSIS, state);
}
```

Kontrol af headeren:

```bash
gcc -std=c99 -Wall -Wextra -pedantic -fsyntax-only -x c eesuite_config.h
```

<a id="s2-9"></a>
### 2.9 Projektfiler (.eeproj.json) og bagudkompatibilitet

Projektet gemmes som JSON med filendelsen `.eeproj.json` (**Fil → Gem projekt**, `Ctrl+S`). Filen har felterne `application`, `version`, `format`, `saved`, `modules` og `settings`. Under `modules` har hvert modul sin egen sektion navngivet efter modulets ID; under `settings` gemmes den globale E-serie (`rSeries`) og den aktive fane (`activeTab`).

| Modul-ID | Fane |
|---|---|
| `mod1_filter_opamp` | 1 Op-Amp & Filtre |
| `mod2_pcb_si` | 2 PCB & SI |
| `mod3_pdn_smps` | 3 PDN & SMPS |
| `mod4_emc` | 4 EMC/ESD |
| `mod5_hv_isolation` | 5 HV & Isolation |
| `mod6_rf` | 6 RF & Link |
| `mod7_mixedsignal` | 7 Mixed-signal |
| `mod8_sensors` | 8 Sensorer |
| `mod9_discrete` | 9 Diskret |
| `mod10_digitalio` | 10 Digital I/O |
| `mod11_battery` | 11 Batteri |
| `mod12_controlpll` | 12 PID & PLL |
| `tools_eseries` | Værktøjer |

Forkortet udsnit af en rigtig projektfil (de fleste felter i Modul 1 og alle andre moduler er udeladt her):

```json
{
  "application" : "EE-Suite Pro",
  "version" : "1.0.0",
  "format" : 1,
  "saved" : "2026-12-02T13:02:38",
  "modules" : {
    "mod1_filter_opamp" : {
      "module" : "mod1_filter_opamp",
      "filter" : {
        "response" : 0,
        "approx" : 0,
        "order" : 4,
        "fc" : 1.0000000000000000E+003,
        "rSeries" : "E96",
        "cSeries" : "E12",
        "mcIterations" : 200,
        "sampleRate" : 4.8000000000000000E+004
      }
    }
  },
  "settings" : {
    "rSeries" : "E96",
    "activeTab" : 0
  }
}
```

**Bagudkompatibilitet.** Når en fil indlæses, nulstilles hvert modul først til standardværdier, og derefter indlæses de nøgler, filen har. En fil fra en tidligere etape indlæses derfor, og moduler eller felter, der ikke fandtes dengang, starter med standardværdier. Projektfiler fra Etape 5, 6, 7, 8 og 9 kan indlæses. I Værktøjer er de gamle nøgler (`value`, `kind`, `series`, `mode`, `locked`) bevaret; de nye felter har præfikser pr. værktøj, og tabellerne gemmes som `vd_rows`, `id_rows` og `ra_rows`.

**Arbejdsgang med versionsstyring.**

1. Gem projektfilen i samme git-repository som skemaet og layoutet.
2. Commit projektfil, `eesuite_config.h` og BOM sammen, så de altid passer til hinanden.
3. Brug `git diff` på projektfilen for at se præcis, hvilke parametre der er ændret mellem to revisioner.

> **BEMÆRK:** Filen er almindelig tekst. Rediger den kun med forsigtighed; ugyldige værdier erstattes af standardværdier ved indlæsning.

<a id="s2-10"></a>
### 2.10 Den indbyggede brugermanual (F1)

Etape 10 har en interaktiv brugermanual inde i programmet. Den er skrevet i `uUI_Help.pas` med standard-LCL og -FCL og kræver ingen ekstra filer, ingen browser og ingen netværksforbindelse.

#### Åbning af manualen og kontekstfølsom F1

Manualen åbnes på tre måder:

1. **`F1`** åbner manualen ved kapitlet for den aktive fane.
2. **Hjælp → Brugermanual** gør det samme, og **Hjælp → Indholdsfortegnelse** åbner forsiden.
3. Knappen **Hjælp** yderst til højre i værktøjslinjen.

| Aktiv fane | Manualen åbner ved |
|---|---|
| 1 Op-Amp & Filtre | Kapitel 3: Modul 1 |
| 2 PCB & SI | Kapitel 4: Modul 2 |
| 3 PDN & SMPS | Kapitel 5: Modul 3 |
| 4 EMC/ESD | Kapitel 6: Modul 4 |
| 5 HV & Isolation | Kapitel 7: Modul 5 |
| 6 RF & Link | Kapitel 8: Modul 6 |
| 7 Mixed-signal | Kapitel 9: Modul 7 |
| 8 Sensorer | Kapitel 10: Modul 8 |
| 9 Diskret | Kapitel 11: Modul 9 |
| 10 Digital I/O | Kapitel 12: Modul 10 |
| 11 Batteri | Kapitel 13: Modul 11 |
| 12 PID & PLL | Kapitel 14: Modul 12 |
| Værktøjer | Kapitel 2: Værktøjer-fanen |

Manualens 15 kapitler: 1 Velkommen og hurtigstart; 2 Værktøjer-fanen; 3–14 Modul 1–12; 15 Eksportformater, projektfiler, verifikation og begrænsninger. Kapitlerne har tilsammen 56 sektioner.

#### Indholdstræ, sider og links

```text
┌ EE-Suite Pro – Brugermanual ───────────────────────────────────────────────────┐
│ [← Tilbage][Frem →][Indholdsfortegnelse]  Søg: [________][Søg]  [Åbn som HTML i browser][Gem HTML-manual...] │
├──────────────────────────┬─────────────────────────────────────────────────────┤
│ Indholdsfortegnelse      │ Kapitel 3: Modul 1: Op-amp og aktive filtre (link)  │
│ ▸ 1 Velkommen …          │   3.1 Filtertyper … (links til kapitlets sektioner)  │
│ ▾ 3 Modul 1 …            │   ▸ 3.2 Topologier                                   │
│     3.1 Filtertyper …    │                                                     │
│     3.2 Topologier  ◄    │ 3.2 Topologier                                      │
│     …                    │ tekst, tabel, formelboks, note …                    │
│                          │ Til toppen ↑   ← Forrige   Næste →                  │
├──────────────────────────┴─────────────────────────────────────────────────────┤
│ 3.2 Topologier                                              (statuslinje)       │
└────────────────────────────────────────────────────────────────────────────────┘
```

**Indholdstræet** til venstre har alle 15 kapitler med deres sektioner. Klik på et kapitel eller en sektion for at åbne det. Træet følger altid den viste side, også når du navigerer med links eller historik.

**Sidetyper**

| Side | Indhold |
|---|---|
| Indholdsfortegnelse | Alle kapitler og sektioner som links |
| Kapitelside | Kapitlets indledning, "I dette kapitel:" med links og et uddrag af hver sektion, krydshenvisninger, "Til toppen ↑", forrige/næste kapitel og Indholdsfortegnelse |
| Sektionsside | Link til kapitlet, hurtig-indholdsfortegnelse over kapitlets sektioner (den aktuelle markeret med ▸), overskrift, indhold, "Krydshenvisninger:", "Til toppen ↑", ← Forrige, Næste →, Kapiteloversigt og Indholdsfortegnelse |
| Søgeresultater | Klikbar liste med sektionstitel og uddrag |

**Typografiske blokke i læseruden:** overskrifter og underoverskrifter, ombrudt brødtekst, punktlister, formelbokse i fast bredde, noter (blå baggrund), advarsler (orange baggrund) og tabeller med ombrudte celler.

**Links** er blå og understregede og viser en håndmarkør. Et klik navigerer til målet og gemmes i historikken.

> **BEMÆRK:** Hver sektion vises som sin egen side. GTK2/X11 tillader kun kontrolkoordinater op til 32767 px, og et helt kapitel som én side kunne overskride den grænse. Den højeste side er nu ca. 4900 px. Kapitelsiden giver stadig overblikket med links og uddrag.

#### Historik, søgning og tastatur

**Historik.** **← Tilbage** og **Frem →** (også `Alt+←` og `Alt+→`) går gennem de sider, du har besøgt, som i en browser. Knapperne er grå, når der ikke er mere historik i den retning. Navigerer du til en ny side efter at være gået tilbage, erstatter den ny side den gamle fremad-historik.

**Søgning.**

1. Tryk `Ctrl+F`, eller klik i søgefeltet.
2. Skriv et eller flere søgeord, fx `pull-up i2c`.
3. Tryk `Enter` eller **Søg**.
4. Klik på et resultat for at åbne sektionen.

Søgningen kræver, at alle søgeord findes (AND), og sorterer efter relevans (titel og nøgleord vægter mest). Store og små bogstaver er ligegyldige, og ², ³ og µ matcher 2, 3 og u, så "i2c" finder "I²C", og "uA" finder "µA". Hvert resultat viser et uddrag omkring det første fund.

**Tastatur i manualvinduet**

| Tast | Funktion |
|---|---|
| `Alt+←` / `Alt+→` | Tilbage / frem |
| `Ctrl+F` | Gå til søgefeltet |
| `Enter` i søgefeltet | Søg |
| `Esc` | Luk manualvinduet |
| Musehjul / rullepanel | Rul i læseruden |

#### Offline HTML-manual

| Knap | Funktion |
|---|---|
| **Åbn som HTML i browser** | Skriver `EESuitePro_Brugermanual.html` i systemets midlertidige mappe og åbner den i standardbrowseren. Statuslinjen viser filens sti |
| **Gem HTML-manual...** | Gemmer samme fil et sted, du vælger, fx på et netdrev eller sammen med projektdokumentationen |

HTML-filen er én selvstændig fil uden eksterne afhængigheder (ingen scripts, skrifttyper eller billeder udefra). Den har en fast venstremenu med alle kapitler og sektioner, en indholdsfortegnelse, en mini-indholdsfortegnelse i hvert kapitel og "Til toppen"-links. Hver sektion har et anker, så den kan linkes direkte:

```text
EESuitePro_Brugermanual.html#sec-3-2      → 3.2 Topologier
EESuitePro_Brugermanual.html#sec-14-1     → 14.1 Analog og digital PID-regulator
```

Filen kan udskrives fra browseren eller gemmes som PDF med browserens udskriftsfunktion.

> **TIP:** Kan browseren ikke startes (fx på et Linux-system uden `xdg-open`), er filen stadig skrevet, og statuslinjen viser stien, så du kan åbne den manuelt.

#### Kontrol af den indbyggede manual

- Alle 72 sider (forside, 15 kapitler, 56 sektioner) er vist én for én uden undtagelser. Etape 11 tilføjer afsnit 3.6 *Ordensberegning ud fra tolerance-skema*, og Etape 12 tilføjer afsnit 2.10 *Feedback-deler* og udvider 3.6, 9.2, 10.2, 14.1, 15.2 og 15.3 (nu 58 sektioner).
- HTML-eksporten har 285 interne links og 0 brudte ankre.
- Søgetest: "i2c" og "I²C" finder 12.1, "anti-windup" finder 14.1.
- F1 er testet fra Modul 1 og fra PID-fanen.
- Links, Tilbage/Frem, indholdstræet og "Åbn som HTML i browser" er testet i GUI'en.

---

<a id="kap3"></a>
## 3. Værktøjer-fanen: tolv hurtigberegnere

Fanen **Værktøjer** (genvej `F2`) samler de små beregninger, man laver mange gange om dagen. Den har tolv under-faner. Alle felter forstår ingeniørnotation (`4k7`, `100n`, `2u2`, `1Meg`).

- Den globale E-serie i værktøjslinjen styrer modstandsserien i spændingsdeleren, dæmpningsleddene, NE555, de passive filtre og feedback-deleren. Kondensator- og spoleserier vælges i hver under-fane.
- Alle indstillinger gemmes i projektfilen under nøglen `tools_eseries`. De gamle nøgler (`value`, `kind`, `series`, `mode`, `locked`) er bevaret, så projektfiler fra Etape 5–8 kan indlæses; nye felter starter med standardværdier.
- Fanen har ingen SPICE-, BOM- eller header-eksport. Brug de store moduler til det; trykker du `Ctrl+E` på Værktøjer-fanen, eksporteres Modul 1 i stedet, og statuslinjen siger det.
- Den indbyggede manuals kapitel 2 dækker de samme beregninger (`F1` på Værktøjer-fanen).

<a id="s3-1"></a>
### 3.1 Enheder & E-serie

**Formål.** Fortolke og omregne værdier, finde E-serie-værdier og kombinationer, slå trådtykkelser op og omregne effekt- og spændingsniveauer.

**Grupper og felter**

| Gruppe | Felter |
|---|---|
| Enhedsparser & E-serie-syntese | Målværdi, Komponenttype (modstand, kondensator, spole), E-serie, Kombination (enkelt, serie, parallel, begge), Låst komponent (0 = fri) |
| AWG ↔ tværsnit og diameter | Angiv som (AWG-nummer, tværsnit eller diameter), Værdi |
| Effekt og spænding (sinus) | Værdi, Enhed, Referenceimpedans (50, 75, 600 Ω eller brugerdefineret), Z0 (brugerdef.) |

**Trin 1 – Fortolk en værdi.** Skriv værdien i **Målværdi**, fx `4k7`. Præfikstabellen viser værdien med alle SI-præfikser.

**Trin 2 – Find nærmeste E-serie-værdi.** Vælg **Komponenttype** og **E-serie**. Tabellen viser nærmeste værdi i alle serier fra E6 til E192 med afvigelse og tolerance.

**Trin 3 – Lav en præcisionsværdi af to komponenter.** Sæt **Kombination** til serie, parallel eller begge. Programmet finder det bedste par. Med E24-dele giver det ofte en fejl på under 0,1 %.

$$R_{serie} = R_1 + R_2 \qquad R_{parallel} = \frac{R_1 R_2}{R_1 + R_2}$$

For kondensatorer bytter formlerne plads.

**Trin 4 – Brug en komponent, du har på lager.** Skriv værdien i **Låst komponent**, fx `10k`. Programmet finder den bedste partner til netop den værdi. Skriv `0` for at lade begge være frie.

**Trin 5 – AWG.** Vælg i **Angiv som**, om du skriver et AWG-nummer, et tværsnit i mm² eller en diameter. Tabellen går fra 0000 (4/0) til AWG 40 og viser diameter i mm og mil, tværsnit i mm² og cmil samt modstand i mΩ/m for kobber ved 20 °C.

$$d(n) = 0{,}127\ \text{mm}\cdot 92^{(36-n)/39} \qquad A = \frac{\pi d^2}{4} \qquad R' = \frac{\rho_{Cu}}{A},\ \rho_{Cu} = 17{,}241\ \text{n}\Omega\cdot\text{m}$$

For 0000, 000 og 00 bruges $n = -3, -2$ og $-1$. Eksempel: AWG 10 giver 2,588 mm, 5,261 mm² og 3,277 mΩ/m.

**Trin 6 – Effekt- og spændingsniveauer.** Skriv en **Værdi**, vælg **Enhed** (dBm, dBW, W, mW, Vrms, Vpk, Vpp, dBV, dBu eller dBµV) og **Referenceimpedans**. Omregningen forudsætter et sinussignal.

$$P = 1\ \text{mW}\cdot 10^{\,\text{dBm}/10} \qquad V_{rms} = \sqrt{P\cdot Z_0} \qquad V_{pk} = \sqrt2\,V_{rms} \qquad V_{pp} = 2\sqrt2\,V_{rms}$$

Eksempel: 0 dBm i 50 Ω er 223,6 mV rms, 316,2 mV top og 632,5 mV top-top. I 600 Ω er 0 dBm præcis 0 dBu.

> **TIP:** E-serierne er defineret i IEC 60063. E6 hører til ±20 %, E12 til ±10 %, E24 til ±5 %, E48 til ±2 %, E96 til ±1 % og E192 til ±0,5 % og bedre. E6–E24 har to betydende cifre og historisk afrundede værdier (fx 2,7 og 4,7); E48–E192 har tre.

#### Eksempel på brug: præcisionsmodstand af to E24-dele

**Opgave.** Et målekredsløb kræver 12,34 kΩ, men lageret har kun E24-modstande.

| Felt | Indtastning |
|---|---|
| Målværdi | `12.34k` |
| Komponenttype | Modstand |
| E-serie | E24 |
| Kombination | Begge (serie og parallel) |
| Låst komponent | `0` |

**Resultat (håndregning).** Nærmeste enkeltværdi i E96 er 12,4 kΩ (+0,49 %). Med to E24-dele findes langt bedre par, fx 13 kΩ ∥ 240 kΩ = 12,332 kΩ (−0,065 %) og 12 kΩ + 330 Ω = 12,33 kΩ (−0,081 %). Programmet viser de bedste par sorteret efter fejl.

**Variation.** Har du en rulle 12 kΩ liggende, så skriv `12k` i **Låst komponent**. Programmet finder den bedste partner til netop den værdi (her 330 Ω i serie).

**AWG og niveauer.** Et amerikansk datablad angiver AWG 10: vælg **Angiv som** = AWG-nummer og skriv `10`, og læs 2,588 mm, 5,261 mm² og 3,277 mΩ/m. Skal du omregne en signalgenerators 0 dBm i 50 Ω, giver gruppen *Effekt og spænding* 223,6 mV rms, 316,2 mV top og 632,5 mV top-top.

<a id="s3-2"></a>
### 3.2 dB

**Formål.** Regne forhold om til dB og tilbage, summere niveauer og omregne mellem dB-enheder.

| Gruppe | Felter |
|---|---|
| Forhold og dB ↔ lineær | P1 (reference), P2, V1 (reference), V2, dB → lineær |
| Summering af niveauer | Niveauerne adskilt af semikolon |
| Niveauomregning | Niveau, Enhed, Z0, Fuldskala V_FS (top) |
| dBc | Bærebølge, Spur/harmonisk |

**Trin 1 – Forhold.** Skriv P1 og P2 (eller V1 og V2). Effektforhold bruger $10\log_{10}$, spændingsforhold $20\log_{10}$. De to giver kun samme tal, når spændingerne måles over samme impedans.

$$G_P = 10\log_{10}\frac{P_2}{P_1} \qquad G_V = 20\log_{10}\frac{V_2}{V_1}$$

**Trin 2 – Summér niveauer.** Skriv niveauerne adskilt af semikolon, fx `-10; -10; -13`. Uafhængige støjkilder eller signaler med forskellig frekvens adderes inkohærent (effekterne lægges sammen); signaler med samme frekvens og fase adderes kohærent (spændingerne lægges sammen). Det kohærente resultat er værste tilfælde.

$$L_{inkoh} = 10\log_{10}\sum 10^{L_i/10} \qquad L_{koh} = 20\log_{10}\sum 10^{L_i/20}$$

Eksempel: −10, −10 og −13 dB giver inkohærent −6,02 dB (programmet: −6,019 dB). To ens niveauer giver +3,01 dB inkohærent og +6,02 dB kohærent.

**Trin 3 – Omregn mellem dB-enheder.**

| Enhed | Reference | Bemærkning |
|---|---|---|
| dBm | 1 mW | RF- og telekomniveau |
| dBW | 1 W | dBW = dBm − 30 |
| dBV | 1 Vrms | Uafhængig af impedans |
| dBu | 0,7746 Vrms | 1 mW i 600 Ω; dBu = dBV + 2,218 |
| dBµV | 1 µVrms | EMC-målinger; i 50 Ω er dBµV = dBm + 106,99 |
| dBFS | ADC/DAC-fuldskala | 0 dBFS er en sinus med topværdi lig fuldskala, altså $V_{FS}/\sqrt2$ rms |
| dBc | Bærebølgen | Spurs og harmoniske relativt til bærebølgen |

#### Eksempel på brug: linjeniveau og samlet støj

**Opgave 1.** En lydudgang leverer 2 Vrms. Hvad er det i dBu og dBV?

Skriv `2` i **Niveau**, vælg enheden Vrms, og læs: +8,24 dBu og +6,02 dBV (*håndregning*: $20\log_{10}(2/0{,}7746)$ og $20\log_{10}2$).

**Opgave 2.** En ADC-kæde har to uafhængige støjbidrag på −90 dBFS og −93 dBFS. Hvad er den samlede støj?

Skriv `-90; -93` i **Summering af niveauer**. Den inkohærente sum er −88,24 dBFS (*håndregning*). Den kohærente sum (−85,35 dBFS) gælder kun, hvis de to signaler har samme frekvens og fase, så her er det inkohærente tal det rigtige. Bemærk, at det største bidrag dominerer: Det mindste bidrag løfter kun summen med 1,76 dB.

<a id="s3-3"></a>
### 3.3 Y-Δ & dæmpningsled

**Formål.** Omregne mellem stjerne og trekant (også komplekst) og designe resistive dæmpningsled med indkøbbare modstande.

| Gruppe | Felter |
|---|---|
| Stjerne ↔ trekant (Y ↔ Δ, T ↔ Pi) | Retning; real- og imaginærdel for hver gren |
| Dæmpningsled | Type (Pi, T, Bridged-T, L-pad), Dæmpning, Z_in, Z_out, Indgangseffekt, E-serie |

**Trin 1 – Y ↔ Δ.** Vælg **Retning** og skriv de tre impedanser. Omregningen virker med komplekse impedanser, så den kan bruges til reaktanser ved en bestemt frekvens.

$$Z_{ab} = \frac{Z_aZ_b + Z_bZ_c + Z_cZ_a}{Z_c} \qquad Z_a = \frac{Z_{ab}Z_{ca}}{Z_{ab} + Z_{bc} + Z_{ca}} \quad\text{(og cyklisk)}$$

Eksempel: en stjerne med 10, 20 og 30 Ω giver en trekant med 110, 55 og 36,67 Ω (programmet: 110 / 55 / 36,667 Ω).

**Trin 2 – Dæmpningsled.** Vælg **Type**, skriv **Dæmpning** $A$ i dB og **Z_in**/**Z_out**. Med $K = 10^{A/10}$:

$$K_{min} = \left(\sqrt r + \sqrt{r-1}\right)^2,\quad r = \frac{Z_{max}}{Z_{min}}$$

$$\text{T-led: } R_3 = \frac{2\sqrt{K Z_1 Z_2}}{K-1},\quad R_1 = Z_1\frac{K+1}{K-1} - R_3,\quad R_2 = Z_2\frac{K+1}{K-1} - R_3$$

$$\text{Pi-led: } R_3 = \frac{K-1}{2}\sqrt{\frac{Z_1Z_2}{K}},\quad \frac{1}{R_1} = \frac{K+1}{Z_1(K-1)} - \frac{1}{R_3}$$

$$\text{Bridged-T } (Z_1 = Z_2 = Z_0):\quad R_{bro} = Z_0(\sqrt K - 1),\quad R_{shunt} = \frac{Z_0}{\sqrt K - 1}$$

**Trin 3 – Læs resultatet med E-serie-værdier.** Efter afrunding løser programmet leddet med en nodeanalyse og viser faktisk dæmpning, $Z_{in}$, $Z_{out}$, return loss på begge sider og effekten i hver modstand ved den angivne **Indgangseffekt**. Brug effekttallet til at vælge modstandenes effektklasse.

| Led (10 dB, 50 Ω) | Lærebog | Programmet |
|---|---|---|
| Pi | 96,25 Ω / 71,15 Ω | 96,248 Ω / 71,151 Ω; med E96: 10,067 dB, RL 53,8 dB |
| T | 25,97 Ω / 35,14 Ω | 25,975 Ω / 35,136 Ω |
| Bridged-T | 108,1 Ω / 23,12 Ω | 108,11 Ω / 23,12 Ω |

> **BEMÆRK:** L-leddet er tilpasset på indgangssiden (kilden ser $Z_{in}$) med lasten $Z_{out}$. Udgangssiden er kun tilpasset i minimum-tab-tilfældet; return loss på udgangen vises, så du kan se, hvor god den er. Bridged-T kræver ens $Z_{in}$ og $Z_{out}$. Til tabsfri tilpasning bruges de reaktive netværk i Modul 6 ([kapitel 9](#kap9)).

#### Eksempel på brug: 6 dB dæmpningsled i 50 Ω

**Opgave.** En RF-indgang skal have et 6 dB Pi-led i 50 Ω for at forbedre tilpasningen og beskytte mod overstyring.

| Felt | Indtastning |
|---|---|
| Type | Pi |
| Dæmpning | `6` |
| Z_in / Z_out | `50` / `50` |
| Indgangseffekt | `100m` (+20 dBm) |
| E-serie | E96 |

**Resultat (håndregning).** Ideelt er seriemodstanden 37,35 Ω og de to shuntmodstande 150,48 Ω, hvilket i E96 bliver 37,4 Ω og 150 Ω. Programmet regner leddet igen med de afrundede værdier og viser den faktiske dæmpning, $Z_{in}$, $Z_{out}$ og return loss. Kig på effekten i hver modstand ved 100 mW indgangseffekt: Den forreste shunt- og seriemodstand tager størstedelen og bestemmer modstandenes effektklasse.

**Y-Δ.** Har du en stjerne med 10, 20 og 30 Ω, giver omregningen trekanten 110, 55 og 36,667 Ω. Med komplekse værdier kan samme funktion bruges på reaktanser ved én frekvens.

<a id="s3-4"></a>
### 3.4 Spændingsdeler

**Formål.** Løse en kæde af modstande med last på hver knude og finde det bedste E-serie-par til en 2-R-deler.

| Gruppe | Felter |
|---|---|
| Kæde af n modstande | V_in; tabel med op til 12 modstande (R_k og last på knude k) |
| E-serie-optimering af 2-R-deler | V_in, Ønsket V_out, R1 + R2 cirka, E-serie |

**Trin 1 – Kæden.** Skriv $V_{in}$ og antallet af modstande, og udfyld tabellen. Modstandene er nummereret oppefra fra $V_{in}$ til jord; knude $k$ ligger under $R_k$, og på hver knude kan der hænge en last til jord.

**Trin 2 – Resultater.** Programmet løser kæden eksakt (tridiagonal ligning løst med Thomas-algoritmen) og viser for hver knude spændingen med og uden last, og for hver modstand spænding, strøm og effekt.

$$V_k^{\,ubelastet} = V_{in}\frac{\sum_{i>k}R_i}{\sum R_i} \qquad \text{belastet: } \mathbf{G}\,\mathbf{V} = \mathbf{I}$$

Eksempel: 12 V over tre 10 kΩ giver 8 V og 4 V, 400 µA og 1,6 mW pr. modstand.

**Trin 3 – 2-R-optimering.** Skriv **Ønsket V_out** og **R1 + R2 cirka**. Søgningen tillader en samlet modstand mellem 1/3 og 3 gange den angivne sum, fordi summen sjældent er kritisk, mens forholdet er. De otte bedste par vises med udgangsspænding, fejl og sum.

$$V_{out} = V_{in}\frac{R_2}{R_1 + R_2}$$

> **TIP:** Hold lasten mindst 10 gange større end den nederste modstand, hvis delerforholdet skal holde inden for 1 %. Brug den belastede kolonne til at se den faktiske fejl.

**Trin 4 – Worst-case (Etape 14).** Under knuderne står for hver knude $V_k$ min … max med forsyningstolerancen og alle modstande (tolerance + TK over temperaturområdet), og derunder forholdet $V_k/V_{in}$ med kun modstandene. Eksempel: 12 V over 3 × 10 kΩ giver med standardindstillingerne $V_1$ = 7,516 … 8,492 V (V_in står for 98 %) og forholdet 0,65929 … 0,67396 (R1 står for 67 %). Se [2.4](#s2-4).

#### Eksempel på brug: skalering af 24 V til en 3,0 V ADC-indgang

**Opgave.** En 24 V-forsyning skal måles med en ADC, hvis fuldskala er 3,3 V. Ved 24 V skal ADC'en se 3,0 V, og deleren må gerne trække ca. 0,25 mA (R1 + R2 ≈ 100 kΩ).

| Felt (2-R-optimering) | Indtastning |
|---|---|
| V_in | `24` |
| Ønsket V_out | `3` |
| R1 + R2 cirka | `100k` |
| E-serie | E96 (fra værktøjslinjen) |

**Resultat (håndregning).** Forholdet er 7:1, og E96 indeholder flere eksakte par, fx 93,1 kΩ / 13,3 kΩ (sum 106,4 kΩ) og 105 kΩ / 15,0 kΩ. Programmet viser de otte bedste par med fejl og sum.

**Kontrol med last.** Læg derefter parret ind i kædetabellen og skriv ADC'ens indgangsmodstand (eller en ækvivalent modstand for dens samplestrøm) som last på knude 1. Den belastede kolonne viser den faktiske spænding.

**Worst-case.** Rækkerne under knuderne viser $V_1$ min … max med forsyningens tolerance og modstandenes tolerance og TK over temperaturområdet fra **Worst-case...** (`Ctrl+W`). Er forholdet $V_1/V_{in}$ for upræcist, så stram modstandenes tolerance og TK i dialogen og se effekten straks. Standardeksemplet (12 V over 3 × 10 kΩ) giver $V_1$ = 7,516 … 8,492 V, hvoraf forsyningen står for 98 %.

<a id="s3-5"></a>
### 3.5 Strømdeler

**Formål.** Fordele en strøm over op til 12 parallelle grene.

**Trin 1.** Vælg **Kilde**: strømkilde ($I_{in}$) eller spændingskilde ($V_{in}$), og skriv værdien i **I_in / V_in**.

**Trin 2.** Udfyld tabellen **Parallelle grene** med en modstand pr. gren.

**Trin 3.** Læs strøm, andel og effekt i hver gren:

$$I_k = I_{in}\frac{G_k}{\sum G_i},\qquad G = \frac1R$$

**Praktisk brug:** strømdeling i parallelle shunts, fordeling i LED-strenge med ballastmodstande og kontrol af effekt i parallelforbundne modstande.

#### Eksempel på brug: tre parallelle shuntmodstande

**Opgave.** En strømmåling på 30 A bruger tre shunts i parallel, men den ene er 12 mΩ i stedet for 10 mΩ. Hvor ujævnt fordeles strøm og effekt?

Vælg **Kilde** = strømkilde, skriv `30` og grenene `10m`, `10m` og `12m`.

**Resultat (håndregning).** De to 10 mΩ-grene får hver 10,59 A og 1,12 W, mens 12 mΩ-grenen får 8,82 A og 0,93 W. De to "gode" shunts bærer altså 6 % mere end en ligelig fordeling, og effektklassen skal vælges efter dem.

<a id="s3-6"></a>
### 3.6 RC-attenuator

**Formål.** Designe en $n$-sektions frekvenskompenseret deler, fx en 10:1-oscilloskopprobe (9 MΩ i proben over 1 MΩ i scope-indgangen).

| Gruppe | Felter |
|---|---|
| Sektioner (R_k ‖ C_k i serie) | Tabel med R og strøkapacitet for op til 12 sektioner |
| — | C_in over nederste, τ (0 = mindst mulig), Fejl på C1 i plot, E-serie for C |

**Trin 1.** Skriv $R$ og strøkapacitet for hver sektion og kapaciteten **C_in over nederste** sektion (fx scope-indgangens 20 pF).

**Trin 2.** Lad **τ** være 0, så vælger programmet den mindst mulige $\tau$, hvor ingen sektion får negativ tilføjet kapacitet. Eller skriv en ønsket $\tau$.

$$R_kC_k = \tau\ \text{for alle sektioner}\qquad \text{DC-forhold} = \frac{R_n}{\sum R_i}\qquad \text{HF-forhold} = \frac{1/C_n}{\sum 1/C_i}$$

**Trin 3.** Læs den ideelle tilføjede kapacitet, E-serie-værdien og den resulterende HF/DC-afvigelse.

Eksempel: 9 MΩ med 1 pF over 1 MΩ med 20 pF giver $\tau$ = 20 µs. Den øverste sektion skal have 2,222 pF i alt, altså 1,222 pF ekstra. Med 1,2 pF fra E12 er afvigelsen −0,079 dB.

**Trin 4 – Graf.** Grafen viser overføringen med E-serie-værdierne og med C1 for lille (underkompenseret: HF dæmpes mere, firkanter får afrundede forkanter) og for stor (overkompenseret: oversving) med procentfejlen fra **Fejl på C1 i plot**.

> **TIP:** I praksis er den øverste kondensator en trimmer, som justeres med en firkantkalibrator.

#### Eksempel på brug: kalibrering af en 10:1-probe

**Opgave.** Byg en 10:1-probe til et oscilloskop med 1 MΩ og 20 pF indgang.

Skriv to sektioner: 9 MΩ med 1 pF strøkapacitet (proben) og 1 MΩ med 20 pF (scopet), lad **τ** stå på 0 og vælg E12 for C.

**Resultat (programmet).** $\tau$ = 20 µs. Den øverste sektion skal have 2,222 pF i alt, altså 1,222 pF ekstra. Med 1,2 pF fra E12 er HF-afvigelsen −0,079 dB.

**Brug grafen.** Sæt **Fejl på C1 i plot** til 10 % og se forskellen på under- og overkompensering. Det er præcis de kurveformer, du ser på skærmen, når du justerer probens trimmer med firkantkalibratoren.

<a id="s3-7"></a>
### 3.7 Effekttab & køling

**Formål.** Finde effekten i en komponent og den resulterende junction-temperatur, og dimensionere kølepladen.

| Gruppe | Felter |
|---|---|
| Effekttab | Kilde (lineær regulator, MOSFET eller fast effekt), V_in, V_out, I_last, I_Q (hvilestrøm), I_rms, R_DS(on) ved 25 °C, R_DS(on)-tempko., Effekt |
| Termisk kæde | T_A, R_θJC, R_θCS (pasta/pad), R_θSA (køleplade), R_θJA (uden køleplade), T_J,max |

**Trin 1.** Vælg **Kilde** og udfyld de tilhørende felter.

$$\text{Lineær regulator: } P = (V_{in} - V_{out})I_{last} + V_{in}I_Q$$
$$\text{MOSFET: } P = I_{rms}^2R_{DS(on)}(T_J),\quad R_{DS(on)}(T_J) = R_{DS(on),25}\bigl(1 + \alpha(T_J - 25\,^\circ\text{C})\bigr)$$

**Trin 2.** Udfyld den termiske kæde fra databladet og kølepladens datablad.

$$T_J = T_A + P(R_{\theta JC} + R_{\theta CS} + R_{\theta SA}) \qquad P_{max} = \frac{T_{J,max} - T_A}{R_{\theta JA}}$$
$$R_{\theta SA,max} = \frac{T_{J,max} - T_A}{P} - R_{\theta JC} - R_{\theta CS}$$

**Trin 3.** Læs $T_J$ med og uden køleplade, $P_{max}$ uden køleplade og største $R_{\theta SA}$. For MOSFET'en løses ligningen eksakt, fordi tabet stiger med temperaturen. Hvis $\alpha I^2 R\,R_\theta \ge 1$, findes ingen ligevægt, og programmet melder **termisk løbskhed**.

Eksempel: 12 V til 5 V ved 0,5 A og 5 mA hvilestrøm giver 3,56 W. Med 3 + 0,5 + 10 K/W (i alt 13,5 K/W) og $T_A$ = 50 °C bliver $T_J$ = 98,1 °C (programmet: 98,06 °C). Uden køleplade (50 K/W) ville $T_J$ være 228 °C, så kølepladen er nødvendig; den må højst være 17,57 K/W (programmet: 17,567 K/W).

**Graf:** $T_J$ over effekt med og uden køleplade sammen med $T_{J,max}$ og arbejdspunktet. Til pulserende last med termisk tidskonstant bruges termikken i Modul 3 ([kapitel 6](#kap6)).

#### Eksempel på brug: lineær regulator og MOSFET uden køleplade

**Opgave 1 – lineær regulator.** 12 V til 5 V ved 0,5 A og 5 mA hvilestrøm, $T_A$ = 50 °C, $R_{\theta JC}$ = 3 K/W, pasta 0,5 K/W og en køleplade på 10 K/W.

**Resultat (programmet).** Tabet er 3,56 W, og $T_J$ bliver 98,06 °C. Uden køleplade (50 K/W) ville $T_J$ være 228 °C, så kølepladen er nødvendig; den må højst være 17,567 K/W.

**Opgave 2 – MOSFET med temperaturafhængig R_DS(on).** 10 A rms, $R_{DS(on)}$ = 5 mΩ ved 25 °C, temperaturkoefficient 0,5 %/°C, samlet termisk modstand 40 K/W og $T_A$ = 40 °C.

**Resultat (håndregning med programmets ligning).** Ved 25 °C er tabet 0,50 W, men ligevægten ligger ved $T_J$ = 63,9 °C, hvor tabet er 0,597 W. Programmet løser samme ligning eksakt. Stiger strømmen, så produktet $\alpha I^2R\,R_\theta$ nærmer sig 1, melder programmet **termisk løbskhed**.

<a id="s3-8"></a>
### 3.8 Batterilevetid

**Formål.** Hurtigt overslag over levetiden for en enhed med én aktiv tilstand og én sleep-tilstand.

| Gruppe | Felter |
|---|---|
| Batteri | Kemi, Kapacitet, Udnyttelse (derating) |
| Last | I_aktiv, t_aktiv, I_sleep, t_sleep |

**Trin 1.** Vælg kemi og skriv kapacitet og udnyttelse (fx 85 %).
**Trin 2.** Skriv strøm og varighed for aktiv og sleep.
**Trin 3.** Læs gennemsnitsstrøm og levetid:

$$I_{avg} = \frac{I_a t_a + I_s t_s}{t_a + t_s} \qquad \text{Levetid} = \frac{C\cdot\text{udnyttelse}}{I_{avg}}$$

Eksempel: 1000 mAh med 85 % udnyttelse, 20 mA i 1 s og 10 µA i 59 s giver $I_{avg}$ = 343,2 µA og 2477 timer (103 dage). Programmet: 343,17 µA og 2476,9 h.

> **BEMÆRK:** Batteriværktøjet er et hurtigestimat uden temperatur og selvafladning. Til flere tilstande, regulator, temperatur og selvafladning bruges Modul 11 ([kapitel 14](#kap14)).

#### Eksempel på brug: knapcelle i en trådløs sensor

**Opgave.** En sensor på et CR2032-batteri (220 mAh, 80 % udnyttelse) vågner hvert 10. sekund, sender i 50 ms ved 8 mA og sover ellers ved 2 µA.

| Felt | Indtastning |
|---|---|
| Kapacitet / Udnyttelse | `220m` Ah / `80` % |
| I_aktiv / t_aktiv | `8m` / `50m` |
| I_sleep / t_sleep | `2u` / `9.95` |

**Resultat (håndregning).** $I_{avg}$ = 41,99 µA og levetiden 4191 timer, altså ca. 175 dage. Sleep-strømmen står kun for 4,7 % af ladningen, så den aktive tid er stedet at optimere: Halveres sendetiden, næsten fordobles levetiden.

> **TIP:** Til flere tilstande, regulator, temperatur og selvafladning bruges Modul 11 (se [14](#kap14)).

<a id="s3-9"></a>
### 3.9 RC-tid & NE555

**Formål.** RC-opladning til en tærskel, Schmitt-trigger-oscillator og NE555 i astabil og monostabil drift.

| Gruppe | Felter |
|---|---|
| RC-led | R, C, V_CC, Startspænding V_0, Tærskel V_th, Schmitt V_T+, Schmitt V_T− |
| NE555 | Funktion (astabil/monostabil), Frekvens, Duty cycle (> 50 %), Pulsvarighed, C, V_CC, E-serie for R |

**Trin 1 – RC-tid.**

$$V_C(t) = V_{CC} + (V_0 - V_{CC})e^{-t/\tau},\quad \tau = RC$$
$$t_{op} = \tau\ln\frac{V_{CC} - V_0}{V_{CC} - V_{th}} \qquad t_{af} = \tau\ln\frac{V_{CC}}{V_{th}}$$

Tabellen viser desuden $1\tau$–$5\tau$ (63,2 % til 99,3 % af springet).

**Trin 2 – Schmitt-oscillator.**

$$t_H = \tau\ln\frac{V_{CC} - V_{T-}}{V_{CC} - V_{T+}} \qquad t_L = \tau\ln\frac{V_{T+}}{V_{T-}}$$

**Trin 3 – NE555.** Vælg **Funktion**. Det ideelle 555 skifter ved 1/3 og 2/3 af $V_{CC}$.

$$\text{Astabil: } t_H = \ln2\,(R_A + R_B)C,\quad t_L = \ln2\,R_BC,\quad f = \frac{1}{t_H + t_L} \qquad \text{Monostabil: } t = \ln3\,RC \approx 1{,}1\,RC$$

Programmet beregner $R_A$ og $R_B$ for den ønskede frekvens og duty cycle (over 50 %, fordi kondensatoren lader gennem $R_A + R_B$), afrunder til E-serie og viser den faktiske frekvens og duty cycle. Grafen viser $V_C(t)$ og udgangen. Den første periode efter tænd er længere, fordi kondensatoren starter fra 0 V.

Eksempel: astabil 1 kHz, 60 %, 10 nF, E96 giver ideelt $R_A$ = 28,85 kΩ og $R_B$ = 57,71 kΩ. Programmet vælger 28,7 kΩ / 57,6 kΩ, hvilket giver 1,0026 kHz og 59,97 %.

> **TIP:** CMOS-555, diode over $R_B$ (duty under 50 %) og SPICE-eksport findes i Modul 9 ([kapitel 12](#kap12)).

#### Eksempel på brug: power-on-forsinkelse og 1 s-timer

**Opgave 1.** Et enable-signal skal forsinkes med en RC: R = 100 kΩ, C = 1 µF, $V_{CC}$ = 3,3 V, start 0 V og tærskel 2,0 V.

**Resultat (håndregning).** $t_{op} = 0{,}1\ \text{s}\cdot\ln(3{,}3/1{,}3)$ = 93,2 ms.

**Opgave 2.** En NE555 skal give en puls på 1 s med C = 10 µF.

Vælg **Funktion** = monostabil, skriv `1` i **Pulsvarighed** og `10u` i **C**. Den ideelle modstand er 91,02 kΩ; i E96 bliver det 90,9 kΩ og pulsen 0,9986 s (*håndregning*).

**Opgave 3.** Astabil 1 kHz, 60 % duty, 10 nF og E96 giver ideelt $R_A$ = 28,85 kΩ og $R_B$ = 57,71 kΩ; programmet vælger 28,7 kΩ / 57,6 kΩ, hvilket giver 1,0026 kHz og 59,97 %.

<a id="s3-10"></a>
### 3.10 Kabelfald

**Formål.** Beregne spændingsfaldet i et kabel og finde det mindste tværsnit for et tilladt fald.

| Gruppe | Felter |
|---|---|
| Kabel | Leder (Cu/Al), System (DC, 1-faset, 3-faset), Ledertemperatur, Længde (én vej), Strøm, Tværsnit angives (mm² eller AWG), Tværsnit, AWG, Kildespænding |
| Syntese | Største fald angives (V eller %), Største ΔV |

**Trin 1.** Vælg leder og system, og skriv temperatur, længde én vej og strøm.

$$\rho(T) = \rho_{20}\bigl(1 + \alpha(T - 20\,^\circ\text{C})\bigr)$$

| Leder | $\rho_{20}$ | $\alpha$ |
|---|---|---|
| Cu | 17,241 nΩ·m | 0,00393 /K |
| Al | 28,264 nΩ·m | 0,00403 /K |

$$\text{DC og 1-faset: } \Delta V = \frac{2LI\rho}{A} \qquad \text{3-faset (linje-linje): } \Delta V = \frac{\sqrt3\,LI\rho}{A}$$

**Trin 2.** Angiv tværsnittet og læs faldet.

**Trin 3 – Syntese.** Angiv det største fald i volt eller procent af kildespændingen. Programmet finder det mindste tværsnit og runder op til næste standardtværsnit efter IEC 60228 (0,5–630 mm²) og til nærmeste AWG.

Eksempel: kobber ved 20 °C, 10 m, 5 A og 1,5 mm² giver 1,149 V fald (programmet: 1,1494 V). For højst 3 % af 24 V kræves 2,395 mm² (programmet: 2,3946 mm²), altså 2,5 mm² eller AWG 13.

> **BEMÆRK:** Beregningen er rent resistiv. For lange AC-kabler med stor strøm skal reaktansen også med.

#### Eksempel på brug: 12 V-forsyning til en maskine 25 m væk

**Opgave.** En 12 V DC-last trækker 10 A gennem et kobberkabel på 25 m (én vej). Faldet må højst være 3 % (0,36 V).

Vælg Cu og DC, skriv længde `25`, strøm `10`, sæt syntesen til 3 % af 12 V.

**Resultat (håndregning).** Ved 20 °C kræves 23,95 mm², altså 25 mm². Ligger kablet varmt, så lederen er 70 °C, stiger resistiviteten med 20 %, og kravet bliver 28,65 mm², altså 35 mm². Skriv derfor altid den forventede ledertemperatur.

**Kontrol.** Programmets eget eksempel: kobber ved 20 °C, 10 m, 5 A og 1,5 mm² giver 1,1494 V fald, og højst 3 % af 24 V kræver 2,3946 mm², altså 2,5 mm² eller AWG 13.

<a id="s3-11"></a>
### 3.11 Passive filtre

**Formål.** Designe 1. ordens RC- og RL-filtre og 2. ordens LC-filtre (lavpas og højpas) med indkøbbare værdier.

| Felt | Betydning |
|---|---|
| Type | RC, RL eller LC; lavpas eller højpas |
| f_c (RC/RL) / f0 (LC) | Knækfrekvens eller resonansfrekvens |
| Q (kun LC) | Kvalitetsfaktor for serie-R-L-C |
| Fast komponent | Den komponent, du vælger værdien af; de andre beregnes |
| E-serie R / C / L | Serie for hver komponenttype |

**Trin 1.** Vælg type og skriv $f_c$ (eller $f_0$ og $Q$).
**Trin 2.** Vælg den faste komponent og skriv dens værdi. Teksten under feltet siger, hvilke komponenter der beregnes (fx "Fast komponent = C; R beregnes.").
**Trin 3.** Læs ideel og E-serie-værdi, den faktiske −3 dB-frekvens og fasen dér, og se Bode-plottet med amplitude og fase for begge.

$$\text{RC: } f_c = \frac{1}{2\pi RC} \qquad \text{RL: } f_c = \frac{R}{2\pi L} \qquad \text{LC: } f_0 = \frac{1}{2\pi\sqrt{LC}},\ Q = \frac{\sqrt{L/C}}{R},\ \zeta = \frac{1}{2Q}$$

| Eksempel | Forventet | Programmet |
|---|---|---|
| RC, 1 kHz, C = 10 nF | R = 15,915 kΩ | 15,915 kΩ → 15,8 kΩ (E96), $f_c$ 1,0073 kHz, −45,00° |
| LC, 1 kHz, Q = 0,7071, C = 10 nF | L = 2,533 H, R = 22,51 kΩ, $f_{-3dB} = f_0$ | 2,533 H, 22,508 kΩ, 999,99 Hz |

Med $Q$ = 0,7071 (Butterworth) ligger −3 dB-frekvensen præcis ved $f_0$.

> **BEMÆRK:** Filtrene regnes med ideel kilde og ubelastet udgang. Til aktive filtre af højere orden bruges Modul 1 ([kapitel 4](#kap4)).

#### Eksempel på brug: RC-filter foran en ADC

**Opgave.** Et simpelt 1. ordens anti-aliasing-filter med $f_c$ = 1,6 kHz og en C0G-kondensator på 10 nF.

Vælg RC lavpas, skriv $f_c$ og vælg C som fast komponent med værdien `10n`.

**Resultat (håndregning).** R = 9,947 kΩ, og nærmeste E96-værdi er 10,0 kΩ, hvilket giver $f_c$ = 1,5915 kHz. Bode-plottet viser kun 20 dB/dekade; har du brug for mere dæmpning, så brug Modul 1 med ordensberegning.

**Kontrol.** Programmets egne eksempler: RC 1 kHz med 10 nF giver 15,915 kΩ → 15,8 kΩ (E96), $f_c$ 1,0073 kHz og −45,00°. LC 1 kHz med Q = 0,7071 og 10 nF giver 2,533 H, 22,508 kΩ og 999,99 Hz.

<a id="s3-12"></a>
### 3.12 Feedback-deler

> **Etape 15:** *Brug fælles worst-case-indstillinger* er slået til som standard. Så kommer R-tolerance, TK og ΔT (største $|T-25\,°C|$, standard 65 K) fra de fælles indstillinger, og felterne er gråtonede. Fjern fluebenet for at bruge egne værdier som i eksemplet nedenfor (ΔT 60 K). V_ref-tolerancen er altid modulets egen. Se [2.4](#s2-4).

**Formål.** Vælge R1 og R2 til en justerbar regulator (LDO, buck, boost) i E-serie og vise, hvor meget V_out kan afvige i værste fald, når V_ref-tolerancen, modstandstolerancen, temperaturkoefficienten og bias-strømmen i FB-benet regnes med. R1 sidder mellem V_out og FB, R2 mellem FB og GND.

| Gruppe | Felter |
|---|---|
| Regulator (datablad) | Ønsket V_out, V_ref (V_FB) typisk, V_ref-tolerance ± (over temperatur), I_FB maks. (bias) |
| Modstande | Valg af R2 (ud fra deler-strøm eller låst R2), Deler-strøm, Låst R2, E-serie (følger værktøjslinjen), R-tolerance ±, Temperaturkoeff. ± (ppm/K), ΔT fra 25 °C |
| Krav og kontrol | Krav til V_out ± (0 = intet krav), Eget R1 og Eget R2 (0 = intet) |

**Trin 1.** Skriv V_out, V_ref og V_ref-tolerancen fra databladets min./maks.-kolonne samt den største I_FB.
**Trin 2.** Vælg, om R2 skal følge af deler-strømmen ($R_2 = V_{ref}/I_{deler}$) eller låses til databladets anbefaling, og angiv E-serie, tolerance, TK og den største temperaturafvigelse.
**Trin 3.** Skriv kravet til V_out. Tabellen viser de bedste E-serie-par sorteret efter worst-case afvigelse med nominel V_out, E-seriefejl, V_min…V_max, worst case og RSS i procent, strømmen i deleren og om kravet holder. Nøgletallene øverst viser forstærkning, følsomhed, effekt i R1/R2, I_FB-bidraget og den største R-tolerance, der kan klare kravet.
**Trin 4.** Skriv eventuelt et eget par i **Eget R1/R2** for at kontrollere en eksisterende deler; det vises nederst som "eget". Grafen viser worst-case-båndet for hver kandidat og kravgrænserne.

$$V_{out} = V_{ref}\left(1 + \frac{R_1}{R_2}\right) + I_{FB}R_1 \qquad e_R = tol_R + |TK|\,\Delta T \qquad k = \frac{R_1}{R_1 + R_2} = 1 - \frac{V_{ref}}{V_{out}}$$
$$\sigma_{RSS} = \sqrt{t_{ref}^2 + 2(k\,e_R)^2 + \left(\frac{I_{FB}R_1}{V_{out}}\right)^2} \qquad tol_{R,max} \approx \frac{krav - |E_{fejl}| - t_{ref} - I_{FB}\text{-bidrag}}{2k} - |TK|\,\Delta T$$

Worst case regnes eksakt i alle 16 hjørner af V_ref (±), R1 (±), R2 (±) og I_FB (±); R1 og R2 afviger hver sin vej.

| Eksempel | Forventet | Programmet |
|---|---|---|
| 3,3 V, V_ref 0,8 V ±1 %, I_FB 50 nA, 50 µA, E96 1 %, 100 ppm/K, ΔT 60 K | R1/R2 = 3,125 | 35,7 kΩ / 11,5 kΩ: 3,2835 V (−0,50 %), 3,1714–3,3997 V, worst case ±3,90 %, RSS ±1,98 %, krav ±5 % OK |
| Samme med krav ±2 % | Umuligt | "umuligt": V_ref-tolerance, E-fejl og TK·ΔT bruger hele budgettet |

> **TIP:** Følsomheden $k$ er tæt på 1, når $V_{out} \gg V_{ref}$, så deleren arver næsten hele modstandstolerancen. Brug 0,1 % og 25 ppm/K, hvis kravet er stramt. Deler-strømmen bør være mindst ca. 100 gange I_FB.

#### Eksempel på brug: 5 V fra en regulator med 1,25 V reference

**Opgave.** En justerbar regulator med $V_{ref}$ = 1,25 V ± 1,5 % og $I_{FB}$ op til 50 nA skal give 5,0 V ± 3 %. Deleren må trække ca. 100 µA.

**Resultat (håndregning).** $R_2 = 1{,}25\ \text{V}/100\ \mu\text{A}$ = 12,5 kΩ → 12,4 kΩ (E96). $R_1 = 3R_2$ = 37,2 kΩ, som ikke findes i E96. Nærmeste værdi er 37,4 kΩ, og det par giver 5,020 V (+0,40 %), og bias-strømmen lægger 1,87 mV til. Programmet gennemgår alle relevante E-serie-par, sorterer dem efter worst-case afvigelse og viser, om ± 3 % holder over hele temperaturområdet. Holder det ikke, viser nøgletallet *største tilladte R-tolerance*, hvor stramme modstandene skal være.

**Kontrol.** Programmets eget eksempel (3,3 V, $V_{ref}$ 0,8 V ± 1 %) giver 35,7 kΩ / 11,5 kΩ, 3,2835 V og 3,1714–3,3997 V, og et krav på ± 2 % er umuligt, fordi $V_{ref}$-tolerance, E-fejl og TK·ΔT bruger hele budgettet.

<a id="s3-13"></a>
### 3.13 Nøjagtighed og verifikation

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
| Feedback-deler (Etape 12) | 3,3 V, V_ref 0,8 V ±1 %, 50 nA, 50 µA, E96 1 %, 100 ppm/K, 60 K | Bedste E96-forhold (brute force): 35,7 k/11,5 k, −0,5007 % | 35,7 kΩ / 11,5 kΩ, −0,501 %, 3,1714–3,3997 V |
| Feedback-deler, worst case | 300 tilfældige regulatorer (1800 par) mod uafhængig 16-hjørners beregning i Python | Samme V_min/V_max | 0 afvigelser (< 10⁻¹⁰ relativt); sorteringen efter worst case er korrekt i alle tilfælde |
| Fuzz-test | 4 × 20 000 runder med tilfældige og ugyldige værdier i alle værktøjer | Ingen undtagelser | 0 fejl |
| Fælles worst-case (Etape 14) | Spændingsdeler (n = 3 og 7, med og uden last; 14 variable via fortegnsmetoden), I²C, 555 (4 varianter), zener, NTC (med/uden R_par) og UVLO (3 metoder) mod uafhængig Python-hjørneberegning | Samme min/max | 47 tilfælde, største afvigelse < 10⁻¹³ relativt |
| Fælles worst-case (Etape 15) | Værktøjer (strømdeler, dæmpningsled, RC, 555, køleplade, kabel, filtre), bro, RS-485, RC-tider, Pierce og PID mod uafhængig Python; alle nominelle værdier mod modulernes analyser; Modul 1 mod Monte Carlo | Samme min/max; samme nominelle | Største afvigelse 6,5·10⁻¹⁴; 26 kontroller, 0 afvigelser |
| Peak current mode (Etape 16) | Ridley-modellen (buck, boost, buck-boost, flyback) mod en cyklus-for-cyklus switch-simulering i Python (eksakt matrixeksponential, sweep af små signaler) | Samme $v_o/v_c$ | Under 0,1 dB og 0,3° op til $f_{sw}/10$; under 0,6 dB og 1° op til $f_{sw}/6$ |
| Ledningsbåren EMI (Etape 16) | Harmoniske, filtre og LISN mod uafhængig Python (numerisk Fourier-integration) og ngspice (filter + LISN, .ac pr. harmonisk); Erickson-dæmpning mod numerisk søgning af $|Z_o|_{max}$; fuzz med 3 000 tilfælde | Samme dBµV; samme optimum | Afvigelse < 10⁻⁴ dB; $|Z_o|_{max}$ 0,8660 Ω begge; 0 undtagelser |
| Komponentdatabase og rapport (Etape 17) | Alle 42 indbyggede komponenter sat ind i alle 9 bundne grupper og læst tilbage; import af 10 defekte/blandede JSON-filer; designrapport for alle 13 faner (GUI med FPU-undtagelser slået til); Send Modul 2 → 4 og 9 → 3 | Samme værdier | 0 afvigelser; defekte filer afvist med dansk besked; 0 undtagelser |
| Fuzz-test, worst-case | 3000 runder med tilfældige indstillinger og indtastninger i alle seks beregninger (43 500 resultater), FPU-undtagelser slået til | Ingen undtagelser; min ≤ nominel ≤ max | 0 fejl |

GUI'en er kørt med FPU-undtagelser slået til gennem alle 11 under-faner uden undtagelser (Etape 10); feedback-deleren er testet i GUI'en i Etape 12. Projektfil-rundturen er testet: en Etape 8-fil indlæses uændret for Modul 1–12, og ændrede værktøjsværdier (inkl. tabellerne for spændingsdeler, strømdeler og RC-attenuator) gemmes og indlæses identisk.

Samlet vurdering:

| 7 ENOB-budget | SNR-bidrag (kvantisering, jitter, termisk, DNL), SINAD, ENOB | Lærebogsformler (SNR = 6,02·N + 1,76 dB; −20·log(2π·f·t_j)) | Eksakt | Databladværdierne for jitter, INL og DNL |
| 7 S&H-indsvingning | Tid til ½ LSB, største R701 | ngspice med kontakt og samplepuls | 0,25 LSB ved motorens tid, 0 ved t_acq | Lineær kontaktmodel; ladningsinjektion er ikke med |
| Værktøjer | 11 hurtigberegnere | Lærebogsformler og håndregning (se [3.13](#s3-13)) | Eksakt på alle viste cifre | Ideelle komponenter; L-pad er kun tilpasset på indgangssiden; LC-filtret er ubelastet; batteriværktøjet er et hurtigestimat |

---

<a id="kap4"></a>
## 4. Modul 1: Op-amp & aktive filtre

**Formål.** Gå fra en filterspecifikation til et færdigt aktivt filter med E-serie-værdier, analysere det realiserede kredsløb, lave en toleranceanalyse og eksportere netliste, stykliste og digitale biquad-koefficienter. Desuden et bibliotek med 13 klassiske op-amp-koblinger.

**Under-faner:** *Aktiv filtersyntese* og *Op-amp applikationsbibliotek*. Resultatfanerne for filtret er *Bode*, *Group delay*, *Step-respons*, *Pol/nul*, *Trin & komponenter*, *Støj & sving* og *Rapport*.

<a id="s4-1"></a>
### 4.1 Funktioner

- Filtre: lavpas, højpas, båndpas og båndstop. Typer: Butterworth, Chebyshev I, Bessel, Invers Chebyshev og Elliptisk.
- Ordensberegning (Etape 11): skriv kravene A_p, A_s og pasbånds-/stopbåndskanter, og programmet viser den mindste orden og f_c (eller f_0 og BW) for alle fem approksimationer. Ét klik overfører resultatet til designet, og kravene kan tegnes som tolerance-skema i Bode-plottet. Ordenen kan stadig sættes manuelt. Fra Etape 12 kan Modul 7 sende et anti-aliasing-krav direkte hertil ([10.2](#s10-2)).
- Topologier: Sallen-Key, MFB, inverterende 1. orden, KHN state-variable, Tow-Thomas og Twin-T notch (med bootstrap-Q).
- Komponentværdier: lås C eller lås R, og afrund til den valgte E-serie. Q-sortering og fordeling af gain over trinene.
- Analyse: komponentværdierne simuleres i en MNA-løser, med ideel op-amp eller GBW-model. Der vises Bode-plot, group delay, step-respons og pol/nul-diagram.
- Monte Carlo: uniform eller gaussisk fordeling, vist som envelope i Bode-plottet.
- Forsyning, udgangssving og støj (Etape 13): dobbelt eller enkelt forsyning med V_ref, maks. indgangsamplitude før klipning i hver op-amp-node, forslag til bias-komponenter og udgangsstøj fra modstande, e_n og i_n med SNR og dynamisk område ([4.4](#s4-4)).
- Eksport: SPICE (.cir med op-amp-subkredsløb), BOM, C-header med digitale biquads (standard- og CMSIS-format) og JSON-projektfil.
- Op-amp-bibliotek med 13 standardkoblinger: inverterende, ikke-inverterende, summerende, differens, instrumenteringsforstærker, TIA, current-sense, Howland, præcisionsensretter, peak-detektor, komparator med hysterese, støjberegning og Riso-stabilisering.

<a id="s4-2"></a>
### 4.2 Felter i Aktiv filtersyntese

| Gruppe | Felter |
|---|---|
| Filterspecifikation | Filtertype, Approksimation, Knækfrekvens f_c, Centerfrekvens f_0, Båndbredde BW, Pasbånd-ripple (frit tal i dB), Stopbånd-dæmpning, Pasbånd-gain, orden |
| Krav (tolerance-skema) → nødvendig orden | A_p (pasbånd, maks.), A_s (stopbånd, min.), Pasbåndskant f_p og Stopbåndskant f_s (LP/HP) eller f_p1, f_p2, f_s1, f_s2 (BP/BS), Overskydende margin, resultattabel, knappen **Overfør valgt approksimation til design**, Vis tolerance-skema i Bode-plot |
| Realisering | Topologi, Notch-realisering, Lås komponent, C-basisværdi, R-basis / gain-R, E-serie for C, Automatisk Q-sortering (lav Q først) |
| Op-amp | GBW, A_OL (DC), Slew rate, Indgangsamplitude, Medtag GBW/A_OL i realiseret kurve, Spændingsstøj e_n, Strømstøj i_n, 1/f-hjørne for e_n og i_n |
| Forsyning og udgangssving | Forsyning (dobbelt/enkelt), V+, V−, Signalreference V_ref (V+/2, midt i udgangssvinget, egen værdi), Ud: afstand til V− og V+, CM: afstand til V− og V+, Bias-/deler-R, Laveste signalfrekvens |
| Støjberegning | Temperatur, Støjbånd = plotområdet, Støjbånd f_min og f_max |
| Monte Carlo toleranceanalyse | R-tolerance, C-tolerance, Gauss-fordeling (3σ = tolerance), Vis MC-kurver i Bode-plot, antal iterationer, knappen **Kør Monte Carlo** |
| Plot og firmware | Automatisk frekvensområde, Start-frekvens, Stop-frekvens, Samplerate (C-header) |

Modstandene afrundes til den globale E-serie fra værktøjslinjen; kondensatorserien vælges i **E-serie for C**.

<a id="s4-3"></a>
### 4.3 Arbejdsgang trin for trin

**Trin 1 – Filtertype og approksimation.** Vælg lavpas, højpas, båndpas eller båndstop, og vælg approksimation:

| Approksimation | Pasbånd | Stopbånd | Typisk brug |
|---|---|---|---|
| Butterworth | Maksimalt flad | Monoton, 20·n dB/dekade | Generelt, anti-aliasing |
| Chebyshev I | Ripple (angives i dB) | Monoton, stejlere end Butterworth | Skarp overgang, hvor ripple accepteres |
| Bessel | Flad group delay | Langsom | Pulser og step uden oversving |
| Invers Chebyshev | Flad | Ripple med nulpunkter, mindste dæmpning angives | Skarp overgang uden pasbåndsripple |
| Elliptisk (Cauer) | Ripple | Ripple med nulpunkter | Stejlest mulige overgang for en given orden |

$$\text{Butterworth: } |H(j\omega)|^2 = \frac{1}{1 + (\omega/\omega_c)^{2n}} \qquad \text{Chebyshev I: } |H(j\omega)|^2 = \frac{1}{1 + \varepsilon^2T_n^2(\omega/\omega_c)},\ \varepsilon = \sqrt{10^{R/10} - 1}$$

Filtret designes som en normaliseret lavpas-prototype (1 rad/s) og transformeres til den ønskede type og frekvens. Bessel og invers Chebyshev normaliseres, så −3 dB-punktet ligger ved den angivne knækfrekvens. Det elliptiske filter beregnes med Landen-transformationen og Jacobis elliptiske funktioner (Orfanidis' metode).

**Trin 2 – Frekvenser og orden.** Den praktiske vej er at starte med kravene. Udfyld gruppen **Krav (tolerance-skema) → nødvendig orden**:

| Felt | Betydning |
|---|---|
| A_p (pasbånd, maks.) | Største tilladte dæmpning i pasbåndet. For Chebyshev I og elliptisk er det ripplen |
| A_s (stopbånd, min.) | Mindste krævede dæmpning i stopbåndet |
| f_p, f_s | Lavpas: f_p < f_s. Højpas: f_s < f_p |
| f_p1, f_p2, f_s1, f_s2 | Båndpas: f_s1 < f_p1 < f_p2 < f_s2. Båndstop: f_p1 < f_s1 < f_s2 < f_p2 (byttes automatisk ved skift BP ↔ BS) |
| Overskydende margin | Hvor overskuddet fra oprunding af N lægges: *Pasbånd præcist* (standard), *Stopbånd præcist* eller *Midt imellem* |

Tabellen viser for hver approksimation den mindste orden, $f_c$ (eller $f_0$) og den opnåede dæmpning ved stopbåndskanten. Teksten under tabellen viser den teoretiske orden og BW. Dobbeltklik på rækken, eller tryk **Overfør valgt approksimation til design**: approksimation, orden, $f_c$ (eller $f_0$ og BW), ripple og stopbåndsdæmpning sættes i designfelterne. Med **Vis tolerance-skema i Bode-plot** tegnes kravene som grønne (pasbånd) og lilla (stopbånd) linjer, regnet fra pasbåndets maksimum.

$$D = \frac{10^{A_s/10}-1}{10^{A_p/10}-1}\qquad N_{\text{Butterworth}} \ge \frac{\log_{10} D}{2\log_{10}\Omega_s}\qquad N_{\text{Cheb I/II}} \ge \frac{\operatorname{arcosh}\sqrt{D}}{\operatorname{arcosh}\Omega_s}\qquad N_{\text{elliptisk}} \ge \frac{K(k)\,K'(k_1)}{K'(k)\,K(k_1)},\ k = 1/\Omega_s,\ k_1 = 1/\sqrt{D}$$

$\Omega_s$ er selektiviteten for den tilsvarende lavpas-prototype. For båndpas og båndstop vælges den centerfrekvens, der giver størst $\Omega_s$. Bessel findes numerisk. Hver orden kontrolleres også numerisk på programmets egne prototyper.

Eksempel: lavpas, A_p = 1 dB, A_s = 40 dB, f_p = 1 kHz, f_s = 3 kHz giver Butterworth 5 (f_c = 1,145 kHz), Chebyshev I 4, invers Chebyshev 4, elliptisk 3 og Bessel over 10.

> **TIP:** E-serie-afrunding og tolerancer flytter kanterne. Læg 2–3 dB ekstra i A_s eller vælg *Midt imellem*, og kontrollér med Monte Carlo.

Du kan stadig skrive $f_c$ (eller $f_0$ og BW) og ordenen direkte. For båndpas og båndstop er ordensfeltet den samlede orden (lige tal); lavpas-prototypen har den halve orden.

**Trin 3 – Topologi.** Polerne deles i 1. og 2. ordens sektioner, og hver sektion realiseres i den valgte topologi:

| Topologi | Sektioner | Egenskaber |
|---|---|---|
| Sallen-Key | LP1, HP1, LP2, HP2 | Ikke-inverterende, få komponenter. Forstærkning via R_f/R_g, gain under 1 via indgangsdeler. Følsom over for gain ved høj Q |
| MFB (Multiple Feedback) | LP1, HP1, LP2, HP2, BP2 | Inverterende, god til høj Q og båndpas (Deliyannis-Friend). Lav følsomhed |
| 1. orden inverterende | LP1, HP1 | Bruges til den reelle pol i ulige ordener |
| KHN state-variable | LP2, HP2, BP2, Notch | Tre op-amps, uafhængig indstilling af f0 og Q. Notch via udgangssummer |
| Tow-Thomas | LP2, BP2 direkte, HP2 og Notch via summer | Robust biquad med lav følsomhed, god til høj Q |
| Twin-T | Notch | Passivt T-netværk med bootstrap for justerbar Q |

$$\text{Sallen-Key LP2: } \omega_0 = \frac{1}{\sqrt{R_1R_2C_1C_2}},\quad Q = \frac{\sqrt{R_1R_2C_1C_2}}{C_2(R_1 + R_2)} \qquad \text{MFB LP2: } H_0 = -\frac{R_2}{R_1},\ \omega_0 = \frac{1}{\sqrt{R_2R_3C_1C_2}}$$

**Trin 4 – Komponenter.** Vælg **Lås komponent**. Med Lås C vælges kondensatorerne fra E-serien først, og modstandene beregnes; med Lås R er det omvendt. Lås C er normalt bedst, fordi kondensatorer fås i grovere serier. Slå **Automatisk Q-sortering** til: så placeres 1. ordens sektionen først og derefter 2. ordens sektionerne efter stigende Q, hvilket mindsker risikoen for klipning i de tidlige trin. Den samlede forstærkning fordeles ligeligt i dB over trinene.

**Trin 5 – Op-amp.** Skriv GBW, $A_{OL}$ og slew rate, og slå **Medtag GBW/A_OL i realiseret kurve** til for at se, hvor meget en langsom op-amp flytter polerne.

$$A(s) = \frac{A_{OL}}{1 + s\,A_{OL}/(2\pi\,\text{GBW})}$$

> **TIP:** En tommelfingerregel for Sallen-Key er $\text{GBW} > 100\,Q^2f_0$.

**Trin 6 – Læs resultaterne.** *Trin & komponenter* viser hver komponent med ideel og afrundet værdi. *Bode*, *Group delay*, *Step-respons* og *Pol/nul* viser det realiserede kredsløb, beregnet med kompleks MNA-analyse af de faktiske komponentværdier. *Rapport* samler alt i tekst.

**Trin 7 – Monte Carlo.** Skriv R- og C-tolerance, vælg uniform eller gaussisk fordeling (toleransen som 3σ), og tryk **Kør Monte Carlo** (standard 200 kørsler). Spredningen vises som en envelope om Bode-kurven.

> **BEMÆRK:** Ligger envelope-kurven uden for specifikationen, så vælg en finere E-serie, en anden topologi eller lavere Q pr. trin.

**Trin 8 – Digitalisering.** Skriv **Samplerate (C-header)** (standard 48 kHz). Modulet laver en digital tvilling med den bilineære transformation og frekvens-prewarp ved knæk- eller centerfrekvensen. Hver analog sektion bliver en biquad.

$$s = \frac2T\frac{z-1}{z+1},\qquad \omega_a = \frac2T\tan\frac{\omega_dT}{2}$$
$$y[n] = b_0x[n] + b_1x[n-1] + b_2x[n-2] - a_1y[n-1] - a_2y[n-2]$$

| Array i headeren | Format | Brug |
|---|---|---|
| `FILTER_SOS` | `{b0, b1, b2, a1, a2}` | Egen implementering efter formlen ovenfor |
| `FILTER_SOS_CMSIS` | `{b0, b1, b2, -a1, -a2}` | `arm_biquad_cascade_df1_f32` i CMSIS-DSP, som forventer a-koefficienterne med modsat fortegn |

> **ADVARSEL:** Koefficienterne skrives kun, hvis samplingfrekvensen er mere end dobbelt så høj som filtrets højeste relevante frekvens. Ellers skriver headeren en kommentar i stedet.

**Trin 9 – Eksport.** `Ctrl+E` (SPICE med op-amp-makromodel), **BOM CSV/MD** og `Ctrl+H` (C-header). Se eksemplerne i [2.5](#s2-5).

> **BEMÆRK:** En notch er et båndstopfilter med smal båndbredde og realiseres med Twin-T eller med en biquad (KHN eller Tow-Thomas). Fliege-notch er ikke implementeret (se [16.2](#s16-2)).

#### Eksempel på brug: 4. ordens Butterworth-lavpas ved 1 kHz

**Opgave.** Et 4. ordens Butterworth-lavpas ved 1 kHz med Sallen-Key, kondensatorer fra E12 og modstande fra E96.

| Felt | Indtastning |
|---|---|
| Filtertype / Approksimation | Lavpas / Butterworth |
| Knækfrekvens f_c / orden | `1k` / 4 |
| Topologi / Lås komponent | Sallen-Key / Lås C |
| E-serie for C | E12 (modstande følger værktøjslinjen, E96) |

**Resultat (programmet).** To trin med Q = 0,5412 og Q = 1,3066. Trin 1 får R101 = 16,9 kΩ (ideelt 16,967 kΩ), R102 = 12,4 kΩ, C101 = 12 nF og C102 = 10 nF; trin 2 får R201 = 8,66 kΩ, R202 = 3,57 kΩ, C201 = 82 nF og C202 = 10 nF. Trinnet med lav Q ligger først (automatisk Q-sortering). Netlisten, styklisten og C-headeren i kapitel 2 ([2.6](#s2-6), [2.7](#s2-7) og [2.8](#s2-8)) er netop dette design.

**Vurdering.** Kør Monte Carlo med 1 % R og 5 % C. Ligger envelope-kurven uden for kravet ved knækfrekvensen, så vælg C0G-kondensatorer med 2 % eller en finere C-serie.

#### Eksempel på brug: fra tolerance-skema til orden

**Opgave.** Pasbåndet til 1 kHz må højst dæmpe 1 dB, og fra 3 kHz skal dæmpningen være mindst 40 dB.

Udfyld **A_p** = 1, **A_s** = 40, **f_p** = `1k` og **f_s** = `3k`.

**Resultat (programmet).** Butterworth kræver orden 5 ($f_c$ = 1,145 kHz), Chebyshev I og invers Chebyshev orden 4, elliptisk orden 3 og Bessel over 10. Vælg rækken for den approksimation, der passer til opgaven (fx invers Chebyshev for at undgå ripple i pasbåndet), og tryk **Overfør valgt approksimation til design**. Slå **Vis tolerance-skema i Bode-plot** til og kontrollér, at kurven ligger uden for de grønne og lilla grænser, også efter E-serie-afrunding.

#### Eksempel på brug: 50 Hz-brumfilter

**Opgave.** Fjern 50 Hz-brum fra et målesignal med en notch.

Vælg båndstop med smal båndbredde, $f_0$ = 50 Hz, og **Notch-realisering** Twin-T (eller en KHN/Tow-Thomas-biquad, hvis Q skal være høj og stabil). Med C = 100 nF er den ideelle Twin-T-modstand $1/(2\pi\cdot50\ \text{Hz}\cdot100\ \text{nF})$ = 31,83 kΩ (*håndregning*). Twin-T er følsom over for komponentmatch; kør Monte Carlo for at se, hvor dybt hakket faktisk bliver med 1 %-modstande.

<a id="s4-4"></a>
### 4.4 Forsyning, udgangssving og støj (Etape 13)

Et filter kan være korrekt på papiret og alligevel klippe eller støje for meget på et 3,3 V- eller 5 V-print. Resultatfanen *Støj & sving* regner på det realiserede kredsløb (E-serie-værdier) med en fysisk op-amp-model (GBW og A_OL), uanset om *Medtag GBW/A_OL* er slået til.

**Udgangssving.** For hver op-amp regnes forstærkningen fra filterets indgang til udgangen og til den ikke-inverterende indgang over hele plotområdet. Toppen forfines mellem gitterpunkterne. Den største indgangsamplitude, der ikke klipper, er

$$A_{ind,max} = \min_{\text{noder}} \frac{\min(V_{grænse,høj} - V_{ref},\ V_{ref} - V_{grænse,lav})}{\max_f |H_{node}(f)|}$$

hvor grænsen for udgange er skinnerne minus afstanden V_OH/V_OL, og for +indgange common mode-området. Interne knuder (KHN, Tow-Thomas, høj-Q Sallen-Key) har ofte en top over pasbåndsgain, og den ses ikke på udgangen. Programmet advarer, når en intern node topper mere end 3 dB over pasbåndet.

**Bias ved enkelt forsyning.** Alt, der i diagrammet går til GND, forbindes til V_ref, som bør bufres med en spændingsfølger. Har filtret en DC-vej fra indgangen (lavpas, båndstop, KHN), skal indgangen ligge på V_ref eller AC-kobles. Forslag (E6 opad, hjørne en dekade under laveste signalfrekvens f_L):

$$C_{afk} \ge \frac{1}{2\pi\,(R_{bias}/2)\,f_L/10} \qquad C_{ind} \ge \frac{1}{2\pi\,R_{bias}\,f_L/10}$$

**Udgangsstøj.** For hvert trin løses det adjungerede MNA-system $A^T y = e_{ud}$ én gang pr. frekvens. Det giver overføringen fra alle støjkilder på én gang: modstandenes $4kT/R$, op-amp'ens $e_n^2(1 + f_{ce}/f)$ i serie med +indgangen og $i_n^2(1 + f_{ci}/f)$ fra hver indgang til stel. Bidragene føres gennem de efterfølgende trin og lægges sammen som effekt. RMS integreres over støjbåndet (som standard plotområdet) på 600 logaritmiske punkter. Tabellen viser V_ref, sving, CM-område, maks. ind- og udgangsamplitude, den begrænsende node, støj i alt og fordelt på modstande/e_n/i_n, SNR ved indgangsamplituden, dynamisk område, bias-kondensatorer og de fem største enkeltbidrag. Plottet viser spektraltætheden.

**Verifikation.** 32 filtre (LP, HP, BP og BS; Sallen-Key, MFB, KHN og Tow-Thomas; Butterworth og Elliptic; GBW 5 MHz, e_n 7 nV/√Hz, i_n 2 pA/√Hz) er sammenlignet med ngspice `.noise` og `.ac`, hvor e_n er modelleret som en støjende modstand i serie med +indgangen og i_n som en VCCS styret af en støjende 1 Ω-modstand. Største afvigelse: 0,002 % i RMS-støj, 0,5 % i spektraltæthed og 0,004 % i maks. knudeforstærkning.

#### Eksempel på brug: filter på 3,3 V enkelt forsyning

**Opgave.** Filtret fra forrige eksempel skal køre på en 3,3 V-forsyning med en rail-to-rail-op-amp.

1. Sæt **Forsyning** = enkelt, V+ = `3.3`, V− = `0` og **Signalreference V_ref** = midt i udgangssvinget.
2. Skriv afstanden til skinnerne fra databladet under *Ud* og *CM* (fx 0,1 V og 0 V).
3. Skriv op-amp'ens $e_n$, $i_n$ og 1/f-hjørner, og vælg støjbåndet.
4. Åbn resultatfanen *Støj & sving*.

**Aflæsning.** Tabellen viser den største indgangsamplitude, der ikke klipper, og hvilken node der begrænser. Ligger den begrænsende node inde i filtret (typisk i et højt-Q-trin), advarer programmet, når den topper mere end 3 dB over pasbåndet. Bias-forslagene giver afkoblings- og indgangskondensatorer til V_ref. Støjtabellen viser, om modstandene, $e_n$ eller $i_n$ dominerer, og hvilket SNR og dynamisk område du får ved den valgte indgangsamplitude.

**Typiske handlinger.** Dominerer modstandsstøjen, så vælg **Lås R** med lavere modstande. Dominerer $i_n$, så vælg en op-amp med CMOS-indgang. Klipper en intern node, så flyt gain til sidste trin eller vælg en topologi med lavere intern top.

<a id="s4-5"></a>
### 4.5 Op-amp applikationsbibliotek

**Trin 1.** Vælg **Applikation** blandt de 13 koblinger.
**Trin 2.** Skriv op-amp-parametrene (GBW, slew rate, $A_{OL}$, offset, bias-strøm og støj) og kredsløbets komponenter. Modstandene afrundes til den globale E-serie.
**Trin 3.** Læs forstærkning, noise gain, båndbredde, effektbåndbredde, fejl fra offset og bias samt en kort forklaring af formlen.

| Kobling | Hovedformel |
|---|---|
| Inverterende | $V_{out} = -(R_f/R_{in})V_{in}$, noise gain $1 + R_f/R_{in}$ |
| Ikke-inverterende | $V_{out} = (1 + R_f/R_g)V_{in}$ |
| Summerende | $V_{out} = -R_f\sum V_i/R_i$ |
| Differens | $V_{out} = (R_2/R_1)(V_2 - V_1)$ ved R1/R2-matching |
| Instrumenteringsforstærker | $G = (1 + 2R/R_G)(R_3/R_2)$ |
| TIA (transimpedans) | $V_{out} = -IR_f$, $C_f \approx \sqrt{C_{in}/(2\pi R_f\,\text{GBW})}$ for 45° fasemargin |
| Current-sense | $V_{out} = I R_{shunt} G$ |
| Howland-strømkilde | $I_{out} = V_{in}/R$ (med matchede modstande) |
| Præcisionsensretter | Halvbølge med to dioder i tilbagekoblingen |
| Peak-detektor | Diode og holdekondensator, droop $= I_{lækage}/C$ |
| Komparator med hysterese | $V_{T\pm}$ fra positiv tilbagekobling |
| Støjberegning | $e_n$, $i_n$ og $4kTR$ integreret over båndet med lukket-sløjfe-båndbredden |
| R_iso-stabilisering | Nul ved $f_z = 1/(2\pi R_{iso}C_L)$ genvinder fasemargin med kapacitiv last |

$$f_{-3dB} \approx \frac{\text{GBW}}{\text{noise gain}} \qquad f_p = \frac{SR}{2\pi V_{out,pk}}$$

> **TIP:** Noise gain og ikke signalforstærkningen bestemmer båndbredde, offset-fejl og støj. En inverterende forstærker med gain −1 har noise gain 2.

#### Eksempel på brug: fotodiode-forstærker (TIA)

**Opgave.** En fotodiode med 10 pF kapacitet skal forstærkes med $R_f$ = 100 kΩ på en op-amp med GBW = 10 MHz.

Vælg **Applikation** = TIA og skriv tallene.

**Resultat (håndregning).** $C_f \approx \sqrt{C_{in}/(2\pi R_f\,\text{GBW})}$ = 1,26 pF, så 1,2 pF eller 1,5 pF er det rette valg for ca. 45° fasemargin.

**Andre hurtige svar.** En ikke-inverterende forstærker med gain 11 på en op-amp med GBW = 1 MHz har ca. 90,9 kHz båndbredde. Med slew rate 0,5 V/µs og 5 V top på udgangen er effektbåndbredden 15,9 kHz, så ved højere frekvenser forvrænger udgangen, selvom småsignalbåndbredden er større (*håndregning*).

<a id="s4-6"></a>
### 4.6 Nøjagtighed og verifikation

- 3600 kombinationer af type, orden, respons og topologi er testet. Den største afvigelse mellem det syntetiserede kredsløb og målet var 0,00055 dB.
- De eksporterede SPICE-netlister er kørt i ngspice. Resultaterne stemmer med motoren inden for 0,005 dB for alle topologier.
- Støj og sving (Etape 13): 32 filtre (alle fire responstyper og topologier, Butterworth og Elliptic) mod ngspice `.noise` og `.ac` med e_n og i_n modelleret som støjende modstande. RMS-støj inden for 0,002 %, spektraltæthed inden for 0,5 % og maks. knudeforstærkning inden for 0,004 %.
- Ordensberegningen (Etape 11) er sammenholdt med `scipy.signal` 1.18 (`buttord`, `cheb1ord`, `cheb2ord`, `ellipord`, analog) i 254 LP/HP/BP/BS-krav (4 lærebogseksempler og 250 tilfældige, A_p 0,1–3 dB, A_s 20–80 dB): 0 afvigelser. Bessel er kontrolleret mod brute-force-søgning med `scipy.signal.bessel`. 80 asymmetriske BP/BS-krav gav aldrig højere orden end scipy.
- Etape 12 rettede en præcisionsfejl i den elliptiske prototype: ved stopbåndsdæmpning over ca. 100 dB mistede Landen-transformationen cifre (komplementet $\sqrt{1-k^2}$ med $k$ meget tæt på 1), så stopbåndsdalene lå op til 0,13 dB under A_s, og ordensberegningen kunne vælge en for høj orden (fx 9 i stedet for 5 ved 120 dB). Komplementet føres nu eksakt gennem sekvensen. Kontrol: 120 ekstra lavpas-krav med A_s 90–160 dB mod `scipy.signal` (480 sammenligninger inkl. fuldt design mod tolerance-skemaet): 0 afvigelser; de 254 oprindelige krav giver stadig 0 afvigelser. Anti-aliasing-kravet fra Modul 7 er kontrolleret mod scipy i 60 tilfældige tilfælde (8–24 bit, 240 sammenligninger): 0 afvigelser.
- For hvert af de 334 tilfælde er den overførte orden og f_c/f_0/BW kørt gennem hele designet (`DesignFilter`), og den ideelle kurve opfylder A_p og A_s inden for 0,001 dB.

---

<a id="kap5"></a>
## 5. Modul 2: High-Speed PCB & SI

**Formål.** Kontrolleret impedans, tab og S-parametre, timing og skew, strømbæreevne, vias og planare spoler. Modulet regner med lukkede formler, som er kalibreret mod en indbygget 2D-feltløser, og kan altid kontrollere resultatet med feltløseren.

**Under-faner:** *Impedans*, *Tab & S-parametre*, *Timing & skew*, *Strøm (IPC-2152)*, *Vias* og *Spiralspole*. Længdeenheden vælges øverst; kobber, solder mask og ruhed angives i µm (1 oz/ft² = 34,8 µm).

<a id="s5-1"></a>
### 5.1 Impedans

- Strukturer: microstrip, embedded microstrip, stripline, asymmetrisk stripline, edge-coupled (microstrip og stripline), broadside-coupled stripline og GCPW. Viser Z0/Zdiff, Z0e/Z0o, εeff og ps/mm.
- Lukkede formler: Hammerstad-Jensen med Kirschning-Jansen-dispersion, Wheeler-stripline og Kirschning-Jansen til koblet microstrip. Koblet stripline bruger Cohn, og GCPW bruger konform afbildning. De er kalibreret mod feltløseren.
- Knappen **Kør 2D feltløser** løser tværsnittet numerisk. Broadside bruger altid feltløseren.
- Solder mask, kobberruhed (Hammerstad, Groisse, Huray) og syntese af bredden ud fra målimpedansen.

| Gruppe | Felter |
|---|---|
| Struktur og geometri | Struktur, banebredde, afstand, H, H2 (mellem/over baner), Kobbertykkelse T |
| Dielektrikum og leder | eps_r (ved f_ref), tan δ (ved f_ref), Referencefrekvens, Djordjevic-Sarkar bredbåndsmodel, Ledningsevne σ |
| Solder mask | Solder mask over banen, Tykkelse, eps_r (mask) |
| Kobberruhed | Model, RMS-ruhed Rq, Huray kugleradius, Huray overfladeforhold |
| Syntese | Mål-Z (Z0 / Zdiff), knapperne **Find banebredde for mål-Z** og **Kør 2D feltløser** |

**Trin 1.** Vælg **Struktur** og skriv geometrien fra fabrikantens stackup.
**Trin 2.** Skriv materialedata: $\varepsilon_r$ og $\tan\delta$ ved referencefrekvensen. Slå Djordjevic-Sarkar til for en kausal bredbåndsmodel.
**Trin 3.** Slå solder mask til for microstrip, hvis banen er dækket; den sænker impedansen nogle få ohm.
**Trin 4.** Læs $Z_0$ eller $Z_{diff}$, $Z_{0e}$/$Z_{0o}$, $\varepsilon_{eff}$ og udbredelsesforsinkelsen:

$$t_{pd} = \frac{\sqrt{\varepsilon_{eff}}}{c_0} \qquad Z_{diff} = 2Z_{0o}$$

**Trin 5.** Skriv **Mål-Z** og tryk **Find banebredde for mål-Z**. Syntesen løser den lukkede formel numerisk (for differentielle par også afstanden).
**Trin 6.** Tryk **Kør 2D feltløser** som kontrol. Feltløseren løser Laplace-ligningen på et ikke-uniformt gitter med SOR, tæt ved lederkanterne, og finder kapacitansen pr. længde med og uden dielektrikum:

$$Z_0 = \frac{1}{c_0\sqrt{C\,C_{luft}}} \qquad \varepsilon_{eff} = \frac{C}{C_{luft}}$$

For koblede linjer løses både lige og ulige tilstand. Feltløseren konvergerer inden for ca. 0,3 %. Nøjagtigheden af de lukkede formler mod feltløseren står i [5.8](#s5-8).

> **BEMÆRK:** Feltløseren er kvasistatisk og tager ikke højde for dispersion ved meget høje frekvenser; det gør de lukkede formler for microstrip. Fabrikantens stackup-værktøj kender de faktiske materialer og ætsefaktoren, så brug programmets værdi som startpunkt og bestil en impedanskontrolleret stackup.

#### Eksempel på brug: 50 Ω-bane og 90 Ω USB-par

**Opgave.** Et 4-lags print skal have 50 Ω single-ended baner i ydre lag og et 90 Ω differentielt USB-par.

1. Hent stackuppen fra printfabrikanten: dielektrisk højde H til nærmeste plan, kobbertykkelse efter plettering, $\varepsilon_r$ og $\tan\delta$ ved fabrikantens referencefrekvens.
2. Vælg **Struktur** = microstrip, slå **Solder mask over banen** til, skriv **Mål-Z** = 50, og tryk **Find banebredde for mål-Z**.
3. Tryk **Kør 2D feltløser** som uafhængig kontrol. Den lukkede formel for microstrip ligger højst 1,4 % fra feltløseren; med solder mask 1,8–4,4 %.
4. Skift til edge-coupled microstrip, skriv **Mål-Z** = 90, og find bredde og afstand for parret.

**Vurdering.** Brug programmets værdier som udgangspunkt i bestillingen af en impedanskontrolleret stackup. Fabrikanten justerer bredden efter sin ætsefaktor.

<a id="s5-2"></a>
### 5.2 Tab & S-parametre

Leder- og dielektrisk tab i dB/in op til 20 GHz. Ledertabet bruger Wheelers inkrementelle induktans med skin-effekt og ruhed. Dielektrikum bruger Djordjevic-Sarkar eller konstant tanδ. S21/S11 beregnes med RLGC → ABCD; differentielle par bruger odd-mode mod Zref/2.

**Trin 1.** Skriv **Start-frekvens**, **Stop-frekvens**, linjelængde og **Referenceimpedans** i gruppen *Linje og sweep*.
**Trin 2.** Vælg ruhedsmodel (Hammerstad, Groisse eller Huray) under Impedans-fanen.
**Trin 3.** Læs tabskurverne og S21/S11.

$$\delta = \sqrt{\frac{\rho}{\pi f\mu_0}} \qquad \alpha_d \approx \frac{\pi f\sqrt{\varepsilon_{eff}}\tan\delta}{c_0}\ \text{(Np/m)} \qquad K_{Hammerstad} = 1 + \frac2\pi\arctan\!\left(1{,}4\left(\frac{\Delta}{\delta}\right)^2\right)$$

En 50 Ω FR-4-microstrip har ved 10 GHz ca. 0,28 dB/in ledertab og 0,62 dB/in dielektrisk tab.

#### Eksempel på brug: hvornår betyder kobberruhed noget?

Skindybden i kobber er 2,09 µm ved 1 GHz (*håndregning*). Når den RMS-ruhed, fabrikanten oplyser, er af samme størrelse, øger ruheden ledertabet mærkbart. Sammenlign derfor en standardfolie med en "VLP/HVLP"-folie ved at skifte **RMS-ruhed Rq** og se forskellen i dB/in ved den højeste frekvens. En 50 Ω FR-4-microstrip har ved 10 GHz ca. 0,28 dB/in ledertab og 0,62 dB/in dielektrisk tab, så ved høje frekvenser er materialets $\tan\delta$ ofte det vigtigste valg.

<a id="s5-3"></a>
### 5.3 Timing & skew

Fiber weave skew beregnes med Lichtenecker-blanding og rotationsvinkel. Meander-designeren giver antal U-sving og koblingsfejl.

**Trin 1 – Fiber weave skew.** Skriv $\varepsilon_r$ for glas (E-glas) og harpiks, glasandelen over et bundt og over et vindue, routingvinklen mod vævet og bitperioden (UI).

$$\ln\varepsilon_{r,eff} = v\ln\varepsilon_{r,glas} + (1-v)\ln\varepsilon_{r,harpiks}$$

Programmet viser skew mellem benene og hvordan en rotation (fx 10°) midler effekten.

**Trin 2 – Serpentine / meander.** Skriv den længde, der skal tilføjes, og meanderens geometri. Programmet giver antal U-sving og forsinkelsesfejlen fra koblingen mellem benene.

> **TIP:** Hold afstanden mellem meanderens ben mindst 3–4 gange højden over planet. Skew i et differentielt par omdanner differential-mode til common-mode og øger udstrålingen (se [kapitel 7](#kap7)).

#### Eksempel på brug: skew-budget for et differentielt par

**Opgave.** Et differentielt par må højst have 5 ps skew. Hvor meget længdeforskel svarer det til?

Med $\varepsilon_{eff}$ = 3,3 er udbredelsesforsinkelsen 6,06 ps/mm, så 5 ps svarer til 0,83 mm (*håndregning*). Brug meander-designeren til at lægge længden på det korte ben, og hold afstanden mellem meanderens ben mindst 3–4 gange H. Tjek med fiber weave-beregningen, om parret skal routes med en lille vinkel (fx 10°) i forhold til glasvævet.

<a id="s5-4"></a>
### 5.4 Strøm (IPC-2152)

Grundformlen fra Brooks & Adam (2015), korrigeret for printtykkelse, kobbervægt, afstand til plan, substrat (FR-4, Rogers, PTFE, IMS, Al₂O₃) og luft/vakuum. Desuden ΔV, I²R-tab og Onderdonk fusing-strøm. IPC-2221 vises til sammenligning.

| Gruppe | Felter |
|---|---|
| Leder | Strøm, Kobbervægt, Lag (ydre/indre), bredde og længde |
| Print og omgivelser | Substrat, k lateral, k gennem tykkelse, Kobberplan under banen, Planets kobbervægt, Omgivelse (luft/vakuum), Emissivitet (vakuum), Omgivelsestemperatur |
| Dimensionering | Tilladt temperaturstigning, Fusing-tid (Onderdonk) |

**Trin 1.** Skriv strøm, kobbervægt og lag.
**Trin 2.** Vælg substrat og omgivelse, og angiv om der er et kobberplan under banen (det sænker temperaturen markant).
**Trin 3.** Skriv den tilladte temperaturstigning, og læs den krævede bredde, $\Delta V$, $I^2R$-tab og fusing-strømmen.

$$\text{IPC-2221: } I = k\,\Delta T^{0{,}44}A^{0{,}725}\quad (A\ \text{i mil}^2,\ k = 0{,}048\ \text{ydre},\ 0{,}024\ \text{indre})$$

Kontrol: 5 A, 100 mil og 1 oz giver 19,98 °C med grundformlen. IPC-2221 er typisk mere konservativ for indre lag.

#### Eksempel på brug: bredde til 2 A i ydre lag

**Opgave.** En 2 A-forsyningsbane i ydre lag med 1 oz kobber må højst blive 10 °C varmere.

**Resultat.** IPC-2221 (vist til sammenligning) kræver 42,4 mil² tværsnit, altså ca. 31 mil = 0,79 mm bredde (*håndregning*). IPC-2152-modellen tager højde for printtykkelse, substrat og et kobberplan under banen, og et plan sænker temperaturen markant, så den krævede bredde ofte bliver mindre. Programmets grundformel er kontrolleret: 5 A, 100 mil og 1 oz giver 19,98 °C.

<a id="s5-5"></a>
### 5.5 Vias

L, C, resonans og TDR-impedans. Desuden stub-|S21|, antipad, stitching-afstand (λ/20), via-arrays (Grover gensidig induktans) og termiske vias.

**Trin 1.** Skriv via-geometrien (bor, pad, antipad, længde, stub), plating-tykkelse, $\varepsilon_r$ og fyld.
**Trin 2.** Skriv linjens $Z_0$, den højeste frekvens og strømmen pr. via i gruppen *Array, signal og stitching*.
**Trin 3.** Læs induktans, kapacitans, resonans, TDR-impedans, stub-dæmpning, anbefalet stitching-afstand og den termiske modstand.

$$L_{via} = 2\cdot10^{-7}\,h\left(\ln\frac{4h}{d} + 1\right)\ \text{H}\quad (h, d\ \text{i meter; Johnson og Graham})$$

#### Eksempel på brug: via i et 1,6 mm print

En via gennem 1,6 mm print med 0,3 mm bor har ca. 1,30 nH induktans efter Johnson og Grahams formel (*håndregning*), altså ca. 8,2 Ω reaktans ved 1 GHz. Det er grunden til, at afkoblingskondensatorer skal have korte, brede forbindelser og gerne flere vias. Brug via-arrays til at se, hvor meget to eller fire parallelle vias hjælper, når den gensidige induktans regnes med, og brug stitching-afstanden (λ/20 ved den højeste frekvens) til at placere jordvias langs kanten af printet.

<a id="s5-6"></a>
### 5.6 Spiralspole

Cirkulær, kvadratisk og hexagonal. L beregnes med Mohan og Wheeler, Q med skin-effekt, og SRF ud fra kapacitansen til planet.

**Trin 1.** Vælg **Form**, skriv **Vindinger n**, ydre og indre diameter, banebredde, afstand og kobbervægt.
**Trin 2.** Skriv **Arbejdsfrekvens** og $\varepsilon_r$.
**Trin 3.** Læs $L$, $Q$ og SRF.

$$L = \frac{\mu_0n^2d_{avg}c_1}{2}\left(\ln\frac{c_2}{\rho} + c_3\rho + c_4\rho^2\right),\qquad \rho = \frac{d_{ud} - d_{ind}}{d_{ud} + d_{ind}}$$

#### Eksempel på brug: planarspole til et NFC- eller RF-kredsløb

Vælg **Form** = kvadratisk, skriv antal vindinger, ydre og indre diameter, banebredde og afstand, og sæt **Arbejdsfrekvens** til kredsløbets frekvens. Læs $L$, $Q$ og SRF. Ligger SRF for tæt på arbejdsfrekvensen (tommelfingerregel: under ca. 3 gange), så reducér antallet af vindinger eller afstanden til planet under spolen.

<a id="s5-7"></a>
### 5.7 Eksport

SPICE-netlisten har linjen som RLGC-stige med 20 sektioner pr. bølgelængde ved fmax. R, L, G og C er fastfrosset ved referencefrekvensen. Den kører i både ngspice og LTspice. C-header indeholder `EE_PCB_*`-defines.

<a id="s5-8"></a>
### 5.8 Nøjagtighed og verifikation

**Nøjagtighed (lukket formel mod 2D-feltløser, εr = 4,2, w/h 0,5–4, t/h 0,05–0,2)**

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

- IPC-2152-grundformlen er tjekket: 5 A, 100 mil, 1 oz giver 19,98 °C, som ligningen foreskriver.
- En 50 Ω FR-4-microstrip har ved 10 GHz ca. 0,28 dB/in ledertab og 0,62 dB/in dielektrisk tab.
- Den eksporterede SPICE-netliste er kørt i ngspice. Ved 1 GHz giver den −6,504 dB og 148,63° mod motorens −6,504 dB og 148,64°.
- Alle seks faner, syntese af differentielt par og broadside er tjekket med skærmbilleder.

**Kilder til IPC-2152-modellen**

- D. Brooks & J. Adam, *PCB Trace and Via Currents and Temperatures: The Complete Analysis* (2015), og deres artikler i PCD&F og Bodo's Power (2011).
- Brooks' kurver for afstand til plan er brugt til at kalibrere planmodellen: forholdet 0,355 og 0,505 gengives som 0,364 og 0,497.

---

<a id="kap6"></a>
## 6. Modul 3: PDN & Power Electronics

**Formål.** Hele vejen fra strømforsyningens effekttrin og regulering til forsyningsnettet på printet og den termiske dimensionering.

**Under-faner:** *PDN*, *SMPS-effekttrin*, *Kompensation*, *RC-snubber* og *Termik*.

<a id="s6-1"></a>
### 6.1 PDN

Z_target = VDD · ripple% / ΔI. Op til 12 kondensatorbanker i en redigerbar tabel (antal, C, ESR, ESL, monteringsinduktans) med SRF pr. bank. VRM-model (R + L). Plan-par som lumped kapacitans eller som kavitetsmodel (Okoshi/Lei dobbeltsum med dielektrisk tab og kobbertab), der giver cavity-resonanserne f_mn i Z(f). Plot af |Z| op til 1 GHz med Z_target, de enkelte banker og planet. Antiresonanstoppe og bånd, hvor Z_target overskrides, listes.

| Gruppe | Felter |
|---|---|
| Målimpedans | Forsyning VDD, Tilladt ripple, Transientstrøm ΔI |
| Frekvens og VRM | f min, f max, VRM R_out, VRM L_out |
| Strøm-/jordplan | Medtag plan-par, Kavitetsmodel (resonanser), Længde a, Bredde b, Afstand d, eps_r, tan δ, Kobbertykkelse, Port x, Port y, Port-bredde |
| Visning | Vis de enkelte banker |
| Tabel | Op til 12 banker: antal, C, ESR, ESL, L_mount |

**Trin 1.** Skriv $V_{DD}$, tilladt ripple og transientstrømmen. Programmet regner målimpedansen:

$$Z_{target} = \frac{V_{DD}\cdot\text{ripple\%}}{\Delta I}$$

**Trin 2.** Skriv VRM'ens udgangsmodstand og -induktans.
**Trin 3.** Udfyld kondensatortabellen. Programmet viser SRF for hver bank:

$$\text{SRF} = \frac{1}{2\pi\sqrt{L_{total}C}},\qquad L_{total} = \text{ESL} + L_{mount}$$

**Trin 4.** Slå **Medtag plan-par** til og eventuelt **Kavitetsmodel**, og skriv planets mål og portens placering. Kavitetsmodellen viser planets resonanser:

$$f_{mn} = \frac{c_0}{2\sqrt{\varepsilon_r}}\sqrt{\left(\frac ma\right)^2 + \left(\frac nb\right)^2}$$

**Trin 5.** Læs grafen $|Z(f)|$ med $Z_{target}$ som vandret linje, og tabellen med antiresonanstoppe og frekvensbånd, hvor målet overskrides. Tilføj eller flyt banker, til kurven ligger under målet.

> **BEMÆRK:** I kavitetsmodellen sidder alle kondensatorer ved observationsporten. Spredningsinduktansen til kondensatorer, der står længere væk, skal lægges i L_mount.

#### Eksempel på brug: forsyningsnet til en FPGA-kerne

**Opgave.** En 1,0 V-kerne må højst have 3 % ripple ved et lastspring på 5 A.

**Resultat.** $Z_{target} = 1{,}0 \cdot 0{,}03 / 5$ = 6 mΩ (*håndregning*).

1. Skriv VRM'ens udgangsmodstand og -induktans.
2. Start med én bank bulk-kondensatorer og én bank 100 nF-keramik pr. forsyningsben. Skriv antal, C, ESR, ESL og monteringsinduktans.
3. Slå **Medtag plan-par** og **Kavitetsmodel** til, og skriv planets mål.
4. Læs tabellen over antiresonanstoppe og bånd, hvor $Z_{target}$ overskrides. Tilføj en bank med en anden værdi, flere parallelle kondensatorer eller lavere monteringsinduktans, indtil kurven ligger under linjen.

> **TIP:** Monteringsinduktansen er ofte større end kondensatorens egen ESL. To vias pr. pad og korte forbindelser til planet flytter SRF mere end et skift af kondensatorværdi.

<a id="s6-2"></a>
### 6.2 SMPS-effekttrin

Synkron buck, boost, inverterende buck-boost og flyback. L dimensioneres til CCM (ripple-forhold r ved værste Vin) eller DCM (faktor · L_krit), eller angives fast. For Vin min/nom/max beregnes tilstand (CCM/DCM), duty cycle med tab, I_L, ΔI, topstrøm, RMS for spole, kontakt, ensretter og kondensatorer, spændingsstress, ripple fra C, ESR og ESL, C_min/ESR_max/ESL_max og et tabsbudget. Flyback-omsætning kan beregnes ud fra D_max. Strømkurver vises for to perioder.

| Gruppe | Felter |
|---|---|
| Topologi | Konverter, Dimensionér L, Ripple r = ΔI/I_L, DCM-faktor, Fast L (0 = auto) |
| Spændinger og last | Vin min, Vin nominel, Vin max, \|Vout\|, Iout, Switchfrekvens |
| Halvledere og spole | R_DS(on) kontakt, R_DS(on) synkron, Synkron ensretning (boost/bb/flyback), Diode V_f, Spole-DCR, Skiftetid t_r = t_f, Flyback Np/Ns (0 = auto), Flyback D ved Vin min |
| Udgangskondensator | Cout, ESR, ESL, Mål ΔV (pk-pk) |

**Trin 1.** Vælg **Konverter** og skriv spændinger, strøm og switchfrekvens.
**Trin 2.** Vælg hvordan $L$ dimensioneres: CCM med ripple-forhold $r$, DCM med en faktor gange $L_{krit}$, eller fast $L$.
**Trin 3.** Skriv halvleder- og spoledata for tabsbudgettet.
**Trin 4.** Skriv udgangskondensatoren og den tilladte ripple.
**Trin 5.** Læs tabellen for $V_{in}$ min/nom/max og strømkurverne.

$$\text{Buck: } D = \frac{V_{out}}{V_{in}},\ \Delta I_L = \frac{(V_{in} - V_{out})D}{f_{sw}L} \qquad \text{Boost: } D = 1 - \frac{V_{in}}{V_{out}}$$
$$\text{Buck-boost: } D = \frac{|V_{out}|}{V_{in} + |V_{out}|} \qquad \text{Flyback: } \frac{V_{out}}{V_{in}} = \frac{N_s}{N_p}\frac{D}{1-D}$$
$$\Delta V \approx \frac{\Delta I}{8f_{sw}C} + \Delta I\cdot\text{ESR} + \text{ESL}\frac{di}{dt}$$

> **BEMÆRK:** Ved den laveste last kan en buck gå i DCM, hvilket ændrer både duty cycle og overføringsfunktion. Se kolonnen *Tilstand* for hver $V_{in}$.

#### Eksempel på brug: buck fra 12 V til 3,3 V

**Opgave.** Synkron buck, 12 V til 3,3 V, 3 A, 500 kHz, ripple-forhold r = 0,3.

**Resultat (håndregning, tabsfri).** D = 0,275, $\Delta I_L$ = 0,9 A og L = 5,32 µH; vælg 5,6 µH eller lad programmet dimensionere. Med 2 × 22 µF er rippelbidraget fra C ca. 5,1 mV top-top, hvortil kommer ESR- og ESL-bidraget. Programmet regner det hele for $V_{in}$ min/nom/max, inklusive duty cycle med tab, RMS-strømme for spole, kontakt og kondensatorer og et samlet tabsbudget.

**Vurdering.** Kig efter kolonnen *Tilstand*: Går converteren i DCM ved den laveste last, ændres både duty cycle og overføringsfunktion, hvilket påvirker kompensationen.

<a id="s6-3"></a>
### 6.3 Kompensation

Spændingsstyret PWM (voltage mode) eller peak current mode med Type II eller Type III (K-faktor, Venable). Plant-modeller: eksakt gennemsnitsmodel for buck, kanonisk model med højreplan-nul for boost/buck-boost/flyback i CCM og reduceret orden i DCM. Komponenterne kan afrundes til E-serie, og sløjfens f_c, fasemargin og forstærkningsmargin aflæses af den faktiske kurve.

| Gruppe | Felter |
|---|---|
| Styring (Etape 16) | Kontrolmetode (voltage mode / peak current mode), PWM-rampe V_ramp (voltage mode), Strømmåling R_i [V/A], Slope compensation (automatisk efter Q_p-mål / fast rampe-amplitude), Største Q_p ved f_sw/2, Rampe-amplitude pr. periode |
| Fejlforstærker | Kompensator (Type II/III), Referencespænding, R1 (top i deler), Krydsning f_c (0 = auto), Ønsket fasemargin, Afrund til E-serie, E-serie for C |

**Trin 1.** Effekttrinnet hentes fra fanen SMPS-effekttrin.
**Trin 2.** Vælg Type II eller Type III, og skriv rampe, reference og $R_1$.
**Trin 3.** Skriv $f_c$ (eller 0 for automatisk) og ønsket fasemargin.

$$\varphi_{boost} = PM_{ønsket} - 90^\circ - \angle G_{plant}(f_c) \qquad K_{II} = \tan\left(\frac{\varphi_{boost}}{2} + 45^\circ\right) \qquad K_{III} = \tan^2\left(\frac{\varphi_{boost}}{4} + 45^\circ\right)$$

I Type II placeres nulpunktet ved $f_c/K$ og polen ved $f_cK$. I Type III placeres et dobbelt nulpunkt ved $f_c/\sqrt K$ og en dobbelt pol ved $f_c\sqrt K$. Type II giver op til 90° fasehævning (én dominerende pol, fx DCM); Type III giver op til 180° og er nødvendig for en buck i CCM med LC-dobbeltpol.

**Trin 4.** Slå **Afrund til E-serie** til og læs $f_c$, fasemargin og forstærkningsmargin af den faktiske sløjfekurve med de afrundede værdier.

> **ADVARSEL:** Hold $f_c$ under en femtedel af $f_{sw}$ og, for boost og flyback, under en tredjedel af højreplan-nullet. Højreplan-nullet kan ikke kompenseres væk.

**Peak current mode (Etape 16).** Vælg *Peak current mode* under **Styring**. Modellen er Ridleys: modulatoren $F_m = 1/((S_n+S_e)T_s)$, strømsløjfen med samplingsfunktionen $H_e(s)$ og fremkoblingerne $k_f$ og $k_r$. Overføringen fra fejlforstærkerens udgang $v_c$ til $v_o$ regnes eksakt (2×2-ligningssystem) i stedet for med den forenklede enkeltpolsmodel, så både den lavfrekvente pol og dobbeltpolen ved $f_{sw}/2$ kommer med.

$$S_n = \frac{R_i V_{on}}{L} \qquad m_c = 1 + \frac{S_e}{S_n} \qquad Q_p = \frac{1}{\pi\,(m_c D' - 0{,}5)} \qquad H_e(s) = 1 + \frac{s}{\omega_n Q_z} + \frac{s^2}{\omega_n^2},\ \omega_n = \pi f_{sw},\ Q_z = -\frac{2}{\pi}$$

$V_{on}$ er $V_{in}-V_{out}$ for buck og $V_{in}$ for de øvrige. Flyback regnes primærhenført. Med *Automatisk* vælges den mindste rampe $S_e$, der holder $Q_p$ under målet ved alle tre $V_{in}$; ellers skrives rampens amplitude pr. periode. Resultatet viser $S_e$, $m_c$ og $Q_p$ ved Vin min/nom/max og om $m_cD' > 0{,}5$ (ellers subharmonisk svingning ved $D > 0{,}5$). Current mode kræver CCM ved Vin nom. Worst-case-rækkerne tager også $R_i$ med. C-headeren får `EE_SMPS_RI_V_PER_A`, `EE_SMPS_SLOPE_V_PER_S` og `EE_SMPS_VC_FULL_LOAD_V`.

> **TIP:** Current mode gør effekttrinnet til en førsteordens plant op til ca. $f_{sw}/10$, så Type II er normalt nok. Kontrollér med controllerens datablad, om den har intern slope compensation, og træk den fra.

**Send til Modul 4.** Knappen *Send til Modul 4 (ledningsbåren EMI)* i fanen SMPS-effekttrin sender bølgeform, $f_{sw}$, duty cycle, dal- og topstrøm, $V_{in}$ min, $P_{out}$ og virkningsgrad (driftspunktet ved Vin min) til fanen *Ledningsbåren EMI* i Modul 4.

#### Eksempel på brug: Type III til en buck i CCM

En buck i CCM har en LC-dobbeltpol, der drejer fasen 180°, så den kræver Type III. Ønsker du 60° fasehævning, bliver $K_{III} = \tan^2(60°/4 + 45°)$ = 3 (*håndregning*): Det dobbelte nulpunkt placeres ved $f_c/\sqrt3$ og den dobbelte pol ved $f_c\sqrt3$. Sæt $f_c$ til højst en femtedel af switchfrekvensen (100 kHz ved 500 kHz), slå **Afrund til E-serie** til, og læs den faktiske fasemargin og forstærkningsmargin af sløjfekurven med de afrundede komponenter.

<a id="s6-4"></a>
### 6.4 RC-snubber

L_p og C_p fra to målinger (f0 og f1 med kendt C_add) eller direkte. R_s = k_R · Z0, C_s = k_C · C_p, tab C_s·V²·f_sw, dæmpning fra polerne og en tidssimulering med og uden snubber.

**Trin 1.** Vælg **Metode**: mål ringefrekvensen $f_0$ uden og $f_1$ med en kendt ekstra kondensator $C_{add}$, eller skriv $L_p$ og $C_p$ direkte.

$$C_p = \frac{C_{add}}{(f_0/f_1)^2 - 1},\qquad L_p = \frac{1}{(2\pi f_0)^2C_p}$$

**Trin 2.** Skriv den omskiftede spænding, switchfrekvensen og faktorerne $k_R$ og $k_C$.

$$Z_0 = \sqrt{L_p/C_p},\quad R_s = k_RZ_0,\quad C_s = k_CC_p,\quad P = C_sV^2f_{sw}$$

**Trin 3.** Læs dæmpningen og sammenlign tidssimuleringen med og uden snubber.

#### Eksempel på brug: snubber ud fra to målinger

**Opgave.** Switchknuden ringer ved 100 MHz. Med en ekstra kondensator på 100 pF falder ringningen til 50 MHz. Bussen er 48 V, og switchfrekvensen 200 kHz.

**Resultat (håndregning med programmets formler).** $C_p$ = 33,3 pF og $L_p$ = 76,0 nH, så $Z_0$ = 47,7 Ω. Med $k_R$ = 1 og $k_C$ = 3 bliver snubberen ca. 47 Ω og 100 pF, og tabet er $C_sV^2f_{sw}$ = 46 mW. Sammenlign tidssimuleringen med og uden snubber, og vælg en modstand, der tåler tabet med margin.

<a id="s6-5"></a>
### 6.5 Termik

T_J = T_A + P(R_θJC + R_θCS + R_θSA), krævet køleplade og maks. effekt. Pulserende last med 4-leds Foster-netværk (eksakt stationær topværdi for pulstog), Z_th-kurver for D = 0–0,5 og T_J(t).

| Gruppe | Felter |
|---|---|
| Kontinuert last | Effekttab P, Omgivelse T_A, T_J,max, R_θJC, R_θCS (interface), R_θSA (køleplade) |
| Transient: Foster-netværk J-C | Fire led med R og τ, Køleplade τ_SA |
| Pulserende last | Pulseffekt P_pk, Pulsbredde t_p, Periode T |

**Trin 1.** Udfyld den kontinuerte last og læs $T_J$, krævet køleplade og største effekt.
**Trin 2.** Aflæs fire Foster-led fra databladets $Z_{th}$-kurve. Netværket består af de fire J-C-led (deres R normaliseres, så summen er $R_{\theta JC}$), $R_{\theta CS}$ som ren modstand og kølepladen med tidskonstanten $\tau_{SA}$.
**Trin 3.** Skriv pulsen og læs den stationære topværdi, $Z_{th}$-kurverne og $T_J(t)$.

$$Z_{th}(t) = \sum R_i\left(1 - e^{-t/\tau_i}\right) \qquad \Delta T_{J,pk} = P_{pk}\sum R_i\frac{1 - e^{-t_p/\tau_i}}{1 - e^{-T/\tau_i}}$$

> **BEMÆRK:** At lægge Foster-led i serie er en tilnærmelse, fordi et Foster-netværk ikke har fysiske knuder. Den er god, når kølepladens tidskonstant er meget længere end komponentens, hvilket næsten altid gælder.

#### Eksempel på brug: pulserende last på en MOSFET

Aflæs fire Foster-led fra MOSFET'ens $Z_{th}$-kurve i databladet, skriv pulseffekt, pulsbredde og periode, og læs den stationære topværdi af $T_J$. Sammenlign med den kontinuerte beregning: Ved korte pulser med lav duty cycle er topværdien langt under $T_A + P_{pk}R_{\theta JA}$, og det er netop her, den transiente model sparer en overdimensioneret køleplade.

<a id="s6-6"></a>
### 6.6 Eksport

SPICE-netliste med PDN-netværket (I-kilde, V(pdn) = Z) og kompensatoren med ideel fejlforstærker. BOM med spole, C_out, kompensations- og snubberkomponenter (R3xx/C3xx). C-header med `EE_PDN_*`, `EE_SMPS_*` og `EE_THERM_*`.

<a id="s6-7"></a>
### 6.7 Nøjagtighed og verifikation

| Kontrol | Resultat |
|---|---|
| PDN-netværk (4 banker, VRM, plan) ved 6 frekvenser | identisk med motoren (7 betydende cifre) |
| Type III-kompensator Zf/Zin | 56,443 mod 56,444 V/V ved 100 Hz, ens ved alle frekvenser |
| Buck Gvd (gennemsnitsmodel) | identisk i amplitude og fase |
| Boost Gvd mod storsignal-gennemsnitsmodel (B-kilder) | fase inden for 0,1°, amplitude inden for 0,8 % (kanonisk model ser bort fra DCR i DC-forstærkningen) |
| RC-snubber oversving | 65,86 V i ngspice mod 65,86 V i motoren (37,2 %) |
| Kavitetsmodel, konvergens | 0,2 % ændring ved 5,6 gange flere modes, går mod 1/(jωC) ved lave frekvenser |

---

<a id="kap7"></a>
## 7. Modul 4: EMC, EMI & ESD

**Formål.** Førsteordens EMC-estimater tidligt i forløbet, så designvalg kan sammenlignes, og ESD-beskyttelse kan dimensioneres.

**Under-faner:** *Knæfrekvens*, *Udstråling*, *Crosstalk*, *Skærmning*, *Ferritperle*, *CM-drossel*, *ESD* og *Ledningsbåren EMI* (Etape 16).

> **ADVARSEL:** Udstrålingsmodellerne erstatter ikke en måling i et akkrediteret EMC-laboratorium. Brug dem til at finde de største bidrag og til at vurdere margin, ikke til at erklære overensstemmelse.

<a id="s7-1"></a>
### 7.1 Knæfrekvens

f_knee = 0,5/t_r, båndbredde (0,35/t_r), kritisk længde og trapezspektrum med de to knæk (1/πτ og 1/πt_r) samt de enkelte harmoniske.

**Trin 1.** Skriv stigetid (10–90 %), klokfrekvens, duty cycle og amplitude.
**Trin 2.** Skriv $\varepsilon_{eff}$ og sporlængde.
**Trin 3.** Læs knæfrekvens, båndbredde, kritisk længde og spektret.

$$f_{knee} = \frac{0{,}5}{t_r} \qquad BW_{-3dB} \approx \frac{0{,}35}{t_r} \qquad l_{krit} \approx \frac{t_r}{6\,t_{pd}}$$
$$f_1 = \frac{1}{\pi\tau} \qquad f_2 = \frac{1}{\pi t_r} \qquad |c_n| = 2A\frac{\tau}{T}\left|\text{sinc}\frac{n\pi\tau}{T}\right|\left|\text{sinc}\frac{n\pi t_r}{T}\right|$$

Spektret er fladt op til første knæk, falder med 20 dB/dekade op til andet knæk og derefter med 40 dB/dekade. Et langsommere signal flytter andet knæk ned og sænker de høje harmoniske markant.

#### Eksempel på brug: hvor langt rækker en 1 ns-flanke?

En flanke på 1 ns har knæfrekvensen 500 MHz og −3 dB-båndbredden 350 MHz. Med 6,06 ps/mm (FR-4, $\varepsilon_{eff}$ ≈ 3,3) er den kritiske længde ca. 27,5 mm (*håndregning*): Længere baner skal behandles som transmissionslinjer med kontrolleret impedans og terminering. Spektret viser, at en langsommere flanke (fx en serie-modstand i driveren) sænker de høje harmoniske markant og dermed udstrålingen.

<a id="s7-2"></a>
### 7.2 Udstråling

Differential-mode-udstråling fra sløjfeareal (E = 263·10⁻¹⁶·f²·A·I/r) og common-mode fra kabel (antennelængde begrænset til λ/4). Kurven sammenlignes med CISPR 32 / FCC 15 klasse A og B, omregnet til den valgte måleafstand. Største tilladte CM-strøm og værste margin vises.

| Gruppe | Felter |
|---|---|
| Kilde (trapezstrøm) | Strømamplitude I, Grundfrekvens, Duty cycle, Stigetid t_r |
| Differential mode (sløjfe) | Sløjfeareal |
| Common mode (kabel) | Kabellængde, Jordinduktans L_gnd, Antenneimpedans |
| Grænseværdi | Standard (CISPR 32 / FCC 15), Klasse (A/B), Måleafstand, f min, f max |

$$E_{DM} = 263\cdot10^{-16}\frac{f^2AI}{r}\ \text{V/m} \qquad E_{CM} = 1{,}257\cdot10^{-6}\frac{fLI_{CM}}{r}\quad (L \le \lambda/4)$$

**Trin 1.** Beskriv kilden som en trapezstrøm.
**Trin 2.** Skriv sløjfeareal og kabellængde.
**Trin 3.** Vælg standard, klasse og måleafstand (omregning med $20\log(r_1/r_2)$).
**Trin 4.** Læs værste margin og største tilladte CM-strøm.

> **TIP:** Klasse B ligger ca. 10 dB under klasse A. Er den største tilladte CM-strøm få µA, så planlæg filtrering eller skærmning af kablerne fra starten.

#### Eksempel på brug: tidlig EMC-vurdering af en clock-sløjfe

Beskriv clock-strømmen som en trapez (amplitude, frekvens, duty og stigetid), skriv sløjfearealet mellem signal og retur og længden på det længste kabel, og vælg CISPR 32 klasse B ved 3 m. Programmet viser, om DM- eller CM-bidraget dominerer, og den største tilladte CM-strøm i kablet. Er den kun få µA, så planlæg filtrering eller skærmning af kablerne fra starten. Kontrol: Otts DM-eksempel giver 44,9 dBµV/m (Ott: ca. 45).

<a id="s7-3"></a>
### 7.3 Crosstalk

NEXT og FEXT for koblet microstrip/stripline ud fra Lm/L og Cm/C (fra Modul 2's even/odd-impedanser). Kurve over afstand/bredde fra 0,25 til 6.

**Trin 1.** Vælg struktur og skriv banebredde W, gap S, H, H2, kobbertykkelse og $\varepsilon_r$.
**Trin 2.** Skriv parallel længde, aggressor-sving og stigetid.
**Trin 3.** Læs NEXT, FEXT og kurven.

$$K_b = \frac14\left(\frac{L_m}{L} + \frac{C_m}{C}\right) \qquad \text{FEXT} = \frac12\left(\frac{C_m}{C} - \frac{L_m}{L}\right)\frac{l\,t_{pd}}{t_r}$$

NEXT mættes ved en vis længde; FEXT vokser med længden og er nul i en homogen stripline. Gruppen *20H-reglen* viser planafstanden H til sammenligning.

<a id="s7-4"></a>
### 7.4 Skærmning

Schelkunoff (absorption, refleksion, multirefleksion) for kobber, aluminium, stål, mu-metal og flere materialer, i nærfelt (E/H) og fjernfelt. Åbninger (slidser og hulmønstre) kombineres med pladen.

**Trin 1.** Vælg materiale (eller skriv σ relativ til Cu og $\mu_r$) og pladetykkelse.
**Trin 2.** Vælg bølgetype (E-felt, H-felt eller fjernfelt) og kildeafstand.
**Trin 3.** Skriv største åbning og eventuel dybde (skorsten).
**Trin 4.** Læs SE for pladen, for åbningerne og samlet.

$$SE = A + R + B \qquad A = 8{,}686\frac t\delta\ \text{dB} \qquad R_{fjern} = 168 - 10\log_{10}\frac{\mu_rf}{\sigma_r}\ \text{dB} \qquad SE_{slids} \approx 20\log_{10}\frac{\lambda}{2l}$$

Et mønster af $n$ huller forværrer det med $10\log_{10}n$.

> **BEMÆRK:** Magnetiske nærfelter ved lave frekvenser er svære at skærme, fordi refleksionen er lille. Her hjælper kun tykt materiale med høj $\mu_r$ eller at mindske sløjfearealet.

#### Eksempel på brug: ventilationsslids i en skærmkasse

En slids på 30 mm giver ved 1 GHz kun ca. 14 dB skærmning ($20\log_{10}(\lambda/2l)$, *håndregning*), uanset hvor tyk pladen er. Et hulmønster med mange små huller er bedre, men programmet trækker $10\log_{10}n$ fra: 100 huller koster 20 dB i forhold til ét hul af samme størrelse. Kontrol af pladen: 1 mm kobber ved 1 MHz giver R = 108,1 dB og A = 131,4 dB.

<a id="s7-5"></a>
### 7.5 Ferritperle

RLC-model fittet til Z_max, f_peak og Z ved 100 MHz. Impedansfald ved DC-bias, indsætningstab med kilde- og lastimpedans, LC-resonans med shunt-kondensatoren (Q og resonanstop) og tab i R_dc.

**Trin 1.** Skriv databladets |Z| @ 100 MHz, |Z| maksimum, frekvens for maksimum, R_dc, mærkestrøm og strømmen, hvor L halveres.
**Trin 2.** Skriv DC-strøm, shunt-C efter perlen (med ESR og ESL) og kilde- og lastimpedans.
**Trin 3.** Læs indsætningstab, resonanstop og tab.

> **ADVARSEL:** En ferritperle og en kondensator danner et LC-filter, som kan forstærke støj ved resonansen. Tilføj dæmpning (fx en serie-R eller en elektrolyt med ESR), hvis toppen er stor.

#### Eksempel på brug: ferritperle foran en ADC-forsyning

Skriv perlens databladsværdier og DC-strømmen, og læg kondensatoren efter perlen ind med ESR og ESL. Kig på resonanstoppen: Har LC-kredsen en top på flere dB ved en frekvens, hvor der er støj, så tilføj dæmpning (en lille serie-R eller en elektrolyt med passende ESR). Husk, at perlens impedans falder kraftigt med DC-strømmen; den værdi, databladet angiver, gælder uden bias.

<a id="s7-6"></a>
### 7.6 CM-drossel

CM-induktans, SRF, lækinduktans som DM-filter og om kernen mættes ved DM-strøm.

**Trin 1.** Skriv $A_L$, kernetværsnit $A_e$, $B_{sat}$, $L_{læk}/L$ (typisk 0,5–2 %), viklingskapacitans og kernetab.
**Trin 2.** Skriv CM- og DM-strøm samt kilde- og lastimpedans.
**Trin 3.** Læs CM-dæmpning, SRF, DM-filtervirkning og mætningskontrol.

<a id="s7-7"></a>
### 7.7 ESD

IEC 61000-4-2-strøm (Heidler-funktion, niveau 1–4, kontakt/luft) gennem TVS-diode med dynamisk modstand og ledningsinduktans, spor og IC-pin. Spænding og strøm over tid, energi i TVS og IC, og om pin-spændingen holder sig under maks. Gnistgabberegning med feltforstærkning.

| Gruppe | Felter |
|---|---|
| IEC 61000-4-2 | Udladning (kontakt/luft), Niveau, Testspænding, Simuleringstid, C_A ved stik |
| TVS-diode | Med TVS ved stikket, Bidirektionel, Knæspænding V_BR, R_dyn (dynamisk), Kapacitans C_TVS, L forbindelse, R forbindelse |
| Spor og IC | Spor-induktans L_trace, Seriemodstand R_s, Benkapacitans C_pin |
| IC | Klampens modstand, Abs. maks. på benet |
| PCB-gnistgab | Gab, Højde over havet, Feltforstærkning η, Driftsspænding (top), Sikkerhedsfaktor, Ønsket tændspænding |

**Trin 1.** Vælg udladning og niveau (2, 4, 6 og 8 kV kontakt; 2, 4, 8 og 15 kV luft).
**Trin 2.** Beskriv TVS-dioden, sporet og IC-pinnen.
**Trin 3.** Læs kurverne for spænding og strøm, energien i TVS og IC, og om pin-spændingen holder.
**Trin 4.** Dimensionér eventuelt et PCB-gnistgab.

> **TIP:** Hold TVS-dioden tæt på stikket, så ledningsinduktansen er lille: 1 nH giver 30 V ved 30 A/ns.

#### Eksempel på brug: ESD-beskyttelse af et USB-stik

Vælg kontaktudladning, niveau 4 (8 kV), slå **Med TVS ved stikket** til, og skriv TVS-diodens knæspænding, dynamiske modstand, kapacitans og ledningsinduktans. Skriv sporets induktans, en eventuel seriemodstand og IC'ens absolutte maksimum. Læs pin-spændingen over tid og energien i TVS og IC.

Hold TVS-dioden tæt på stikket: 1 nH ledningsinduktans giver 30 V ved 30 A/ns. En seriemodstand på få ohm mellem TVS og IC sænker pin-strømmen markant. Kontrol: 4 kV kontaktudladning giver 29,84 A top og stigetid 0,81 ns (standarden: 30 A, 0,8 ns ± 25 %).

<a id="s7-8"></a>
### 7.8 Ledningsbåren EMI (Etape 16)

Differential-mode-støjen fra en switch-mode-konverters indgangsstrøm ved LISN (CISPR 16, 50 µH ∥ 50 Ω) i 150 kHz–30 MHz, sammenlignet med CISPR 32 klasse A eller B (QP og AV). Programmet dimensionerer et L- eller pi-indgangsfilter med parallel R_d-C_d-dæmpning og kontrollerer stabiliteten mod konverterens negative indgangsimpedans (Middlebrook).

| Gruppe | Felter |
|---|---|
| Støjkilde | Bølgeform (pulserende: buck, flyback, buck-boost / kontinuert: boost), f_sw, Duty cycle D, Faldandel D2, I_dal, I_top, Stige-/faldtid t_r |
| Indgangskondensator | C_in (effektiv ved DC-bias), ESR, ESL |
| DM-filter | Filter (intet / L / pi), Find mindste L_f automatisk, L_f, L_f DCR, C_f (linjeside) med ESR og ESL, Dæmpning R_d + C_d, Optimal dæmpning (Erickson), n = C_d/C_in, R_d, C_d |
| Krav | Grænse (CISPR 32 klasse A/B), Margin til AV-grænse |
| Stabilitet (Middlebrook) | V_in min, P_out, Virkningsgrad η, Krævet margin |

**Trin 1.** Udfyld støjkilden, eller tryk *Send til Modul 4* i Modul 3's SMPS-effekttrin.
**Trin 2.** Skriv indgangskondensatorens effektive værdi, ESR og ESL.
**Trin 3.** Vælg filtertype og slå *Find mindste L_f automatisk* til.
**Trin 4.** Læs niveau og margin pr. harmonisk, den fundne L_f, dæmpningen og Middlebrook-marginen.

Strømmen er stykkevis lineær, så Fourier-koefficienterne regnes eksakt (også stige- og faldtider). Støjen deles mellem $C_{in}$ (med ESR/ESL) og filteret, og spændingen over én LISN er $V = I_{LISN}\,Z_{LISN}$ med DM-sløjfen $2Z_{LISN}$. Automatisk $L_f$ findes ved et logaritmisk sweep fra 1 nH til 10 mH og bisektion. Erickson-dæmpningen:

$$R_0 = \sqrt{L_f/C_{in}} \qquad R_d = R_0\sqrt{\frac{(2+n)(4+3n)}{2n^2(4+n)}} \qquad |Z_o|_{max} = R_0\frac{\sqrt{2(2+n)}}{n} \qquad |Z_{in}| = \frac{V_{in}^2\,\eta}{P}$$

Middlebrook-marginen er $20\log(|Z_{in}|/|Z_o|_{max})$ med en ideel kilde (0 Ω) som værste tilfælde. Grafen viser harmoniske uden og med filter mod QP- og AV-grænsen og filterets $|Z_o|$ mod $|Z_{in}|$. Worst-case-rækkerne varierer $L_f$, $C_{in}$, $C_f$, $C_d$ og $R_d$ med de fælles tolerancer.

> **BEMÆRK:** Kun DM-støj. CM-støj kommer fra $dv/dt$ over kølepladens og transformatorens kapacitans og kræver en CM-drossel (se [7.6](#s7-6)) og Y-kondensatorer. Modellen tæller hver harmonisk for sig; en rigtig QP-detektor med 9 kHz båndbredde kan summere flere harmoniske ved høje frekvenser.

> **TIP:** Et rent L-filter kræver ofte flere mH. Et pi-filter med en lille $C_f$ på linjesiden giver samme dæmpning med få µH.

<a id="s7-9"></a>
### 7.9 Eksport

SPICE-netliste med ESD-netværket (PWL-kilde, TVS som B-kilde), perlefilteret (.ac) og, fra Etape 16, DM-filteret med LISN (Del 3). BOM med R4xx/C4xx/L4xx/D4xx/FB4xx (filteret: L410, C410–C412, R410). C-header med `EE_EMC_*`, `EE_XTALK_*`, `EE_SHIELD_SE_DB`, `EE_ESD_*` og `EE_EMI_*`.

<a id="s7-10"></a>
### 7.10 Nøjagtighed og verifikation

| Kontrol | Resultat |
|---|---|
| ESD-kilde, 4 kV kontakt | 29,84 A top, 16,07 A ved 30 ns, 8,07 A ved 60 ns, stigetid 0,81 ns (standarden: 30/16/8 A, 0,8 ns ±25 %) |
| ESD-netværk mod ngspice (eksporteret netliste) | pin-top 17,90 mod 17,904 V; TVS-spænding 54,53 mod 54,495 V; TVS-strøm 25,35 mod 25,35 A; pin ved 30 ns 12,524 mod 12,524 V |
| Perlefilter mod ngspice (.ac) | −53,634 mod −53,634 dB |
| Skærmning, 1 mm Cu ved 1 MHz | R = 108,1 dB, A = 131,4 dB (teori 108 og 131,4 dB) |
| DM-udstråling, Otts eksempel | 44,9 dBµV/m (Ott: ca. 45) |

---

<a id="kap8"></a>
## 8. Modul 5: High Voltage & Isolation

**Formål.** Planlægge creepage og clearance, vurdere fræsede slidser og regne gennemslagsspænding i gasser.

**Under-faner:** *Creepage & clearance*, *Slids / fræsning* og *Paschen*.

> **ADVARSEL:** Læs forbeholdet i [16.1](#s16-1), før tallene fra dette modul bruges i et produkt.

<a id="s8-1"></a>
### 8.1 Creepage & clearance

IEC 62368-1 (efter IEC 60664-1 tabel F.1, F.2 og F.4), IEC 60601-1 (MOOP efter 60664-1, MOPP efter tabel 12, 13, 14 og 15), IEC 61010-1 og IPC-2221B tabel 6-1 (B1–B4, A5–A7). Isolationsklasse funktionel, basis, supplerende og forstærket. Overspændingskategori, forureningsgrad, materialegruppe ud fra CTI, højdekorrektion (60664-1 tabel A.2 / 60601-1 tabel 8) og om afstanden ligger på printet. Resultatet viser grundlaget trin for trin og en kurve over krav mod spænding.

| Gruppe | Felter |
|---|---|
| Standard og isolation | Standard, Isolationsgrad, Beskyttelse (MOOP/MOPP), IPC-kategori |
| Spændinger | U_rms (arbejds), Sinus/DC: U_peak = √2·U_rms, U_peak (arbejds), Kredsen er net-forbundet, Net fase-nul (rms), Transient (0 = auto) |
| Miljø og materiale | Overspændingskategori, Forureningsgrad, CTI (FR-4 typisk 175), Printplade (F.4 printkolonner, PD1/PD2), Højde (≤ 5000 m) |

**Trin 1.** Vælg standard og isolationsgrad (funktionel, basis, supplerende eller forstærket; forstærket kræver dobbelt afstand i forhold til basis).
**Trin 2.** Skriv arbejdsspændingen. Er kredsen net-forbundet, så skriv nettets fase-nul-spænding; transienten bestemmes da af overspændingskategorien.
**Trin 3.** Vælg forureningsgrad og CTI. Materialegruppen følger af CTI: gruppe I ≥ 600, II 400–599, IIIa 175–399 og IIIb 100–174.
**Trin 4.** Angiv om afstanden ligger på printet, og skriv højden over havet. Over 2000 m korrigeres clearance med en højdefaktor.
**Trin 5.** Læs krav til creepage og clearance med grundlaget trin for trin (hvilken tabel og række der er brugt) og kurven over krav mod spænding.

Eksempel: IEC 60601-1, 2 MOPP ved 250 V giver creepage 8 mm og clearance 5 mm; højdefaktoren er 1,14 ved 4000 m.

> **BEMÆRK:** Creepage kan aldrig være mindre end clearance. Programmet hæver selv creepage til clearance, hvis tabellen giver en mindre værdi.

#### Eksempel på brug: netforsynet IT-udstyr og medicinsk udstyr

**Opgave 1.** En netforsyning til IT-udstyr (230 V, overspændingskategori II) skal have forstærket isolation mellem net og SELV efter IEC 62368-1.

**Resultat (programmet).** Clearance 3,0 mm. Programmet viser grundlaget trin for trin (tabel og række) og creepage ud fra forureningsgrad og CTI.

**Opgave 2.** Medicinsk udstyr efter IEC 60601-1, 2 MOPP ved 250 V.

**Resultat (programmet).** Creepage 8 mm og clearance 5 mm. Skal udstyret bruges op til 4000 m, ganges clearance med højdefaktoren 1,14 (IEC 61010-1 ved 5000 m: 1,48).

> **ADVARSEL:** Kontrollér altid tallene mod den købte standard (se [16.1](#s16-1)), og læg 10–20 % margin til for produktionstolerancer.

<a id="s8-2"></a>
### 8.2 Slids / fræsning

Om en fræset slids eller rille tæller med i creepage (X-værdi 0,25/1,0/1,5 mm efter forureningsgrad), og hvor langt slidsen skal forlænges forbi kobberet for at nå kravet. Kravene kan hentes fra fanen creepage & clearance.

**Trin 1.** Slå **Brug krav fra Creepage & clearance** til, eller skriv krævet krybestrækning og luftafstand.
**Trin 2.** Skriv lederafstand $d$, parallel længde $L_c$, printtykkelse og fræserbredde $w$.
**Trin 3.** Læs om slidsen tæller med, og den nødvendige forlængelse $e$.

Slidser smallere end X-værdien tæller ikke: 0,25 mm ved forureningsgrad 1, 1,0 mm ved forureningsgrad 2 og 1,5 mm ved forureningsgrad 3.

#### Eksempel på brug: slids under en optokobler

Kan printet ikke rumme den krævede krybestrækning under en optokobler, så slå **Brug krav fra Creepage & clearance** til, skriv lederafstand, parallel længde, printtykkelse og fræserbredde, og læs om slidsen tæller med, og hvor langt den skal forlænges forbi kobberet. Husk, at slidsen skal være bredere end X-værdien (1,0 mm ved forureningsgrad 2), ellers tæller den ikke. Programmets kontroleksempel giver forlængelsen e = 3,162 mm, kontrolleret i hånden.

<a id="s8-3"></a>
### 8.3 Paschen

Gennemslagsspænding for luft, N₂, SF₆, He, Ar, CO₂, H₂ og egen gas, ved tryk eller højde (ICAO-standardatmosfære op til 32 km). Paschen-minimum, og hvilket gab der giver en ønsket spænding.

$$V_b = \frac{B\,pd}{\ln(A\,pd) - \ln\bigl(\ln(1 + 1/\gamma)\bigr)}$$

**Trin 1.** Vælg gas, eller skriv egne konstanter A [1/(cm·Torr)], B [V/(cm·Torr)] og γ.
**Trin 2.** Angiv tryk direkte eller som højde.
**Trin 3.** Skriv elektrodeafstanden, og læs $V_b$ og Paschen-minimum (ca. 327 V for luft).
**Trin 4.** Skriv **Spænding at holde** for at få det gab, der kræves.

#### Eksempel på brug: højspænding i en drone eller et fly

Vælg luft og angiv tryk som højde. Ved stigende højde falder trykket, og gennemslagsspændingen for et givet gab falder tilsvarende, indtil Paschen-minimum (ca. 327 V for luft) nås. Under ca. 327 V kan luft ikke slå igennem, uanset gabet. Brug **Spænding at holde** til at finde det gab, der kræves i den største driftshøjde, og husk, at formlen er konservativt høj omkring 1 mm ved havniveau (5035 V mod målte ca. 4,5 kV).

<a id="s8-4"></a>
### 8.4 Eksport

C-header med `EE_ISO_*` og `EE_PASCHEN_VB_V`. Ingen SPICE eller BOM i dette modul.

<a id="s8-5"></a>
### 8.5 Nøjagtighed og verifikation

| Kontrol | Resultat |
|---|---|
| IEC 62368-1, forstærket, 230 V netdel, OVC II | clearance 3,0 mm |
| IEC 60601-1, 2 MOPP, 250 V | 5 / 8 mm, faktor 1,14 ved 4000 m |
| IEC 61010-1, 5000 m | højdefaktor 1,48 |
| Slids-eksempel | forlængelse e = 3,162 mm, kontrolleret i hånden |
| Paschen, luft, 1 mm, 1 atm | 5035 V (målte værdier er typisk ca. 4,5 kV; formlen er konservativt høj i dette område) |

> **ADVARSEL:** Tabellerne i Modul 5 er skrevet ind ud fra sekundære kilder og er ikke kontrolleret mod de købte standarder. Se [16.1](#s16-1).

---

<a id="kap9"></a>
## 9. Modul 6: RF, impedanstilpasning & link budget

**Formål.** Tilpasningsnetværk med indkøbbare komponenter, trådløst link budget og RF-kaskadeanalyse.

**Under-faner:** *Impedanstilpasning*, *Link budget* og *Kaskade (NF / IP3)*.

<a id="s9-1"></a>
### 9.1 Impedanstilpasning

L-, Pi- og T-netværk fra en kompleks kilde Z_S til en kompleks last Z_L (konjugeret tilpasning). L-netværket viser alle mulige løsninger (op til fire) og vælger automatisk den, der passer til lavpas eller højpas, eller den løsning du vælger. Pi og T dimensioneres ud fra et belastet Q over Q_min via en virtuel modstand. Komponenterne afrundes til den valgte E-serie, og afvigelsen vises. Frekvensrespons (transducer-forstærkning og |Γ|) for både ideelle og E-serie-værdier, med spole- og kondensator-Q, −3 dB-båndbredde, indsætningstab, returtab og VSWR. Smith-diagrammet viser vejen fra Z_L til Z_S* ved f0 og Z_in over frekvens.

| Gruppe | Felter |
|---|---|
| Kilde og last ved f0 | Frekvens f0, Kilde R_S, Kilde X_S, Last R_L, Last X_L, Smith-normering Z0 |
| Netværk | Topologi (L, Pi, T), Karakteristik (lavpas/højpas), L-løsning, Belastet Q (Pi/T) |
| Komponenter og sweep | E-serie for L og C, Spole-Q (0 = ideel), Kondensator-Q (0 = ideel), f min (0 = f0/4), f max (0 = 4·f0) |

**Trin 1.** Skriv $f_0$ og kilde- og lastimpedans som real- og imaginærdel.
**Trin 2.** Vælg topologi og karakteristik. For L-netværket er Q fastlagt af impedansforholdet:

$$Q = \sqrt{\frac{R_{høj}}{R_{lav}} - 1} \qquad X_{serie} = QR_{lav} \qquad X_{shunt} = \frac{R_{høj}}{Q}$$

Eksempel: 50 Ω til 200 Ω giver $Q = \sqrt3$ = 1,732, $X_{serie}$ = 86,60 Ω og en shunt-susceptans på 8,660 mS.

**Trin 3.** For Pi og T: vælg et belastet Q over $Q_{min}$. Båndbredden er ca. $f_0/Q$.
**Trin 4.** Vælg E-serie og komponent-Q. Læs transducer-forstærkning, $|\Gamma|$, båndbredde, indsætningstab, return loss og VSWR for ideelle og afrundede værdier.

$$\text{VSWR} = \frac{1 + |\Gamma|}{1 - |\Gamma|} \qquad RL = -20\log_{10}|\Gamma|$$

**Trin 5.** Følg vejen i Smith-diagrammet komponent for komponent.

#### Eksempel på brug: 50 Ω til 200 Ω og en chipantenne

**Opgave 1.** Tilpas en 50 Ω-kilde til en 200 Ω-last ved $f_0$.

**Resultat (programmet).** L-netværket har $Q = \sqrt3$ = 1,732, $X_{serie}$ = 86,60 Ω og shunt-susceptansen 8,660 mS. Vælg lavpas for at dæmpe harmoniske, eller højpas for at blokere DC.

**Opgave 2.** En chipantenne har målt impedans 30 − j15 Ω ved 2,44 GHz. Skriv real- og imaginærdel som last, vælg Pi med et belastet Q lidt over $Q_{min}$, og vælg E24-værdier med realistisk komponent-Q. Følg vejen i Smith-diagrammet, og sammenlign båndbredde, indsætningstab og VSWR for ideelle og afrundede værdier. Kontrollér altid resultatet med en netværksanalysator på det færdige print.

<a id="s9-2"></a>
### 9.2 Link budget

EIRP, fri-rums-dæmpning (Friis), log-afstandsmodel og to-stråle-model med overgangsafstand, øvrige tab, effekt ved modtageren, systemstøjtemperatur, støjgulv, SNR, Eb/N0, følsomhed, fade margin, maks. rækkevidde med krævet margin og 1. Fresnel-zone. Støjtallet kan hentes direkte fra kaskaden.

| Gruppe | Felter |
|---|---|
| Sender | Frekvens, Sendeeffekt P_tx, Kabel-/connectortab tx, Antenneforstærkning tx |
| Udbredelse | Model (fri rum, log-afstand, to-stråle), Afstand, Eksponent n, Antennehøjde tx/rx, Øvrige tab |
| Modtager | Antenneforstærkning rx, Kabel-/connectortab rx, Brug NF fra fanen Kaskade, Støjtal NF, Støjbåndbredde B, Antennetemperatur, Krævet SNR, Datarate (0 = ingen), Krævet fade margin |

$$\text{EIRP} = P_{tx} + G_{tx} - L_{kabel,tx} \qquad \text{FSPL} = 20\log_{10}\frac{4\pi d}{\lambda} \qquad PL(d) = PL(d_0) + 10n\log_{10}\frac{d}{d_0}$$
$$PL_{to\text{-}stråle} = 40\log_{10}d - 20\log_{10}(h_th_r)\ \text{over}\ d_c = \frac{4\pi h_th_r}{\lambda} \qquad N = -174\ \text{dBm/Hz} + 10\log_{10}B + NF$$
$$r_{Fresnel} = 17{,}32\sqrt{\frac{d_1d_2}{f\,d}}\ \text{m}\quad (d\ \text{i km},\ f\ \text{i GHz})$$

**Trin 1.** Udfyld senderen. **Trin 2.** Vælg udbredelsesmodel og afstand. **Trin 3.** Udfyld modtageren, eller slå **Brug NF fra fanen Kaskade** til. **Trin 4.** Læs modtaget effekt, støjgulv, SNR, Eb/N0, følsomhed, fade margin og største rækkevidde.

Eksempel: 2,44 GHz over 300 m giver FSPL = 89,74 dB; B = 1 MHz og NF = 6 dB giver støjgulv −107,98 dBm.

> **TIP:** Hold mindst 60 % af den første Fresnel-zone fri for forhindringer.

#### Eksempel på brug: Bluetooth-link over 300 m

**Opgave.** 2,44 GHz, sendeeffekt 0 dBm, antenner på 0 dBi, fri rum over 300 m, modtager med 1 MHz båndbredde og NF = 6 dB.

**Resultat.** FSPL = 89,74 dB, så modtaget effekt er −89,74 dBm. Støjgulvet er −107,98 dBm, og SNR bliver ca. 18,2 dB. Første Fresnel-zone har radius ca. 3,0 m på midten af strækningen (*håndregning*), så mindst ca. 1,8 m skal være fri for forhindringer (60 %).

**Vurdering.** Sammenlign med krævet SNR og fade margin. Vælg to-stråle-modellen, hvis antennerne står lavt over et plant underlag; den giver 40 dB/dekade over overgangsafstanden og dermed en væsentligt kortere rækkevidde.

<a id="s9-3"></a>
### 9.3 Kaskade (NF / IP3)

Op til 10 trin i en redigerbar tabel (G, NF, OIP3). Samlet forstærkning, støjtal (Friis), støjtemperatur, IIP3/OIP3, hvert trins andel af støj og intermodulation, MDS, følsomhed, SFDR og et niveaudiagram for en to-tone-test (signal, støj og IM3 efter hvert trin).

**Trin 1.** Udfyld tabellen *Kæde* med G, NF og OIP3 for hvert trin.
**Trin 2.** Skriv støjbåndbredde, krævet SNR, kildens støjtemperatur og niveauet pr. tone.
**Trin 3.** Læs resultaterne og niveaudiagrammet.

$$F = F_1 + \frac{F_2 - 1}{G_1} + \frac{F_3 - 1}{G_1G_2} + \dots \qquad \frac{1}{IIP3} = \frac{1}{IIP3_1} + \frac{G_1}{IIP3_2} + \frac{G_1G_2}{IIP3_3} + \dots$$
$$\text{MDS} = -174 + 10\log_{10}B + NF\ \text{dBm} \qquad \text{SFDR} = \tfrac23(IIP3 - \text{MDS})\ \text{dB}$$

Eksempel (filter, LNA, mixer, IF): NF = 3,769 dB og IIP3 = −0,88 dBm, kontrolleret i hånden med Friis' formler.

> **TIP:** Et passivt trin før LNA'en (filter, kabel) lægger sit tab direkte til støjtallet. Flyt LNA'en så tæt på antennen som muligt.

#### Eksempel på brug: LNA før eller efter filtret?

**Opgave.** En modtager har en LNA (G = 20 dB, NF = 1 dB) efterfulgt af en mixer (NF = 7 dB).

**Resultat (håndregning med Friis).** Samlet NF = 1,14 dB. Sættes et filter med 2 dB tab foran LNA'en, stiger NF til 3,14 dB: Tabet før første forstærker lægges direkte til. Tabellens kolonne med hvert trins andel af støjen viser det straks. Programmets kontroleksempel (filter, LNA, mixer, IF) giver NF = 3,769 dB og IIP3 = −0,88 dBm.

<a id="s9-4"></a>
### 9.4 Eksport

SPICE-netliste for tilpasningsnetværket med E-serie-værdier, komponenttab og kilde/last (.ac). BOM med L6xx/C6xx. C-header med `EE_RF_MATCH_*`, `EE_RF_LINK_*` og `EE_RF_CASC_*`.

<a id="s9-5"></a>
### 9.5 Nøjagtighed og verifikation

| Kontrol | Resultat |
|---|---|
| L-netværk 50 → 200 Ω (lærebogseksempel) | Q = 1,732 (= √3), X_serie = 86,60 Ω, B_shunt = 8,660 mS |
| Konjugeret tilpasning, T-netværk, Z_S = 50 + j25 Ω | Z_in = 50 − j25 Ω ved f0 |
| Eksporteret T-højpas-netliste mod ngspice (E24, tabsfri) | G_T ved 1 / 2 / 2,45 / 3 / 6 GHz: −31,160 / −5,290 / −0,068 / −1,936 / −1,042 dB, ens med motoren inden for 0,0001 dB |
| Eksporteret L-netværk med komponenttab mod ngspice ved f0 | −0,46004 dB mod motorens −0,46006 dB |
| FSPL, 2,44 GHz, 300 m | 89,74 dB (håndregnet 20·log10(4π·d/λ) = 89,74 dB) |
| Støjgulv, B = 1 MHz, NF = 6 dB | −107,98 dBm (−174 + 60 + 6) |
| Kaskadeeksempel (filter, LNA, mixer, IF) | NF 3,769 dB og IIP3 −0,88 dBm, kontrolleret i hånden med Friis' formler |

---

<a id="kap10"></a>
## 10. Modul 7: Mixed-signal / ADC-frontend

**Formål.** Dimensionere et ADC-system: hvor mange effektive bit der er tilbage, om driveren og RC-filteret når at falde til ro, hvor stor referencefejlen er, og hvad oversampling og dither kan give.

**Under-faner:** *ENOB-budget*, *Anti-aliasing & S/H*, *Referencedrift* og *Oversampling*.

<a id="s10-1"></a>
### 10.1 ENOB-budget

SNR fra kvantisering, aperture-jitter, termisk støj i driveren og DNL. SFDR fra INL eller fra databladet med knækfrekvens. SINAD og ENOB, både refereret til fuld skala og til signalniveauet. Sweep over indgangsfrekvens og jitter.

| Gruppe | Felter |
|---|---|
| ADC | Opløsning N [bit], Fuld skala V_FS (p-p), Samplerate f_s, INL (maks.), DNL (maks.), SFDR (datablad), SFDR-knæk f_k |
| Signal og støjkilder | Indgangsfrekvens f_in, Signalniveau, Clock-jitter t_j (RMS), Termisk støj (RMS), V_ref, Referencestøj (RMS) |
| Frekvensakse | f_min, f_max |

**Trin 1.** Skriv ADC'ens data fra databladet. **Trin 2.** Skriv indgangsfrekvens, signalniveau, jitter og støj. **Trin 3.** Læs hvert bidrag som SNR, samlet SINAD og ENOB, og se graferne over indgangsfrekvens og jitter.

$$SNR_q = 6{,}02N + 1{,}76\ \text{dB} \qquad SNR_j = -20\log_{10}(2\pi f_{in}t_j) \qquad SNR = -10\log_{10}\sum 10^{-SNR_i/10}$$
$$SINAD = -10\log_{10}\left(10^{-SNR/10} + 10^{-SFDR/10}\right) \qquad ENOB = \frac{SINAD - 1{,}76}{6{,}02}$$

> **BEMÆRK:** Jitter bliver hurtigt dominerende ved høje frekvenser. 1 ps rms jitter begrænser SNR til 64 dB ved 100 MHz, svarende til ca. 10,3 bit.

#### Eksempel på brug: jitter-budget for en hurtig ADC

Med 1 ps rms clock-jitter er SNR begrænset til 64,0 dB ved 100 MHz indgangsfrekvens, svarende til ca. 10,3 bit (*håndregning*). En 14-bit ADC kan altså ikke udnyttes ved den frekvens med den clock. Sweep-grafen over jitter viser, hvilken clock der skal til for at nå det ønskede ENOB.

<a id="s10-2"></a>
### 10.2 Anti-aliasing & S/H (S&H-indsvingning)

Driverens R_out, filteret R701/C701, kontaktens R_on og samplekondensatoren C_SH regnes som et eksakt topolet net. Tid til ½ LSB, største tilladte R701 for den givne t_acq og spændingsdykket ved kontaktens lukning.

| Gruppe | Felter |
|---|---|
| ADC og signal | Fuld skala V_FS (til LSB), Indgangsspænding V_in, Start V_SH0 (på C_SH), Acquisition-tid t_acq, Indsvingningskrav |
| Driver og RC-filter | Driverens R_out, R_filt (R701), C_filt (C701), E-serie |
| Sample/hold (datablad) | C_SH, R_switch (R_on) |

**Trin 1.** Skriv fuldskala og opløsning (indsvingningskravet er typisk ½ LSB).
**Trin 2.** Skriv driverens udgangsmodstand og filteret R701/C701.
**Trin 3.** Skriv $C_{SH}$ og $R_{on}$ fra ADC'ens datablad.
**Trin 4.** Læs tiden til ½ LSB, den største R701 for $t_{acq}$ og dykket ved lukning. Grafen viser spændingen på $C_{SH}$ over tid.

$$t_{settle} = \tau\ln\left(2^{N+1}\right)\ (\approx 11{,}8\tau\ \text{for 16 bit}) \qquad \Delta V \approx V\frac{C_{SH}}{C_{701} + C_{SH}}$$

> **TIP:** Tommelfingerreglen er $C_{701} \ge 20\,C_{SH}$, så dykket er lille, og R701 så lille, at $R_{701}C_{701}$ falder til ro i tide. R701 og C701 danner samtidig et anti-aliasing-filter.

**Anti-aliasing-krav → filterorden (Etape 12).** Gruppen nederst i fanen regner det tolerance-skema, et anti-aliasing-filter skal opfylde, og den nødvendige orden for alle fem approksimationer. Et signal ved $f_s - f_{max}$ foldes ned på $f_{max}$, så stopbåndet starter ved $f_{stop} = f_s - f_{max}$.

| Felt | Betydning |
|---|---|
| f_max (højeste signal) | Pasbåndskant |
| f_s (samplerate) | ADC'ens samplefrekvens |
| Kriterium | ½ LSB: $6{,}02(N+1)$ dB, støjgulv: $6{,}02N + 1{,}76$ dB eller egen værdi (N er opløsningen øverst i fanen) |
| Egen dæmpning | Bruges med kriteriet "Egen værdi" |
| Forstyrrerniveau | Den kraftigste komponent over $f_s - f_{max}$ i dBFS (0 dBFS er det sikre valg) |
| A_p ved f_max | Tilladt dæmpning i pasbåndet |

$$f_{stop} = f_s - f_{max} \qquad A_s = A_{kriterium} + L_{forstyrrer}\ [\text{dBFS}]$$

Tabellen viser orden, $f_c$ og dæmpningen ved $f_{stop}$; teksten under den viser også, hvad RC-filteret R701/C701 bidrager med ved $f_{stop}$. **Send valgt approksimation til Modul 1** (eller dobbeltklik) skifter til Modul 1, sætter filtertypen til lavpas, fylder tolerance-skemaet ($f_p = f_{max}$, $f_s = f_{stop}$, A_p, A_s) og overfører approksimation, orden og $f_c$ til designet.

| Eksempel | Programmet |
|---|---|
| 12 bit, f_s = 100 kHz, f_max = 20 kHz, ½ LSB, −20 dBFS | f_stop = 80 kHz, A_s = 58,3 dB; Butterworth 6, Chebyshev I 4, invers Chebyshev 4, elliptisk 4, Bessel > 10 |
| 16 bit (fanens standard), samme frekvenser | A_s = 82,4 dB; Butterworth 8, Chebyshev I 6, elliptisk 5 |

#### Eksempel på brug: RC-filter og anti-aliasing-krav til en 16-bit SAR-ADC

**Opgave 1 – indsvingning.** 16 bit, 4,096 V, R701 = 10 Ω og C701 = 1,5 nF.

**Resultat (programmet).** ½ LSB nås efter 183,5 ns (ngspice: fejl 31 µV = 0,25 LSB ved 183,5 ns og 0 ved $t_{acq}$ = 500 ns). Tommelfingerreglen er 11,8 tidskonstanter for 16 bit.

**Opgave 2 – anti-aliasing.** 12 bit, $f_s$ = 100 kHz, $f_{max}$ = 20 kHz, kriterium ½ LSB og en forstyrrer på −20 dBFS.

**Resultat (programmet).** $f_{stop}$ = 80 kHz og $A_s$ = 58,3 dB: Butterworth 6, Chebyshev I 4, invers Chebyshev 4, elliptisk 4 og Bessel over 10. Tryk **Send valgt approksimation til Modul 1** for at designe filtret med det samme. Med 16 bit bliver kravet 82,4 dB (Butterworth 8, Chebyshev I 6, elliptisk 5).

<a id="s10-3"></a>
### 10.3 Referencedrift

> **Etape 15:** *Brug fælles worst-case-indstillinger* er slået til som standard. Så kommer initial tolerance, TC og T_min/T_max fra de fælles indstillinger (reference: 1 %, 50 ppm/K), og felterne er gråtonede. Fjern fluebenet for at bruge databladets værdier; en præcisionsreference er ofte langt bedre end standarden. Se [2.4](#s2-4).

Initial tolerance, temperaturdrift, langtidsdrift, line/load-regulering og støj, både værste tilfælde og RSS, i ppm og LSB.

| Gruppe | Felter |
|---|---|
| Reference og ADC | V_ref, ADC-opløsning N [bit] |
| Fejlkilder (datablad) | Initial tolerance, Initialfejl kalibreres ud, TC [ppm/°C], T_min, T_max, T_kal (reference), Langtid [ppm/√kh], Driftstid, Termisk hysterese, PSRR (line regulation), Forsyningsændring ΔV_s |

**Trin 1.** Skriv referencens data. Slå **Initialfejl kalibreres ud** til, hvis du kalibrerer ved produktion.
**Trin 2.** Skriv temperaturområde, driftstid og forsyningsændring.
**Trin 3.** Læs hvert bidrag og summen.

$$E_{værst} = \sum|e_i| \qquad E_{RSS} = \sqrt{\sum e_i^2} \qquad 1\ \text{LSB} = \frac{10^6}{2^N}\ \text{ppm}\ (15{,}26\ \text{ppm ved 16 bit})$$

#### Eksempel på brug: hvor god skal referencen være?

En reference med 10 ppm/°C, brugt fra −40 °C til 85 °C og kalibreret ved 25 °C, driver op til 650 ppm. Ved 16 bit er 1 LSB 15,26 ppm, så temperaturdriften alene er 42,6 LSB (*håndregning*). Programmet lægger initialtolerance, langtidsdrift, hysterese og line regulation til, både værst og RSS. Er summen for stor, så vælg en reference med lavere TC eller kalibrér over temperatur.

<a id="s10-4"></a>
### 10.4 Oversampling

Ekstra bit, OSR og højreskift, ny datarate og den mindste dither-støj, der skal til.

**Trin 1.** Skriv fuldskala, samplerate og eksisterende støj (RMS). **Trin 2.** Skriv det ønskede antal ekstra bit. **Trin 3.** Læs OSR, antal bit der skal skiftes til højre efter summering, ny datarate, krævet samlet støj og den dither, der skal lægges til.

$$\Delta N = \tfrac12\log_2 OSR \qquad OSR = 4^{\Delta N} \qquad \sigma_{min} = \text{LSB}\sqrt{\frac{\ln\bigl(2^{w+1}/\pi\bigr)}{2\pi^2}}$$

Formlen kommer fra kravet om, at middelværdiens fejl skal være under ½ af den nye LSB ($w$ ekstra bit). Alternativt giver ligefordelt dither på 1 LSB top-top en eksakt middelværdi.

> **BEMÆRK:** Oversampling hjælper ikke på INL og andre systematiske fejl, kun på hvid støj og kvantisering.

#### Eksempel på brug: to ekstra bit ved oversampling

Skal en 12-bit ADC give 14 bit, kræver det OSR = $4^2$ = 16: Læg 16 samples sammen og skift 2 bit til højre. Datarate falder med en faktor 16. Programmet viser også den mindste støj (dither), der skal være til stede, for at middelværdien faktisk får de ekstra bit; en meget "stille" ADC har brug for tilført dither.

<a id="s10-5"></a>
### 10.5 Eksport

SPICE-netliste (.tran) af S&H-kredsløbet med kontakt og samplepuls, BOM med R7xx/C7xx og C-header med `EE_ADC_*`.

<a id="s10-6"></a>
### 10.6 Nøjagtighed og verifikation

| Kontrol | Resultat |
|---|---|
| S&H-netliste i ngspice (16 bit, 4,096 V, R701 = 10 Ω, C701 = 1,5 nF) | Motor: ½ LSB efter 183,5 ns. ngspice: fejl 31 µV (0,25 LSB) ved 183,5 ns, 0 ved t_acq = 500 ns |
| Fuzz-test af alle 10 analyser med tilfældige og ugyldige værdier | 0 fejl og ingen FPU-undtagelser |
| Anti-aliasing-krav (Etape 12): kriterium og orden mod `scipy.signal` (60 tilfælde, 240 sammenligninger) | 0 afvigelser |
| Anti-aliasing → Modul 1 i GUI'en (16 bit, 100 kHz/20 kHz, elliptisk) | Modul 1 får lavpas, A_p 1 dB, A_s 82,35 dB, f_p 20 kHz, f_s 80 kHz, orden 5; Bode-plottet holder skemaet |

Samlet vurdering:

| Modul | Hvad er beregnet | Kontrolleret mod | Opnået overensstemmelse | Hvad nøjagtigheden afhænger af |
|---|---|---|---|---|
| 7 ENOB-budget | SNR-bidrag (kvantisering, jitter, termisk, DNL), SINAD, ENOB | Lærebogsformler (SNR = 6,02·N + 1,76 dB; −20·log(2π·f·t_j)) | Eksakt | Databladværdierne for jitter, INL og DNL |
| 7 S&H-indsvingning | Tid til ½ LSB, største R701 | ngspice med kontakt og samplepuls | 0,25 LSB ved motorens tid, 0 ved t_acq | Lineær kontaktmodel; ladningsinjektion er ikke med |
| 7 Reference/oversampling | Værste tilfælde og RSS, ekstra bit og dither | Håndregning | Eksakt | Databladtolerancer |

---

<a id="kap11"></a>
## 11. Modul 8: Sensor-interfacing

**Formål.** Målebroer, temperatursensorer, strømsløjfer og lavniveaumålinger med lock-in.

**Under-faner:** *Wheatstone-bro*, *Temperatur* (med under-fanerne *NTC*, *Pt100 / Pt1000* og *Termoelement*), *4-20 mA* og *Støj & lock-in*.

<a id="s11-1"></a>
### 11.1 Wheatstone-bro

Kvart-, halv- og fuldbro, strain gauge (GF), ledningsmodstand (2-leder, 3-leder og sense), ulinearitet, nulpunktstrim og kalibreringsmodstand.

| Gruppe | Felter |
|---|---|
| Bro og strain gauge | Konfiguration (kvart/halv/fuld), Excitation V_exc, R0 (gauge/arm), Gauge factor GF, Tøjning ε, Kurveområde ± |
| Ledninger | Tilslutning (2-leder, 3-leder, sense), R_ledning pr. leder |
| Nul-trim og kalibrering | Målt nul-ubalance, Shunt-kal. tøjning |

**Trin 1.** Vælg konfiguration og skriv excitation, R0, GF og tøjning. Armene er R1 (øverst venstre), R2 (nederst venstre), R3 (øverst højre) og R4 (nederst højre); en kvartbro har én aktiv gauge (R2).
**Trin 2.** Vælg ledningskobling og skriv ledningsmodstanden.
**Trin 3.** Læs udgangen, ulineariteten og kurven over tøjning.
**Trin 4.** Skriv den målte nul-ubalance og kalibreringstøjningen, og læs trim- og kalibreringsmodstanden.

$$V_{out} = V_b\left(\frac{R_2}{R_1 + R_2} - \frac{R_4}{R_3 + R_4}\right) \qquad V_{out} \approx V_{exc}\,GF\,\varepsilon\,\frac k4$$
$$R_p = R_0\frac{R_0 - \Delta R}{\Delta R} \qquad R_{cal} = \frac{R_0}{GF\,\varepsilon_{cal}} - R_0$$

| Kobling | Virkning af ledningsmodstand $R_L$ |
|---|---|
| Kvartbro, 2-leder | Gauge-armen får $2R_L$ i serie: offset og temperaturdrift |
| Kvartbro, 3-leder | Gauge-armen og nabo-armen får hver $R_L$: kompenserer |
| Halvbro | Hver aktiv arm får $R_L$ |
| Fuldbro uden sense | $2R_L$ i serie med broen dæmper excitationen |
| 4- eller 6-leder med sense | Excitationen måles ved broen: ingen dæmpning |

#### Eksempel på brug: kvartbro med strain gauge

**Opgave.** Kvartbro, 350 Ω gauge, GF = 2, 1000 µε og 5 V excitation.

**Resultat (håndregning).** Udgangen er ca. $V_{exc}\,GF\,\varepsilon/4$ = 2,5 mV, og den eksakte værdi er 2,4975 mV, fordi kvartbroen er svagt ulineær. Vælg 3-leder-tilslutning: Gauge-armen og nabo-armen får hver én ledningsmodstand, så temperaturdrift i kablet kompenseres. Brug nul-trim- og kalibreringsfelterne til at finde trimmodstanden og shunt-kalibreringsmodstanden. Programmets bro-netliste giver 2,49394 mV i både motor og ngspice.

<a id="s11-2"></a>
### 11.2 Temperatur: NTC

β-model eller Steinhart-Hart (A, B, C fra tre kalibreringspunkter). Spændingsdeler med automatisk valg af R_serie (E96-værdien med mindst linearitetsfejl), valgfri R_par, selvopvarmning, ADC-opløsning og en opslagstabel (LUT) direkte til C.

**Trin 1.** Vælg **Model**. For β: skriv R0, T0 og β. For Steinhart-Hart: skriv A, B, C direkte, eller tre kalibreringspunkter (T1/R1, T2/R2, T3/R3).

$$R(T) = R_0\exp\left(\beta\left(\frac1T - \frac1{T_0}\right)\right) \qquad \frac1T = A + B\ln R + C(\ln R)^3$$

**Trin 2.** Skriv området $T_{min}$–$T_{max}$ og evalueringspunkterne (**Evaluer ved T** eller **Evaluer ved R**).
**Trin 3.** Skriv $V_{ref}$, og lad **R807 (0 = auto)** stå på 0 for at få den E96-værdi, der giver den mest lineære udgang.

**Trin 3a – R_par (udvidet i Etape 12).** Gruppen **Linearisering med R_par (R808)** har afkrydsningen **Brug R_par parallelt med NTC i deleren** og vælger **R_par-værdi**: *Formel, midt i området*, *Formel ved valgt T0* (feltet **Vendepunkt T0**) eller *Egen værdi* (feltet **Egen R_par**). Tabellen viser formlens værdi og nærmeste E96, R-linearitetsfejlen for NTC'en alene og for NTC ∥ R_par (relevant ved strømexcitation) og den R_par, der faktisk sidder i deleren. Projektfiler fra før Etape 12 indlæses med *Formel, midt i området* som før.

$$R_{par} = R(T_0)\frac{\beta - 2T_0}{\beta + 2T_0}\quad (T_0\ \text{i kelvin; }\beta_{eff}\text{ ved Steinhart-Hart}) \qquad \Delta T = \frac{P_{NTC}}{\delta}$$

| Eksempel | Programmet |
|---|---|
| 10 kΩ, β = 3435 K, −20…80 °C, midt i området | T0 = 303,15 K, R_par = 5,788 kΩ → E96 5,76 kΩ; R-linearitet 47,94 °C alene, −6,35 °C med R_par |
| Samme med T0 = 40 °C | R_par = 3,983 kΩ → E96 4,02 kΩ; −10,31 °C med R_par |

> **BEMÆRK:** I en spændingsdeler lineariserer R_serie allerede kurven. R_par hjælper mest ved strømexcitation eller i en bro; sammenlign linearitetsfejlen med og uden.

**Trin 4.** Skriv dissipationskonstanten $\delta$ og læs selvopvarmningen, ADC-opløsningen i °C og LUT'en, som også skrives i C-headeren.

**Trin 5 – Worst-case-målefejl (Etape 14).** Felterne **R-tolerance (ved T0)** og **β-tolerance** (standard 1 % og 1 %) bruges sammen med R_serie og R_par (fælles R-tolerance og TK). Programmet regner ratiometrisk (V_ref udgår) og aflæser temperaturen med den nominelle model. Tabellen viser fejlen ved T_eval, den største fejl i området og bidragene, og grafen **Linearitet** viser fejlbåndet stiplet. Standardeksemplet giver ±0,69 °C ved 25 °C (R_serie 73 %, R_NTC 27 %) og ±1,62 °C ved 80 °C. Det viser, at en 1 %-modstand med 100 ppm/K kan betyde mere end selve NTC'en; vælg R_serie med 0,1 % og 25 ppm/K.

#### Eksempel på brug: NTC-måling med 12-bit ADC

**Opgave.** En 10 kΩ NTC (β = 3435 K) skal måle −20 … 80 °C ratiometrisk med en 12-bit ADC.

1. Vælg β-modellen og skriv R0, T0 og β.
2. Lad **R807 (0 = auto)** stå på 0: Programmet vælger den E96-værdi, der giver den mest lineære udgang.
3. Læs ADC-opløsningen i °C over området og selvopvarmningen ved den valgte dissipationskonstant.
4. Kig på worst-case-rækkerne: Standardeksemplet giver ±0,69 °C ved 25 °C, hvor R_serie står for 73 %, og ±1,62 °C ved 80 °C. Skift R_serie til 0,1 % og 25 ppm/K for at se forbedringen.
5. Eksportér C-headeren: LUT'en og Steinhart-Hart-koefficienterne ligger klar til firmwaren.

**R_par.** Med R_par midt i området bliver værdien 5,788 kΩ → E96 5,76 kΩ, og R-lineariteten forbedres fra 47,94 °C til −6,35 °C. Den hjælper mest ved strømexcitation eller i en bro.

<a id="s11-3"></a>
### 11.3 Temperatur: Pt100/Pt1000

Callendar-Van Dusen begge veje, klasse AA/A/B/C, 2-, 3- og 4-leder, selvopvarmning.

$$T \ge 0\,^\circ\text{C}: R = R_0(1 + AT + BT^2) \qquad T < 0\,^\circ\text{C}: R = R_0\bigl(1 + AT + BT^2 + C(T - 100)T^3\bigr)$$
$$A = 3{,}9083\cdot10^{-3},\quad B = -5{,}775\cdot10^{-7},\quad C = -4{,}183\cdot10^{-12}$$

**Trin 1.** Vælg type (Pt100/Pt1000) og toleranceklasse: AA ±(0,1 + 0,0017·|t|), A ±(0,15 + 0,002·|t|), B ±(0,3 + 0,005·|t|) og C ±(0,6 + 0,01·|t|) °C.
**Trin 2.** Skriv temperatur eller målt modstand.
**Trin 3.** Vælg antal ledere, ledningsmodstand, 3-leder-ubalance, målestrøm og dissipation. Ved 2-leder lægges ledningsmodstanden direkte til målingen; 3-leder kompenserer, når lederne er ens; 4-leder fjerner den helt.
**Trin 4.** Læs modstand/temperatur, tolerance, ledningsfejl og selvopvarmning. Pt100 ved 100 °C giver 138,5055 Ω.

#### Eksempel på brug: hvad koster 2-leder-tilslutning?

En Pt100 har ca. 0,385 Ω/°C. Med 2-leder-tilslutning og 0,5 Ω pr. leder lægges 1 Ω til målingen, hvilket svarer til ca. 2,6 °C fejl (*håndregning*). 3-leder kompenserer, når lederne er ens, og 4-leder fjerner fejlen helt. Kontrol: Pt100 ved 100 °C giver 138,5055 Ω (IEC 60751).

<a id="s11-4"></a>
### 11.4 Temperatur: Termoelement

NIST ITS-90-polynomier for type K, J, T, E og N, begge veje, med koldt loddested og Seebeck-koefficient. Den omvendte retning løses med Newton-iteration på referencefunktionen, så de to retninger er indbyrdes konsistente.

**Trin 1.** Vælg type og retning (temperatur → spænding eller spænding → temperatur).
**Trin 2.** Skriv målestedets temperatur eller den målte spænding.
**Trin 3.** Skriv klemmernes temperatur $T_{kold}$ og dens usikkerhed.

$$V_{målt} = E(T_{varm}) - E(T_{kold})$$

**Trin 4.** Læs resultatet og Seebeck-koefficienten. Type K ved 100, 500 og 1000 °C giver 4,096, 20,644 og 41,276 mV, som i NIST-tabellen.

> **TIP:** Mål temperaturen ved klemmerne med en NTC eller en Pt100, regn $E(T_{kold})$ og læg den til den målte spænding, før temperaturen findes.

#### Eksempel på brug: type K med koldt loddested

Et type K-termoelement ved 100 °C giver 4,096 mV mod 0 °C. Står klemmerne ved 25 °C (1,000 mV), måler instrumentet kun 3,096 mV. Skriv $T_{kold}$ = 25 °C og dens usikkerhed, vælg retningen spænding → temperatur, og læs den korrekte temperatur og Seebeck-koefficienten. Mål klemmetemperaturen med en NTC eller en Pt100 (se de forrige under-faner).

<a id="s11-5"></a>
### 11.5 4-20 mA

Shunt, compliance-spænding, sløjfebudget og NAMUR NE43-grænser.

| Gruppe | Felter |
|---|---|
| Forsyning og transmitter | V_forsyning min, V_forsyning maks, V_tx,min (lift-off), I_lav, I_høj, I_fejl (NE43) |
| Kabel og modtager | Kabellængde (én vej), Ledermodstand, R_øvrig (barriere), ADC fuld skala, Shunt R809 (0 = auto) |

$$R_{sløjfe,max} = \frac{V_{s,min} - V_{tx,min}}{I_{max}} \qquad R_{linje} = 2Lr \qquad R_{shunt} \le R_{sløjfe,max} - R_{linje} - R_{øvrige}$$

**Trin 1.** Skriv forsyning og transmitterens lift-off-spænding. **Trin 2.** Skriv kabel og barrierer. **Trin 3.** Lad shunten stå på 0 for automatisk valg, og læs sløjfebudgettet, shunt-spændingerne og NAMUR-grænserne. NE43 definerer måleområdet 3,8–20,5 mA; strømme på højst 3,6 mA eller mindst 21 mA betyder fejl i transmitteren.

#### Eksempel på brug: 4-20 mA-sløjfe med 100 m kabel

**Opgave.** 24 V forsyning (minimum), transmitter med 12 V lift-off, 100 m kabel med 0,5 mm² kobber (ca. 34,5 mΩ/m pr. leder).

**Resultat (håndregning).** Ved 20 mA er den samlede tilladte sløjfemodstand $(24 - 12)/0{,}020$ = 600 Ω (571 Ω regnet med fejlstrømmen 21 mA). Kablet bruger 6,9 Ω, så en 250 Ω shunt (5 V ved 20 mA) er fint. Programmet vælger shunten automatisk ud fra ADC'ens fuldskala og viser NAMUR NE43-grænserne (3,8–20,5 mA måleområde, ≤ 3,6 mA eller ≥ 21 mA er fejl).

<a id="s11-6"></a>
### 11.6 Støj & lock-in

1/f- og hvid støj, SNR ved DC-måling og med lock-in (filterorden, τ og ENBW).

$$e_n^2(f) = \left(4kTR + e_{amp}^2 + (i_{amp}R)^2\right)\left(1 + \frac{f_c}{f}\right) \qquad V^2 = e_w^2\left((f_H - f_L) + f_c\ln\frac{f_H}{f_L}\right)$$
$$\text{ENBW: 1. orden } \frac{1}{4\tau},\ \text{2. orden } \frac{1}{8\tau},\ \text{3. orden } \frac{3}{32\tau},\ \text{4. orden } \frac{5}{64\tau} \qquad V_n = e_n(f_m)\sqrt{\text{ENBW}}$$

**Trin 1.** Skriv kildemodstand, temperatur, forstærkerens $e_n$ og $i_n$ og 1/f-hjørnefrekvensen. **Trin 2.** Skriv signalets RMS-værdi og DC-målingens båndgrænser ($f_L$ = 1/måletid, $f_H$ = filter). **Trin 3.** Skriv lock-in-modulationsfrekvensen $f_m$, tidskonstanten $\tau$ og filterorden. **Trin 4.** Sammenlign SNR for DC-måling og lock-in.

#### Eksempel på brug: lock-in mod 1/f-støj

Et svagt signal fra en sensor med høj 1/f-hjørnefrekvens kan næsten ikke måles som DC. Modulér excitationen ved fx 1 kHz og brug lock-in med 2. ordens filter og τ = 100 ms: ENBW er 1,25 Hz (*håndregning*), og støjen måles ved 1 kHz i stedet for nær DC. Programmet sammenligner SNR for DC-måling og lock-in direkte.

<a id="s11-7"></a>
### 11.7 Eksport

SPICE (.op for broen og .dc-temperatursweep for NTC-deleren), BOM med R8xx/RT801 og C-header med `EE_SENS_*`, inklusive Steinhart-Hart-koefficienter og LUT som `static const float`.

<a id="s11-8"></a>
### 11.8 Nøjagtighed og verifikation

| Kontrol | Resultat |
|---|---|
| Bro-netliste i ngspice | V(bp,bn) = 2,49394 mV, samme som motoren |
| NTC-deler i ngspice ved 25 °C | 1,31802 V, samme som motoren |
| Termoelement type K (NIST-tabel) | 100 °C: 4,096 mV, 500 °C: 20,644 mV, 1000 °C: 41,276 mV. J, T, E og N tjekket mod NIST-tabellen på samme måde |
| Pt100 ved 100 °C | 138,5055 Ω (IEC 60751) |
| Fuzz-test af alle 10 analyser med tilfældige og ugyldige værdier | 0 fejl og ingen FPU-undtagelser |
| R_par (Etape 12): 10 kΩ, β 3435, −20…80 °C | 5,788 kΩ (håndregning med formlen: 5,7882 kΩ) |

Samlet vurdering:

| Modul | Hvad er beregnet | Kontrolleret mod | Opnået overensstemmelse | Hvad nøjagtigheden afhænger af |
|---|---|---|---|---|
| 8 Wheatstone-bro | Udgang, ulinearitet, trim | ngspice .op | 2,49394 mV begge steder | Ledningsmodstand og GF fra datablad |
| 8 NTC/Pt100/termoelement | Deler, Steinhart-Hart, CVD, NIST ITS-90 | ngspice .dc og NIST-/IEC 60751-tabeller | 1,31802 V begge steder; NIST-tabelværdier ramt på alle viste cifre | Sensorens β/tolerance; termoelementets koldt loddested |

---

<a id="kap12"></a>
## 12. Modul 9: Diskrete halvledere, magnetik og tidskredsløb

**Formål.** Gatedrev og tab i MOSFET'er, BJT som kontakt, spoler og transformatorer, krystaloscillatorer, 555-timere og simple regulatorer.

**Under-faner:** *MOSFET & BJT* (med *MOSFET*, *BJT* og *SOA & inrush*), *Spoler & magnetik*, *Pierce & 555* og *Zener & LDO*. SPICE-eksporten følger den aktive under-fane.

<a id="s12-1"></a>
### 12.1 MOSFET

Gate-ladningen deles i tre afsnit (Q_gs, Q_gd og resten). Ud fra driverens spænding og R_out, R_g,ext og R_g,int beregnes plateau-strømmen, t_d(on), t_ri, t_fv, t_rv og t_fi. Programmet viser den gate-strøm, der skal til for den ønskede koblingstid, og den største R_g,ext, der overholder den. Tab: ledning med R_DS(on)(T_J), kobling, C_oss og gate. T_J findes som den laveste ligevægt mellem tab og R_thJA. Findes ingen ligevægt, meldes termisk løbskhed. Sløjfeforstærkningen R_thJA·dP/dT_J vises sammen med T_J over f_sw.

| Gruppe | Felter |
|---|---|
| Arbejdspunkt (klampet induktiv last) | V_DS (bus), I_D (belastning), Duty D (ledetid), Koblingsfrekvens f_sw |
| Gate-driver | V_drv, Driverens R_out, R_g,ext (R901), Ønsket koblingstid t_sw |
| MOSFET (datablad) | V_GS(th), Miller-plateau V_gp, Q_g (total), V_GS for Q_g, Q_gs, Q_gd (ved aktuel V_DS), R_g,int, C_oss (energiækv.), R_DS(on) ved 25 °C, R_DS(on)-TK α |
| Termik | R_thJA (inkl. køling), T_a, T_J,max |

**Trin 1.** Skriv arbejdspunktet. **Trin 2.** Skriv driverdata og den ønskede koblingstid. **Trin 3.** Aflæs gate-ladningskurven i databladet. **Trin 4.** Skriv termikken. **Trin 5.** Læs koblingstider, tab, $T_J$ og løbskhedskontrollen.

$$t_{ri} = \tau_1\ln\frac{V_{drv} - V_{th}}{V_{drv} - V_{gp}},\ \tau_1 = R_{tot}C_1 \qquad t_{fv} = \frac{Q_{gd}R_{tot}}{V_{drv} - V_{gp}} \qquad t_{rv} = \frac{Q_{gd}R_{tot}}{V_{gp}} \qquad t_{fi} = \tau_1\ln\frac{V_{gp}}{V_{th}}$$
$$P_{cond} = I_D^2D\,R_{DS(on)}(T_J) \qquad P_{sw} = \tfrac12V_{DS}I_D(t_{ri} + t_{fv} + t_{rv} + t_{fi})f_{sw} + \tfrac12C_{oss}V_{DS}^2f_{sw} \qquad P_{gate} = Q_gV_{drv}f_{sw}$$

$R_{DS(on)}$ stiger med temperaturen: $R_{DS(on)}(T_J) = R_{DS(on),25}(1 + \alpha/100)^{T_J - 25}$. Findes ingen ligevægt under 400 °C, eller er sløjfeforstærkningen $R_{thJA}\,dP/dT_J \ge 1$, meldes termisk løbskhed. Gate-effekten afsættes i modstandene, ikke i MOSFET'en.

#### Eksempel på brug: gatedrev til en 48 V-halvbro

Skriv arbejdspunktet (fx 48 V og 10 A), driverens spænding og udgangsmodstand, og aflæs $Q_{gs}$, $Q_{gd}$ og $V_{gp}$ fra gate-ladningskurven. Programmet viser koblingstiderne, den største $R_{g,ext}$, der overholder den ønskede koblingstid, og hvordan tabet fordeler sig på ledning, kobling, $C_{oss}$ og gate. Gate-effekten afsættes i modstandene: Med $Q_g$ = 50 nC, 10 V og 100 kHz er den 50 mW (*håndregning*). Kontrol mod ngspice: Miller-fald 8,77 ns mod 8,87 ns, stigning 10,30 ns mod 10,43 ns.

<a id="s12-2"></a>
### 12.2 BJT

R_B med tvungen β (10–20) over hele V_in- og β_min-området, valgfri R_BE, effekt i R_B og V_CE(sat).

**Trin 1.** Skriv styresignalets $V_{in,min}$/$V_{in,max}$ og lastens $I_C$. **Trin 2.** Skriv $\beta_{min}$, forced β, $V_{BE(sat)}$, $V_{CE(sat)}$ og eventuelt R_BE (R903). **Trin 3.** Læs $R_B$ i E-serie, overstyringen og effekten.

$$I_{B,krav} = \frac{I_C}{\beta_{forced}} + \frac{V_{BE(sat)}}{R_{BE}} \qquad R_B \le \frac{V_{in,min} - V_{BE}}{I_{B,krav}}$$

Programmet kontrollerer også overstyringen $\beta_{min}I_B/I_C \ge 1$ ved $V_{in,min}$ og effekten i $R_B$ ved $V_{in,max}$.

#### Eksempel på brug: relæ fra en 3,3 V GPIO

Et relæ trækker 100 mA. Med forced β = 20 og $V_{BE(sat)}$ = 0,8 V skal basisstrømmen være 5 mA, og $R_B$ må højst være $(3{,}3 - 0{,}8)/5\ \text{mA}$ = 500 Ω, altså 499 Ω i E96 (*håndregning*). Skriv også den laveste GPIO-spænding fra databladet; programmet kontrollerer overstyringen ved $V_{in,min}$ og effekten i $R_B$ ved $V_{in,max}$. Husk friløbsdioden over relæspolen.

<a id="s12-3"></a>
### 12.3 Spoler & magnetik

N ud fra A_L eller kernegeometri (A_e, l_e, μ_r). Luftgabet løses med fringing-faktor (McLyman), så B_pk < B_max ved I_pk. Strømtæthed, tråddiameter og AWG, skindybde og R_ac/R_dc for rund tråd (Kelvin-funktioner), Litz-anbefaling, kobberfyldning og kobbertab.

| Gruppe | Felter |
|---|---|
| Krav | Induktans L, I_peak, I_rms, Frekvens (skin) |
| Kerne | Metode (A_L eller geometri), A_e, l_e, μ_r (μ_i), A_L, B_sat (ved driftstemp.), B_max/B_sat, Vindueshøjde G |
| Vikling | Vinduesareal A_w, Vindingslængde MLT, Strømtæthed J, Tråd-temperatur |

$$B_{pk} = \frac{LI_{pk}}{NA_e} \qquad L = F\frac{\mu_0N^2A_e}{l_g + l_e/\mu_r} \qquad F = 1 + \frac{l_g}{\sqrt{A_e}}\ln\frac{2G}{l_g} \qquad N = \left\lceil\sqrt{L/A_L}\right\rceil$$
$$A_{cu} = \frac{I_{rms}}{J} \qquad \delta = \sqrt{\frac{\rho}{\pi f\mu_0}}\ \ (\text{Cu: ca. 0,21 mm ved 100 kHz})$$

**Trin 1.** Skriv kravene. **Trin 2.** Vælg metode og skriv kernedata. **Trin 3.** Skriv viklingsdata. **Trin 4.** Læs N, luftgab, $B_{pk}$, tråd, $R_{ac}/R_{dc}$, kobberfyldning og tab. Når tråddiameteren er større end ca. $2\delta$, anbefales Litz-tråd med strengdiameter højst $\delta$.

#### Eksempel på brug: spole til en 100 kHz-converter

Ved 100 kHz er skindybden i kobber ca. 0,21 mm. En massiv tråd tykkere end ca. 0,42 mm udnyttes derfor dårligt, og programmet anbefaler Litz-tråd med strengdiameter højst δ. Skriv kravene (L, $I_{peak}$, $I_{rms}$), vælg kerne ud fra $A_L$ eller geometri, og læs antal vindinger, luftgab (med fringing-korrektion), $B_{pk}$ mod $B_{max}$, tråd, $R_{ac}/R_{dc}$ og kobberfyldning. Kontrol: en 47 µH-spole giver 5,984 A efter 10 µs i både motor og ngspice.

<a id="s12-4"></a>
### 12.4 Pierce-oscillator

C_L1 og C_L2 i E-serie ud fra krystallets C_L og C_stray. Negativ modstand fra g_m (Vittoz-modellen med C0) og margin |−R|/ESR ≥ 5. Drive level, pulling i ppm og en startværdi for seriemodstanden.

| Gruppe | Felter |
|---|---|
| Krystal (datablad) | Frekvens, Specificeret C_L, Shunt-kapacitet C0, Motional C1 (C_m), ESR (maks.), Maks. drive level |
| Oscillator og print | Inverterens g_m, C_stray (ben + print), Forhold C2/C1, Svingning på XIN, E-serie (C901/C902) |

$$C_L = \frac{C_1C_2}{C_1 + C_2} + C_{stray} \qquad R_{neg} = \frac{-g_mC_1C_2}{(g_mC_0)^2 + \omega^2\bigl(C_1C_2 + C_0(C_1 + C_2)\bigr)^2}$$
$$g_{m,crit} = 4\,\text{ESR}\,\omega^2(C_0 + C_L)^2 \qquad DL = \frac{\text{ESR}\bigl(\pi f(C_0 + C_L)V_{pp}\bigr)^2}{2}$$

**Trin 1.** Skriv krystallets data. **Trin 2.** Skriv $g_m$ og strøkapacitet. **Trin 3.** Læs C901/C902, marginen (skal være mindst 5), drive level, pulling og anbefalet seriemodstand.

#### Eksempel på brug: lastkondensatorer til et 16 MHz-krystal

Krystallet er specificeret til $C_L$ = 12 pF, og ben plus print giver ca. 5 pF. Med C1 = C2 skal hver være 14 pF; nærmeste E12-værdi er 15 pF, hvilket giver $C_L$ = 12,5 pF og trækker frekvensen en smule ned (*håndregning*). Programmet viser pulling i ppm, negativ modstand og marginen |−R|/ESR, som skal være mindst 5. Kontrol: Pierce 16 MHz med 15 pF giver −573,8 Ω i både motor og ngspice.

<a id="s12-5"></a>
### 12.5 555

Astabil (med eller uden diode over R_B) og monostabil, R_A, R_B og C i E-serie, faktisk frekvens, duty cycle og pulsbredde. NE555 og CMOS-555 har hver deres grænser.

$$t_H = R_HC\ln\frac{V_c - V_{cc}/3}{V_c - 2V_{cc}/3} \qquad t_L = R_BC\ln2$$

Uden diode er $R_H = R_A + R_B$ og $V_c = V_{cc}$; med diode over $R_B$ er $R_H = R_A$ og $V_c = V_{cc} - V_f$, hvilket giver duty cycle under 50 %.

**Trin 1.** Vælg funktion og type (NE555 eller CMOS-555, fx TLC555/ICM7555). **Trin 2.** Skriv krav (frekvens og duty eller pulsbredde) og timing-C (C903). **Trin 3.** Læs komponenter og faktiske værdier.

**Worst-case (Etape 14).** Tabellen viser frekvens og duty (astabil) eller pulsbredde (monostabil) som min … max. Variablerne er R_A, R_B og C med fælles tolerance og TK, 555'ens egen tidsfejl (typiske databladsværdier: NE555 2,25 % og 150 ppm/K astabilt, 1 % og 50 ppm/K monostabilt; CMOS-typen 1 % og 100 ppm/K astabilt, 1 % og 75 ppm/K monostabilt) og med diode også $V_{CC}$ og $V_f$ (±10 %, −2 mV/K). Standardeksemplet (1 kHz, 60 %, NE555) giver 910,9 Hz … 1,139 kHz og duty 60,29 … 60,84 %; C står for 77 %.

#### Eksempel på brug: 1 kHz-oscillator med worst-case

Astabil 1 kHz med 60 % duty på en NE555 giver med standardindstillingerne 910,9 Hz … 1,139 kHz og duty 60,29 … 60,84 %; kondensatoren står for 77 % af spredningen. Skal frekvensen være mere præcis, så vælg C0G med 1–2 % i **Worst-case...** og en CMOS-555, eller brug et krystal. Kontrol: 555 astabil med 30 k / 56 k / 10 n giver $t_{høj}$ = 596,1 µs og $t_{lav}$ = 388,2 µs (ngspice: 596,5 µs og 388,6 µs).

<a id="s12-6"></a>
### 12.6 Zener & LDO

R_s i E-serie, mindste Zener-strøm ved V_in,min og I_L,max, største effekt i Zener og R_s ved V_in,max og I_L,min (med tolerance og r_z). LDO: effekt, T_J, dropout-margin, virkningsgrad og valgfri formodstand.

$$V_Z = V_{Z0} + r_zI_Z \qquad R_{s,max} = \frac{V_{in,min} - V_{Z,max}}{I_{L,max} + I_{Z,min}} \qquad P_{LDO} = (V_{in} - V_{out})I_{out} + V_{in}I_q \qquad T_J = T_a + R_{thJA}P$$

**Trin 1 (Zener).** Skriv forsyning og last (min/max) og Zener-data ($V_Z$, tolerance, $I_{ZT}$, $r_z$, $I_{Z,min}$, $P_{Z,max}$). Læs R907 og kontrollen i begge yderpunkter.
**Trin 2 (LDO).** Skriv spændinger, strøm, $I_q$, dropout, $R_{thJA}$ og temperaturer. Slå **Formodstand R908 til at dele tabet** til, hvis regulatoren bliver for varm.

**Worst-case (Etape 14).** Feltet **TK for V_Z** (±mV/K, standard 2 mV/K for 5,1 V-klassen) er nyt. Worst-case-rækkerne tager $V_{in}$ og $I_L$ over deres intervaller, $V_Z$ med tolerance og TK og R_s med fælles tolerance og TK. Standardeksemplet giver $I_{Z,min}$ = 748 µA, altså under kravet på 1 mA, selv om den nominelle række er OK: R_s er næste E-værdi under $R_{s,max}$, og det holder ikke, når R_s selv har tolerance. Vælg en lavere R_s eller en strammere E-serie.

#### Eksempel på brug: LDO fra 5 V til 3,3 V

**Opgave.** 300 mA, $I_q$ = 1 mA, $R_{thJA}$ = 60 K/W og $T_a$ = 50 °C.

**Resultat (håndregning).** Tabet er 0,515 W, og $T_J$ bliver 80,9 °C. Ved 5,5 V indgang stiger tabet, så skriv altid den højeste indgangsspænding. Bliver regulatoren for varm, så slå **Formodstand R908 til at dele tabet** til; programmet kontrollerer samtidig, at dropout-marginen holder ved den laveste indgangsspænding.

**Zener.** Standardeksemplets worst-case viser $I_{Z,min}$ = 748 µA, altså under kravet på 1 mA, selvom den nominelle række er OK. Vælg en lavere $R_s$ eller en strammere E-serie. Kontrol: 5,1 V zener giver $V_{out}$ = 5,1457 V ved $V_{in,max}$ (ngspice 5,145 V).

<a id="s12-7"></a>
### 12.7 SOA & inrush (Etape 13)

En load switch eller et hot-swap-kredsløb, der lader en stor kondensator op, står i lineær drift med høj V_DS og høj strøm samtidig. Under-fanen *SOA & inrush* simulerer indkoblingen og regner junction-temperaturen ud fra databladets SOA-kurver.

| Gruppe | Felter |
|---|---|
| Indkobling | Forsyning V_in, Kapacitiv last C, Styring (dV/dt-styring, strømbegrænsning, hård indkobling), Rampetid, Gate-ladestrøm I_G, Strømgrænse I_lim, Fejltimer, R_DS(on) (varm), Serie-R (kilde, ESR) |
| Last under opstart | Lasttype (ingen, modstand, konstant strøm, konstant effekt), R_last, I_last, P_last, Last starter ved V_UVLO |
| MOSFET-SOA (datablad, T_C = 25 °C) | Aflæst ved V_DS, I_D ved 100 µs, 1 ms, 10 ms, 100 ms og DC (0 = ukendt), T_j,max, T_C før indkobling |

$$V_{DS} = V_{in} - V_{ud} - I_D R_{path} \qquad P_D = I_D V_{DS} \qquad C\,\frac{dV_{ud}}{dt} = I_D - I_{last}(V_{ud})$$

Strømbegrænsning og hård indkobling integreres med RK4 (4000 skridt). Ved dV/dt-styring følger V_ud gate-rampen, og $C_{gate} = I_G\,t_{ramp}/V_{in}$ vises. Transient termisk impedans afledes af SOA-kurverne, $Z_{th}(t) = (T_{j,max} - 25\,°C)/(V_{DS} I_{SOA}(t))$, log-log-interpoleret, $\propto\sqrt t$ under korteste punkt og $R_{th,JC}$ fra DC-punktet. Junction-temperaturen findes ved superposition af det faktiske effektforløb:

$$T_j(t) = T_C + \sum_k (P_k - P_{k-1})\,Z_{th}(t - t_k)$$

Tabellen viser T_j,peak mod T_j,max, opladningstid, I_D,peak, P_D,peak, energi i MOSFET mod ½CV², den simple rektangulære kontrol (middeleffekt mod tilladt effekt), I²t, C_gate eller fejltimer, og det sikre valg: korteste rampe, hvorfra alle langsommere giver T_j ≤ T_j,max − 10 °C, eller det sikre I_lim-vindue (for lav I_lim giver stop eller timeout, for høj overopheder). En konstant effekt-last, der starter for tidligt, kan få V_ud til at gå i stå. Det meldes som stop. Plots: V_ud og I_D, P_D, T_j og den afledte Z_th-kurve.

**Verifikation.** Uden last giver strømbegrænsning $t = 0{,}99\,CV/I$ og $E_{MOS} = \tfrac12CV^2 - I^2R_{path}t$. Hård indkobling giver $I_{peak} = V/R_{tot}$ (200 A), $E = \tfrac12CV^2 R_{DS(on)}/R_{tot}$ (26,4 mJ) og $I^2t = V^2C/(2R_{tot})$ (2,64 A²s), alle eksakt. T_j-forløbet er kontrolleret mod en uafhængig Python-beregning med 40 000 tidsskridt: største afvigelse 0,01 °C.

**Forbehold.** SOA-kurver ved høj V_DS er ofte svagere end den rene termiske grænse (Spirito-effekten), så aflæs dem ved den faktiske V_in. T_C regnes konstant under indkoblingen, og R_DS(on) er konstant.

#### Eksempel på brug: hot-swap af en 2,2 mF bufferkondensator

**Opgave.** En load switch skal tænde 12 V ind på 2,2 mF med 60 mΩ samlet seriemodstand.

**Resultat (programmet).** Hård indkobling giver $I_{peak}$ = 200 A, energi i MOSFET'en 26,40 mJ og $I^2t$ = 2,640 A²s. Vælg i stedet **dV/dt-styring** og øg rampetiden, til T_j,peak holder sig mindst 10 °C under T_j,max; programmet viser den korteste sikre rampe og den gate-kondensator, der giver den. Med strømbegrænsning på 4 A giver en stærk MOSFET T_j,peak = 58,19 °C (uafhængig Python-beregning: 58,18 °C).

> **ADVARSEL:** Aflæs SOA-kurverne ved den faktiske indgangsspænding. Ved høj $V_{DS}$ er kurverne ofte svagere end den rene termiske grænse (Spirito-effekten).

<a id="s12-8"></a>
### 12.8 Eksport

SPICE-netliste for den aktive fane (MOSFET-switchtrin, spole, Pierce-.ac, 555 med hysteresekontakt, Zener-.dc-sweep). BOM med R9xx/C9xx/L9xx/Q9xx/D9xx/Y9xx/U9xx og C-header med `EE_DISC_*`.

<a id="s12-9"></a>
### 12.9 Nøjagtighed og verifikation

| Kontrol | Motor | ngspice |
|---|---|---|
| MOSFET, Miller-fald 90–10 % / stigning 10–90 % (48 V, 10 A) | 8,77 ns / 10,30 ns | 8,87 ns / 10,43 ns |
| Spole 47 µH, strøm efter 10 µs | 5,984 A | 5,984 A |
| Pierce 16 MHz, 15 pF: negativ modstand | −573,8 Ω | −573,8 Ω |
| 555 astabil (30 k/56 k/10 n): t_høj / t_lav | 596,1 µs / 388,2 µs | 596,5 µs / 388,6 µs |
| Zener 5,1 V, V_out ved V_in,max | 5,1457 V | 5,145 V |
| Fuzz-test af alle 11 analyser, 80 000 runder med tilfældige og ugyldige værdier | 0 fejl og ingen FPU-undtagelser | |
| SOA/inrush, hård indkobling 12 V, 2,2 mF, R_tot 60 mΩ: I_peak / E_MOS / I²t | 200 A / 26,40 mJ / 2,640 A²s | Lukkede formler: 200 A / 26,40 mJ / 2,640 A²s |
| SOA/inrush, T_j-forløb ved 4 A strømgrænse (superposition med Z_th fra SOA) | T_j,peak 58,19 °C (stærk MOSFET) | Uafhængig Python-beregning: 58,18 °C, største afvigelse 0,01 °C |

Samlet vurdering:

| Modul | Hvad er beregnet | Kontrolleret mod | Opnået overensstemmelse | Hvad nøjagtigheden afhænger af |
|---|---|---|---|---|
| 9 MOSFET | Koblingstider, tab, T_J | ngspice med lineære kapaciteter | 1–2 % på faldtid og stigetid | Konstante kapaciteter; triode-halen afviger |
| 9 Spole/Pierce/555/Zener | N, luftgab, −R, f og duty, V_out | ngspice | 0,0–0,1 % | Kernedata og krystalparametre fra datablad |

---

<a id="kap13"></a>
## 13. Modul 10: Digitale interfaces, timing og logikniveauer

**Formål.** Dimensionere busser og grænseflader mellem logikfamilier, så timing og støjmargin holder.

**Under-faner:** *I²C pull-up*, *RS-485 / CAN*, *Logikniveauer* og *Reset & debounce*.

<a id="s13-1"></a>
### 13.1 I²C pull-up

R_p,min = (V_DD − V_OL,max)/I_OL og R_p,max = t_r/(0,8473·C_b) for Sm, Fm og Fm+. Det tilladte vindue plottes over C_b fra 10 til 500 pF. Programmet anbefaler den største E-serie-værdi, der ligger mellem R_p,min og 80 % af R_p,max, og viser strøm og effekt i lav tilstand.

| Tilstand | Bitrate | $t_{r,max}$ | $I_{OL}$ | $C_{b,max}$ |
|---|---|---|---|---|
| Standard-mode | 100 kHz | 1000 ns | 3 mA | 400 pF |
| Fast-mode | 400 kHz | 300 ns | 3 mA | 400 pF |
| Fast-mode Plus | 1 MHz | 120 ns | 20 mA | 550 pF |

**Trin 1.** Vælg **Tilstand** og skriv $V_{DD}$ og buskapacitansen $C_b$. **Trin 2.** Lad grænserne stå på 0 for standardværdierne (NXP UM10204: $V_{OL,max}$ = 0,4 V ved $V_{DD}$ over 2 V, ellers $0{,}2V_{DD}$). **Trin 3.** Læs vinduet, den anbefalede E-serie-værdi og strømmen i lav tilstand.

$$R_{p,min} = \frac{V_{DD} - V_{OL,max}}{I_{OL}} \qquad R_{p,max} = \frac{t_r}{0{,}8473\,C_b}\quad (0{,}8473 = \ln(0{,}7/0{,}3))$$

> **TIP:** Buskapacitansen er summen af spor, kabler og alle tilsluttede pins (typisk 5–10 pF pr. enhed). Estimér den hellere for højt end for lavt.

**Worst-case (Etape 14).** To rækker viser stigetiden og strømmen i lav tilstand som min … max med $V_{DD}$, R_p (tolerance + TK) og C_b (kondensator-tolerancen som usikkerhed på skønnet) og markerer OK, når max er under $t_{r,max}$ eller $I_{OL}$. Standardeksemplet: 219 … 256,8 ns (C_b 94 %) og 1,439 … 1,667 mA.

#### Eksempel på brug: I²C Fast-mode med 150 pF

**Opgave.** Fast-mode (400 kHz), $V_{DD}$ = 3,3 V og 150 pF buskapacitans.

**Resultat.** $R_{p,min}$ = 967 Ω og $R_{p,max}$ = 2,36 kΩ (*håndregning*). Programmet anbefaler den største E-serie-værdi under 80 % af $R_{p,max}$, her 1,87 kΩ, som giver 237,7 ns stigetid (30–70 %) i både motor og ngspice. Worst-case-rækkerne viser, om stigetiden holder med tolerance på $V_{DD}$, $R_p$ og skønnet over $C_b$.

<a id="s13-2"></a>
### 13.2 RS-485 / CAN

**RS-485:** terminering i begge ender og fail-safe-bias med pull-up til V_CC og pull-down til GND, så tomgangs-V_AB > 200 mV med E-serie-værdier. Driverens samlede last (≥ 54 Ω), antal unit loads (≤ 32), største kabellængde ved den valgte bitrate og stub-længde.

**CAN:** delt terminering med knækfrekvens, største busbelastning og største kabellængde ud fra samplepunkt og loop-forsinkelse.

| Gruppe | Felter |
|---|---|
| Bus og kabel | Bustype, Kablets Z0, Bitrate, Kabellængde, Hastighedsfaktor v/c, Driverens t_r |
| RS-485 fail-safe | V_CC (bias), Krævet V_AB i tomgang, Unit load pr. node |
| CAN (ISO 11898-2) | Loop-forsinkelse t_loop, Samplepunkt (0-1), R_diff,in pr. node (min.), C_split |

$$V_{AB} = V_{CC}\frac{R_L}{2R_b + R_L},\ R_L = R_{T1}\parallel R_{T2}\parallel R_{rx} \qquad R_{T1}\parallel 2R_b = Z_0 \qquad R_{rx} = \frac{24\ \text{k}\Omega}{UL_{total}}$$
$$L_{max,CAN} = \frac{SP\,t_{bit}/2 - t_{loop}}{t_p} \qquad f_c = \frac{1}{2\pi(Z_0/4)C_{split}}$$

**Trin 1.** Vælg bustype og skriv kabeldata. **Trin 2.** For RS-485: skriv bias-spænding, krævet $V_{AB}$ og unit loads. For CAN: skriv loop-forsinkelse, samplepunkt (typisk 75–87,5 %) og $C_{split}$ (typisk 4,7 nF). **Trin 3.** Læs termineringen, bias-modstandene, driverens last, kabellængde og stub-længde. Kabellængden begrænses af tommelfingerreglen bitrate·længde ≤ $10^8$ bit·m/s og højst 1200 m; stubbe skal være kortere end $t_r v/10$.

#### Eksempel på brug: CAN-bus ved 500 kbit/s

Med samplepunkt 87,5 %, loop-forsinkelse 255 ns og 5 ns/m kabel giver formlen ca. 124 m største længde (*håndregning*); programmet begrænser også efter tommelfingerreglen bitrate·længde ≤ $10^8$. Delt terminering med 2 × 60 Ω og $C_{split}$ = 4,7 nF giver en knækfrekvens på ca. 1,13 MHz for common mode-støjen. For RS-485 viser programmet fail-safe-bias, så tomgangs-$V_{AB}$ er over 200 mV; kontroleksemplet giver 252,82 mV (ngspice 252,8 mV).

<a id="s13-3"></a>
### 13.3 Logikniveauer

V_OH, V_OL, V_IH og V_IL for 1,2/1,8/2,5/3,3/5 V CMOS, 74LVC (5 V-tolerant) og TTL, NM_H og NM_L, kompatibilitetsmatrix og overspændingskontrol. Bidirektionel N-MOSFET-niveauskifter: pull-ups ud fra stigetid og bitrate og sænkestrøm.

$$NM_H = V_{OH,min}^{driver} - V_{IH,min}^{modtager} \qquad NM_L = V_{IL,max}^{modtager} - V_{OL,max}^{driver}$$
$$R \le \frac{t_r}{0{,}8473\,C}\ \text{på hver side} \qquad I_{sink} = \frac{V_{DD,L}}{R_L} + \frac{V_{DD,H}}{R_H} \le I_{OL} \qquad V_{OL}' = V_{OL} + I_{sink}R_{DS(on)}$$

**Trin 1.** Vælg driverens og modtagerens familie (eller skriv niveauerne). **Trin 2.** Læs støjmarginerne, overspændingskontrollen og kompatibilitetsmatrixen (række = driver, kolonne = modtager: OK eller årsag). **Trin 3.** Skriv niveauskifterens data (Q1021): $V_{DD,L}$, $V_{DD,H}$, $V_{GS(th),max}$, $R_{DS(on)}$, kapacitanser, bitrate, $t_r$ som andel af bittiden og driverens $I_{OL}$/$V_{OL}$. Den klassiske skifter med gate på den lave forsyning kræver $V_{DD,L} \ge V_{th,max} + 0{,}4$ V.

> **TIP:** 3,3 V CMOS kan typisk ikke drive 5 V CMOS sikkert ($V_{IH}$ = 3,5 V), men kan drive TTL og 74HCT. Brug en niveauskifter eller en HCT-buffer.

#### Eksempel på brug: 3,3 V-mikrocontroller til 5 V-logik

Vælg 3,3 V CMOS som driver og 5 V CMOS som modtager: Kompatibilitetsmatrixen melder, at $V_{OH}$ ikke når 5 V CMOS' $V_{IH}$ = 3,5 V. Vælg i stedet 74HCT/TTL som modtager, eller brug den bidirektionelle N-MOSFET-niveauskifter. Programmet dimensionerer pull-ups ud fra bitrate og stigetid og kontrollerer, at driverens $I_{OL}$ rækker. Kontrol: 3,3/5 V ved 400 kbit/s giver 737 ns stigetid på høj side (ngspice 780 ns).

<a id="s13-4"></a>
### 13.4 Reset & debounce

RC-debounce for trykknap eller relæ med V_T+ og V_T− (min og maks.), tryk- og sliptid og en tidssimulering med prellende kontakt. RC-reset med valgfri intern pull-up.

$$t_{tryk} = R_2C\ln\frac{V_{DD}}{V_{T-}} \qquad t_{slip} = (R_1 + R_2)C\ln\frac{V_{DD}}{V_{DD} - V_{T+}} \qquad t_{reset} = RC\ln\frac{V_{DD}}{V_{DD} - V_{th}},\ R = R_{ext}\parallel R_{pu,int}$$

**Trin 1.** Vælg kredsløb og skriv $V_{DD}$ og C. **Trin 2.** For debounce: skriv prelletid og Schmitt-tærsklerne (min og maks.). Kredsen har kontakten til GND, R1 som pull-up og R2 i serie med C til Schmitt-indgangen (U1031). **Trin 3.** For reset: skriv ønsket reset-tid, tærskel og eventuel intern pull-up. **Trin 4.** Læs tiderne og simuleringen. Værste tilfælde bruger $V_{T-,max}$ for tryk og $V_{T+,min}$ for slip, og begge tider skal være længere end prelletiden.

#### Eksempel på brug: debounce af en trykknap

Skriv prelletiden (fx 10 ms), $V_{DD}$, C og Schmitt-indgangens tærskler med min/maks. Programmet regner tryk- og sliptid i værste tilfælde ($V_{T-,max}$ for tryk og $V_{T+,min}$ for slip) og simulerer en prellende kontakt. Begge tider skal være længere end prelletiden. Kontrol: med 10 ms prel giver simuleringen 2 skift i både motor og ngspice (19,5 ms og 61,1 ms).

<a id="s13-5"></a>
### 13.5 Eksport

SPICE-netliste for I²C-bussen, RS-485 fail-safe (.op) eller CAN (.ac), niveauskifteren og RC-debounce/reset. BOM med R10xx/C10xx/Q10xx og C-header med `EE_DIO_*`.

<a id="s13-6"></a>
### 13.6 Nøjagtighed og verifikation

| Kontrol | Motor | ngspice |
|---|---|---|
| I²C Fm, 150 pF, R_p = 1,87 kΩ: stigetid 30–70 % | 237,7 ns | 237,7 ns |
| RS-485 fail-safe (E96): tomgangs-V_AB | 252,82 mV | 252,8 mV |
| Niveauskifter 3,3/5 V, 400 kbit/s: stigetid høj side | 737 ns | 780 ns |
| RC-debounce med prellende kontakt (10 ms prel) | 2 skift | 2 skift (19,5 ms og 61,1 ms) |
| Fuzz-test af alle 11 analyser, 80 000 runder med tilfældige og ugyldige værdier | 0 fejl og ingen FPU-undtagelser | |

Samlet vurdering:

| Modul | Hvad er beregnet | Kontrolleret mod | Opnået overensstemmelse | Hvad nøjagtigheden afhænger af |
|---|---|---|---|---|
| 10 I²C, RS-485, CAN | Pull-up-vindue, stigetid, fail-safe-bias | ngspice | 237,7 ns og 252,8 mV begge steder | Busens samlede kapacitet |
| 10 Niveauskifter, debounce | Stigetid, antal skift | ngspice | Motor er konservativ (737 mod 780 ns høj side, 747 mod 565 ns lav side); 2 skift begge steder | MOSFET'ens hjælp under opladning er ikke med i motoren |

---

<a id="kap14"></a>
## 14. Modul 11: Batteri, energy harvesting og lavenergibudget

**Formål.** Levetid for batteridrevne enheder, dimensionering af bufferkondensatorer til pulslast og opsætning af ladeIC, NTC-vindue og underspændingsbeskyttelse.

**Under-faner:** *Strømprofil & levetid*, *Pulslast & peak-shaving* og *Ladning, NTC & UVLO*.

<a id="s14-1"></a>
### 14.1 Strømprofil og levetid

Tabel med op til 10 driftstilstande (navn, strøm, varighed og interval). Interval 0 markerer grundtilstanden (fx deep sleep), som fylder resten af tiden. Resultat: I_avg på last- og batterisiden (lineær regulator eller switch-regulator med η og I_Q), energi pr. cyklus i µJ og mWh, og hver tilstands andel af ladningen som søjlediagram.

Kapacitet og levetid: Li-ion, LiFePO4, LiSOCl2, NiMH og alkaline med nominel spænding, driftsområde og temperaturfaktor (interpoleret mellem −40 og 85 °C). Selvafladningen fordobles pr. 10 °C over 20 °C. Levetiden løses eksakt for konstant last plus eksponentiel selvafladning og vises i timer, dage og år sammen med en kurve over restladningen.

| Gruppe | Felter |
|---|---|
| Batteri | Kemi, Kapacitet pr. celle, celler, Driftstemperatur, Selvafladning ved 20 °C, Reserve (ældning) |
| Regulator mellem batteri og last | Type (lineær/switch), Lastens spænding, Virkningsgrad η (0-1), Regulatorens I_Q |
| Tabel | Tilstande med navn, strøm, varighed og interval; knapperne **Tilføj tilstand** og **Fjern markeret tilstand** |

**Trin 1.** Opret driftstilstandene med **Tilføj tilstand**. Giv én tilstand interval 0 (grundtilstanden).
**Trin 2.** Vælg regulatortype.

$$d_k = \frac{t_k}{T_k} \qquad d_0 = 1 - \sum d_k \qquad I_{last,avg} = \sum I_kd_k \qquad I_{bat}^{lin} = I_{last} + I_Q \qquad I_{bat}^{sw} = \frac{I_{last}V_{last}}{\eta V_{bat}} + I_Q$$

**Trin 3.** Vælg kemi, kapacitet, temperatur, selvafladning og reserve.

$$Q_0 = C_{nom}N_pk_T(T)(1 - \text{reserve}) \qquad \frac{dQ}{dt} = -I_{bat} - \lambda Q \qquad t_{liv} = \frac{\ln(1 + \lambda Q_0/I)}{\lambda}\quad(\lambda\to0:\ t_{liv} = Q_0/I)$$

**Trin 4.** Læs $I_{avg}$, energi pr. cyklus, levetiden og søjlediagrammet. Søjlerne viser straks, hvilken tilstand der skal optimeres først.

#### Eksempel på brug: budget for en LoRa-sensor

Opret tilstandene i tabellen, fx *Måling* (5 mA i 20 ms hvert 60. s), *Send* (40 mA i 100 ms hvert 600. s) og *Deep sleep* med interval 0 (grundtilstand). Vælg regulatortype og kemi, skriv driftstemperatur, selvafladning og reserve, og læs $I_{avg}$, energi pr. cyklus og levetiden i år. Søjlediagrammet viser straks, hvilken tilstand der bruger mest ladning; det er den, der skal optimeres først. Ved lav temperatur falder kapaciteten, og ved høj temperatur stiger selvafladningen (fordobling pr. 10 °C over 20 °C).

<a id="s14-2"></a>
### 14.2 Pulslast & peak-shaving

> **Etape 15:** *Brug fælles worst-case-indstillinger* er slået til som standard. Så er kondensatorens minus-tolerance C-tolerance + |TK|·ΔT_max (standard 5 % + 200 ppm/K · 65 K = 6,3 %). Fjern fluebenet for at skrive en egen tolerance, fx −20 % for elektrolyt som i kontroleksemplet. Se [2.4](#s2-4).

ΔV = I_peak·R_int uden kondensator. Med kondensator findes mindste C og største ESR, så V_min holder sig over V_brownout, og den anbefalede værdi tager højde for tolerancen. En eksakt stykvis eksponentiel simulering af den stationære periode giver V_min, batteriets spidsstrøm og genopladningen.

| Gruppe | Felter |
|---|---|
| Batteri og last | V_oc (ved slutningen), Indre modstand R_int, Hvilestrøm (inkl. læk), Ekstra strøm i pulsen, Pulsvarighed, Periode, Brown-out-grænse |
| Kondensator (C1101) | Type, ESR, Tolerance (minus), Valgt C (0 = anbefalet), E-serie for C |

$$\Delta V_{uden\ C} = I_{peak}R_{int} \qquad \Delta V(t) = \Delta I\left[R_p + (R_{int} - R_p)(1 - e^{-t/\tau})\right],\ R_p = R_{int}\parallel\text{ESR},\ \tau = C(R_{int} + \text{ESR})$$

**Trin 1.** Skriv batteriets $V_{oc}$ ved slutningen af levetiden og $R_{int}$ ved den laveste temperatur. **Trin 2.** Skriv pulsen og brown-out-grænsen. **Trin 3.** Vælg kondensatortype, ESR og tolerance. **Trin 4.** Læs $C_{min}$, $\text{ESR}_{max}$, anbefalet $C_{nom} \ge C_{min}/(1 - tol)$, $V_{min}$, spidsstrømmen og simuleringen.

> **BEMÆRK:** $R_{int}$ stiger ved kulde og ved lav ladetilstand. Dimensionér efter værste temperatur.

#### Eksempel på brug: radiopuls fra et batteri med høj indre modstand

**Opgave (standardværdier).** 3,3 V, $R_{int}$ = 15 Ω, 120 mA ekstra i 2 ms, 330 µF med −20 % tolerance og ESR 100 mΩ.

**Resultat (programmet).** $V_{min}$ = 2,582 V (ngspice 2,5818 V), og batteriets spidsstrøm er 47,87 mA. Uden kondensator ville faldet være $I_{peak}R_{int}$, og spændingen ville ligge langt under brown-out-grænsen. Dimensionér efter den laveste temperatur, hvor $R_{int}$ er størst.

<a id="s14-3"></a>
### 14.3 Ladning, NTC & UVLO

> **Etape 15:** Worst-case-rækker for ladestrømmen fra $R_{prog}$ og lade-IC'ens $T_j$ ved $T_{max}$. UVLO'ens modstands- og $V_{ref}$-tolerance kommer fra de fælles indstillinger, når *Brug fælles worst-case-indstillinger* er slået til (standard); $I_{hys}$-tolerancen er altid modulets egen. Se [2.4](#s2-4).

R_prog for ladeIC'er med I = K/R_prog (MCP73831, TP4056, LTC4054, bq2407x eller egen K), effekt og T_J i IC'en. NTC-deler (R_T1 og R_T2) løses, så skiftepunkterne ved 0/10/45/60 °C rammer IC'ens tærskler, og de faktiske skiftetemperaturer med E-serie-værdier vises. UVLO med hysterese som komparator med feedback-modstand eller som EN-ben med hysterese-strømkilde eller -dræn, med værste tilfælde over R- og V_ref-tolerance.

**Trin 1 – Ladestrøm.** Vælg ladeIC (eller skriv K), ladestrøm, $V_{in}$, $V_{bat}$, $R_{thJA}$ og $T_a$. Læs $R_{prog}$, effekt og $T_J$.

$$R_{prog} = \frac{K}{I_{lad}}\quad(\text{fx MCP73831: } K = 1000\ \text{V})$$

**Trin 2 – NTC-vindue (JEITA).** Skriv NTC'ens R25 og β (25/85). Læs R_T1 og R_T2 og de faktiske skiftetemperaturer.

$$a = \frac1k - 1\ (k = V_{TS}/V_{ref}) \qquad R_{T1} = \frac{a_k - a_v}{1/R_k - 1/R_v} \qquad \frac{1}{R_{T2}} = \frac{a_k}{R_{T1}} - \frac{1}{R_k}$$

**Trin 3 – UVLO.** Vælg metode (komparator eller EN-ben med hysterese-strøm), skriv $V_{start}$, $V_{stop}$, $V_{ref}$/EN-tærskel, komparatorens $V_{OH}$ eller $I_{hys}$, og tolerancerne. Læs modstandene og værste tilfælde.

$$\text{EN-ben: } R_1 = \frac{V_{start} - V_{stop}}{I_{hys}} \qquad \text{kilde: } R_2 = \frac{R_1V_{th}}{V_{start} - V_{th}} \qquad \text{dræn: } R_2 = \frac{R_1V_{th}}{V_{stop} - V_{th}}$$

**Worst-case (Etape 14).** UVLO-rækkerne bruger den fælles motor. Modulets tolerancer for R og $V_{ref}$ gælder stadig; nyt er feltet **I_hys-tolerance** (standard 10 %, kun EN-metoderne) og den fælles TK for R og $V_{ref}$ over temperaturområdet. Rækkerne viser afvigelsen i procent og det største bidrag. Standardeksemplet (komparator) giver $V_{start}$ = 3,195 … 3,422 V og $V_{stop}$ = 2,899 … 3,118 V uden overlap.

#### Eksempel på brug: ladestrøm, JEITA-vindue og UVLO

**Ladestrøm.** En MCP73831 ($K$ = 1000 V) med 500 mA ladestrøm kræver $R_{prog}$ = 2 kΩ (*håndregning*). Programmet viser også effekten og $T_J$ i ladeIC'en.

**NTC-vindue.** Skriv NTC'ens R25 og β; programmet finder $R_{T1}$ og $R_{T2}$, så skiftepunkterne rammer IC'ens tærskler, og viser de faktiske skiftetemperaturer med E-serie-værdier. Kontrol: med 5,11 k / 28,7 k og β 3435 er $V_{TS}/V_{ref}$ 73,74 % ved 0 °C og 34,57 % ved 60 °C (ngspice: 73,744 % / 34,573 %).

**UVLO.** Standardeksemplet med komparator (1 M / 604 k / 10 M) starter ved 3,3068 V og stopper ved 3,0068 V. Worst-case giver $V_{start}$ = 3,195 … 3,422 V og $V_{stop}$ = 2,899 … 3,118 V uden overlap, så hysteresen holder også med tolerancer.

<a id="s14-4"></a>
### 14.4 Eksport

SPICE (batteri med R_int og kondensator med ESR under pulslast, og NTC-deler som .dc-temperatursweep plus UVLO som .tran med rampe), BOM med R11xx/C11xx/U11xx/RT1101 og C-header med `EE_BAT_*`.

<a id="s14-5"></a>
### 14.5 Nøjagtighed og verifikation

Alle værdier er programmets standardindstillinger.

| Kontrol | Motor | ngspice |
|---|---|---|
| Pulslast (3,3 V, R_int 15 Ω, 120 mA i 2 ms, 330 µF −20 %, ESR 100 mΩ): V_min | 2,582 V | 2,5818 V |
| Samme: batteriets spidsstrøm (V_oc − V_min)/R_int | 47,87 mA | 47,88 mA |
| NTC-deler (R_T1 5,11 k, R_T2 28,7 k, β 3435): V_TS/V_ref ved 0 °C / 60 °C | 73,74 % / 34,57 % | 73,744 % / 34,573 % |
| UVLO med komparator (1 M/604 k/10 M): start / stop | 3,3068 V / 3,0068 V | 3,3079 V / 3,0054 V (kontaktmodel med ±0,5 mV hysterese og tidsskridt) |
| Fuzz-test af alle fem analyser, 4 × 20 000 runder med tilfældige og ugyldige værdier | 0 fejl og ingen FPU-undtagelser | |

Samlet vurdering:

| Modul | Hvad er beregnet | Kontrolleret mod | Opnået overensstemmelse | Hvad nøjagtigheden afhænger af |
|---|---|---|---|---|
| 11 Strømprofil og levetid | I_avg, energi, levetid | Håndregning (eksakt løsning af dQ/dt = −I − λQ) | Eksakt for modellen | Kemitabellens temperaturfaktor og selvafladning er typiske værdier; kapacitetens afhængighed af strømmens størrelse (Peukert) og ældning ud over reserven er ikke med |
| 11 Pulslast | C_min, ESR_max, V_min, spidsstrøm | ngspice .tran | 0,2 mV på V_min; motorens simulering ved C_min rammer V_brownout eksakt | Konstant R_int; i virkeligheden stiger R_int ved kulde og afladning |
| 11 NTC og UVLO | R_T1/R_T2, skiftetemperaturer, start/stop-spænding | ngspice .dc og .tran | 0,004 % på deleren; 1,5 mV på UVLO-tærsklerne | NTC-β og ladeIC'ens tærskeltolerance |

---

<a id="kap15"></a>
## 15. Modul 12: Kontrolteori, PID og faselåst sløjfe (PLL)

**Formål.** Designe en PID-regulator analogt og digitalt med koefficienter til firmware, og designe et passivt PLL-loopfilter.

**Under-faner:** *PID-regulator* og *PLL loop-filter*.

<a id="s15-1"></a>
### 15.1 PID-regulator

P, PI eller PID fra K_p/K_i/K_d eller K_p/T_i/T_d, med derivatfilter T_f = T_d/N. Analog realisering med én op-amp (R1, R2, C1, C2 og R_d for derivatfilteret) plus inverter, løst eksakt og afrundet til E-serie; de realiserede K_p, K_i, K_d og T_f vises. Digital realisering med Tustin eller Backward Euler ved f_s, med koefficienter b0–b2 og a1–a2 klar til C. Lukket sløjfe mod 1. eller 2. ordens proces med dødtid: step-respons (analog, E-serie og digital med ZOH), oversving, stigetid og indsvingningstid, Bode-plot af regulator og sløjfe, fase- og forstærkningsmargin. SIMC-knappen foreslår en startindstilling.

| Gruppe | Felter |
|---|---|
| Regulator | Type (P/PI/PID), Parametrisering (parallel/standard), K_p, K_i, K_d, T_i, T_d, Derivatfilter N, knappen **SIMC-tuning fra procesmodellen** |
| Procesmodel | Model (1./2. orden), Forstærkning K, Tidskonstant τ, Egenfrekvens f_n, Dæmpning ζ, Dødtid θ |
| Digital regulator | Samplingfrekvens f_s, Diskretisering (Tustin/Backward Euler), **Aktuatorbegrænsning med anti-windup**, U_min, U_max (Etape 12) |
| Analog op-amp-realisering | R1201 (indgang), E-serie R, E-serie C |
| Simulering | Simuleringstid (0 = auto) |

$$C(s) = K_p + \frac{K_i}{s} + \frac{K_ds}{T_fs + 1} \qquad K_i = \frac{K_p}{T_i},\ K_d = K_pT_d,\ T_f = \frac{T_d}{N}$$
$$G(s) = \frac{K}{\tau s + 1}e^{-\theta s}\quad\text{eller}\quad G(s) = \frac{K\omega_n^2}{s^2 + 2\zeta\omega_ns + \omega_n^2}e^{-\theta s}$$

**Trin 1.** Beskriv processen. **Trin 2.** Tryk **SIMC-tuning** for en startindstilling efter Skogestads regler, eller skriv parametrene selv. **Trin 3.** Skriv $f_s$ og vælg diskretisering. **Trin 4.** Skriv R1201 og E-serier for den analoge realisering; læs R1, R2, C1, C2, R_d og de realiserede parametre (løsningen kræver reelle nulpunkter i regulatoren). **Trin 5.** Sammenlign step-responsen for analog, E-serie og digital regulator, og læs oversving, stigetid, indsvingningstid og marginer i Bode-plottet.

$$Z_{in} = R_1\parallel\left(R_d + \frac{1}{sC_1}\right),\quad Z_f = R_2 + \frac{1}{sC_2}$$
$$\text{Tustin: } s = \frac2T\frac{1 - z^{-1}}{1 + z^{-1}} \qquad \text{Backward Euler: } s = \frac{1 - z^{-1}}{T}$$
$$u[k] = B_0e[k] + B_1e[k-1] + B_2e[k-2] - A_1u[k-1] - A_2u[k-2]$$

Den digitale sløjfe medregner ZOH-forsinkelsen $(1 - e^{-j\omega T})/(j\omega T)$.

**Aktuatorbegrænsning og anti-windup (Etape 12).** Slå **Aktuatorbegrænsning med anti-windup** til, og skriv aktuatorens grænser U_min og U_max (fx 0 og 1 for en PWM-duty, eller 0 og 1,5 som standard). Den digitale simulering klipper så $u$, og step-plottet viser både forløbet med anti-windup og det samme forløb uden (**Digital uden anti-windup**). Tabellen viser grænserne, om udgangen rammer dem, oversving og indsvingningstid uden anti-windup, og en advarsel, hvis slutværdien kræver et $u$ uden for grænserne.

Regulatoren køres på struktureret form med separate tilstande for I- og D-delen, og anti-windup er betinget integration: når $u$ ligger uden for grænserne, og integraltrinnet ville skubbe den længere ud, beholdes det gamle integral. Til sidst klippes $u$.

$$i[k] = i[k-1] + c_0e[k] + c_1e[k-1] \qquad d[k] = d_Ad[k-1] + d_B(e[k] - e[k-1]) \qquad u = K_pe[k] + i[k] + d[k]$$
$$\text{Tustin: } c_0 = c_1 = \frac{K_iT}{2},\ d_A = \frac{2T_f - T}{2T_f + T},\ d_B = \frac{2K_d}{2T_f + T} \qquad \text{Backward Euler: } c_0 = K_iT,\ c_1 = 0,\ d_A = \frac{T_f}{T_f + T},\ d_B = \frac{K_d}{T_f + T}$$

Uden mætning giver formen præcis samme $u$ som differensligningen med B og A (kontrolleret til $10^{-12}$ for PI og PID med begge diskretiseringer). C-headeren indeholder nu grænserne, koefficienterne og en færdig funktion:

```c
#include "eesuite_config.h"

/* fra headeren: EE_CTRL_U_MIN, EE_CTRL_U_MAX, EE_CTRL_KP,
   EE_CTRL_I_C0, EE_CTRL_I_C1, EE_CTRL_D_A, EE_CTRL_D_B */
typedef struct { float i, d, e1; } ee_ctrl_state_t;   /* (står i headeren) */

static ee_ctrl_state_t pid = {0};

void control_isr(void)              /* kaldes med f_s */
{
    float e = setpoint - read_sensor();
    float u = ee_ctrl_step(&pid, e); /* klippet til [U_MIN, U_MAX] */
    set_actuator(u);
}
```

Er begrænsningen ikke slået til, skrives `EE_CTRL_U_MIN`/`EE_CTRL_U_MAX` som ±1e30 med en kommentar om, at de skal erstattes af aktuatorens område. Differensligningens `EE_CTRL_B0`…`EE_CTRL_A2` er bevaret til brug uden begrænsning.

| Eksempel (standardværdier, 0 ≤ u ≤ 1,5) | Oversving | Indsvingning (2 %) |
|---|---|---|
| Digital uden anti-windup | 3,83 % | 1,68 s |
| Digital med anti-windup (`ee_ctrl_step`) | 0,21 % | 1,08 s |
| C-test af `ee_ctrl_step()` mod eksakt diskretiseret proces (gcc -std=c99 -Wall -Wextra -pedantic) | 0,21 % / 3,83 % | 1,08 s / 1,68 s |

> **BEMÆRK:** Den tidligere anbefaling (Etape 10–11) om at klippe $u$ og gemme den klippede værdi i differensligningens historik virker for PI, men for PID med derivatfilter forvrænger den D-delens tilstand og giver et langsomt forløb. Brug `ee_ctrl_step()`.

> **ADVARSEL:** Test altid den digitale regulator med aktuatorens rigtige grænser, før den bruges på et anlæg. Grænserne gælder kun den digitale simulering; den analoge op-amp-regulator mættes ved forsyningen og har brug for sin egen anti-windup (fx en zenerdiode over C1202).

#### Eksempel på brug: temperaturregulering med PWM-aktuator

**Opgave.** En varmeplade styres med PWM (0–100 % duty) og har en procesmodel med forstærkning, tidskonstant og dødtid fra en stepmåling.

1. Vælg 1. ordens model med dødtid, og skriv K, τ og θ fra målingen.
2. Tryk **SIMC-tuning fra procesmodellen** for en startindstilling.
3. Skriv samplingfrekvensen, vælg Tustin, slå **Aktuatorbegrænsning med anti-windup** til, og sæt U_min = 0 og U_max = 1.
4. Sammenlign forløbene med og uden anti-windup i step-plottet, og læs fase- og forstærkningsmargin i Bode-plottet.
5. Eksportér C-headeren og kald `ee_ctrl_step()` i interrupt-rutinen.

**Kontrol (standardværdier, 0 ≤ u ≤ 1,5).** Uden anti-windup: 3,83 % oversving og 1,68 s indsvingning. Med anti-windup (`ee_ctrl_step`): 0,21 % og 1,08 s.

<a id="s15-2"></a>
### 15.2 PLL loop-filter

Passivt loopfilter af 2. orden (C1, C2, R2) og 3. orden (+R3, C3) fra I_CP, K_VCO, f_PFD, f_VCO, ønsket f_c og fasemargin (Banerjees metode; i 3. orden vælges C1, så C3 bliver størst mulig). Afrunding til E-serie og den faktiske f_c og fasemargin med de afrundede værdier. Referencespur fra charge-pump-læk, fraktional-spur ved Fractional-N, åben og lukket sløjfe i Bode-plot, og låsetid efter et frekvensspring fra den lineære model af hele sløjfen.

| Gruppe | Felter |
|---|---|
| PLL | Loop-filter (2. eller 3. orden), Charge-pump I_CP, K_VCO, f_PFD (reference/R), f_VCO (udgang) |
| Design | Sløjfebåndbredde f_c, Fasemargin φ_m, T31 = T3/T1 (3. orden), E-serie R, E-serie C |
| Spur og låsetid | CP-læk I_læk, Frekvensspring Δf, Låsetolerance |

$$L(s) = \frac{K_\varphi K_{VCO}Z(s)}{Ns} \qquad Z(s) = \frac{1 + sT_2}{s(A_2s^2 + A_1s + A_0)},\ T_2 = R_2C_2$$
$$T_1 = \frac{\sec\varphi - \tan\varphi}{\omega_c},\quad T_2 = \frac{1}{\omega_c^2T_1},\quad C_1 = A_0\frac{T_1}{T_2},\quad C_2 = A_0 - C_1,\quad R_2 = \frac{T_2}{C_2}$$
$$\text{spur} = 20\log_{10}\frac{K_{VCO}I_{læk}|Z(j\omega_{PFD})|}{f_{PFD}}\ \text{dBc}$$

**Trin 1.** Vælg loopfilterets orden og skriv $I_{CP}$, $K_{VCO}$ (fx 30 MHz/V skrives `30M`), $f_{PFD}$ og $f_{VCO}$. $N = f_{VCO}/f_{PFD}$; et ikke-helt $N$ betyder Fractional-N. **Trin 2.** Skriv $f_c$, fasemargin og (for 3. orden) $T_{31} = T_3/T_1$. 3. orden tilføjer R3 og C3, som dæmper referencespurs ekstra; programmet vælger det C1, der giver den største C3 (mindste R3 og dermed mindst termisk støj). **Trin 3.** Vælg E-serier og læs komponenterne og den faktiske $f_c$ og fasemargin. **Trin 4.** Skriv CP-læk, frekvensspring og låsetolerance, og læs referencespur, fraktional-spur og låsetid.

> **TIP:** $f_c$ bør være højst $f_{PFD}/10$, og fasemarginen typisk 45–60°. Højere $f_c$ giver hurtigere låsning og mindre VCO-fasestøj tæt på bæreren, men dårligere dæmpning af referencespurs.

#### Eksempel på brug: 2,4 GHz-syntese fra 10 MHz

Med $f_{PFD}$ = 10 MHz og $f_{VCO}$ = 2,4 GHz er N = 240 (heltal, altså Integer-N). Sløjfebåndbredden bør højst være $f_{PFD}/10$ = 1 MHz; vælg fx 100 kHz og 50° fasemargin, og 3. orden for ekstra dæmpning af referencespurs. Programmet giver C1, C2, R2, R3 og C3 i E-serie, den faktiske $f_c$ og fasemargin, referencespur fra CP-læk og låsetiden. Kontrol (3. orden): $|Z(f_{PFD})|$ = 5,407 Ω i både motor og ngspice, $f_c$ = 99,7 kHz, og et spring på 10 MHz giver 2,864 MHz oversving i begge.

<a id="s15-3"></a>
### 15.3 Eksport

SPICE af den analoge PID i lukket sløjfe (.tran) og regulatoren alene (.ac), og af PLL-loopfilteret (.ac for Z(jω)) og hele sløjfen som lineær fasemodel (.tran). BOM med R12xx/C12xx/U1201 og C-header med `EE_CTRL_*` (inkl. `EE_CTRL_U_MIN`/`EE_CTRL_U_MAX` og `ee_ctrl_step()`) og `EE_PLL_*`.

> **BEMÆRK:** ngspice i batch-tilstand (`ngspice -b`) udfører kun `.meas` for én analysetype pr. kørsel. Derfor er `.ac`-linjerne i Modul 12-netlisterne kommenteret ud; fjern `*` foran dem og sæt `*` foran `.tran`-linjerne for at køre AC-analysen. I LTspice er det også kun én analyse ad gangen.

<a id="s15-4"></a>
### 15.4 Nøjagtighed og verifikation

Alle værdier er programmets standardindstillinger.

| Kontrol | Motor | ngspice |
|---|---|---|
| PID i lukket sløjfe (E-serie, op-amp 10 MHz, dødtid 50 ms): y_max | 1,0006 | 1,00062 |
| PID-regulatoren alene: \|C(j·0,596 Hz)\| | 2,0880 (håndregning) | 2,0883 |
| PLL 3. orden (E96/E12): \|Z(f_PFD = 10 MHz)\| | 5,407 Ω | 5,407 Ω |
| PLL: sløjfeforstærkning ved 100 kHz ud fra ngspice' \|Z\| = 1001,7 Ω | f_c = 99,7 kHz | \|L\| = 0,997 ved 100 kHz |
| PLL: 10 MHz-spring, oversving / slutværdi | 2,864 MHz / 10 MHz | 2,864 MHz / 10,000 MHz |
| Fuzz-test af alle fem analyser, 4 × 20 000 runder med tilfældige og ugyldige værdier | 0 fejl og ingen FPU-undtagelser | |
| Anti-windup (Etape 12): struktureret form uden mætning mod differensligningen B/A, PI og PID, Tustin og Backward Euler | Største forskel < 10⁻¹² | |
| Anti-windup, standardværdier, 0 ≤ u ≤ 1,5: oversving / t_s med og uden anti-windup | 0,21 % / 1,08 s og 3,83 % / 1,68 s | C-test af `ee_ctrl_step()` fra den eksporterede header (gcc -std=c99 -Wall -Wextra -pedantic, ingen advarsler): samme tal |

Samlet vurdering:

| Modul | Hvad er beregnet | Kontrolleret mod | Opnået overensstemmelse | Hvad nøjagtigheden afhænger af |
|---|---|---|---|---|
| 12 PID | Analog realisering, digitale koefficienter, step-respons, marginer | ngspice (op-amp 10 MHz) og håndregning | y_max 1,0006 begge steder; \|C\| 0,01 % | Lineær model: aktuatormætning og integrator-windup er ikke med |
| 12 PLL | Loopfilter, f_c, fasemargin, spurs, låsetid | ngspice .ac og .tran af fasemodellen | \|Z\| eksakt; oversving 2,864 MHz begge steder | Lineær fasemodel: cycle slips ved store spring, VCO-ulinearitet og CP-mismatch er ikke med; spur-estimatet tæller kun læk |

---

<a id="kap16"></a>
## 16. Kendte begrænsninger

EE-Suite Pro er et beregnings- og planlægningsværktøj. Dette kapitel samler alt, hvad du skal vide om, hvor modellerne holder op med at gælde: forbehold ved sikkerheds- og certificeringskritiske beregninger, funktioner der bevidst ikke er implementeret, modelantagelser pr. modul og platformsbegrænsninger. Læs det, før resultaterne bruges i et produkt.

<a id="s16-1"></a>
### 16.1 Sikkerheds- og certificeringsforbehold

> **ADVARSEL:** EE-Suite Pro er et beregnings- og planlægningsværktøj. Det erstatter ikke databladet, en målt prototype, en akkrediteret måling eller en godkendelse efter en standard. Kontrollér altid kritiske værdier, før de bruges i et produkt.

#### Modul 5: normtabeller for isolation

> **ADVARSEL – vigtigt om normtabellerne:** Tabellerne i Modul 5 er skrevet ind ud fra sekundære kilder (applikationsnoter og oversigter) og krydstjekket mod hinanden. De er ikke kontrolleret mod de købte standarder. Kontrollér tallene mod den gældende udgave af standarden, før de bruges til konstruktion, godkendelse eller certificering.

Forbeholdet gælder alle fire grundlag i Modul 5:

| Standard | Område | Grundlag i programmet |
|---|---|---|
| IEC 62368-1 | IT- og audio/video-udstyr | IEC 60664-1 tabel F.1, F.2 og F.4 |
| IEC 60601-1 | Medicinsk elektrisk udstyr | MOOP efter IEC 60664-1; MOPP efter tabel 12, 13, 14 og 15; højdekorrektion efter tabel 8 |
| IEC 61010-1 | Måle-, styre- og laboratorieudstyr | Egne tabeller med højdekorrektion |
| IPC-2221B | Printdesign generelt | Tabel 6-1, kategori B1–B4 og A5–A7 |

Der er flere grunde til forsigtighed:

- Standarderne revideres løbende, og værdierne kan ændre sig mellem udgaver.
- Mange standarder har særregler for bestemte komponenter (optokoblere, transformere, Y-kondensatorer), som en generel tabel ikke dækker.
- Interpolation mellem tabelrækker er tilladt i nogle standarder og ikke i andre.
- En godkendelse afhænger af hele produktets konstruktion, ikke kun af afstande på printet.

Anbefalet brug:

1. Brug modulet til tidlig planlægning af layoutet og til at forstå, hvilke parametre (spænding, forureningsgrad, materialegruppe, højde) der driver kravet.
2. Læg en margin til, fx 10–20 %, fordi fræsetolerancer og lodning kan mindske afstanden i produktionen.
3. Få afstandene kontrolleret af testhuset eller en certificeringsansvarlig mod den købte standard, før printet frigives.

> **BEMÆRK:** Paschen-beregningen giver 5035 V for luft ved 1 mm og 1 atm. Målte værdier er typisk ca. 4,5 kV, så formlen er konservativt høj i dette område. Brug den til at sammenligne gasser og højder, ikke til at fastsætte en sikkerhedsafstand.

#### Modul 4 og Modul 6: præ-compliance-estimater

> **ADVARSEL:** Udstrålingsmodellerne i Modul 4 (DM-sløjfe og CM-kabel) er førsteordens estimater til at sammenligne designvalg. De erstatter ikke en måling i et akkrediteret EMC-laboratorium og kan ikke bruges til at erklære overensstemmelse med CISPR 32 eller FCC Part 15.

- **Modul 4, udstråling:** brug kurverne til at finde de største bidrag og til at vurdere margin tidligt i forløbet.
- **Modul 4, ESD:** kilden skalerer 4 kV-bølgeformen lineært med spændingen. Luftudladning bruger samme bølgeform; den reelle luftudladning varierer meget mere. Simuleringen er en designhjælp, ikke en IEC 61000-4-2-test.
- **Modul 6, link budget:** to-stråle-modellen forudsætter plan, perfekt reflekterende jord og gælder langt fra antennerne. Fade margin og rækkevidde er planlægningsværdier, ikke garanterede værdier, og radiogodkendelse (fx ETSI- eller FCC-regler for udstrålet effekt) kræver måling.
- **Modul 6, impedanstilpasning:** kilde og last regnes som R i serie med en fast L eller C uden for $f_0$, og komponent-Q er konstant over frekvens. Kontrollér tilpasningen med en netværksanalysator på det færdige print.

#### Generelt ansvarsforbehold

Programmets forfattere påtager sig intet ansvar for konstruktioner, der er baseret på programmets tabeller og beregninger. Den, der konstruerer produktet, har ansvaret for at kontrollere resultaterne mod datablade, standarder og målinger. [Kapitel 11](#kap11) gennemgår alle kendte modelantagelser og begrænsninger.

<a id="s16-2"></a>
### 16.2 Bevidste udeladelser

| Funktion | Status | Begrundelse | Anbefalet alternativ |
|---|---|---|---|
| Fliege-notch (Modul 1) | **Ikke implementeret** | Den præcise kobling kunne ikke verificeres ud fra kilderne, og en topologi, der måske er forkert, leveres ikke | Notch-filtre laves i stedet med Twin-T (bootstrap-Q) eller med KHN/Tow-Thomas-biquad. Begge dele er verificeret i ngspice |
| Average current mode (Modul 3) | Ikke modelleret | Kompensationen gælder voltage mode og peak current mode (Ridley) | Brug controllerens applikationsnote |
| CM-støj (Modul 4, ledningsbåren EMI) | Ikke modelleret | Kun DM-støj ved LISN; hver harmonisk for sig (ingen QP-detektor) | Byg en CM-drossel i fanen CM-drossel og mål på en LISN |
| Touchstone-import (Modul 6) | Ikke muligt | Kilde og last regnes som R i serie med en fast L eller C uden for f0. En målt S-parameterfil (Touchstone) kan ikke indlæses | Aflæs Z_S og Z_L ved f0 fra målingen; kontrollér båndbredden på netværksanalysator |
| Anti-windup-grænser i C-headeren (Modul 12) | **Tilføjet i Etape 12** | — | `EE_CTRL_U_MIN`/`EE_CTRL_U_MAX` og `ee_ctrl_step()` med betinget integration (se [kapitel 15](#kap15)) |
| Eksplicit R_par-formel (Modul 8) | **Tilføjet i Etape 12** | — | R_par ved midttemperatur, valgt T0 eller egen værdi med R-linearitetsfejl (se [kapitel 11](#kap11)) |
| Forsyning, udgangssving og støj i aktive filtre (Modul 1) | **Tilføjet i Etape 13** | — | Fanen *Støj & sving* (se [kapitel 4](#kap4)) |
| MOSFET-SOA og inrush (Modul 9) | **Tilføjet i Etape 13** | — | Under-fanen *SOA & inrush* (se [kapitel 12](#kap12)) |
| Komponentdatabase og designrapport | **Tilføjet i Etape 17** | Databasens indbyggede dele er typiske eksempelværdier, ikke garanterede databladsværdier. Rapporten viser modulernes aktuelle tilstand, så en ændring efter sidste beregning slår først igennem ved næste beregning | Kontrollér altid værdierne mod det aktuelle datablad, og gem projektet sammen med rapporten (se [5.5](#s5-5) og [5.6](#s5-6)) |

<a id="s16-3"></a>
### 16.3 Modelantagelser og kompromisser pr. modul

**Modul 1 – Op-amp & aktive filtre**
- **Fliege-notch er ikke implementeret.** Jeg kunne ikke verificere den præcise kobling ud fra kilderne, og jeg vil ikke levere en topologi, der måske er forkert. Notch-filtre laves i stedet med Twin-T (bootstrap-Q) eller med KHN/Tow-Thomas-biquad. Begge dele er verificeret i ngspice.
- Op-amp-modellen er enkeltpolet (A_OL og GBW). Slew rate, udgangssving og indgangens common-mode-område påvirker ikke MNA-analysen. Fra Etape 13 kontrolleres udgangssving og CM-område separat på fanen *Støj & sving*, men kun inden for plotområdet og uden forvrængning før klipning. Støjen regner med kilden ved indgangen kortsluttet.

**Modul 2 – High-Speed PCB & SI**
- SPICE-linjemodellen fastfryser R, L, G og C ved referencefrekvensen. Brug fanen "Tab" for frekvensafhængige tab.
- Feltløseren er kvasistatisk og har ingen dispersion; de lukkede formler for microstrip har dispersion med.
- Koblet stripline har 5,2 % største afvigelse i ekstrem geometri (typisk < 2 %); kontrollér med feltløseren.

**Modul 3 – PDN & Power Electronics**
- I kavitetsmodellen sidder alle kondensatorer ved observationsporten. Spredningsinduktansen til kondensatorer, der står længere væk, skal lægges i L_mount.
- Kompensationen gælder voltage mode og peak current mode (Ridleys model, gyldig op til ca. $f_{sw}/3$). Average current mode er ikke modelleret.
- Den kanoniske boost-model ser bort fra DCR i DC-forstærkningen (amplitude inden for 0,8 % af storsignalmodellen).
- Foster-led i serie er en tilnærmelse, der er god, når kølepladens tidskonstant er meget længere end komponentens.

**Modul 4 – EMC, EMI & ESD**
- Udstrålingsmodellerne (DM-sløjfe og CM-kabel) er førsteordens estimater til at sammenligne designvalg. De erstatter ikke en måling i et EMC-laboratorium.
- ESD-kilden skalerer 4 kV-bølgeformen lineært med spændingen. Luftudladning bruger samme bølgeform; den reelle luftudladning varierer meget mere.

**Modul 5 – High Voltage & Isolation**
- Normtabellerne skal kontrolleres mod de købte standarder (se [16.1](#s16-1)).
- Paschen-formlen er konservativt høj omkring 1 mm i luft (5035 V mod målte ca. 4,5 kV).

**Modul 6 – RF, impedanstilpasning & link budget**
- Kilde og last regnes som R i serie med en fast L eller C uden for f0. En målt S-parameterfil (Touchstone) kan ikke indlæses.
- Komponent-Q regnes konstant over frekvens i programmet. SPICE-netlisten bruger serie-R beregnet ved f0, så de to stemmer eksakt ved f0 og tilnærmet ved andre frekvenser.
- To-stråle-modellen forudsætter plan, perfekt reflekterende jord og gælder langt fra antennerne.

**Modul 7 – Mixed-signal / ADC-frontend**
- S&H-modellen er lineær. Kontaktens ladningsinjektion og den spændingsafhængige R_on er ikke med.
- Oversampling hjælper ikke på INL og andre systematiske fejl.

**Modul 8 – Sensor-interfacing**
- NTC-selvopvarmningen regnes stationært ud fra dissipationskonstanten. Termisk tidskonstant er ikke modelleret.
- R_par bruger β (eller β_eff ved Steinhart-Hart) i formlen; R-linearitetsfejlen regnes mod en ret linje gennem endepunkterne.

**Modul 9 – Diskrete halvledere, magnetik og tidskredsløb**
- MOSFET-netlisten bruger konstante kapaciteter. Plateau og koblingstider passer, men den fulde 0–100 %-kurve afviger i triode-halen.
- Magnetikken regner kun skin-effekt. Nærhedseffekt (proximity) og kernetab er ikke med, og mætning modelleres ikke i SPICE-netlisten.
- SOA & inrush (Etape 13): Z_th afledes af SOA-kurverne ved én V_DS (helst den faktiske V_in); Spirito-effekten ved høj V_DS ligger kun i kurverne. T_C regnes konstant under indkoblingen, R_DS(on) er konstant, og en konstant effekt-last modelleres som P/V over V_UVLO uden konverterens egen soft-start.

**Modul 10 – Digitale interfaces, timing og logikniveauer**
- Største kabellængde for RS-485 og CAN bygger på tommelfingerregler (bitrate·længde og loop-forsinkelse). Tjek altid transceiverens datablad.
- I niveauskifterens simulering hjælper MOSFET'en med at oplade lav side, når høj side drives. Motorens stigetid for lav side (747 ns) er derfor konservativ; ngspice giver 565 ns.

**Modul 11 – Batteri, energy harvesting og lavenergibudget**
- Kemitabellen bruger typiske værdier for temperaturfaktor og selvafladning. Kapacitetens afhængighed af afladestrømmen (Peukert) og ældning ud over reserveprocenten er ikke modelleret. R_int er konstant.

**Modul 12 – Kontrolteori, PID og PLL**
- Aktuatormætning og anti-windup simuleres kun for den digitale regulator (Etape 12). Den analoge regulator er lineær og regnes med ideel op-amp i motoren (SPICE-netlisten har 10 MHz GBW).
- PLL-låsetiden kommer fra den lineære model. Ved store frekvensspring kan en rigtig PLL lave cycle slips og være længere om at låse. Spur-estimatet tæller kun charge-pump-læk, ikke mismatch.
- Anti-windup forudsætter, at processens forstærkning er positiv (som i resten af modulet).

**Værktøjer**
- L-pad er kun tilpasset på indgangssiden (udgangens return loss vises). Bridged-T kræver ens Z_in og Z_out.
- De passive filtre regnes med ideel kilde og ubelastet udgang. Kabelfaldet er rent resistivt (ingen reaktans for AC-kabler).
- Batteriværktøjet er et hurtigestimat uden temperatur og selvafladning; brug Modul 11 til den detaljerede model.

**Fælles worst-case (Etape 14)**
- Tolerance og TK behandles som symmetriske bånd; en komponent med kendt TK-fortegn (fx en NTC eller en diode) modelleres kun, hvor modulet har det indbygget (zenerens TK og diodens V_f). Ældning, lodning og fugt er ikke med.
- Hjørnemetoden er eksakt for monotone funktioner. Ved mere end 12 variable (kun lange spændingsdelere med mange laster) bruges fortegnet af den partielle afledte i nominelpunktet.
- 555'ens egen tidsfejl er typiske databladsværdier, ikke garanterede grænser. NTC-målefejlen forudsætter ratiometrisk ADC og er uden selvopvarmning og kvantisering.
- Filterets $f_c$ i Modul 1 findes med fortegnsmetoden på et gitter. Ved Chebyshev og elliptiske filtre kan rippel give spring, som metoden ikke fanger; rapporten skriver det.
- SOA-$T_j$ i Modul 9 bruger, at $T_j$ er lineær i $T_C$ (4 hjørner af $V_{in}$ og $C_{last}$).
- Modul 5 regner kun arbejdsspændingens tolerance; normtabellerne er stadig trinvise.

<a id="s16-4"></a>
### 16.4 Platform og brugerflade

- Det tidligere CPU-problem er undersøgt. Det opstod kun i en virtuel X-skærm uden vindueshåndtering. Med en almindelig vindueshåndtering (Openbox, 1600×1000) bruger programmet 0 % CPU i hvile og vises korrekt. Venstrepanelerne har nu fast bredde i en scrollboks.
- Programmet maskerer nu FPU-undtagelser på alle platforme, så Windows opfører sig som Linux. GUI'en er testet med undtagelserne slået til, som de er på Windows.
- Projektfiler fra Etape 5, 6, 7 og 8 kan indlæses (og fra Etape 9). Moduler, som filen ikke indeholder, starter med standardværdier.
- GTK2/X11 begrænser kontrolkoordinater til 32767 px. Brugermanualen viser derfor én sektion pr. side.
- Kun Linux/GTK2 er bygget og testet af udvikleren. Windows er brugernes platform; Qt5, Qt6 og macOS/Cocoa er ikke testet.

<a id="s16-5"></a>
### 16.5 Anbefalede arbejdsgange

1. **Uafhængig kontrol i SPICE.** Eksportér netlisten og kør den i ngspice eller LTspice, især når en model har kendte forenklinger (Modul 3, 9, 10 og 12).
2. **Toleranceanalyse.** Brug Monte Carlo i Modul 1, og kontrollér værste tilfælde i Modul 9, 10 og 11, hvor programmet regner med min/max-værdier.
3. **Kalibrér mod feltløseren.** Kør den 2D-feltløser i Modul 2 for usædvanlige geometrier, og bestil en impedanskontrolleret stackup hos fabrikanten.
4. **Pre-compliance-måling.** Brug Modul 4 til at prioritere, og mål tidligt med nærfeltsprober og en LISN.
5. **Standardkontrol.** Lad testhuset kontrollere isolationsafstande mod den købte standard (Modul 5).
6. **Firmwaretest.** Test PID-regulatoren med aktuatorens rigtige grænser; brug `ee_ctrl_step()` fra C-headeren og sæt U_min/U_max i Modul 12 til aktuatorens område.
7. **Datablad først.** Brug altid databladets værste-tilfælde-værdier (fx $\beta_{min}$, $V_{GS(th),max}$, $R_{DS(on)}$ ved høj temperatur).

<a id="s16-6"></a>
### 16.6 Fejlfinding under brug

| Symptom | Årsag | Løsning |
|---|---|---|
| F1 eller **Hjælp** viser kun "Om EE-Suite Pro" uden manual | Du kører en eksekverbar fil fra en ældre etape | Kontrollér **Hjælp → Om**: der skal stå "Etape 17 – komponentdatabase og designrapport". Pak Etape 17 ud i en ny mappe, åbn netop den `.lpi`, byg med **Byg igen** og start den nye `.exe` (se [17.2](#s17-2) og [17.5](#s17-5)) |
| Et felt er rødt | Værdien kan ikke fortolkes eller er uden for området | Hold musen over feltet for at se fejlen. Husk `m` = milli og `M`/`Meg` = mega |
| Resultattabellen viser `—` eller `∞` | Kombinationen giver ingen fysisk løsning (fx division med nul) | Ret indtastningen; FPU-undtagelser er maskeret, så programmet går ikke ned |
| "Termisk løbskhed" | Tabet stiger hurtigere med temperaturen, end kølingen kan fjerne det | Større køleplade, lavere $R_{DS(on)}$ eller lavere strøm |
| `Ctrl+E` eksporterer Modul 1 | Aktiv fane har ingen netliste (Modul 5 og Værktøjer) | Skift til det modul, du vil eksportere |
| ngspice viser ikke `.meas` for AC | Batch-tilstand kører kun én analysetype | Skift `*` mellem `.ac`- og `.tran`-linjerne (se [2.6](#s2-6)) |
| BOM i Excel står i én kolonne | Excel med engelsk listeseparator | Brug **Data → Fra tekst/CSV** og vælg semikolon |
| Grafen er zoomet og kan ikke ses | Zoom er aktiv | Klik i grafen for at nulstille |
| Linux: høj CPU eller kæmpestort vindue | Kørsel uden vindueshåndtering | Kør under en almindelig vindueshåndtering |
| "Åbn som HTML i browser" åbner intet | Systemet har ingen standardbrowser (fx Linux uden `xdg-open`) | Filen er skrevet alligevel; åbn stien fra statuslinjen manuelt, eller brug **Gem HTML-manual...** |
| Projektfil fra en tidligere etape mangler værdier | Nye felter fandtes ikke dengang | Forventet: nye felter starter med standardværdier |

---

<a id="kap17"></a>
## 17. Installation og kompilering

<a id="s17-1"></a>
### 17.1 Fælles forudsætninger

| Komponent | Krav | Bemærkning |
|---|---|---|
| Free Pascal Compiler | 3.2.2 eller nyere | Testet med FPC 3.2.2 |
| Lazarus IDE | 2.2 eller nyere | Testet med Lazarus 3.0 |
| Pakker | `LCL`, `FCL`, `TAChartLazarusPkg` | Følger alle med en standardinstallation af Lazarus. `TAChartLazarusPkg` er allerede angivet som afhængighed i `EESuitePro.lpi` |
| Ressourcefil | `EESuitePro.res` | Genereres automatisk af Lazarus ved første build og skal ikke følge med |
| Skærm | 1280 × 800 eller større anbefales | Programmet skalerer efter skærmens DPI |
| Eksterne værktøjer (valgfrie) | ngspice eller LTspice; en C99-compiler | Kun til uafhængig kontrol af eksporterede filer |

Projektets egenskaber, som du ikke skal ændre:

- Alle units bruger `{$mode objfpc}{$H+}`.
- Hele brugerfladen bygges i kode. `EESuitePro.lpr` sætter `RequireDerivedFormResource := False`, så der kræves ingen `.lfm`-filer.
- `Application.Scaled := True` og projektindstillingen *Scaled* er slået til. Alle mål i brugerfladen går gennem funktionen `Px` i `uUI_ModuleBase.pas`, som skalerer med `Screen.PixelsPerInch / 96`.
- Programmet maskerer alle FPU-undtagelser i `EESuitePro.lpr`, så en ugyldig indtastning giver NaN eller ∞ (vist som `—` eller `∞`) i stedet for en fejldialog:

```pascal
{ Samme FPU-opførsel på Windows som på Linux/GTK }
SetExceptionMask([exInvalidOp, exDenormalized, exZeroDivide, exOverflow,
  exUnderflow, exPrecision]);
```

- Objektfiler lægges i `lib\$(TargetCPU)-$(TargetOS)`, så builds til forskellige platforme ikke blandes.

> **TIP:** Pak altid hele zip-filen ud i en ny, tom mappe. Projektet består af 40 Pascal-units plus `EESuitePro.lpi` og `EESuitePro.lpr`. Mangler blot én fil, stopper oversættelsen med en fejl som `Cannot find uCore_UnitParser`.

<a id="s17-2"></a>
### 17.2 Kompilering på Windows (Win32 / Win64)

Windows er den primære målplatform for brugerne. Udvikleren har bygget og testet på Linux; Windows-vejledningen bygger på projektets indstillinger og Lazarus' standardopførsel.

**Trin 1 – Installér Lazarus.** Hent installationsprogrammet til Windows fra lazarus-ide.org. Vælg 64-bit-udgaven (Win64), medmindre du specifikt skal bruge 32-bit. Installationen indeholder både FPC og alle nødvendige pakker.

**Trin 2 – Pak projektet ud.** Pak `EESuitePro_Etape10.zip` ud i en ny, tom mappe, fx `C:\EESuitePro10`. Undgå at pakke oven i en ældre version.

**Trin 3 – Åbn projektet.** Start Lazarus og vælg **Projekt → Åbn projekt...**. Vælg `C:\EESuitePro10\EESuitePro\EESuitePro.lpi`. Brug ikke "Seneste projekter", hvis listen kan pege på en ældre mappe.

**Trin 4 – Byg rent.** Vælg **Kør → Byg igen (Clean up and build)**. Det sikrer, at ingen gamle objektfiler bliver genbrugt.

**Trin 5 – Kør.** Tryk `F9`. Lazarus laver `EESuitePro.exe` i projektmappen.

**Trin 6 – Kontrollér versionen.** Vælg **Hjælp → Om EE-Suite Pro**. Første linje skal være `EE-Suite Pro 1.0.0 (Etape 17 – komponentdatabase og designrapport)`.

Bygning fra kommandolinjen:

```bat
cd C:\EESuitePro10\EESuitePro
C:\lazarus\lazbuild.exe -B EESuitePro.lpi
REM 32-bit build (kræver at cross-compileren til i386-win32 er installeret):
C:\lazarus\lazbuild.exe -B --cpu=i386 --os=win32 EESuitePro.lpi
```

**High-DPI på Windows.** Projektet har et XP-manifest med `DpiAware = True/PM_V2` (Per-Monitor V2). Windows skalerer derfor ikke programmet som en bitmap; programmet skalerer selv sine kontroller, når det flyttes mellem skærme med forskellig skalering. Ved 150 % skalering bliver felter, kolonner og skrift 1,5 gange større, uden at layoutet bryder.

**FPU-undtagelser på Windows.** Windows maskerer som standard ikke floating point-undtagelser, mens Linux/GTK gør. I en tidligere etape gav en ugyldig indtastning i Modul 2 derfor en "Division by zero"-dialog på Windows. Programmet maskerer nu alle FPU-undtagelser ved start (se [17.1](#s17-1)), så Windows opfører sig som Linux. Hver analyse kontrollerer selv sine resultater og viser en dansk fejlmeddelelse, hvis en indtastning er uden for modellens område. Alle moduler er testet med undtagelserne slået til, som de er på Windows.

> **BEMÆRK:** En debug-build med `-gh` (heaptrc) er fin til udvikling, men skal ikke bruges til normal drift, fordi den gør programmet langsommere og skriver en lækagerapport ved afslutning.

<a id="s17-3"></a>
### 17.3 Kompilering på Linux (GTK2 / Qt5 / Qt6)

Linux med GTK2 er den platform, projektet er bygget og testet på (Lazarus 3.0, FPC 3.2.2).

**Trin 1 – Installér Lazarus.** På Debian/Ubuntu:

```bash
sudo apt install lazarus lcl-gtk2 fpc
# eller hent .deb-pakkerne til FPC, FPC-src og Lazarus fra lazarus-ide.org
```

**Trin 2 – Pak ud og byg.**

```bash
mkdir -p ~/EESuitePro10 && cd ~/EESuitePro10
unzip ~/Downloads/EESuitePro_Etape10.zip
cd EESuitePro
lazbuild -B EESuitePro.lpi
./EESuitePro
```

`-B` bygger alle units forfra. En korrekt build slutter med linjer som `248 hint(s) issued` og `60 note(s) issued` og ingen `Warning:`- eller `Error:`-linjer.

**Trådunit `cthreads`.** På alle Unix-systemer skal `cthreads` stå først i programmets uses-liste. Det er allerede gjort i `EESuitePro.lpr`:

```pascal
uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  Interfaces, // LCL widgetset
  Forms, Math, ...
```

**Andre widgetsets (ikke testet).** Programmet bruger kun standard-LCL-kontroller og kan i princippet bygges med Qt5 eller Qt6. Det kræver, at Qt-bindingerne (`libqt5pas` eller `libqt6pas`) er installeret:

```bash
sudo apt install libqt5pas-dev    # eller libqt6pas-dev, hvis distributionen har den
lazbuild -B --ws=qt5 EESuitePro.lpi
lazbuild -B --ws=qt6 EESuitePro.lpi
```

> **BEMÆRK:** Kun GTK2 er testet. Qt5 og Qt6 er ikke afprøvet, og små forskelle i fx skrifthøjder kan give andre linjeskift.

**Vindueshåndtering og CPU-forbrug.** Programmet skal køres under en almindelig vindueshåndtering (fx GNOME, KDE, Xfce eller Openbox). Et tidligere CPU-problem opstod kun i en virtuel X-skærm uden vindueshåndtering. Med en almindelig vindueshåndtering (Openbox, 1600×1000) bruger programmet 0 % CPU i hvile og vises korrekt. Genberegning sker kun, når et felt ændres.

**Koordinatgrænsen i GTK2/X11.** X11 tillader kun kontrolkoordinater op til 32767 px. Derfor viser den indbyggede manual hver sektion som sin egen side (den højeste side er ca. 4900 px). Se [2.10](#s2-10).

<a id="s17-4"></a>
### 17.4 Kompilering på macOS (Cocoa) – ikke testet

> **ADVARSEL:** macOS-vejledningen er ikke afprøvet. Programmet bruger kun standard-LCL, FCL og TAChart og bør kunne bygges med Cocoa-widgetsettet, men ingen har bygget eller kørt det på en Mac. Meld gerne tilbage, hvis noget skal rettes.

**Trin 1 – Xcode Command Line Tools.** Installér linker og SDK:

```bash
xcode-select --install
```

**Trin 2 – FPC og Lazarus.** Hent FPC- og Lazarus-installationspakkerne til macOS fra lazarus-ide.org (eller brug `fpcupdeluxe`). Fra Lazarus 2.2 er Cocoa standard-widgetsettet på macOS.

**Trin 3 – Byg til den rigtige processor.**

```bash
cd ~/EESuitePro10/EESuitePro
# Apple Silicon (M1/M2/M3 …)
lazbuild -B --ws=cocoa --cpu=aarch64 --os=darwin EESuitePro.lpi
# Intel-Mac
lazbuild -B --ws=cocoa --cpu=x86_64 --os=darwin EESuitePro.lpi
```

**Trin 4 – Lav et application bundle.** Et Cocoa-program skal ligge i en `.app`-mappe for at få menulinje og fokus korrekt. I Lazarus: **Projekt → Projektindstillinger → Programindstillinger → Opret applikationsbundle** (*Create Application Bundle*). Det laver `EESuitePro.app/Contents/MacOS/` med et symbolsk link til den eksekverbare fil. Til distribution kopieres selve filen ind i bundlet i stedet for linket.

**Trin 5 – Start.** Åbn `EESuitePro.app` i Finder. Et usigneret program kan blokeres af Gatekeeper første gang; højreklik og vælg **Åbn** for at tillade det.

Forventede forskelle på macOS: menuen ligger i skærmens menulinje, `Ctrl`-genveje kan blive til `Cmd`, og skaleringen på Retina-skærme bør kontrolleres, fordi `Px` regner ud fra den DPI, Cocoa rapporterer.

<a id="s17-5"></a>
### 17.5 Kontrol af, at du kører den rigtige version

| Kontrol | Forventet i Etape 12 |
|---|---|
| **Hjælp → Om EE-Suite Pro**, første linje | `EE-Suite Pro 1.0.0 (Etape 17 – komponentdatabase og designrapport)` |
| **Hjælp → Om**, sidste linje | `Brugermanual: Hjælp → Brugermanual eller F1.` |
| Menuen **Hjælp** | Brugermanual (F1), Indholdsfortegnelse, Om EE-Suite Pro |
| Værktøjslinjen | Knappen **Hjælp** yderst til højre |
| Fanerne | 12 moduler plus Værktøjer |
| `F1` | Åbner manualvinduet *EE-Suite Pro – Brugermanual* |

> **TIP:** Viser Om-dialogen ikke "Etape 12", kører du en ældre eksekverbar fil. Se [16.6](#s16-6).

<a id="s17-6"></a>
### 17.6 Fejlfinding ved kompilering

| Symptom | Årsag | Løsning |
|---|---|---|
| `Cannot find uCore_UnitParser` (eller en anden unit) | Kun en del af filerne er kopieret | Pak hele zip-filen ud i en ny, tom mappe. Alle 40 units, `.lpi` og `.lpr` skal være der |
| `Can't find unit TAGraph` / `TAChart` | Pakken `TAChartLazarusPkg` er ikke tilgængelig | Den følger med Lazarus. Åbn **Pakke → Åbn indlæst pakke** og kontrollér, at `TAChartLazarusPkg` findes; installér Lazarus igen, hvis den mangler |
| Fejl om `.res`-fil | `EESuitePro.res` mangler | Lazarus genererer den ved første build. Byg med **Byg igen**, ikke kun **Kompilér** |
| Ændringer slår ikke igennem | Gamle objektfiler i `lib\` | Brug **Kør → Byg igen (Clean up and build)** eller `lazbuild -B` |
| Linux: `This binary has no thread support compiled in` | `cthreads` er fjernet eller flyttet i uses-listen | `cthreads` skal stå først i `EESuitePro.lpr` under `{$IFDEF UNIX}` |
| Linux: linkerfejl om `gtk`/`gdk` | GTK2-udviklingspakker mangler | `sudo apt install libgtk2.0-dev` (eller distributionens tilsvarende) |
| Qt5/Qt6: linkerfejl om `Qt5Pas`/`Qt6Pas` | Qt-bindinger mangler | Installér `libqt5pas-dev`/`libqt6pas-dev`, eller byg med GTK2 |
| macOS: `ld: library not found` | Xcode Command Line Tools mangler | `xcode-select --install` |

---

<a id="kap18"></a>
## 18. Ofte stillede spørgsmål

**Sender programmet data nogen steder hen?**
Nej. Der er ingen netværkskode i programmet. Se [1.3](#s1-3).

**Hvorfor er der ingen .lfm-filer?**
Hele brugerfladen bygges i kode. Det gør koden selvforklarende, versionsstyring nemmere og High-DPI-skaleringen ensartet (`Px`).

**Hvorfor styrer den globale E-serie kun modstande?**
Kondensatorer og spoler fås sjældent finere end E12 eller E24. De har derfor deres egen serie i de moduler, hvor det er relevant. Kombinationer, der også vælger kondensatorer (Pierce, 555 i Modul 9, RC i Modul 10), beholder deres egen serie.

**Kan jeg bruge motorerne uden brugerflade?**
Ja. `uEngine_*` og `uCore_*` har ingen LCL-afhængighed og kan bruges i konsol- og testprogrammer.

**Hvordan tilføjer jeg et nyt modul?**
Arv fra `TEEModuleFrame`, læg motoren i en separat `uEngine_*`-unit, registrér rammen i `uMainForm` med `AddModule`, og tilføj unit'en i både `.lpr` og `.lpi`. Arkitekturen er beskrevet i den tekniske `README.md`.

**Hvorfor er SPICE-resultatet en smule anderledes end programmet i Modul 9 og 10?**
Fordi motoren og netlisten har kendte modelforskelle (konstante kapaciteter, MOSFET'ens hjælp i niveauskifteren). Afvigelserne er dokumenteret i [12.9](#s12-9), [13.6](#s13-6) og [16.3](#s16-3).

**Kan tallene fra Modul 5 bruges direkte i en godkendelse?**
Nej. Se [16.1](#s16-1).

**Hvor finder jeg den korte tekniske oversigt?**
I `README_Etape10_teknisk.md`.

**Hvordan sammenligner jeg to versioner af et design?**
Gem begge som `.eeproj.json` og brug `git diff` eller et andet tekstsammenligningsværktøj.

---

<a id="kap19"></a>
## 19. Normativ litteraturliste

**Standarder**

| Reference | Titel | Bruges i |
|---|---|---|
| IEC 60063 | Preferred number series for resistors and capacitors | E-serier (kerne, alle moduler) |
| IEC 60062 | Marking codes for resistors and capacitors | Ingeniørnotation (4k7, 4R7) |
| IEC 60664-1 | Insulation coordination for equipment within low-voltage supply systems | Modul 5 |
| IEC 62368-1 | Audio/video, information and communication technology equipment – Safety | Modul 5 |
| IEC 60601-1 | Medical electrical equipment – General requirements for basic safety and essential performance | Modul 5 |
| IEC 61010-1 | Safety requirements for electrical equipment for measurement, control and laboratory use | Modul 5 |
| IPC-2221B | Generic Standard on Printed Board Design | Modul 2 og 5 |
| IPC-2152 | Standard for Determining Current-Carrying Capacity in Printed Board Design | Modul 2 |
| IEC 61000-4-2 | Electrostatic discharge immunity test | Modul 4 |
| CISPR 32 | Electromagnetic compatibility of multimedia equipment – Emission requirements | Modul 4 |
| FCC 47 CFR Part 15 | Radio frequency devices | Modul 4 |
| IEC 60751 | Industrial platinum resistance thermometers and platinum temperature sensors | Modul 8 |
| NIST ITS-90 (NIST SRD 60 / Monograph 175) | Thermocouple reference functions | Modul 8 |
| NAMUR NE 43 | Standardization of the signal level for the failure information of digital transmitters | Modul 8 |
| NXP UM10204 | I²C-bus specification and user manual | Modul 10 |
| TIA/EIA-485-A | Electrical characteristics of generators and receivers for balanced digital multipoint systems | Modul 10 |
| ISO 11898-2 | Road vehicles – Controller area network (CAN) – High-speed medium access unit | Modul 10 |
| JEITA | Retningslinjer for sikker opladning af Li-ion-batterier | Modul 11 |
| IEC 60228 | Conductors of insulated cables | Værktøjer (kabelfald) |
| ICAO Doc 7488 | Manual of the ICAO Standard Atmosphere | Modul 5 (Paschen ved højde) |
| IEC/IEEE 82079-1 | Preparation of information for use (instructions for use) of products | Struktur af denne manual |
| ISO/IEC/IEEE 26514 | Design and development of information for users | Struktur af denne manual |

**Faglitteratur**

| Forfatter | Titel | Bruges i |
|---|---|---|
| D. Brooks og J. Adam | *PCB Trace and Via Currents and Temperatures: The Complete Analysis* (2015) og artikler i PCD&F og Bodo's Power (2011) | Modul 2 (IPC-2152) |
| E. Hammerstad og Ø. Jensen | "Accurate Models for Microstrip Computer-Aided Design", IEEE MTT-S (1980) | Modul 2 |
| M. Kirschning og R. H. Jansen | Modeller for dispersion og koblet microstrip, IEEE MTT (1982–1984) | Modul 2 |
| A. R. Djordjevic, R. M. Biljic, V. D. Likar-Smiljanic og T. K. Sarkar | "Wideband Frequency-Domain Characterization of FR-4 and Time-Domain Causality", IEEE Trans. EMC (2001) | Modul 2 |
| P. G. Huray | *The Foundations of Signal Integrity* (2009) | Modul 2 (ruhed) |
| S. S. Mohan, M. del Mar Hershenson, S. P. Boyd og T. H. Lee | "Simple Accurate Expressions for Planar Spiral Inductances", IEEE JSSC (1999) | Modul 2 |
| H. W. Johnson og M. Graham | *High-Speed Digital Design: A Handbook of Black Magic* (1993) | Modul 2 og 4 |
| F. W. Grover | *Inductance Calculations* (1946) | Modul 2 (via-arrays) |
| H. Venable | "The K Factor: A New Mathematical Tool for Stability Analysis and Synthesis" (1983) | Modul 3 |
| T. Okoshi | *Planar Circuits for Microwaves and Lightwaves* (1985) | Modul 3 (kavitetsmodel) |
| H. W. Ott | *Electromagnetic Compatibility Engineering* (2009) | Modul 4 |
| S. A. Schelkunoff | *Electromagnetic Waves* (1943) | Modul 4 (skærmning) |
| F. Heidler | Analytisk strømfunktion for lynudladning (1985), anvendt i IEC 61000-4-2 | Modul 4 |
| E. Vittoz, M. Degrauwe og S. Bitz | "High-Performance Crystal Oscillator Circuits: Theory and Application", IEEE JSSC (1988) | Modul 9 |
| C. W. T. McLyman | *Transformer and Inductor Design Handbook* | Modul 9 |
| S. J. Orfanidis | *Lecture Notes on Elliptic Filter Design* | Modul 1 |
| D. Banerjee | *PLL Performance, Simulation, and Design* (kap. 22–23) | Modul 12 |
| S. Skogestad | "Simple Analytic Rules for Model Reduction and PID Controller Tuning", J. Process Control (2003) | Modul 12 (SIMC) |
| K. Lichtenecker | Logaritmisk blandingsregel for dielektrika (1926) | Modul 2 (fiber weave) |
| H. T. Friis | "Noise Figures of Radio Receivers", Proc. IRE (1944) | Modul 6 |

*EE-Suite Pro 1.0.0 – Etape 12. Bygget og testet på Linux (FPC 3.2.2, Lazarus 3.0, GTK2). Programmet er et beregningsværktøj og erstatter ikke datablade, målinger eller godkendelse efter en standard.*

---

*EE-Suite Pro 1.0.0 – Etape 17. Bygget og testet på Linux (FPC 3.2.2, Lazarus 3.0, GTK2). Programmet er et beregningsværktøj og erstatter ikke datablade, målinger eller godkendelse efter en standard.*
