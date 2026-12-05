<#
.SYNOPSIS
    Syncs this repo to the work in progress, then launches the game.

.DESCRIPTION
    1. Runs play.ps1: switches to the pinned branch (.git\play-pins, added with
       play.cmd <task> -Pin; a numbered menu when 2+ are pinned), else main. Never guesses.
       If that fails (uncommitted changes, offline, ...), it warns and launches what is on disk.
    2. If HEAD differs from the last import (stamp in .godot\last_import_head), re-imports the
       project (--headless --import) so new assets and class_name entries load. This also covers
       pulls or branch switches made outside this script.
    3. Starts the game (or the editor with -Editor) and returns, so the console closes.

    Godot is looked up in this order: -Godot, $env:GODOT, godot on PATH, then
    D:\Godot\lib and %LOCALAPPDATA%\Godot (GUI exe preferred over *_console.exe).

.EXAMPLE
    tools\run.bat                 # full version
    tools\run-demo.bat            # demo (passes -- --demo)
    powershell -ExecutionPolicy Bypass -File tools\run.ps1 -Editor
#>
param(
    [switch]$Demo,
    [switch]$Editor,
    [switch]$NoSync,
    [string]$Godot = $env:GODOT
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot

function Resolve-Godot {
    if ($Godot) {
        if (-not (Test-Path $Godot -PathType Leaf)) {
            throw "Godot not found: $Godot"
        }
        return (Resolve-Path $Godot).Path
    }
    foreach ($name in @('godot', 'godot.exe')) {
        $cmd = Get-Command $name -ErrorAction SilentlyContinue
        if ($cmd) { return $cmd.Source }
    }
    $libRoots = @('D:\Godot\lib', (Join-Path $env:LOCALAPPDATA 'Godot'))
    $found = @()
    foreach ($lib in $libRoots) {
        if (-not (Test-Path $lib)) { continue }
        $found += Get-ChildItem -Path $lib -Filter 'Godot_v*_win64.exe' -File -Recurse -ErrorAction SilentlyContinue
    }
    $gui = $found | Where-Object { $_.Name -notmatch 'console' } | Sort-Object Name -Descending | Select-Object -First 1
    if ($gui) { return $gui.FullName }
    $console = $found | Where-Object { $_.Name -match 'console' } | Sort-Object Name -Descending | Select-Object -First 1
    if ($console) { return $console.FullName }
    throw @"
Godot not found.
Set `$env:GODOT to the editor exe, pass -Godot <path>, or put Godot on PATH.
(Also checks D:\Godot\lib\ and %LOCALAPPDATA%\Godot\)
"@
}

function Get-Head {
    $sha = git -C $Root rev-parse HEAD 2>$null
    if ($LASTEXITCODE -ne 0) { return '' }
    return $sha
}

try {
    $GodotExe = Resolve-Godot

    if (-not $NoSync) {
        $synced = $false
        try {
            & (Join-Path $PSScriptRoot 'play.ps1')
            $synced = ($LASTEXITCODE -eq 0)
        } catch {
            Write-Host $_.Exception.Message -ForegroundColor Yellow
        }
        if (-not $synced) {
            Write-Host 'Could not sync. Launching what is on disk now.' -ForegroundColor Yellow
            Start-Sleep -Seconds 5
        }
    }

    $head = Get-Head
    $stamp = Join-Path $Root '.godot\last_import_head'
    $lastImport = ''
    if (Test-Path $stamp) { $lastImport = (Get-Content $stamp -Raw).Trim() }
    if ((-not $head) -or ($head -ne $lastImport)) {
        Write-Host 'Importing changed files...' -ForegroundColor Cyan
        $import = Start-Process -FilePath $GodotExe -Wait -PassThru -WindowStyle Hidden `
            -ArgumentList @('--headless', '--path', "`"$Root`"", '--import')
        if ($import.ExitCode -eq 0) {
            if ($head) { Set-Content -Path $stamp -Value $head -NoNewline }
        } else {
            Write-Host "Import exited with code $($import.ExitCode); launching anyway." -ForegroundColor Yellow
        }
    }

    $launchArgs = @('--path', "`"$Root`"")
    if ($Editor) { $launchArgs = @('-e') + $launchArgs }
    if ($Demo -and -not $Editor) { $launchArgs += @('--', '--demo') }
    $label = if ($Editor) { 'editor' } elseif ($Demo) { 'demo' } else { 'full' }
    Write-Host "Starting $(Split-Path $Root -Leaf) ($label)" -ForegroundColor Cyan
    Start-Process -FilePath $GodotExe -ArgumentList $launchArgs | Out-Null
    exit 0
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
