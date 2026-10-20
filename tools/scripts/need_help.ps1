# Plays "bạn ơi, mình cần giúp" (need_help.mp3) in a loop so the user hears it away from the keyboard.
# Loops until stopped (-Stop, or kill the PID in need_help.pid). -Repeat N plays N times then exits.
param([int]$Repeat = 0, [int]$GapSeconds = 20, [switch]$Stop)
$pidFile = Join-Path $PSScriptRoot "need_help.pid"
if ($Stop) {
    if (Test-Path $pidFile) {
        try { Stop-Process -Id ([int](Get-Content $pidFile)) -Force -ErrorAction Stop } catch {}
        Remove-Item $pidFile -Force
    }
    exit 0
}
Set-Content -Path $pidFile -Value $PID
Add-Type -AssemblyName PresentationCore
$player = New-Object System.Windows.Media.MediaPlayer
$player.Open([Uri](Join-Path $PSScriptRoot "need_help.mp3"))
$player.Volume = 1.0
$i = 0
while ($Repeat -le 0 -or $i -lt $Repeat) {
    $player.Position = [TimeSpan]::Zero
    $player.Play()
    Start-Sleep -Seconds 3
    $i++
    if ($Repeat -le 0 -or $i -lt $Repeat) { Start-Sleep -Seconds $GapSeconds }
}
$player.Close()
Remove-Item $pidFile -Force -ErrorAction SilentlyContinue
