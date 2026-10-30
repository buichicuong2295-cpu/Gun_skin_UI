# Xuất bản web (preset "Web") ra build\web\<Name>\index.html. Có -Name: chỉ pack
# texture / âm thanh / Spine có trong tools\web_export\profiles\<Name>.txt (ghi bằng
# record.ps1); không có -Name: pack tất cả, ra build\web\full\.
#
#   powershell -ExecutionPolicy Bypass -File tools\web_export\export.ps1 -Name event16
#   ... -Name event16 -Serve          # xong thì mở http://localhost:8060 để chạy thử
#   ... -Name event16 -DebugBuild     # template debug: log lỗi đầy đủ trong console trình duyệt
#   ... -Textures vram                # giữ texture VRAM (BPTC + ASTC, nặng gấp nhiều lần) thay vì WebP
#
# Báo cáo dung lượng theo thư mục (đã pack / bị bỏ): build\web\<Name>-report.txt.
# Texture: xem addons\web_export_filter\web_profile_export_plugin.gd (WEB_TEXTURES).
param(
    [string]$Name     = "",
    [string]$Godot    = "",
    [ValidateSet("webp", "vram")][string]$Textures = "webp",
    [double]$Quality  = 0.85,
    [switch]$DebugBuild,
    [switch]$Serve,
    [int]$Port        = 8060
)
$ErrorActionPreference = "Stop"
$root = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
. (Join-Path $root "tools\find-godot.ps1")
. (Join-Path $PSScriptRoot "profile.ps1")
$Godot = Resolve-Godot $Godot $root

$folder = if ($Name) { $Name } else { "full" }
if ($Name) {
    if (-not (Test-Path (Get-ProfilePath $root $Name))) {
        throw "Chưa có danh sách đồ '$Name' — tạo bằng cách chơi thử: tools\web_export\record.ps1 -Name $Name"
    }
    $env:WEB_PROFILE = $Name
    $env:WEB_PROFILE_REPORT = Join-Path $root "build\web\$Name-report.txt"
} else {
    Remove-Item Env:WEB_PROFILE, Env:WEB_PROFILE_REPORT -ErrorAction SilentlyContinue
}
$env:WEB_TEXTURES = $Textures
$env:WEB_WEBP_QUALITY = $Quality.ToString([Globalization.CultureInfo]::InvariantCulture)
$outDir = Join-Path $root "build\web\$folder"
if (Test-Path $outDir) { Remove-Item $outDir -Recurse -Force }
New-Item -ItemType Directory -Force $outDir | Out-Null
$out = Join-Path $outDir "index.html"

$mode = if ($DebugBuild) { "--export-debug" } else { "--export-release" }
Write-Host ">> Đang xuất bản web '$folder' (lần đầu trên máy có thể mất 15-20 phút) — $Godot"
$log = Join-Path $root "build\web\$folder-export.log"
$errLog = Join-Path $root "build\web\$folder-export.err.log"
# Start-Process: Windows PowerShell turns a native stderr line into an error, fatal under "Stop".
$p = Start-Process $Godot -ArgumentList @("--headless", "--path", "`"$root`"", $mode, "Web", "`"$out`"") -NoNewWindow -Wait -PassThru `
    -RedirectStandardOutput $log -RedirectStandardError $errLog
$code = $p.ExitCode
Select-String -Path $log, $errLog -Pattern '\[WebExportFilter\]|ERROR|SCRIPT ERROR' | ForEach-Object { Write-Host $_.Line }
if ($code -ne 0 -or -not (Test-Path (Join-Path $outDir "index.pck"))) {
    throw "Export lỗi (exit $code), xem $log"
}

Write-Host ""
Write-Host "Các file trong build\web\${folder}:"
Get-ChildItem $outDir -File | Sort-Object Length -Descending |
    Format-Table @{ n = "MB"; e = { "{0,8:N2}" -f ($_.Length / 1MB) } }, Name -AutoSize | Out-String | Write-Host
$total = (Get-ChildItem $outDir -File | Measure-Object Length -Sum).Sum / 1MB
Write-Host ("Tổng: {0:N1} MB" -f $total)
if ($Name) { Write-Host "Thư mục nào nặng / bị bỏ lại: $env:WEB_PROFILE_REPORT" }
Write-Host "Bước tiếp: chạy thử (serve.ps1 -Dir build\web\$folder) rồi deploy.ps1 -Name $folder"

if ($Serve) {
    & (Join-Path $PSScriptRoot "serve.ps1") -Dir $outDir -Port $Port -Open
}
