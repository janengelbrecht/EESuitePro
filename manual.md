# EE-Suite Pro (v1.0.0 – Etape 10)
**Hardware, Analog, RF & PCB Engineering Suite i Free Pascal / Lazarus**  
*Komplet bruger-, system-, kredsløbs- og verifikationsmanual (IEC/IEEE 82079-1 & ISO/IEC/IEEE 26514)*

---

> **DOKUMENTSTATUS & SYSTEMOVERSIGT:**  
> Dette dokument udgør den samlede tekniske reference og brugermanual for **EE-Suite Pro v1.0.0 (Etape 10)**. Applikationen omfatter **12 fagmoduler**, **11 hurtigberegnere** under *Værktøjer*-fanen samt en indbygget, kontekstfølsom hjælpemotor (`uUI_Help`). Projektet er 100 % kodebaseret (ingen `.lfm`-ressourcefiler), afhænger udelukkende af standardpakkerne `LCL`, `FCL` og `TAChartLazarusPkg`, og afvikles 100 % offline uden netværkskommunikation.

| Dokument- / Systemparameter | Specifikation |
| :--- | :--- |
| **Produktbetegnelse** | EE-Suite Pro – Hardware, Analog, RF & PCB Engineering Suite |
| **Version & Milepæl** | v1.0.0 – Etape 10 (Modul 1–12, Værktøjer & Interaktiv Brugermanual) |
| **Projekt- & Programfiler** | `EESuitePro.lpi` (Lazarus-projekt), `EESuitePro.lpr` (Program-entry) |
| **Softwarearkitektur** | 3-lags arkitektur: UI (`uUI_*`), GUI-uafhængige motorer (`uEngine_*`), kerne (`uCore_*`) |
| **Sprog & Dialekt** | Free Pascal (`{$mode objfpc}{$H+}`) |
| **Understøttede Platforme** | Linux (GTK2 – testet med FPC 3.2.2 / Lazarus 3.0), Windows (Win32/Win64), macOS (Cocoa) |
| **Netværk & Telemetri** | Ingen (0 % netværkskode – fuld air-gap-kompatibilitet) |
| **Eksportformater** | SPICE-netliste (`.cir`), Stykliste/BOM (`.csv`, `.md`), C99-header (`.h`), Projektfil (`.eeproj.json`), Offline HTML-manual (`.html`) |
| **Verifikationsgrundlag** | `ngspice` batch/interaktiv, 2D Laplace-feltløser, NIST ITS-90 / IEC-tabeller, fuzz-test |

---

## Indholdsfortegnelse

1. [Indledning, arbejdsgang og offline-sikkerhed](#1-indledning-arbejdsgang-og-offline-sikkerhed)
   * [1.1 Formål og hverdagsnytte i elektronikudvikling](#11-formål-og-hverdagsnytte-i-elektronikudvikling)
   * [1.2 End-to-End arbejdsflow fra specifikation til eksport](#12-end-to-end-arbejdsflow-fra-specifikation-til-eksport)
   * [1.3 Hvorfor 100 % offline-afvikling er kritisk i industrien](#13-hvorfor-100--offline-afvikling-er-kritisk-i-industrien)
   * [1.4 Samlet modul- og værktøjsoversigt](#14-samlet-modul--og-værktøjsoversigt)
2. [Sikkerheds-, norm- og certificeringsforbehold](#2-sikkerheds--norm--og-certificeringsforbehold)
   * [2.1 Modul 5: Normtabeller for højspænding og isolation](#21-modul-5-normtabeller-for-højspænding-og-isolation)
   * [2.2 Modul 4 og Modul 6: Præ-compliance og RF-estimater](#22-modul-4-og-modul-6-præ-compliance-og-rf-estimater)
   * [2.3 Generelt ansvarsforbehold](#23-generelt-ansvarsforbehold)
3. [Systemkrav, kompilering og installation](#3-systemkrav-og-kompilering-og-installation)
   * [3.1 Fælles tekniske forudsætninger](#31-fælles-tekniske-forudsætninger)
   * [3.2 Kompilering på Windows (Win32 / Win64 & High-DPI)](#32-kompilering-på-windows-win32--win64--high-dpi)
   * [3.3 Kompilering på Linux (GTK2 / Qt5 / Qt6)](#33-kompilering-på-linux-gtk2--qt5--qt6)
   * [3.4 Kompilering på macOS (Cocoa)](#34-kompilering-på-macos-cocoa)
   * [3.5 Verifikation af aktiv build-version](#35-verifikation-af-aktiv-build-version)
4. [Softwarearkitektur og kildekodestruktur](#4-softwarearkitektur-og-kildekodestruktur)
   * [4.1 Lagdelt systemarkitektur](#41-lagdelt-systemarkitektur)
   * [4.2 Komplet oversigt over projektets 42 kildefiler](#42-komplet-oversigt-over-projektets-42-kildefiler)
   * [4.3 Basisklassen `TEEModuleFrame` og udvidelse med nye moduler](#43-basisklassen-teemoduleframe-og-udvidelse-med-nye-moduler)
5. [Brugergrænseflade og grundlæggende betjening](#5-brugergrænseflade-og-grundlæggende-betjening)
   * [5.1 Hovedvindue, værktøjslinje og tastaturgenveje](#51-hovedvindue-værktøjslinje-og-tastaturgenveje)
   * [5.2 Enhedsparser og ingeniørnotation (IEC 60062)](#52-enhedsparser-og-ingeniørnotation-iec-60062)
   * [5.3 Grafer (TAChart), tabeller og komponentreferencer](#53-grafer-tachart-tabeller-og-komponentreferencer)
6. [Værktøjer-fanen: De 11 hurtigberegnere](#6-værktøjer-fanen-de-11-hurtigberegnere)
   * [6.1 Enheder, AWG, niveauomregning & E-serie-syntese](#61-enheder-awg-niveauomregning--e-serie-syntese)
   * [6.2 Decibel-beregner (dB, dBm, dBFS, kohærent/inkohærent sum)](#62-decibel-beregner-db-dbm-dbfs-kohærentinkohærent-sum)
   * [6.3 Netværkskonvertering (Y ↔ Δ) & resistive dæmpningsled](#63-netværkskonvertering-y--δ--resistive-dæmpningsled)
   * [6.4 Spændingsdeler (n-kæde & 2-R E-serie-optimering)](#64-spændingsdeler-n-kæde--2-r-e-serie-optimering)
   * [6.5 Strømdeler (n parallelle grene)](#65-strømdeler-n-parallelle-grene)
   * [6.6 Frekvenskompenseret RC-attenuator (Oscilloskopprobe)](#66-frekvenskompenseret-rc-attenuator-oscilloskopprobe)
   * [6.7 Effekttab og stationær kølepladedimensionering](#67-effekttab-og-stationær-kølepladedimensionering)
   * [6.8 Batterilevetid (Hurtigestimat)](#68-batterilevetid-hurtigestimat)
   * [6.9 RC-tidskonstanter, Schmitt-oscillator & NE555](#69-rc-tidskonstanter-schmitt-oscillator--ne555)
   * [6.10 Spændingsfald i kabler og tværsnitssyntese (IEC 60228)](#610-spændingsfald-i-kabler-og-tværsnitssyntese-iec-60228)
   * [6.11 Simple passive filtre (RC, RL og 2. ordens LC)](#611-simple-passive-filtre-rc-rl-og-2-ordens-lc)
7. [Fagmodul 1–12: Komplet teknisk reference](#7-fagmodul-112-komplet-teknisk-reference)
   * [7.1 Modul 1: Op-amp & aktive filtre](#71-modul-1-op-amp--aktive-filtre)
   * [7.2 Modul 2: High-Speed PCB & signalintegritet (SI)](#72-modul-2-high-speed-pcb--signalintegritet-si)
   * [7.3 Modul 3: PDN & effektelektronik (SMPS)](#73-modul-3-pdn--effektelektronik-smps)
   * [7.4 Modul 4: EMC, EMI & ESD](#74-modul-4-emc-emi--esd)
   * [7.5 Modul 5: Højspænding & sikkerhedsisolation](#75-modul-5-højspænding--sikkerhedsisolation)
   * [7.6 Modul 6: RF, impedanstilpasning & link budget](#76-modul-6-rf-impedanstilpasning--link-budget)
   * [7.7 Modul 7: Mixed-signal & ADC/DAC-grænseflader](#77-modul-7-mixed-signal--adcdac-grænseflader)
   * [7.8 Modul 8: Sensorer, målebroer & signalkonditionering](#78-modul-8-sensorer-målebroer--signalkonditionering)
   * [7.9 Modul 9: Diskrete halvledere, magnetik & tidskredsløb](#79-modul-9-diskrete-halvledere-magnetik--tidskredsløb)
   * [7.10 Modul 10: Digitale interfaces, timing & logikniveauer](#710-modul-10-digitale-interfaces-timing--logikniveauer)
   * [7.11 Modul 11: Batteri, energy harvesting & lavenergibudget](#711-modul-11-batteri-energy-harvesting--lavenergibudget)
   * [7.12 Modul 12: Kontrolteori, PID & faselåst sløjfe (PLL)](#712-modul-12-kontrolteori-pid--faselåst-sløjfe-pll)
8. [Indbygget hjælp og brugermanual (`uUI_Help`)](#8-indbygget-hjælp-og-brugermanual-uui_help)
9. [Eksportformater og projektstyring](#9-eksportformater-og-projektstyring)
   * [9.1 Samlet eksportmatrix](#91-samlet-eksportmatrix)
   * [9.2 SPICE-netlister (`.cir` til ngspice og LTspice)](#92-spice-netlister-cir-til-ngspice-og-ltspice)
   * [9.3 Stykliste / BOM (`.csv` og `.md`)](#93-stykliste--bom-csv-og-md)
   * [9.4 C99-headerfiler (`.h`) og firmware-integration](#94-c99-headerfiler-h-og-firmware-integration)
   * [9.5 JSON-projektfiler (`.eeproj.json`) og versionsstyring](#95-json-projektfiler-eeprojjson-og-versionsstyring)
10. [Verifikation, validering og nøjagtighedsdokumentation](#10-verifikation-validering-og-nøjagtighedsdokumentation)
11. [Modelantagelser, bevidste udeladelser og begrænsninger](#11-modelantagelser-bevidste-udeladelser-og-begrænsninger)
12. [Fejlfinding, FAQ og normativ litteraturliste](#12-fejlfinding-faq-og-normativ-litteraturliste)

---

## 1. Indledning, arbejdsgang og offline-sikkerhed

### 1.1 Formål og hverdagsnytte i elektronikudvikling

I daglig hardwareudvikling gentages de samme dimensioneringsopgaver på tværs af projekter: beregning af spændingsdelere i E96, pull-up-vinduer til I²C-busser, PDN-målimpedanser, isolationsafstande efter IEC-standarder og loop-filtre til PLL'er. Når disse beregninger ligger spredt i regneark, applikationsnoter og webberegnere af varierende kvalitet, opstår der risiko for enhedsfejl, manglende sporbarhed og komponenter, der ikke kan indkøbes.

**EE-Suite Pro** samler hele beregningsgrundlaget i én deterministisk desktop-applikation med fælles enhedsparser, global E-serie-afrunding og automatiseret eksport til simulering, produktion og firmware.

| Udviklingsopgave | Traditionel arbejdsgang | Med EE-Suite Pro |
| :--- | :--- | :--- |
| **4. ordens anti-aliasing-filter** | Tabelopslag, håndregning af to Sallen-Key-trin, manuel E-serie-afrunding, separat netliste | **Modul 1:** Specifikation ind $\rightarrow$ E96/E12-værdier, MNA-Bode, Monte Carlo, SPICE `.cir`, BOM samt `FILTER_SOS_CMSIS` til C99 |
| **I²C-bus ved 150 pF last** | Opslag i NXP UM10204, regneark, manuelt gæt på pull-up | **Modul 10:** Tilladt $R_p$-vindue over $C_b$, anbefalet E-serie med 20 % margin og SPICE-kontrol |
| **Køleplade til lineær regulator** | Manuel opstilling af termisk modstandskæde | **Værktøjer (6.7):** $T_J$ med og uden køleplade samt maksimal $R_{\theta SA,\max}$ øjeblikkeligt |
| **Digital PID til mikrocontroller** | Håndudledt Tustin-diskretisering af $C(s)$ | **Modul 12:** Færdige differensligningskoefficienter `EE_CTRL_B0…A2` direkte i `.h`-fil |

### 1.2 End-to-End arbejdsflow fra specifikation til eksport

Alle moduler i EE-Suite Pro følger den samme strukturerede ingeniørmæssige arbejdsgang:

```text
+---------------+     +--------------------+     +-------------------+     +-------------------+
| Specifikation | --> | Modul & under-fane | --> | E-serie-afrunding | --> | Analyse & grafer  |
+---------------+     +--------------------+     +-------------------+     +-------------------+
                                                                                     |
      +------------------------------------------------------------------------------+
      v
+------------------+     +-------------------------+     +----------------+     +-------------------+
| Toleranceanalyse | --> | SPICE-kontrol (ngspice) | --> | BOM + C-header | --> | .eeproj.json      |
+------------------+     +-------------------------+     +----------------+     +-------------------+
```

1. **Specifikation:** Fastlæg knækfrekvenser, forstærkning, ripple-krav, spændings- og strømniveauer, temperaturområde og komponenttolerancer.
2. **Modulvalg:** Vælg det relevante fagmodul og den specifikke under-fane. Hold musemarkøren over et indtastningsfelt for at verificere parserens fortolkning.
3. **E-serie-valg:** Vælg den globale modstandsserie (E6–E192 eller *Eksakt*) i værktøjslinjen. Kondensatorer og spoler har dedikerede E-serier i de moduler, hvor dette er relevant.
4. **Resultat- og kurveanalyse:** Sammenlign altid *ideelle* værdier med *realiserede E-serie-værdier*. Afvigelsen vises direkte i resultattabellen og/eller som separat kurve i plottet.
5. **Toleranceanalyse:** Kør Monte Carlo-simulering (Modul 1) eller værste-tilfælde-analyse (Modul 7, 9, 10, 11) for at sikre, at kredsløbet overholder specifikationen i masseproduktion.
6. **Uafhængig SPICE-kontrol:** Tryk `Ctrl+E` for at eksportere en `.cir`-netliste med de faktiske E-serie-komponenter, og kør den i `ngspice` eller `LTspice`.
7. **Dokumentation & firmware:** Eksportér styklisten (`BOM CSV` / `BOM MD`), generér C99-headeren (`Ctrl+H`) og gem projektfilen (`Ctrl+S`).

### 1.3 Hvorfor 100 % offline-afvikling er kritisk i industrien

EE-Suite Pro indeholder ingen netværkskode, ingen sockets, ingen HTTP-klienter og ingen telemetri. Alt forbliver lokalt på arbejdsstationen:

* **Beskyttelse af intellektuel ejendom (IP):** Filtertopologier, PDN-impedansprofiler, isolationsafstande og PLL-parametre forlader aldrig maskinen.
* **Air-gappede laboratorier og EMC-kamre:** Udviklingsmiljøer inden for forsvar, medico, industri og energi er ofte fysisk adskilt fra internettet. Både programmet og den eksporterede HTML-manual fungerer uden netværksadgang.
* **Deterministisk sporbarhed ved CE- og IEC-audits:** Samme binære fil og samme `.eeproj.json` giver identiske resultater år ud i fremtiden – i modsætning til webberegnere, der kan ændre formler eller afrunding uden varsel.
* **Dokumenteret matematik:** Alle formler er åbent dokumenteret i kildekoden og denne manual samt verificeret mod `ngspice` og internationale standarder.

> **BEMÆRK:** Den eneste eksterne interaktion i programmet sker, når brugeren aktivt klikker på **Åbn som HTML i browser** i manualvinduet. Her skrives en selvstændig lokal HTML-fil til systemets midlertidige mappe, som åbnes i standardbrowseren uden nogen form for eksterne links eller scripts.

### 1.4 Samlet modul- og værktøjsoversigt

| Fane | Modul | Under-faner | Reference |
| :--- | :--- | :--- | :--- |
| **1 Op-Amp & Filtre** | Modul 1 | Aktiv filtersyntese; Op-amp applikationsbibliotek (13 koblinger) | [Afsnit 7.1](#71-modul-1-op-amp--aktive-filtre) |
| **2 PCB & SI** | Modul 2 | Impedans; Tab & S-parametre; Timing & skew; Strøm (IPC-2152); Vias; Spiralspole | [Afsnit 7.2](#72-modul-2-high-speed-pcb--signalintegritet-si) |
| **3 PDN & SMPS** | Modul 3 | PDN; SMPS-effekttrin; Kompensation; RC-snubber; Termik | [Afsnit 7.3](#73-modul-3-pdn--effektelektronik-smps) |
| **4 EMC/ESD** | Modul 4 | Knæfrekvens; Udstråling; Crosstalk; Skærmning; Ferritperle; CM-drossel; ESD | [Afsnit 7.4](#74-modul-4-emc-emi--esd) |
| **5 HV & Isolation** | Modul 5 | Creepage & clearance; Slids / fræsning; Paschen | [Afsnit 7.5](#75-modul-5-højspænding--sikkerhedsisolation) |
| **6 RF & Link** | Modul 6 | Impedanstilpasning; Link budget; Kaskade (NF / IP3) | [Afsnit 7.6](#76-modul-6-rf-impedanstilpasning--link-budget) |
| **7 Mixed-signal** | Modul 7 | ENOB-budget; Anti-aliasing & S/H; Referencedrift; Oversampling | [Afsnit 7.7](#77-modul-7-mixed-signal--adcdac-grænseflader) |
| **8 Sensorer** | Modul 8 | Wheatstone-bro; Temperatur (NTC, Pt100/Pt1000, Termoelement); 4-20 mA; Støj & lock-in | [Afsnit 7.8](#78-modul-8-sensorer-målebroer--signalkonditionering) |
| **9 Diskret** | Modul 9 | MOSFET & BJT; Spoler & magnetik; Pierce & 555; Zener & LDO | [Afsnit 7.9](#79-modul-9-diskrete-halvledere-magnetik--tidskredsløb) |
| **10 Digital I/O** | Modul 10 | I²C pull-up; RS-485 / CAN; Logikniveauer; Reset & debounce | [Afsnit 7.10](#710-modul-10-digitale-interfaces-timing--logikniveauer) |
| **11 Batteri** | Modul 11 | Strømprofil & levetid; Pulslast & peak-shaving; Ladning, NTC & UVLO | [Afsnit 7.11](#711-modul-11-batteri-energy-harvesting--lavenergibudget) |
| **12 PID & PLL** | Modul 12 | PID-regulator; PLL loop-filter | [Afsnit 7.12](#712-modul-12-kontrolteori-pid--faselåst-sløjfe-pll) |
| **Værktøjer** | Hurtigberegnere | 11 integrerede værktøjer i under-faner | [Kapitel 6](#6-værktøjer-fanen-de-11-hurtigberegnere) |

---

## 2. Sikkerheds-, norm- og certificeringsforbehold

> **ADVARSEL – GENERELT FORBEHOLD:**  
> EE-Suite Pro er et ingeniørmæssigt beregnings- og planlægningsværktøj. Resultaterne erstatter **ikke** komponentdatablade, fysiske prototyper, akkrediterede laboratoriemålinger eller formel overensstemmelsesvurdering efter gældende standarder.

### 2.1 Modul 5: Normtabeller for højspænding og isolation

> **KRITISK SIKKERHEDSADVARSEL (MODUL 5):**  
> Normtabellerne for *creepage* og *clearance* i Modul 5 er indtastet ud fra sekundære kilder (applikationsnoter og tekniske oversigter) og krydstjekket indbyrdes. De er **ikke** verificeret direkte mod de købte originaludgaver af IEC-standarderne. Kontrollér **altid** afstandskravene mod den gældende udgave af standarden, før et print frigives til konstruktion, godkendelse eller certificering.

| Standard | Anvendelsesområde | Implementeret grundlag i Modul 5 |
| :--- | :--- | :--- |
| **IEC 62368-1** | IT- og audio/video-udstyr | IEC 60664-1 tabel F.1, F.2 og F.4 |
| **IEC 60601-1** | Medicinsk elektrisk udstyr | MOOP efter IEC 60664-1; MOPP efter tabel 12–15; højdekorrektion efter tabel 8 |
| **IEC 61010-1** | Måle-, styre- og laboratorieudstyr | Egne normtabeller med højdekorrektion |
| **IPC-2221B** | Generelt printdesign | Tabel 6-1, kategori B1–B4 og A5–A7 |

**Anbefalet industriel praksis ved brug af Modul 5:**
1. Brug modulet i tidlig layoutfase til at identificere drivende parametre (arbejdsspænding, overspændingskategori, forureningsgrad, CTI-materialegruppe og installationshøjde).
2. Indregn altid **10–20 % ekstra produktionsmargin** til dækning af fræsetolerancer, ætsetolerancer og loddetin.
3. Få afstandene gennemgået af et akkrediteret prøvningsinstitut eller en certificeringsansvarlig mod den officielle standard.

### 2.2 Modul 4 og Modul 6: Præ-compliance og RF-estimater

* **EMC-udstråling (Modul 4):** Beregningerne for differential-mode-sløjfer og common-mode-kabler er førsteordens analytiske estimater til sammenligning af designvalg. De erstatter ikke målinger i et akkrediteret EMC-laboratorium mod CISPR 32 eller FCC Part 15.
* **ESD-simulering (Modul 4):** 4 kV-kontaktbølgeformen skaleres lineært med testspændingen, og luftudladning benytter samme strømform (hvor virkelige luftudladninger har større variation).
* **RF link budget & tilpasning (Modul 6):** To-stråle-modellen forudsætter plan, perfekt reflekterende jord. Kilde og last modelleres som $R$ i serie med konstant $L$ eller $C$ uden for $f_0$, og komponent-$Q$ er frekvensuafhængigt. Verificér altid med VNA og feltmålinger.

### 2.3 Generelt ansvarsforbehold

Forfatterne af EE-Suite Pro påtager sig intet juridisk eller økonomisk ansvar for konstruktioner baseret på programmets beregninger eller tabeller. Konstruktøren bærer det fulde ansvar for verifikation mod datablade, standarder og fysiske målinger.

---

## 3. Systemkrav og kompilering og installation

### 3.1 Fælles tekniske forudsætninger

| Komponent | Krav | Bemærkning |
| :--- | :--- | :--- |
| **Free Pascal Compiler (FPC)** | 3.2.2 eller nyere | Verificeret med FPC 3.2.2 |
| **Lazarus IDE** | 2.2 eller nyere | Verificeret med Lazarus 3.0 |
| **Lazarus-pakker** | `LCL`, `FCL`, `TAChartLazarusPkg` | Standardpakker i Lazarus; ingen tredjepartskomponenter |
| **Ressourcefil** | `EESuitePro.res` | Genereres automatisk af Lazarus ved første build |
| **Skærmopløsning** | Minimum $1280 \times 800$ px | Fuld High-DPI-skalering via `Application.Scaled` |
| **Eksterne værktøjer (valgfrie)** | `ngspice` / `LTspice`, `gcc` (C99) | Til ekstern simulering og syntakskontrol |

**Kritiske projektindstillinger i `EESuitePro.lpr`:**
* Alle units kompileres med `{$mode objfpc}{$H+}`.
* `RequireDerivedFormResource := False` – hele GUI'en opbygges programmatisk uden `.lfm`-filer.
* FPU-undtagelser maskeres eksplicit ved programstart, så Windows og Linux opfører sig identisk ved division med nul eller ugyldige tal:

```pascal
{ Samme FPU-opførsel på Windows som på Linux/GTK }
SetExceptionMask([exInvalidOp, exDenormalized, exZeroDivide, exOverflow,
  exUnderflow, exPrecision]);
```

### 3.2 Kompilering på Windows (Win32 / Win64 & High-DPI)

1. **Installér Lazarus:** Hent den officielle 64-bit Windows-installer fra *lazarus-ide.org* (indeholder både FPC og alle krævede pakker).
2. **Udpakning:** Pak hele arkivet ud i en ny, tom mappe, f.eks. `C:\EESuitePro10\`. Undgå at overskrive en ældre version.
3. **Åbn projekt:** Start Lazarus $\rightarrow$ **Projekt → Åbn projekt...** $\rightarrow$ vælg `C:\EESuitePro10\EESuitePro\EESuitePro.lpi`.
4. **Ren kompilering:** Vælg **Kør → Byg igen (Clean up and build)** for at sikre, at ingen forældede objektfiler i `lib\` genbruges.
5. **Kør:** Tryk `F9` for at kompilere og starte `EESuitePro.exe`.

**Kommandolinjekompilering (Windows):**
```bat
cd C:\EESuitePro10\EESuitePro
C:\lazarus\lazbuild.exe -B EESuitePro.lpi

REM 32-bit cross-compile (hvis i386-win32 er installeret):
C:\lazarus\lazbuild.exe -B --cpu=i386 --os=win32 EESuitePro.lpi
```

> **BEMÆRK OM HIGH-DPI:** Projektet inkluderer et Windows-manifest med `DpiAware = True/PM_V2` (Per-Monitor V2). Alle GUI-dimensioner skaleres dynamisk via funktionen `Px()` i `uUI_ModuleBase.pas` i forhold til 96 DPI.

### 3.3 Kompilering på Linux (GTK2 / Qt5 / Qt6)

Linux med GTK2 er den primære reference- og testplatform (FPC 3.2.2, Lazarus 3.0).

```bash
# 1. Installér afhængigheder (Debian/Ubuntu)
sudo apt install lazarus lcl-gtk2 fpc

# 2. Udpak og kompilér rent
mkdir -p ~/EESuitePro10 && cd ~/EESuitePro10
unzip ~/Downloads/EESuitePro_Etape10.zip
cd EESuitePro
lazbuild -B EESuitePro.lpi
./EESuitePro
```

En fejlfri kompilering afsluttes uden `Warning:`- eller `Error:`-linjer (kun compiler-hints/notes). På Unix-systemer sikrer `cthreads` øverst i `EESuitePro.lpr` korrekt trådunderstøttelse.

*Alternativt widgetset (ikke testet):*
```bash
sudo apt install libqt5pas-dev
lazbuild -B --ws=qt5 EESuitePro.lpi
```

### 3.4 Kompilering på macOS (Cocoa)

> **ADVARSEL:** macOS-kompilering er ikke afprøvet af udvikleren, men koden anvender udelukkende standard-LCL/FCL/TAChart.

```bash
xcode-select --install
cd ~/EESuitePro10/EESuitePro

# Apple Silicon (M1/M2/M3/M4)
lazbuild -B --ws=cocoa --cpu=aarch64 --os=darwin EESuitePro.lpi

# Intel x86_64
lazbuild -B --ws=cocoa --cpu=x86_64 --os=darwin EESuitePro.lpi
```
Opret efterfølgende et `.app`-bundle via **Projekt → Projektindstillinger → Programindstillinger → Opret applikationsbundle**, så menulinje og tastaturfokus fungerer korrekt i macOS.

### 3.5 Verifikation af aktiv build-version

| Kontrolpunkt | Forventet visning i Etape 10 |
| :--- | :--- |
| **Hjælp → Om EE-Suite Pro** (linje 1) | `EE-Suite Pro 1.0.0 (Etape 10 – med brugermanual)` |
| **Hjælp → Om EE-Suite Pro** (sidste linje) | `Brugermanual: Hjælp → Brugermanual eller F1.` |
| **Menulinje → Hjælp** | `Brugermanual (F1)`, `Indholdsfortegnelse`, `Om EE-Suite Pro` |
| **Værktøjslinje** | Knappen **Hjælp** placeret yderst til højre |
| **Faneblade** | 12 fagmoduler (`1 Op-Amp & Filtre` … `12 PID & PLL`) + `Værktøjer` |

---

## 4. Softwarearkitektur og kildekodestruktur

### 4.1 Lagdelt systemarkitektur

EE-Suite Pro er opbygget i tre strengt adskilte lag, hvor afhængigheder udelukkende peger nedad:

```text
+------------------------------------------------------------------------------+
|  EESuitePro.lpr   (FPU-maske, Application.Scaled, opretter TMainForm)        |
+------------------------------------------------------------------------------+
|  UI-LAG  (LCL + TAChart, 100 % kodebaseret GUI uden .lfm)                    |
|   uMainForm ── menu, værktøjslinje, faner, statuslinje, projekt- og eksport- |
|   |            kommandoer, F1                                                |
|   +-- uUI_Help ─────── interaktiv brugermanual (15 kapitler, HTML-eksport)    |
|   +-- uUI_Tools ────── Værktøjer-fanen (11 hurtigberegnere)                   |
|   +-- uUI_Mod1 … uUI_Mod12  ── arver alle fra TEEModuleFrame (uUI_ModuleBase) |
+------------------------------------------------------------------------------+
|  MOTORLAG  (GUI-uafhængigt, kun RTL/FCL – direkte genbrugeligt i CLI/tests)  |
|   uEngine_Mod1 … uEngine_Mod12, uEngine_Mod2_FieldSolver/_PCBSI/_Thermal,    |
|   uEngine_Mod3_PDN/_SMPS/_Power, uEngine_Mod4_EMC/_ESD, uEngine_Mod6_Match/  |
|   _Link, uEngine_Tools                                                       |
+------------------------------------------------------------------------------+
|  KERNEBIBLIOTEK  (GUI-uafhængigt)                                            |
|   uCore_UnitParser   ingeniørnotation <-> tal, SPICE-format                  |
|   uCore_ESeries      E6–E192, nærmeste/op/ned, serie/parallel                |
|   uCore_DSP          kompleks matematik, polynomier, SOS, FFT, bilineær      |
|   uCore_Export       SPICE-netliste, C-header, BOM, JSON                     |
+------------------------------------------------------------------------------+
        ^ Afhængigheder peger kun nedad: UI -> Motor -> Kerne
```

### 4.2 Komplet oversigt over projektets 42 kildefiler

**Projekt- og brugerfladefundament (5 filer)**
* `EESuitePro.lpi` / `EESuitePro.lpr`: Lazarus-projektfil og program-entry med High-DPI og FPU-maskering.
* `uMainForm.pas`: Hovedvindue, global E-serie-vælger, filhåndtering, eksport-dispatch og `F1`-hjælpeopslag.
* `uUI_ModuleBase.pas`: Abstrakt basisklasse `TEEModuleFrame` samt DPI-hjælpere (`Px`), `MakeEngEdit` og `TAChart`-opsætning.
* `uUI_Help.pas`: Indbygget brugermanual med 15 kapitler, 56 sektioner, historik, fuldtekstsøgning og offline HTML-eksport.

**Kernebibliotek (4 filer)**
* `uCore_UnitParser.pas`: Fejltolerant parser og formateringsmotor for ingeniørnotation og SPICE-værdier.
* `uCore_ESeries.pas`: IEC 60063 E6–E192-tabeller samt algoritmer til enkelt-, serie- og paralleloptimering.
* `uCore_DSP.pas`: Kompleks aritmetik, polynomierødder, biquad-kaskader, group delay, step-respons, FFT og bilineær transformation.
* `uCore_Export.pas`: Generatorer til SPICE-netlister (`.cir`), C99-headers (`.h`), styklister (`.csv`/`.md`) og JSON-projektfiler.

**Fagmoduler & Værktøjer (33 filer)**
* **Modul 1:** `uEngine_Mod1_FilterOpAmp.pas`, `uUI_Mod1_FilterOpAmp.pas`
* **Modul 2:** `uEngine_Mod2_FieldSolver.pas`, `uEngine_Mod2_PCBSI.pas`, `uEngine_Mod2_Thermal.pas`, `uUI_Mod2_PCBSI.pas`
* **Modul 3:** `uEngine_Mod3_PDN.pas`, `uEngine_Mod3_SMPS.pas`, `uEngine_Mod3_Power.pas`, `uUI_Mod3_PDNSMPS.pas`
* **Modul 4:** `uEngine_Mod4_EMC.pas`, `uEngine_Mod4_ESD.pas`, `uUI_Mod4_EMC.pas`
* **Modul 5:** `uEngine_Mod5_HV.pas`, `uUI_Mod5_HV.pas`
* **Modul 6:** `uEngine_Mod6_Match.pas`, `uEngine_Mod6_Link.pas`, `uUI_Mod6_RF.pas`
* **Modul 7:** `uEngine_Mod7_MixedSignal.pas`, `uUI_Mod7_MixedSignal.pas`
* **Modul 8:** `uEngine_Mod8_Sensors.pas`, `uUI_Mod8_Sensors.pas`
* **Modul 9:** `uEngine_Mod9_Discrete.pas`, `uUI_Mod9_Discrete.pas`
* **Modul 10:** `uEngine_Mod10_DigitalIO.pas`, `uUI_Mod10_DigitalIO.pas`
* **Modul 11:** `uEngine_Mod11_Battery.pas`, `uUI_Mod11_Battery.pas`
* **Modul 12:** `uEngine_Mod12_ControlPLL.pas`, `uUI_Mod12_ControlPLL.pas`
* **Værktøjer:** `uEngine_Tools.pas`, `uUI_Tools.pas`

### 4.3 Basisklassen `TEEModuleFrame` og udvidelse med nye moduler

Enhver modulramme arver fra `TEEModuleFrame` og implementerer kontrakten for tilstandslagring, E-serie-opdatering og eksport:

```pascal
type
  TMyModule = class(TEEModuleFrame)
  public
    function ModuleID: string; override;          // Unik JSON-nøgle, fx 'mod13_eksempel'
    procedure SaveState(Obj: TJSONObject); override;
    procedure LoadState(Obj: TJSONObject); override;
    procedure ResetToDefaults; override;
    function SupportsCHeader: Boolean; override;
    procedure BuildCHeader(H: TCHeaderWriter); override;
  end;
```

---

## 5. Brugergrænseflade og grundlæggende betjening

### 5.1 Hovedvindue, værktøjslinje og tastaturgenveje

```text
+--------------------------------------------------------------------------------+
| Fil   Værktøjer   Hjælp                                                        |
+--------------------------------------------------------------------------------+
| [Nyt][Åbn...][Gem] | E-serie (R): [E96 v] | [SPICE .cir][BOM CSV][BOM MD][C-header] | [Hjælp] |
+--------------------------------------------------------------------------------+
| 1 Op-Amp & Filtre | 2 PCB & SI | 3 PDN & SMPS | ... | 12 PID & PLL | Værktøjer |
+----------------------+---------------------------------------------------------+
| Indtastningskolonne  | Resultattabeller, interaktive grafer og under-faner     |
| (fast bredde,        |                                                         |
|  lodret rulning)     | <-- Trækbar splitter                                    |
+----------------------+---------------------------------------------------------+
| Statuslinje: Viser seneste handling, eksportsti eller fejlmeddelelse           |
+--------------------------------------------------------------------------------+
```

**Automatisk genberegning & validering:**  
Når et felt ændres, starter en debounce-timer på ca. 250 ms, hvorefter modulet genberegnes automatisk.
* **Gyldigt felt:** Tooltippen viser den fortolkede SI-værdi (f.eks. `4,7 kΩ` for `4k7`).
* **Ugyldigt felt:** Feltet markeres med rød baggrund, tooltippen forklarer fejlen, og beregningen falder midlertidigt tilbage på standardværdien uden programnedbrud.

| Genvej | Funktion | Genvej | Funktion |
| :--- | :--- | :--- | :--- |
| `F1` | Åbn manual ved aktivt moduls kapitel | `Ctrl+E` | Eksportér SPICE-netliste (`.cir`) |
| `F2` | Skift til *Værktøjer*-fanen | `Ctrl+H` | Eksportér samlet C99-header (`.h`) |
| `Ctrl+N` | Nyt projekt (nulstil alle moduler) | `Ctrl+Q` | Afslut programmet |
| `Ctrl+O` | Åbn projektfil (`.eeproj.json`) | `Alt+←` / `Alt+→` | Tilbage / Frem i manualvinduet |
| `Ctrl+S` | Gem projektfil | `Ctrl+F` | Fokusér søgefelt i manualvinduet |
| `Ctrl+Shift+S` | Gem projektfil som... | `Esc` | Luk manualvinduet |

### 5.2 Enhedsparser og ingeniørnotation (IEC 60062)

| Notationstype | Syntaks / Tegn | Eksempel | Fortolket værdi |
| :--- | :--- | :--- | :--- |
| **SI-præfiks som suffiks** | `p`, `n`, `u`, `µ`, `m`, `k`, `M`, `G`, `T` | `100n` / `50m` | $100 \times 10^{-9}$ / $0{,}05$ |
| **Præfiks som decimaltegn** | `4k7`, `2u2`, `1M5` | `4k7` / `2u2` | $4700$ / $2{,}2 \times 10^{-6}$ |
| **`R` som decimaltegn** | `4R7`, `R47` | `4R7` / `R47` | $4{,}7$ / $0{,}47$ |
| **Mega-præfiks** | `M`, `meg`, `MEG` | `1Meg` / `1M` | $10^6$ (bemærk: `m` er milli) |
| **Enhedsangivelse** | `Ohm`, `Ω`, `F`, `H`, `Hz`, `V`, `A`, `W`, `s` | `4,7 kΩ` | $4700$ |
| **Decimaltegn & eksponent** | Komma `,` eller punktum `.`, `e`/`E` | `1,5e-6` | $1{,}5 \times 10^{-6}$ |

> **ADVARSEL OM STOR/LILLE `M`:** I indtastningsfelterne er `m` milli ($10^{-3}$) og `M`/`Meg` mega ($10^6$). Da SPICE ikke skelner mellem store og små bogstaver (hvor `1M` tolkes som 1 milli), skriver EE-Suite Pro altid `Meg` i eksporterede `.cir`-netlister.

### 5.3 Grafer (TAChart), tabeller og komponentreferencer

* **Zoom i grafer:** Træk et rektangel med musen fra øverste venstre til nederste højre hjørne. Klik i grafen (eller træk modsat) for at nulstille zoom.
* **Redigerbare tabeller (`TStringGrid`):** Klik direkte i cellen, indtast værdi i ingeniørnotation og tryk `Enter` eller `Tab`.
* **Systematisk komponentnummerering (Refdes):** Hvert modul har sit eget nummerområde (f.eks. `R101`/`C101` for trin 1 i Modul 1, `R301` i Modul 3, `R1201` i Modul 12). Samme reference benyttes konsekvent i brugerfladen, SPICE-netlisten, BOM'en og C99-headeren.

---

## 6. Værktøjer-fanen: De 11 hurtigberegnere

Fanen **Værktøjer** (`F2`) indeholder 11 hurtigberegnere. Den globale E-serie i værktøjslinjen styrer modstande, mens kondensator- og spoleserier vælges lokalt. Indstillingerne gemmes under `tools_eseries` i `.eeproj.json`.

### 6.1 Enheder, AWG, niveauomregning & E-serie-syntese

```text
SERIE:                             PARALLEL:
                                         +---[ R1 ]---+
o---[ R1 ]---[ R2 ]---o            o-----+            +-----o
                                         +---[ R2 ]---+
```

* **E-serie-syntese (IEC 60063):** Finder nærmeste værdi i E6–E192 samt bedste 2-komponent-kombination (serie, parallel eller begge). Med feltet **Låst komponent** kan du låse én komponentværdi (f.eks. en lagerført `10k`-modstand) og finde den optimale partner.
* **AWG-konvertering (0000 til AWG 40):** Omregner mellem AWG-nummer, diameter (mm/mil), tværsnit ($\text{mm}^2$/cmil) og ledermodstand ($\text{m}\Omega/\text{m}$ for kobber ved $20\ ^\circ\text{C}$, $\rho_{Cu} = 17{,}241\ \text{n}\Omega\cdot\text{m}$):
  $$d(n) = 0{,}127\ \text{mm} \cdot 92^{(36 - n)/39}, \qquad A = \frac{\pi d^2}{4}, \qquad R' = \frac{\rho_{Cu}}{A}$$
  *(For 0000, 000 og 00 anvendes $n = -3, -2, -1$. Kontrol: AWG 10 giver $2{,}588\ \text{mm}$, $5{,}261\ \text{mm}^2$ og $3{,}277\ \text{m}\Omega/\text{m}$.)*
* **Effekt- og spændingsniveauer (sinus ved $Z_0$):**
  $$P = 1\ \text{mW} \cdot 10^{\,\text{dBm}/10}, \qquad V_{rms} = \sqrt{P \cdot Z_0}, \qquad V_{pk} = \sqrt{2}\,V_{rms}, \qquad V_{pp} = 2\sqrt{2}\,V_{rms}$$

### 6.2 Decibel-beregner (dB, dBm, dBFS, kohærent/inkohærent sum)

```text
FORHOLD:                           0 dBFS SINUS (ADC / DAC):
                                     +V_FS --   .-.
P1, V1 --> [ Blok ] --> P2, V2         0 V --  /   \  /  V_rms = V_FS / sqrt(2)
                                     -V_FS --       '-'
```

* **Effekt- og spændingsforhold:** $G_P = 10\log_{10}(P_2/P_1)$ og $G_V = 20\log_{10}(V_2/V_1)$.
* **Summering af niveauer (semikolonsepareret, f.eks. `-10; -10; -13`):**
  $$L_{inkohærent} = 10\log_{10}\sum 10^{L_i/10}, \qquad L_{kohærent} = 20\log_{10}\sum 10^{L_i/20}$$
* **Referenceenheder:** `dBm` (1 mW), `dBW` (1 W), `dBV` (1 Vrms), `dBu` (0,7746 Vrms = 1 mW i 600 Ω), `dBµV` (1 µVrms), `dBFS` (fuldskala sinus-topværdi $V_{FS}$) og `dBc` (relativt til bærebølge).

### 6.3 Netværkskonvertering (Y ↔ Δ) & resistive dæmpningsled

```text
STJERNE (Y):                       TREKANT (Delta):
      1                                  1
      o                                  o
      |                                 / \
    [Z1]                            [Z_C] [Z_B]
      |                               /     \
      +-----o 3                  2 o---[Z_A]---o 3
     /
  [Z2]
   /
  o 2

PI-LED:                            T-LED:
o-----[ R_serie ]-----o            o---[ R1 ]---+---[ R2 ]---o
   |               |                            |
 [R_sh1]         [R_sh2]                      [R3]
   |               |                            |
GND+---------------+GND            GND----------+----------GND

BRIDGED-T (Z_in = Z_out):          L-PAD (tilpasset ved Z_in):
   +---[ R_bro ]---+               o---[ R_serie ]---+---o
   |               |                                 |
o--+-[Z0]-+-[Z0]---+--o                            [R_shunt]
          |                                          |
      [R_shunt]                    GND---------------+---GND
          |
GND-------+-------GND
```

* **Kompleks Y ↔ Δ:**
  $$Z_{ab} = \frac{Z_a Z_b + Z_b Z_c + Z_c Z_a}{Z_c}, \qquad Z_a = \frac{Z_{ab} Z_{ca}}{Z_{ab} + Z_{bc} + Z_{ca}}$$
* **Dæmpningsled (Pi, T, Bridged-T og L-pad):** Med effektforholdet $K = 10^{A_{dB}/10}$ og $r = Z_{max}/Z_{min}$ kræver impedanstilpasning mindst $K_{min} = (\sqrt{r} + \sqrt{r-1})^2$. Efter E-serie-afrunding løses netværket med en nodeanalyse, som viser faktisk dæmpning, $Z_{in}$, $Z_{out}$, return loss samt effektafsættelse (W) i hver enkelt modstand.

### 6.4 Spændingsdeler (n-kæde & 2-R E-serie-optimering)

```text
KAEDE AF n MODSTANDE:              2-R-OPTIMERING:
     V_in                               V_in
      |                                  |
    [ R1 ]                             [ R1 ]  (øverst)
      |                                  |
      +--> V1 --[ R_last1 ]-- GND        +---> V_out
      |                                  |
    [ R2 ]                             [ R2 ]  (nederst)
      |                                  |
      +--> V2 --[ R_last2 ]-- GND       GND
      :
    [ Rn ]
      |
     GND
```

* **n-modstandskæde (op til 12 led):** Løser det tridiagonale ligningssystem $\mathbf{G}\mathbf{V} = \mathbf{I}$ eksakt med Thomas-algoritmen og viser ubelastet og belastet knudespænding samt strøm og effekttab i hver modstand.
* **2-R E-serie-optimering:** Søger i intervallet $\frac{1}{3}$ til $3\times$ den ønskede sum $(R_1 + R_2)$ og returnerer de 8 bedste E-serie-par for $V_{out} = V_{in}\frac{R_2}{R_1 + R_2}$.

### 6.5 Strømdeler (n parallelle grene)

```text
       I_in (eller V_in)
        |
  +-----+-----+--- ... ---+
  |     |     |           |
 [R1]  [R2]  [R3]        [Rn]
  | I1  | I2  | I3        | In
  +-----+-----+--- ... ---+
        |
       GND
```

Beregner strøm $I_k = I_{in}\frac{G_k}{\sum G_i}$ ($G_k = 1/R_k$), procentuel andel og effekttab for op til 12 parallelle grene.

### 6.6 Frekvenskompenseret RC-attenuator (Oscilloskopprobe)

```text
  V_ind -+-[ R1 ]-+-+-[ R2 ]-+- ... -+-+-----> V_ud
         |        | |        |       | |
         +-[C_s1]-+ +-[C_s2]-+      [Rn] [C_sn] [C_in]
         +-[C_t1]-+ +-[C_t2]-+       |   |      |
                                  GND+---+------+GND
```

Dimensionerer kompensationskondensatorer $C_{t,k}$ for op til 12 sektioner, så tidskonstanten er ens i alle led: $R_k(C_{s,k} + C_{t,k}) = \tau$. Grafen viser både det realiserede E-serie-respons samt under- og overkompensering.

### 6.7 Effekttab og stationær kølepladedimensionering

```text
MED KØLEPLADE:
  [P] --> (T_J) -[R_thJC]-> (T_C) -[R_thCS]-> (T_S) -[R_thSA]-> (T_A)
           Chip              Kapsel  Pasta/Pad Køleplade         Luft

UDEN KØLEPLADE:
  [P] --> (T_J) -------------------[ R_thJA ]-----------------> (T_A)
```

* **Lineær regulator:** $P = (V_{in} - V_{out})I_{last} + V_{in}I_Q$
* **MOSFET (eksakt temperaturkobling):** $P = I_{rms}^2 R_{DS(on),25}(1 + \alpha(T_J - 25\ ^\circ\text{C}))$. Hvis $\alpha I^2 R\,R_\theta \ge 1$, detekteres **termisk løbskhed**.
* **Kølepladekrav:** $R_{\theta SA,\max} = \frac{T_{J,\max} - T_A}{P} - R_{\theta JC} - R_{\theta CS}$.

### 6.8 Batterilevetid (Hurtigestimat)

```text
  Strøm I
    ^
I_a |   +---+               +---+
    |   |   |               |   |
I_s |---+   +---------------+   +---> Tid
        |<->|<------------->|
         t_a       t_s
```

Beregner middelstrøm $I_{avg} = \frac{I_a t_a + I_s t_s}{t_a + t_s}$ og estimeret driftstid $\frac{C \cdot \text{udnyttelse}}{I_{avg}}$. Til avancerede profiler med flere tilstande, temperaturkurver og selvafladning henvises til [Modul 11](#711-modul-11-batteri-energy-harvesting--lavenergibudget).

### 6.9 RC-tidskonstanter, Schmitt-oscillator & NE555

```text
RC-LED:                            SCHMITT-OSCILLATOR:
                                        +-----[ R ]-----+
  V_CC --[ R ]--+--> V_C                |     |\        |
                |                       +-----| >O------+--> Ud
               [C]                            |/
                |                       +-----+
               GND                     [C] -- GND (V_T+ / V_T-)

NE555 ASTABIL (Duty > 50%):        NE555 MONOSTABIL:
       V_CC                               V_CC
        |                                  |
      [R_A]                               [R]
        |                                  |
        +-----> DISCH (ben 7)              +-----> DISCH/THRES (6,7)
        |                                  |
      [R_B]                               [C]
        |                                  |
        +-----> THRES/TRIG (2,6)          GND     (TRIG ben 2)
        |
       [C]
        |
       GND
```

* **RC-opladning/afladning:** $t_{op} = \tau\ln\frac{V_{CC} - V_0}{V_{CC} - V_{th}}$ og $t_{af} = \tau\ln\frac{V_{CC}}{V_{th}}$ ($\tau = RC$), inkl. tabel for $1\tau$–$5\tau$.
* **Schmitt-oscillator:** $t_H = \tau\ln\frac{V_{CC} - V_{T-}}{V_{CC} - V_{T+}}$ og $t_L = \tau\ln\frac{V_{T+}}{V_{T-}}$.
* **NE555 (1/3 og 2/3 $V_{CC}$):** Astabil $t_H = \ln(2)(R_A + R_B)C$, $t_L = \ln(2)R_B C$; Monostabil $t = \ln(3)RC \approx 1{,}1\,RC$.

### 6.10 Spændingsfald i kabler og tværsnitssyntese (IEC 60228)

```text
DC / 1-FASET (Frem + retur = 2*L):
  V_kilde (+) ----[ Leder: L, A, rho(T) ]----> (+)
                                                  [ Last: I ]
  V_kilde (-) <---[ Leder: L, A, rho(T) ]----- (-)
  dV = 2 * L * I * rho(T) / A

3-FASET SYMMETRISK (Linje-linje = sqrt(3)*L):
  L1 ----[ L, A, rho(T) ]---->
  L2 ----[ L, A, rho(T) ]---->  [ 3-faset last: I ]
  L3 ----[ L, A, rho(T) ]---->
  dV (linje-linje) = sqrt(3) * L * I * rho(T) / A
```

Beregner temperaturkorrigeret resistivitet $\rho(T) = \rho_{20}(1 + \alpha(T - 20\ ^\circ\text{C}))$ for Cu ($\rho_{20} = 17{,}241\ \text{n}\Omega\cdot\text{m}$, $\alpha = 0{,}00393/\text{K}$) og Al ($\rho_{20} = 28{,}264\ \text{n}\Omega\cdot\text{m}$, $\alpha = 0{,}00403/\text{K}$), og finder mindste standardtværsnit efter **IEC 60228** (0,5–630 $\text{mm}^2$) samt nærmeste AWG.

### 6.11 Simple passive filtre (RC, RL og 2. ordens LC)

```text
RC LAVPAS:                         RC HØJPAS:
  Ind --[ R ]--+--> Ud               Ind --[ C ]--+--> Ud
               |                                  |
              [C]                                [R]
               |                                  |
  GND ---------+-- GND               GND ---------+-- GND

RL LAVPAS:                         RL HØJPAS:
  Ind --[ L ]--+--> Ud               Ind --[ R ]--+--> Ud
               |                                  |
              [R]                                [L]
               |                                  |
  GND ---------+-- GND               GND ---------+-- GND

LC LAVPAS (Serie-R-L-C):           LC HØJPAS (Serie-R-C-L):
  Ind --[ R ]--[ L ]--+--> Ud        Ind --[ R ]--[ C ]--+--> Ud
                      |                                  |
                     [C]                                [L]
                      |                                  |
  GND ----------------+-- GND        GND ----------------+-- GND
```

Beregner ideelle og E-serie-afrundede komponenter samt faktisk $-3\ \text{dB}$-frekvens og Bode-plot:
$$f_{c,\text{RC}} = \frac{1}{2\pi RC}, \qquad f_{c,\text{RL}} = \frac{R}{2\pi L}, \qquad f_{0,\text{LC}} = \frac{1}{2\pi\sqrt{LC}}, \quad Q = \frac{\sqrt{L/C}}{R}$$

---

## 7. Fagmodul 1–12: Komplet teknisk reference

### 7.1 Modul 1: Op-amp & aktive filtre

**Under-faner:** *Aktiv filtersyntese* (resultatfaner: *Bode*, *Group delay*, *Step-respons*, *Pol/nul*, *Trin & komponenter*, *Rapport*) og *Op-amp applikationsbibliotek*.

#### Filtertopologier (1. og 2. ordens sektioner)

```text
SALLEN-KEY LP2 (Ikke-inverterende, K = 1 + Rf/Rg):
               +---------[ C1 ]---------+
               |                        |
  Ind --[ R1 ]-+--[ R2 ]--+----|\       |
                          |    | \      |
                         [C2]  |  >-----+---> Ud
                          |  +-| /      |
                         GND | |/     [ Rf ]
                             +----------+
                             |
                           [ Rg ]
                             |
                            GND

MFB LP2 (Multiple Feedback, Inverterende, H0 = -R2/R1):
               +---------[ C1 ]---------+
               |                        |
               +---------[ R2 ]---------+
               |                        |
  Ind --[ R1 ]-+--[ R3 ]--+----|\       |
                          |    | \      |
                         [C2]  |  >-----+---> Ud
                          |  +-| /
                         GND | |/
                            GND

MFB BP2 (Båndpas / Deliyannis-Friend):     TWIN-T NOTCH (Med bootstrap-Q):
               +---------[ C1 ]---------+         +-----[ R ]-----+-----[ R ]-----+
               |                        |         |               |               |
               +---[ R2 ]---+           |  Ind ---+               +---[ 2*C ]-----+-> Buf -> Ud
               |            |           |         |               |               |    |
  Ind --[ R1 ]-+--[ C2 ]----+--|\       |         +-----[ C ]-----+-----[ C ]-----+    |
               |               | \      |                         |                    |
              [R3]             |  >-----+-> Ud                 [ R/2 ]                 |
               |             +-| /                                |                    |
              GND            | |/                                 +--- (Bootstrap) ----+
                            GND

KHN STATE-VARIABLE (3 op-amps: HP, BP, LP + Notch-summer):
  Ind --> [ Summer ] --> (HP) --> [ Int.1 ] --> (BP) --> [ Int.2 ] --> (LP)
              ^                      |                      |
              +------ Q-feedback ----+                      |
              +----------------- w0-feedback ---------------+

TOW-THOMAS BIQUAD (3 op-amps: BP, LP + summer til HP/Notch):
  Ind --> [ Dæmpet Int.1 ] --> (BP) --> [ Int.2 ] --> (LP)
                 ^                                       |
                 +-------------- feedback ---------------+
```

#### Kaskade, Q-sortering og digital tvilling (Biquad SOS)

```text
KASKADE & Q-SORTERING (Eks. 4. orden = 2 x 2. ordens trin):
  Ind ---> [ Trin 1: Lav Q ] ---> [ Trin 2: Høj Q ] ---> Ud
  Refdes: R101/C101/U101 (Trin 1), R201/C201/U201 (Trin 2)...

DIGITAL TVILLING (Bilineær transformation med prewarp):
  x[n] ---> [ b0 + b1*z^-1 + b2*z^-2 ] / [ 1 + a1*z^-1 + a2*z^-2 ] ---> y[n]
```

* **Approksimationer:** Butterworth, Chebyshev I, Bessel, Invers Chebyshev og Elliptisk (Cauer via Landen-transformation og Jacobis elliptiske funktioner).
* **MNA-simulering & GBW:** Kredsløbet analyseres med kompleks *Modified Nodal Analysis* (MNA) med de faktiske E-serie-værdier og enkeltpolet op-amp-model $A(s) = \frac{A_{OL}}{1 + s\,A_{OL}/(2\pi\,\text{GBW})}$. Tommelfingerregel for Sallen-Key: $\text{GBW} > 100\,Q^2 f_0$.
* **Monte Carlo:** Simulerer spredning over R- og C-tolerancer (uniform eller gaussisk med $3\sigma = \text{tolerance}$) og tegner envelope-kurver i Bode-plottet.
* **Digitalisering til C99:** Bilineær transformation $s = \frac{2}{T}\frac{z-1}{z+1}$ med prewarp $\omega_a = \frac{2}{T}\tan(\omega_d T/2)$ (kræver $f_s > 2 f_{\max}$). Eksporterer både `FILTER_SOS` (`{b0, b1, b2, a1, a2}`) og `FILTER_SOS_CMSIS` (`{b0, b1, b2, -a1, -a2}` til `arm_biquad_cascade_df1_f32`).

#### Op-amp applikationsbibliotek (13 standardkoblinger)

```text
1. INVERTERENDE:                  2. IKKE-INVERTERENDE:
         +---[ Rf ]---+                     +---[ Rf ]---+
         |            |                     |            |
  Vin -[Rin]-|\       |              Vin ---|-\          |
             | >------+-> Vout              |  >---------+-> Vout
         GND-|/                         GND-[Rg]-+
  Vout = -(Rf/Rin)*Vin               Vout = (1 + Rf/Rg)*Vin

3. SUMMERENDE:                    4. DIFFERENSFORSTÆRKER:
  V1 -[R1]-+---[ Rf ]---+                   +---[ R2 ]---+
  V2 -[R2]-+            |            V1 -[R1]-|\         |
           +--|\        |                     | >--------+-> Vout
              | >-------+-> Vout     V2 -[R1]-+-|/
          GND-|/                                |
  Vout = -Rf * sum(Vi/Ri)                      [R2]--GND

5. INSTRUMENTERINGSFORST. (3 op-amps):
  V1 ---|\        +--[R2]--+--[R3]--+
        | >--[R]--+        |        |
  +-Rg--+         +--|\    |        |
  |                  | >---+        +--|\
  +-Rg--+         +--|/                | >---> Vout
        | >--[R]--+        +--[R2]-----+
  V2 ---|/                 |
                          [R3]--GND
  G = (1 + 2*R/Rg) * (R3/R2)

6. TIA (Transimpedans):           7. CURRENT-SENSE (Shunt):
         +---[ Cf ]---+              I --> [ R_shunt ] --> Last
         |            |                    |         |
         +---[ Rf ]---+                   [R1]      [R1]
         |            |                    |         |
  I_in --+--|\        |              Differensforst. (Gain G)
            | >-------+-> Vout       Vout = I * R_shunt * G
        GND-|/

8. HOWLAND STRØMKILDE:            9. PRÆCISIONSENSRETTER:
         +---[ R2 ]---+                     +-[D2]-+---[ Rf ]---+
         |            |                     |      |            |
  V1 -[R1]-|\         |              Vin -[Rin]-|\ |            |
           | >--------+--[R4]-+                 | >+-[D1]-------+-> Vout
  V2 -[R1]-+-|/               +-> Iout      GND-|/
             |                |
            [R2]--GND        [R_last]--GND

10. PEAK-DETEKTOR:                11. KOMPARATOR MED HYSTERESE:
  Vin --|\                                  +-----[ R2 ]-----+
        | >--[ D ]--+---> Vout              |                |
     +--|/          |                Vin ---|-\              |
     |             [C_hold]                 |  >-------------+-> Vout
     +--------------+-- GND          Vref --+-|/

12. STØJBEREGNING:                13. R_ISO STABILISERING:
  e_tot = sqrt(e_n^2 + (i_n*R)^2 + 4*k*T*R)
  V_n   = e_tot * sqrt(BW_støj)      Op-amp ---> [ R_iso ] ---+---> Vout
  f_-3dB ~= GBW / noise_gain                                  |
  f_p     = SR / (2 * pi * Vout,pk)                         [C_L] -> GND
```

---

### 7.2 Modul 2: High-Speed PCB & signalintegritet (SI)

**Under-faner:** *Impedans*, *Tab & S-parametre*, *Timing & skew*, *Strøm (IPC-2152)*, *Vias* og *Spiralspole*.

#### Transmissions- og impedansstrukturer (Tværsnit)

```text
MICROSTRIP:                        EMBEDDED MICROSTRIP:
        [ W ]                        .......... eps_r ..........
       +-----+  <- T                 :         [ W ]           : H2
  .....|=====|.....                  :        +-----+  <- T    :
  :    dielektrikum : H              :   .....|=====|.....     :
  :     (eps_r)     :                :   :                 : H :
  =================== GND            =========================== GND

STRIPLINE:                         ASYMMETRISK STRIPLINE:
  =================== GND            =========================== GND
  :                 :                :      (H2 != H)          : H2
  :      [ W ]      : H              :      [ W ]              :
  :     +-----+     :                :     +-----+  <- T       :
  :     |=====|<-T  :                :     |=====|             : H
  :                 : H              :                         :
  =================== GND            =========================== GND

EDGE-COUPLED MICROSTRIP:           EDGE-COUPLED STRIPLINE:
      [ W ]  S  [ W ]                =========================== GND
     +-----+<->+-----+  <- T         :    [ W ]  S  [ W ]      :
  ...|=====|...|=====|...            :   +-----+<->+-----+     : H
  :         eps_r       : H          :   |=====|   |=====|<-T  :
  ======================= GND        =========================== GND

BROADSIDE-COUPLED STRIPLINE:       GCPW (Coplanar Waveguide m. GND):
  ======================= GND        GND    S    [ W ]    S    GND
  :       [ W ]         :            ====+<--->++-----++<--->+====
  :      +-----+        : H          ....|=====||=====||=====|....
  :      |=====|<-T     :            :          eps_r            : H
  :                     : H2         ============================= GND
  :      +-----+        :
  :      |=====|        : H          Zdiff = 2 * Z0o
  ======================= GND        t_pd  = sqrt(eps_eff) / c0
```

* **Lukkede formler & 2D Laplace-feltløser:** Microstrip (Hammerstad-Jensen + Kirschning-Jansen dispersion), Stripline (Wheeler), Koblet microstrip (Kirschning-Jansen), Koblet stripline (Cohn) og GCPW (konform afbildning). Med **Kør 2D feltløser** løses Laplace-ligningen på et ikke-uniformt gitter med SOR:
  $$Z_0 = \frac{1}{c_0\sqrt{C \cdot C_{luft}}}, \qquad \varepsilon_{eff} = \frac{C}{C_{luft}}$$
* **Højfrekvenstab & ruhed:** Wheelers inkrementelle induktans med skin-dybde $\delta = \sqrt{\frac{\rho}{\pi f \mu_0}}$, Hammerstad/Groisse/Huray kobberruhed og kausal Djordjevic-Sarkar dielektrisk model. S-parametre ($S_{21}, S_{11}$) beregnes via RLGC $\rightarrow$ ABCD.

#### Fiber weave skew, Meander, Vias og Spiralspole

```text
FIBER WEAVE SKEW (FR-4 glasbundter vs. harpiks):
  Ben +  ------======------======------   (Over glas: højere eps_r)
  Ben -  -------------------------------   (Over harpiks: lavere eps_r)
  -> Roter routing (fx 10 grader) for at midle effekten.

MEANDER / SERPENTINE:              VIA MED STUB & ANTIPAD:
        +---+   +---+                     Pad
        |   |   |   |                   +-----+
  ------+   +---+   +------          ===|     |===  Lag 1 (Signal ind)
        |<->|                        ---|     |---  Antipad
          S >= 3..4 * H              ===|     |===  Lag 2 (Signal ud)
                                        |     |  ^  Stub -> resonansdyk i S21
                                        +-----+  v

PLANAR SPIRALSPOLE (Mohan / Wheeler):
       +---------------+
       |  +---------+  |   L = (mu0 * n^2 * d_avg * c1 / 2) *
       |  |  +---+  |  |       (ln(c2 / rho) + c3*rho + c4*rho^2)
       |  |  |   o  |  |   rho = (d_ud - d_ind) / (d_ud + d_ind)
       |  |  +------+  |
       |  +------------+
  o----+
```

* **Strømbæreevne (IPC-2152 & Onderdonk):** Baseret på Brooks & Adam (2015) korrigeret for substrat, kobbervægt, nærhed til kobberplan samt vakuum/luft. Viser IPC-2221 ($I = k\,\Delta T^{0{,}44}A^{0{,}725}$) og Onderdonks fusing-strøm til sammenligning.
* **Vias:** $L_{via} = 2\cdot10^{-7}h(\ln(4h/d) + 1)$, stub-$\vert{}S_{21}\vert{}$, antipad, stitching-afstand ($\lambda/20$), Grover gensidig induktans og termiske vias.
* **SPICE-eksport:** RLGC-stige med 20 sektioner pr. bølgelængde ved $f_{\max}$ og C99-konstanter `EE_PCB_*`.

---

### 7.3 Modul 3: PDN & effektelektronik (SMPS)

**Under-faner:** *PDN*, *SMPS-effekttrin*, *Kompensation*, *RC-snubber* og *Termik*.

#### PDN (Power Distribution Network) & Kavitetsmodel

```text
  [ VRM ]---+-------+-------+-------+-------> [ Last: dI ]
  R_out     |       |       |       |
  L_out   [ESL1]  [ESL2]  [Plan]  (Port x,y)
            |       |       |
          [ESR1]  [ESR2]  [C_pl]  (Kavitet: a x b, afstand d)
            |       |       |
           [C1]    [C2]     |
            |       |       |
  GND ------+-------+-------+--------------- GND
```

* **Målimpedans & bank-SRF:** $Z_{target} = \frac{V_{DD} \cdot \text{ripple\%}}{\Delta I}$ og $\text{SRF} = \frac{1}{2\pi\sqrt{(\text{ESL} + L_{mount})C}}$.
* **Plan-kavitetsmodel (Okoshi/Lei):** Beregner planresonanser $f_{mn} = \frac{c_0}{2\sqrt{\varepsilon_r}}\sqrt{(m/a)^2 + (n/b)^2}$ og identificerer antiresonanstoppe samt frekvensbånd, hvor $Z_{target}$ overskrides.

#### SMPS-effekttrin & Sløjfekompensation (Type II og Type III)

```text
SYNKRON BUCK (Step-down):           BOOST (Step-up):
  Vin --[ Q1 ]--+--[ L ]--+-> Vout    Vin --[ L ]--+--[ D / Q2 ]-+-> Vout
                |         |                        |             |
              [ Q2 ]    [Cout]                   [ Q1 ]        [Cout]
                |         |                        |             |
  GND ----------+---------+-- GND     GND ---------+-------------+-- GND

INVERTERENDE BUCK-BOOST:            FLYBACK (Isoleret, Np : Ns):
  Vin --[ Q1 ]--+--[ D / Q2 ]-+-> -Vout Vin --+---)   (---+--[ D ]-+-> Vout
                |             |               |   ) | (   |        |
               [L]          [Cout]          [Q1]  ) | (   |      [Cout]
                |             |               |   ) | (   |        |
  GND ----------+-------------+-- GND   GND --+---)   (---+--------+-- GND

TYPE II KOMPENSATOR:                 TYPE III KOMPENSATOR:
                   +---[ C2 ]---+                      +---[ C2 ]---+
                   |            |                      |            |
                   +-[R2]-[C1]--+                      +-[R2]-[C1]--+
                   |            |                      |            |
  Vout --[ R1 ]----+----|\      |     Vout -+-[ R1 ]---+----|\      |
                   |    | \     |           |          |    | \     |
                 [Rbot] |  >----+-> Vcomp   +-[R3][C3]-+    |  >----+-> Vcomp
                   |  +-| /                            |  +-| /
                  GND | |/                           [Rbot] |/
                     Vref                              |   Vref
                                                      GND
```

* **Venable K-faktor:** $\varphi_{boost} = PM_{ønsket} - 90^\circ - \angle G_{plant}(f_c)$, $K_{II} = \tan(\varphi_{boost}/2 + 45^\circ)$, $K_{III} = \tan^2(\varphi_{boost}/4 + 45^\circ)$. Hold $f_c < f_{sw}/5$ og $f_c < f_{\text{RHPZ}}/3$ for boost/flyback.

#### RC-snubber & Transient Foster-netværk

```text
RC-SNUBBER:
  Switch-knude (V_sw) ---[ L_p (læk) ]---+---[ R_s ]---+
                                          |             |
                                        [C_p]         [C_s]
                                          |             |
  GND ------------------------------------+-------------+--- GND

TRANSIENT TERMISK MODEL (4-leds Foster J-C + interface + køleplade):
  [P_pk] -> (T_J) -[R1||C1]-[R2||C2]-[R3||C3]-[R4||C4]-[R_cs]-[R_sa||C_sa]-> (T_A)
```

* **RC-snubber:** Ud fra to ringefrekvenser ($f_0$ uden og $f_1$ med kendt $C_{add}$) findes $C_p = \frac{C_{add}}{(f_0/f_1)^2 - 1}$ og $L_p = \frac{1}{(2\pi f_0)^2 C_p}$.
* **Foster-pulstog:** $Z_{th}(t) = \sum R_i(1 - e^{-t/\tau_i})$ og $\Delta T_{J,pk} = P_{pk}\sum R_i\frac{1 - e^{-t_p/\tau_i}}{1 - e^{-T/\tau_i}}$.

---

### 7.4 Modul 4: EMC, EMI & ESD

**Under-faner:** *Knæfrekvens*, *Udstråling*, *Crosstalk*, *Skærmning*, *Ferritperle*, *CM-drossel* og *ESD*.

```text
TRAPEZ-PULS & SPEKTRUM-OMHYLLINGSKURVE:
      A |      +-----------+           dBuV |--------+
        |     /             \               |  0 dB  | \  -20 dB/dekade
      0 |----+               +---> t        |  /dek  |  +---------------+
             |<->|           |<->|          |        |  |               | \ -40 dB/dek
              t_r             t_r           +--------+--+---------------+--+--> log(f)
             |<----- tau ----->|                        f1              f2

DIFFERENTIAL-MODE (Sløjfe A):         COMMON-MODE (Kabel L som antenne):
  +---------[ Signal (I) ]---------+    [ Print / GND ] ====( Kabel L, I_CM )====>
  |                                |    E_CM = 1.257e-6 * f * L * I_CM / r
  +---------[ Retur (I)  ]---------+
  E_DM = 263e-16 * f^2 * A * I / r

SKÆRMNING (Schelkunoff):             FERRITPERLE & CM-DROSSEL:
  Indfaldende -> | R (Refleksion) |   Kilde -[Z_s]-+-[R_dc]-[L_fb||R_fb||C_fb]-+-[Z_L]
  bølge          | A (Absorption) |                                            |
                 | B (Multirefl.) |                                         [C_shunt]
  SE = A + R + B  [dB]                                                         |
                                                                              GND

ESD-SIMULERING (IEC 61000-4-2 Heidler-kilde):
  [ IEC 61000-4-2 ] --+---[ L_forb ]---+---[ L_trace ]---[ R_s ]---+--> IC
  2/4/6/8 kV kontakt [C_A]           [TVS]                       [C_pin]
  2/4/8/15 kV luft    |                |                           |
                     GND              GND                         GND
```

* **Knæfrekvens & kritisk længde:** $f_{knee} = 0{,}5/t_r$, $l_{krit} \approx t_r/(6 t_{pd})$, $f_1 = 1/(\pi\tau)$ og $f_2 = 1/(\pi t_r)$.
* **Udstråling:** Sammenlignes direkte med **CISPR 32** og **FCC Part 15** (Klasse A/B ved 3 m eller 10 m).
* **Crosstalk:** $K_b = \frac{1}{4}(L_m/L + C_m/C)$ og $\text{FEXT} = \frac{1}{2}(C_m/C - L_m/L)\frac{l\,t_{pd}}{t_r}$.
* **Skærmning:** Absorption $A = 8{,}686(t/\delta)\ \text{dB}$, fjernfeltsrefleksion $R = 168 - 10\log_{10}(\mu_r f/\sigma_r)\ \text{dB}$, og slidsdæmpning $SE_{slids} \approx 20\log_{10}(\lambda/(2l))$ (forringes med $10\log_{10}n$ ved $n$ huller).
* **ESD:** $1\ \text{nH}$ ledningsinduktans inducerer $30\ \text{V}$ ved $30\ \text{A/ns}$ – placér TVS-dioden helt tæt på stikket.

---

### 7.5 Modul 5: Højspænding & sikkerhedsisolation

**Under-faner:** *Creepage & clearance*, *Slids / fræsning* og *Paschen*.

```text
CREEPAGE & CLEARANCE:
  [ Kobber A ] <--- Clearance (gennem luft) ---> [ Kobber B ]
  =============+                                +=============
               | <-- Creepage (langs overfl.) -> |
               +--------------------------------+  (Isolator / PCB)

PRINTUDFRÆSNING / SLIDS (Top view & Tværsnit):
  +----------------------------------------------------------+
  |        Kobber A  [=======================]               |
  |  <-- e --> +-----------------------------------+ <-- e ->|
  |  ==========|           Fræset slids (w)        |=========|
  |            +-----------------------------------+         |
  |        Kobber B  [=======================]               |
  +----------------------------------------------------------+

  [ Kobber A ] <--- Clearance (d) ---> [ Kobber B ]
  =============+                       +=============
               |   Slidsbredde w       |  <- Printtykkelse t
               +-----------------------+
               |<--- Creepage-vej ---->| (går ned og op i slidsen)
```

* **Creepage & clearance:** Dækker IEC 62368-1 (via IEC 60664-1), IEC 60601-1 (MOOP/MOPP), IEC 61010-1 og IPC-2221B inkl. CTI-materialegruppe (I, II, IIIa, IIIb) og højdekorrektion op til 5000 m. Creepage hæves automatisk til clearance, hvis tabellen giver en lavere værdi.
* **Minimum slidsbredde $X$:** Slidser smallere end $X$ tæller ikke med i krybevejen: **0,25 mm** (PD1), **1,00 mm** (PD2) og **1,50 mm** (PD3).
* **Paschens lov:** $V_b = \frac{B\,p\,d}{\ln(A\,p\,d) - \ln(\ln(1 + 1/\gamma))}$ for luft, $\text{N}_2$, $\text{SF}_6$, He, Ar, $\text{CO}_2$, $\text{H}_2$ og brugerdefineret gas op til 32 km ICAO-højde (Paschen-minimum i luft $\approx 327\ \text{V}$).

---

### 7.6 Modul 6: RF, impedanstilpasning & link budget

**Under-faner:** *Impedanstilpasning*, *Link budget* og *Kaskade (NF / IP3)*.

```text
L-NETVÆRK (R_S < R_L):             PI-NETVÆRK (3 komp.):             T-NETVÆRK (3 komp.):
  o---[ jX_serie ]---+---o           o---+---[ jX2 ]---+---o           o---[ jX1 ]---+---[ jX2 ]---o
                     |                   |             |                             |
                [jB_shunt]             [jB1]         [jB3]                         [jB3]
                     |                   |             |                             |
  GND ---------------+---GND         GND-+-------------+---GND         GND-----------+-----------GND

1. FRESNEL-ZONE (Sigtekorridor mellem antenner):
               _..---.._
    (TX) ----'    | r   '---- (RX)   <- Hold mindst 60% af 1. Fresnel-zone
             '._  |   _.'               fri for forhindringer!
                ''---''
             |<d1>|<d2>|
             |<--- d --->|

RF-KASKADEANALYSE:
  Ant -> [ Trin 1: Filter ] -> [ Trin 2: LNA ] -> [ Trin 3: Mixer ] -> ...
           G1, NF1, OIP3_1       G2, NF2, OIP3_2    G3, NF3, OIP3_3
```

* **Impedanstilpasning:** Konjugeret tilpasning ($Z_{in} = Z_S^*$) med L-, Pi- og T-netværk inkl. komponent-$Q$, E-serie-afrunding, VSWR, returtab og interaktivt Smith-diagram.
* **Link budget:** Friis fri-rum ($\text{FSPL} = 20\log_{10}(4\pi d/\lambda)$), log-afstandsmodel, to-stråle-model ($PL = 40\log_{10}d - 20\log_{10}(h_t h_r)$), støjgulv ($N = -174 + 10\log_{10}B + NF$) og 1. Fresnel-zone ($r = 17{,}32\sqrt{\frac{d_1 d_2}{f_{\text{GHz}} d_{\text{km}}}}\ \text{m}$).
* **Kaskade (Friis' formler):**
  $$F = F_1 + \frac{F_2 - 1}{G_1} + \frac{F_3 - 1}{G_1 G_2} + \dots, \qquad \frac{1}{IIP3} = \frac{1}{IIP3_1} + \frac{G_1}{IIP3_2} + \frac{G_1 G_2}{IIP3_3} + \dots$$
  $$\text{MDS} = -174 + 10\log_{10}B + NF\ \text{dBm}, \qquad \text{SFDR} = \frac{2}{3}(IIP3 - \text{MDS})\ \text{dB}$$

---

### 7.7 Modul 7: Mixed-signal & ADC/DAC-grænseflader

**Under-faner:** *ENOB-budget*, *Anti-aliasing & S/H*, *Referencedrift* og *Oversampling*.

```text
ANTI-ALIASING & SAMPLE-AND-HOLD (S&H) INDSVINGNING:
  Driver                  Anti-aliasing        ADC Sample & Hold
  (V_in) --[ R_out ]--+---[ R701 ]---+-------o / o---[ R_on ]---+
                      |              |        S&H               |
                      |            [C701]    kontakt          [C_SH]
                      |              |                          |
                     GND            GND                        GND
```

* **ENOB-budget:** Kvantiseringsstøj $SNR_q = 6{,}02 N + 1{,}76\ \text{dB}$, aperture-jitter $SNR_j = -20\log_{10}(2\pi f_{in} t_j)$, samlet SINAD og $ENOB = (\text{SINAD} - 1{,}76)/6{,}02$.
* **S&H-indsvingning:** Eksakt topolet analyse af kickback-dyk $\Delta V \approx V\frac{C_{SH}}{C_{701} + C_{SH}}$ og indsvingning til $\frac{1}{2}\ \text{LSB}$ ($t_{settle} = \tau\ln(2^{N+1})$). Tommelfingerregel: $C_{701} \ge 20\,C_{SH}$.
* **Referencedrift:** Værste tilfælde $\sum |e_i|$ og statistisk RSS $\sqrt{\sum e_i^2}$ i ppm og LSB ($1\ \text{LSB} = 10^6/2^N\ \text{ppm}$).
* **Oversampling & dither:** $\Delta N = \frac{1}{2}\log_2(\text{OSR})$ ($\text{OSR} = 4^{\Delta N}$) og mindste gaussisk dither $\sigma_{min} = \text{LSB}\sqrt{\frac{\ln(2^{w+1}/\pi)}{2\pi^2}}$.

---

### 7.8 Modul 8: Sensorer, målebroer & signalkonditionering

**Under-faner:** *Wheatstone-bro*, *Temperatur* (*NTC*, *Pt100/Pt1000*, *Termoelement*), *4-20 mA* og *Støj & lock-in*.

```text
WHEATSTONE-BRO:                    NTC SPÆNDINGSDELER:
           V_exc (V_b)                    V_ref
                |                           |
        +-------+-------+               [ R807 ]  (0 = auto E96)
        |               |                   |
      [ R1 ]          [ R3 ]                +-------> V_adc
        |               |                   |
V_out(+)+-------o-------+V_out(-)       +---+---+
        |               |               |       |
   [ R2 (akt.) ]      [ R4 ]         [RT801] [R808] (valgfri R_par)
        |               |               |       |
        +-------+-------+               +---+---+
                |                           |
               GND                         GND

4-20 mA STRØMSLØJFE (NAMUR NE43):
  [ V_forsyning ] ---> [ Transmitter ] ====( Kabel: 2*L*r )====+
                                                           [ R_øvrig ]
                                                               |
  GND <------------------------------------[ R809 (Shunt) ]----+--> V_shunt

LOCK-IN FORSTÆRKER:
  [ Signal ] ---> ( Modulator f_m ) ---> [ Forst. ] ---> ( Demod. f_m )
                                                               |
  Udgang <--- [ Lavpasfilter (tau, orden 1..4) ] <-------------+
```

* **Wheatstone-bro:** Kvart-, halv- og fuldbro, 2-/3-/4-/6-leder-kompensation, nultrim $R_p = R_0(R_0 - \Delta R)/\Delta R$ og shunt-kalibrering $R_{cal} = R_0/(GF \cdot \varepsilon_{cal}) - R_0$.
* **NTC:** $\beta$-model og Steinhart-Hart ($\frac{1}{T} = A + B\ln R + C(\ln R)^3$), automatisk E96-seriemodstand, parallel-linearisering $R_{par} = R_{T0}\frac{\beta - 2T_0}{\beta + 2T_0}$, selvopvarmning $\Delta T = P_{NTC}/\delta$ og eksport af C-opslagstabel (LUT).
* **Pt100/Pt1000 (IEC 60751):** Callendar-Van Dusen-ligningerne for klasse AA, A, B og C ved 2-, 3- og 4-leder.
* **Termoelementer (NIST ITS-90):** Type K, J, T, E og N med koldt loddested (CJC: $V_{målt} = E(T_{varm}) - E(T_{kold})$).
* **4–20 mA & Lock-in:** Compliance-budget $R_{sløjfe,\max} = (V_{s,\min} - V_{tx,\min})/I_{\max}$, NAMUR NE43 (3,8–20,5 mA) samt $1/f$-støjreduktion via synkrondetektion ($V_n = e_n(f_m)\sqrt{\text{ENBW}}$).

---

### 7.9 Modul 9: Diskrete halvledere, magnetik & tidskredsløb

**Under-faner:** *MOSFET & BJT*, *Spoler & magnetik*, *Pierce & 555* og *Zener & LDO*.

```text
MOSFET SWITCHTRIN:                 BJT SOM KONTAKT:
         V_DS (bus)                          V_CC
             |                                |
          [ Last ] (I_D)                   [ Last ] (I_C)
             |                                |
           |-+ Drain                        |/  Collector
  V_drv -[R_drv]-[R901]-[R_g,int]-| |   V_in -[R_B]-+|   NPN
           |-+ Source                       |\  Emitter
             |                              | |
            GND                          [R903] GND

KERNE MED LUFTGAB (l_g):           PIERCE-OSCILLATOR:
  +-----------------------+          +---------[ R_f (intern) ]---------+
  |   +---------------+   |          |             |\                   |
  |   |   Vindue A_w  |   |          +-------------| >O---[ R_serie ]---+
  |   |   (Højde G)   |   |          |             |/                   |
  |   +---------------+   |          +-------------[ Y901 ]-------------+
  +-------++     ++-------+          |                                  |
          ||<-l_g>|               [C901]                             [C902]
                                     |                                  |
                                    GND                                GND
```

* **MOSFET & BJT:** 3-segment gate-ladningsmodel ($t_{ri}, t_{fv}, t_{rv}, t_{fi}$), koblings- og ledningstab med temperaturafhængig $R_{DS(on)}(T_J)$ og detektion af termisk løbskhed. BJT med tvungen $\beta_{forced}$ ($10$–$20$).
* **Magnetik:** $B_{pk} = \frac{L I_{pk}}{N A_e} < B_{\max}$, McLyman fringing-faktor $F = 1 + \frac{l_g}{\sqrt{A_e}}\ln\frac{2G}{l_g}$, skin-dybde $\delta$, $R_{ac}/R_{dc}$ (Kelvin-funktioner) og Litz-trådsanbefaling når $d > 2\delta$.
* **Pierce-oscillator (Vittoz) & 555:** Negativ modstand $R_{neg}$ med startmargin $|R_{neg}|/\text{ESR} \ge 5$, drive level $DL$, pulling samt NE555/CMOS-555 med valgfri diode over $R_B$ for duty cycle under 50 %.
* **Zener & LDO:** Værste-tilfælde-dimensionering af shuntmodstand `R907` samt LDO-effekttab og formodstand `R908`.

---

### 7.10 Modul 10: Digitale interfaces, timing & logikniveauer

**Under-faner:** *I²C pull-up*, *RS-485 / CAN*, *Logikniveauer* og *Reset & debounce*.

```text
I2C PULL-UP:                       BIDIREKTIONEL N-MOSFET-NIVEAUSKIFTER:
           V_DD                               V_DD,L                     V_DD,H
            |                                   |                          |
         [ R_p ]                             [ R_L ]   +--- V_DD,L      [ R_H ]
            |                                   |      | (Gate)            |
  Master ---+--- Slave 1 ---+--- (C_b)          |     ===                  |
            |               |      Lav side o---+----|-+-|-----------------+----o Høj side
           GND            [C_b]    (3.3 V)      |   Source               Drain    (5.0 V)
                            |                 [C_L]                      [C_H]
                           GND                  |                          |
                                               GND                        GND

RS-485 MED FAIL-SAFE BIAS:         CAN MED DELT TERMINERING (ISO 11898-2):
                  V_CC             CAN_H o---+--[Z0/2]--+--( Kabel )--+--[Z0/2]--+---o CAN_H
                   |                                    |             |
                [ R_pu ]                             [C_split]     [C_split]
                   |                                    |             |
  A (D+) o----+----+--( Kabel )--+--o A                GND           GND
              |                  | CAN_L o---+--[Z0/2]--+-------------+--[Z0/2]--+---o CAN_L
           [ R_T1 ]           [ R_T2 ]
              |                  |
  B (D-) o----+----+-------------+--o B
                   |
                [ R_pd ] -> GND

RC-DEBOUNCE MED SCHMITT-TRIGGER:
                 V_DD
                  |
               [ R1 ] (Pull-up)
                  |
  Knap ---+-------+---[ R2 ]---+---> Schmitt-indgang (U1031)
          |                    |
         o/o                 [ C ]
          |                    |
         GND                  GND
```

* **I²C pull-up (NXP UM10204):** $R_{p,\min} = \frac{V_{DD} - V_{OL,\max}}{I_{OL}}$ og $R_{p,\max} = \frac{t_r}{0{,}8473\,C_b}$ for Sm (100 kHz), Fm (400 kHz) og Fm+ (1 MHz). Anbefaler største E-serie under $0{,}8\,R_{p,\max}$.
* **RS-485 & CAN:** Fail-safe bias ($V_{AB} > 200\ \text{mV}$), driverlast $\ge 54\ \Omega$ (maks. 32 UL), kabellængde ($\text{bitrate} \cdot L \le 10^8\ \text{bit}\cdot\text{m/s}$) samt delt CAN-terminering ($f_c = \frac{1}{2\pi(Z_0/4)C_{split}}$).
* **Logikniveauer & niveauskifter:** Støjmarginer $NM_H = V_{OH,\min} - V_{IH,\min}$ og $NM_L = V_{IL,\max} - V_{OL,\max}$, kompatibilitetsmatrix samt N-MOSFET-niveauskifter ($V_{DD,L} \ge V_{GS(th),\max} + 0{,}4\ \text{V}$).
* **Debounce & reset:** Værste-tilfælde tryktid $t_{tryk} = R_2 C\ln(V_{DD}/V_{T-,\max})$ og sliptid $t_{slip} = (R_1 + R_2)C\ln\frac{V_{DD}}{V_{DD} - V_{T+,\min}}$ med prellende kontaktsimulering.

---

### 7.11 Modul 11: Batteri, energy harvesting & lavenergibudget

**Under-faner:** *Strømprofil & levetid*, *Pulslast & peak-shaving* og *Ladning, NTC & UVLO*.

```text
STRØMPROFIL & LEVETID:
  [ Batteri ] ------> [ Regulator ] ------> [ Last (op til 10 trin) ]
  (C_nom, N_p,        Lineær (I_Q)         - Tilstand 0 (Deep sleep)
   k_T(T),            eller Switch         - Tilstand 1 (Aktiv, t1/T1)
   selvafladning)     (eta, I_Q)           - Tilstand 2 (Radio, t2/T2)

PULSLAST & PEAK-SHAVING (Bufferkondensator C1101):
  Batteri                   Bufferkondensator
  (V_oc) ---[ R_int ]---+---------[ ESR ]---------+---> [ Pulslast ]
                        |                         |
                        +---------[ C1101 ]-------+
                        |
                       GND

JEITA NTC-VINDUE (TS-ben):         UVLO MED HYSTERESE (EN-ben):
       V_ref                              V_bat
         |                                  |
     [ R_T1 ]                            [ R1 ]
         |                                  |
         +-------> TS-ben                   +-------> EN-ben (I_hys)
         |                                  |
     +---+---+                           [ R2 ]
     |       |                              |
  [RT1101] [R_T2]                          GND
     |       |
     +---+---+ -> GND
```

* **Levetidsmodel:** Understøtter Li-ion, LiFePO4, LiSOCl2, NiMH og alkaline med temperaturkurve $k_T(T)$ og eksponentiel selvafladning $\lambda$ (fordobles pr. $10\ ^\circ\text{C}$ over $20\ ^\circ\text{C}$):
  $$Q_0 = C_{nom} N_p k_T(T)(1 - \text{reserve}), \qquad t_{liv} = \frac{\ln(1 + \lambda Q_0/I_{bat})}{\lambda}$$
* **Pulslast & peak-shaving:** Dimensionerer $C_{1101}$ og $\text{ESR}_{\max}$ for radio-/GSM-bursts, så $V_{\min} > V_{brownout}$, inkl. stykvis eksponentiel simulering af genopladning.
* **Opladning, JEITA & UVLO:** $R_{prog} = K/I_{lad}$ (MCP73831, TP4056, LTC4054, bq2407x), JEITA-vindue ($0 / 10 / 45 / 60\ ^\circ\text{C}$) samt UVLO med hysterese over R- og $V_{ref}$-tolerancer.

---

### 7.12 Modul 12: Kontrolteori, PID & faselåst sløjfe (PLL)

**Under-faner:** *PID-regulator* og *PLL loop-filter*.

```text
LUKKET REGULERINGSSLØJFE:
  Setpunkt ---> ( + ) --- e(t) ---> [ PID: C(s) ] --- u(t) ---> [ Proces: G(s) ] --+--> Måling
                  ^                                                                |
                  +------------------------------- ( - ) --------------------------+

ANALOG OP-AMP-REALISERING (Enkelt op-amp + inverter):
                   +---[ R2 ]---[ C2 ]---+
                   |                     |
      +---[ R1 ]---+---------|\          |
      |            |         | \         |
  e --+-[Rd]-[C1]--+         |  >--------+---> [ Inverter (-1) ] ---> u
                           +-| /
                          GND|/

PLL-BLOKDIAGRAM & PASSIVT LOOP-FILTER (2. & 3. orden):
  f_ref ---> [ / R ] --- f_PFD ---> [ PFD / CP ] --- I_CP ---> [ Loop-filter ]
                                        ^                            |
                                        |                          V_tune
                                        |                            v
  f_VCO <-------------------------------+------- [ / N ] <------ [ VCO ]

  I_CP ---> +-----------+---[ R3 (kun 3. ord.) ]---+---> V_tune
            |           |                          |
           [C1]       [ R2 ]                     [ C3 ] (kun 3. ord.)
            |           |                          |
            |         [ C2 ]                       |
           GND---------+--------------------------+--- GND
```

* **Analog og digital PID:** Parallel- og standardform med derivatfilter $T_f = T_d/N$, SIMC-tuning (Skogestad) mod 1. og 2. ordens proces med dødtid $\theta$, analog op-amp-syntese i E-serie samt diskretisering med Tustin eller Backward Euler:
  $$u[k] = B_0 e[k] + B_1 e[k-1] + B_2 e[k-2] - A_1 u[k-1] - A_2 u[k-2]$$
* **Firmware-implementering med Anti-Windup:** Da modellen i EE-Suite Pro er lineær, skal aktuatorens mætningsgrænser `[U_MIN, U_MAX]` begrænses i firmwaren, og den begrænsede værdi gemmes i historikken:

```c
#include "eesuite_config.h"

#define U_MIN (0.0f)
#define U_MAX (1.0f)

static float e1, e2, u1, u2;

float pid_step(float e)
{
    float u = EE_CTRL_B0 * e + EE_CTRL_B1 * e1 + EE_CTRL_B2 * e2
            - EE_CTRL_A1 * u1 - EE_CTRL_A2 * u2;
    if (u > U_MAX) u = U_MAX; else if (u < U_MIN) u = U_MIN;
    e2 = e1; e1 = e; u2 = u1; u1 = u;   /* Gem den begrænsede udgang */
    return u;
}
```

* **PLL loop-filter (Banerjee):** 2. og 3. ordens passivt charge-pump-filter ($f_c \le f_{PFD}/10$, $\varphi_m = 45$–$60^\circ$), referencespurs fra CP-læk, fraktionale spurs og låsetidssimulering.

---

## 8. Indbygget hjælp og brugermanual (`uUI_Help`)

* **Kontekstfølsom åbning (`F1`):** Tryk `F1` i et vilkårligt modul (eller klik på **Hjælp** i værktøjslinjen) for at åbne den indbyggede brugermanual direkte ved det tilhørende kapitel (15 kapitler, 56 sektioner).
* **Navigation & søgning:** Indholdstræ til venstre, browser-historik (`Alt+←` / `Alt+→`), AND-baseret fuldtekstsøgning (`Ctrl+F`) med normalisering af specialtegn (`i2c` matcher `I²C`, `uA` matcher `µA`).
* **Offline HTML-eksport:** Knapperne **Åbn som HTML i browser** og **Gem HTML-manual...** genererer en selvstændig HTML-fil med fast venstremenu og direkte ankerlinks (`#sec-3-2`, `#sec-14-1` m.fl.).

---

## 9. Eksportformater og projektstyring

### 9.1 Samlet eksportmatrix

| Modul | SPICE `.cir` (aktiv fane) | BOM (Refdes) | C99-header (`.h`) |
| :--- | :--- | :--- | :--- |
| **1 Op-amp & filtre** | `.ac` (samt `.tran` step), op-amp-makromodel | `R1xx`, `C1xx`, `U1xx` | `FILTER_*`, `FILTER_SOS`, `FILTER_SOS_CMSIS` |
| **2 PCB & SI** | RLGC-stige (20 sek./$\lambda$ ved $f_{\max}$) | – | `EE_PCB_*` |
| **3 PDN & SMPS** | PDN (`V(pdn)=Z`) og kompensator | `R3xx`, `C3xx`, `L301` | `EE_PDN_*`, `EE_SMPS_*`, `EE_THERM_*` |
| **4 EMC, EMI & ESD** | ESD-netværk (PWL + B-kilde) og perlefilter (`.ac`) | `R4xx`, `C4xx`, `L4xx`, `D4xx`, `FB4xx` | `EE_EMC_*`, `EE_XTALK_*`, `EE_SHIELD_SE_DB`, `EE_ESD_*` |
| **5 HV & isolation** | *(Eksporterer Modul 1 i stedet)* | – | `EE_ISO_*`, `EE_PASCHEN_VB_V` |
| **6 RF & Link** | Tilpasningsnetværk med tab (`.ac`) | `L6xx`, `C6xx` | `EE_RF_MATCH_*`, `EE_RF_LINK_*`, `EE_RF_CASC_*` |
| **7 Mixed-signal** | S&H-kredsløb med samplepuls (`.tran`) | `R7xx`, `C7xx` | `EE_ADC_*` |
| **8 Sensorer** | Bro (`.op`) og NTC-deler (`.dc` sweep) | `R8xx`, `RT801` | `EE_SENS_*` (inkl. Steinhart-Hart & LUT) |
| **9 Diskret** | Aktiv fane: MOSFET, spole, Pierce (`.ac`), 555, Zener (`.dc`) | `R9xx`…`U9xx` | `EE_DISC_*` |
| **10 Digital I/O** | I²C, RS-485 (`.op`), CAN (`.ac`), skifter, debounce | `R10xx`, `C10xx`, `Q10xx` | `EE_DIO_*` |
| **11 Batteri** | Pulslast (`.tran`), NTC (`.dc`), UVLO (`.tran`) | `R11xx`…`RT1101` | `EE_BAT_*` |
| **12 PID & PLL** | PID lukket/åben, PLL-filter (`.ac`) og fasemodel (`.tran`) | `R12xx`, `C12xx`, `U1201` | `EE_CTRL_*`, `EE_PLL_*` |
| **Værktøjer** | *(Eksporterer Modul 1 i stedet)* | – | – |

### 9.2 SPICE-netlister (`.cir` til ngspice og LTspice)

Netlisterne indeholder alle nødvendige subkredsløb og `.meas`-direktiver og kan køres direkte i batch eller interaktivt:
```bash
ngspice -b eesuite_mod1_filter_opamp.cir
```
> **BEMÆRK:** `ngspice -b` udfører kun `.meas` for én analysetype pr. kørsel. I Modul 12 er `.ac`-linjerne udkommenteret som standard; fjern `*` foran `.ac` og indsæt `*` foran `.tran` for at køre frekvensanalysen.

### 9.3 Stykliste / BOM (`.csv` og `.md`)

Samler komponenter fra alle aktive moduler og grupperer identiske værdier på samme linje. CSV-filen benytter semikolon (`;`) som skilletegn for direkte åbning i dansk Excel og indeholder en ren numerisk `Værdi_SI`-kolonne til ERP/PLM-import.

### 9.4 C99-headerfiler (`.h`) og firmware-integration

Genererer en strengt C99-kompatibel headerfil (`gcc -std=c99 -Wall -Wextra -pedantic` uden advarsler) med include-guard, `extern "C"`, SI-enheder og `static const float`-arrays til bl.a. CMSIS-DSP:

```c
#include "arm_math.h"
#include "eesuite_config.h"

static float32_t filter_state[4 * FILTER_NUM_STAGES];
static arm_biquad_casd_df1_inst_f32 lp_inst;

void init_dsp_filter(void)
{
    arm_biquad_cascade_df1_init_f32(
        &lp_inst, FILTER_NUM_STAGES, (float32_t *)FILTER_SOS_CMSIS, filter_state
    );
}
```

### 9.5 JSON-projektfiler (`.eeproj.json`) og versionsstyring

Hele arbejdsområdet gemmes i læsbar JSON under nøglerne `modules` og `settings`. Ved indlæsning nulstilles modulerne først til standardværdier, hvorefter gemte nøgler indlæses – hvilket sikrer fuld bagudkompatibilitet med projektfiler fra Etape 5–9 og gør filerne velegnede til `git diff`.

---

## 10. Verifikation, validering og nøjagtighedsdokumentation

| Modul / Område | Verifikationsmetode | Målt / Beregnet nøjagtighed & kontrolresultater |
| :--- | :--- | :--- |
| **Modul 1 (Filtre)** | 3.600 filterkombinationer + `ngspice` | Maks. synteseafvigelse: **0,00055 dB**; `ngspice`-afvigelse: **< 0,005 dB** |
| **Modul 2 (PCB & SI)** | 2D Laplace-feltløser + `ngspice` (1 GHz) | Lukkede formler vs. feltløser: **1,1–2,9 %** (5,2 % ekstrem koblet stripline); `ngspice`: **−6,504 dB / 148,63°** vs. **−6,504 dB / 148,64°** |
| **Modul 3 (PDN & SMPS)** | `ngspice` (.ac / .tran) + konvergenstest | PDN identisk til **7 cifre**; Type III: **56,443** vs. **56,444 V/V**; Snubber oversving: **65,86 V** i begge |
| **Modul 4 (EMC & ESD)** | IEC 61000-4-2 + `ngspice` + Ott-eksempel | 4 kV ESD: **29,84 A** top, **16,07 A** @ 30 ns, **8,07 A** @ 60 ns, $t_r = 0{,}81\ \text{ns}$; Pin-top: **17,90 V** vs. **17,904 V**; Ott DM: **44,9 dBµV/m** |
| **Modul 5 (HV & Isolation)** | Håndkontrol mod normtabeller | IEC 62368-1 230 V forstærket: **3,0 mm**; IEC 60601-1 2 MOPP 250 V: **5 / 8 mm**; Paschen 1 mm luft: **5035 V** |
| **Modul 6 (RF & Link)** | `ngspice` + håndregning (Friis) | T-højpas vs. `ngspice`: **< 0,0001 dB**; L-netværk med tab: **−0,46004 dB** vs. **−0,46006 dB**; FSPL (2,44 GHz, 300 m): **89,74 dB** |
| **Modul 7 (Mixed-Signal)** | `ngspice` (.tran) + lærebogsformler | S&H ½ LSB ved **183,5 ns** (`ngspice`: 0,25 LSB fejl @ 183,5 ns, 0 @ 500 ns); ENOB/RSS eksakt |
| **Modul 8 (Sensorer)** | `ngspice` (.op / .dc) + NIST ITS-90 / IEC 60751 | Bro: **2,49394 mV** i begge; NTC @ 25 °C: **1,31802 V** i begge; Pt100 @ 100 °C: **138,5055 Ω**; Type K NIST ramt på alle cifre |
| **Modul 9 (Diskret)** | `ngspice` + 80.000 fuzz-runder | MOSFET Miller: **8,77 / 10,30 ns** vs. **8,87 / 10,43 ns**; Spole 47 µH @ 10 µs: **5,984 A** i begge; Pierce: **−573,8 Ω** i begge |
| **Modul 10 (Digital I/O)** | `ngspice` + 80.000 fuzz-runder | I²C Fm (150 pF, 1,87 kΩ): **237,7 ns** i begge; RS-485 bias: **252,82 mV** vs. **252,8 mV**; Debounce: **2 skift** i begge |
| **Modul 11 (Batteri)** | `ngspice` (.dc / .tran) + 80.000 fuzz-runder | Pulslast $V_{\min}$: **2,582 V** vs. **2,5818 V**; NTC-deler: **0,004 %** afvigelse; UVLO: **1,5 mV** afvigelse |
| **Modul 12 (PID & PLL)** | `ngspice` (.ac / .tran) + 80.000 fuzz-runder | PID $y_{\max}$: **1,0006** vs. **1,00062**; PLL 3. ord. $|Z(10\ \text{MHz})|$: **5,407 Ω** i begge; 10 MHz-spring oversving: **2,864 MHz** i begge |
| **Værktøjer (1–11)** | Håndregning + 80.000 fuzz-runder | Eksakt overensstemmelse på alle viste cifre; 0 fejl og 0 FPU-undtagelser |
| **Brugermanual (Etape 10)** | Gennemløb af alle 72 sider + linktjek | Alle 72 sider verificeret; **285 interne links** med **0 brudte ankre** |

---

## 11. Modelantagelser, bevidste udeladelser og begrænsninger

1. **Fliege-notch (Modul 1):** Bevidst udeladt, da koblingen ikke kunne verificeres entydigt mod kilderne. Benyt **Twin-T** (med bootstrap-$Q$) eller **KHN / Tow-Thomas**, som begge er fuldt verificeret i `ngspice`.
2. **Peak current mode (Modul 3):** Kompensationsmodulet dækker *voltage mode* PWM. Til *peak current mode* benyttes Type II som udgangspunkt sammen med controllerdatabladets anvisninger for *slope compensation*.
3. **Kavitetsmodel (Modul 3):** Alle afkoblingskondensatorer antages placeret ved observationsporten; spredningsinduktans til fjerntliggende kondensatorer skal indregnes i `L_mount`.
4. **Frekvensafhængige parametre (Modul 2 & 6):** SPICE-eksporten i Modul 2 fastfryser RLGC ved referencefrekvensen. Modul 6 understøtter ikke import af Touchstone S-parameterfiler (`.s1p`/`.s2p`) og antager konstant komponent-$Q$.
5. **Ulineære og sekundære effekter (Modul 7–12):**
   * *Modul 7:* S&H-modellen er lineær uden ladningsinjektion.
   * *Modul 8:* NTC-selvopvarmning er stationær; separat beregner for $R_{par}$ er ikke tilføjet (brug formlen i [afsnit 7.8](#78-modul-8-sensorer-målebroer--signalkonditionering)).
   * *Modul 9:* MOSFET-netlisten benytter konstante kapaciteter; magnetikmodellen inkluderer kun skin-effekt (ikke proximity-tab eller kernemætning i SPICE).
   * *Modul 11:* Peukert-effekt og cyklisk ældning ud over reserveprocenten er ikke modelleret; $R_{int}$ er konstant.
   * *Modul 12:* PID-modellen er lineær uden indbygget anti-windup i C-headeren (se kodeeksempel i [afsnit 7.12](#712-modul-12-kontrolteori-pid--faselåst-sløjfe-pll)); PLL-modellen er lineær uden *cycle slips*.

---

## 12. Fejlfinding, FAQ og normativ litteraturliste

### 12.1 Fejlfinding ved kompilering og drift

| Symptom | Årsag | Løsning |
| :--- | :--- | :--- |
| `Cannot find uCore_UnitParser` | Manglende kildefiler | Pak hele zip-arkivet ud i en ny, tom mappe (alle 40 units + `.lpi`/`.lpr` skal være til stede) |
| `Can't find unit TAChart` | Manglende standardpakke | Kontrollér under **Pakke → Åbn indlæst pakke**, at `TAChartLazarusPkg` er installeret |
| Ændringer slår ikke igennem | Forældede `.ppu`/`.o`-filer | Kør **Byg igen (Clean up and build)** eller `lazbuild -B` |
| Linux: `no thread support compiled in` | `cthreads` mangler | Sikr at `cthreads` står først under `{$IFDEF UNIX}` i `EESuitePro.lpr` |
| `F1` viser kun "Om"-dialogen | Gammel `.exe`-fil startes | Kontrollér **Hjælp → Om** for teksten `"Etape 10 – med brugermanual"` |
| Rødt indtastningsfelt | Ugyldig værdi eller enhed | Hold musen over feltet for fejlbeskrivelse; husk `m` = milli og `M`/`Meg` = mega |
| BOM åbner i én kolonne i Excel | Engelsk listeseparator i Excel | Brug **Data → Fra tekst/CSV** og vælg **semikolon (`;`)** som skilletegn |

### 12.2 Ofte stillede spørgsmål (FAQ)

* **Sender EE-Suite Pro data til internettet?** Nej. Kildekoden indeholder nul netværkskode.
* **Hvorfor styrer den globale E-serie kun modstande?** Kondensatorer og spoler fås i praksis sjældent finere end E12 eller E24 og vælges derfor separat i hvert modul.
* **Kan beregningsmotorerne bruges uden GUI?** Ja. Alle `uEngine_*`- og `uCore_*`-units er fri for LCL-afhængigheder og kan kompileres ind i konsolapplikationer eller automatiserede test-harnesses.

### 12.3 Normativ litteraturliste

**Standarder**
* **IEC 60062 / IEC 60063:** Mærkningskoder (4k7) og foretrukne talrækker (E6–E192).
* **IEC 60664-1 / IEC 62368-1 / IEC 60601-1 / IEC 61010-1:** Isolationskoordinering og sikkerhedsafstande (Modul 5).
* **IPC-2221B / IPC-2152:** Printdesign, isolationsafstande og strømbæreevne (Modul 2 og 5).
* **IEC 61000-4-2 / CISPR 32 / FCC 47 CFR Part 15:** ESD-immunitet og EMC-emissionsgrænser (Modul 4).
* **IEC 60751 / NIST ITS-90 (SRD 60) / NAMUR NE 43:** Pt100/Pt1000, termoelementer og 4–20 mA-fejlgrænser (Modul 8).
* **NXP UM10204 / TIA/EIA-485-A / ISO 11898-2:** I²C-, RS-485- og CAN-busspecifikationer (Modul 10).
* **JEITA / IEC 60228 / ICAO Doc 7488:** Li-ion-temperaturovervågning, kabeltværsnit og standardatmosfære.
* **IEC/IEEE 82079-1 & ISO/IEC/IEEE 26514:** Struktur og udformning af teknisk brugerdokumentation.

**Faglitteratur**
* **D. Brooks & J. Adam:** *PCB Trace and Via Currents and Temperatures: The Complete Analysis* (2015).
* **E. Hammerstad & Ø. Jensen (1980) / M. Kirschning & R. H. Jansen (1982–1984):** Microstrip- og koblet linjemodellering.
* **A. R. Djordjevic, T. K. Sarkar et al. (2001):** Kausal bredbåndsmodellering af FR-4.
* **P. G. Huray (2009):** *The Foundations of Signal Integrity* (kobberruhed).
* **S. S. Mohan et al. (1999) / F. W. Grover (1946):** Planare spiralspoler og via-induktans.
* **H. Venable (1983) / T. Okoshi (1985):** K-faktor-sløjfekompensation og planare kavitetsmodeller.
* **H. W. Ott (2009) / S. A. Schelkunoff (1943) / F. Heidler (1985):** EMC-engineering, elektromagnetisk skærmning og ESD-pulsmodellering.
* **H. T. Friis (1944):** Støjtal i kaskadekoblede modtagere.
* **E. Vittoz et al. (1988) / C. W. T. McLyman / S. J. Orfanidis:** Pierce-oscillatorer, magnetik og elliptisk filterdesign.
* **D. Banerjee / S. Skogestad (2003):** *PLL Performance, Simulation, and Design* og SIMC PID-tuning.[cite: 1, 2, 3, 4, 5]