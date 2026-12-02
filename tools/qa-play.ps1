# One command from a fresh clone to the skin QA game, the way it was left:
#   tools\qa-play.bat            (or: powershell -ExecutionPolicy Bypass -File tools\qa-play.ps1)
# Every step is skipped when it is already done, so it is safe to run again and again:
#   1. config_env.json  (git-ignored, one per machine)  <- config_env.qa.example.json: local server, PrototypeServer auto
#   2. Godot import, run again until the Spine files exist (the first import of an empty .godot/ does not make them)
#   3. npm ci for the QA server, then the server itself on 127.0.0.1:<Port>  (no VPN: it is independent of the ICA servers)
#   4. the game window, phone sized
# Godot binary: -Godot <exe or folder>, else $env:ICA_GODOT_BIN, else `godot` on PATH (see tools\find-godot.ps1).
# Playing progress is not in git: move it between machines with tools\qa-progress.ps1.
param(
    [string]$Godot = "",
    [int]$Port = 8789,
    [string]$Resolution = "540x960",
    [switch]$NoGame
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'find-godot.ps1')
$godotConsole = Resolve-Godot $Godot $root
$godotWindow = $godotConsole -replace '_console\.exe$', '.exe'
Write-Host ">> Godot: $godotWindow"

# 1. config
$config = Join-Path $root 'config_env.json'
if (-not (Test-Path $config)) {
    Copy-Item (Join-Path $root 'config_env.qa.example.json') $config
    Write-Host ">> Created config_env.json (local QA server)"
} elseif (-not (Select-String -Path $config -Pattern 'PrototypeServer' -Quiet)) {
    Write-Warning "config_env.json has no PrototypeServer: the game will not use the QA server. Copy config_env.qa.example.json over it."
}

# 2. import (until the Spine resources exist)
function Get-SpineCount { (Get-ChildItem (Join-Path $root '.godot\imported') -Filter '*.spjson' -ErrorAction SilentlyContinue | Measure-Object).Count }
for ($attempt = 1; $attempt -le 3 -and (Get-SpineCount) -eq 0; $attempt++) {
    Write-Host ">> Importing assets (run $attempt, a few minutes the first time)..."
    & $godotConsole --headless --path $root --import | Out-Null
}
if ((Get-SpineCount) -eq 0) { Write-Warning "No Spine resources after importing: gun skins will not show. Open the project in the Godot editor once." }

# 3. QA server
$serverDir = Join-Path $root 'tools\ica_skin_qa_server'
if (-not (Get-Command node -ErrorAction SilentlyContinue)) { throw "Node.js (v24 or newer) is needed for the QA server: https://nodejs.org" }
if (-not (Test-Path (Join-Path $serverDir 'node_modules'))) {
    Write-Host ">> npm ci (QA server)..."
    Push-Location $serverDir
    try { npm ci | Out-Null } finally { Pop-Location }
}
$health = "http://127.0.0.1:$Port/healthz"
function Test-Server { try { (Invoke-WebRequest $health -UseBasicParsing -TimeoutSec 2).StatusCode -eq 200 } catch { $false } }
if (Test-Server) {
    Write-Host ">> QA server already running on port $Port"
} else {
    $env:HOST = '127.0.0.1'
    $env:PORT = "$Port"
    $env:DATA_DIR = Join-Path $serverDir 'data'
    New-Item -ItemType Directory -Force $env:DATA_DIR | Out-Null
    Start-Process node -ArgumentList 'src/server.js' -WorkingDirectory $serverDir -WindowStyle Hidden
    for ($i = 0; $i -lt 40 -and -not (Test-Server); $i++) { Start-Sleep -Milliseconds 250 }
    if (-not (Test-Server)) { throw "The QA server did not start (port $Port busy? run it by hand: cd tools\ica_skin_qa_server; node src/server.js)" }
    Write-Host ">> QA server started on port $Port"
}

# 4. the game
if (-not $NoGame) {
    Start-Process $godotWindow -ArgumentList '--path', $root, '--resolution', $Resolution -WorkingDirectory $root
    Write-Host ">> Game started ($Resolution)"
}
