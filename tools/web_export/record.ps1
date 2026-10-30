# Ghi lại profile web bằng cách chơi: mở game (simulator, --verbose), bạn chơi qua
# các tính năng prototype cần có rồi đóng cửa sổ game; mọi texture / âm thanh / Spine game
# đã load được thêm vào tools\web_export\profiles\<Name>.txt (gộp với lần ghi
# trước, không xoá gì). Xuất bản web từ profile: tools\web_export\export.ps1.
#
#   powershell -ExecutionPolicy Bypass -File tools\web_export\record.ps1 -Name event16
#   ... -FromLog logs\record_event16_*.log     # chỉ đọc lại một log đã có, không mở game
#
# -Control (mặc định bật): agent lái được game bằng tools\simulator\sim_ctl.ps1 trong lúc ghi.
param(
    [Parameter(Mandatory = $true)][string]$Name,
    [string]$Godot   = "",
    [string]$Scene   = "",
    [string]$FromLog = "",
    [int]$Port       = 6530
)
$ErrorActionPreference = "Stop"
$root = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
. (Join-Path $PSScriptRoot "profile.ps1")

if ($Name -notmatch '^[A-Za-z0-9_-]+$') { throw "Tên danh sách chỉ gồm chữ không dấu, số, - và _ (vd. event16): $Name" }

$log = $FromLog
if (-not $log) {
    $log = Join-Path $root ("logs\record_{0}_{1}.log" -f $Name, (Get-Date -Format "yyyyMMdd_HHmmss"))
    Write-Host ""
    Write-Host "== Ghi danh sách đồ cho bản web '$Name' ==" -ForegroundColor Cyan
    Write-Host "Game sắp mở. Hãy chơi qua MỌI màn, popup, hiệu ứng mà bản web cần có, xong thì ĐÓNG cửa sổ game.`nThứ gì không xuất hiện lúc chơi sẽ không có trên bản web."
    Write-Host ""
    $runArgs = @{ Godot = $Godot; Control = $true; Port = $Port; VerboseLog = $true; LogFile = $log }
    if ($Scene) { $runArgs.Scene = $Scene }
    & (Join-Path $root "tools\run-game.ps1") @runArgs | Out-Null
}
if (-not (Test-Path $log)) { throw "Không có log: $log" }

# --verbose: "Loading resource: res://a/b.png remapped: res://.godot/imported/..."
$loaded = [Collections.Generic.HashSet[string]]::new()
foreach ($m in (Select-String -Path $log -Pattern 'Loading resource: (res://\S+)' -AllMatches)) {
    $p = $m.Matches[0].Groups[1].Value
    if (-not $p.StartsWith("res://.godot/") -and (Test-MediaPath $p)) { [void]$loaded.Add($p) }
}

$file = Get-ProfilePath $root $Name
$entries = if (Test-Path $file) { Read-ProfileEntries $file } else { @() }
$new = @($loaded | Where-Object { -not (Test-Covered $_ $entries) } | Sort-Object)

if (-not (Test-Path $file)) { Write-ProfileHeader $file $Name }
if ($new.Count -gt 0) {
    Add-ProfileSection $root $file $new ("ghi lại {0} ({1} file mới)" -f (Get-Date -Format "yyyy-MM-dd HH:mm"), $new.Count)
}

$newMB = ($new | ForEach-Object { Get-ResSize $root $_ } | Measure-Object -Sum).Sum / 1MB
Write-Host ""
Write-Host ("Lúc chơi game đã dùng {0} file hình / âm thanh / hoạt ảnh; thêm {1} file mới ({2:N1} MB) vào danh sách." -f $loaded.Count, $new.Count, $newMB)
Show-ProfileSummary $root $file
Write-Host ""
Write-Host "Danh sách (mở bằng Notepad để xem / bỏ bớt): $file"
Write-Host "Bước tiếp: xuất bản web bằng tools\web_export\export.ps1 -Name $Name"
