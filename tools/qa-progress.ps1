# Moves the skin QA playing progress between machines. It is NOT in git (it is per player): the game's save files live in
# %APPDATA%\ICA-Skin-QA and the QA server's database in tools\ica_skin_qa_server\data.
#   tools\qa-progress.ps1 -Export D:\qa_progress.zip     on the machine that has the progress
#   tools\qa-progress.ps1 -Import D:\qa_progress.zip     on the other machine, after the clone and one run of qa-play.bat
# Close the game and the QA server first (the database must not be written while it is copied). Import keeps a copy of what
# it replaces next to the originals (…\ICA-Skin-QA.before-import-<time>).
param(
    [string]$Export = "",
    [string]$Import = "",
    [int]$Port = 8789
)
$ErrorActionPreference = 'Stop'
if ((-not $Export) -eq (-not $Import)) { throw "Give exactly one of -Export <zip> or -Import <zip>." }
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$userDir = Join-Path $env:APPDATA 'ICA-Skin-QA'
$dataDir = Join-Path $root 'tools\ica_skin_qa_server\data'
try {
    Invoke-WebRequest "http://127.0.0.1:$Port/healthz" -UseBasicParsing -TimeoutSec 2 | Out-Null
    throw "The QA server is still running on port $Port. Close the game and stop the server (Task Manager > node.exe), then run this again."
} catch [System.Net.WebException] { }
if (Get-Process 'Godot*' -ErrorAction SilentlyContinue) { throw "Close the game first." }

$stage = Join-Path $env:TEMP ("qa_progress_" + [guid]::NewGuid().ToString('N'))
try {
    if ($Export) {
        New-Item -ItemType Directory -Force (Join-Path $stage 'user'), (Join-Path $stage 'server') | Out-Null
        # only the save files: not the logs, the shader cache or the debugger snapshots
        Get-ChildItem $userDir -File | Copy-Item -Destination (Join-Path $stage 'user')
        if (Test-Path $dataDir) { Get-ChildItem $dataDir -File | Copy-Item -Destination (Join-Path $stage 'server') }
        if (Test-Path $Export) { Remove-Item $Export -Force }
        Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $Export
        Write-Host ">> Progress saved to $Export ($((Get-ChildItem (Join-Path $stage 'user')).Count) game files, $((Get-ChildItem (Join-Path $stage 'server')).Count) server files)"
    } else {
        Expand-Archive $Import -DestinationPath $stage
        $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
        if (Test-Path $userDir) { Copy-Item $userDir "$userDir.before-import-$stamp" -Recurse }
        New-Item -ItemType Directory -Force $userDir, $dataDir | Out-Null
        if (Test-Path $dataDir) { Get-ChildItem $dataDir -File | Remove-Item -Force }
        Copy-Item (Join-Path $stage 'user\*') $userDir -Force
        if (Test-Path (Join-Path $stage 'server')) { Copy-Item (Join-Path $stage 'server\*') $dataDir -Force }
        Write-Host ">> Progress restored. Start the game with tools\qa-play.bat"
    }
} finally {
    Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
}
