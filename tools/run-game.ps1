# Run the game in the Godot player (outside the editor), like the Cocos
# simulator: boots the configured main scene (or -Scene) in a phone-sized
# window. No editor debugger is attached, so script errors are logged to the
# console (and -Log file) but never halt execution.
#
#   powershell -ExecutionPolicy Bypass -File tools\run-game.ps1
#   # tablet-ish window, keep a log file (logs\simulator_*.log, or -LogFile <path>):
#   ... -Resolution 768x1024 -Log
#   # a specific scene, with user args after the scene (read via OS.get_cmdline_user_args):
#   ... -Scene res://scenes/main.tscn -UserArgs "--foo","bar"
#   # different Godot binary (file, or the folder that holds Godot_v*_win64.exe):
#   ... -Godot "E:\Apps\godot\Godot_v4.7.2-stable_win64.exe"
#   # remote-controllable without the editor (drive it with tools\simulator\sim_ctl.ps1):
#   ... -Control [-Port 6530]
#
# Which Godot binary runs: see tools\find-godot.ps1 (-Godot, $env:ICA_GODOT_BIN,
# $env:GODOT_BIN, `godot`; another engine version is swapped for the project's).
param(
    [string]$Godot      = "",
    [string]$Scene      = "",
    [string]$Resolution = "480x852",
    [switch]$Log,
    [string]$LogFile    = "",
    [switch]$VerboseLog,
    [switch]$Control,
    [int]$Port          = 6530,
    [string[]]$UserArgs = @()
)
$ErrorActionPreference = "Stop"

# Project root = one level up from this tools/ folder.
$root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
. (Join-Path $PSScriptRoot "find-godot.ps1")
$Godot = Resolve-Godot $Godot $root

$godotArgs = @("--path", $root, "--resolution", $Resolution)
if ($VerboseLog) { $godotArgs += "--verbose" }
if ($Log -or $LogFile) {
    if (-not $LogFile) {
        $LogFile = Join-Path $root ("logs\simulator_{0}.log" -f (Get-Date -Format "yyyyMMdd_HHmmss"))
    }
    New-Item -ItemType Directory -Force (Split-Path $LogFile) | Out-Null
    $godotArgs += @("--log-file", $LogFile)
    Write-Host ">> Log: $LogFile"
}
if ($Control) {
    # sim_boot attaches GPRuntime, then changes to -Scene (or the main scene).
    $UserArgs = @("--sim-port=$Port") + $(if ($Scene) { @("--sim-scene=$Scene") } else { @() }) + $UserArgs
    $godotArgs += "res://tools/simulator/sim_boot.tscn"
    Write-Host ">> Control port: $Port  (tools\simulator\sim_ctl.ps1)"
} elseif ($Scene) {
    $godotArgs += $Scene
}
if ($UserArgs.Count -gt 0) { $godotArgs += @("--") + $UserArgs }

Write-Host (">> Running {0} at {1} with {2}" -f $(if ($Scene) { $Scene } else { "main scene" }), $Resolution, $Godot)
& $Godot @godotArgs
