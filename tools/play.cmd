@echo off
rem Runs play.ps1 without changing the PC execution policy (see play.ps1 for the options).
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0play.ps1" %*
exit /b %errorlevel%
