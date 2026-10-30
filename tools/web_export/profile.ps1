# Đọc / ghi profile web (tools\web_export\profiles\<tên>.txt); dot-source từ record.ps1 / export.ps1.
# Cùng định dạng mà addons\web_export_filter\web_profile_export_plugin.gd đọc lúc export:
# mỗi dòng một đường dẫn res:// (file, hoặc thư mục kết thúc bằng "/"), "#" là ghi chú.

$MediaExt = @(".png", ".jpg", ".jpeg", ".webp", ".mp3", ".ogg", ".wav", ".spine-json", ".skel")  # = MEDIA_EXT của plugin

function Test-MediaPath([string]$p) { return $MediaExt -contains [IO.Path]::GetExtension($p).ToLower() }

function Get-ProfilePath([string]$root, [string]$name) {
    return Join-Path $root "tools\web_export\profiles\$name.txt"
}

function Get-ResFile([string]$root, [string]$res) {
    return Join-Path $root ($res.Substring(6) -replace '/', '\')
}

function Get-ResSize([string]$root, [string]$res) {
    $f = Get-ResFile $root $res
    if (Test-Path $f -PathType Leaf) { return (Get-Item $f).Length }
    return 0
}

function Read-ProfileEntries([string]$file) {
    $out = @()
    foreach ($line in [IO.File]::ReadAllLines($file)) {
        $s = $line.Split("#")[0].Trim()
        if ($s.StartsWith("res://")) { $out += $s }
    }
    return $out
}

function Test-Covered([string]$res, $entries) {
    foreach ($e in $entries) {
        if ($e -eq $res -or ($e.EndsWith("/") -and $res.StartsWith($e))) { return $true }
    }
    return $false
}

# Media files the profile packs (direct media lines + everything under folder lines).
function Get-ProfileMedia([string]$root, $entries) {
    $set = [Collections.Generic.HashSet[string]]::new()
    foreach ($e in $entries) {
        if ($e.EndsWith("/")) {
            $dir = Get-ResFile $root $e
            if (Test-Path $dir) {
                Get-ChildItem $dir -Recurse -File | Where-Object { $MediaExt -contains $_.Extension.ToLower() } | ForEach-Object {
                    [void]$set.Add("res://" + $_.FullName.Substring($root.Length + 1).Replace("\", "/"))
                }
            }
        } elseif (Test-MediaPath $e) {
            [void]$set.Add($e)
        }
    }
    return $set
}

function Write-ProfileHeader([string]$file, [string]$name) {
    New-Item -ItemType Directory -Force (Split-Path $file) | Out-Null
    $text = @"
# Danh sách đồ mang theo của bản web "$name"
#
# Bản web chỉ mang theo những hình ảnh, âm thanh, hoạt ảnh có trong danh sách này, để nhẹ hơn
# bản đầy đủ. Danh sách được ghi tự động khi chơi thử qua các màn của prototype (nhờ agent:
# "chơi thêm màn X cho bản web $name"); phần chữ, nút bấm, cách game chạy thì luôn có sẵn.
#
#   - Mỗi dòng res://... là một file; dòng kết thúc bằng "/" là cả một thư mục.
#   - Bỏ bớt cho nhẹ: xoá dòng, hoặc thêm "#" ở đầu dòng. Bỏ nhầm thì chỗ đó trên web sẽ trống.
#   - Số MB ở cuối dòng cho biết cái nào nặng.
#   - Bản web bị thiếu hình / mất tiếng: chơi thêm chỗ đó một lần, danh sách tự bổ sung.
# Sau khi xuất bản web, xem build\web\$name-report.txt để biết thư mục nào chiếm nhiều nhất.
# (Dành cho agent: skill .claude/skills/web-export; ghi record.ps1, xuất export.ps1 -Name $name.)

"@
    [IO.File]::WriteAllText($file, $text.Replace("`r`n", "`n"), [Text.UTF8Encoding]::new($false))
}

# Appends the files grouped by folder; a folder all of whose media were loaded
# becomes one folder line (it then also packs files added there later).
function Add-ProfileSection([string]$root, [string]$file, $paths, [string]$title) {
    $lines = @("", "# ---- $title ----")
    foreach ($g in ($paths | Group-Object { $_.Substring(0, $_.LastIndexOf("/") + 1) } | Sort-Object Name)) {
        $dir = Get-ResFile $root $g.Name
        $all = @(Get-ChildItem $dir -File -ErrorAction SilentlyContinue | Where-Object { $MediaExt -contains $_.Extension.ToLower() })
        $subdirs = @(Get-ChildItem $dir -Directory -ErrorAction SilentlyContinue)
        $mb = ($g.Group | ForEach-Object { Get-ResSize $root $_ } | Measure-Object -Sum).Sum / 1MB
        if ($all.Count -gt 0 -and $all.Count -eq $g.Count -and $subdirs.Count -eq 0) {
            $lines += "{0}    # cả thư mục: {1} file, {2:N2} MB" -f $g.Name, $g.Count, $mb
        } else {
            $lines += "# {0}  ({1}/{2} file, {3:N2} MB)" -f $g.Name, $g.Count, $all.Count, $mb
            foreach ($p in $g.Group) {
                $lines += "{0}    # {1:N2} MB" -f $p, ((Get-ResSize $root $p) / 1MB)
            }
        }
    }
    [IO.File]::AppendAllText($file, (($lines -join "`n") + "`n"), [Text.UTF8Encoding]::new($false))
}

function Show-ProfileSummary([string]$root, [string]$file) {
    $media = Get-ProfileMedia $root (Read-ProfileEntries $file)
    $total = ($media | ForEach-Object { Get-ResSize $root $_ } | Measure-Object -Sum).Sum / 1MB
    Write-Host ("Danh sách hiện có {0} file hình / âm thanh / hoạt ảnh, {1:N1} MB. Các thư mục nặng nhất:" -f $media.Count, $total)
    $media | Group-Object { $_.Substring(0, $_.LastIndexOf("/") + 1) } | ForEach-Object {
        [pscustomobject]@{ MB = [math]::Round((($_.Group | ForEach-Object { Get-ResSize $root $_ } | Measure-Object -Sum).Sum / 1MB), 2); Files = $_.Count; Folder = $_.Name }
    } | Sort-Object MB -Descending | Select-Object -First 10 | Format-Table -AutoSize | Out-String | Write-Host
}
