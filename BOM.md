# JUWEI17 v1 upgrade bill of materials

Quantities cover one mount with both RA (right ascension) and DEC (declination) upgraded. This is a shopping and workshop checklist for the **original JUWEI17 v1 PCB**, not the later Triton Goto board or a component list for rebuilding the factory PCB. Buy only the parts for the modifications you are doing. Supplier references identify the parts documented in this build; check fit and availability before ordering.

## Controller, drivers and FRAM

| Qty | Part | Specification and sourcing |
| --- | --- | --- |
| 1 | JUWEI17 v1 mount and controller PCB | Reuse the original mount, ESP32-WROOM-32 controller, driver sockets, motor and brake ports, USB port and DIP-switch bank. The separate ESP12 Wi-Fi module stays in place and is not updated by this firmware. |
| 1 each | DS3231 RTC and its backup cell | Reuse the existing clock and cell. Verify the fitted cell type and polarity if replacing it; the exact cell model is not documented. |
| 2 | BIGTREETECH TMC2209 V1.3 driver modules | One per axis, replacing the original V985 modules. See the [UART wiring and pin-cut notes](README.md#tmc2209-hardware-uart). |
| 2 | Low-profile self-adhesive aluminium heatsinks | **8.8 × 8.8 × 5 mm** each; [eBay item 184650895461](https://www.ebay.com.au/itm/184650895461) (`koktech`, listed as a pack of five). The taller heatsinks supplied with the drivers did not fit. Check installed clearance, including the adhesive. |
| 1, if needed | UART TX series isolation resistor | **1 kΩ nominal** for the shared UART circuit, not a measurement of the sleeved part on this board. Check the actual TX path and any onboard isolation before adding an external resistor. See the [resistor checks](docs/juwei17-schematic.md#uart-resistor-corroboration). |
| 1 | MB85RC64 I²C FRAM IC | 64 kbit (8 KiB), operated at 3.3 V; this firmware expects 7-bit address `0x50`. The build uses an eight-lead IC mounted above the ESP32 shield, not a specified breakout board. Check the exact package and pinout when sourcing it. |
| As needed | FRAM insulation and mounting adhesive | Electrically insulate the IC and its joints from the conductive ESP32 shield and secure the assembly. The original adhesive type is not documented. |
| Verify first | I²C pull-ups and possible FRAM bypass capacitor | The photos suggest `472` (4.7 kΩ) parts near the RTC and a capacitor-like part at the FRAM. Their connections, and the possible capacitor's value, are not confirmed. Check the existing [FRAM/RTC bus](docs/juwei17-schematic.md#c-fram-on-the-rtc-bus) before ordering or adding parts. |

## Motors, belts and RA brake

| Qty | Part | Specification and sourcing |
| --- | --- | --- |
| 1 | RA stepper motor | MOONS’ [MS17HA2P4150-M](https://www.moonsindustries.com/p/nema-17-high-precision-hybrid-stepper-motors/ms17ha2p4150-m-000004611110027530); NEMA17, 400 full steps/rev (0.9°), **double shaft** for the RA brake. |
| 1 | DEC stepper motor | MOONS’ [MS17HA2P4150](https://www.moonsindustries.com/p/nema-17-high-precision-hybrid-stepper-motors/ms17ha2p4150-000004611110015918); NEMA17, 400 full steps/rev (0.9°), **single shaft**. |
| 1 | RA timing belt | Gates 2GT, **116 mm** long, **2 mm pitch**, **10 mm wide**. |
| 1 | DEC timing belt | Gates 2GT, **114 mm** long, **2 mm pitch**, **10 mm wide**. |
| 1 | Lower-profile RA brake | **XM-42, 12 V DC**, spring-applied and electrically released; [AliExpress item 1005009190233217](https://www.aliexpress.com/item/1005009190233217), Shop1104805168 Store. Seller lists a 42 mm square body, 31 × 31 mm mounting centres, four Ø3.5 mm clearance holes, 22 mm axial dimension and 0.45 N·m static torque. Check total installed height and insert fit on the RA motor shaft. |
| 1 set | RA brake internals and shaft fitting | Check the brake assembly for the foam friction disc, two compression plates, shaft insert/nut and grub screw. See the [fitting diagram](assets/juwei17-ra-brake-operation.svg); individual replacement part numbers are not documented. |
| 1 set | Existing pulleys and mounting hardware | Reuse the pulleys and suitable motor and brake mounting hardware. Check fastener thread, length and clearance before buying replacements; the brake drawing's hole diameter does not specify a screw thread. |

The belt lengths worked on the documented mount in place of the original 118 mm belts. Check adjustment travel and tension on yours. See [motor selection](README.md#400-step-motors), [belt adjustment](README.md#belt-adjustment) and [brake fitting](README.md#fitting-the-brake).

## Wiring harnesses and consumables

| Qty for the full build | Item | Specification and sourcing |
| --- | --- | --- |
| 2 finished harnesses | JUWEI17 PCB to MOONS motor | One each for RA and DEC. Each harness needs one mating **4-position PCB end**, one mating **6-position motor end**, and four connected conductors for the two windings. |
| 2 usable motor ends | Pololu **POLOLU-5643** donor cable | [Core Electronics](https://core-electronics.com.au/jst-ph-cable-6-pin-female-female-10cm-pololu.html); JST PH-style, 6-position female–female, **2 mm pitch**, **10 cm**, **24 AWG**. One donor can supply both ends if both cut leads reach their splices; otherwise order one donor per axis. |
| 2 donor cables | 4-position JST XH-style extension | [eBay item 156038771868, variant 456663839836](https://www.ebay.com.au/itm/156038771868?var=456663839836); advertised as male-to-female **XH2.54**, **300 mm**, **26 AWG**. Use the end that mates with the PCB, one per axis. |
| 1 | RA brake-to-board pigtail | **XH2.54-2P Male, 10 cm**, single-ended, with two bare wires for the brake leads. Search for the eBay HomeDIYer-Fastener US listing “XH2.54mm Female Male Single End Electronics Wire Connector Plug Cable 2-12 Pole”; select the 2P male variant and compare the [pigtail photo](assets/xh254-2p-male-pigtail-cropped.png) with the old plug. |
| 8 motor joints + 2 brake joints | Splice materials | Solder and small heat-shrink, or crimp splices sized for the actual conductors. Insulate each joint and each unused cut wire end separately. Allow extra sleeving or heat-shrink for the resistor and for bundling. |
| Cut to fit | UART and DEC address wiring | Fine insulated hookup wire for the shared `PDN_UART` bus (green in the photos), the direct ESP32 RX leg and the TX leg through the isolation resistor; one short DEC MS1-to-logic-supply strap. Solder for the module pad joints. Match the [schematic](docs/juwei17-schematic.md#a-and-b-shared-uart-and-driver-addresses); wire gauge and lengths are not documented. |
| 4 leads, cut to fit | FRAM power and I²C wiring | Fine insulated hookup wire: red 3.3 V, black ground, brown SDA/GPIO21 and yellow SCL/GPIO22 in the photographed build. Allow for local address/WP ties at the FRAM as needed; check its actual package and connections. |
| As needed | Strain relief and identification | Small ties or loom restraints, insulating sleeving and RA/DEC labels. Leave slack for service and keep harnesses clear of belts and the brake. |

**Check the plugs before cutting.** Match the mating housing, contacts, keying and pitch, not just a seller's “male” or “female” description. The two unused positions on the 6-position motor end stay in the housing; the documented donor cable's colours and left-to-right order are not a universal pinout. Identify both winding pairs and check their routing to the board outputs with a meter. The [harness guide and photo](README.md#spliced-motor-wiring-harness) and [brake pigtail instructions](README.md#wiring-the-brake-pigtail) cover the checks and assembly.

## Tools, power and commissioning equipment

| Equipment | Use |
| --- | --- |
| Mount-compatible **12 V DC supply and power lead** | Use the existing supply or verify the required current rating, connector and polarity for the actual mount. The build guide does not give a supply part number. |
| Computer and data-capable USB cable | Use a cable matching the controller's USB port. USB and 12 V are both used during the [ESP32 upload](README.md#flashing-the-juwei17-esp32); disconnect both before switching modes or doing hardware work. |
| Fine-tip soldering iron, electronics solder and flux, tweezers, magnifier, and ESD protection | Driver-pad and FRAM rework. Use flush cutters for the header pins, and wire strippers and a heat gun for harness assembly. Use a matching crimp tool if using crimp splices. |
| Screwdrivers, hex keys and callipers | Match the actual fasteners, including the brake grub screw. Measure the shaft, insert, mounted height and heatsink clearance before fitting. |
| Digital multimeter with fine probes | Identify motor winding pairs, check harnesses for continuity and shorts, and verify the socket isolation, strap, resistor path and supply rails. Follow the [board checks](docs/juwei17-schematic.md#checks-on-your-board). |
| 3.3 V-compatible logic analyser or suitable UART diagnostic | Confirm real TMC2209 register replies from both addresses, not an echo. A suitable oscilloscope or logic analyser can also check reset-time GPIO levels if needed. |
| Suitable current-measurement setup and temperature probe | Verify actual winding current and monitor driver and motor temperatures when setting up the new hardware; see the [current and cooling notes](knownissues.md#tmc2209-uart-current-and-vref). |
| Firmware and serial tools | Use the [checked release images](README.md#using-a-ci-built-image) or the [pinned local build toolchain](README.md#build). The [Linux/macOS flash path](README.md#flashing-with-esptool-linux-and-macos) uses the documented `esptool` version and matching `boot_app0.bin`. Use a serial terminal or a mount-control app for [commissioning](README.md#commissioning). |

The [observed guiding setup](README.md#observed-guiding) used an Askar 65PHQ, ZWO ASI585MC Pro, ASIAIR, Askar OAG, ASI290MM Mini guide camera and ZWO EAF, with no counterweight. None of that payload is needed to perform the upgrade or the unloaded commissioning checks.
