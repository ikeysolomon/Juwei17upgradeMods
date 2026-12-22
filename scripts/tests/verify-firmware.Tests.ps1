$ErrorActionPreference = "Stop"
$verifier = Join-Path (Split-Path -Parent $PSScriptRoot) "verify-firmware.ps1"
$shell = (Get-Process -Id $PID).Path
$testRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("juwei-verify-test-" + [guid]::NewGuid())
$images = @("OnStepX.ino.bin", "OnStepX.ino.bootloader.bin", "OnStepX.ino.partitions.bin")

function Assert-True($Condition, [string]$Message) {
    if (!$Condition) { throw $Message }
}

function Invoke-Verifier([string]$Directory, [int]$ExpectedExit, [string]$ExpectedText) {
    $previousPreference = $ErrorActionPreference
    try {
        $ErrorActionPreference = "Continue"
        $output = & $shell -NoProfile -ExecutionPolicy Bypass -File $verifier -ImageDirectory $Directory 2>&1
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousPreference
    }
    $text = $output -join "`n"
    Assert-True ($exitCode -eq $ExpectedExit) "Expected exit $ExpectedExit, got $exitCode`: $text"
    Assert-True ($text.Contains($ExpectedText)) "Expected '$ExpectedText', got: $text"
}

# Builds a release-style folder whose SHA256SUMS.txt uses sha256sum's lowercase output.
function New-Release([string]$Name, [string]$Separator = "  ") {
    $directory = Join-Path $testRoot $Name
    New-Item -ItemType Directory -Path $directory | Out-Null
    $lines = foreach ($image in $images) {
        $path = Join-Path $directory $image
        Set-Content -LiteralPath $path -Value "firmware $image"
        (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant() + $Separator + $image
    }
    Set-Content -LiteralPath (Join-Path $directory "SHA256SUMS.txt") -Value $lines
    $directory
}

try {
    New-Item -ItemType Directory -Path $testRoot | Out-Null

    Invoke-Verifier (New-Release "good with spaces") 0 "All 3 checksums match."
    Invoke-Verifier (New-Release "binary marker" " *") 0 "All 3 checksums match."

    $uppercase = New-Release "uppercase hash"
    $sums = Join-Path $uppercase "SHA256SUMS.txt"
    $lines = Get-Content -LiteralPath $sums | ForEach-Object { $_.ToUpperInvariant() }
    Set-Content -LiteralPath $sums -Value $lines
    Invoke-Verifier $uppercase 0 "All 3 checksums match."

    $tampered = New-Release "tampered"
    Add-Content -LiteralPath (Join-Path $tampered "OnStepX.ino.bin") -Value "changed"
    Invoke-Verifier $tampered 1 "MISMATCH    OnStepX.ino.bin"

    $missing = New-Release "missing"
    Remove-Item -LiteralPath (Join-Path $missing "OnStepX.ino.partitions.bin")
    Invoke-Verifier $missing 1 "MISSING     OnStepX.ino.partitions.bin"

    $unlisted = New-Release "unlisted"
    $sums = Join-Path $unlisted "SHA256SUMS.txt"
    Set-Content -LiteralPath $sums -Value (Get-Content -LiteralPath $sums | Where-Object { $_ -notlike "*bootloader*" })
    Invoke-Verifier $unlisted 1 "NOT LISTED  OnStepX.ino.bootloader.bin"

    $duplicate = New-Release "duplicate"
    $sums = Join-Path $duplicate "SHA256SUMS.txt"
    Add-Content -LiteralPath $sums -Value (Get-Content -LiteralPath $sums | Select-Object -First 1)
    Invoke-Verifier $duplicate 1 "lists OnStepX.ino.bin more than once"

    $extra = New-Release "extra"
    $extraFile = Join-Path $extra "notes.txt"
    Set-Content -LiteralPath $extraFile -Value "not firmware"
    Add-Content -LiteralPath (Join-Path $extra "SHA256SUMS.txt") -Value ((Get-FileHash -LiteralPath $extraFile -Algorithm SHA256).Hash.ToLowerInvariant() + "  notes.txt")
    Invoke-Verifier $extra 1 "UNEXPECTED  notes.txt"

    $empty = New-Release "empty sums"
    Set-Content -LiteralPath (Join-Path $empty "SHA256SUMS.txt") -Value ""
    Invoke-Verifier $empty 1 "NOT LISTED"

    $traversal = New-Release "traversal"
    Add-Content -LiteralPath (Join-Path $traversal "SHA256SUMS.txt") -Value ("0" * 64 + "  ../outside.bin")
    Invoke-Verifier $traversal 1 "outside the image directory"

    $malformed = New-Release "malformed"
    Add-Content -LiteralPath (Join-Path $malformed "SHA256SUMS.txt") -Value "not a checksum line"
    Invoke-Verifier $malformed 1 "Unrecognised line"

    $noSums = New-Release "no sums"
    Remove-Item -LiteralPath (Join-Path $noSums "SHA256SUMS.txt")
    Invoke-Verifier $noSums 1 "SHA256SUMS.txt was not found"

    Invoke-Verifier (Join-Path $testRoot "does not exist") 1 "Image directory was not found"
    Write-Output "PASS: matching sums (text and binary markers), mismatched, missing, unlisted, duplicate, unexpected, empty, path-traversal and malformed entries, and missing SHA256SUMS.txt or directory."
}
finally {
    if (Test-Path -LiteralPath $testRoot) {
        Remove-Item -LiteralPath $testRoot -Recurse -Force
    }
}
# Expected-failure cases leave a non-zero $LASTEXITCODE that CI would report as failure.
exit 0
