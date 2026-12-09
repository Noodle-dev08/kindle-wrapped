<#
.SYNOPSIS
  Copy the reading data Kindle Wrapped needs from the Kindle into
  fixtures/private/ (gitignored). Read-only on the Kindle.

.DESCRIPTION
  Copies:
  - koreader/settings/statistics.sqlite3, plus its -wal / -shm files if present
    (KOReader runs SQLite in WAL mode on the Paperwhite 4, so recent reading can
    live in the -wal file until a checkpoint)
  - koreader/history.lua (maps book files to last-open times; the statistics DB
    has no file paths, so this is how we find each book's sidecar)
  - the N most recently changed sidecar files (<book>.sdr/metadata.*.lua) to see
    the real reading-status fields
  - optionally koreader/settings/bookinfo_cache.sqlite3 (CoverBrowser covers)
  It does NOT copy settings.reader.lua (it can hold sync credentials); it only
  prints the two settings we care about.

.EXAMPLE
  powershell scripts/pull-stats.ps1 -KindleDrive E:
  powershell scripts/pull-stats.ps1 -KindleDrive E: -IncludeCoverCache
#>
param(
    [Parameter(Mandatory = $true)][string]$KindleDrive,
    [switch]$IncludeCoverCache,
    [int]$SidecarSamples = 5
)
$ErrorActionPreference = 'Stop'

$repo     = Split-Path -Parent $PSScriptRoot
$out      = Join-Path $repo 'fixtures\private'
$drive    = $KindleDrive.TrimEnd('\').TrimEnd(':') + ':'
if (-not (Test-Path "$drive\")) {
    throw "Drive $drive not found. Plug in the Kindle, check its letter in File Explorer, and use that letter (for example -KindleDrive F:)."
}
$koreader = Join-Path $drive 'koreader'
$settings = Join-Path $koreader 'settings'

if (-not (Test-Path $koreader)) { throw "$koreader not found. Is the Kindle plugged in as $drive ?" }
New-Item -ItemType Directory -Force -Path $out | Out-Null

function Copy-WithSideFiles([string]$file) {
    foreach ($suffix in @('', '-wal', '-shm')) {
        $f = "$file$suffix"
        if (Test-Path $f) {
            Copy-Item $f $out -Force
            Write-Host ("  copied {0} ({1:N0} KB)" -f (Split-Path $f -Leaf), ((Get-Item $f).Length / 1KB))
        }
    }
}

Write-Host "KOReader version on the Kindle:"
$rev = Join-Path $koreader 'git-rev'
if (Test-Path $rev) { Write-Host ("  " + (Get-Content $rev -TotalCount 1)) } else { Write-Host "  (git-rev not found)" }

Write-Host "Statistics database:"
$stats = Join-Path $settings 'statistics.sqlite3'
if (-not (Test-Path $stats)) { throw "$stats not found. Is the Statistics plugin enabled?" }
Copy-WithSideFiles $stats

Write-Host "Reading history:"
$history = Join-Path $koreader 'history.lua'
if (Test-Path $history) { Copy-Item $history $out -Force; Write-Host "  copied history.lua" }
else { Write-Host "  history.lua not found" }

Write-Host "Relevant reader settings (printed, not copied):"
$readerSettings = Join-Path $koreader 'settings.reader.lua'
if (Test-Path $readerSettings) {
    Select-String -Path $readerSettings -Pattern '"document_metadata_folder"|"home_dir"|"history_freeze_finished_books"' |
        ForEach-Object { Write-Host ("  " + $_.Line.Trim()) }
    Write-Host "  (no document_metadata_folder line means the default: sidecars next to each book)"
}

Write-Host "Sidecar samples (most recently changed $SidecarSamples):"
$sidecarOut = Join-Path $out 'sidecars'
New-Item -ItemType Directory -Force -Path $sidecarOut | Out-Null
$skip = '\\(\$RECYCLE\.BIN|System Volume Information|\.Trashes)\\'
$sidecars = Get-ChildItem -Path "$drive\" -Recurse -File -Filter 'metadata.*.lua' -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -notmatch $skip -and $_.Name -notlike '*.old' } |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First $SidecarSamples
$i = 0
foreach ($s in $sidecars) {
    $i++
    $folder = Join-Path $sidecarOut ("{0:D2}-{1}" -f $i, $s.Directory.Name)
    New-Item -ItemType Directory -Force -Path $folder | Out-Null
    Copy-Item $s.FullName $folder -Force
    Write-Host ("  " + $s.FullName.Substring($drive.Length))
}
if ($i -eq 0) { Write-Host "  none found" }

if ($IncludeCoverCache) {
    Write-Host "Cover cache:"
    $covers = Join-Path $settings 'bookinfo_cache.sqlite3'
    if (Test-Path $covers) { Copy-WithSideFiles $covers } else { Write-Host "  bookinfo_cache.sqlite3 not found" }
}

Write-Host ""
Write-Host "Done. Files are in $out (gitignored, never committed)."
