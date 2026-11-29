# JUWEI17 v1 wiring schematic

[Open the wiring schematic (SVG)](../assets/juwei17-inferred-schematic.svg)

This is a reconstruction of a third-party upgrade, not the installer's wiring diagram. It covers the ESP32 controller, two BIGTREETECH TMC2209 V1.3 modules and a piggy-backed MB85RC64 FRAM on the photographed JUWEI17 v1 board. It isn't a full map of the factory PCB or a reference for the later Triton Goto board.

The [board photos](../README.md#juwei17-board-modifications) show the visible wire routes, and the [OnStepX pinmap](../firmware/OnStepX/src/pinmaps/Pins.Juwei17.h) shows which GPIOs and driver addresses the firmware expects. Manufacturer documentation explains how the parts work, while Cloudy Nights reports and related board designs provide useful cross-checks. For example, other owners report FRAM on the same I²C bus as the RTC, even when they tap it at different points. Those sources support the interpretation but don't establish hidden connections on this particular board. The value of the likely UART resistor under the sleeve and the FRAM pin ties under the adhesive are examples of details that still need checking on the hardware.

## Reading the sheet

| Figure | What it shows |
| --- | --- |
| **A. Electrical connections** | ESP32 pin assignments, shared UART, driver inputs and the two motor phases. The positions of symbols and the routing between them are schematic, not physical. |
| **B. Driver wiring** | Top view of the green wires. Use the [driver detail](../assets/juwei17-driver-detail.jpg) and [board overview](../assets/juwei17-board-overview.jpg) to compare attachment points. The left module's MS1 wire leaves to the left, takes right-angle turns around the module, and lands on VDD without tying into another header pin. |
| **C. FRAM and clock** | Same orientation as the [wiring close-up](../assets/juwei17-wiring-closeup.jpg): ESP32 antenna at the top, power wires on the left, I²C wires on the right, and the RTC and its backup cell to the right of the ESP32. The DS3231 symbol shows electrical connections, not the order of its package pins. |

Green and the four FRAM wire colours show the routes interpreted from the photos. Blue identifies board signals supported by the pinmap or other references; it does not mean the underlying PCB traces were measured. Dashed orange and `?` flag details to check on the hardware. Net labels with the same name refer to the same signal. The stock power supply, brake, USB and Wi-Fi circuitry are outside the scope of the drawing.

## A and B: shared UART and driver addresses

The [pinmap](../firmware/OnStepX/src/pinmaps/Pins.Juwei17.h) uses `Serial1` at 115200 baud: **RX is GPIO23 (WROOM pad 37)** and **TX is GPIO5 (pad 29)**. The photos show a green wire joining both drivers and running to the ESP32. The sleeved part is consistent with the TMC2209 single-wire circuit: RX listens directly on `PDN_UART`, while TX reaches it through a series resistor. **1 kΩ is a reference value**, not a measurement of the part under the sleeve. The series resistor lets the addressed driver reply on the same line without directly opposing the ESP32 TX output.

The driver photos show `RX` and `TX` markings. Here they identify physical pads, not two independent signals from the TMC2209. The [BTT module documentation](https://global.bttwiki.com/TMC2209.html) describes J1-4 as the default `PDN_UART` position and J1-5 as an alternate selected by moving a link. Its illustrated pinout is V1.1; use the markings to orient the V1.3 modules and check their actual routing before relying on the alternate position.

| Axis in this firmware | UART address | MS1 / AD0 | MS2 / AD1 | STEP / DIR |
| --- | --- | --- | --- | --- |
| RA (axis 1) | 0 | Low | Low | GPIO18 / GPIO0 |
| DEC (axis 2) | 1 | High | Low | GPIO27 / GPIO26 |

The left module's MS1-to-VDD strap fits address 1, provided MS2 is low. The unstrapped right module fits address 0 if both inputs are low. That's the basis for the left/DEC and right/RA labels; confirm them by checking addresses and tracing the motor leads, not by socket position alone. `M0`, `M1` and `M2` are off in the pinmap, so the module and socket establish the address. Both axes share enable on GPIO12.

The [Config.h defaults](../firmware/OnStepX/Config.h) for the upgraded 400-step Moons motors are 16 microsteps, 500 mA hold, 1200 mA run, and 7184.222 steps per degree on both axes. They describe this setup, not every JUWEI17. Follow the [FRAM settings procedure](../README.md#fram) to check which settings are saved and in use.

## C: FRAM on the RTC bus

The four external connections are 3.3 V, ground, SDA and SCL. The ESP32 pad numbers below are **module** numbers, not pin numbers on the ESP32 chip inside it.

| Connection | ESP32-WROOM-32 pad | Wire as read from the close-up |
| --- | --- | --- |
| 3.3 V | 2 | Red |
| GND | 1 | Black |
| SDA / GPIO21 | 33 | Brown |
| SCL / GPIO22 | 36 | Yellow |

The wiring reported in [Cloudy Nights post #1187](https://www.cloudynights.com/forums/topic/918425-juwei-17-mounts-on-aliexpress/?do=findComment&comment=14103326) supports the GPIO assignments; wire colours are specific to these photos. The same discussion reports a FRAM at `0x50` and a DS3231 at `0x68` sharing the bus. One contributor attached the FRAM to the RTC legs instead of the ESP32 pads; the four signals are the same.

OnStepX selects an 8 KiB MB85RC64 at the default 7-bit address `0x50`. That address is consistent with A0–A2 low, and WP low allows writes. Their exact ties and the FRAM package's placement are hard to see under the adhesive, so the pin orientation and ties are drawn as an interpretation. The small yellow part is visible, but its identity and connections aren't clear enough to put it in the circuit. Likewise, the pull-ups are shown by function: the photos suggest `472` (4.7 kΩ) parts near the RTC, but don't establish which components pull up SDA and SCL.

## Checks on your board

1. **UART.** With USB and motor power disconnected, check that GPIO23 reaches the selected `PDN_UART` pad on both modules. Measure the resistance from GPIO5 to the bus. A reading near 1 kΩ would support the series-resistor interpretation; other in-circuit paths can affect that reading.
2. **Sockets and addresses.** With the drivers removed, check whether the two MS1 positions are joined and whether MS1, MS2, either UART position or CLK already connects to GPIO13, GPIO14, GPIO23, GPIO5 or GPIO4. If the sockets share MS1, a strap on one module could affect both. A direct GPIO5 path to the bus could bypass the resistor. Check the address inputs against ground and VDD and confirm 3.3 V logic before reconnecting the ESP32's UART to the drivers. VDD is the logic rail, not the motor supply.
3. **FRAM and RTC.** Check the four FRAM connections and address/WP ties with power off. On startup, an I²C scan should see `0x50` and `0x68`; detection alone doesn't verify writes. The Cloudy Nights thread includes a report of a slow first boot after adding FRAM. Use the [save, restart and readback procedure](../README.md#set-restart-then-verify) to verify persistence.
4. **Before motion.** Use the [UART communication checks](../README.md#checking-uart-communication) to verify register replies at both addresses. ESP32 TX echo isn't a driver reply. Recheck saved settings, then test each unloaded axis at low speed. Do not plug or unplug drivers or motors under power.

For boot troubleshooting, GPIO0 is both RA direction and an ESP32 boot strap. GPIO12 is both shared driver enable and the flash-voltage strap; don't pull it high at reset on this 3.3 V flash setup. GPIO5 is a strapping pin too: UART idle after startup does not establish its level at reset. Use the DIP settings for the board revision you have.

## Sources and comparisons

- **This build:** [Board photos](../README.md#juwei17-board-modifications), [JUWEI17 pinmap](../firmware/OnStepX/src/pinmaps/Pins.Juwei17.h), [Config.h](../firmware/OnStepX/Config.h) and [OnStepX NV defaults](../firmware/OnStepX/src/lib/nv/NvConfig.h).
- **Component references:** [Espressif ESP32-WROOM-32 datasheet](https://documentation.espressif.com/esp32-wroom-32_datasheet_en.pdf) for module pins and straps; [BIGTREETECH TMC2209 guide](https://global.bttwiki.com/TMC2209.html) for the header; [Analog Devices TMC2209 documentation](https://www.analog.com/en/products/tmc2209.html) for single-wire UART and addressing; [DS3231 documentation](https://www.analog.com/en/products/ds3231.html) for the clock and its backup supply.
- **Community reports:** [Cloudy Nights: Juwei-17 mounts on Aliexpress](https://www.cloudynights.com/forums/topic/918425-juwei-17-mounts-on-aliexpress/), posts #1187–#1205 for FRAM and #1396 for MaxESP3 compatibility. These support the I²C wiring but don't document this particular UART modification.
- **Related boards:** [satakagi/OnStep-JUWEI-17](https://github.com/satakagi/OnStep-JUWEI-17) is an ESP32 drop-in replacement that uses the same I²C GPIOs and shows a DS3231 with 4.7 kΩ pull-ups. Its driver sockets illustrate why it is worth checking for shared address traces. [xlazam01/Juwei17 v2.1](https://github.com/xlazam01/Juwei17/blob/main/HW/v2.1/juwei17onstep.pdf) is a different, STM32-based board; it shows the same RX-direct/TX-through-1-kΩ topology. [Th0MmyS/juwei17-OnstepX](https://github.com/Th0MmyS/juwei17-OnstepX) uses [MaxESP3](https://github.com/hjd1964/OnStepX/blob/main/src/pinmaps/Pins.MaxESP3.h) with SPI drivers and lists different DIP settings. These are useful comparisons for the design, not interchangeable PCB pinouts.
