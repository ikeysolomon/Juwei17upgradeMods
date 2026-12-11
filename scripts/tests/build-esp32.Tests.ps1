$ErrorActionPreference = "Stop"
$helper = Join-Path (Split-Path -Parent $PSScriptRoot) "build-esp32.ps1"
$shell = (Get-Process -Id $PID).Path
$testRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("juwei-build-test-" + [guid]::NewGuid())
$savedEnvironment = @{}
foreach ($name in @("TEMP", "JUWEI_TEST_LOG", "JUWEI_TEST_FAIL", "JUWEI_TEST_SKIP_OUTPUT")) {
    $savedEnvironment[$name] = [Environment]::GetEnvironmentVariable($name, "Process")
}

function Assert-True($Condition, [string]$Message) {
    if (!$Condition) { throw $Message }
}

function Invoke-Helper([string[]]$Options, [int]$ExpectedExit = 0, [string]$ExpectedError) {
    if (Test-Path -LiteralPath $env:JUWEI_TEST_LOG) {
        Remove-Item -LiteralPath $env:JUWEI_TEST_LOG
    }
    $previousPreference = $ErrorActionPreference
    try {
        # Windows PowerShell turns native stderr into error records, including expected failures.
        $ErrorActionPreference = "Continue"
        $output = & $shell -NoProfile -File $helper -CliPath $fakeCli @Options 2>&1
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousPreference
    }
    Assert-True ($exitCode -eq $ExpectedExit) "Expected exit $ExpectedExit, got $exitCode`: $output"
    if ($ExpectedError) {
        Assert-True (($output -join "`n").Contains($ExpectedError)) "Expected error '$ExpectedError', got: $output"
    }
    if (Test-Path -LiteralPath $env:JUWEI_TEST_LOG) {
        Get-Content -LiteralPath $env:JUWEI_TEST_LOG | ForEach-Object {
            ,(ConvertFrom-Json $_)
        }
    }
}

try {
    New-Item -ItemType Directory -Path $testRoot | Out-Null
    $env:TEMP = $testRoot
    $env:JUWEI_TEST_LOG = Join-Path $testRoot "calls.jsonl"
    $env:JUWEI_TEST_FAIL = ""
    $env:JUWEI_TEST_SKIP_OUTPUT = ""
    $mock = Join-Path $testRoot "fake cli.ps1"
    $fakeCli = Join-Path $testRoot "arduino-cli.cmd"
    @'
@($args) | ConvertTo-Json -Compress | Add-Content -LiteralPath $env:JUWEI_TEST_LOG
if ($args[0] -eq $env:JUWEI_TEST_FAIL) { exit 23 }
if ($args[0] -eq "compile") {
    $index = [Array]::IndexOf($args, "--output-dir")
    $directory = $args[$index + 1]
    New-Item -ItemType Directory -Path $directory -Force | Out-Null
    foreach ($fileName in @("OnStepX.ino.bin", "OnStepX.ino.bootloader.bin", "OnStepX.ino.partitions.bin")) {
        if ($env:JUWEI_TEST_SKIP_OUTPUT -ne $fileName) {
            Set-Content -LiteralPath (Join-Path $directory $fileName) -Value "mock firmware"
        }
    }
}
exit 0
'@ | Set-Content -LiteralPath $mock
    "@echo off`r`n`"$shell`" -NoProfile -File `"$mock`" %*`r`nexit /b %errorlevel%" |
        Set-Content -LiteralPath $fakeCli

    $legacyDirectory = Join-Path $testRoot "arduino-cli-cfg"
    New-Item -ItemType Directory -Path $legacyDirectory | Out-Null
    Set-Content -LiteralPath (Join-Path $legacyDirectory "arduino-cli.yaml") -Value "invalid: ["
    $imageDirectory = Join-Path $testRoot "output with spaces"

    $calls = @(Invoke-Helper -Options @("-OutputDirectory", $imageDirectory))
    Assert-True ($calls.Count -eq 1 -and $calls[0][0] -eq "compile") "Default mode must only compile."
    Assert-True ($calls[0] -contains "--config-dir") "Default Arduino15 selection was lost."
    Assert-True ($calls[0] -notcontains "--config-file") "An unrelated TEMP configuration was loaded."
    Assert-True (Test-Path -LiteralPath (Join-Path $imageDirectory "OnStepX.ino.bin")) "Compile output path was not preserved."
    $generatedSums = [System.IO.File]::ReadAllText((Join-Path $imageDirectory "SHA256SUMS.txt"))
    $expectedSums = (@("OnStepX.ino.bin", "OnStepX.ino.bootloader.bin", "OnStepX.ino.partitions.bin") | ForEach-Object {
        "{0}  {1}`n" -f (Get-FileHash -LiteralPath (Join-Path $imageDirectory $_) -Algorithm SHA256).Hash.ToLowerInvariant(), $_
    }) -join ""
    Assert-True ($generatedSums -eq $expectedSums) "A successful build must write SHA256SUMS.txt in sha256sum format with LF endings."

    $calls = @(Invoke-Helper -Options @("-OutputDirectory", $imageDirectory, "-UploadPort", "COM42"))
    Assert-True ($calls.Count -eq 2) "Default configuration must support upload."
    foreach ($call in $calls) {
        $index = [Array]::IndexOf($call, "--config-dir")
        Assert-True ($index -ge 0 -and $call[$index + 1] -eq (Join-Path $env:LOCALAPPDATA "Arduino15")) "Default configuration was not reused."
        Assert-True ($call -notcontains "--config-file") "Upload loaded an unrelated TEMP configuration."
    }

    $config = Join-Path $testRoot "custom config.yaml"
    Set-Content -LiteralPath $config -Value "board_manager: {}"
    $options = @("-OutputDirectory", $imageDirectory, "-ConfigFile", $config, "-UploadPort", "COM42")
    $calls = @(Invoke-Helper -Options $options)
    Assert-True ($calls.Count -eq 2 -and $calls[0][0] -eq "compile" -and $calls[1][0] -eq "upload") "Build/upload ordering is wrong."
    foreach ($call in $calls) {
        $index = [Array]::IndexOf($call, "--config-file")
        Assert-True ($index -ge 0 -and $call[$index + 1] -eq $config) "Custom configuration was not reused."
        Assert-True ($call -notcontains "--config-dir") "Default config directory overrides the explicit file."
    }
    $upload = $calls[1]
    Assert-True ($upload[[Array]::IndexOf($upload, "--input-dir") + 1] -eq $imageDirectory) "Upload used a different image directory."
    Assert-True ($upload[[Array]::IndexOf($upload, "--port") + 1] -eq "COM42") "Upload port was not passed."
    Assert-True (($upload | Where-Object { $_ -like "*UploadSpeed=115200" }).Count -eq 1) "Upload speed was not preserved."

    $env:JUWEI_TEST_FAIL = "compile"
    $calls = @(Invoke-Helper -Options $options -ExpectedExit 23)
    Assert-True ($calls.Count -eq 1 -and $calls[0][0] -eq "compile") "A failed compile must not upload an old image."

    $env:JUWEI_TEST_FAIL = "upload"
    $calls = @(Invoke-Helper -Options $options -ExpectedExit 23)
    Assert-True ($calls.Count -eq 2) "Upload failure was not exercised."

    $env:JUWEI_TEST_FAIL = ""
    $env:JUWEI_TEST_SKIP_OUTPUT = "OnStepX.ino.bin"
    $missingImageDirectory = Join-Path $testRoot "output without binary"
    $calls = @(Invoke-Helper -Options @("-OutputDirectory", $missingImageDirectory, "-UploadPort", "COM42") -ExpectedExit 1 -ExpectedError "Build completed without producing")
    Assert-True ($calls.Count -eq 1 -and $calls[0][0] -eq "compile") "A successful compile without a binary must not upload."

    $staleImage = Join-Path $missingImageDirectory "OnStepX.ino.bin"
    $staleSums = Join-Path $missingImageDirectory "SHA256SUMS.txt"
    Set-Content -LiteralPath $staleImage -Value "stale firmware"
    Set-Content -LiteralPath $staleSums -Value "stale checksums"
    $calls = @(Invoke-Helper -Options @("-OutputDirectory", $missingImageDirectory, "-UploadPort", "COM42") -ExpectedExit 1 -ExpectedError "Build completed without producing")
    Assert-True ($calls.Count -eq 1 -and $calls[0][0] -eq "compile") "A successful compile without a new binary must not upload a stale image."
    Assert-True (!(Test-Path -LiteralPath $staleImage)) "The stale binary was not removed."
    Assert-True (!(Test-Path -LiteralPath $staleSums)) "The stale SHA256SUMS.txt was not removed."
    $env:JUWEI_TEST_SKIP_OUTPUT = ""

    Set-Content -LiteralPath $staleImage -Value "stale firmware"
    $lockedImage = [System.IO.File]::Open($staleImage, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
    try {
        $calls = @(Invoke-Helper -Options @("-OutputDirectory", $missingImageDirectory, "-UploadPort", "COM42") -ExpectedExit 1)
        Assert-True ($calls.Count -eq 0) "Failure to remove a locked binary must stop before compilation or upload."
    }
    finally {
        $lockedImage.Dispose()
    }
    Assert-True ((Get-Content -LiteralPath $staleImage -Raw).Trim() -eq "stale firmware") "The locked binary was unexpectedly changed."

    foreach ($fileName in @("OnStepX.ino.bootloader.bin", "OnStepX.ino.partitions.bin")) {
        $partialDirectory = Join-Path $testRoot ("missing " + $fileName)
        New-Item -ItemType Directory -Path $partialDirectory | Out-Null
        $staleOutput = Join-Path $partialDirectory $fileName
        Set-Content -LiteralPath $staleOutput -Value "stale firmware"
        $env:JUWEI_TEST_SKIP_OUTPUT = $fileName
        $calls = @(Invoke-Helper -Options @("-OutputDirectory", $partialDirectory, "-UploadPort", "COM42") -ExpectedExit 1 -ExpectedError "Build completed without producing")
        Assert-True ($calls.Count -eq 1 -and $calls[0][0] -eq "compile") "A build missing $fileName must not upload."
        Assert-True (!(Test-Path -LiteralPath $staleOutput)) "The stale $fileName was not removed."
    }
    $env:JUWEI_TEST_SKIP_OUTPUT = ""

    $fileOutputPath = Join-Path $testRoot "output is a file"
    Set-Content -LiteralPath $fileOutputPath -Value "preserve this file"
    $calls = @(Invoke-Helper -Options @("-OutputDirectory", $fileOutputPath, "-UploadPort", "COM42") -ExpectedExit 1 -ExpectedError "Output directory is not a directory")
    Assert-True ($calls.Count -eq 0) "A file used as the output directory must fail before invoking the CLI."
    Assert-True ((Get-Content -LiteralPath $fileOutputPath -Raw).Trim() -eq "preserve this file") "The invalid output path was unexpectedly changed."

    $directoryOutputPath = Join-Path $testRoot "binary is a directory"
    $binaryDirectory = Join-Path $directoryOutputPath "OnStepX.ino.bin"
    New-Item -ItemType Directory -Path $binaryDirectory -Force | Out-Null
    $calls = @(Invoke-Helper -Options @("-OutputDirectory", $directoryOutputPath, "-UploadPort", "COM42") -ExpectedExit 1 -ExpectedError "Build output path is not a file")
    Assert-True ($calls.Count -eq 0) "A directory used as a binary path must fail before invoking the CLI."
    Assert-True (Test-Path -LiteralPath $binaryDirectory -PathType Container) "The directory occupying the binary path was unexpectedly removed."

    $calls = @(Invoke-Helper -Options @("-ConfigFile", (Join-Path $testRoot "missing.yaml")) -ExpectedExit 1)
    Assert-True ($calls.Count -eq 0) "Missing configuration must fail before invoking the CLI."

    $artifactDirectory = Join-Path $testRoot "downloaded artifact"
    New-Item -ItemType Directory -Path $artifactDirectory | Out-Null
    $artifactNames = @("OnStepX.ino.bin", "OnStepX.ino.bootloader.bin", "OnStepX.ino.partitions.bin")
    foreach ($fileName in $artifactNames) {
        Set-Content -LiteralPath (Join-Path $artifactDirectory $fileName) -Value "artifact firmware"
    }
    $artifactSums = Join-Path $artifactDirectory "SHA256SUMS.txt"
    $calls = @(Invoke-Helper -Options @("-ImageDirectory", $artifactDirectory, "-UploadPort", "COM42") -ExpectedExit 1 -ExpectedError "SHA256SUMS.txt was not found")
    Assert-True ($calls.Count -eq 0) "A prebuilt image set without SHA256SUMS.txt must not be uploaded."

    $artifactNames | ForEach-Object {
        "{0}  {1}" -f (Get-FileHash -LiteralPath (Join-Path $artifactDirectory $_) -Algorithm SHA256).Hash.ToLowerInvariant(), $_
    } | Set-Content -LiteralPath $artifactSums
    $goodImage = Get-Content -LiteralPath (Join-Path $artifactDirectory "OnStepX.ino.bin") -Raw
    Set-Content -LiteralPath (Join-Path $artifactDirectory "OnStepX.ino.bin") -Value "tampered firmware"
    $calls = @(Invoke-Helper -Options @("-ImageDirectory", $artifactDirectory, "-UploadPort", "COM42") -ExpectedExit 1 -ExpectedError "Checksum verification failed")
    Assert-True ($calls.Count -eq 0) "A prebuilt image set with a checksum mismatch must not be uploaded."
    Set-Content -LiteralPath (Join-Path $artifactDirectory "OnStepX.ino.bin") -Value $goodImage -NoNewline

    $calls = @(Invoke-Helper -Options @("-ImageDirectory", $artifactDirectory, "-UploadPort", "COM42"))
    Assert-True ($calls.Count -eq 1 -and $calls[0][0] -eq "upload") "A prebuilt image must be uploaded without compiling."
    Assert-True ($calls[0][[Array]::IndexOf($calls[0], "--input-dir") + 1] -eq $artifactDirectory) "Prebuilt upload used a different image directory."
    Assert-True ($calls[0][[Array]::IndexOf($calls[0], "--port") + 1] -eq "COM42") "Prebuilt upload port was not passed."
    Assert-True (($calls[0] | Where-Object { $_ -like "*UploadSpeed=115200" }).Count -eq 1) "Prebuilt upload speed was not preserved."
    Assert-True ((Get-Content -LiteralPath (Join-Path $artifactDirectory "OnStepX.ino.bin") -Raw).Trim() -eq "artifact firmware") "The prebuilt image was changed."

    $calls = @(Invoke-Helper -Options @("-ImageDirectory", $artifactDirectory) -ExpectedExit 1 -ExpectedError "-ImageDirectory requires -UploadPort")
    Assert-True ($calls.Count -eq 0) "A prebuilt image without a port must not invoke the CLI."
    $calls = @(Invoke-Helper -Options @("-ImageDirectory", $artifactDirectory, "-OutputDirectory", $imageDirectory, "-UploadPort", "COM42") -ExpectedExit 1 -ExpectedError "cannot be used together")
    Assert-True ($calls.Count -eq 0) "Conflicting image and output directories must not invoke the CLI."

    Remove-Item -LiteralPath (Join-Path $artifactDirectory "OnStepX.ino.partitions.bin")
    $calls = @(Invoke-Helper -Options @("-ImageDirectory", $artifactDirectory, "-UploadPort", "COM42") -ExpectedExit 1 -ExpectedError "Image directory is missing")
    Assert-True ($calls.Count -eq 0) "An incomplete prebuilt image set must not be uploaded."
    Assert-True (Test-Path -LiteralPath (Join-Path $artifactDirectory "OnStepX.ino.bin")) "An incomplete prebuilt image set was modified."
    Write-Output "PASS: build/upload configuration, paths with spaces, failure propagation, missing/stale/locked binaries, required firmware outputs, generated checksums, invalid output paths, missing configuration, and checksum-gated prebuilt image upload."
}
finally {
    foreach ($name in $savedEnvironment.Keys) {
        [Environment]::SetEnvironmentVariable($name, $savedEnvironment[$name], "Process")
    }
    if (Test-Path -LiteralPath $testRoot) {
        Remove-Item -LiteralPath $testRoot -Recurse -Force
    }
}
# Expected-failure cases leave a non-zero $LASTEXITCODE that CI would report as failure.
exit 0
