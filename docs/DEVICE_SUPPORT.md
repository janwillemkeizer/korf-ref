# Garmin device support

Korf Ref targets round, five-button watches. The scoreboard uses a 240 x 240
reference grid and scales coordinates using the shortest display side. Native
Garmin menus and device fonts handle device-specific menu and text sizing.

Garmin documents substantial variation in screen size, technology, memory and
API level across products. The supported target list is therefore explicit in
`manifest.xml`, as recommended by the [Connect IQ publishing guide](https://developer.garmin.com/connect-iq/core-topics/publishing-to-the-store/).

## Declared and build-verified targets

| Product ID | Family | Display | Notes |
|---|---|---:|---|
| `fenix6s` | Fenix 6S | 240 x 240 | Primary physical-watch and GUI-regression target |
| `fenix6` | Fenix 6 | 260 x 260 | Scaled MIP layout |
| `fenix6xpro` | Fenix 6X Pro | 280 x 280 | Scaled MIP layout |
| `fenix7s`, `fenix7spro` | Fenix 7S | 240 x 240 | Same reference size, newer API |
| `fenix7`, `fenix7pro` | Fenix 7 | 260 x 260 | Touch-capable, still supports the five-button behavior mappings |
| `fenix7x`, `fenix7xpro` | Fenix 7X | 280 x 280 | Scaled MIP layout |
| `fr255` | Forerunner 255 | 260 x 260 | Five-button round MIP target |

Garmin lists the Fenix 7 at 260 x 260 with enter, up, menu, down and escape
buttons in its [device reference](https://developer.garmin.com/connect-iq/device-reference/fenix7/).

## Prepared but not yet declared

Fenix 8 AMOLED/Solar, epix, and AMOLED Forerunners require device packages and
visual validation at 390-454 px before declaration. Garmin's current
[compatible-device matrix](https://developer.garmin.com/connect-iq/compatible-devices/)
shows that newer watches span 240 x 240 MIP through 454 x 454 AMOLED displays.
The coordinate scaler is ready for those sizes, but font density, burn-in
behavior, touch input and activity APIs still need simulator and physical-watch
verification.

## Adding another target

1. Install its device package through the Connect IQ SDK Manager.
2. Confirm it has suitable START, MENU, DOWN and BACK behaviors.
3. Add its product ID to `manifest.xml`.
4. Build the normal PRG with `monkeyc -d <product-id>`.
5. Inspect initial, running, paused, extra-time and native-menu screens.
6. Run the GUI regression if the simulator metadata exposes compatible keys.
7. Validate duplicate callback ordering and held-button behavior on hardware.

Garmin's [build-configuration guidance](https://developer.garmin.com/connect-iq/core-topics/build-configuration/)
supports per-device or screen-family resource overrides when scaling alone is
not sufficient.
