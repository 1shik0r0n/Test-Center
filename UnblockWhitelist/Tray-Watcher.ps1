# Tray-Watcher.ps1 (PowerShell 5.1 compatible / A案：.ico不要 / 推奨動詞に統一)
# システムトレイ常駐：監視の ON/OFF 状態でアイコンを切替、ダブルクリック or 右クリックメニューでトグル
# 依存: Toggle-Watcher.ps1（既存のON/OFF切替ロジック）

$base = "C:\Tools\UnblockWhitelist"
$pidFile    = Join-Path $base "watcher.pid"
$toggle     = Join-Path $base "Toggle-Watcher.ps1"
$statusFile = Join-Path $base "watcher.status.txt"

if (-not (Test-Path $toggle)) { throw "Toggle-Watcher.ps1 not found: $toggle" }

Add-Type -AssemblyName System.Windows.Forms | Out-Null
Add-Type -AssemblyName System.Drawing | Out-Null

function Test-WatcherRunning {
  if (-not (Test-Path $pidFile)) { return $false }
  try {
    $p = (Get-Content $pidFile -ErrorAction Stop).Trim()
    if ($p -match '^\d+$') {
      return [bool](Get-Process -Id ([int]$p) -ErrorAction SilentlyContinue)
    }
  } catch {}
  return $false
}

function Get-StatusText {
  if (Test-Path $statusFile) {
    try { return (Get-Content $statusFile -ErrorAction Stop | Select-Object -First 1) } catch {}
  }
  if (Test-WatcherRunning) { return "ON" } else { return "OFF" }
}

# NotifyIcon
$ni = New-Object System.Windows.Forms.NotifyIcon
$ni.Visible = $true
$ni.Text = "DocuWorks Auto-Allow"

# コンテキストメニュー
$menu = New-Object System.Windows.Forms.ContextMenuStrip
$itemToggle = $menu.Items.Add("Toggle (ON/OFF)")
$itemExit   = $menu.Items.Add("Exit")
$ni.ContextMenuStrip = $menu

function Update-Icon {
  if (Test-WatcherRunning) {
    $ni.Icon = [System.Drawing.SystemIcons]::Information
    $ni.Text = "DocuWorks Auto-Allow : ON"
  } else {
    $ni.Icon = [System.Drawing.SystemIcons]::Warning
    $ni.Text = "DocuWorks Auto-Allow : OFF"
  }
}

function Invoke-WatcherToggle {
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File $toggle | Out-Null
  Start-Sleep -Milliseconds 250
  Update-Icon
  $st = Get-StatusText
  $ni.BalloonTipTitle = "DocuWorks Auto-Allow"
  $ni.BalloonTipText  = $st
  $ni.ShowBalloonTip(1500)
}

# ダブルクリックでトグル
$ni.add_DoubleClick({ Invoke-WatcherToggle })

# 右クリックメニュー
$itemToggle.add_Click({ Invoke-WatcherToggle })
$itemExit.add_Click({
  $ni.Visible = $false
  $ni.Dispose()
  [System.Windows.Forms.Application]::Exit()
})

# 定期更新（外部要因でON/OFFが変わっても追従）
$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 1000
$timer.Add_Tick({ Update-Icon })
$timer.Start()

Update-Icon
[System.Windows.Forms.Application]::Run()