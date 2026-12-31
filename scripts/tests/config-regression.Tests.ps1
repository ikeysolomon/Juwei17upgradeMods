$ErrorActionPreference = "Stop"

$configPath = Join-Path (Split-Path -Parent $PSScriptRoot) "..\firmware\OnStepX\Config.h"
$configPath = [System.IO.Path]::GetFullPath($configPath)
$guidePath = [System.IO.Path]::GetFullPath((Join-Path (Split-Path -Parent $PSScriptRoot) "..\firmware\OnStepX\src\telescope\mount\guide\Guide.cpp"))
$extendedConfigPath = [System.IO.Path]::GetFullPath((Join-Path (Split-Path -Parent $PSScriptRoot) "..\firmware\OnStepX\Extended.config.h"))

function Assert-True($Condition, [string]$Message) {
    if (!$Condition) { throw $Message }
}

if (!(Test-Path -LiteralPath $configPath -PathType Leaf)) {
    throw "JUWEI17 firmware Config.h was not found: $configPath"
}

$config = [System.IO.File]::ReadAllText($configPath)
$expected = [ordered]@{
    PINMAP = "JUWEI17"
    AXIS1_REVERSE = "ON"
    NV_DRIVER = "NV_MB85RC64"
    AXIS1_DRIVER_MODEL = "TMC2209"
    AXIS1_DRIVER_UART = "ON"
    AXIS1_STEPS_PER_DEGREE = "7184.222"
    AXIS1_DRIVER_MICROSTEPS = "16"
    AXIS1_DRIVER_IHOLD = "500"
    AXIS1_DRIVER_IRUN = "1200"
    AXIS1_DRIVER_DECAY = "SPREADCYCLE"
    AXIS2_REVERSE = "ON"
    AXIS2_DRIVER_MODEL = "TMC2209"
    AXIS2_DRIVER_UART = "ON"
    AXIS2_STEPS_PER_DEGREE = "7184.222"
    AXIS2_DRIVER_MICROSTEPS = "16"
    AXIS2_DRIVER_IHOLD = "500"
    AXIS2_DRIVER_IRUN = "1200"
    AXIS2_DRIVER_DECAY = "SPREADCYCLE"
}

foreach ($entry in $expected.GetEnumerator()) {
    $name = [regex]::Escape($entry.Key)
    $matches = [regex]::Matches(
        $config,
        "(?m)^\s*#\s*define\s+$name\s+(\S+)"
    )

    Assert-True ($matches.Count -eq 1) "Expected exactly one active #define for $($entry.Key); found $($matches.Count)."
    $actual = $matches[0].Groups[1].Value
    Assert-True ($actual -ceq $entry.Value) "$($entry.Key) must be '$($entry.Value)', found '$actual'."
}

foreach ($path in @($guidePath, $extendedConfigPath)) {
    if (!(Test-Path -LiteralPath $path -PathType Leaf)) {
        throw "Required JUWEI17 configuration source was not found: $path"
    }
}

$guide = [System.IO.File]::ReadAllText($guidePath)
foreach ($axis in @("axis1RateSelect", "axis2RateSelect")) {
    $name = [regex]::Escape($axis)
    $matches = [regex]::Matches($guide, "(?m)^\s*settings\.$name\s*=\s*GR_1X\s*;")
    Assert-True ($matches.Count -eq 1) "Guide.cpp must set settings.$axis to GR_1X exactly once; found $($matches.Count)."
}

$extendedConfig = [System.IO.File]::ReadAllText($extendedConfigPath)
$uartMatches = [regex]::Matches($extendedConfig, "(?m)^\s*#\s*define\s+SERIAL_TMC_HARDWARE_UART\s*$")
Assert-True ($uartMatches.Count -eq 1) "Extended.config.h must define SERIAL_TMC_HARDWARE_UART exactly once; found $($uartMatches.Count)."

Write-Output "PASS: JUWEI17 board, FRAM, both reversed axes, 1x manual guide rates, hardware TMC UART, both TMC2209 axes, steps/degree, microsteps, current limits and SpreadCycle configuration."
exit 0
