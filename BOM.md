# JUWEI17 v1 upgrade bill of materials (BOM)

Quantities cover one mount with both RA (right ascension) and DEC (declination) upgraded. This is a shopping and workshop checklist for the **original JUWEI17 v1 PCB**, not the later Triton Goto board or a component list for rebuilding the factory PCB. Buy only the parts for the modifications you are doing. Supplier references identify the parts documented in this build; check fit and availability before ordering.

| Section | Qty | Item | Specification and sourcing |
| --- | --- | --- | --- |
| Base | 1 | JUWEI17 v1 mount and controller PCB | Reuse the original ESP32-WROOM-32 controller, sockets, ports, DIP switches, DS3231 RTC and cell. The ESP12 Wi-Fi module stays as is. |
| [TMC2209 UART](README.md#tmc2209-hardware-uart) | 2 | BIGTREETECH TMC2209 V1.3 | One per axis, replacing the V985 modules. |
| [TMC2209 UART](README.md#tmc2209-hardware-uart) | 1 | UART TX isolation resistor | **1 kΩ** nominal, if the TX path has no onboard isolation; see the [resistor checks](docs/juwei17-schematic.md#uart-resistor-corroboration). |
| [TMC2209 UART](README.md#tmc2209-hardware-uart) | Cut to fit | UART and DEC address wiring | Fine hookup wire for the shared `PDN_UART` bus, RX and TX legs, and the DEC MS1-to-logic-supply strap; see the [schematic](docs/juwei17-schematic.md#a-and-b-shared-uart-and-driver-addresses). |
| [Heatsinks](README.md#replacement-heatsink-details) | 2 | Low-profile aluminium heatsinks | **8.8 × 8.8 × 5 mm**, self-adhesive; [eBay 184650895461](https://www.ebay.com.au/itm/184650895461). The supplied ones are too tall. |
| [FRAM wiring](README.md#fram-wiring) | 1 | MB85RC64 I²C FRAM | 64 kbit, 3.3 V, address `0x50`; eight-lead IC mounted above the ESP32 shield. |
| [FRAM wiring](README.md#fram-wiring) | 4 leads | FRAM power and I²C wiring | Fine hookup wire for 3.3 V, GND, SDA/GPIO21 and SCL/GPIO22, plus insulation and adhesive to isolate the IC from the shield. Check the existing [I²C pull-ups](docs/juwei17-schematic.md#c-fram-on-the-rtc-bus) first. |
| [400-step motors](README.md#400-step-motors) | 1 | RA stepper motor | MOONS’ [MS17HA2P4150-M](https://www.moonsindustries.com/p/nema-17-high-precision-hybrid-stepper-motors/ms17ha2p4150-m-000004611110027530); NEMA17, 0.9°, **double shaft** for the brake. |
| [400-step motors](README.md#400-step-motors) | 1 | DEC stepper motor | MOONS’ [MS17HA2P4150](https://www.moonsindustries.com/p/nema-17-high-precision-hybrid-stepper-motors/ms17ha2p4150-000004611110015918); NEMA17, 0.9°, single shaft. |
| [Motor harness](README.md#spliced-motor-wiring-harness) | 2 | Pololu POLOLU-5643 donor cable | [Core Electronics](https://core-electronics.com.au/jst-ph-cable-6-pin-female-female-10cm-pololu.html); JST PH-style 6-position, **2 mm pitch**, 10 cm, 24 AWG. Motor end, one per axis. |
| [Motor harness](README.md#spliced-motor-wiring-harness) | 2 | 4-position XH2.54 extension | [eBay 156038771868, variant 456663839836](https://www.ebay.com.au/itm/156038771868?var=456663839836); 300 mm, 26 AWG. PCB end, one per axis. |
| [Motor harness](README.md#spliced-motor-wiring-harness) | 10 joints | Splice materials | Solder and heat-shrink or crimp splices: 8 motor joints + 2 brake joints. Add ties, sleeving and RA/DEC labels. |
| [Belt adjustment](README.md#belt-adjustment) | 1 | RA timing belt | Gates 2GT, **116 mm**, 2 mm pitch, 10 mm wide (replaces 118 mm). |
| [Belt adjustment](README.md#belt-adjustment) | 1 | DEC timing belt | Gates 2GT, **114 mm**, 2 mm pitch, 10 mm wide (replaces 118 mm). |
| [RA brake](README.md#lower-profile-12-v-ra-brake) | 1 | Lower-profile RA brake | **XM-42, 12 V DC**, spring-applied, electrically released; [AliExpress 1005009190233217](https://www.aliexpress.com/item/1005009190233217). 42 mm square, 31 × 31 mm hole centres, 0.45 N·m. Should include the foam disc, plates, shaft nut and grub screw ([fitting diagram](assets/juwei17-ra-brake-operation.svg)). |
| [Brake pigtail](README.md#wiring-the-brake-pigtail) | 1 | XH2.54-2P male pigtail | 10 cm, single-ended; eBay HomeDIYer-Fastener US “XH2.54mm … Single End … 2-12 Pole”, 2P male. Compare the [photo](assets/xh254-2p-male-pigtail-cropped.png). |
| Tools | — | Power and connection | The mount’s 12 V supply, a computer and a data-capable USB cable. |
| Tools | — | Soldering and assembly | Fine-tip iron, solder, flux, flush cutters, wire strippers, heat gun, tweezers, magnifier and ESD protection. |
| Tools | — | Mechanical | Screwdrivers, hex keys and callipers. |
| Tools | — | Testing | Multimeter, plus a logic analyser for the [UART check](README.md#checking-uart-communication). |
| Tools | — | Software | A [release image](README.md#using-a-ci-built-image) or the [local build tools](README.md#build), and a serial terminal or mount-control app. |

**Check the plugs before cutting.** Match housing, keying and pitch, not the seller’s “male/female” label, and identify both winding pairs with a meter. Check fastener threads, belt tension and brake height on your mount.

The [observed guiding setup](README.md#observed-guiding) used an Askar 65PHQ, ZWO ASI585MC Pro, ASIAIR, Askar OAG, ASI290MM Mini guide camera and ZWO EAF, with no counterweight. None of that payload is needed to perform the upgrade or the unloaded commissioning checks.
