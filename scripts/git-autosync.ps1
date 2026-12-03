param(
  [string]$Remote = 'origin',
  [string]$Branch = ''
)

$ErrorActionPreference = 'Continue'
$repoRoot = Split-Path -Parent $PSScriptRoot
$logFile = Join-Path $PSScriptRoot 'autosync.log'

function Write-SyncLog([string]$Message) {
  $stamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
  $line = "[$stamp] $Message"
  Add-Content -Path $logFile -Value $line -Encoding UTF8
  # Jaga ukuran log tetap ringkas (maksimal ~200 baris).
  if (Test-Path $logFile) {
    $lines = Get-Content -Path $logFile -Encoding UTF8
    if ($lines.Count -gt 200) {
      $lines | Select-Object -Last 150 | Set-Content -Path $logFile -Encoding UTF8
    }
  }
}

Set-Location $repoRoot

$gitDir = (& git rev-parse --git-dir 2>$null)
if (-not $gitDir) {
  exit 0
}
if (-not [System.IO.Path]::IsPathRooted($gitDir)) {
  $gitDir = Join-Path $repoRoot $gitDir
}

# Lewati jika ada operasi git aktif (lock/merge/rebase).
if (
  (Test-Path (Join-Path $gitDir 'index.lock')) -or
  (Test-Path (Join-Path $gitDir 'MERGE_HEAD')) -or
  (Test-Path (Join-Path $gitDir 'rebase-merge')) -or
  (Test-Path (Join-Path $gitDir 'rebase-apply'))
) {
  exit 0
}

if ([string]::IsNullOrWhiteSpace($Branch)) {
  $Branch = (& git rev-parse --abbrev-ref HEAD 2>$null).Trim()
}
if ([string]::IsNullOrWhiteSpace($Branch) -or $Branch -eq 'HEAD') {
  exit 0
}

& git fetch $Remote $Branch --quiet 2>$null
if ($LASTEXITCODE -ne 0) {
  exit 0
}

$behindRaw = (& git rev-list --count "HEAD..$Remote/$Branch" 2>$null)
$behind = 0
[int]::TryParse(($behindRaw | Out-String).Trim(), [ref]$behind) | Out-Null

if ($behind -gt 0) {
  $dirty = (& git status --porcelain 2>$null)
  if ($dirty) {
    $pullOut = & git -c rebase.autoStash=true pull --rebase --autostash $Remote $Branch 2>&1
  } else {
    $pullOut = & git pull --ff-only $Remote $Branch 2>&1
  }
  if ($LASTEXITCODE -eq 0) {
    Write-SyncLog "PULL $behind commit baru dari $Remote/$Branch."
  } else {
    & git rebase --abort 2>$null | Out-Null
    Write-SyncLog "KONFLIK saat pull dari $Remote/${Branch} (rebase dibatalkan agar file aman): $($pullOut -join ' ')"
    exit 0
  }
}

$aheadRaw = (& git rev-list --count "$Remote/$Branch..HEAD" 2>$null)
$ahead = 0
[int]::TryParse(($aheadRaw | Out-String).Trim(), [ref]$ahead) | Out-Null

if ($ahead -gt 0) {
  $pushOut = & git push -u $Remote $Branch 2>&1
  if ($LASTEXITCODE -eq 0) {
    Write-SyncLog "PUSH $ahead commit ke $Remote/$Branch."
  } else {
    Write-SyncLog "GAGAL push ke $Remote/${Branch}: $($pushOut -join ' ')"
  }
}
