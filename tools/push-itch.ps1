<#
.SYNOPSIS
    Uploads the zip made by tools/export/export_windows.ps1 to itch.io with butler.

.DESCRIPTION
    By default the zip goes to the private staging page (shohei-yamashiro/neon-geometry-staging, kept as Draft),
    where nobody but the owner can see it. Check it there first.

    -Production pushes to the live page. Players get the build as soon as the push finishes, so it needs the id of
    an approved approval file in the hub (ops/approvals/A-*.md) and a typed confirmation.

    butler is looked up in this order: -Butler, $env:BUTLER, then butler / butler.exe on PATH.
    Log in once with `butler login` (the key stays in butler's own folder, never in this repository).
    In CI, butler reads the key from the BUTLER_API_KEY secret instead.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tools/push-itch.ps1
    powershell -ExecutionPolicy Bypass -File tools/push-itch.ps1 -DryRun
    powershell -ExecutionPolicy Bypass -File tools/push-itch.ps1 -Production -Approval A-YYYYMMDD-NNN
#>
param(
    [string]$Butler = $env:BUTLER,
    [switch]$Production,
    [string]$Approval,
    [string]$StagingTarget = 'shohei-yamashiro/neon-geometry-staging',
    [string]$ProductionTarget = 'shohei-yamashiro/neon-geometry',
    # Check the live page's channel names with `butler status shohei-yamashiro/neon-geometry` before the first production push.
    [string]$Channel = 'windows',
    # For unattended runs (CI): the version typed in advance instead of at the prompt.
    [string]$ConfirmVersion,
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
if (-not (Test-Path $Zip)) {
    Fail "$Zip not found. Run tools/export/export_windows.ps1 first."
}

if (-not $Butler) {
    $found = Get-Command butler -ErrorAction SilentlyContinue
    if ($found) { $Butler = $found.Source }
}
if (-not $DryRun -and (-not $Butler -or -not (Test-Path $Butler))) {
    Fail 'butler not found. Install it (https://itch.io/docs/butler/), then pass -Butler, set $env:BUTLER or add it to PATH.'
}

$Target = $StagingTarget
if ($Production) {
    if ($Approval -notmatch '^A-\d{8}-\d{3}$') { Fail '-Production needs -Approval A-YYYYMMDD-NNN (an approved file in the hub).' }
    $Target = $ProductionTarget
}
$Dest = "${Target}:${Channel}"

Step "NEON GEOMETRY $Version -> $Dest"
Write-Host "    $Zip ($([math]::Round((Get-Item $Zip).Length / 1MB, 1)) MB)"

if ($Production) {
    Write-Host "This goes to the LIVE page. Players get it as soon as the push finishes. Approval: $Approval" -ForegroundColor Yellow
    $answer = if ($ConfirmVersion) { $ConfirmVersion } else { Read-Host "Type the version ($Version) to continue" }
    if ($answer -ne $Version) { Fail 'Cancelled.' }
}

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
if (-not $Production) { Write-Host '    Open the staging page on itch.io and check the build before the production push.' }
