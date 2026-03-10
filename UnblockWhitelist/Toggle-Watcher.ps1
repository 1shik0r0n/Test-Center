# Toggle-Watcher.ps1 (diagnostic + robust)
$base = "C:\Tools\UnblockWhitelist"
$pidFile = Join-Path $base "watcher.pid"
$startScript = Join-Path $base "Start-Watcher.ps1"
$stopScript  = Join-Path $base "Stop-Watcher.ps1"
$statusFile  = Join-Path $base "watcher.status.txt"
$toggleLog   = Join-Path $base "toggle.log"

function Log([string]$msg) {
  ("[{0}] {1}" -f (Get-Date -Format s), $msg) | Add-Content -Path $toggleLog
}

function Is-Running {
  if (-not (Test-Path $pidFile)) { return $false }
  try {
    $p = (Get-Content $pidFile -ErrorAction Stop).Trim()
    if ($p -match '^\d+$') {
      return [bool](Get-Process -Id ([int]$p) -ErrorAction SilentlyContinue)
    }
  } catch {}
  return $false
}

# 依存ファイル存在チェック
if (-not (Test-Path $startScript)) { Write-Host "NG: Start-Watcher.ps1 not found."; Log "NG start script missing"; exit 1 }
if (-not (Test-Path $stopScript))  { Write-Host "NG: Stop-Watcher.ps1 not found.";  Log "NG stop script missing";  exit 1 }

if (Is-Running) {
  # OFF
  Log "Request OFF"
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File $stopScript | Out-Null
  Start-Sleep -Milliseconds 200
  if (Test-Path $pidFile) {
    Write-Host "NG: Still running (pid file exists)."
    Log "NG OFF still pid exists"
    exit 2
  } else {
    "OFF  $(Get-Date -Format s)" | Set-Content -Path $statusFile -Encoding UTF8
    Write-Host "OK: OFF"
    Log "OK OFF"
    exit 0
  }
} else {
  # ON
  Log "Request ON"
  # 引数を配列で渡してクォート事故を潰す
  $procArgs = @("-NoProfile","-ExecutionPolicy","Bypass","-File",$startScript)
  Start-Process -FilePath powershell.exe -ArgumentList $procArgs -WindowStyle Hidden

  # pid が書かれるまで少し待つ（最大2秒）
  $ok = $false
  for ($i=0; $i -lt 10; $i++) {
    Start-Sleep -Milliseconds 200
    if (Test-Path $pidFile) { $ok = $true; break }
  }

  if ($ok) {
    "ON   $(Get-Date -Format s)" | Set-Content -Path $statusFile -Encoding UTF8
    Write-Host "OK: ON"
    Log "OK ON"
    exit 0
  } else {
    Write-Host "NG: Failed to start (pid file not created)."
    Log "NG ON pid not created"
    exit 3
  }
}