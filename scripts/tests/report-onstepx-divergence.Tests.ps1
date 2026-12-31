$ErrorActionPreference = "Stop"
$report = Join-Path (Split-Path -Parent $PSScriptRoot) "report-onstepx-divergence.ps1"
$shell = (Get-Process -Id $PID).Path
$git = (Get-Command git -CommandType Application | Select-Object -First 1).Source
$root = Join-Path ([IO.Path]::GetTempPath()) ("onstepx-report-test-" + [guid]::NewGuid())
$upstream = Join-Path $root "upstream"
$vendor = Join-Path $root "vendor"
$manifestPath = Join-Path $root "manifest.json"

function Assert-Contains([string]$Text, [string]$Expected) {
    if (!$Text.Contains($Expected)) { throw "Expected '$Expected' in:`n$Text" }
}

function Invoke-Report([int]$ExpectedExit) {
    $previous = $ErrorActionPreference
    try {
        $ErrorActionPreference = "Continue"
        $output = & $shell -NoProfile -File $report -ManifestPath $manifestPath -VendorPath $vendor 2>&1
        $code = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = $previous }
    $text = $output -join "`n"
    if ($code -ne $ExpectedExit) { throw "Expected exit $ExpectedExit, got $code`:`n$text" }
    return $text
}

function Write-Ascii([string]$Path, [string]$Value) {
    [IO.File]::WriteAllText($Path, $Value, [Text.Encoding]::ASCII)
}

try {
    New-Item -ItemType Directory -Path $upstream, $vendor | Out-Null
    & $git -C $upstream init --quiet
    & $git -C $upstream symbolic-ref HEAD refs/heads/main
    & $git -C $upstream config user.name "Report test"
    & $git -C $upstream config user.email "report-test@example.invalid"
    & $git -C $upstream config commit.gpgsign false
    & $git -C $upstream config core.autocrlf false
    Write-Ascii (Join-Path $upstream "guide.txt") "upstream`n"
    Write-Ascii (Join-Path $upstream "deleted.txt") "deleted`n"
    Write-Ascii (Join-Path $upstream "line-endings.txt") "same`n"
    Write-Ascii (Join-Path $upstream "critical.txt") "upstream baseline`n"
    & $git -C $upstream add .
    & $git -C $upstream commit --quiet -m "Pinned"
    if ($LASTEXITCODE -ne 0) { throw "Unable to create upstream fixture" }
    $pin = & $git -C $upstream rev-parse HEAD
    Write-Ascii (Join-Path $vendor "guide.txt") "intentional`n"
    Write-Ascii (Join-Path $vendor "line-endings.txt") "same`r`n"
    Write-Ascii (Join-Path $vendor "added.txt") "unclassified`n"
    Write-Ascii (Join-Path $vendor "board.txt") "board`n"
    Write-Ascii (Join-Path $vendor "critical.txt") "reviewed customization`n"
    $guideHash = (Get-FileHash -LiteralPath (Join-Path $vendor "guide.txt") -Algorithm SHA256).Hash.ToLowerInvariant()
    $boardHash = (Get-FileHash -LiteralPath (Join-Path $vendor "board.txt") -Algorithm SHA256).Hash.ToLowerInvariant()
    $criticalHash = (Get-FileHash -LiteralPath (Join-Path $vendor "critical.txt") -Algorithm SHA256).Hash.ToLowerInvariant()
    $manifest = @{
        upstream = $upstream
        commit = $pin
        intentional = @(
            @{ path = "guide.txt"; status = "MODIFIED"; sha256 = $guideHash; reason = "guide rate" },
            @{ path = "board.txt"; status = "ADDED"; sha256 = $boardHash; reason = "board pinmap" },
            @{ path = "critical.txt"; status = "MODIFIED"; sha256 = $criticalHash; reason = "required firmware setting"; failOnReview = $true }
        )
    }
    $manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $manifestPath -Encoding UTF8

    $text = Invoke-Report 0
    Assert-Contains $text "Upstream commits since pin: 0"
    Assert-Contains $text "INTENTIONAL MODIFIED guide.txt - guide rate"
    Assert-Contains $text "INTENTIONAL ADDED board.txt - board pinmap"
    Assert-Contains $text "REVIEW DELETED deleted.txt"
    Assert-Contains $text "REVIEW ADDED added.txt"
    Assert-Contains $text "INTENTIONAL MODIFIED critical.txt - required firmware setting"
    Assert-Contains $text "Total differing files: 5"
    if ($text.Contains("line-endings.txt")) { throw "Line endings alone should not be reported." }

    Write-Ascii (Join-Path $vendor "critical.txt") "unreviewed customization drift`n"
    $text = Invoke-Report 1
    Assert-Contains $text "REVIEW MODIFIED critical.txt - documented change differs"
    Assert-Contains $text "A required JUWEI17 firmware customization drifted"
    Write-Ascii (Join-Path $vendor "critical.txt") "reviewed customization`n"

    Write-Ascii (Join-Path $upstream "new.txt") "new upstream commit`n"
    & $git -C $upstream add .
    & $git -C $upstream commit --quiet -m "New upstream commit"
    if ($LASTEXITCODE -ne 0) { throw "Unable to advance upstream fixture" }
    Write-Ascii (Join-Path $vendor "guide.txt") "additional local edit`n"
    Remove-Item -LiteralPath (Join-Path $vendor "board.txt")
    $text = Invoke-Report 0
    Assert-Contains $text "Upstream commits since pin: 1"
    Assert-Contains $text "REVIEW MODIFIED guide.txt - documented change differs"
    Assert-Contains $text "Current normalized SHA256:"
    Assert-Contains $text "REVIEW MISSING CHANGE board.txt"

    Write-Ascii (Join-Path $vendor "guide.txt") "upstream`n"
    $text = Invoke-Report 0
    Assert-Contains $text "REVIEW MISSING CHANGE guide.txt"

    & $git -C $upstream tag keep-pin $pin
    $tree = & $git -C $upstream write-tree
    $unrelatedTip = & $git -C $upstream commit-tree $tree -m "Rewritten upstream"
    & $git -C $upstream update-ref refs/heads/main $unrelatedTip
    if ($LASTEXITCODE -ne 0) { throw "Unable to rewrite upstream fixture" }
    $text = Invoke-Report 0
    Assert-Contains $text "Upstream history diverged or is behind the pin"
    Assert-Contains $text "commits reachable from tip but not pin: 1"

    $manifest.commit = "0000000000000000000000000000000000000000"
    $manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $manifestPath -Encoding UTF8
    $text = Invoke-Report 1
    Assert-Contains $text "Unable to check out pinned upstream commit"

    $manifest.commit = $pin
    $manifest.upstream = Join-Path $root "nonexistent"
    $manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $manifestPath -Encoding UTF8
    $text = Invoke-Report 1
    Assert-Contains $text "Unable to clone upstream"
    Write-Output "PASS: upstream history and rewrite, additions, deletions, reviewed and changed customizations, critical drift failure, missing changes, line endings, invalid pin, and upstream failure."
}
finally {
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
exit 0
