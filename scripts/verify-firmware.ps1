param(
    [Parameter(Mandatory = $true)]
    [string]$ImageDirectory
)

$ErrorActionPreference = "Stop"
$requiredImages = @("OnStepX.ino.bin", "OnStepX.ino.bootloader.bin", "OnStepX.ino.partitions.bin")

if (!(Test-Path -LiteralPath $ImageDirectory -PathType Container)) {
    throw "Image directory was not found: $ImageDirectory"
}
$sumsFile = Join-Path $ImageDirectory "SHA256SUMS.txt"
if (!(Test-Path -LiteralPath $sumsFile -PathType Leaf)) {
    throw "SHA256SUMS.txt was not found in $ImageDirectory"
}

$expected = @{}
foreach ($line in Get-Content -LiteralPath $sumsFile) {
    if ([string]::IsNullOrWhiteSpace($line)) { continue }
    # sha256sum format: 64 hex digits, a space, then a space (text) or '*' (binary) before the name.
    if ($line.Trim() -notmatch '^([0-9A-Fa-f]{64}) [ *](.+)$') {
        throw "Unrecognised line in SHA256SUMS.txt: $line"
    }
    $hash = $Matches[1].ToLowerInvariant()
    $name = $Matches[2]
    if ($name -match '[\\/:]' -or $name -eq '..') {
        throw "SHA256SUMS.txt lists a path outside the image directory: $name"
    }
    if ($expected.ContainsKey($name)) {
        throw "SHA256SUMS.txt lists $name more than once"
    }
    $expected[$name] = $hash
}

$failed = 0
foreach ($name in $requiredImages) {
    if (!$expected.ContainsKey($name)) {
        Write-Output "NOT LISTED  $name"
        $failed++
    }
}
foreach ($name in ($expected.Keys | Sort-Object)) {
    $path = Join-Path $ImageDirectory $name
    if ($requiredImages -notcontains $name) {
        # Releases list exactly the three images; anything else means the wrong or altered SHA256SUMS.txt.
        Write-Output "UNEXPECTED  $name"
        $failed++
    }
    elseif (!(Test-Path -LiteralPath $path -PathType Leaf)) {
        Write-Output "MISSING     $name"
        $failed++
    }
    elseif ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant() -ne $expected[$name]) {
        Write-Output "MISMATCH    $name"
        $failed++
    }
    else {
        Write-Output "OK          $name"
    }
}

if ($failed -gt 0) {
    Write-Output "FAILED: $failed problem(s). Do not flash these files."
    exit 1
}
Write-Output "All $($expected.Count) checksums match."
