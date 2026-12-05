#!/usr/bin/env bash
# Entry point with the hub's usual shape (tests/run_tests.sh <godot>).
# The real runner is tests/run_tests.ps1 (also used by CI); this only forwards to it via PowerShell 7.
# Usage: tests/run_tests.sh <path-to-godot-binary> [extra run_tests.ps1 options, e.g. -Quick]
set -euo pipefail

godot="${1:?usage: tests/run_tests.sh <godot> [-Quick|...]}"
shift
cd "$(dirname "$0")/.."

if command -v pwsh >/dev/null 2>&1; then
	shell=pwsh
elif command -v powershell.exe >/dev/null 2>&1; then
	shell=powershell.exe
else
	echo "PowerShell (pwsh) is required: tests/run_tests.ps1 is the test runner." >&2
	exit 2
fi
exec "$shell" -NoProfile -ExecutionPolicy Bypass -File tests/run_tests.ps1 -Godot "$godot" "$@"
