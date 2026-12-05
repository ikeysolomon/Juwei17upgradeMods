# Known issues and verification limits

This page collects source-confirmed behavior, known hardware constraints, and details that have not been verified on every JUWEI17 board. An unverified detail is not necessarily a fault. The hardware instructions and checks remain in the [README](README.md) and [schematic guide](docs/juwei17-schematic.md).

These instructions apply to the original JUWEI17 v1 PCB, not the newer Triton Goto collaboration board. Board revisions and replacement modules may differ.

## TMC2209 UART current and VREF

> **This is a pre-existing OnStepX discussion, not an issue introduced or first raised by this repository.** The question of whether UART current control should also use VREF was discussed in the [OnStep community in February 2025](https://onstep.groups.io/g/main/topic/possibility_of_using_tmc2209/111432025). This repository documents how the existing legacy OnStepX behavior applies to the JUWEI17 configuration; it does not claim that the behavior is a JUWEI17-specific fault or that the proposed alternative has been accepted upstream.

### Why this matters

UART communication and analogue current scaling are not mutually exclusive. A driver can communicate over UART, accept run and hold settings, and still have the resulting motor current influenced by its VREF input. This is firmware behavior, not by itself evidence of a JUWEI17 UART wiring fault.

The [TMC2209 datasheet](https://www.analog.com/media/en/technical-documentation/data-sheets/tmc2209_datasheet_rev1.09.pdf), section 9, describes motor current control. The `I_SCALE_ANALOG` bit in `GCONF` selects the reference:

| `GCONF.I_SCALE_ANALOG` | Current reference |
| --- | --- |
| `1` | External VREF scales the current selected by `IRUN` and `IHOLD`. |
| `0` | The internal reference is used; external VREF no longer scales the current. |

The datasheet identifies analogue scaling as the default. Firmware can change the bit during initialization. Internal **reference** selection is separate from selecting internal or external **sense resistors**; disabling analogue scaling does not by itself change the sense-resistor configuration.

### What this repository does

[Config.h](firmware/OnStepX/Config.h) selects TMC2209 step/dir drivers with UART enabled for both axes. [Extended.config.h](firmware/OnStepX/Extended.config.h) enables hardware UART, and the [JUWEI17 pinmap](firmware/OnStepX/src/pinmaps/Pins.Juwei17.h) selects `Serial1`, RX GPIO 23, TX GPIO 5, 115200 baud, and addresses 0 for RA and 1 for DEC.

This configuration selects the **legacy step/dir** TMC2209 implementation, not the separate `tmcStepper` step/dir path. It retains the default OnStepX legacy behavior rather than introducing a JUWEI17-specific change. During initialization, the [legacy source](firmware/OnStepX/src/lib/axis/motor/stepDir/tmc/legacy/tmc2209/Tmc2209.cpp) calls:

```cpp
driver->useExternalSenseResistors();
driver->enableAnalogCurrentScaling();
```

It subsequently enables the driver, selects step/dir motion and writes the run and hold current settings. It also writes current settings when changing tracking or slewing modes. The source converts configured current values to percentages using `rSense`; the [step/dir driver](firmware/OnStepX/src/lib/axis/motor/stepDir/tmc/TmcStepDirDriver.cpp) defaults `TMC2209_RSENSE` to `0.11` ohm and supports per-axis overrides. This is a firmware assumption, not proof of the resistors fitted to any particular module.

The configured defaults are 500 mA hold and 1200 mA run on both axes, with goto using run current by default. When runtime axis settings are enabled, values saved in FRAM take precedence; uploading firmware does not reset them. These numbers are configuration settings for this installation, **not measured winding currents or universal recommendations**. VREF, actual sense resistors, the driver's current-setting resolution, and hardware conditions all affect the result. See the [FRAM commissioning procedure](README.md#set-restart-then-verify).

### Upstream discussion and alternatives

The [February 2025 OnStep discussion: Possibility of using TMC2209 in UART without touching VREF](https://onstep.groups.io/g/main/topic/possibility_of_using_tmc2209/111432025) reports that the TMCStepper library enables analogue scaling during TMC2209 initialization and notes that the legacy step/dir implementation explicitly enables it. The poster proposed disabling it in the legacy step/dir and servo implementations and contrasted the behavior with Marlin.

[Marlin's TMC initialization](https://github.com/MarlinFirmware/Marlin/blob/bugfix-2.1.x/Marlin/src/module/stepper/trinamic.cpp) sets `i_scale_analog` to false for its TMC2209 path, but it is a different firmware implementation and is not proof that the same current settings will produce the same result here. The OnStep discussion does not establish that the proposed changes were accepted or merged. Another participant suggested VREF might provide a protective limitation in some fault situations, such as a motor connection being disturbed while powered; the degree of protection was not established. **Do not connect or disconnect motors or drivers under power**, and do not rely on VREF as a proven fault-protection device.

### Configuration trade-offs

**Option A: retain analogue scaling** (current legacy step/dir behavior)

Advantages:

- VREF remains available as an additional physical current-scaling adjustment.
- Preserves the existing OnStepX implementation without introducing an untested firmware modification.

Disadvantages:

- UART current settings are not independent of VREF; the potentiometer position matters.
- Two installations with the same firmware settings can have different effective currents, making setup and troubleshooting less straightforward.

**Option B: disable analogue scaling** (a proposal, not applied in this repository)

Advantages:

- UART-programmed current is independent of the physical VREF potentiometer.
- Removes VREF adjustment from the current-setting process and makes the configured relationship easier to understand.
- Follows the general approach used by the linked Marlin TMC2209 initialization.

Disadvantages:

- Removes VREF as an additional physical adjustment.
- Requires confidence in current settings, actual sense resistors, motor ratings, driver cooling and the firmware's current conversion.
- Changes existing OnStepX behavior and can increase current immediately on startup compared with the previous VREF-scaled setup. It requires hardware testing; any possible protective role of VREF remains unproven.

Neither option guarantees safe current or temperatures simply because the mount moves. Choose settings for the actual motor and driver and verify them on the hardware.

### If you want to retain the current behavior

No firmware modification is needed. Verify the actual module's VREF and current-setting procedure against its documentation and the [TMC2209 datasheet](https://www.analog.com/media/en/technical-documentation/data-sheets/tmc2209_datasheet_rev1.09.pdf); do not assume a voltage intended for a different module or resistor value applies. Check the saved run, hold and goto settings, then follow the [commissioning checks](README.md#commissioning). Verify motor current and temperatures using appropriate equipment and methods.

### If you want to investigate disabling analogue scaling

**This is an experimental source change, not a tested option in the supplied firmware.** The current after the change may be higher even if the FRAM values are unchanged. Do not start the modified firmware with unverified current settings or rely on movement, UART readback, or VREF adjustment alone as proof of safe current.

1. Identify the actual modules and motors and check their ratings, cooling, and external sense-resistor values and arrangement. Confirm that the firmware's `rSense` assumption matches the modules; reference selection and sense-resistor selection are different settings. If you cannot establish a safe current and measurement method, do not proceed.
2. Before flashing, record the existing firmware and saved axis settings so you can restore them. While still using the existing firmware and with the mount unloaded and stationary, set and verify appropriately conservative hold, run and goto settings for the hardware, including after a restart. Follow the [FRAM procedure](README.md#set-restart-then-verify), but use values determined for your own hardware rather than automatically copying that installation's targets. The modified firmware may energize the drivers during initialization, before you can issue any command.
3. In the [legacy step/dir TMC2209 source](firmware/OnStepX/src/lib/axis/motor/stepDir/tmc/legacy/tmc2209/Tmc2209.cpp), replace only:

   ```cpp
   driver->enableAnalogCurrentScaling();
   ```

   with:

   ```cpp
   driver->disableAnalogCurrentScaling();
   ```

   Leave `useExternalSenseResistors()` in place only if it matches the actual module hardware. The [pinned TMC2209 library](https://github.com/hjd1964/TMC2209/blob/61503030a4f5eaa21ba0bb8e76a66e63f821267f/src/TMC2209.h) implements this call by clearing `i_scale_analog`. This source path is shared by the legacy TMC2209 step/dir drivers, so the change affects both configured axes, not just one.
4. [Build locally](README.md#building-locally) with the documented pinned dependencies and [flash the ESP32](README.md#flashing-the-juwei17-esp32). A downloaded CI image does not contain your local source edit. Keep the mount unloaded and stationary; a successful build or flash does not verify driver behavior.
5. After startup, use a suitable UART diagnostic or logic analyser to establish valid replies from **each** address and read each driver's `GCONF` register: `I_SCALE_ANALOG` (bit 0) should be `0`. Confirm the relevant sense-resistor configuration and programmed current registers as well. Repeat the checks after a power cycle. The [UART check](README.md#checking-uart-communication) describes distinguishing driver replies from TX echo. OnStep's FRAM reads and diagnostic startup logs do not themselves prove the driver register values.
6. With the drivers and motors safely accessible, use an appropriate method to verify actual motor current against the motor and driver specifications, including hold and run conditions, and monitor driver and motor temperatures. Do not infer winding current from supply current or register values alone. Stop if current, temperature, communication, or behavior is unexpected. Only after these checks pass should you proceed to the [unloaded motion test](README.md#test-unloaded-axis-movement).
7. To revert, restore the original `enableAnalogCurrentScaling()` call or flash the known original firmware, then recheck VREF, saved settings, UART communication, current and temperatures. Flashing the old image does not restore FRAM settings.

The upstream poster also proposed `driver->I_scale_analog(false)` for the separate [servo TMC2209 path](firmware/OnStepX/src/lib/axis/motor/servo/tmc/tmc2209/Tmc2209.cpp). That path uses a different library/API and is not the active JUWEI17 step/dir configuration described above. Changing the legacy call does not change servo behavior; any servo modification needs its own review, build and hardware validation.

### References

- [OnStep: Possibility of using TMC2209 in UART without touching VREF](https://onstep.groups.io/g/main/topic/possibility_of_using_tmc2209/111432025).
- [Earlier OnStepX TMC2209 UART support discussion](https://onstep.groups.io/g/developer/topic/onstepx_tmc2209_uart_support/89751163).
- [Marlin TMC driver initialization](https://github.com/MarlinFirmware/Marlin/blob/bugfix-2.1.x/Marlin/src/module/stepper/trinamic.cpp).
- [TMC2209 datasheet](https://www.analog.com/media/en/technical-documentation/data-sheets/tmc2209_datasheet_rev1.09.pdf) and [BTT module documentation](https://global.bttwiki.com/TMC2209.html).
- This repository: [Config.h](firmware/OnStepX/Config.h), [Extended.config.h](firmware/OnStepX/Extended.config.h), [JUWEI17 pinmap](firmware/OnStepX/src/pinmaps/Pins.Juwei17.h), and [legacy TMC2209 source](firmware/OnStepX/src/lib/axis/motor/stepDir/tmc/legacy/tmc2209/Tmc2209.cpp).

## Hardware details that remain unverified

- **UART isolation resistor:** the board photos suggest a series resistor between ESP32 TX and the shared UART bus, but its value has not been measured. The [schematic guide's checks](docs/juwei17-schematic.md#checks-on-your-board) explain how to distinguish a suitable series path from a direct or bypassed connection.
- **Original V985 driver modules:** this repository does not include a verified V985 schematic or jumper map. Confirm module pin labels, onboard pulls, socket connections, and the required UART addresses on the actual board revision before use. The README documents the [address states and board-revision checks](README.md#driver-addresses-and-board-revisions).
- **FRAM wiring:** the wiring and package orientation are inferred from photographs; the concealed solder joints, address/write-protect ties, and insulation from the ESP32 shield are not all visible. An I²C device scan does not prove that settings can be written and retained. Use the [FRAM restart-and-readback procedure](README.md#set-restart-then-verify).
- **Switch 4 and ESP12 flashing:** switch 4's electrical connections are not established by the available photos. The two documented ESP12 DIP configurations are references only and have not been verified on this board. Do not infer GPIO levels from switch positions. See the [DIP-switch notes](README.md#dip-switch-modes) and [switch-4 verification notes](docs/juwei17-schematic.md#gpio0-ra-direction-and-switch-4).
- **Home sensing:** GPIO21 and GPIO22 are used by the FRAM/RTC I²C bus and are also assigned to axis home sensing in the pinmap. Home sensing cannot be used on those pins while this I²C wiring is active; use suitable remapped pins and matching wiring if home sensing is required. See the [schematic guide](docs/juwei17-schematic.md#c-fram-on-the-rtc-bus).
- **Saved runtime settings:** FRAM settings take precedence over compiled axis defaults. Uploading firmware does not reset those settings, so the active current, microsteps, and steps-per-degree may not match the current `Config.h`. Verify saved settings after firmware changes using the [commissioning procedure](README.md#set-restart-then-verify).

## Validation boundary

The legacy driver can fall back to one-way operation even when an RX pin is configured. A startup log, successful build, or moving motor does not prove that the controller receives valid TMC2209 UART replies; use the [two-way UART check](README.md#checking-uart-communication).

CI checks the firmware build, helper scripts, checksum handling, and application startup in an ESP32 emulator. It does not test a physical controller, TMC2209 UART replies, FRAM persistence, motor current, or mount movement. A successful build or emulator startup is therefore not evidence that a particular board's wiring or saved settings are correct. Follow the README's [commissioning checks](README.md#commissioning) on the actual hardware before movement.
