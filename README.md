# Korf Ref

Garmin Connect IQ-horlogeapp voor het fluiten van een korfbalwedstrijd op
ondersteunde Fenix 6-, Fenix 7- en Forerunner 255-horloges.

- [User stories en regressiedekking](docs/USER_STORIES.md)
- [Onderzochte roadmap voor scheidsrechters](docs/REFEREE_ROADMAP.md)
- [Garmin-deviceondersteuning](docs/DEVICE_SUPPORT.md)

## Wedstrijdverloop

- Standaardinstelling is `2 x 30 min`.
- Het instellingenmenu bevat ook `2 x 25 min` en `4 x 10 min`.
- Het hoofdscherm toont de helft, een scorebord met `Thuis` en `Uit`, wedstrijdklok, time-outs en wissels (`Thuis-Uit`).
- Het einde van een periode trilt op het horloge en start daarna een oplopende extra-tijdtimer naast `0:00`.
- Bij de eerste start van de wedstrijd begint de app automatisch een Garmin FIT-activiteit `Korf Ref` met GPS-opname. Hartslag, route, calorieen en ondersteunde trainings-/herstelstatistieken komen daarna in Garmin Connect terecht zoals bij een normale sportactiviteit.
- De activiteit blijft opnemen tijdens pauzes en extra tijd, zodat je hele loopinspanning als scheidsrechter in een sessie staat.

### Toestandsmodel

Het toestandsmodel maakt onderscheid tussen het resetten van de huidige periode,
doorgaan naar een volgende periode en het afronden van de wedstrijd.

```mermaid
stateDiagram-v2
    [*] --> Klaar

    Klaar --> Lopend: START
    Lopend --> Gepauzeerd: START
    Gepauzeerd --> Lopend: START
    Lopend --> ExtraTijd: wedstrijdklok bereikt 0:00

    ExtraTijd --> TussenPerioden: START vasthouden<br/>nog een periode beschikbaar
    TussenPerioden --> Lopend: START
    ExtraTijd --> Afgelopen: START vasthouden<br/>laatste periode

    Lopend --> Klaar: huidige periode resetten
    Gepauzeerd --> Klaar: huidige periode resetten

    Klaar --> Klaar: nieuwe wedstrijd
    Lopend --> Klaar: nieuwe wedstrijd
    Gepauzeerd --> Klaar: nieuwe wedstrijd
    ExtraTijd --> Klaar: nieuwe wedstrijd
    TussenPerioden --> Klaar: nieuwe wedstrijd
    Afgelopen --> Klaar: nieuwe wedstrijd

    note right of Lopend
        FIT-opname loopt door tijdens
        spelen, pauzes en extra tijd.
    end note
```

## Bediening

- `START/STOP`: start of pauzeer de wedstrijdklok.
- Houd `START/STOP` voor het einde van een periode ingedrukt: reset de huidige periodeklok en de pauzetimer.
- Na het einde van een periode blijft de extra-tijdtimer lopen. Houd daarna `START/STOP` ingedrukt om de volgende periode klaar te zetten of, na de laatste periode, de wedstrijd af te ronden.
- Als de wedstrijd eenmaal gestart is, toont een pauze een oplopende pauzetimer. Die verdwijnt zodra de wedstrijdklok weer loopt.
- Time-outs zijn gemaximeerd op 2 per team; wissels op 8 per team.
- `DOWN`: doelpunt voor `Thuis`.
- Druk `DOWN` tweemaal: het laatst ingevoerde thuisdoelpunt corrigeren met `-1`.
- `BACK/LAP`: doelpunt voor `Uit`.
- Druk `BACK/LAP` tweemaal: het laatst ingevoerde uitdoelpunt corrigeren met `-1`.
- Houd `UP/MENU` ingedrukt: acties voor time-outs, wissels, instellingen, nieuwe wedstrijd en afsluiten. Starten, pauzeren en resetten doe je vanaf het hoofdscherm met `START/STOP`.
- In het menu `Activiteit` kun je de huidige FIT-opname handmatig opslaan of weggooien. `Nieuwe wedstrijd` en `Afsluiten` slaan een lopende opname automatisch op.
- Voor de wedstrijd staat `Instellingen` bovenaan het menu; tijdens de wedstrijd staan `Time-outs` en `Wissels` bovenaan.
- In de menu's voor time-outs en wissels kun je per team `+1` en `-1` kiezen.

## Bouwen

Genereer eenmalig een lokale Garmin-ontwikkelaarsleutel:

```sh
openssl genrsa -out .developer_key.pem 4096
openssl pkcs8 -topk8 -inform PEM -outform DER -in .developer_key.pem -out .developer_key.der -nocrypt
```

Bouw voor Fenix 6s:

```sh
monkeyc -d fenix6s -f monkey.jungle -o bin/KorfRef.prg -y .developer_key.der
```

De manifest ondersteunt daarnaast geselecteerde Fenix 6-, Fenix 7- en
Forerunner 255-modellen. Bouw alle gedeclareerde targets lokaal met:

```sh
for device in fenix6 fenix6s fenix6xpro fenix7s fenix7 fenix7x fenix7spro fenix7pro fenix7xpro fr255; do
    monkeyc -d "$device" -f monkey.jungle -o "bin/KorfRef-$device.prg" -y .developer_key.der
done
```

Start in de Connect IQ-simulator nadat de simulator geopend is:

```sh
monkeydo bin/KorfRef.prg fenix6s
```

Voer regressietests alleen uit wanneer dat expliciet gevraagd wordt. Bouw dan
eerst de test-PRG met `-t` en draai de wrapper op die testbuild:

```sh
monkeyc -d fenix6s -f monkey.jungle -o bin/KorfRef-test.prg -y .developer_key.der -t
scripts/run-regression-tests.sh bin/KorfRef-test.prg fenix6s
```

Deze wrapper bestaat omdat Garmin SDK 8.2.3 een schone Monkey C-testsamenvatting
kan tonen, bijvoorbeeld `PASSED (passed=45, failed=0, errors=0)`, en toch kan
afsluiten met code 1. Het script behoudt echte testfouten, maar behandelt een
schone geprinte `PASSED`-samenvatting als succes zodat CI- en lokale controles
niet falen door deze bug in de Garmin-runner.

## GUI-regressietest

Op macOS kan de app end-to-end in de echte Connect IQ-simulator worden getest.
De test bouwt via `monkey-e2e.jungle` een aparte GUI-test-PRG met perioden van
zes seconden en een tijdelijke ontwikkelaarssleutel. De normale appbuild blijft
de ingestelde wedstrijdduur gebruiken. De test start de simulator, bedient de
knoppen aan de hand van Garmins device-metadata en controleert tekst en zichtbare
toestandswijzigingen via schermafbeeldingen. Tekstherkenning gebruikt het in
macOS ingebouwde Vision-framework.

Eenmalig moeten Accessibility en Screen Recording voor de gebruikte terminal
zijn toegestaan in macOS System Settings. Verder zijn `jq` en ImageMagick
(`magick`) nodig naast de Connect IQ SDK.

```sh
scripts/run-gui-tests.sh
```

De flow controleert doelpunten en dubbele-drukcorrecties, undo, starten,
pauzeren, hervatten en resetten, periode-einde en wedstrijdafsluiting, beide
teams en limieten voor time-outs en wissels, alle presets, nieuwe wedstrijd,
activiteitstatus, opslaan en weggooien, menu-inhoud en afsluiten. Iedere stap
controleert ook op een simulatorcrash. Schermafbeeldingen, herkende tekst,
simulatoruitvoer en de gebruikte PRG komen in `gui-test-artifacts/`. Een ander
ondersteund device uit `manifest.xml` kan als argument worden meegegeven:

```sh
scripts/run-gui-tests.sh fenix6s
```

Deze GUI-test vult de Monkey C-unit-tests aan, maar vervangt fysieke-watchtests
niet: een echt horloge kan raw key-events en `BehaviorDelegate`-callbacks in een
andere volgorde afleveren dan de simulator.

Voor sideload-testen op het horloge bouw je de `.prg`, sluit je het horloge via
USB aan en kopieer je de `.prg` naar de map `GARMIN/APPS` op het horloge.
