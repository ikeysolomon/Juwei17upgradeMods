# JUWEI17 v1 wiring schematic

[Open the wiring schematic (SVG)](../assets/juwei17-inferred-schematic.svg)

This is a reconstruction of a third-party upgrade, not the installer's wiring diagram. It covers the ESP32 controller, two BIGTREETECH TMC2209 V1.3 modules and a piggy-backed MB85RC64 FRAM on the photographed JUWEI17 v1 board. It isn't a full map of the factory PCB or a reference for the later Triton Goto board.

The [board photos](../README.md#juwei17-board-modifications) show the visible wire routes, while the [OnStepX pinmap](../firmware/OnStepX/src/pinmaps/Pins.Juwei17.h) identifies the GPIO assignments and driver addresses expected by the firmware.

Manufacturer documentation, community reports and related board designs provide additional context for interpreting the photographs. These references help support the reconstruction but cannot establish concealed connections on this particular board. For example, other owners report FRAM on the same I²C bus as the RTC, even when they tap it at different points. The value of the likely UART resistor under the sleeve and the FRAM pin ties under the adhesive are examples of details that still need checking on the hardware.

## Reading the sheet

| Figure | What it shows |
| --- | --- |
| **A. Electrical connections** | ESP32 pin assignments, shared UART, driver inputs and the two motor phases. The positions of symbols and the routing between them are schematic, not physical. |
| **B. Driver wiring** | Top view of the green wires and apparent RX–TX solder bridges. Use the [solder detail](../assets/juwei17-uart-solder-bridge.jpg), [wiring close-up](../assets/juwei17-wiring-closeup.jpg) and [board overview](../assets/juwei17-board-overview.jpg) to compare attachment points. The left module's MS1 wire leaves to the left, takes right-angle turns around the module, and lands on VDD without tying into another header pin. |
| **C. FRAM and clock** | Same orientation as the [wiring close-up](../assets/juwei17-wiring-closeup.jpg): ESP32 antenna at the top, power wires on the left, I²C wires on the right, and the RTC and its backup cell to the right of the ESP32. The DS3231 symbol shows electrical connections, not the order of its package pins. |

Green and the four FRAM wire colours show the routes interpreted from the photos. Grey bars across RX/TX in B represent apparent solder bridges; A shows their electrical interpretation in dashed orange because continuity remains unmeasured. B shows module pads, not intact socket-facing pins: **MS1, MS2, RX, TX and CLK were cut on both modules**. See the [pin-cut diagram and after-cut photo](../README.md#module-pin-cuts-both-axes). Blue identifies board signals supported by the pinmap or other references; it does not mean the underlying PCB traces were measured. Dashed orange and `?` flag details to check on the hardware. Net labels with the same name refer to the same signal. The stock power supply, brake, USB and Wi-Fi circuitry are outside the scope of the drawing.

## A and B: shared UART and driver addresses

The [pinmap](../firmware/OnStepX/src/pinmaps/Pins.Juwei17.h) uses `Serial1` at 115200 baud: **RX is GPIO23 (WROOM pad 37)** and **TX is GPIO5 (pad 29)**. The photos show a green wire joining both drivers and running to the ESP32. The sleeved part is consistent with the TMC2209 single-wire circuit: RX listens directly on `PDN_UART`, while TX reaches it through a series resistor. **1 kΩ is a well-supported nominal design value**, not a measurement of the part under the sleeve; the corroborating references below explain why it is a credible choice for this topology. The series resistor lets the addressed driver reply on the same line without directly opposing the ESP32 TX output.

The driver photos show `RX` and `TX` markings. Here they identify physical pads, not two independent signals from the TMC2209. **Solder appears to bridge these two adjacent pads on each module**, with the green wire attached at the joint. The [solder-detail photo](../assets/juwei17-uart-solder-bridge.jpg) shows this most clearly on the unstrapped module. The lettering is upside down relative to Figure B; orient by the EN/MS1/MS2/RX/TX/CLK/STEP/DIR row, not by the camera angle. The [wiring close-up](../assets/juwei17-wiring-closeup.jpg) suggests the corresponding bridge on the MS1-strapped module, but less sharply. The [board overview](../assets/juwei17-board-overview.jpg) is best for following the shared green wire between modules; the [ESP32/FRAM detail](../assets/juwei17-driver-detail.jpg) is mainly useful for FRAM.

The [BTT module documentation](https://global.bttwiki.com/TMC2209.html) describes J1-4 as the default `PDN_UART` position and J1-5 as an alternate selected by moving a link. Its illustrated pinout is V1.1; it does not prove the V1.3 modules' internal routing or the photographed bridges' continuity. A and B therefore show J1-4/RX and J1-5/TX joined as a photo-based interpretation, pending a power-off measurement on **each** module.

On the photographed board, **MS1 through CLK inclusive (MS1, MS2, RX, TX and CLK) were cut on both RA and DEC modules**. EN, STEP and DIR, and the opposite motor/supply row, were retained. The [pin-cut diagram and installed-module close-up](../README.md#module-pin-cuts-both-axes) document this additional part of the modification. The pads and external solder connections remain on the modules, but the five cut positions must no longer contact the underlying sockets. This isolates the address inputs and bridged UART pads from those socket traces; it does not establish the onboard pulls, strap continuity or resistor value.

This is not a recommendation to add solder bridges indiscriminately. Joining the module pads also joins their socket contacts if both header pins remain fitted or cut stubs still make contact. A socket trace could then bypass the intended TX resistor or connect another GPIO to the bus. The two module pads must not be confused with the ESP32's RX and TX pins: the intended controller circuit still needs RX direct and TX suitably isolated.

| Axis in this firmware | UART address | MS1 / AD0 | MS2 / AD1 | STEP / DIR |
| --- | --- | --- | --- | --- |
| RA (axis 1) | 0 | Low | Low | GPIO18 / GPIO0 |
| DEC (axis 2) | 1 | High | Low | GPIO27 / GPIO26 |

The left module's MS1-to-VDD strap fits address 1, provided MS2 is low. The unstrapped right module fits address 0 if both inputs are low. That's the basis for the left/DEC and right/RA labels; confirm them by checking addresses and tracing the motor leads, not by socket position alone. `M0`, `M1` and `M2` are off in the pinmap, so the module and socket establish the address. Both axes share enable on GPIO12.

The [Config.h defaults](../firmware/OnStepX/Config.h) for the upgraded 400-step Moons motors are 16 microsteps, 500 mA hold, 1200 mA run, and 7184.222 steps per degree on both axes. They describe this setup, not every JUWEI17. Follow the [FRAM settings procedure](../README.md#fram) to check which settings are saved and in use.

### UART resistor corroboration

The following references were checked on **30 November 2026**. They agree on the same TX-through-resistor / RX-direct arrangement:

| Reference | What it specifies |
| --- | --- |
| [OnStepX: TMC UART Advanced Configuration](https://onstep.groups.io/g/main/wiki/29975) | **1 kΩ** between the microcontroller TX and corresponding RX connection. RX is on the driver's shared `PDN_UART` line. It explains that the resistor allows the driver reply to overcome the microcontroller TX signal. |
| [Bri-J-C ESP32-C3 curtain controller](https://github.com/Bri-J-C/CurtainController_TMC2209#tmc2209-uart-wiring), also documented in its [hardware guide](https://github.com/Bri-J-C/CurtainController_TMC2209/blob/master/HARDWARE.md#esp32-c3-to-tmc2209) | **1 kΩ in the TX leg**, with RX on the same driver UART line. It specifically explains that the driver must be able to pull the line low against the ESP32's idling-high TX output. |
| [slimcdk ESPHome TMC2209 component](https://github.com/slimcdk/esphome-custom-components/blob/master/esphome/components/tmc2209/README.md#configuration-of-uart-bus) | TX connects to `PDN_UART` **through 1 kΩ**; RX connects **directly**. Its bus configuration also supports multiple addressed drivers. |

Together, these are good corroboration for specifying **1 kΩ as the nominal isolation resistor in the standard single-wire circuit**. They are not measurements of the JUWEI17 modification. When the driver replies, ESP32 TX remains high; the resistor limits the opposing TX current so the driver can drive the bus low. Without suitable isolation, TX can prevent a valid reply. RX normally also sees the controller's own transmitted request even with the resistor fitted, so an echoed request alone is not proof of a missing resistor or successful two-way communication.

**BTT/module qualification:** some TMC2209 modules already include the isolation resistor on a particular UART pad, as the ESP32-C3 guide notes; the OnStepX guide explicitly identifies this feature on FYSETC v3.1. Do not assume every BTT V1.3 module has that same arrangement, or that a resistor used to select a UART header position is the required 1 kΩ isolation resistor. The [BTT guide](https://global.bttwiki.com/TMC2209.html#pin-setting-of-uart-mode) describes moving a link to select J1-4 or J1-5, rather than establishing the isolation resistance of this photographed installation. With power disconnected, trace the selected pad and measure the actual TX-to-bus path, including any onboard resistor and any bypass through the socket. Do not blindly add another 1 kΩ if suitable isolation is already in that path.

## C: FRAM on the RTC bus

The four external connections are 3.3 V, ground, SDA and SCL. The ESP32 pad numbers below are **module** numbers, not pin numbers on the ESP32 chip inside it.

| Connection | ESP32-WROOM-32 pad | Wire as read from the close-up |
| --- | --- | --- |
| 3.3 V | 2 | Red |
| GND | 1 | Black |
| SDA / GPIO21 | 33 | Brown |
| SCL / GPIO22 | 36 | Yellow |

**Home-sensor compatibility warning:** GPIO21 and GPIO22 are shared with the I²C FRAM/RTC bus. The [JUWEI17 pinmap](../firmware/OnStepX/src/pinmaps/Pins.Juwei17.h) also assigns axis 1 home sense to AUX3/GPIO21 and axis 2 home sense to AUX4/GPIO22. These home-sense assignments cannot be used independently while this I²C configuration is active. Keep home sensing disabled on these pins; enabling it requires remapping the home sensors to suitable, otherwise unused GPIOs and changing the wiring accordingly.

The wiring reported in [Cloudy Nights post #1187](https://www.cloudynights.com/forums/topic/918425-juwei-17-mounts-on-aliexpress/?do=findComment&comment=14103326) supports the GPIO assignments; wire colours are specific to these photos. The same discussion reports a FRAM at `0x50` and a DS3231 at `0x68` sharing the bus. One contributor attached the FRAM to the RTC legs instead of the ESP32 pads; the four signals are the same.

OnStepX selects an 8 KiB MB85RC64 at the default 7-bit address `0x50`. That address is consistent with A0–A2 low, and WP low allows writes. Their exact ties and the FRAM package's placement are hard to see under the adhesive, so the pin orientation and ties are drawn as an interpretation.

The [wiring close-up](../assets/juwei17-wiring-closeup.jpg) and [ESP32/FRAM detail](../assets/juwei17-driver-detail.jpg) show the red/black supply wires, yellow/brown bus wires and eight-lead package over the ESP32 shield. They support the four-wire interpretation above but do not expose every FRAM pin or the joints under the adhesive. Do not use the package pin numbers in Figure C as a verified physical probing map.

The yellow component looks capacitor-like and could be a local supply-decoupling capacitor. Neither its marking/value nor both terminals are clear enough to establish a VDD-to-VSS connection, so C shows it without electrical connections. Likewise, the pull-ups are shown by function: the photos suggest `472` (4.7 kΩ) parts near the RTC, but don't establish which components pull up SDA and SCL.

## Checks on your board

1. **UART and solder bridges.** With USB and motor power disconnected, measure between the RX- and TX-marked pads on each module; a direct solder bridge should read close to the shorted-probe resistance, not merely trigger a continuity buzzer through other circuitry. If necessary, label and remove the modules with power off to distinguish module connections from socket paths. Check that the joint does not also reach MS2 or CLK. Check that GPIO23 reaches the selected `PDN_UART` pad on both modules. Measure the resistance from GPIO5 to the bus. A reading near 1 kΩ would support the series-resistor interpretation; near-zero resistance would indicate a direct path or bypass needing investigation. Other in-circuit paths can affect readings.
2. **Cut pins, sockets and addresses.** On both modules, verify that MS1, MS2, RX, TX and CLK no longer contact their socket positions, while EN, STEP, DIR and the opposite row remain intact. With the drivers removed, check whether the two socket MS1 positions are joined and whether MS1, MS2, either UART position or CLK already connects to GPIO13, GPIO14, GPIO23, GPIO5 or GPIO4. Shared socket MS1 traces should not affect the isolated module inputs, but a remaining pin contact could allow a strap on one module to affect both. A direct GPIO5 path to the bus could bypass the resistor. Check the module address inputs against ground and VDD, including onboard pulls and the external strap, and confirm 3.3 V logic before reconnecting the ESP32's UART to the drivers. VDD is the logic rail, not the motor supply.
3. **FRAM and RTC.** Establish the actual package orientation from its marking/datasheet before probing numbered pins. Check the four FRAM connections and address/WP ties with power off, and check for unintended supply-to-ground continuity. The photos alone cannot certify solder quality or insulation from the conductive ESP32 shield. On startup, an I²C scan should see `0x50` and `0x68`; detection alone doesn't verify writes. The Cloudy Nights thread includes a report of a slow first boot after adding FRAM. Use the [save, restart and readback procedure](../README.md#set-restart-then-verify) to verify persistence.
4. **Before motion.** Use the [UART communication checks](../README.md#checking-uart-communication) to verify register replies at both addresses. ESP32 TX echo isn't a driver reply. Recheck saved settings, then test each unloaded axis at low speed. Do not plug or unplug drivers or motors under power.

For boot troubleshooting, GPIO12 is both shared driver enable and the flash-voltage strap; don't pull it high at reset on this 3.3 V flash setup. GPIO5 is a strapping pin too: UART idle after startup does not establish its level at reset. See the [JUWEI17 v1 DIP-switch mode table and photos](../README.md#dip-switch-modes) and the GPIO0 checks below. After flashing either processor, power off and disconnect USB and the 12 V supply, restore normal run mode, then reconnect and power back on. Use only settings matching your board revision.

## GPIO0, RA direction and switch 4

The [JUWEI17 pinmap](../firmware/OnStepX/src/pinmaps/Pins.Juwei17.h#L75) assigns `AXIS1_DIR_PIN` to ESP32 **GPIO0**. [StepDirMotor::init()](../firmware/OnStepX/src/lib/axis/motor/stepDir/StepDir.cpp#L122) configures the direction pin as an output after the application starts; the motor code drives it HIGH or LOW for direction.

[Espressif's ESP32 boot-mode guide](https://docs.espressif.com/projects/esptool/en/latest/esp32/advanced-topics/boot-mode-selection.html) explains the separate reset-time role: **GPIO0 HIGH selects normal execution from flash; GPIO0 LOW selects the ROM serial bootloader**, with GPIO2 also needing to be LOW or floating for serial download. GPIO0 has an internal pull-up. Once the chip has booted, GPIO0 can serve as a direction output; changing it LOW during normal operation does not switch the running application into the bootloader. The important distinction is **the level at reset**, not the direction level measured later.

### What is established about switch 4

The [normal run photo](../assets/juwei17-v1-normal-run-1234-on-56-off.jpg), confirmed on the photographed board, shows **1–4 ON, 5–6 OFF**; the [ESP32 flash photo](../assets/juwei17-v1-esp32-flash-123-on-456-off.jpg) shows **1–3 ON, 4–6 OFF**. Only switch 4 changes. That establishes the operating positions, **not an electrical netlist**.

The available photos do not expose enough PCB routing to establish both switch-4 terminals' connections. The reconstructed schematic excludes the boot/USB switch circuitry. Switch 4 could affect the direction path or boot-control circuitry; its exact function remains unverified. In particular, **ON does not mean GPIO0 HIGH**, and the photos do not prove that switch 4 directly grounds GPIO0 or ties it to 3.3 V.

### How to verify the connection on the board

1. Power off, disconnect **USB and 12 V**, and confirm the board is unpowered. Identify ESP32 GPIO0 from the module datasheet and identify the RA driver's retained DIR connection from its printed labels. Do not identify module pads by camera orientation.
2. With the other five switches unchanged, measure resistance across switch 4's two terminals in both positions to identify its open/closed state. Then trace each terminal to **GPIO0, RA DIR, ground and the 3.3 V rail**, recording resistance in both positions. A resistor or semiconductor path can affect in-circuit readings, so a continuity beep alone does not establish a direct trace.
3. Check whether switch 4 connects/disconnects the RA direction path or instead reaches a pull resistor or reset/USB-control circuit. Record the endpoints and component values that can actually be established. Do not add a direct rail jumper: GPIO0 must remain able to drive both direction levels after startup.
4. For a functional boot check, keep the mount unloaded and stationary. Set each mode only while USB and 12 V are disconnected, then reconnect and capture a fresh reset's **ROM boot log at 115200 baud**. Normal run should report `SPI_FAST_FLASH_BOOT`; flashing should report `DOWNLOAD_BOOT` or a comparable download-mode message. This confirms boot selection, not the switch's physical wiring. Serial-terminal DTR/RTS settings can themselves affect reset on boards with auto-reset circuitry.
5. If the reset-time voltage needs checking, use a suitably connected oscilloscope or logic analyser to observe GPIO0 as reset is released: HIGH for flash boot, LOW for download. A multimeter reading taken after OnStepX starts may instead show the RA direction output. Restore normal run mode before operation.

**Verification status:** firmware assignment and ESP32 boot requirements are source-verified; switch positions are confirmed on the photographed board. Electrical tracing and reset-time measurements of switch 4 require the physical board and have not been performed here.

## Sources and comparisons

- **This build:** [Board photos](../README.md#juwei17-board-modifications), [JUWEI17 pinmap](../firmware/OnStepX/src/pinmaps/Pins.Juwei17.h), [Config.h](../firmware/OnStepX/Config.h) and [OnStepX NV defaults](../firmware/OnStepX/src/lib/nv/NvConfig.h).
- **Component references:** [Espressif ESP32-WROOM-32 datasheet](https://documentation.espressif.com/esp32-wroom-32_datasheet_en.pdf) for module pins and straps; [BIGTREETECH TMC2209 guide](https://global.bttwiki.com/TMC2209.html) for the header; [Analog Devices TMC2209 documentation](https://www.analog.com/en/products/tmc2209.html) for single-wire UART and addressing; [DS3231 documentation](https://www.analog.com/en/products/ds3231.html) for the clock and its backup supply.
- **Community reports:** [Cloudy Nights: Juwei-17 mounts on Aliexpress](https://www.cloudynights.com/forums/topic/918425-juwei-17-mounts-on-aliexpress/), posts #1187–#1205 for FRAM and #1396 for MaxESP3 compatibility. These support the I²C wiring but don't document this particular UART modification.
- **Related boards:** [satakagi/OnStep-JUWEI-17](https://github.com/satakagi/OnStep-JUWEI-17) is an ESP32 drop-in replacement that uses the same I²C GPIOs and shows a DS3231 with 4.7 kΩ pull-ups. Its driver sockets illustrate why it is worth checking for shared address traces. [xlazam01/Juwei17 v2.1](https://github.com/xlazam01/Juwei17/blob/main/HW/v2.1/juwei17onstep.pdf) is a different, STM32-based board; it shows the same RX-direct/TX-through-1-kΩ topology. [Th0MmyS/juwei17-OnstepX](https://github.com/Th0MmyS/juwei17-OnstepX) uses [MaxESP3](https://github.com/hjd1964/OnStepX/blob/main/src/pinmaps/Pins.MaxESP3.h) with SPI drivers and lists different DIP settings. These are useful comparisons for the design, not interchangeable PCB pinouts.
