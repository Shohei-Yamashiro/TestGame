@echo off
rem Developer launch of the full version: syncs to the work in progress (run.ps1), then starts Godot.
cd /d "%~dp0.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0run.ps1" %*
if errorlevel 1 (
  echo.
  echo Failed to start. See the message above.
  pause
)
