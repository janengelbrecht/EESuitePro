# EE-Suite Pro — Teknisk manual og brugervejledning

| Dokumentegenskab | Specifikation |
|---|---|
| **Produkt** | EE-Suite Pro: Hardware, Analog, RF & PCB Engineering Suite |
| **Softwareversion** | 1.0.0 (Etape 5 — komplet udgivelse) |
| **Projektformat** | JSON v1 (`EESuiteProjectFormat = 1`) |
| **Platform og miljø** | Free Pascal (FPC 3.2.2) / Lazarus (2.2+, testet med 3.0), LCL + FCL + TAChart |
| **Dokumentationstype** | Teknisk reference- og brugermanual (struktureret efter IEC/IEEE 82079-1 og ISO/IEC/IEEE 26514) |
| **Målgruppe** | Hardware-, elektronik-, PCB-, effekt- og RF-ingeniører samt tekniske undervisere |

---

## Indledning: Hvorfor EE-Suite Pro i ingeniørens hverdag?

I moderne hardwareudvikling er en elektronik-, PCB- eller RF-ingeniørs arbejdsdag sjældent begrænset til ét isoleret fagområde. Et enkelt produktdesign kræver typisk, at man skifter mellem analog kredsløbssyntese, impedanskontrol på flerlagsprint, dimensionering af strømforsyning og afkobling, vurdering af EMC/ESD-risici, overholdelse af sikkerhedsisolation samt RF-tilpasning. I praksis ender mange ingeniører med at bruge spredte regneark, uverificerede online-beregnere og tunge, dyre simuleringspakker for at besvare helt grundlæggende dimensioneringsspørgsmål.

**EE-Suite Pro** samler hele denne ingeniørværktøjskasse i én hurtig, offline og fuldt verificeret desktop-applikation uden licensbindinger eller eksterne afhængigheder.

### Hvilket konkret udbytte får ingeniøren?

* **Fra specifikation til færdigt, simuleringsklart design på minutter:** I stedet for at udlede formler i hånden og efterfølgende bygge testkredsløb op fra bunden i en simulator, syntetiserer EE-Suite Pro komponenterne direkte til valgte IEC 60063 E-serier, analyserer det faktiske kredsløb (med tolerancer, GBW eller parasitære tab) og eksporterer køreklar **SPICE-netliste (`.cir`)**, konsolideret **stykliste (`.csv`/`.md`)** og **C99-headerfiler (`.h`)** direkte til firmwaren.
* **Dokumenteret beregningsnøjagtighed før prototypen bestilles:** Samtlige beregningsmotorer er krydstjekket mod `ngspice`, 2D-feltløser og håndregning (f.eks. < 0,005 dB afvigelse på aktive filtre, < 0,3 % konvergens i 2D Laplace-feltløseren og 7 betydende cifres overensstemmelse på PDN-netværk). Det reducerer antallet af dyre PCB-respin og fejlslagne EMC-tests.
* **Ét samlet projektformat til dokumentation og sporbarhed:** Hele designgrundlaget på tværs af alle seks moduler kan gemmes og genindlæses i én struktureret JSON-projektfil, så beregninger kan genbesøges, deles i teamet og vedlægges designreviews.

### Hvilke konkrete opgaver løser programmet?

| Udviklingsfase | Konkrete ingeniøropgaver, som EE-Suite Pro løser |
|---|---|
| **Analog & signalbehandling (Modul 1)** | Syntese af aktive filtre (LP/HP/BP/BS) med automatisk ordensberegning, Q-sortering, E-serie-afrunding, MNA-simulering med op-amp GBW, Monte Carlo-toleranceanalyse, eksport af digitale biquads (inkl. CMSIS) samt dimensionering af 13 klassiske op-amp-koblinger (TIA, current-sense, Howland, støj og $R_{\text{iso}}$-stabilisering). |
| **PCB-layout & signalintegritet (Modul 2)** | Impedansberegning og breddesyntese (microstrip, stripline, differentialpar, broadside, GCPW) med både lukkede formler og indbygget 2D-feltløser, S-parametre og tab op til 20 GHz, fiber weave skew, meander-længdematching, IPC-2152 strømbæreevne og Onderdonk fusing, via-analyse (L/C, stub, stitching, termiske vias) samt planare spiralspoler. |
| **Strømforsyning & termik (Modul 3)** | PDN-impedansdesign op til 1 GHz med op til 12 kondensatorbanker, VRM og Okoshi/Lei kavitetsmodel (antiresonanser), SMPS-effekttrin (buck, boost, buck-boost, flyback i CCM/DCM), Type II/III-sløjfekompensation, RC-snubber-dimensionering ud fra målte ringefrekvenser samt stationær og pulserende termisk analyse (4-leds Foster-netværk). |
| **EMC, EMI & ESD (Modul 4)** | Vurdering af knæfrekvens og trapez-spektrum, DM-/CM-udstråling direkte mod CISPR 32 og FCC Part 15, NEXT/FEXT crosstalk, Schelkunoff-skærmning inkl. slidser og hulmønstre, ferritperle- og CM-drosseldimensionering (inkl. DC-bias og mætning) samt tidsdomænesimulering af IEC 61000-4-2 ESD-beskyttelse (TVS, spor og IC-pin). |
| **Sikkerhed & højspænding (Modul 5)** | Trin-for-trin bestemmelse af creepage og clearance efter IEC 62368-1/60664-1, IEC 60601-1 (MOOP/MOPP), IEC 61010-1 og IPC-2221B inkl. højdekorrektion, beregning af nødvendig fræseslidsforlængelse samt Paschen-gennemslagsspænding for gasser ved vilkårligt tryk eller højde. |
| **RF & trådløse links (Modul 6)** | Konjugeret impedanstilpasning (L-, Pi- og T-netværk) med E-serie-afrunding, komponent-$Q$ og interaktivt Smith-diagram, link budget (Friis, log-afstand, to-stråle og 1. Fresnel-zone) samt 10-trins RF-kaskadeanalyse med støjtal, IIP3/OIP3, SFDR og to-tone-niveaudiagram. |

### Hvordan letter programmet arbejdet i hverdagen?

1. **Eliminerer manuel enhedsomregning og tastefejl:** Den indbyggede enhedsparser forstår direkte ingeniørnotation som `4k7`, `4R7`, `100n`, `1Meg`, `µ` og både komma og punktum som decimaltegn. FPU-undtagelser er maskeret, så en ufærdig indtastning aldrig lukker programmet ned, men blot viser `—` eller `∞`.
2. **Automatiserer komponentvalg efter virkelighedens lager:** I stedet for manuelt at gætte serie- og parallelkombinationer af standardkomponenter finder E-serie-motoren automatisk den optimale 1- eller 2-komponentløsning i E6–E192 — også med mulighed for at låse én komponentværdi, man allerede har på lager.
3. **Bygger bro mellem beregning, simulering og firmware:** Hvor traditionelle regneark stopper ved et tal på skærmen, genererer EE-Suite Pro direkte de filer, næste led i udviklingskæden skal bruge: `.cir` til verificering i LTspice/ngspice, `.csv`/`.md` til indkøb og dokumentation samt `.h` til indlejret C/C++-kode.
4. **Hurtig respons uden tunge miljøer:** Som en ren, kompileret Free Pascal-applikation starter EE-Suite Pro øjeblikkeligt, bruger 0 % CPU i hvile og kører 100 % lokalt uden krav om internetforbindelse, cloud-konto eller eksterne runtime-biblioteker.

### Hvad kan en ingeniør bruge EE-Suite Pro til? (Altomfattende oversigt)

**EE-Suite Pro** fungerer som en samlet offline ingeniørværktøjskasse, der dækker hele kæden fra indledende dimensionering og fysisk analyse til simulering, stykliste og firmware-eksport på tværs af seks tekniske fagområder. Nedenfor ses den komplette oversigt over anvendelser i den daglige hardwareudvikling:

#### 1. Analogt kredsløbsdesign, aktive filtre og op-amp-koblinger (Modul 1)
* **Syntetisere aktive filtre:** Designe lavpas-, højpas-, båndpas- og båndstopfiltre (Butterworth, Chebyshev I, Bessel, Invers Chebyshev og Elliptisk) med manuel eller automatisk beregning af filterorden ud fra specifikationen.
* **Vælge og realisere filtertopologier:** Opbygge kredsløb som Sallen-Key, MFB, inverterende 1. orden, KHN state-variable, Tow-Thomas biquad og Twin-T notch (med bootstrap-Q).
* **Optimere praktiske komponentværdier:** Låse kondensator- eller modstandsværdier, afrunde til valgt E-serie, Q-sortere kaskadetrin og fordele forstærkningen (gain) optimalt over trinene.
* **Simulere det faktiske kredsløb (MNA):** Analysere filteret med de valgte E-serie-komponenter samt enten ideel op-amp eller GBW-model og aflæse Bode-plot, group delay, step-respons og pol/nul-diagram.
* **Vurdere produktionstolerancer:** Køre Monte Carlo-simuleringer med uniform eller gaussisk komponentfordeling og se den resulterende spredning som envelope i Bode-plottet.
* **Digitalisere analoge filtre:** Omsætte det analoge filter til digitale biquad-koefficienter (standard- og CMSIS-format) via bilineær transformation til brug i DSP eller mikrokontrollere.
* **Dimensionere 13 standard op-amp-koblinger:** Beregne inverterende, ikke-inverterende, summerende og differensforstærkere, instrumenteringsforstærkere, transimpedansforstærkere (TIA), current-sense, Howland-strømpumper, præcisionsensrettere, peak-detektorer, komparatorer med hysterese, kredsløbsstøj samt $R_{\text{iso}}$-stabilisering ved kapacitiv last.

#### 2. High-Speed PCB-layout, transmissionslinjer og signalintegritet (Modul 2)
* **Beregne kontrolleret impedans:** Bestemme $Z_0$, $Z_{\text{diff}}$, $Z_{0e}$, $Z_{0o}$, $\varepsilon_{\text{eff}}$ og forsinkelse ($\text{ps/mm}$) for microstrip, embedded microstrip, stripline, asymmetrisk stripline, edge-coupled (microstrip og stripline), broadside-coupled stripline og GCPW.
* **Syntetisere lederbredder:** Beregne den nødvendige lederbredde ud fra en ønsket målimpedans med korrektion for loddemaske (solder mask) og kobberruhed (Hammerstad, Groisse, Huray).
* **Verificere tværsnit med 2D-feltløser:** Køre den indbyggede numeriske 2D Laplace-feltløser (ikke-uniformt gitter, SOR) for høj nøjagtighed på både enkelt- og koblede ledere samt broadside-geometrier.
* **Analysere højfrekvenstab og S-parametre:** Beregne leder- og dielektrisk tab (dB/in) samt $S_{21}$ og $S_{11}$ op til 20 GHz (Wheeler inkrementel induktans, skin-effekt, Djordjevic-Sarkar eller konstant $\tan\delta$).
* **Håndtere timing og skew:** Estimere fiber weave skew ud fra glasvæv og rotationsvinkel (Lichtenecker-blanding) samt designe længdematchede meander-strukturer med beregning af U-sving og koblingsfejl.
* **Dimensionere strømbæreevne og fusing:** Beregne lederbredde og temperaturstigning efter IPC-2152 (korrigeret for printtykkelse, kobbervægt, planafstand, substrat og luft/vakuum) samt spændingsfald ($\Delta V$), effekttab ($I^2R$), Onderdonk fusing-strøm og sammenligning med IPC-2221.
* **Karakterisere vias:** Beregne via-induktans ($L$), kapacitans ($C$), resonansfrekvens, TDR-impedans, stub-$\vert{}S_{21}\vert{}$, antipad, $\lambda/20$-stitching-afstand, via-arrays (Grover gensidig induktans) og termiske vias.
* **Designe planare spiralspoler:** Beregne induktans (Mohan og Wheeler), $Q$-faktor med skin-effekt og selvresonansfrekvens (SRF) for cirkulære, kvadratiske og hexagonale printspoler.

#### 3. Strømforsyning, PDN, SMPS og termisk design (Modul 3)
* **Designe lavimpedans PDN:** Beregne målimpedans ($Z_{\text{target}}$) og analysere $\vert{}Z(f)\vert{}$ op til 1 GHz med op til 12 kondensatorbanker (antal, $C$, ESR, ESL, $L_{\text{mount}}$), VRM-model ($R+L$) samt plan-par som lumped kapacitans eller Okoshi/Lei kavitetsmodel, inkl. identifikation af antiresonanser og overtrædelser af $Z_{\text{target}}$.
* **Dimensionere SMPS-effekttrin:** Beregne synkron buck, boost, inverterende buck-boost og flyback i både CCM og DCM over $V_{\text{in,min/nom/max}}$ — herunder spoleværdi, duty cycle med tab, top- og RMS-strømme (spole, switch, ensretter, kondensatorer), spændingsstress, ripple fra $C$/ESR/ESL, krav til $C_{\min}$/$\text{ESR}_{\max}$/$\text{ESL}_{\max}$, flyback-omsætning, tabsbudget og strømkurver.
* **Kompensere reguleringssløjfer:** Dimensionere Type II- og Type III-kompensatorer (Venable K-faktor) til spændingsstyret PWM med E-serie-afrunding og aflæsning af faktisk krydsfrekvens ($f_c$), fasemargin og forstærkningsmargin.
* **Dimensionere RC-snubbere:** Bestemme parasitisk $L_p$ og $C_p$ ud fra to resonansmålinger ($f_0$ og $f_1$ med kendt $C_{\text{add}}$) eller direkte indtastning, beregne $R_s$, $C_s$ og effekttab samt simulere ringning og oversving i tidsdomænet med og uden snubber.
* **Udføre termisk analyse:** Beregne stationær chiptemperatur ($T_J$), påkrævet køleplade ($R_{\theta SA}$) og maks. effekt samt simulere pulserende belastninger med et 4-leds Foster-netværk ($Z_{\text{th}}$-kurver og $T_J(t)$).

#### 4. EMC, EMI, skærmning og ESD-beskyttelse (Modul 4)
* **Analysere signalers frekvensindhold:** Beregne knæfrekvens ($f_{\text{knee}}$), båndbredde, kritisk lederlængde og trapez-spektrum med knækpunkter og individuelle harmoniske.
* **Estimere udstrålet emission:** Beregne differential-mode-udstråling fra strømsløjfer og common-mode-udstråling fra kabler direkte op mod grænsekurverne i CISPR 32 og FCC Part 15 (Klasse A og B) omregnet til valgt måleafstand, inkl. maks. tilladt CM-strøm og værste margin.
* **Vurdere crosstalk:** Beregne NEXT og FEXT for koblede microstrip- og stripline-ledere og se koblingen som funktion af afstand/bredde-forholdet.
* **Dimensionere elektromagnetisk skærmning:** Beregne absorption, refleksion og multirefleksion (Schelkunoff) for kobber, aluminium, stål, mu-metal m.fl. i elektrisk nærfelt, magnetisk nærfelt og fjernfelt — kombineret med dæmpningstab fra slidser og hulmønstre.
* **Vælge og simulere EMC-filtre:** Fitte en RLC-model til ferritperler (inkl. DC-bias-tab, indsætningstab, LC-resonans med shunt-kondensator og $R_{\text{dc}}$-tab) samt dimensionere common-mode-drosler (CM-induktans, SRF, lækinduktans som DM-filter og kontrol mod kernemætning).
* **Simulere ESD-beskyttelse:** Køre tidsdomænesimulering af IEC 61000-4-2-pulser (niveau 1–4, kontakt/luft) gennem TVS-diode, printspor og IC-pin for at verificere klemmespænding, strøm og afsat energi, samt beregne gnistgab med feltforstærkning.

#### 5. Højspænding og sikkerhedsisolation (Modul 5)
* **Bestemme krybe- og luftafstande (creepage og clearance):** Slå krav op og beregne trin for trin efter IEC 62368-1/60664-1, IEC 60601-1 (MOOP og MOPP), IEC 61010-1 og IPC-2221B ud fra arbejdsspænding, isolationsklasse, overspændingskategori, forureningsgrad, CTI og højdekorrektion.
* **Dimensionere printudfræsninger:** Kontrollere om en fræset slids eller rille tæller med i krybeafstanden (efter forureningsgradens $X$-værdi) og beregne, hvor langt slidsen skal forlænges forbi kobberet.
* **Beregne gasgennemslag (Paschens lov):** Finde gennemslagsspænding, Paschen-minimum og påkrævet elektrodeafstand for luft, $\text{N}_2$, $\text{SF}_6$, He, Ar, $\text{CO}_2$, $\text{H}_2$ eller egen gas ved vilkårligt tryk eller højde (ICAO-standardatmosfære op til 32 km).

#### 6. RF-design, impedanstilpasning og link budget (Modul 6)
* **Designe impedanstilpasningsnetværk:** Syntetisere L-, Pi- og T-netværk til konjugeret tilpasning mellem kompleks kilde $Z_S$ og kompleks last $Z_L$, afrunde til E-serie, analysere frekvensrespons ($G_T$, $\vert{}\Gamma\vert{}$, $-3\text{ dB}$-båndbredde, indsætningstab, returtab, VSWR) med komponent-$Q$ og følge tilpasningsvejen i et Smith-diagram.
* **Beregne trådløse link budgets:** Analysere EIRP, udbredelsestab (Friis fri-rum, log-afstand og to-stråle-model), modtaget effekt, støjtemperatur, støjgulv, SNR, $E_b/N_0$, følsomhed, fade margin, maksimal rækkevidde og 1. Fresnel-zone.
* **Analysere RF-kaskader:** Opstille op til 10 trin ($G$, NF, OIP3) og beregne samlet forstærkning, støjtal (Friis), støjtemperatur, IIP3/OIP3, det enkelte trins bidrag til støj og intermodulation, MDS, følsomhed, SFDR samt to-tone-niveaudiagram.

#### 7. Tværgående værktøjer, eksport og genbrug i udviklingsflowet
* **Håndtere ingeniørnotation og E-serier:** Parse og konvertere værdier som `4k7`, `4R7`, `100n`, `1Meg` og `µ`/`Ω` samt finde nærmeste standardværdi i E6–E192 eller den mest nøjagtige 2-komponent serie-/parallelkombination (også med én låst komponentværdi fra lageret).
* **Eksportere til kredsløbssimulering (SPICE):** Generere køreklare `.cir`-netlister til både LTspice og ngspice for aktive filtre, RLGC-transmissionslinjer, PDN-netværk, SMPS-kompensatorer, ESD-/perlefiltre og RF-tilpasningsnetværk.
* **Generere styklister (BOM):** Eksportere fulde eller konsoliderede styklister i CSV- og Markdown-format klar til indkøb og dokumentation.
* **Eksportere direkte til firmware (C99):** Generere C-headerfiler (`.h`) med SI-konstanter (`#define`) og digitale filterarrays (`static const float`) med C++-kompatibel `extern "C"`-wrapper.
* **Gemme og dele samlede projekter:** Arkivere alle modulers opsætning og parametre i én struktureret JSON-projektfil til designreviews og genbrug.
* **Genbruge motorerne i egen software:** Indlejre samtlige beregnings- og kerneenheder (`uEngine_*` og `uCore_*`) direkte i kommandolinjeværktøjer eller automatiserede testprogrammer, da de er helt fri for GUI-afhængigheder.

---

## Indholdsfortegnelse

1. [Formål, anvendelsesområde og sikkerhedsforbehold](#1-formål-anvendelsesområde-og-sikkerhedsforbehold)
2. [Normative referencer og anvendte standarder](#2-normative-referencer-og-anvendte-standarder)
3. [Systemkrav, installation og kompilering](#3-systemkrav-installation-og-kompilering)
4. [Softwarearkitektur og filstruktur](#4-softwarearkitektur-og-filstruktur)
5. [Kernebiblioteker og tværgående funktioner](#5-kernebiblioteker-og-tværgående-funktioner)
6. [Modulreference](#6-modulreference)
   - [6.1 Modul 1: Op-amp og aktive filtre](#61-modul-1-op-amp-og-aktive-filtre)
   - [6.2 Modul 2: High-Speed PCB og signalintegritet (SI)](#62-modul-2-high-speed-pcb-og-signalintegritet-si)
   - [6.3 Modul 3: PDN og effektelektronik (SMPS)](#63-modul-3-pdn-og-effektelektronik-smps)
   - [6.4 Modul 4: EMC, EMI og ESD](#64-modul-4-emc-emi-og-esd)
   - [6.5 Modul 5: Højspænding og isolation (HV)](#65-modul-5-højspænding-og-isolation-hv)
   - [6.6 Modul 6: RF, impedanstilpasning og link budget](#66-modul-6-rf-impedanstilpasning-og-link-budget)
7. [Eksportformater og projektstyring](#7-eksportformater-og-projektstyring)
8. [Verifikation, validering og nøjagtighedsdokumentation](#8-verifikation-validering-og-nøjagtighedsdokumentation)
9. [Kendte begrænsninger og modelantagelser](#9-kendte-begrænsninger-og-modelantagelser)
10. [Fejlfinding og vedligeholdelse](#10-fejlfinding-og-vedligeholdelse)

---

## 1. Formål, anvendelsesområde og sikkerhedsforbehold

### 1.1 Formål og anvendelsesområde
**EE-Suite Pro** er en integreret desktop-ingeniørpakke udviklet i Free Pascal / Lazarus til dimensionering, analyse, simulering og dokumentation af analoge kredsløb, højhastighedsprintkort (PCB/SI), strømforsyningsnetværk (PDN/SMPS), elektromagnetisk kompatibilitet (EMC/ESD), højspændingsisolation (HV) samt radiofrekvenskredsløb (RF).

Applikationen er opbygget med en 100 % kodebaseret brugergrænseflade (uden `.lfm`-formularfiler) og benytter udelukkende standardkomponenter fra Lazarus (`LCL`, `FCL` og `TAChart`). Alle beregningsmotorer er strikt adskilt fra brugergrænsefladen, hvilket muliggør direkte genbrug i kommandolinjeværktøjer, automatiserede testsuiter og eksterne beregningsflows.

### 1.2 Sikkerheds- og certificeringsforbehold

> **ADVARSEL — Højspænding, elsikkerhed og myndighedsgodkendelse (Modul 5):**
> Normtabellerne til krybe- og luftafstande (creepage og clearance) i Modul 5 er indtastet ud fra sekundære tekniske kilder (applikationsnoter og normoversigter) og krydstjekket indbyrdes. De er **ikke** verificeret direkte mod købte originaludgaver af de pågældende standarder. Inden dimensioner fra Modul 5 anvendes til produktion, sikkerhedsgodkendelse, CE-mærkning eller medicinsk/industriel certificering, **skal** samtlige værdier kontrolleres mod den gældende, officielle udgave af den relevante standard.

> **BEMÆRK — EMC- og RF-estimater (Modul 4 og Modul 6):**
> Udstrålingsmodellerne (DM-sløjfe og CM-kabel) i Modul 4 samt to-stråle- og linkbudgetmodellerne i Modul 6 er analytiske ingeniørværktøjer til designoptimering og sammenligning af topologier. De erstatter ikke akkrediterede laboratoriemålinger i henhold til CISPR-, FCC- eller IEC-standarder.

---

## 2. Normative referencer og anvendte standarder

EE-Suite Pro implementerer beregningsmodeller og eksportformater baseret på følgende industrielle standarder og anerkendte tekniske kilder:

| Standard / Kilde | Anvendelsesområde i EE-Suite Pro | Modul |
|---|---|---|
| **IEC 60063** | Foretrukne talrækker for passive komponenter (E6–E192) | Kerne, Modul 1, 3, 6 |
| **IPC-2152** (Brooks & Adam, 2015) | Strømbæreevne og temperaturstigning for PCB-ledere inkl. korrektion for printtykkelse, planafstand, substrat og luft/vakuum | Modul 2 |
| **IPC-2221B** (tabel 6-1) | Referenceberegning for strømbæreevne samt lederafstande (B1–B4, A5–A7) | Modul 2, Modul 5 |
| **CISPR 32 / FCC Part 15** | Grænseværdier for udstrålet emission (Klasse A og B, omregnet til valgt måleafstand) | Modul 4 |
| **IEC 61000-4-2** | ESD-strømkilde (Heidler-funktion, niveau 1–4, kontakt- og luftudladning) | Modul 4 |
| **IEC 62368-1 / IEC 60664-1** | Creepage og clearance (tabel F.1, F.2, F.4) samt højdekorrektion (tabel A.2) | Modul 5 |
| **IEC 60601-1** | Medicinsk isolation (MOOP efter 60664-1; MOPP efter tabel 12–15; højdekorrektion efter tabel 8) | Modul 5 |
| **IEC 61010-1** | Sikkerhedskrav til måle-, styrings- og laboratorieudstyr inkl. højdekorrektion | Modul 5 |
| **ICAO-standardatmosfære** | Tryk- og højdekonvertering op til 32 km til Paschen-gennemslagsberegning | Modul 5 |
| **ISO/IEC 9899 (C99)** | Syntaks og typekonventioner for eksporterede C-headerfiler (`.h`) | Eksport |
| **SPICE3 / LTspice / ngspice** | Netlisteformat (`.cir`) med standardiserede `.subckt`-, `.ac`- og `.tran`-direktiver | Eksport |

### Centrale beregningsmodeller og litteraturgrundlag
* **Transmissionslinjer:** Hammerstad-Jensen med Kirschning-Jansen-dispersion, Wheeler (stripline og inkrementel induktans), Cohn (koblet stripline), konform afbildning (GCPW), Djordjevic-Sarkar (dielektrisk tab), Hammerstad/Groisse/Huray (kobberruhed), Lichtenecker (fiber weave skew) og Grover (gensidig induktans i via-arrays).
* **PDN og SMPS:** Okoshi/Lei dobbeltsum-kavitetsmodel, Venable K-faktor-kompensation (Type II/III), 4-leds Foster termisk netværk.
* **EMC og RF:** Schelkunoff-skærmningsteori, Heidler-pulsmodel, Friis' transmissions- og støjformler, Paschens lov.

---

## 3. Systemkrav, installation og kompilering

### 3.1 System- og udviklingskrav
* **IDE og compiler:** Lazarus 2.2 eller nyere med Free Pascal Compiler (FPC) 3.2.2 (verificeret med Lazarus 3.0 / FPC 3.2.2).
* **Krævede Lazarus-pakker:** `LCL` og `TAChartLazarusPkg` (begge er inkluderet i standardinstallationen af Lazarus og deklareret i `EESuitePro.lpi`).
* **Operativsystem:**
  * **Linux:** X11/GTK2 med almindelig vindueshåndtering (testet og verificeret med `lazbuild`). Anvender `cthreads`.
  * **Windows:** Windows Vista/7/8/8.1/10/11 (Win32/Win64 grafisk applikation med XP-manifest og `PerMonitorV2` High-DPI-understøttelse).
* **Skærmopløsning:** Anbefalet minimum 1600 × 1000 px. Applikationen understøtter dynamisk High-DPI-skalering (`Application.Scaled := True`).

### 3.2 Kompilering i Lazarus IDE
1. Åbn Lazarus.
2. Vælg **Projekt → Åbn projekt** og åbn `EESuitePro.lpi`.
3. Tryk **F9** (eller vælg **Kør → Byg**) for at kompilere og starte programmet.
4. Ved første build genererer Lazarus automatisk ressourcefilen `EESuitePro.res` (hvis den ikke allerede er til stede).

### 3.3 Kompilering fra kommandolinjen (`lazbuild`)
```bash
lazbuild EESuitePro.lpi
```
Kompileringsopsætningen i `EESuitePro.lpi` benytter syntakstilstanden `ObjFPC`, optimeringsniveau `-O2`, DWARF3-debuginformation og placerer kompilerede enheder i `lib/$(TargetCPU)-$(TargetOS)`.

### 3.4 FPU-undtagelseshåndtering på tværs af platforme
I `EESuitePro.lpr` maskeres flydende-tals-undtagelser ved opstart via:
```pascal
SetExceptionMask([exInvalidOp, exDenormalized, exZeroDivide,
  exOverflow, exUnderflow, exPrecision]);
```
Dette sikrer ensartet opførsel på Windows og Linux/GTK: ugyldige indtastninger eller division med nul resulterer i `NaN` eller uendelig, som brugergrænsefladen viser som `—` eller `∞` i stedet for at udløse en programafbrydende fejldialog.

---

## 4. Softwarearkitektur og filstruktur

### 4.1 Lagdelt arkitektur
EE-Suite Pro er struktureret i tre skarpt adskilte lag:

```text
+-----------------------------------------------------------------------+
|  UI-lag (uMainForm, uUI_ModuleBase, uUI_Tools, uUI_Mod1..6)           |
|  100 % kodebaseret LCL + TAChart GUI, DPI-hjælpere, projektstyring    |
+-----------------------------------------------------------------------+
                                   |
                                   v
+-----------------------------------------------------------------------+
|  Motorlag (uEngine_Mod1..6_*)                                         |
|  Domænespecifik fysik, kredsløbssyntese, MNA, 2D-feltløser, SPICE/BOM |
|  (Ingen LCL-afhængighed — fuldt genbrugelig i CLI og enhedstests)     |
+-----------------------------------------------------------------------+
                                   |
                                   v
+-----------------------------------------------------------------------+
|  Kernebibliotek (uCore_UnitParser, uCore_ESeries, uCore_DSP, Export)  |
|  SI-parsing, IEC 60063, kompleks DSP/FFT, SPICE/C99/BOM/JSON-skrivere |
+-----------------------------------------------------------------------+
```

### 4.2 Komplet oversigt over projektfiler (26 enheder)

| Lag / Modul | Filnavn | Funktion og ansvar |
|---|---|---|
| **Projekt** | `EESuitePro.lpi` | Lazarus-projektfil med pakkeafhængigheder og compiler-indstillinger |
| **Projekt** | `EESuitePro.lpr` | Program-entry, High-DPI (`Application.Scaled`), FPU-exception-maske |
| **Projekt** | `EESuitePro.res` | Windows-manifest (`PerMonitorV2`, Common-Controls v6) og versionsinfo |
| **Kerne** | `uCore_UnitParser.pas` | Parsing og formatering af ingeniørværdier (`4k7`, `4R7`, `100n`, `1Meg`, `µ`/`Ω`, komma-decimal) samt SPICE-format |
| **Kerne** | `uCore_ESeries.pas` | IEC 60063 E6–E192, logaritmisk nærmeste/op/ned, afvigelse, 2-komponent serie-/paralleloptimering |
| **Kerne** | `uCore_DSP.pas` | Kompleks matematik, polynomierødder, SOS-kaskader, frekvenssweep, group delay, step-respons, Radix-2 FFT, bilineær transform |
| **Kerne** | `uCore_Export.pas` | `TSpiceNetlist`, BOM-konsolidering (CSV/Markdown), `TCHeaderWriter` (C99) og JSON-projektfiler |
| **UI-kerne** | `uMainForm.pas` | Hovedvindue med menu, global toolbar og faneblade til alle 6 moduler samt værktøjer |
| **UI-kerne** | `uUI_ModuleBase.pas` | Fælles basisklasse for moduler, DPI-skalering, inputfelter og TAChart-opsætning (log-akser) |
| **UI-kerne** | `uUI_Tools.pas` | Tværgående værktøjsfane: enhedsparser og E-serie-lommeregner |
| **Modul 1** | `uEngine_Mod1_FilterOpAmp.pas` | Filterprototyper, kredsløbssyntese, MNA-løser, Monte Carlo, eksport og 13 op-amp-koblinger |
| **Modul 1** | `uUI_Mod1_FilterOpAmp.pas` | Brugergrænseflade for filterdesigner og op-amp-bibliotek |
| **Modul 2** | `uEngine_Mod2_FieldSolver.pas` | 2D Laplace-feltløser (ikke-uniformt gitter, SOR) for enkelt- og koblede transmissionslinjer |
| **Modul 2** | `uEngine_Mod2_PCBSI.pas` | Lukkede impedansformler, tab/S-parametre, ruhed, fiber weave skew, meander og RLGC |
| **Modul 2** | `uEngine_Mod2_Thermal.pas` | IPC-2152/IPC-2221 strømbæreevne, Onderdonk fusing, vias og planare spiralspoler |
| **Modul 2** | `uUI_Mod2_PCBSI.pas` | Brugergrænseflade med 6 faner (impedans, tab, timing, strøm, vias, spiralspole) |
| **Modul 3** | `uEngine_Mod3_PDN.pas` | Målimpedans, kondensatorbanker, VRM, plan-par (lumped og kavitetsmodel) og antiresonanser |
| **Modul 3** | `uEngine_Mod3_SMPS.pas` | Buck, boost, buck-boost og flyback (CCM/DCM), små-signal-plant og Type II/III-kompensation |
| **Modul 3** | `uEngine_Mod3_Power.pas` | RC-snubber (måling eller L/C, ringe-simulering) samt termisk kæde med 4-leds Foster-netværk |
| **Modul 3** | `uUI_Mod3_PDNSMPS.pas` | Brugergrænseflade med 5 faner (PDN, SMPS-effekttrin, kompensation, snubber, termik) |
| **Modul 4** | `uEngine_Mod4_EMC.pas` | Knæfrekvens, trapez-spektrum, CISPR 32/FCC 15, DM/CM-udstråling, crosstalk, skærmning, ferritperle og CM-drossel |
| **Modul 4** | `uEngine_Mod4_ESD.pas` | IEC 61000-4-2 Heidler-strømkilde, tidssimulering af ESD-netværk (TVS, spor, IC-pin) og gnistgab |
| **Modul 4** | `uUI_Mod4_EMC.pas` | Brugergrænseflade med 7 faner (knæfrekvens, udstråling, crosstalk, skærmning, ferritperle, CM-drossel, ESD) |
| **Modul 5** | `uEngine_Mod5_HV.pas` | Creepage/clearance (IEC 62368-1/60664-1, 60601-1, 61010-1, IPC-2221B), højdekorrektion, slidser og Paschen |
| **Modul 5** | `uUI_Mod5_HV.pas` | Brugergrænseflade med 3 faner (creepage & clearance, slids/fræsning, Paschen) |
| **Modul 6** | `uEngine_Mod6_Match.pas` | L-, Pi- og T-tilpasning (kompleks $Z_S \to Z_L$), E-serie, ABCD-frekvensrespons og Smith-vej |
| **Modul 6** | `uEngine_Mod6_Link.pas` | Link budget (Friis, log-afstand, to-stråle) og RF-kaskade (Friis' støjformel, IIP3/OIP3, SFDR) |
| **Modul 6** | `uUI_Mod6_RF.pas` | Brugergrænseflade med 3 faner (impedanstilpasning med Smith-diagram, link budget, kaskade) |

---

## 5. Kernebiblioteker og tværgående funktioner

### 5.1 Enhedsparser (`uCore_UnitParser.pas`)
Alle numeriske inputfelter i programmet understøtter ingeniørnotation og dansk/international decimalnotation:
* **SI-præfikser og RKM-notation:** Accepterer bl.a. `4k7`, `4R7`, `100n`, `1Meg`, `2,2u`, `10µ`, `470p` samt enhedssymboler som `Ω`, `F`, `H`, `Hz`.
* **Decimaltegn:** Både komma (`,`) og punktum (`.`) fortolkes korrekt.
* **SPICE-formatering:** Konverterer SI-værdier til LTspice-/ngspice-kompatible suffikser (f.eks. `Meg` frem for `M`).

### 5.2 E-serie-syntese og -optimering (`uCore_ESeries.pas`)
Implementerer samtlige IEC 60063-rækker:
* **Understøttede serier:** `E6` (20 %), `E12` (10 %), `E24` (5 %), `E48` (2 %), `E96` (1 %), `E192` (0,5 %) samt `Eksakt` (0 %).
* **Tabelnøjagtighed:** E6, E12 og E24 benytter de historiske IEC-tabeller; E48, E96 og E192 beregnes via $\text{round}(10^{i/N}, 2)$ med eksplicit sikring af `9,20` på position 185 i E192.
* **Logaritmisk afrunding:** `ENearest` vælger nærmeste standardværdi baseret på mindste forholdsmæssige (logaritmiske) fejl; `ENextUp` og `ENextDown` finder nærmeste øvre/nedre standardværdi.
* **2-komponentoptimering (`EBestCombination`):** Søger over $\pm 3$ dekader efter den mest nøjagtige serie- eller parallelkombination for modstande, spoler og kondensatorer (med korrekt ombyttet additiv/reciprok lov for kondensatorer). En valgfri komponentværdi kan låses (`LockedValue`), hvorefter kun partnerkomponenten optimeres.

### 5.3 Numerisk DSP-kerne (`uCore_DSP.pas`)
* **Polynomierødder (`PolyRoots`):** Durand-Kerner (Weierstrass) simultan iteration initialiseret på Cauchy-grænsen, efterfulgt af 5 Newton-poleringsiterationer.
* **Sektionskaskader (`TSOSection` / `TSOSArray`):** Evaluering af 1.- og 2.-ordens analoge sektioner i $s$-domænet med beregning af amplitude (dB), udfoldet fase (`UnwrapPhaseDeg`) og gruppeforsinkelse ($\tau_g = -d\phi/d\omega$) via central differens på ikke-ækvidistante logaritmiske frekvensgitre.
* **Tidsdomæne (`StepResponse`):** Numerisk step-respons via Tustin/bilineær diskretisering med automatisk oversampling ($\Delta t \le 1/(40 \cdot \omega_{\max})$, begrænset til maksimalt 4 mio. interne skridt).
* **FFT og digitalisering:** Radix-2 FFT/IFFT (for $N = 2^k$) samt bilineær transformation (`BilinearSOS`) med valgfri frekvens-prewarping til digitale biquad-filtre.

### 5.4 Værktøjsfane (`uUI_Tools.pas`)
Giver direkte adgang til en interaktiv enhedsparser/omregner og en standalone E-serie-lommeregner (enkeltværdi samt optimal 2-komponentkombination).

---

## 6. Modulreference

### 6.1 Modul 1: Op-amp og aktive filtre

**Formål:** Syntese, kredsløbsanalyse, tolerancevurdering og eksport af aktive analoge filtre samt dimensionering af standard op-amp-koblinger.

#### Filterdesigner
* **Filtertyper:** Lavpas (LP), højpas (HP), båndpas (BP) og båndstop (BS/notch).
* **Approksimationer:** Butterworth, Chebyshev type I, Bessel, Invers Chebyshev (type II) og Elliptisk (Cauer). Filterordenen kan indtastes manuelt eller beregnes automatisk ud fra pasbånds- og stopbåndsspecifikationer.
* **Topologier:** Sallen-Key, Multiple Feedback (MFB), inverterende 1. orden, KHN state-variable, Tow-Thomas biquad samt Twin-T notch (med bootstrap-Q).
* **Komponentdimensionering:** Valgfri låsning af enten kondensator- (`C`) eller modstandsværdier (`R`), afrunding til valgt E-serie, automatisk Q-sortering af kaskadetrin samt optimal fordeling af forstærkning (gain) over trinene.
* **MNA-analyse:** De faktiske, afrundede komponentværdier analyseres med en Modified Nodal Analysis-løser (MNA) med enten ideel op-amp eller en-pols GBW-model. Resultaterne vises som Bode-plot (amplitude og fase), group delay, step-respons samt pol-/nul-diagram.
* **Monte Carlo-analyse:** Stokastisk toleranceanalyse med uniform eller gaussisk fordeling, præsenteret som min./maks.-envelope i Bode-plottet.

#### Op-amp-bibliotek (13 standardkoblinger)
Indeholder beregningsmodeller for:
1. Inverterende forstærker
2. Ikke-inverterende forstærker
3. Summerende forstærker
4. Differensforstærker
5. Instrumenteringsforstærker
6. Transimpedansforstærker (TIA)
7. Strømmåleforstærker (current-sense)
8. Howland-strømpumpe
9. Præcisionsensretter
10. Peak-detektor
11. Komparator med hysterese
12. Støjberegning (termisk, spændings- og strømstøj)
13. $R_{\text{iso}}$-stabilisering ved kapacitiv last

---

### 6.2 Modul 2: High-Speed PCB og signalintegritet (SI)

**Formål:** Præcis impedanskontrol, tabskarakterisering, timing/skew-analyse, termisk dimensionering og layout-beregninger for flerlagsprintkort. Modulet er opdelt i seks faner:

1. **Impedans:**
   * **Geometrier:** Microstrip, embedded microstrip, stripline, asymmetrisk stripline, edge-coupled microstrip, edge-coupled stripline, broadside-coupled stripline samt Grounded Coplanar Waveguide (GCPW).
   * **Parametre:** Beregner $Z_0$, $Z_{\text{diff}}$, $Z_{0e}$, $Z_{0o}$, effektiv dielektricitetskonstant ($\varepsilon_{\text{eff}}$) og udbredelseshastighed ($\text{ps/mm}$).
   * **Beregningsmetoder:** Kalibrerede lukkede formler (Hammerstad-Jensen/Kirschning-Jansen, Wheeler, Cohn, konform afbildning) samt en indbygget **2D Laplace-feltløser** (ikke-uniformt gitter, Successive Over-Relaxation, SOR) via knappen *Kør 2D feltløser*. Broadside-coupled stripline anvender altid feltløseren.
   * **Korrektioner og syntese:** Understøtter loddemaske (solder mask), kobberruhed (Hammerstad, Groisse, Huray) samt automatisk breddesyntese ud fra ønsket målimpedans.
2. **Tab og S-parametre:**
   * Beregner leder- og dielektrisk tab i dB/in op til 20 GHz.
   * Ledertab baseres på Wheelers inkrementelle induktans med skin-effekt og ruhed; dielektrisk tab anvender Djordjevic-Sarkar-modellen eller konstant $\tan\delta$.
   * $S_{21}$ og $S_{11}$ beregnes via RLGC $\to$ ABCD-matricer (differentielle par anvender odd-mode mod $Z_{\text{ref}}/2$).
3. **Timing og skew:**
   * **Fiber weave skew:** Modelleres med Lichtenecker-blanding som funktion af glasvævstype og lederens rotationsvinkel.
   * **Meander-designer:** Beregner nødvendigt antal U-sving for længdematching samt estimerer koblingsfejl mellem meander-ben.
4. **Strøm (IPC-2152):**
   * Baseret på Brooks & Adam (2015) med korrektion for printtykkelse, kobbervægt, afstand til referenceplan, substratmateriale (FR-4, Rogers, PTFE, IMS, $\text{Al}_2\text{O}_3$) samt luft/vakuum.
   * Beregner desuden spændingsfald ($\Delta V$), effekttab ($I^2 R$) og Onderdonk fusing-strøm. IPC-2221 vises parallelt som reference.
5. **Vias:**
   * Beregner via-induktans ($L$), via-kapacitans ($C$), egenresonans og TDR-impedans.
   * Analyserer via-stub $\vert{}S_{21}\vert{}$, antipad-dimensionering, stitching-afstand ($\lambda/20$), via-arrays (med Grovers gensidige induktans) samt termiske vias.
6. **Spiralspole:**
   * Planare spoler i cirkulær, kvadratisk og hexagonal geometri. Beregner induktans efter Mohan og Wheeler, godhedstal ($Q$) inkl. skin-effekt samt selvresonansfrekvens (SRF) ud fra kapacitansen til referenceplanet.

---

### 6.3 Modul 3: PDN og effektelektronik (SMPS)

**Formål:** Design af lavimpedans strømforsyningsnetværk, switch-mode-effekttrin, reguleringssløjfer, dæmpningsled og termisk styring. Modulet omfatter fem faner:

1. **PDN (Power Distribution Network):**
   * Beregner målimpedansen $Z_{\text{target}} = (V_{\text{DD}} \cdot \text{ripple}\%) / \Delta I$.
   * Redigerbar tabel med op til 12 kondensatorbanker (antal, $C$, ESR, ESL og monteringsinduktans $L_{\text{mount}}$) inkl. individuel SRF.
   * Modellerer VRM ($R + L$) samt plan-par som enten lumped kapacitans eller **Okoshi/Lei kavitetsmodel** (dobbeltsum med dielektrisk tab og kobbertab), som eksplicit viser kavitetsresonanser $f_{mn}$ i $\vert{}Z(f)\vert{}$ op til 1 GHz.
   * Identificerer automatisk antiresonans-toppe og frekvensbånd, hvor $Z_{\text{target}}$ overskrides.
2. **SMPS-effekttrin:**
   * Topologier: Synkron buck, boost, inverterende buck-boost og flyback.
   * Spole-dimensionering til CCM (ud fra ripple-forhold $r$ ved værste $V_{\text{in}}$), DCM (faktor $\cdot L_{\text{krit}}$) eller fast induktansværdi.
   * Analyserer driftstilstand (CCM/DCM) ved $V_{\text{in,min}}$, $V_{\text{in,nom}}$ og $V_{\text{in,max}}$: duty cycle inkl. tab, $I_L$, $\Delta I$, topstrøm, RMS-strømme for spole, switch, ensretter og kondensatorer, spændingsstress, udgangsripple ($C$, ESR og ESL), minimumskrav ($C_{\min}$, $\text{ESR}_{\max}$, $\text{ESL}_{\max}$) samt tabsbudget. Flyback-omsætning kan beregnes ud fra $D_{\max}$. Strømkurver plottes over to switch-perioder.
3. **Kompensation:**
   * Spændingsstyret PWM (voltage mode) med Type II- eller Type III-kompensator (Venable K-faktor-metoden).
   * Små-signal plant-modeller: Eksakt gennemsnitsmodel for buck, kanonisk model med højreplan-nul (RHPZ) for boost/buck-boost/flyback i CCM samt reduceret orden i DCM.
   * E-serie-afrunding af kompensationsnetværket med aflæsning af faktisk krydsfrekvens ($f_c$), fasemargin og forstærkningsmargin på den resulterende sløjfekurve.
4. **RC-snubber:**
   * Bestemmelse af parasitisk $L_p$ og $C_p$ ud fra to resonansmålinger ($f_0$ samt $f_1$ med kendt parallelkondensator $C_{\text{add}}$) eller direkte indtastning.
   * Beregner $R_s = k_R \cdot Z_0$, $C_s = k_C \cdot C_p$, effekttab ($C_s V^2 f_{\text{sw}}$), dæmpning ud fra polplacering samt tidsdomænesimulering med og uden snubber.
5. **Termik:**
   * Stationær termisk kæde: $T_J = T_A + P(R_{\theta JC} + R_{\theta CS} + R_{\theta SA})$, beregning af krævet køleplade og maksimal tilladt effekt.
   * Pulserende last modelleret med 4-leds Foster-netværk (eksakt stationær topværdi for periodisk pulstog), $Z_{\text{th}}$-kurver for $D = 0 \text{–} 0{,}5$ samt tidsforløb for $T_J(t)$.

---

### 6.4 Modul 4: EMC, EMI og ESD

**Formål:** Præ-compliance-analyse af elektromagnetisk emission, kobling, skærmning, filtrering og transientbeskyttelse. Modulet omfatter syv faner:

1. **Knæfrekvens:** Beregner $f_{\text{knee}} = 0{,}5 / t_r$, 3 dB-båndbredde ($0{,}35 / t_r$), kritisk lederlængde samt trapez-spektrum med knækpunkter ved $1/(\pi\tau)$ og $1/(\pi t_r)$ inkl. individuelle harmoniske.
2. **Udstråling:** Differential-mode-udstråling fra sløjfeareal ($E = 263 \cdot 10^{-16} \cdot f^2 \cdot A \cdot I / r$) og common-mode-udstråling fra kabel (effektiv antennelængde begrænset til $\lambda/4$). Sammenlignes direkte med grænsekurver for CISPR 32 og FCC Part 15 (Klasse A og B), skaleret til valgt måleafstand, med angivelse af maksimalt tilladt CM-strøm og værste margin.
3. **Crosstalk:** Beregner NEXT og FEXT for koblet microstrip og stripline baseret på $L_m/L$ og $C_m/C$ (afledt fra Modul 2's even-/odd-mode-impedanser) samt grafisk sweep over afstand/bredde-forholdet fra 0,25 til 6.
4. **Skærmning:** Schelkunoff-model (absorption, refleksion og multirefleksion) for kobber, aluminium, stål, mu-metal m.fl. i både elektrisk nærfelt, magnetisk nærfelt og fjernfelt. Kombinerer pladeskærmning med dæmpningsreduktion fra slidser og hulmønstre.
5. **Ferritperle:** Fitter en ækvivalent RLC-model til databladsværdier ($Z_{\max}$, $f_{\text{peak}}$ og $Z_{100\text{ MHz}}$). Modellerer impedansfald ved DC-bias, indsætningstab ved given kilde-/lastimpedans, LC-resonans med shunt-kondensator ($Q$ og resonanstop) samt DC-tab i $R_{\text{dc}}$.
6. **CM-drossel:** Beregner common-mode-induktans, SRF, lækinduktansens virkning som DM-filter samt kontrol af kernemætning ved differential-mode-strøm.
7. **ESD:** Tidsdomænesimulering af IEC 61000-4-2-pulskilde (Heidler-funktion, niveau 1–4, kontakt- eller luftudladning) gennem TVS-diode (dynamisk modstand og tilslutningsinduktans), printspor og IC-pin. Beregner spændings- og strømforløb, afsat energi i TVS og IC, overholdelse af maksimal pin-spænding samt gnistgab med feltforstærkningsfaktor.

---

### 6.5 Modul 5: Højspænding og isolation (HV)

**Formål:** Dimensionering af sikkerhedsisolation, printudfræsninger og højspændingsgennemslag. Modulet omfatter tre faner:

1. **Creepage og clearance:**
   * **Standarder:** IEC 62368-1 (via IEC 60664-1 tabel F.1, F.2 og F.4), IEC 60601-1 (MOOP efter 60664-1; MOPP efter tabel 12–15), IEC 61010-1 samt IPC-2221B tabel 6-1 (B1–B4, A5–A7).
   * **Parametre:** Isolationsklasse (funktionel, basis, supplerende, forstærket), overspændingskategori (OVC), forureningsgrad (PD), materialegruppe (CTI), højdekorrektion (IEC 60664-1 tabel A.2 / IEC 60601-1 tabel 8) samt printkortspecifikke regler.
   * **Dokumentation:** Viser beregningsgrundlaget trin for trin samt graf over afstandskrav som funktion af arbejdsspænding.
2. **Slids og fræsning:** Vurderer, om en fræset slids eller rille indgår i krybeafstanden baseret på forureningsgradens $X$-værdi (0,25 / 1,0 / 1,5 mm), og beregner nødvendig forlængelse ($e$) forbi kobberet. Krav kan overføres direkte fra fanen *Creepage og clearance*.
3. **Paschen:** Beregner elektrisk gennemslagsspænding for luft, $\text{N}_2$, $\text{SF}_6$, He, Ar, $\text{CO}_2$, $\text{H}_2$ samt brugerdefineret gas ved angivet tryk eller højde (ICAO-standardatmosfære op til 32 km). Viser Paschen-minimum samt påkrævet elektrodeafstand for en given holdespænding.

---

### 6.6 Modul 6: RF, impedanstilpasning og link budget

**Formål:** Dimensionering af RF-tilpasningsnetværk, transmissionsstrækninger og modtagerkæder. Modulet omfatter tre faner:

1. **Impedanstilpasning:**
   * Konjugeret tilpasning ($Z_{\text{in}} = Z_S^*$) mellem kompleks kilde $Z_S$ og kompleks last $Z_L$ ved hjælp af L-, Pi- og T-netværk.
   * L-netværk beregner samtlige fysisk mulige løsninger (op til fire) og vælger automatisk lavpas- eller højpasvariant efter brugerens ønske. Pi- og T-netværk dimensioneres ud fra belastet $Q > Q_{\min}$ via virtuel modstand.
   * Komponenter kan afrundes til valgt E-serie med angivelse af afvigelse. Frekvensrespons (transducer-forstærkning $G_T$ og $\vert{}\Gamma\vert{}$) beregnes for både ideelle og E-serie-værdier inkl. spole- og kondensator-$Q$, $-3\text{ dB}$-båndbredde, indsætningstab, returtab og VSWR.
   * Interaktivt **Smith-diagram**, der viser tilpasningsvejen fra $Z_L$ til $Z_S^*$ ved $f_0$ samt $Z_{\text{in}}(f)$ over frekvens.
2. **Link budget:**
   * Beregner EIRP, fri-rums-dæmpning (Friis), log-afstandsmodel og to-stråle-model inkl. overgangsafstand, øvrige systemtab, modtaget effekt, systemstøjtemperatur, støjgulv, SNR, $E_b/N_0$, følsomhed, fade margin, maksimal rækkevidde ved krævet margin samt radius for 1. Fresnel-zone.
   * Støjtallet (NF) kan overføres direkte fra kaskadefanen.
3. **Kaskadeanalyse:**
   * Redigerbar tabel med op til 10 RF-trin (forstærkning $G$, støjtal NF og OIP3).
   * Beregner samlet forstærkning, akkumuleret støjtal (Friis), støjtemperatur, IIP3/OIP3, det enkelte trins bidrag til samlet støj og intermodulation, MDS, følsomhed og SFDR.
   * Viser niveaudiagram for en to-tone-test (nyttesignal, støjgulv og IM3 efter hvert trin).

---

## 7. Eksportformater og projektstyring

### 7.1 Eksportmatrix pr. modul

| Modul | SPICE-netliste (`.cir`) | Stykliste / BOM (`.csv`, `.md`) | C99-header (`.h`) | JSON-projekt (`.json`) |
|---|:---:|:---:|:---:|:---:|
| **Modul 1: Filter & Op-amp** | Ja (inkl. op-amp-`.subckt`) | Ja | Ja (standard- & CMSIS-biquads) | Ja |
| **Modul 2: PCB & SI** | Ja (RLGC $\pi$-stige) | Nej | Ja (`EE_PCB_*`) | Ja |
| **Modul 3: PDN & SMPS** | Ja (PDN & kompensator) | Ja (`R3xx`/`C3xx`, spole, snubber) | Ja (`EE_PDN_*`, `EE_SMPS_*`, `EE_THERM_*`) | Ja |
| **Modul 4: EMC & ESD** | Ja (ESD PWL/TVS & perlefilter) | Ja (`R4xx`/`C4xx`/`L4xx`/`D4xx`/`FB4xx`) | Ja (`EE_EMC_*`, `EE_XTALK_*`, `EE_SHIELD_*`, `EE_ESD_*`) | Ja |
| **Modul 5: HV & Isolation** | Nej | Nej | Ja (`EE_ISO_*`, `EE_PASCHEN_VB_V`) | Ja |
| **Modul 6: RF** | Ja (tilpasningsnetværk m. tab) | Ja (`L6xx`/`C6xx`) | Ja (`EE_RF_MATCH_*`, `EE_RF_LINK_*`, `EE_RF_CASC_*`) | Ja |

### 7.2 Detaljer om eksportformater
* **SPICE (`.cir`):** Fuldt kompatibel med både **LTspice** og **ngspice**. Kommentarer skrives på separate `*`-linjer for maksimal portabilitet. Transmissionslinjer i Modul 2 eksporteres som en ligevægtig RLGC $\pi$-stige med 20 sektioner pr. bølgelængde ved $f_{\max}$ (virker også ved $G \neq 0$, hvor ngspice's indbyggede `LTRA` ikke rækker).
* **BOM (`.csv` / `.md`):** Understøtter både fuld og konsolideret stykliste (sammenlægning af komponenter med identisk `Type`, `Værdi`, `Tolerance` og `Pakke`). CSV-eksporten er semikolonsepareret (`;`) og indeholder både formateret værdi og ren SI-værdi (`Værdi_SI`).
* **C99-header (`.h`):** Genereres med unik include-guard, `extern "C"`-wrapper til C++-kompatibilitet samt `float`-konstanter og arrays i SI-enheder.
* **JSON-projektfiler (`.json`):** Gemmer samtlige modulparametre i et struktureret JSON-objekt (formatversion `1`) med validering af applikationsnavn og datatyper ved indlæsning:

```json
{
  "application": "EE-Suite Pro",
  "version": "1.0.0",
  "format": 1,
  "saved": "2026-12-01T12:00:00",
  "modules": {
    "...": {}
  }
}
```

---

## 8. Verifikation, validering og nøjagtighedsdokumentation

Samtlige beregningsmotorer er verificeret mod uafhængige referencer (håndregning, 2D-feltløser og kredsløbssimulering i `ngspice`). Programmet er bygget uden fejl og uden compiler-advarsler med `lazbuild` (FPC 3.2.2, Lazarus 3.0, GTK2) og afprøvet i GUI med aktive FPU-undtagelser samt fuld gem/indlæs- og eksporttest.

### 8.1 Modul 1: Filter- og kredsløbsverifikation
* **3.600 filterkombinationer** (type, orden, approksimation og topologi) testet: største afvigelse mellem syntetiseret kredsløb og teoretisk målrespons var **0,00055 dB**.
* **ngspice-kontrol:** Alle eksporterede SPICE-netlister stemmer overens med MNA-motoren inden for **0,005 dB** på tværs af samtlige topologier.

### 8.2 Modul 2: Lukkede formler mod 2D-feltløser ($\varepsilon_r = 4{,}2$, $w/h \in [0{,}5; 4]$, $t/h \in [0{,}05; 0{,}2]$)

| Transmissionslinjestruktur | Største afvigelse mod 2D-feltløser | Bemærkning |
|---|---|---|
| Microstrip | 1,4 % | — |
| Stripline | 1,1 % | — |
| Asymmetrisk stripline | 2,4 % | — |
| Embedded microstrip | 2,5 % | — |
| Koblet microstrip ($Z_{\text{diff}}$) | 2,1 % | — |
| Koblet stripline ($Z_{\text{diff}}$) | 5,2 % | Ekstrem geometri; typisk < 2 % |
| GCPW | 2,9 % | — |
| Med loddemaske (solder mask) | 1,8–4,4 % | — |

* **2D-feltløserens konvergens:** Inden for ca. **0,3 %**.
* **IPC-2152:** 5 A, 100 mil, 1 oz giver **19,98 °C** i overensstemmelse med grundformlen. Planafstandskalibreringen gengiver Brooks' referenceforhold 0,355 og 0,505 som **0,364** og **0,497**.
* **Tab og SPICE-eksport:** 50 Ω FR-4-microstrip ved 10 GHz giver ca. 0,28 dB/in ledertab og 0,62 dB/in dielektrisk tab. Eksporteret RLGC-netliste ved 1 GHz giver **−6,504 dB / 148,63°** i `ngspice` mod motorens **−6,504 dB / 148,64°**.

### 8.3 Modul 3: PDN, SMPS og snubber mod `ngspice`

| Kontrolpunkt | Resultat |
|---|---|
| PDN-netværk (4 banker, VRM, plan) ved 6 frekvenser | Identisk med motoren (7 betydende cifre) |
| Type III-kompensator ($Z_f / Z_{\text{in}}$) | 56,443 mod 56,444 V/V ved 100 Hz; ens ved alle frekvenser |
| Buck $G_{vd}$ (gennemsnitsmodel) | Identisk i både amplitude og fase |
| Boost $G_{vd}$ mod stor-signal-gennemsnitsmodel (B-kilder) | Fase inden for 0,1°; amplitude inden for 0,8 % (kanonisk model ser bort fra DCR i DC-forstærkning) |
| RC-snubber oversving | 65,86 V i `ngspice` mod 65,86 V i motoren (37,2 %) |
| Kavitetsmodel, konvergens | 0,2 % ændring ved 5,6× flere modes; konvergerer mod $1/(j\omega C)$ ved lave frekvenser |

### 8.4 Modul 4: EMC, skærmning og ESD

| Kontrolpunkt | Resultat |
|---|---|
| ESD-kilde, 4 kV kontakt (IEC 61000-4-2) | 29,84 A top, 16,07 A ved 30 ns, 8,07 A ved 60 ns, stigetid 0,81 ns (normkrav: 30/16/8 A, 0,8 ns ±25 %) |
| ESD-netværk mod `ngspice` (eksporteret netliste) | Pin-top: 17,90 mod 17,904 V; TVS: 54,53 mod 54,495 V / 25,35 mod 25,35 A; pin ved 30 ns: 12,524 mod 12,524 V |
| Perlefilter mod `ngspice` (`.ac`) | −53,634 dB mod −53,634 dB |
| Skærmning, 1 mm Cu ved 1 MHz | $R = 108{,}1\text{ dB}$, $A = 131{,}4\text{ dB}$ (teori: 108 og 131,4 dB) |
| DM-udstråling (Otts referenceeksempel) | 44,9 dBµV/m (Ott: ca. 45 dBµV/m) |

### 8.5 Modul 5: Højspænding og isolation

| Kontrolpunkt | Resultat |
|---|---|
| IEC 62368-1, forstærket, 230 V netdel, OVC II | Clearance 3,0 mm |
| IEC 60601-1, 2 MOPP, 250 V | 5 mm / 8 mm; højdefaktor 1,14 ved 4.000 m |
| IEC 61010-1, 5.000 m | Højdefaktor 1,48 |
| Slids-eksempel | Forlængelse $e = 3{,}162\text{ mm}$ (verificeret ved håndregning) |
| Paschen, luft, 1 mm, 1 atm | 5.035 V (målte værdier ligger typisk omkring 4,5 kV; analytisk formel ligger konservativt højt i dette område) |

### 8.6 Modul 6: RF-tilpasning, link budget og kaskade

| Kontrolpunkt | Resultat |
|---|---|
| L-netværk $50 \to 200\ \Omega$ | $Q = 1{,}732\ (= \sqrt{3})$, $X_{\text{serie}} = 86{,}60\ \Omega$, $B_{\text{shunt}} = 8{,}660\text{ mS}$ |
| Konjugeret T-tilpasning ($Z_S = 50 + j25\ \Omega$) | $Z_{\text{in}} = 50 - j25\ \Omega$ ved $f_0$ |
| Eksporteret T-højpas (E24, tabsfri) mod `ngspice` | $G_T$ ved 1 / 2 / 2,45 / 3 / 6 GHz: −31,160 / −5,290 / −0,068 / −1,936 / −1,042 dB (afvigelse < 0,0001 dB) |
| Eksporteret L-netværk med komponenttab mod `ngspice` ved $f_0$ | −0,46004 dB mod motorens −0,46006 dB |
| FSPL ved 2,44 GHz, 300 m | 89,74 dB (håndregnet: 89,74 dB) |
| Støjgulv ($B = 1\text{ MHz}$, $\text{NF} = 6\text{ dB}$) | −107,98 dBm ($-174 + 60 + 6$) |
| Kaskade (filter, LNA, mixer, IF) | $\text{NF} = 3{,}769\text{ dB}$, $\text{IIP3} = -0{,}88\text{ dBm}$ (verificeret med Friis' formler) |

---

## 9. Kendte begrænsninger og modelantagelser

| Område | Begrænsning / Antagelse | Anbefalet håndtering |
|---|---|---|
| **Platform** | Verificeret og bygget med `lazbuild` på Linux (GTK2); ikke direkte kompileret på Windows, men FPU-undtagelser og manifest er forberedt til Win32/Win64. | Test altid et lokalt Windows-build ved målrettet udrulning på Windows. |
| **Modul 1 (Notch)** | **Fliege-notch** er bevidst udeladt for at undgå uverificerede koblinger. | Anvend Twin-T (bootstrap-Q) eller KHN/Tow-Thomas-biquad (begge er `ngspice`-verificeret). |
| **Modul 2 (SPICE)** | RLGC-stigen fastfryser $R$, $L$, $G$ og $C$ ved den valgte referencefrekvens. | Brug fanen *Tab* til bredbåndsanalyse med frekvensafhængige tab. |
| **Modul 3 (PDN)** | I kavitetsmodellen er alle kondensatorer placeret ved observationsporten. | Læg spredningsinduktansen til fjernere afkoblingskondensatorer ind i $L_{\text{mount}}$. |
| **Modul 3 (SMPS)** | Kompensationsmotoren modellerer udelukkende spændingsstyret PWM (voltage mode). | Peak current mode er ikke understøttet i version 1.0.0. |
| **Modul 4 (EMC)** | DM-sløjfe- og CM-kabelmodeller er førsteordens estimater. | Anvend til relativ sammenligning; verificér endeligt design i EMC-laboratorium. |
| **Modul 4 (ESD)** | Strømkilden skalerer 4 kV-bølgeformen lineært med testspændingen, også ved luftudladning. | Tag højde for større fysisk spredning ved reel luftudladning. |
| **Modul 5 (HV)** | Normtabeller stammer fra sekundære kilder. | Verificér mod officielle standarder før certificering (se afsnit 1.2). |
| **Modul 6 (RF)** | Kilde og last modelleres som $R$ i serie med fast $L$ eller $C$ uden for $f_0$; Touchstone (`.s1p`/`.s2p`) kan ikke indlæses. | Ved stærkt frekvensafhængige antenner eller aktive komponenter bør resultatet eftersimuleres med målte S-parametre. |
| **Modul 6 (Komponent-$Q$)** | Komponent-$Q$ antages konstant over frekvens i motoren, mens SPICE bruger fast serie-$R$ beregnet ved $f_0$. | Motor og SPICE stemmer eksakt ved $f_0$ og tilnærmet uden for $f_0$. |
| **Modul 6 (To-stråle)** | Forudsætter plan, perfekt reflekterende jord og fjernfeltsafstand. | Anvend kun over overgangsafstanden ved åbent terræn. |

---

## 10. Fejlfinding og vedligeholdelse

| Symptom | Sandsynlig årsag | Løsning |
|---|---|---|
| **Compilerfejl: `TAChartLazarusPkg` ikke fundet** | Pakken er ikke installeret eller registreret i Lazarus. | Åbn *Pakke → Installer/Afinstaller pakker* i Lazarus og sikre, at `TAChartLazarusPkg` er tilgængelig. |
| **Resultatfelter viser `—` eller `∞`** | Ugyldig indtastning, division med nul eller fysisk umulig kombination (f.eks. negativ modstand eller $Q < Q_{\min}$). | Kontroller inputværdier og SI-præfikser (bemærk at `M` i SPICE er milli, mens mega skrives `Meg`). |
| **Højt CPU-forbrug på Linux (headless / Xvfb)** | Kørsel i en virtuel X-skærm uden vindueshåndtering kan udløse gentagne layout-opdateringer. | Kør under en standard vindueshåndtering (f.eks. Openbox, Cinnamon, GNOME eller KDE), hvor hvileforbruget er 0 % CPU. |
| **Fejl ved indlæsning af `.json`-projektfil** | Filen mangler feltet `"application": "EE-Suite Pro"` eller indeholder syntaksfejl. | Kontroller filen i en teksteditor; sørg for gyldig UTF-8 JSON-syntaks. |
| **SPICE-simulering viser kun AC-analyse** | `.tran`-direktivet er udkommenteret som standard for at undgå konflikt med `.ac`. | Åbn `.cir`-filen, udkommentér `.ac`-linjen med `*`, og fjern `*` foran `.tran`-linjen. |
