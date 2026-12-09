<#
.SYNOPSIS
  Copy wrapped.koplugin to the Kindle's koreader/plugins folder.

.DESCRIPTION
  Safety rules (see CLAUDE.md):
  - This is the ONLY script that writes to the Kindle, and it only writes
    inside koreader/plugins/wrapped.koplugin.
  - It never deletes anything on the Kindle (robocopy /E without /PURGE or /MIR).
    A file removed from the repo stays on the device until you remove it by hand.
  - Before the first deploy it backs up koreader/settings and
    koreader/settings.reader.lua into backups/ (gitignored).

.EXAMPLE
  powershell scripts/deploy.ps1 -KindleDrive E:
  powershell scripts/deploy.ps1 -KindleDrive E: -DryRun
#>
param(
    [Parameter(Mandatory = $true)][string]$KindleDrive,
    [switch]$Yes,     # skip the interactive "type yes" prompt
    [switch]$DryRun   # show what would be copied, write nothing
)
$ErrorActionPreference = 'Stop'

$repo     = Split-Path -Parent $PSScriptRoot
$src      = Join-Path $repo 'wrapped.koplugin'
$drive    = $KindleDrive.TrimEnd('\').TrimEnd(':') + ':'
if (-not (Test-Path "$drive\")) {
    throw "Drive $drive not found. Plug in the Kindle, check its letter in File Explorer, and use that letter (for example -KindleDrive F:)."
}
$koreader = Join-Path $drive 'koreader'
$plugins  = Join-Path $koreader 'plugins'
$dest     = Join-Path $plugins 'wrapped.koplugin'

if (-not (Test-Path (Join-Path $src 'main.lua'))) {
    throw "No main.lua in $src yet, so there is nothing to deploy."
}
if (-not (Test-Path $plugins)) {
    throw "$plugins not found. Is the Kindle plugged in as $drive with KOReader installed?"
}

# robocopy exit codes 0-7 mean success (bit flags for copied/extra/mismatch); 8+ is failure.
function Invoke-Copy([string]$from, [string]$to, [string[]]$extra) {
    $robocopyArgs = @($from, $to) + $extra + @('/NP', '/NJH', '/NJS', '/NDL', '/R:1', '/W:1')
    & robocopy @robocopyArgs | Out-Host
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed with exit code $LASTEXITCODE" }
}

# 1. One-time backup of the owner's KOReader settings (read-only on the Kindle).
$backupRoot = Join-Path $repo 'backups'
$previous = Get-ChildItem $backupRoot -Directory -Filter 'koreader-settings-*' -ErrorAction SilentlyContinue
if (-not $previous) {
    $stamp  = Get-Date -Format 'yyyyMMdd-HHmmss'
    $backup = Join-Path $backupRoot "koreader-settings-$stamp"
    Write-Host "First deploy: backing up $koreader\settings to $backup"
    if (-not $DryRun) {
        New-Item -ItemType Directory -Force -Path $backup | Out-Null
        Invoke-Copy (Join-Path $koreader 'settings') (Join-Path $backup 'settings') @('/E')
        $readerSettings = Join-Path $koreader 'settings.reader.lua'
        if (Test-Path $readerSettings) { Copy-Item $readerSettings $backup }
        Write-Host "Backup done."
    }
} else {
    Write-Host "Settings backup already exists: $($previous[0].Name) (skipping)"
}

# 2. Confirm, then copy the plugin.
$count = (Get-ChildItem $src -Recurse -File | Where-Object { $_.Name -ne '.gitkeep' }).Count
Write-Host ""
Write-Host "About to copy $count files"
Write-Host "  from $src"
Write-Host "  to   $dest"
Write-Host "Nothing on the Kindle will be deleted."
if ($DryRun) {
    Invoke-Copy $src $dest @('/E', '/L', '/XF', '.gitkeep')
    Write-Host "Dry run: nothing was written."
    exit 0
}
if (-not $Yes) {
    $answer = Read-Host "Type yes to continue"
    if ($answer -ne 'yes') { Write-Host "Cancelled."; exit 1 }
}
Invoke-Copy $src $dest @('/E', '/XF', '.gitkeep')
Write-Host ""
Write-Host "Deployed. Eject the Kindle safely, then restart KOReader (menu > Exit > Restart KOReader)."
