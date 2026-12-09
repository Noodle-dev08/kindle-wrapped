<#
.SYNOPSIS
  Copy koreader/crash.log from the Kindle into fixtures/private/logs/
  (gitignored: the log can contain book titles and paths). Read-only on the Kindle.

.EXAMPLE
  powershell scripts/pull-log.ps1 -KindleDrive E:
  powershell scripts/pull-log.ps1 -KindleDrive E: -Tail 80
#>
param(
    [Parameter(Mandatory = $true)][string]$KindleDrive,
    [int]$Tail = 40
)
$ErrorActionPreference = 'Stop'

$repo  = Split-Path -Parent $PSScriptRoot
$drive = $KindleDrive.TrimEnd('\').TrimEnd(':') + ':'
if (-not (Test-Path "$drive\")) {
    throw "Drive $drive not found. Plug in the Kindle, check its letter in File Explorer, and use that letter (for example -KindleDrive F:)."
}
$log   = Join-Path $drive 'koreader\crash.log'
if (-not (Test-Path $log)) { throw "$log not found. Is the Kindle plugged in as $drive ?" }

$outDir = Join-Path $repo 'fixtures\private\logs'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$dest = Join-Path $outDir ("crash-{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
Copy-Item $log $dest

Write-Host "Copied to $dest"
Write-Host "--- last $Tail lines ---"
Get-Content $dest -Tail $Tail
Write-Host "--- lines mentioning the plugin ---"
Select-String -Path $dest -Pattern 'wrapped' -SimpleMatch | Select-Object -Last 20 | ForEach-Object { $_.Line }
