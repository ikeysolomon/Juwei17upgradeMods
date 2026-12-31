[![Build ESP32 firmware](https://github.com/ikeysolomon/Juwei17upgradeMods/actions/workflows/build-esp32.yml/badge.svg?branch=main)](https://github.com/ikeysolomon/Juwei17upgradeMods/actions/workflows/build-esp32.yml)

This repository documents a modified JUWEI17 v1 mount running OnStepX 10.28x. It contains the customised firmware, hardware modification details, wiring references, build and upload tools, and commissioning procedures used for this upgrade.

The documented modifications include TMC2209 UART control, FRAM-based settings storage, 400-step motors, shorter drive belts and a lower-profile RA brake.

The guide is based on my working, physically modified mount. Photographs, firmware configuration and supporting references document my installation, with uncertain or unverified hardware connections identified separately. The firmware source is based on upstream OnStepX commit `65a751825677a03a0b12b15546780b614a206435`. The JUWEI17 ships with classic OnStep 4.24, not OnStepX. The OnStepX configuration here is my own port and doesn't reproduce the factory firmware's settings.

**Board compatibility:** these instructions apply to the original JUWEI17 v1 PCB, not the newer Triton Goto collaboration board.

> **Before moving the mount:** my setup uses `7184.222` steps per degree on both axes. Uploading firmware does not replace existing runtime settings. Follow the [FRAM procedure](#fram), restart the controller, and check the saved settings again before testing motion.

## Contents

**Overview**
- [Getting started](#getting-started)

**Hardware modifications** (power off)
- [Bill of materials (parts, harnesses and tools)](BOM.md)
- [JUWEI17 board modifications](#juwei17-board-modifications) / [Schematic guide](docs/juwei17-schematic.md)
- [TMC2209 hardware UART](#tmc2209-hardware-uart)
  - [Module pin cuts (both axes)](#module-pin-cuts-both-axes)
  - [Driver addresses and board revisions](#driver-addresses-and-board-revisions)
- [FRAM wiring](#fram-wiring)
- [400-step motors](#400-step-motors)
  - [Spliced motor wiring harness](#spliced-motor-wiring-harness)
- [Belt adjustment](#belt-adjustment)
- [Lower-profile 12 V RA brake](#lower-profile-12-v-ra-brake)
  - [Parts to order](#parts-to-order)
  - [Fitting the brake](#fitting-the-brake)
  - [Wiring the brake pigtail](#wiring-the-brake-pigtail)

**Firmware**
- [Differences from upstream OnStepX defaults](#differences-from-upstream-onstepx-defaults)
- [Build](#build)
  - [Using a CI-built image](#using-a-ci-built-image)
    - [Flashing with esptool (Linux and macOS)](#flashing-with-esptool-linux-and-macos)
  - [Building locally](#building-locally)
- [USB serial speeds](#usb-serial-speeds)
- [DIP-switch modes](#dip-switch-modes)
- [Flashing the JUWEI17 ESP32](#flashing-the-juwei17-esp32)
- [ESP12 / ESP-12F flashing references](#esp12--esp-12f-flashing-references)

**Commissioning**
- [FRAM settings](#fram)
  - [Set, restart, then verify](#set-restart-then-verify)
- [Checking UART communication](#checking-uart-communication)
- [Test unloaded axis movement](#test-unloaded-axis-movement)

**Results and reference**
- [Known issues and verification limits](knownissues.md)
- [Observed guiding](#observed-guiding)
- [Source layout](#source-layout)
- [Contributing](#contributing)
- [License and attribution](#license-and-attribution)

## Getting started

The guide follows the order of a real build: physical changes first, then firmware, then commissioning. Confirm your board revision and existing hardware first; not every JUWEI17 needs every modification, and the hardware items are independent of one another.

1. Review the [bill of materials](BOM.md), [board modifications](#juwei17-board-modifications) and [schematic guide](docs/juwei17-schematic.md).
2. With USB and 12 V disconnected, make the hardware changes that apply to you:
   - [TMC2209 drivers and UART wiring](#tmc2209-hardware-uart), including [pin cuts](#module-pin-cuts-both-axes) and [driver addresses](#driver-addresses-and-board-revisions).
   - [FRAM wiring](#fram-wiring).
   - [400-step motors and harnesses](#400-step-motors).
   - [Belts](#belt-adjustment).
   - [RA brake](#lower-profile-12-v-ra-brake).
3. Get the ESP32 firmware: download the [latest release image](#using-a-ci-built-image), which needs no compiler or libraries, or [build it locally](#building-locally).
4. [Flash the controller](#flashing-the-juwei17-esp32) using the documented [DIP-switch configuration](#dip-switch-modes).
5. Commission the mount in this order, without moving it until the last step:
   1. [Set, restart, then verify the FRAM settings](#set-restart-then-verify).
   2. [Verify two-way UART communication](#checking-uart-communication).
   3. [Test unloaded axis movement and direction](#test-unloaded-axis-movement).

## JUWEI17 board modifications

I had the UART and FRAM modifications on my JUWEI17 v1 done by a third party. The [wiring schematic](assets/juwei17-inferred-schematic.svg) reconstructs that work from the photos below. The [schematic guide](docs/juwei17-schematic.md) shows how the OnStepX pinmap, manufacturer documentation and other owners' reports help explain what the photos show, and which details still need a check on the board.

Figures A, B and C are the three panels of that wiring schematic: **A** is the electrical connections (ESP32 pins, shared UART bus and driver inputs), **B** is the driver-module wiring and solder bridges, and **C** is the FRAM and RTC wiring. The schematic guide's [figure key](docs/juwei17-schematic.md#reading-the-sheet) describes each in detail.

![JUWEI17 controller and driver wiring overview](assets/juwei17-board-overview.jpg)

*Overall view of the JUWEI17 board, ESP32 module, driver modules, and wiring modifications.*

![JUWEI17 wiring close-up](assets/juwei17-wiring-closeup.jpg)

*Controller wiring close-up. Figure C in the schematic uses this same orientation.*

![JUWEI17 driver wiring detail](assets/juwei17-driver-detail.jpg)

*ESP32/FRAM detail and nearby components. This and the wiring close-up above show the FRAM wiring.*

![BTT TMC2209 V1.3 with an apparent solder bridge between the RX and TX header pads](assets/juwei17-uart-solder-bridge.jpg)

*RX/TX solder detail of the unstrapped module, corresponding to the right-hand driver in the overview, with its lettering upside down. The green wire's solder joint appears to span the adjacent TX and RX pads. Figures A and B in the schematic show the interpreted connections.*

## TMC2209 hardware UART

The JUWEI17 pinmap selects `Serial1` at 115200 baud. In the ESP32 pinmap, GPIO 5 is UART TX and GPIO 23 is UART RX:

```cpp
#define SERIAL_TMC          Serial1
#define SERIAL_TMC_BAUD     115200
#define SERIAL_TMC_RX       23
#define SERIAL_TMC_TX       5
#define SERIAL_TMC_ADDRESS_MAP(axis) ((axis == 0) ? 0 : ((axis == 1) ? 1 : 3))
```

Both RA and DEC axes are configured for TMC2209 UART operation:

```cpp
#define AXIS1_DRIVER_MODEL       TMC2209
#define AXIS1_DRIVER_UART       ON
#define AXIS2_DRIVER_MODEL       TMC2209
#define AXIS2_DRIVER_UART       ON
```

UART lets OnStepX set the driver microsteps and run/hold current settings. The original drivers were V985 TMC2209 modules which are not UART enabled. These were replaced with 2x BigTreeTech (BTT) v1.3 TMC2209. Their supplied heatsinks were found to be too tall for the JUWEI17 cavity. Shorter [heatsinks](https://www.ebay.com.au/itm/184650895461) were needed. Check clearance, cooling, and the current setting for the stepper motor drivers you actually install.

**UART and VREF:** this build retains the default OnStepX legacy TMC2209 behavior: analogue current scaling is enabled, so VREF still influences the current set over UART. See [TMC2209 UART current and VREF](knownissues.md#tmc2209-uart-current-and-vref) for the upstream discussion, trade-offs and alternatives.

The TMC2209 UART interface is single-wire. Figure A shows the inferred connection: ESP32 RX goes directly to the shared `PDN_UART` line, and ESP32 TX joins it through a likely series resistor. Maintain a common signal ground and check the logic supply before connecting it to the ESP32. Do not connect ESP32 GPIO to the motor-supply rail.

**Driver-pad bridges:** the photos show apparent solder bridges between the pads marked `RX` and `TX` on each BTT module, with the green shared-bus wire attached at that joint. These are **module header markings**, not a direct short between ESP32 GPIO23 and GPIO5. On my board, the MS1-through-CLK header pins were cut on both modules, leaving those positions disconnected from the sockets. Check that no remaining pin stub contacts its socket and that ESP32 TX reaches the bus through the isolation resistor. The [schematic guide](docs/juwei17-schematic.md#a-and-b-shared-uart-and-driver-addresses) contains the detailed photo assessment and power-off checks.

**1 kΩ is the nominal isolation resistor value for this standard UART arrangement.** It lets the driver pull the shared line low to reply while ESP32 TX idles high. The resistor under this board's sleeve has not been measured. See the [schematic guide's references and module-specific checks](docs/juwei17-schematic.md#uart-resistor-corroboration) to check whether a module already provides suitable isolation before adding an external resistor.

### Module pin cuts (both axes)

As part of the UART modification on my board, the pins from **MS1 down to CLK, inclusive**, were cut on **both BTT TMC2209 V1.3 modules (RA and DEC)**. This is a group of **five consecutive pins on one side only: MS1, MS2, RX, TX, and CLK**. EN, STEP, and DIR on that same side were retained, as was the entire opposite row of motor-output and supply pins.

![BTT TMC2209 V1.3 pin-cut diagram: MS1, MS2, RX, TX and CLK were cut on both modules; all other header pins were retained](assets/juwei17-tmc2209-pin-cuts.svg)

*Label-side view, matching the supplied pin-label reference with EN at the upper left and DIR at the lower left. Red crosses identify the five header pins that were cut on each module; the PCB pads and tracks were left intact. Orient by the printed labels, not by the installed module's camera angle.*

![Installed TMC2209 module with shortened header pins, cropped from the supplied close-up](assets/juwei17-tmc2209-installed-cut-pins-closeup.jpg)

*Cropped from the supplied installed-module close-up to show the shortened header pins beside the heatsink and green UART wiring. Use the labeled diagram to identify the five cut positions; the pin labels are not readable in this oblique photo. The same cuts were made on both modules.*

**Likely purpose of the cuts:** The cuts were deliberate; their likely electrical purpose was to isolate the TMC2209 modules' UART and address connections from the original socket circuitry. With the RX and TX pads bridged as shown, cutting their header pins keeps the shared, single-wire UART bus off the socket traces, which could otherwise bypass the ESP32 TX isolation resistor or tie another GPIO to the bus. Cutting MS1 and MS2 takes the socket out of the address circuit but does not by itself set distinct addresses; the onboard pulls and DEC MS1-to-logic-supply strap set the intended [UART addresses](#driver-addresses-and-board-revisions): RA 0 and DEC 1. Cutting CLK keeps the external-clock input off the socket, while EN, STEP, and DIR stay connected because the ESP32 drives them through the socket. This rationale is inferred from the wiring and pin functions; the exact reason for the modification cannot be confirmed.

These cuts document this BTT V1.3 installation, not a general UART requirement. Before reproducing any cut, identify the pin and verify its electrical function and socket routing on your board using the [schematic guide's power-off checks](docs/juwei17-schematic.md#checks-on-your-board). Disconnect **USB and motor power** before removing or modifying either module. On an already-modified module, verify that each cut pin no longer reaches its socket contact, that no loose metal or unintended solder bridges adjacent pads, and that EN, STEP, DIR, and the opposite row remain intact.

### Replacement heatsink details

The linked eBay item **184650895461**, sold by **koktech**, was checked on **30 November 2026**. These details preserve what to search for if the listing disappears:

| Detail | Listing information |
| --- | --- |
| Size per heatsink | **8.8 x 8.8 x 5 mm** (length x width x height) |
| Material and finish | Silver-coloured aluminium, finned |
| Attachment | Advertised as self-adhesive |
| Pack quantity | 5 heatsinks |
| Brand / part number | Unbranded; no manufacturer part number supplied |

Search terms: **8.8 x 8.8 x 5 mm aluminium self-adhesive heatsink**. Check cooling and installed clearance, allowing for the adhesive thickness. Keep the conductive heatsink clear of pins and the enclosure.

### Driver addresses and board revisions

RA and DEC share the UART bus, so they need different addresses. The pinmap expects the following **states at the TMC2209 chip's address inputs**, not a particular jumper position:

| Axis | UART address | MS1 / AD0 | MS2 / AD1 |
| --- | --- | --- | --- |
| RA (axis 1) | 0 | LOW | LOW |
| DEC (axis 2) | 1 | HIGH | LOW |

The JUWEI17 pinmap sets both axes' M0/M1 control pins to `OFF`. Firmware cannot set these address inputs for you; the module/socket wiring must establish them.

- **Original V985 modules:** verify the pin labels, onboard pulls, and socket connections on your actual revision. This repository does not include a verified V985 schematic or jumper map.
- **BTT v1.3 replacements:** check the UART selection and MS1/MS2 connections before fitting the module. BTT's [TMC2209 documentation](https://global.bttwiki.com/TMC2209.html) is a useful reference for the UART header layout; confirm it on the module you have.
- **Other revisions:** establish the same chip-level address states from their own documentation. The photos here are not enough to identify which jumper or pad to change.

Disconnect USB and motor power before checking continuity or changing wiring. Confirm that no socket connection drives an address input against its strap, and that both modules' PDN_UART signals reach the shared bus. HIGH means the module's compatible logic supply, not 12 V. If you cannot confirm the connections, stop rather than guessing.

## FRAM wiring

This build uses MB85RC64 FRAM (`NV_MB85RC64`) to store runtime settings.

The [wiring close-up](assets/juwei17-wiring-closeup.jpg) and [ESP32/FRAM detail](assets/juwei17-driver-detail.jpg) show four wires to the ESP32-WROOM: black to GND (pad 1), red to 3.3 V (pad 2), brown to SDA/GPIO21 (pad 33), and yellow to SCL/GPIO22 (pad 36). The [FRAM wiring guide](docs/juwei17-schematic.md#c-fram-on-the-rtc-bus) records the photo-based assignments and checks.

The FRAM sits over the ESP32 shield under adhesive and shares the RTC's I²C bus. **Keep home sensing disabled on GPIO21/GPIO22 while they serve this bus.** Figure C and the wiring guide cover the concealed connections and component details. After flashing, the [FRAM settings procedure](#set-restart-then-verify) verifies that settings survive a restart.

## 400-step motors

The original 200-step motors were replaced with higher-quality Moons Industries NEMA17 motors providing 400 full steps per revolution (0.9° per step). Compared with the original 1.8° motors, this doubles the nominal positioning resolution. With the same gearing and microstep setting, each commanded increment covers half the angular distance, halving the maximum rounding error between a desired position and the nearest commanded position. This allows finer positioning corrections, but does not guarantee a corresponding reduction in actual tracking error, which also depends on motor accuracy, microstep behaviour and the mechanical drive.

The following motors were selected for the respective axes:

- **RA:** [MS17HA2P4150-M](https://www.moonsindustries.com/p/nema-17-high-precision-hybrid-stepper-motors/ms17ha2p4150-m-000004611110027530), the double-shaft version. The upper shaft engages the brake mounted above the motor.
- **DEC:** [MS17HA2P4150](https://www.moonsindustries.com/p/nema-17-high-precision-hybrid-stepper-motors/ms17ha2p4150-000004611110015918), the single-shaft version.

At 16 microsteps, that is 6400 commands per motor revolution. It is not the mount's steps-per-degree value: the belt gearing and harmonic drive also contribute.

```text
axis steps per degree = motor full steps per revolution * microsteps * gear reduction * harmonic-drive reduction / 360
```

For this drive train, both axes are configured at **7184.222 steps per degree**, with 16 microsteps, a 500 mA hold setting, and a 1200 mA run setting. Use the [FRAM settings table](#set-restart-then-verify) during commissioning to match the saved settings to this configuration; different gearing needs its own calculation and travel check.

### Spliced motor wiring harness

Custom harnesses were made by splicing the following two cable types together, giving a mating plug at each end: a **4-pin end for the JUWEI17 PCB** and a **6-pin end for the Moons motor**.

| Component | Identifying details |
| --- | --- |
| [Pololu JST PH-style cable from Core Electronics](https://core-electronics.com.au/jst-ph-cable-6-pin-female-female-10cm-pololu.html) | **POLOLU-5643**; 6-pin, female-female, **2 mm pitch**, **10 cm**, **24 AWG** |
| [4-pin JST XH extension cable from eBay](https://www.ebay.com.au/itm/156038771868?var=456663839836) | Item **156038771868**, variant **456663839836**; advertised as male-to-female, **XH2.54**, **300 mm**, **26 AWG** |

These details also provide search terms if the listings disappear. Connector descriptions can be confusing: the desired ends plug into the PCB and motor, but the Pololu lead is sold as **female-female** because of its contacts. Match the actual mating housing, pitch, and contacts rather than relying on a "male end" label alone.

On the **6-pin motor end**, I cut the **red and green wires**: the **second and fifth wires from left to right in the orientation used during assembly**. This leaves four connected conductors for the two motor windings while retaining the 6-position housing.

![Spliced JUWEI17-to-Moons motor wiring harnesses](assets/juwei17-moons-motor-harnesses.png)

*The completed harnesses, with the spliced sections insulated. The photo records this build; it is not a pin-numbered connector diagram.*

The left-to-right description is orientation-dependent, not a universal pin-numbering rule; viewing the connector from the opposite face reverses the apparent order. Wire colours can also differ between replacement cables. Before connecting a harness, disconnect USB and motor power, identify both motor coil pairs from the motor documentation and continuity measurements, and verify their connections to the PCB's motor outputs. Do not assume that matching wire colours establishes the correct winding connections. Insulate each splice and the unused cut wire ends separately, check for shorts, and provide strain relief.

## Belt adjustment

The original 118 mm belts were too slack for the available adjustment. Visible slack was present in the existing belts even when fully adjusted to the extent of the adjustment slots. This was a potential contributor to the backlash experienced by the existing unit. Shorter Gates 2GT belts (2 mm pitch, 10 mm wide) left room to tension them without keeping the motors at the ends of their slots. The lengths that worked for this mount were:

- DEC: 114 mm
- RA: 116 mm

Confirm belt routing, tooth profile, and tension after installation; avoid over-tensioning the belts or loading the motor bearings.

## Lower-profile 12 V RA brake

A square 42 mm, 12 V electromagnetic spring-applied, electrically released brake from [AliExpress](https://www.aliexpress.com/item/1005009190233217.html?spm=a2g0o.order_list.order_list_main.246.4f391802YLqfFH) fits the RA axis with a lower height profile. With this brake, the motor can be removed without stripping the whole mount; the original brake obstructed removal from the motor cavity.

### Parts to order

#### Brake

The linked AliExpress item **1005009190233217**, sold by **Shop1104805168 Store**, was checked on **30 November 2026**. Select the **12 V XM-42**, a metal-bodied square DC electromagnetic spring-applied, electrically released brake for 42 mm motors, advertised as a **static brake**.

| Detail | Seller's advertised information |
| --- | --- |
| Motor / face size | 42 mm square motor format (NEMA17-sized) |
| Mounting pattern | Drawing shows **31 x 31 mm** hole centres and **four 3.5 mm diameter** mounting holes |
| Axial size | Drawing indicates **22 mm**; confirm the complete installed height, including hub and mounting parts |
| Torque | **0.45 N m** |
| Voltage | **12 V** variant |
| Shaft fit | Check the supplied clamping insert against the motor shaft; a buyer reports that the insert needed fitting for a nominal 5 mm shaft |

Search terms: **XM-42 12 V 42 mm square electromagnetic spring-applied, electrically released brake, 31 mm mounting centres**. Before ordering, check the RA motor's rear shaft, the clamping insert, screw pattern and available clearance, and that the brake is rated for 12 V.

#### Connector pigtail

The XM-42 brake has two bare wires and no connector. To connect it to the JUWEI17 brake port, use an **XH2.54-2P male, single-ended 10 cm pigtail**: two pins at **2.54 mm pitch**, with bare wires at the other end.

Before ordering, compare the pigtail's housing, pitch and pin count with the old brake's plug, which must mate fully in the board's female brake port. "Male" and "female" labels vary between sellers, so match the housing rather than the label.

**Listing reference:** the eBay listing "XH2.54mm Female Male Single End Electronics Wire Connector Plug Cable 2-12 Pole" from **HomeDIYer-Fastener US** is one source for this part. The selected variant is **XH2.54-2P Male, 10 cm** (red and black wires); the listing price range was USD 5.15-39.38 depending on variant. Search terms: **XH2.54 2P male single end 10cm**.

<p align="center"><img src="assets/xh254-2p-male-pigtail-cropped.png" alt="XH2.54-2P male 10 cm single-ended pigtail from the eBay listing" width="400"></p>

### Fitting the brake

The brake is spring-applied and electrically released. It uses a foam disc sandwiched between two compression plates. With **power off**, the spring mechanism clamps the plates against the foam, holding the motor shaft in place. Applying **12 V** energises the electromagnet, separating the plates and allowing the foam and shaft to rotate freely.

A hole cut to fit the nut in the centre of the foam couples the disc to the nut, which is secured to the motor shaft by a grub screw. **Do not overtighten the grub screw:** excessive tightening can twist the nut out of alignment and prevent it from lying flat. Inspect both faces of the nut and fit it with the **flattest face down, sitting flush against the motor face**.

A nut that does not sit flat can make the foam wobble as it rotates. This uneven rotation, or the foam rubbing against the sides of the brake, can cause repeating tracking errors or motor vibration. Check that the nut sits squarely and the foam has clearance throughout a full revolution when the brake is released.

![RA brake diagram showing power-off clamping, powered release, and correct nut orientation](assets/juwei17-ra-brake-operation.svg)

*Conceptual side sections, not to scale. The centre detail shows the nut and grub screw; inspect the actual assembly for fit and clearance.*

### Wiring the brake pigtail

1. Before cutting anything, check that the pigtail's plug mates fully in the board's brake port.
2. Cut the pigtail's bare end to length and strip it and the brake's two leads. There is no polarity: either brake wire can go to either pigtail wire. Join each pair with solder and heat-shrink or a suitable crimp splice, insulating each joint separately.
3. Provide strain relief, check for shorts, and confirm the supplied brake's 12 V rating before connecting it to the JUWEI17 brake output.

## Differences from upstream OnStepX defaults

This section compares this repository's OnStepX configuration with the defaults of upstream OnStepX commit `65a751825677a03a0b12b15546780b614a206435`. It does not describe the OnStep 4.24 firmware the JUWEI17 ships with; that is a different codebase with its own settings.

Besides the hardware settings described above (pinmap, TMC2209 UART, FRAM, DS3231, steps per degree, microsteps, currents, direction and decay mode), this configuration changes the following behaviour. The **Memory** settings save the runtime choice in FRAM, so after the first boot the saved value takes precedence over the compiled default.

| Setting | Upstream default | This repository | Effect |
| --- | --- | --- | --- |
| Manual guide rate at boot, [Guide.cpp](firmware/OnStepX/src/telescope/mount/guide/Guide.cpp) | `GR_20X` | `GR_1X` | Every boot starts the guide rate for ST4 and `:Me#`/`:Mw#`/`:Mn#`/`:Ms#` moves at 1x sidereal instead of 20x. This is a source edit, not a `Config.h` option, so an upstream merge would silently overwrite it. |
| `GUIDE_TIME_LIMIT` | `10` | `0` | No time cap on those guide moves. A move continues until a stop command arrives or the ST4 button is released. |
| `SLEW_RATE_BASE_DESIRED`, `SLEW_RATE_MEMORY` | `1.0`, `OFF` | `3.0`, `ON` | Desired slew rate is 3°/s, and runtime rate changes are remembered. |
| `STEP_WAVE_FORM` | `SQUARE` | `PULSE` | Shorter step pulses allow higher step rates. Upstream notes `SQUARE` has the best signal integrity. |
| `MOUNT_ENABLE_IN_STANDBY` | `OFF` | `ON` | Motor drivers stay enabled in standby. |
| `ST4_INTERFACE`, `ST4_HAND_CONTROL_FOCUSER` | `OFF`, `ON` | `ON`, `OFF` | The ST4 port is enabled, without the focuser button mode. |
| `STATUS_LED`, `STATUS_MOUNT_LED` | `OFF` | `ON` | Status and mount LEDs on GPIO25. |
| `SERIAL_RADIO` | `OFF` | `BLUETOOTH` | ESP32 Bluetooth serial is enabled. |
| `FEATURE1_PURPOSE`, `FEATURE1_PIN`, `FEATURE1_VALUE_DEFAULT` | `OFF` | `SWITCH`, `13`, `ON` | An auxiliary switch named `Feature1` drives GPIO13 HIGH at boot. What GPIO13 drives on this board is not verified; see the [schematic checks](docs/juwei17-schematic.md#checks-on-your-board). Set `FEATURE1_PURPOSE` to `OFF` if you don't use it. |

**Personal-use meridian-flip and pier-side settings (not a general JUWEI17 recommendation):** To match my last flashed setup and my individual Southern Hemisphere use requirement, `MFLIP_HOME_DEFAULT` is `VISIT`; home behavior and automatic flips are enabled and remembered (`MFLIP_HOME_MEMORY`, `MFLIP_AUTOMATIC_DEFAULT`, and `MFLIP_AUTOMATIC_MEMORY` are `ON`). Sync is allowed to change pier side (`PIER_SIDE_SYNC_CHANGE_SIDES` is `ON`), and the preferred side is `WEST` and remembered (`PIER_SIDE_PREFERRED_DEFAULT` is `WEST`; `PIER_SIDE_PREFERRED_MEMORY` is `ON`). These are my location- and workflow-specific choices, not defaults to copy blindly to another mount. Check the mount's limits, home-sensing setup, balance, and unattended-use requirements before adopting them. As with other runtime settings, verify the live values after flashing; firmware uploads do not by themselves guarantee that stored settings match the compiled configuration.

The only other source edits are the JUWEI17 pinmap ([Pins.Juwei17.h](firmware/OnStepX/src/pinmaps/Pins.Juwei17.h), registered in `Constants.h` and `Models.h`), hardware UART in [Extended.config.h](firmware/OnStepX/Extended.config.h), and the boot-UART startup marker in [OnStepX.ino](firmware/OnStepX/OnStepX.ino) used by the [emulator test](#flashing-with-esptool-linux-and-macos).

### Checking upstream divergence

With Git on `PATH` and network access, run from the repository root in PowerShell:

```powershell
.\scripts\report-onstepx-divergence.ps1
```

The report clones upstream into a temporary directory, compares the pinned commit with the actual vendored working files (including untracked files), and counts commits on upstream's default branch that are not in the pin. Diverged or rewound history is called out separately. It compares file contents, treating CRLF and LF as equivalent in files without NUL bytes; it does not check file permissions. It never merges or changes either source tree. Network or Git errors cause the command to fail instead of reporting an up-to-date result.

`INTENTIONAL` means the file and its current content match the reviewed JUWEI17 changes in [onstepx-divergence.json](scripts/onstepx-divergence.json). `REVIEW` identifies other differences, altered documented files, or missing documented changes; it does not mean they are necessarily mistakes. The three vendored documentation edits are currently unclassified. The fingerprints cover whole files, not individual hunks, so inspect the actual diff before accepting a change. After reviewing an intended modification, update its manifest entry and fingerprint (the report prints the current normalized SHA-256 for an altered documented file). When changing the pin, review all differences, update the manifest and this guide, and verify that the guide-rate and other custom behavior are still present.

## Build

**Firmware target: ESP32 mount controller.** Building and uploading this repository updates OnStepX on the ESP32 only; it does **not** update the separate ESP12 Wi-Fi module.

The [ESP32 build workflow](.github/workflows/build-esp32.yml) runs on every push and pull request, can also be started manually, and checks upstream divergence daily. A newer run on the same branch cancels an older one still in progress, so a push to a pull-request branch builds once rather than twice. External actions are pinned to verified commit SHAs. It runs the build-helper and checksum-verifier regression tests and compiles the actual JUWEI17 firmware on Windows with a pinned toolchain:

- Arduino CLI **1.3.1**.
- ESP32 core **2.0.17**, from `https://espressif.github.io/arduino-esp32/package_esp32_index.json`.
- **Rtc by Makuna 2.5.0**, for the DS3231 RTC.
- Howard Dutton's **TMC2209 fork**, pinned to commit [`61503030a4f5eaa21ba0bb8e76a66e63f821267f`](https://github.com/hjd1964/TMC2209/tree/61503030a4f5eaa21ba0bb8e76a66e63f821267f). The workflow verifies archive SHA-256 `87cc471d1fae00b0f195b6f11473cd3fec51fc137c6be789c2e2af04f439d383`. The registry's similarly named TMC2209 library is not a substitute for this legacy driver.

The Arduino data directory, which holds the installed ESP32 core and toolchains, is cached between runs. On a cache miss, the workflow prefetches the Windows `mkspiffs` 0.2.3 archive into Arduino's download cache using a fresh release URL to avoid stale redirects returning an error page. It verifies the SHA-256 from the ESP32 package index before installing the core; Arduino's own checksum verification remains enabled.

Successful builds save the images, with a `SHA256SUMS.txt` file, as the `juwei17-esp32-firmware` Actions artifact. Pushing a version tag such as `v1.1.0` also publishes the application, bootloader and partition-table images, with their `SHA256SUMS.txt`, as a [GitHub Release](https://github.com/ikeysolomon/Juwei17upgradeMods/releases) for that tag. You can also release without a tag push: open Actions → Build ESP32 firmware → Run workflow on `main` and enter a new version such as `v1.2.0`. CI also flashes each build into an emulated ESP32 with the [esptool command](#flashing-with-esptool-linux-and-macos) below and checks that the application starts; a release is published only if that passes. CI does not upload to a real controller or verify UART communication, FRAM settings, or motion.

The build workflow attests its three compiled images in GitHub and verifies pinned `mkspiffs` and TMC2209 archives. A daily upstream-divergence report is uploaded as a separate CI artifact.

### Using a CI-built image

If you don't want to install the libraries and compile, flash an image built by CI instead:

1. Open the [latest release](https://github.com/ikeysolomon/Juwei17upgradeMods/releases/latest) and download `OnStepX.ino.bin`, `OnStepX.ino.bootloader.bin`, `OnStepX.ino.partitions.bin` and `SHA256SUMS.txt` into a folder of their own, for example `C:\Firmware\juwei17-esp32-firmware`. Release downloads need no GitHub sign-in and do not expire. The images were compiled from the release's tagged commit. The upload helper in step 3 checks the downloads with [verify-firmware.ps1](scripts/verify-firmware.ps1) and refuses to flash if any check fails. To check them separately, run from the repository root:

   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\verify-firmware.ps1 -ImageDirectory "C:\Firmware\juwei17-esp32-firmware"
   ```

   It checks every file listed in `SHA256SUMS.txt` and requires exactly the three images to be listed, each once. It rejects malformed lines, paths outside the folder, and any other listed file. It prints `OK`, `MISMATCH`, `MISSING`, `NOT LISTED` or `UNEXPECTED` for each file and exits with code 1 if anything fails. On Linux, run `sha256sum -c SHA256SUMS.txt` in the folder instead; on macOS, `shasum -a 256 -c SHA256SUMS.txt`. Don't flash if any file fails.

   For a commit newer than the latest release, open [Actions → Build ESP32 firmware](https://github.com/ikeysolomon/Juwei17upgradeMods/actions/workflows/build-esp32.yml) instead, choose a successful run on `main`, and download the `juwei17-esp32-firmware` artifact. This route needs a GitHub sign-in, and artifacts expire after 90 days. Extract the zip into a folder of its own. Alongside the three images and `SHA256SUMS.txt` it also contains `.elf` and `.map` files, which the upload and checksum check ignore. The artifact's checksums detect a corrupted or mixed-up download, but because they come from the same zip they don't prove where it came from.
2. Install Arduino CLI and the ESP32 core only. The Rtc and TMC2209 libraries are needed only for compiling. The upload uses the core's `esptool` and its `boot_app0.bin`:

   ```powershell
   arduino-cli core update-index --additional-urls https://espressif.github.io/arduino-esp32/package_esp32_index.json
   arduino-cli core install esp32:esp32@2.0.17 --additional-urls https://espressif.github.io/arduino-esp32/package_esp32_index.json
   ```

   If the core install fails while downloading `mkspiffs`, see the workflow's prefetch step described above.
3. Follow [Flashing the JUWEI17 ESP32](#flashing-the-juwei17-esp32), using the `-ImageDirectory` command in step 5.

#### Flashing with esptool (Linux and macOS)

The helper script is Windows PowerShell. On Linux or macOS, skip Arduino CLI and flash the release images directly with Espressif's `esptool`. Follow the same [flashing procedure](#flashing-the-juwei17-esp32), but replace step 5 with the commands below. The DIP switches, power, and post-flash checks are unchanged.

1. Install esptool 4.14.0, the same version CI uses, and download the `boot_app0.bin` that ESP32 core 2.0.17 writes at `0xe000`. Run this in the folder with the release images:

   ```sh
   python3 -m pip install "esptool==4.14.0"
   curl -fLO https://raw.githubusercontent.com/espressif/arduino-esp32/2.0.17/tools/partitions/boot_app0.bin
   echo "f94c5d786a7a8fab06ac5d10e33bf37711a6697636dc037559ea19cc410a17f0  boot_app0.bin" | sha256sum -c -
   ```

   On macOS, replace `sha256sum -c -` with `shasum -a 256 -c -`. The check must print `boot_app0.bin: OK`; don't flash if it fails. `-f` makes `curl` fail on an HTTP error instead of saving the error page.
2. Find the board's port, usually `/dev/ttyUSB0` or `/dev/ttyACM0` on Linux and `/dev/cu.usbserial-*` or `/dev/cu.wchusbserial-*` on macOS. On Linux, your user may need to be in the `dialout` group. Then flash, replacing the port:

   ```sh
   python3 -m esptool --chip esp32 --port /dev/ttyUSB0 --baud 115200 \
     --before default_reset --after hard_reset write_flash -z \
     --flash_mode dio --flash_freq 80m --flash_size 4MB \
     0x1000 OnStepX.ino.bootloader.bin \
     0x8000 OnStepX.ino.partitions.bin \
     0xe000 boot_app0.bin \
     0x10000 OnStepX.ino.bin
   ```

   These offsets, flash settings and the 115200 baud rate match the upload that ESP32 core 2.0.17 runs for this build. The command writes the firmware only; like the helper, it leaves the FRAM settings untouched.

   CI runs this command against an emulated ESP32 (Espressif's QEMU) through [flash-emulator.sh](scripts/tests/flash-emulator.sh), with only the port changed. It checks that esptool verifies all four regions and that the first nonblank output after ROM entry is `MSG: OnStepX, application starting`. The JUWEI17 firmware emits this marker on the boot UART when it enters `setup()`, even with debug logging disabled. A ROM reset banner, unrelated output, or missing marker fails the test. This proves application entry, not completed initialization: the emulator has no Bluetooth controller, so the application stops when OnStepX starts Bluetooth; on a real board it continues.

### Building locally

For a matching local build, install the versions above (the workflow shows the exact installation commands). The helper looks for Arduino CLI in the usual Arduino IDE install location, then on `PATH`. Run it from the repository root:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\build-esp32.ps1
```

If the CLI is somewhere else, pass its path:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\build-esp32.ps1 -CliPath "C:\Tools\arduino-cli.exe"
```

By default, the helper uses the Arduino15 configuration directory. It does **not** search `%TEMP%` for configuration files. To use a specific Arduino CLI YAML file, pass `-ConfigFile`; this replaces the default `--config-dir` selection and is used for both compilation and upload:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\build-esp32.ps1 -CliPath "C:\Tools\arduino-cli.exe" -ConfigFile "C:\Tools\arduino-cli.yaml"
```

The helper builds [firmware/OnStepX](firmware/OnStepX) with the ESP32 `huge_app` partition layout and writes images to `build\esp32`. Use `-OutputDirectory` to change that location. Before compilation, it removes the existing application, bootloader and partition-table binaries from the selected output directory. It requires newly produced `OnStepX.ino.bin`, `OnStepX.ino.bootloader.bin` and `OnStepX.ino.partitions.bin` files before reporting success or uploading, and writes their checksums to `SHA256SUMS.txt` in the same folder. The additional `boot_app0.bin` used during upload is supplied by the installed ESP32 core, not generated by this build. Without `-UploadPort`, it only compiles. With `-ImageDirectory`, it skips compilation and uploads an existing image set, such as a [CI-built image](#using-a-ci-built-image), only if every image matches the folder's `SHA256SUMS.txt`. It never writes FRAM settings.

To check the helper without Arduino CLI or a connected mount, run the [regression tests](scripts/tests/build-esp32.Tests.ps1):

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\tests\build-esp32.Tests.ps1
```

These use a mock CLI to check configuration selection, upload arguments, and failure handling, including missing or stale application, bootloader and partition-table binaries. They also verify that a locked old binary, a file used as the output directory, or a directory occupying a binary path stops the helper before compilation or upload. They also check that a build writes `SHA256SUMS.txt`, and that `-ImageDirectory` uploads a complete, checksum-verified image set without compiling or changing it, and rejects an incomplete set, a missing `SHA256SUMS.txt` or a checksum mismatch before invoking the CLI. They do not validate the firmware or hardware.

The [checksum-verifier tests](scripts/tests/verify-firmware.Tests.ps1) cover matching, mismatched, missing, unlisted, duplicate, unexpected, malformed and path-traversal entries in `SHA256SUMS.txt`:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\tests\verify-firmware.Tests.ps1
```

When a release is published, CI also runs the verifier on the checksums it generates, before attaching them.

## USB serial speeds

The three USB serial speeds serve different purposes:

| Purpose | Baud rate | When to use it |
| --- | --- | --- |
| Normal OnStep commands | **9600** | Mount-control software or a serial terminal, with `DEBUG OFF` and normal run DIP settings. This is the default in this configuration. |
| ESP32 firmware upload | **115200** | Set automatically by the build/upload helper while the board is in ESP32 flashing mode. It is not the normal command-port speed. |
| Diagnostic logging | **230400** | Serial terminal capturing logs from a diagnostic build with `DEBUG` enabled. Do not use the same port for normal mount commands during diagnostics. |

A terminal set to the wrong speed can show garbled text or no readable response, making a working controller appear unresponsive. After uploading, return to normal run DIP settings and use **9600 baud** for commands with `DEBUG OFF`. If you change the configured command or debug baud rate, use that value instead.

The ESP32's **ROM boot messages also use 115200 baud**, independently of the OnStep command and diagnostic speeds. They can identify flash boot versus download mode; see [GPIO0 and switch-4 checks](docs/juwei17-schematic.md#gpio0-ra-direction-and-switch-4).

## DIP-switch modes

These settings describe my **JUWEI17 v1 board**, shown in the photos, not generic ESP32/ESP8266 settings or other board revisions. Orient the bank with the printed `ON` label above it and switches **1–6 left to right**. **ON is toward the printed `ON` label (up in these photos); OFF is away from it.**

| Mode | 1 | 2 | 3 | 4 | 5 | 6 |
| --- | --- | --- | --- | --- | --- | --- |
| **Normal run mode** (confirmed on my board) | ON | ON | ON | ON | OFF | OFF |
| **ESP32 flashing** (confirmed on my board) | ON | ON | ON | OFF | OFF | OFF |
| **ESP12 reference A (unverified)** | OFF | OFF | OFF | ON | ON | ON |
| **ESP12 reference B (unverified)** | OFF | OFF | ON | ON | ON | ON |

Only **switch 4** changes between normal run mode and ESP32 flashing. The two unverified ESP12 references differ only at **switch 3**; neither matches normal run mode. Do not select either configuration based solely on this guide. See the [ESP12 reference photos and qualifications](#esp12--esp-12f-flashing-references) below.

**GPIO0 has two roles:** the ESP32 samples it at reset to select normal flash boot (HIGH) or serial download (LOW); after startup, OnStepX uses it as the RA direction output. A LOW direction signal during operation does not itself select download mode. The photos confirm switch 4's positions, but **its electrical connection to GPIO0 is not verified**. Do not equate switch ON/OFF with GPIO HIGH/LOW. See the [source explanation and switch-4 verification procedure](docs/juwei17-schematic.md#gpio0-ra-direction-and-switch-4).

**After flashing either processor, power off, restore normal run mode (1–4 ON, 5–6 OFF), then power back on for operation.** Disconnect USB and the 12 V supply before changing DIP switches.

## Flashing the JUWEI17 ESP32

1. Connect the JUWEI17 board to the computer with a data-capable USB cable and identify its serial port in Device Manager.
2. Power off and disconnect **both USB and the 12 V supply** before changing the DIP switches. Set the switch block to the ESP32 flashing position shown below. Check that the board and switch labels match the photo.

   Set **1–3 ON and 4–6 OFF**, as confirmed on my board and shown in this photo. See the [mode table](#dip-switch-modes) for orientation. Espressif's [ESP32 boot-mode guide](https://docs.espressif.com/projects/esptool/en/latest/esp32/advanced-topics/boot-mode-selection.html) explains the chip-level requirement: GPIO0 must be low during reset to enter the serial bootloader. It does not define the JUWEI17 DIP mapping.

   ![ESP32 flashing mode: switches 1–3 ON, 4–6 OFF](assets/juwei17-v1-esp32-flash-123-on-456-off.jpg)

3. [Build the firmware](#building-locally), or download a [CI-built image](#using-a-ci-built-image).

4. With the DIP switches still in the flashing position, reconnect USB and the board's 12 V supply, then turn on its power switch before uploading. Leave both connected during the upload. The [OnStep Group flashing report](https://onstep.groups.io/g/main/message/58893) also describes using USB and 12 V power during flashing.

5. Build and upload with the same helper, replacing `COMx` with your board's port:

   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\build-esp32.ps1 -UploadPort "COMx"
   ```

   If you used `-CliPath`, `-ConfigFile`, or `-OutputDirectory` above, pass the same options here. For example:

   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\build-esp32.ps1 -CliPath "C:\Tools\arduino-cli.exe" -ConfigFile "C:\Tools\arduino-cli.yaml" -UploadPort "COMx"
   ```

   This recompiles before uploading, uses the selected CLI and configuration for both steps, and uploads at 115200 baud. A compile failure stops the upload; an upload failure is returned as a nonzero exit code.

   To flash a downloaded [CI-built image](#using-a-ci-built-image) instead, pass its folder with `-ImageDirectory`. The helper checks that the application, bootloader and partition-table images are all present and match the folder's `SHA256SUMS.txt`, then uploads them at 115200 baud without compiling or modifying them. If `SHA256SUMS.txt` is missing or any check fails, it stops without uploading:

   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\build-esp32.ps1 -ImageDirectory "C:\Firmware\juwei17-esp32-firmware" -UploadPort "COMx"
   ```

   `-ImageDirectory` requires `-UploadPort` and cannot be combined with `-OutputDirectory`. `-CliPath` and `-ConfigFile` work as above.

   On Linux or macOS, use the [esptool command](#flashing-with-esptool-linux-and-macos) instead.

6. Wait for the upload to finish successfully. Power off and disconnect USB and the 12 V supply. Return the DIP switches to **normal run mode: 1–4 ON, 5–6 OFF**, as shown below, then reconnect and power the board back on.

   ![Normal run mode: switches 1–4 ON, 5–6 OFF](assets/juwei17-v1-normal-run-1234-on-56-off.jpg)

7. Reconnect with your mount-control software and query `:GVN#`. A successful upload does not prove the application booted or that the saved settings are right. Continue with [commissioning](#commissioning) before moving the mount.

## ESP12 / ESP-12F flashing references

The **ESP12 is the separate Wi-Fi module**, with its own firmware. The ESP32 upload procedure above does not update it.

### Unverified ESP12 flashing references

The following photographs document two possible switch configurations found in the available references. Neither configuration has been electrically verified on this JUWEI17 v1 board, and this repository does not establish which configuration is required to enter ESP12 programming mode.

These photographs are provided for reference only. **Do not select either configuration based solely on this guide.**

### ESP12 reference A (unverified)

![ESP12 reference A (unverified): switches 1–3 OFF, 4–6 ON](assets/juwei17-v1-esp12-flash-potential-a-123-off-456-on.jpg)

*Reference A: 1–3 OFF, 4–6 ON.*

### ESP12 reference B (unverified)

![ESP12 reference B (unverified): switches 1–2 OFF, 3–6 ON](assets/juwei17-v1-esp12-flash-potential-b-12-off-3456-on.jpg)

*Reference B: 1–2 OFF, 3–6 ON.*

Espressif's [ESP8266 boot-mode guide](https://docs.espressif.com/projects/esptool/en/latest/esp8266/advanced-topics/boot-mode-selection.html) says GPIO0 must be low on reset for serial programming, with GPIO2 high and GPIO15 low; it does not define the JUWEI17 DIP mapping. The [OnStep Group report](https://onstep.groups.io/g/main/message/58893) also discusses ESP8266 flashing, but expresses uncertainty about a switch requirement.

**After ESP12 flashing, power off and disconnect USB and the 12 V supply, restore [normal run mode](#dip-switch-modes) (1–4 ON, 5–6 OFF), then reconnect and power back on.**

## Commissioning

Do these in order, with the mount unloaded. Each stage depends on the one before it: the UART checks need the saved settings in place, and motion tests need both.

<a id="fram"></a>
### FRAM settings

When runtime axis settings are enabled, the values saved in FRAM take precedence over [Config.h](firmware/OnStepX/Config.h). A firmware upload does not reset them.

Keep home sensing disabled on GPIO21/GPIO22 while they serve the FRAM's I²C bus (see [FRAM wiring](#fram-wiring)).

#### Set, restart, then verify

Use a mount-control application's raw OnStep command facility, or a serial terminal on the normal USB command port (9600 baud by default, with `DEBUG OFF`). Send one command at a time, including the final `#`. These commands and parameter numbers are for the 10.28x source in this repository.

**Order:** save settings → restart → verify persistence (steps 1–6). Then continue with the [UART checks](#checking-uart-communication) and the [unloaded motion test](#test-unloaded-axis-movement).

1. Stop tracking and slewing, unload the mount, and keep it stationary. Query `:GVN#` and confirm the expected firmware version. Record existing axis settings before changing them, especially direction and travel limits.
2. Send `:SXAC,0#` to enable runtime axis settings. Expect `1` for success; `0` is failure. Restart the controller and reconnect before proceeding, so any pending revert/default settings are handled during initialization. Keep the drivers powered whenever the controller starts.
3. Read all seven parameters in the table below for both axes **before writing anything**. Each read returns `value,min,max,type,name#`; compare the **first field** with the target and the **last field** with the expected name token in the table. These names are literal tokens such as `$8`, not English labels or command parameter numbers. **Stop without writing if any token differs, a read returns a bare `0`, or a response is missing.**
4. Write any values that differ, using `:SXA1,p,value#` for RA and `:SXA2,p,value#` for DEC. Each write must return `1`. For example, send `:SXA1,1,7184.222#` and `:SXA2,1,7184.222#` to set the axis scales. Use the same format for microsteps and currents in the table.

   Choose the write order from the old values: tracking microsteps must stay at least as large as goto microsteps, and hold current must not exceed run current. Lower goto microsteps before lowering tracking microsteps if needed. Lower hold current before lowering run current, or raise run current before raising hold current. Do not continue past a rejected write.

| Parameter `p` | Setting | Target for both axes | Expected name token | RA read | DEC read |
| --- | --- | --- | --- | --- | --- |
| 1 | Steps per degree | 7184.222 | `$1` | `:GXA1,1#` | `:GXA2,1#` |
| 4 | Motor direction reversed | 1 | `$7` | `:GXA1,4#` | `:GXA2,4#` |
| 5 | Tracking microsteps | 16 | `$8` | `:GXA1,5#` | `:GXA2,5#` |
| 6 | Goto microsteps | 16 | `$9` | `:GXA1,6#` | `:GXA2,6#` |
| 7 | Hold current setting (mA) | 500 | `$12` | `:GXA1,7#` | `:GXA2,7#` |
| 8 | Run current setting (mA) | 1200 | `$13` | `:GXA1,8#` | `:GXA2,8#` |
| 9 | Goto current setting (mA) | 1200 | `$14` | `:GXA1,9#` | `:GXA2,9#` |

`OFF` goto overrides in Config.h resolve to the tracking microsteps and run current when defaults are loaded. Existing FRAM overrides do not automatically follow a later change to those values, so check the goto parameters explicitly.

5. Read all fourteen values back while still stationary. This confirms what was saved, **not what is currently active**. These parameters take effect at startup, not when the write command returns.
6. Allow the FRAM writes to finish, then power-cycle the controller and reconnect. Query `:GVN#` again and repeat every read in the table. Check that the values survived the restart. If they did not, investigate FRAM and runtime-settings selection before moving anything.

If an axis read still returns a bare `0` after the first restart, check for disabled runtime settings or a pending axis revert. `:SXA1,R#` / `:SXA2,R#` reset an axis to compiled defaults on the **next boot**, including its direction, limits, and driver settings. Use them only when you intend that full reset, then restart and repeat the checks. A whole-device `NV_WIPE` is not needed for this procedure.

### Checking UART communication

Complete [Set, restart, then verify](#set-restart-then-verify) first, so the axis settings are saved and persistent. Do not test motion until these checks pass.

1. Keep the mount unloaded and stationary, with the drivers powered.
2. For a diagnostic build, set `DEBUG` to `VERBOSE` in [Extended.config.h](firmware/OnStepX/Extended.config.h) and add `#define MOTOR_DRIVER_DETECT`. Capture the startup log on USB at `SERIAL_DEBUG_BAUD` (230400 in this source); do not use that port for normal mount commands while debugging.
3. Check the startup messages for **both axes**: RX 23, TX 5, 115200 baud, 16 microsteps, and the intended hold/run/goto settings. Treat missing-driver errors as a failure.
4. A startup log or moving motor is not proof of two-way UART communication. The legacy driver can fall back to one-way operation. For a positive check, use a UART diagnostic or logic analyser to confirm valid TMC2209 register replies for address 0 and address 1 independently. Read IOIN to identify each TMC2209, check CHOPCONF for the programmed microsteps, and confirm IFCNT increments after a register write (the 8-bit counter wraps). Controller TX echo alone is not a driver reply. OnStep's `:GXA...#` commands in the FRAM procedure read stored settings, not these driver registers.
5. Return `DEBUG` to `OFF`, remove the diagnostic define, rebuild/upload, and repeat the post-restart settings checks before normal use.

<a id="test-unloaded-axis-movement"></a>
### Test unloaded axis movement

With settings persistence and two-way UART communication verified, test a small, low-speed movement on each unloaded axis, checking direction and measured travel. Stop if either is wrong; do not try to compensate by changing the steps-per-degree value blindly.

## Observed guiding

For payload context, my rig is an Askar 65PHQ with a ZWO ASI585MC Pro, ASIAIR, Askar OAG with an ASI290MM Mini guide camera, and a ZWO EAF. I don't use a counterweight.

Before the modifications guiding was roughly averaging 0.9 arcsec RMS (about +/-0.4 arcsec spread). After the modifications it averages 0.6 arcsec RMS (+/-0.3 arcsec spread). These are informal observations, not a controlled comparison. I didn't record conditions or measurement details, so treat them as my experience with this setup rather than a promised improvement. However, I can distinctly say that the average guiding has improved and the standard deviation of min/max guide error I am seeing has tightened.

## Source layout

- `firmware/OnStepX/` - complete customized OnStepX source, including the JUWEI17 `Config.h`, `Extended.config.h`, and `Pins.Juwei17.h` pinmap.
- `firmware/OnStepX/LICENSE` - upstream OnStepX GPL license.
- [scripts/build-esp32.ps1](scripts/build-esp32.ps1) - ESP32 build helper, with optional upload using the same CLI and configuration, or checksum-verified upload of a CI-built image with `-ImageDirectory`.
- [scripts/verify-firmware.ps1](scripts/verify-firmware.ps1) - checks release or artifact images against `SHA256SUMS.txt`; also run by `build-esp32.ps1 -ImageDirectory` before uploading.
- [scripts/tests/](scripts/tests) - regression tests for both scripts, run by CI under Windows PowerShell 5.1 and PowerShell 7, and the emulated-ESP32 flash test.
- `assets/` - my JUWEI17 board and flashing photos, plus the diagrams referenced in this guide.

## Contributing

Contributions are welcome and appreciated, from documentation corrections and wiring clarifications to firmware and build improvements.

Open an issue to report a problem or suggest an improvement, or submit a pull request with your changes. For hardware or firmware reports, please include your board revision, firmware version or commit, and what you observed. If a hardware change hasn't been tested on a physical mount, please say so.

## License and attribution

The OnStepX firmware is licensed under GNU GPL version 3 or later; see [`LICENSE`](LICENSE) and `firmware/OnStepX/LICENSE`. OnStepX is by Howard Dutton. The JUWEI17 configuration and board-specific changes are identified in the firmware source. The repository source contains no firmware image. Release and Actions images are compiled by CI from the source at their tag or commit, which remains available here. The repository does not claim that any particular image is installed on the mount.
