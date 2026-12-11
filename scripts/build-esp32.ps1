param(
    [string]$OutputDirectory,
    [string]$CliPath,
    [string]$ConfigFile,
    [string]$UploadPort,
    [string]$ImageDirectory
)

$ErrorActionPreference = "Stop"
$repositoryRoot = Split-Path -Parent $PSScriptRoot
$usePrebuiltImages = ![string]::IsNullOrWhiteSpace($ImageDirectory)
if ($usePrebuiltImages) {
    if (![string]::IsNullOrWhiteSpace($OutputDirectory)) {
        throw "-ImageDirectory and -OutputDirectory cannot be used together."
    }
    if ([string]::IsNullOrWhiteSpace($UploadPort)) {
        throw "-ImageDirectory requires -UploadPort."
    }
    if (!(Test-Path -LiteralPath $ImageDirectory -PathType Container)) {
        throw "Image directory was not found: $ImageDirectory"
    }
    $OutputDirectory = (Resolve-Path -LiteralPath $ImageDirectory).Path
}
if ([string]::IsNullOrWhiteSpace($OutputDirectory)) {
    $OutputDirectory = Join-Path $repositoryRoot "build\esp32"
}
if ([string]::IsNullOrWhiteSpace($CliPath)) {
    $ideCli = Join-Path $env:LOCALAPPDATA "Programs\Arduino IDE\resources\app\lib\backend\resources\arduino-cli.exe"
    if (Test-Path $ideCli) {
        $CliPath = $ideCli
    }
    else {
        $cliCommand = Get-Command arduino-cli.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if (!$cliCommand) {
            $cliCommand = Get-Command arduino-cli -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        }
        if (!$cliCommand) {
            throw "Arduino CLI was not found. Install it with the ESP32 core, add it to PATH, or pass -CliPath."
        }
        $CliPath = $cliCommand.Source
    }
}

$configDirectory = Join-Path $env:LOCALAPPDATA "Arduino15"
$firmware = Join-Path $repositoryRoot "firmware\OnStepX"
$fqbn = "esp32:esp32:esp32:PartitionScheme=huge_app,FlashFreq=80,UploadSpeed=921600"

if (!(Test-Path $CliPath)) {
    throw "Arduino CLI was not found at $CliPath"
}
if (!(Test-Path $firmware)) {
    throw "OnStepX source was not found at $firmware"
}

$configArguments = @("--config-dir", $configDirectory)
if (![string]::IsNullOrWhiteSpace($ConfigFile)) {
    if (!(Test-Path -LiteralPath $ConfigFile -PathType Leaf)) {
        throw "Arduino CLI configuration was not found at $ConfigFile"
    }
    $configArguments = @("--config-file", (Resolve-Path -LiteralPath $ConfigFile).Path)
}

$image = Join-Path $OutputDirectory "OnStepX.ino.bin"
if ((Test-Path -LiteralPath $OutputDirectory) -and !(Test-Path -LiteralPath $OutputDirectory -PathType Container)) {
    throw "Output directory is not a directory: $OutputDirectory"
}

$imageNames = @(
    "OnStepX.ino.bin"
    "OnStepX.ino.bootloader.bin"
    "OnStepX.ino.partitions.bin"
)
$images = $imageNames | ForEach-Object { Join-Path $OutputDirectory $_ }
$sumsFile = Join-Path $OutputDirectory "SHA256SUMS.txt"

if ($usePrebuiltImages) {
    # Prebuilt images are uploaded as supplied; never delete or rebuild them.
    foreach ($outputImage in $images) {
        if (!(Test-Path -LiteralPath $outputImage -PathType Leaf)) {
            throw "Image directory is missing $outputImage"
        }
    }
    $verifier = Join-Path $PSScriptRoot "verify-firmware.ps1"
    $shell = (Get-Process -Id $PID).Path
    & $shell -NoProfile -ExecutionPolicy Bypass -File $verifier -ImageDirectory $OutputDirectory
    if ($LASTEXITCODE -ne 0) {
        throw "Checksum verification failed for $OutputDirectory; not uploading."
    }
    Write-Output "PREBUILT_IMAGE=$image"
}
else {
    foreach ($outputImage in @($images) + $sumsFile) {
        if (Test-Path -LiteralPath $outputImage) {
            if (!(Test-Path -LiteralPath $outputImage -PathType Leaf)) {
                throw "Build output path is not a file: $outputImage"
            }
            Remove-Item -LiteralPath $outputImage -Force
        }
    }

    $arguments = @("compile") + $configArguments + @("--fqbn", $fqbn, "--output-dir", $OutputDirectory, $firmware)
    & $CliPath @arguments
    if ($LASTEXITCODE -ne 0) {
        exit $LASTEXITCODE
    }

    foreach ($outputImage in $images) {
        if (!(Test-Path -LiteralPath $outputImage -PathType Leaf)) {
            throw "Build completed without producing $outputImage"
        }
    }

    # sha256sum format with LF endings, so sha256sum -c and verify-firmware.ps1 both accept it.
    $sums = foreach ($name in $imageNames) {
        "{0}  {1}`n" -f (Get-FileHash -LiteralPath (Join-Path $OutputDirectory $name) -Algorithm SHA256).Hash.ToLowerInvariant(), $name
    }
    $sumsPath = Join-Path (Resolve-Path -LiteralPath $OutputDirectory).Path "SHA256SUMS.txt"
    [System.IO.File]::WriteAllText($sumsPath, ($sums -join ""), (New-Object System.Text.UTF8Encoding $false))

    Write-Output "BUILD_IMAGE=$image"
}

if (![string]::IsNullOrWhiteSpace($UploadPort)) {
    $uploadFqbn = "esp32:esp32:esp32:PartitionScheme=huge_app,FlashFreq=80,UploadSpeed=115200"
    $arguments = @("upload") + $configArguments + @("--fqbn", $uploadFqbn, "--port", $UploadPort, "--input-dir", $OutputDirectory)
    & $CliPath @arguments
    if ($LASTEXITCODE -ne 0) {
        exit $LASTEXITCODE
    }
    Write-Output "UPLOAD_PORT=$UploadPort"
}