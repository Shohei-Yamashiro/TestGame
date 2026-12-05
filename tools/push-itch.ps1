<#
.SYNOPSIS
    Uploads the zip made by tools/export/export_windows.ps1 to itch.io with butler.

.DESCRIPTION
    There is one page, shohei-yamashiro/neon-geometry, and no separate staging page (the game is free;
    owner's call 2026-12-05). Until the page is made public it stays Draft, so a push there is the check.
    Once the page is public, players get a pushed build straight away, so push only builds meant for release.
    Making the page public is the owner's step, after the hub's approval file (ops/approvals/) is approved.

    butler is looked up in this order: -Butler, $env:BUTLER, then butler / butler.exe on PATH.
    Log in once with `butler login` (the key stays in butler's own folder, never in this repository).
    In CI, butler reads the key from the BUTLER_API_KEY secret instead.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tools/push-itch.ps1
    powershell -ExecutionPolicy Bypass -File tools/push-itch.ps1 -DryRun
#>
param(
    [string]$Butler = $env:BUTLER,
    [string]$Target = 'shohei-yamashiro/neon-geometry',
    [string]$Channel = 'windows',
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
function Step([string]$Message) { Write-Host "==> $Message" -ForegroundColor Cyan }
function Fail([string]$Message) { Write-Host "ERROR: $Message" -ForegroundColor Red; exit 1 }

$Root = Split-Path -Parent $PSScriptRoot

$match = Select-String -Path (Join-Path $Root 'project.godot') -Pattern '^config/version="([^"]+)"'
if (-not $match) { Fail 'config/version is not set in project.godot' }
$Version = $match.Matches[0].Groups[1].Value

$Zip = Join-Path $Root "dist/releases/$Version/NEON_GEOMETRY-$Version-windows.zip"
if (-not (Test-Path $Zip)) { Fail "$Zip not found. Run tools/export/export_windows.ps1 first." }

if (-not $Butler) {
    $found = Get-Command butler -ErrorAction SilentlyContinue
    if ($found) { $Butler = $found.Source }
}
if (-not $DryRun -and (-not $Butler -or -not (Test-Path $Butler))) {
    Fail 'butler not found. Install it (https://itch.io/docs/butler/), then pass -Butler, set $env:BUTLER or add it to PATH.'
}

$Dest = "${Target}:${Channel}"
Step "NEON GEOMETRY $Version -> $Dest"
Write-Host "    $Zip ($([math]::Round((Get-Item $Zip).Length / 1MB, 1)) MB)"

$arguments = @('push', $Zip, $Dest, '--userversion', $Version)
if ($DryRun) {
    Step 'Dry run (nothing uploaded)'
    Write-Host "    butler $($arguments -join ' ')"
    exit 0
}

Step 'Pushing'
& $Butler @arguments
if ($LASTEXITCODE -ne 0) { Fail "butler push failed (exit $LASTEXITCODE)" }

Step 'Done'
Write-Host "    Check: butler status $Target"
