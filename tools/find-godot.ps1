# Resolve the Godot binary for this project; dot-source it, then call
# Resolve-Godot. Shared by tools\run-game.ps1 and tools\web_export\*.ps1.
#
#   . (Join-Path $PSScriptRoot "find-godot.ps1")
#   $godot = Resolve-Godot $Godot $root      # $Godot "" = the default order below
#
# Godot binary: the given path (file, or the folder that holds Godot_v*_win64.exe),
# else $env:ICA_GODOT_BIN, else $env:GODOT_BIN, else `godot` on PATH.
# ICA_GODOT_BIN comes first because GODOT_BIN is often set for another project
# on another engine version; a binary whose version is not the one in
# project.godot (config/features) is swapped for a matching one in its folder.
# Returns the *_console.exe when there is one, so the caller sees stdout.

function Resolve-Godot([string]$Godot, [string]$root) {
    if (-not $Godot) {
        $Godot = if ($env:ICA_GODOT_BIN) { $env:ICA_GODOT_BIN } elseif ($env:GODOT_BIN) { $env:GODOT_BIN } else { "godot" }
    }
    # Engine version of the project (config/features), e.g. "4.7".
    $want = [regex]::Match((Get-Content (Join-Path $root "project.godot") -Raw), 'config/features=PackedStringArray\("(\d+\.\d+)"').Groups[1].Value

    # The Godot_v*_win64.exe in a folder, the newest of the project's version first.
    $find = {
        param([string]$dir)
        $all = Get-ChildItem $dir -Filter "Godot_v*_win64.exe" | Where-Object { $_.Name -notlike "*console*" } |
            Sort-Object Name -Descending
        $match = $all | Where-Object { $_.Name -like "Godot_v$want*" } | Select-Object -First 1
        if ($match) { return $match.FullName }
        return ($all | Select-Object -First 1).FullName
    }

    # Some installs unzip into a folder named like the exe; use the binary inside.
    if (Test-Path $Godot -PathType Container) {
        $exe = & $find $Godot
        if (-not $exe) { throw "No Godot_v*_win64.exe inside folder: $Godot" }
        $Godot = $exe
    }
    $cmd = Get-Command $Godot -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $cmd) {
        throw "Godot not found: $Godot  (pass -Godot <path>, or set `$env:ICA_GODOT_BIN)"
    }
    # A `godot.exe` on PATH is often a renamed console wrapper, which refuses to run
    # ("Invalid wrapper executable name"); prefer the real binary next to it. The
    # same when it is another engine version (GODOT_BIN set for a 4.6 project): a
    # 4.7 project fails to load its scripts there, and the versions usually sit
    # side by side (E:\Apps\godot\Godot_v4.6.3-*, Godot_v4.7.2-*).
    $have = [regex]::Match($cmd.Name, '^Godot_v(\d+\.\d+)').Groups[1].Value
    if ($cmd.Source -and (-not $have -or ($want -and $have -ne $want))) {
        $exe = & $find (Split-Path $cmd.Source)
        if ($exe) { $Godot = $exe }
    }
    $have = [regex]::Match((Split-Path $Godot -Leaf), '^Godot_v(\d+\.\d+)').Groups[1].Value
    if ($want -and $have -and $have -ne $want) {
        throw "Godot $have ($Godot) but the project is $want, and no Godot_v$want*_win64.exe next to it  (pass -Godot <path>, or set `$env:ICA_GODOT_BIN)"
    }
    # The GUI binary is a Windows GUI-subsystem app: PowerShell neither waits for it
    # nor sees its stdout, so the console closes with no logs. Its original-name
    # *_console.exe sibling (not a renamed one) runs it attached to this console.
    $consoleExe = [IO.Path]::ChangeExtension($Godot, $null).TrimEnd(".") + "_console.exe"
    if ($Godot -notlike "*_console.exe" -and (Test-Path $consoleExe -PathType Leaf)) {
        $Godot = $consoleExe
    }
    return $Godot
}
