# Korf Ref

Garmin Connect IQ-horlogeapp voor het fluiten van een korfbalwedstrijd op een Fenix 6s.

## Wedstrijdverloop

- Standaardinstelling is `2 x 30 min`.
- Het instellingenmenu bevat ook `2 x 25 min` en `4 x 10 min`.
- Het hoofdscherm toont de helft, een scorebord met `Thuis` en `Uit`, wedstrijdklok, time-outs en wissels (`Thuis-Uit`).
- Het einde van een periode trilt op het horloge en start daarna een oplopende extra-tijdtimer naast `0:00`.
- Bij de eerste start van de wedstrijd begint de app automatisch een Garmin FIT-activiteit `Korf Ref` met GPS-opname. Hartslag, route, calorieen en ondersteunde trainings-/herstelstatistieken komen daarna in Garmin Connect terecht zoals bij een normale sportactiviteit.
- De activiteit blijft opnemen tijdens pauzes en extra tijd, zodat je hele loopinspanning als scheidsrechter in een sessie staat.

## Bediening

- `START/STOP`: start of pauzeer de wedstrijdklok.
- Houd `START/STOP` ingedrukt: reset de huidige periodeklok en de pauzetimer.
- Na het einde van een periode blijft de extra-tijdtimer lopen totdat je de klok reset met `START/STOP` ingedrukt houden.
- Als de wedstrijd eenmaal gestart is, toont een pauze een oplopende pauzetimer. Die verdwijnt zodra de wedstrijdklok weer loopt.
- Time-outs zijn gemaximeerd op 2 per team; wissels op 8 per team.
- `DOWN`: doelpunt voor `Thuis`.
- Houd `DOWN` ingedrukt: doelpunt voor `Thuis` terugzetten met `-1`.
- `BACK/LAP`: doelpunt voor `Uit`.
- Houd `BACK/LAP` ingedrukt: doelpunt voor `Uit` terugzetten met `-1`.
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

Voor sideload-testen op het horloge bouw je de `.prg`, sluit je het horloge via
USB aan en kopieer je de `.prg` naar de map `GARMIN/APPS` op het horloge.
