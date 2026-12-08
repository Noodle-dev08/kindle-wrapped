<#
.SYNOPSIS
  Run the unit tests with LuaJIT inside WSL Ubuntu (see docs/how-it-works.md D10).

.EXAMPLE
  powershell scripts/test.ps1
  powershell scripts/test.ps1 streak     # only test files whose name contains "streak"
#>
param([string]$Filter = '')
$repo = Split-Path -Parent $PSScriptRoot
Push-Location $repo
try {
    if ($Filter) { wsl.exe -d Ubuntu -- luajit tests/run.lua $Filter }
    else { wsl.exe -d Ubuntu -- luajit tests/run.lua }
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
