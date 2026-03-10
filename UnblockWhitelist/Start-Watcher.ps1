$base = "C:\Tools\UnblockWhitelist"
$downloads = Join-Path $env:USERPROFILE "Downloads"
$allowFile = Join-Path $base "allowlist.txt"
$pidFile   = Join-Path $base "watcher.pid"
$logFile   = Join-Path $base "watcher.log"

if (-not (Test-Path $base)) { New-Item -Path $base -ItemType Directory -Force | Out-Null }
if (-not (Test-Path $allowFile)) { New-Item -Path $allowFile -ItemType File -Force | Out-Null }

# 二重起動防止
if (Test-Path $pidFile) {
  try {
    $oldPid = Get-Content $pidFile -ErrorAction Stop
    if ($oldPid -match "^\d+$") {
      $p = Get-Process -Id ([int]$oldPid) -ErrorAction SilentlyContinue
      if ($p) { Write-Host "Already running. PID=$oldPid"; exit 0 }
    }
  } catch {}
}

$PID | Out-File -FilePath $pidFile -Encoding ASCII -Force
("[{0}] watcher start (PID={1})" -f (Get-Date -Format s), $PID) | Add-Content -Path $logFile

function Get-AllowList {
  try {
    return (Get-Content $allowFile -ErrorAction SilentlyContinue |
      ForEach-Object { $_.Trim().ToUpperInvariant() } |
      Where-Object { $_ -and -not $_.StartsWith("#") })
  } catch { return @() }
}

function Wait-FileReady([string]$path, [int]$timeoutMs = 8000) {
  $sw = [Diagnostics.Stopwatch]::StartNew()
  while ($sw.ElapsedMilliseconds -lt $timeoutMs) {
    try {
      $fs = [IO.File]::Open($path, "Open", "Read", "ReadWrite")
      $fs.Close()
      return $true
    } catch { Start-Sleep -Milliseconds 200 }
  }
  return $false
}

function Invoke-UnblockIfAllowed([string]$path) {
  if (-not (Test-Path $path)) { return }
  if ([IO.Path]::GetExtension($path).ToLower() -ne ".exe") { return }
  if (-not (Wait-FileReady -path $path)) { return }

  $allowed = Get-AllowList
  if ($allowed.Count -eq 0) { return }

  try { $hash = (Get-FileHash -Algorithm SHA256 -Path $path).Hash.ToUpperInvariant() }
  catch { return }

  if ($allowed -contains $hash) {
    try {
      Unblock-File -Path $path -ErrorAction Stop
      ("[{0}] unblocked {1} (SHA256={2})" -f (Get-Date -Format s), $path, $hash) | Add-Content -Path $logFile
    } catch {
      ("[{0}] unblock failed {1}" -f (Get-Date -Format s), $path) | Add-Content -Path $logFile
    }
  }
}

$fsw = New-Object System.IO.FileSystemWatcher
$fsw.Path = $downloads
$fsw.Filter = "*.exe"
$fsw.IncludeSubdirectories = $false
$fsw.EnableRaisingEvents = $true

$created = Register-ObjectEvent $fsw Created -Action { Invoke-UnblockIfAllowed $Event.SourceEventArgs.FullPath }
$renamed = Register-ObjectEvent $fsw Renamed -Action { Invoke-UnblockIfAllowed $Event.SourceEventArgs.FullPath }
$changed = Register-ObjectEvent $fsw Changed -Action { Invoke-UnblockIfAllowed $Event.SourceEventArgs.FullPath }

Write-Host "Watching: $downloads"
Write-Host "Stop: Stop-Watcher.ps1 (or reboot/shutdown)"
Write-Host "Log: $logFile"

try {
  while ($true) { Start-Sleep -Seconds 2 }
} finally {
  Unregister-Event -SourceIdentifier $created.Name -ErrorAction SilentlyContinue
  Unregister-Event -SourceIdentifier $renamed.Name -ErrorAction SilentlyContinue
  Unregister-Event -SourceIdentifier $changed.Name -ErrorAction SilentlyContinue
  $fsw.Dispose()
  Remove-Item $pidFile -ErrorAction SilentlyContinue
  ("[{0}] watcher stop" -f (Get-Date -Format s)) | Add-Content -Path $logFile
}