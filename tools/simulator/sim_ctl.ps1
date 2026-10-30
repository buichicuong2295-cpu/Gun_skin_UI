# Drive a game started with `tools\run-game.ps1 -Control`, without the
# Godot editor. This script plays the editor's part of the godot-mcp addon: it
# listens on the port the game's GPRuntime (addons/godot-mcp/pilot_runtime.gd)
# connects to, sends one request and prints the reply. GPRuntime retries every
# second, so each call takes up to ~1 s to be picked up.
#
# Wire format (PacketPeerStream): 4-byte little-endian length + UTF-8 JSON.
#
# Coordinates are screenshot pixels (what `screenshot` saves). Nothing here moves
# the real mouse cursor or needs the game window focused (see Send-Pointer).
#
#   $ctl = "tools\simulator\sim_ctl.ps1"
#   powershell -File $ctl screenshot [out.png]     # default %TEMP%\sim_screenshot.png
#   powershell -File $ctl tap 258 700
#   powershell -File $ctl drag 200 600 260 600 [steps]
#   powershell -File $ctl click "Play"             # button whose text contains "Play"
#   powershell -File $ctl key KEY_ESCAPE
#   powershell -File $ctl text "hello"             # into the focused LineEdit/TextEdit
#   powershell -File $ctl tree [max_depth]
#   powershell -File $ctl ui                       # visible Controls with rects
#   powershell -File $ctl props /root/Path/Node [prop ...]
#   powershell -File $ctl eval "_mcp_print(get_tree().current_scene.name)"
#   powershell -File $ctl cmd <command> '<params json>'   # any GPRuntime command
param(
    [Parameter(Position = 0, Mandatory = $true)][string]$Action,
    [Parameter(Position = 1, ValueFromRemainingArguments = $true)][string[]]$Rest = @(),
    [int]$Port = 6530,
    [int]$TimeoutSec = 15
)
$ErrorActionPreference = "Stop"

function Send-Packet($stream, [hashtable]$msg) {
    $body = [Text.Encoding]::UTF8.GetBytes(($msg | ConvertTo-Json -Depth 20 -Compress))
    $stream.Write([BitConverter]::GetBytes([int32]$body.Length), 0, 4)
    $stream.Write($body, 0, $body.Length)
    $stream.Flush()
}

function Read-Exact($stream, [int]$count) {
    $buf = New-Object byte[] $count
    $got = 0
    while ($got -lt $count) {
        $n = $stream.Read($buf, $got, $count - $got)
        if ($n -le 0) { throw "Game closed the connection" }
        $got += $n
    }
    return ,$buf
}

# Returns the raw JSON text of the response with this id (screenshots can exceed
# what Windows PowerShell's ConvertFrom-Json accepts, so callers parse as needed).
function Read-Response($stream, [string]$id) {
    while ($true) {
        $len = [BitConverter]::ToInt32((Read-Exact $stream 4), 0)
        $text = [Text.Encoding]::UTF8.GetString((Read-Exact $stream $len))
        if ($text.Contains('"id":"' + $id + '"')) { return $text }
    }
}

$script:seq = 0
function Send-Command($stream, [string]$command, [hashtable]$params = @{}) {
    $script:seq++
    $id = "sim$script:seq"
    Send-Packet $stream @{ channel = "command"; id = $id; command = $command; params = $params }
    return Read-Response $stream $id
}

function Invoke-Eval($stream, [string]$code) {
    $data = (ConvertFrom-Json (Send-Command $stream "execute_script" @{ code = $code })).data
    if ($data.error) { throw "execute_script: $($data.error)" }
    return $data.output
}

# Input has no reply; an unknown command does get one ("Unknown command"), so it
# serves as an ack that the input packet was read before the socket closes.
function Send-Input($stream, $payload) {
    Send-Packet $stream @{ channel = "input"; id = ""; data = ($payload | ConvertTo-Json -Depth 20 -Compress) }
    $null = Send-Command $stream "sim_ack"
}

# Pointer gestures run inside the game as synthetic mouse events at window
# pixels (= screenshot pixels); the real cursor is never moved. Code that
# hit-tests get_global_mouse_position() / get_local_mouse_position() instead of
# the event (Event16Layer, FishSkinTabUI, NocIndexMarketTab, interact_popup)
# reads the real OS cursor, so a synthetic press misses there. The reply names
# the Control under the press, or "world" when none is (the room, fish).
function Send-Pointer($stream, [int]$x1, [int]$y1, [int]$x2, [int]$y2, [bool]$swipe, [int]$steps = 8) {
    $code = @'
var a := Vector2(__X1__, __Y1__)
var b := Vector2(__X2__, __Y2__)
var swipe: bool = __SWIPE__
var n: int = __N__
var mv0 := InputEventMouseMotion.new()
mv0.position = a
mv0.global_position = a
Input.parse_input_event(mv0)
var press := InputEventMouseButton.new()
press.button_index = MOUSE_BUTTON_LEFT
press.pressed = true
press.button_mask = MOUSE_BUTTON_MASK_LEFT
press.position = a
press.global_position = a
Input.parse_input_event(press)
await get_tree().process_frame
var hit: Control = get_viewport().gui_get_hovered_control()
var target := str(get_tree().root.get_path_to(hit)) if hit != null else "world"
await get_tree().process_frame
var last := a
if swipe:
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / n)
		var mv := InputEventMouseMotion.new()
		mv.button_mask = MOUSE_BUTTON_MASK_LEFT
		mv.position = p
		mv.global_position = p
		mv.relative = p - last
		Input.parse_input_event(mv)
		last = p
		await get_tree().process_frame
# No await from here on: this node lives under current_scene, and a release
# that changes the scene would free it before the reply is sent.
var release := InputEventMouseButton.new()
release.button_index = MOUSE_BUTTON_LEFT
release.pressed = false
release.position = last
release.global_position = last
Input.parse_input_event(release)
_mcp_print(target)
'@
    $code = $code.Replace("__X1__", $x1).Replace("__Y1__", $y1).Replace("__X2__", $x2).Replace("__Y2__", $y2)
    $code = $code.Replace("__SWIPE__", $swipe.ToString().ToLower()).Replace("__N__", $steps)
    try {
        return @(Invoke-Eval $stream $code)
    } catch [System.IO.IOException] {
        # A press that changes the scene frees the script mid-gesture.
        return "sent, no reply (scene changed during the press?)"
    }
}

$listener = New-Object Net.Sockets.TcpListener ([Net.IPAddress]::Loopback, $Port)
try {
    $listener.Start()
} catch {
    throw "Port $Port is busy (another sim_ctl still running?): $($_.Exception.Message)"
}
try {
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while (-not $listener.Pending()) {
        if ((Get-Date) -gt $deadline) {
            throw "Game did not connect on port $Port within $TimeoutSec s (started with run-game.ps1 -Control?)"
        }
        Start-Sleep -Milliseconds 50
    }
    $client = $listener.AcceptTcpClient()
    $client.ReceiveTimeout = $TimeoutSec * 1000
    $stream = $client.GetStream()

    switch ($Action) {
        "screenshot" {
            $out = if ($Rest.Count -gt 0) { $Rest[0] } else { Join-Path $env:TEMP "sim_screenshot.png" }
            $out = [IO.Path]::GetFullPath($out)
            $script:seq++
            $id = "sim$script:seq"
            Send-Packet $stream @{ channel = "screenshot"; id = $id }
            $text = Read-Response $stream $id
            $m = [regex]::Match($text, '"image_base64":"([^"]+)"')
            if (-not $m.Success) { throw "Screenshot failed: $text" }
            [IO.File]::WriteAllBytes($out, [Convert]::FromBase64String($m.Groups[1].Value))
            $w = [regex]::Match($text, '"width":(\d+)').Groups[1].Value
            $h = [regex]::Match($text, '"height":(\d+)').Groups[1].Value
            Write-Output "$out (${w}x${h})"
        }
        "tap" {
            $x, $y = [int]$Rest[0], [int]$Rest[1]
            $how = Send-Pointer $stream $x $y $x $y $false
            Write-Output "tap $x,$y -> $how"
        }
        "drag" {
            $x1, $y1, $x2, $y2 = [int]$Rest[0], [int]$Rest[1], [int]$Rest[2], [int]$Rest[3]
            $n = if ($Rest.Count -gt 4) { [int]$Rest[4] } else { 8 }
            $how = Send-Pointer $stream $x1 $y1 $x2 $y2 $true $n
            Write-Output "drag $x1,$y1 -> $x2,$y2 -> $how"
        }
        "key" {
            Send-Input $stream @{ frame_delay = 1; sequence_events = @(
                @{ type = "key"; keycode = $Rest[0]; pressed = $true },
                @{ type = "key"; keycode = $Rest[0]; pressed = $false }
            ) }
            Write-Output "key $($Rest[0])"
        }
        "text" {
            Send-Input $stream @(@{ type = "text"; text = ($Rest -join " ") })
            Write-Output "text sent"
        }
        "click" { Send-Command $stream "click_button_by_text" @{ text = ($Rest -join " ") } }
        "tree" {
            $params = @{ named_only = $true }
            if ($Rest.Count -gt 0) { $params.max_depth = [int]$Rest[0] }
            Send-Command $stream "get_scene_tree" $params
        }
        "ui" { Send-Command $stream "find_ui_elements" }
        "props" {
            $params = @{ path = $Rest[0] }
            if ($Rest.Count -gt 1) { $params.properties = @($Rest[1..($Rest.Count - 1)]) }
            Send-Command $stream "get_node_properties" $params
        }
        "eval" {
            # `eval @path.gd` reads the code from a file: Windows PowerShell mangles
            # double quotes in arguments passed to another process.
            $code = $Rest -join " "
            if ($code.StartsWith("@")) { $code = [IO.File]::ReadAllText($code.Substring(1)) }
            Invoke-Eval $stream $code
        }
        "cmd" {
            $params = @{}
            if ($Rest.Count -gt 1) {
                (ConvertFrom-Json $Rest[1]).PSObject.Properties | ForEach-Object { $params[$_.Name] = $_.Value }
            }
            Send-Command $stream $Rest[0] $params
        }
        default { throw "Unknown action '$Action' (see the header of this script)" }
    }
} finally {
    if ($client) { $client.Close() }
    $listener.Stop()
}
