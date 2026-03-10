$pidFile = "C:\Tools\UnblockWhitelist\watcher.pid"
$logFile = "C:\Tools\UnblockWhitelist\watcher.log"

if (-not (Test-Path $pidFile)) {
  Write-Host "Not running."
  exit 0
}

try {
  $watcherPid = (Get-Content $pidFile -ErrorAction Stop).Trim()
  if ($watcherPid -match '^\d+$') {
    Stop-Process -Id ([int]$watcherPid) -Force -ErrorAction SilentlyContinue
    ("[{0}] stop requested PID={1}" -f (Get-Date -Format s), $watcherPid) | Add-Content -Path $logFile
  } else {
    Write-Host "Invalid pid file content."
  }
} catch {
  Write-Host "Failed to stop."
}

Remove-Item $pidFile -ErrorAction SilentlyContinue
Write-Host "Stopped."