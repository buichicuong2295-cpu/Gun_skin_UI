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
# Profile web: $name
#
# Những texture / âm thanh / Spine được pack vào bản web của prototype này. Code, scene, json
# luôn được pack, không cần liệt kê.
#   - Mỗi dòng res://... là một file, hoặc một thư mục nếu kết thúc bằng "/" (pack cả thư mục).
#   - Bỏ bớt: xoá dòng, hoặc thêm "#" ở đầu dòng.
#   - Thêm: nhờ agent chơi thêm màn / tính năng đó (record.ps1 gộp vào đây), hoặc tự ghi đường dẫn.
#   - Số MB sau mỗi thư mục là dung lượng file gốc, để biết cái nào nặng.
# Agent làm theo skill .claude/skills/web-export (ghi: record.ps1, xuất: export.ps1 -Name $name).
# Báo cáo sau khi xuất: build\web\$name-report.txt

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
    Write-Host ("Profile hiện pack {0} file texture / âm thanh / Spine, {1:N1} MB (file gốc). Nặng nhất:" -f $media.Count, $total)
    $media | Group-Object { $_.Substring(0, $_.LastIndexOf("/") + 1) } | ForEach-Object {
        [pscustomobject]@{ MB = [math]::Round((($_.Group | ForEach-Object { Get-ResSize $root $_ } | Measure-Object -Sum).Sum / 1MB), 2); Files = $_.Count; Folder = $_.Name }
    } | Sort-Object MB -Descending | Select-Object -First 10 | Format-Table -AutoSize | Out-String | Write-Host
}
