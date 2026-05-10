$ErrorActionPreference = "Continue"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$apiPort = if ($env:MVP_API_PORT) { [int]$env:MVP_API_PORT } else { 8766 }
$gradioPort = if ($env:MVP_GRADIO_PORT) { [int]$env:MVP_GRADIO_PORT } else { 7860 }

function Test-ListeningPort {
    param([int]$Port)
    try {
        $conn = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
        return $null -ne $conn
    } catch {
        $line = netstat -an 2>$null | Select-String ":$Port .*LISTEN"
        return $null -ne $line
    }
}

function Find-Python {
    foreach ($cmd in @("python", "py", "python3")) {
        try {
            $path = (Get-Command $cmd -ErrorAction SilentlyContinue).Source
            if ($path) { return $path }
        } catch {}
    }
    return $null
}

Write-Host "========================================" -ForegroundColor Cyan
Write-Host " MinerU Viewer Plus Launcher" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# ── Kill old processes on our ports ──
foreach ($port in @($apiPort, $gradioPort)) {
    $line = netstat -ano 2>$null | Select-String ":$port " | Select-String "LISTENING" | Select-Object -First 1
    if ($line) {
        $parts = -split $line
        $ownerPid = $parts[-1].Trim()
        if ($ownerPid -match '^\d+$') {
            try { Stop-Process -Id ([int]$ownerPid) -Force -ErrorAction SilentlyContinue
                   Write-Host "[OK] Killed old process on port $port (PID $ownerPid)" -ForegroundColor Gray }
            catch {}
        }
    }
}
Start-Sleep -Seconds 2

$pythonCmd = Find-Python
if (-not $pythonCmd) {
    Write-Host "[ERROR] Python not found in PATH." -ForegroundColor Red
    Write-Host "Install Python and ensure it's added to PATH." -ForegroundColor Yellow
    Write-Host ""
    Write-Host "Press any key to exit..."
    $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
    exit 1
}
Write-Host "[OK] Python: $pythonCmd" -ForegroundColor Green

# ── Viewer API server ──
if (Test-ListeningPort $apiPort) {
    Write-Host "[OK] Viewer API already on http://127.0.0.1:$apiPort" -ForegroundColor Green
} else {
    Write-Host "[...] Starting Viewer API on port $apiPort ..." -ForegroundColor Yellow
    $env:MVP_API_PORT = "$apiPort"
    $apiCmd = @"
Set-Location '$root'
& '$pythonCmd' -m uvicorn server.app:app --host 127.0.0.1 --port $apiPort
"@
    Start-Process powershell -ArgumentList "-NoExit", "-ExecutionPolicy", "Bypass", "-Command", $apiCmd -WindowStyle Minimized
    Start-Sleep -Seconds 3
    if (Test-ListeningPort $apiPort) {
        Write-Host "[OK] Viewer API started on http://127.0.0.1:$apiPort" -ForegroundColor Green
    } else {
        Write-Host "[WARN] Viewer API might still be starting." -ForegroundColor Yellow
    }
}

# ── MinerU Gradio app ──
if (Test-ListeningPort $gradioPort) {
    Write-Host "[OK] MinerU Gradio already on http://127.0.0.1:$gradioPort" -ForegroundColor Green
} else {
    Write-Host "[...] Starting MinerU Gradio on port $gradioPort ..." -ForegroundColor Yellow
    $env:MVP_API_URL = "http://127.0.0.1:$apiPort"
    $gradioCmd = @"
Set-Location '$root'
`$env:MVP_API_URL = 'http://127.0.0.1:$apiPort'
& '$pythonCmd' gradio_app/app.py --server-name 127.0.0.1 --server-port $gradioPort
"@
    Start-Process powershell -ArgumentList "-NoExit", "-ExecutionPolicy", "Bypass", "-Command", $gradioCmd -WindowStyle Minimized
    Start-Sleep -Seconds 6
    if (Test-ListeningPort $gradioPort) {
        Write-Host "[OK] MinerU Gradio started on http://127.0.0.1:$gradioPort" -ForegroundColor Green
    } else {
        Write-Host "[WARN] MinerU Gradio might still be starting." -ForegroundColor Yellow
    }
}

# ── Open browser ──
Write-Host ""
Write-Host "Services:" -ForegroundColor Cyan
Write-Host "  Viewer API    http://127.0.0.1:$apiPort" -ForegroundColor Green
Write-Host "  MinerU Gradio http://127.0.0.1:$gradioPort" -ForegroundColor Green
Write-Host ""
Write-Host "[...] Opening MinerU Gradio..." -ForegroundColor Cyan
Start-Process "http://127.0.0.1:$gradioPort"
Write-Host "[OK] Done. Close the minimized PowerShell windows to stop services." -ForegroundColor Green

Start-Sleep -Seconds 2
