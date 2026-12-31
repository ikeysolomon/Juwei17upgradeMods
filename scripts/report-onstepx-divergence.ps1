param(
    [string]$ManifestPath = (Join-Path $PSScriptRoot "onstepx-divergence.json"),
    [string]$VendorPath = (Join-Path (Split-Path -Parent $PSScriptRoot) "firmware\OnStepX")
)

$ErrorActionPreference = "Stop"
$manifest = Get-Content -LiteralPath $ManifestPath -Raw | ConvertFrom-Json
if ($manifest.commit -notmatch '^[0-9a-f]{40}$' -or [string]::IsNullOrWhiteSpace($manifest.upstream)) {
    throw "Invalid upstream commit or URL in $ManifestPath"
}
if (!(Test-Path -LiteralPath $VendorPath -PathType Container)) {
    throw "Vendored source directory not found: $VendorPath"
}
$git = (Get-Command git -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
$intentional = New-Object 'System.Collections.Generic.Dictionary[string,object]' ([StringComparer]::Ordinal)
foreach ($entry in $manifest.intentional) {
    if (!$entry.path -or $entry.status -notin @("ADDED", "MODIFIED") -or
        $entry.sha256 -notmatch '^[0-9a-f]{64}$' -or !$entry.reason -or $intentional.ContainsKey($entry.path)) {
        throw "Invalid or duplicate intentional-change entry in $ManifestPath"
    }
    $intentional.Add($entry.path, $entry)
}

function Get-ContentHash([string]$Path) {
    $bytes = [IO.File]::ReadAllBytes($Path)
    if ([Array]::IndexOf($bytes, [byte]0) -lt 0) {
        $normalized = New-Object IO.MemoryStream
        try {
            for ($i = 0; $i -lt $bytes.Length; $i++) {
                if ($bytes[$i] -eq 13 -and $i + 1 -lt $bytes.Length -and $bytes[$i + 1] -eq 10) { continue }
                $normalized.WriteByte($bytes[$i])
            }
            $bytes = $normalized.ToArray()
        }
        finally { $normalized.Dispose() }
    }
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($sha.ComputeHash($bytes))).Replace("-", "").ToLowerInvariant() }
    finally { $sha.Dispose() }
}

function Get-FileMap([string]$Root) {
    $rootPath = [IO.Path]::GetFullPath($Root).TrimEnd([IO.Path]::DirectorySeparatorChar, [IO.Path]::AltDirectorySeparatorChar)
    $map = New-Object 'System.Collections.Generic.Dictionary[string,string]' ([StringComparer]::Ordinal)
    foreach ($file in Get-ChildItem -LiteralPath $rootPath -File -Recurse -Force) {
        $relative = $file.FullName.Substring($rootPath.Length + 1).Replace('\', '/')
        $map.Add($relative, $file.FullName)
    }
    return ,$map
}

$temp = Join-Path ([IO.Path]::GetTempPath()) ("onstepx-report-" + [guid]::NewGuid())
$oldPrompt = $env:GIT_TERMINAL_PROMPT
try {
    New-Item -ItemType Directory -Path $temp | Out-Null
    $repo = Join-Path $temp "repository"
    $snapshot = Join-Path $temp "snapshot"
    New-Item -ItemType Directory -Path $snapshot | Out-Null
    $env:GIT_TERMINAL_PROMPT = "0"
    & $git clone --quiet --no-checkout -- $manifest.upstream $repo
    if ($LASTEXITCODE -ne 0) { throw "Unable to clone upstream; no divergence report is available." }
    $tip = & $git -C $repo rev-parse --verify "refs/remotes/origin/HEAD^{commit}"
    if ($LASTEXITCODE -ne 0) { throw "Unable to determine the upstream default branch tip." }
    & $git -C $repo -c core.autocrlf=false "--work-tree=$snapshot" checkout $manifest.commit -- .
    if ($LASTEXITCODE -ne 0) { throw "Unable to check out pinned upstream commit $($manifest.commit)." }

    $count = & $git -C $repo rev-list --count "$($manifest.commit)..$tip"
    if ($LASTEXITCODE -ne 0) { throw "Unable to compare upstream history." }
    & $git -C $repo merge-base --is-ancestor $manifest.commit $tip
    $ancestor = $LASTEXITCODE
    if ($ancestor -gt 1) { throw "Unable to determine upstream ancestry." }

    Write-Output "Pinned upstream commit: $($manifest.commit)"
    Write-Output "Upstream default branch tip: $tip"
    if ($ancestor -eq 0) {
        Write-Output "Upstream commits since pin: $count"
    }
    else {
        Write-Output "Upstream history diverged or is behind the pin; commits reachable from tip but not pin: $count"
    }
    Write-Output "Vendored differences (CRLF and LF are treated as equivalent for text):"

    $upstreamFiles = Get-FileMap $snapshot
    $vendorFiles = Get-FileMap $VendorPath
    $paths = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
    foreach ($path in $upstreamFiles.Keys) { [void]$paths.Add($path) }
    foreach ($path in $vendorFiles.Keys) { [void]$paths.Add($path) }
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
    $differences = 0
    $failBuild = $false
    foreach ($path in ($paths | Sort-Object)) {
        if (!$upstreamFiles.ContainsKey($path)) { $status = "ADDED" }
        elseif (!$vendorFiles.ContainsKey($path)) { $status = "DELETED" }
        elseif ((Get-FileHash -LiteralPath $upstreamFiles[$path] -Algorithm SHA256).Hash -eq
                (Get-FileHash -LiteralPath $vendorFiles[$path] -Algorithm SHA256).Hash) { continue }
        elseif ((Get-ContentHash $upstreamFiles[$path]) -eq (Get-ContentHash $vendorFiles[$path])) { continue }
        else { $status = "MODIFIED" }
        $differences++
        if ($intentional.ContainsKey($path)) {
            [void]$seen.Add($path)
            $entry = $intentional[$path]
            if ($status -eq $entry.status -and (Get-ContentHash $vendorFiles[$path]) -eq $entry.sha256) {
                Write-Output "INTENTIONAL $status $path - $($entry.reason)"
            }
            else {
                Write-Output "REVIEW $status $path - documented change differs from its reviewed fingerprint: $($entry.reason)"
                if ($entry.failOnReview -eq $true) { $failBuild = $true }
                if ($status -ne "DELETED") {
                    Write-Output "  Current normalized SHA256: $(Get-ContentHash $vendorFiles[$path])"
                }
            }
        }
        else {
            Write-Output "REVIEW $status $path - not classified as an intentional JUWEI17 change"
        }
    }
    foreach ($entry in $manifest.intentional) {
        if (!$seen.Contains($entry.path)) {
            Write-Output "REVIEW MISSING CHANGE $($entry.path) - no longer differs from the pin: $($entry.reason)"
            if ($entry.failOnReview -eq $true) { $failBuild = $true }
        }
    }
    Write-Output "Total differing files: $differences"
    if ($failBuild) { throw "A required JUWEI17 firmware customization drifted; review the divergence report before merging or releasing." }
}
finally {
    $env:GIT_TERMINAL_PROMPT = $oldPrompt
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Recurse -Force }
}
