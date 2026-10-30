# Bước 2 của bản web (bước 1: export.ps1 -> build\web\<Name>): deploy lên một zdeploy app bằng tài
# khoản zdeploy đang đăng nhập trên máy. Mặc định app ica-gd (https://ica-gd.zingplay.dev,
# https://deploy.zingplay.com/sites/524068); app khác thì -AppId (zdeploy app list).
#
#   powershell -ExecutionPolicy Bypass -File tools\web_export\deploy.ps1 -Name event16
#   ... -Name event16 -AppId <id> -Url https://<domain>   # Url chỉ để in ra (zdeploy domain list -a <id>)
#
# Image: tools\web_export\docker\Dockerfile (nginx; sửa thì chạy trivy-prescan cho tools\web_export\docker).
# File .wasm/.js/.html được gzip sẵn (nginx gzip_static); .pck để nguyên.
param(
    [Parameter(Mandatory = $true)][string]$Name,
    [string]$AppId = "bIfKcCv5-JodlIhzWlRHE",
    [string]$Url   = "https://ica-gd.zingplay.dev"
)
$ErrorActionPreference = "Stop"
$root = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$site = Join-Path $root "build\web\$Name"
if (-not (Test-Path (Join-Path $site "index.pck"))) {
    throw "Chưa có bản export build\web\$Name — chạy tools\web_export\export.ps1 -Name $Name trước"
}
if (-not (Get-Command zdeploy -ErrorAction SilentlyContinue)) {
    throw "Chưa cài zdeploy CLI (skill zdeploy, hoặc npm i -g https://deploy.zingplay.com/cli/zdeploy-latest.tgz)"
}
& zdeploy verify
if ($LASTEXITCODE -ne 0) { throw "zdeploy chưa đăng nhập: zdeploy login" }

$ctx = Join-Path $root "build\web\_deploy"
if (Test-Path $ctx) { Remove-Item $ctx -Recurse -Force }
New-Item -ItemType Directory -Force (Join-Path $ctx "site") | Out-Null
Copy-Item (Join-Path $PSScriptRoot "docker\Dockerfile"), (Join-Path $PSScriptRoot "docker\nginx.conf") $ctx
Copy-Item (Join-Path $site "*") (Join-Path $ctx "site") -Recurse

# Not the .pck: mostly WebP / binary already, gzip saves little and doubles the upload (m3 keeps it raw too).
foreach ($f in Get-ChildItem (Join-Path $ctx "site") -File | Where-Object { $_.Extension -in ".wasm", ".js", ".html" }) {
    $in = [IO.File]::OpenRead($f.FullName)
    $out = [IO.File]::Create($f.FullName + ".gz")
    $gz = New-Object IO.Compression.GZipStream($out, [IO.Compression.CompressionLevel]::Optimal)
    try { $in.CopyTo($gz) } finally { $gz.Dispose(); $out.Dispose(); $in.Dispose() }
}
# What a browser downloads: the .gz of a file when there is one, else the file.
$files = Get-ChildItem (Join-Path $ctx "site") -File
$raw = ($files | Where-Object { $_.Extension -ne ".gz" } | Measure-Object Length -Sum).Sum / 1MB
$download = ($files | Where-Object { $_.Extension -eq ".gz" -or -not (Test-Path ($_.FullName + ".gz")) } | Measure-Object Length -Sum).Sum / 1MB
Write-Host ("Site {0:N1} MB, trình duyệt tải về {1:N1} MB (có gzip)" -f $raw, $download)

Write-Host ">> zdeploy app deploy -a $AppId ($Name)"
Push-Location $ctx
try {
    & zdeploy app deploy --local -a $AppId --build-type dockerfile -y
    $code = $LASTEXITCODE
} finally {
    Pop-Location
}
# The CLI gives up waiting after ~180 s ("No new deployment appeared") while the server still builds it.
if ($code -ne 0) {
    Write-Host "zdeploy thoát $code — có thể deploy vẫn đang chạy trên server: zdeploy app logs -a $AppId" -ForegroundColor Yellow
    exit $code
}
Write-Host "Xong: $Url"
