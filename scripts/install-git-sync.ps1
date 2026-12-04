param(
  [switch]$Uninstall,
  [int]$IntervalMinutes = 1
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$taskName = 'PAMAS-Git-AutoSync'
$syncScript = Join-Path $PSScriptRoot 'git-autosync.ps1'

Set-Location $repoRoot

if ($Uninstall) {
  & git config --unset core.hooksPath 2>$null
  if (Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue) {
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false
  }
  Write-Output "[git-sync] Auto-sync dimatikan (hook & Scheduled Task '$taskName' dihapus)."
  exit 0
}

# 1. Aktifkan git hook dari folder .githooks (otomatis push setiap commit).
& git config core.hooksPath .githooks
Write-Output '[git-sync] Hook .githooks/post-commit diaktifkan (auto-push setiap commit).'

# 2. Pasang Task Scheduler agar otomatis menarik update dari GitHub tiap 1 menit (tanpa popup console).
$wscriptExe = Join-Path $env:SystemRoot 'System32\wscript.exe'
$vbsScript = Join-Path $PSScriptRoot 'run-autosync-silent.vbs'
$args = "//B //Nologo `"$vbsScript`""
$action = New-ScheduledTaskAction -Execute $wscriptExe -Argument $args -WorkingDirectory $repoRoot
$trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).AddSeconds(10) -RepetitionInterval (New-TimeSpan -Minutes $IntervalMinutes)
$settings = New-ScheduledTaskSettingsSet `
  -AllowStartIfOnBatteries `
  -DontStopIfGoingOnBatteries `
  -StartWhenAvailable `
  -MultipleInstances IgnoreNew `
  -ExecutionTimeLimit (New-TimeSpan -Minutes 2)

Register-ScheduledTask `
  -TaskName $taskName `
  -Action $action `
  -Trigger $trigger `
  -Settings $settings `
  -Description 'Auto-pull commit terbaru dari GitHub PAMAS setiap 1 menit dan push commit tertunda.' `
  -Force | Out-Null

Start-ScheduledTask -TaskName $taskName
Write-Output "[git-sync] Scheduled Task '$taskName' aktif (cek tiap $IntervalMinutes menit)."
Write-Output "[git-sync] Log sinkronisasi: $PSScriptRoot\autosync.log"
