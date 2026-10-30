# Serve a folder over http://localhost:<Port>/ (a web export cannot run from file://).
# No Python / Node needed. The export is nothreads, so no COOP/COEP headers.
# Ctrl+C to stop.
#
#   powershell -ExecutionPolicy Bypass -File tools\web_export\serve.ps1 -Dir build\web\event16 [-Port 8060] [-Open]
param(
    [Parameter(Mandatory = $true)][string]$Dir,
    [int]$Port = 8060,
    [switch]$Open
)
$ErrorActionPreference = "Stop"
$Dir = (Resolve-Path $Dir).Path
$mime = @{
    ".html" = "text/html; charset=utf-8"; ".js" = "application/javascript"; ".wasm" = "application/wasm"
    ".pck" = "application/octet-stream"; ".png" = "image/png"; ".svg" = "image/svg+xml"; ".ico" = "image/x-icon"
    ".json" = "application/json"; ".txt" = "text/plain; charset=utf-8"
}
$listener = New-Object Net.HttpListener
$listener.Prefixes.Add("http://localhost:$Port/")
try {
    $listener.Start()
} catch {
    throw "Port $Port đang bận (một serve khác còn chạy?): $($_.Exception.Message)"
}
$url = "http://localhost:$Port/"
Write-Host ">> $Dir  ->  $url   (Ctrl+C để dừng)"
if ($Open) { Start-Process $url }
try {
    while ($listener.IsListening) {
        # GetContextAsync + Wait(500) keeps Ctrl+C working in Windows PowerShell.
        $task = $listener.GetContextAsync()
        while (-not $task.Wait(500)) { }
        $ctx = $task.Result
        $rel = [Uri]::UnescapeDataString($ctx.Request.Url.AbsolutePath.TrimStart("/"))
        if ($rel -eq "") { $rel = "index.html" }
        $path = [IO.Path]::GetFullPath((Join-Path $Dir $rel))
        $res = $ctx.Response
        try {
            if ($path.StartsWith($Dir) -and (Test-Path $path -PathType Leaf)) {
                $ext = [IO.Path]::GetExtension($path).ToLower()
                $res.ContentType = if ($mime.ContainsKey($ext)) { $mime[$ext] } else { "application/octet-stream" }
                $res.Headers.Add("Cache-Control", "no-cache")
                $fs = [IO.File]::OpenRead($path)
                $res.ContentLength64 = $fs.Length
                try { $fs.CopyTo($res.OutputStream) } finally { $fs.Close() }
                $code = 200
            } else {
                $res.StatusCode = 404
                $code = 404
            }
            Write-Host ("{0} /{1}" -f $code, $rel)
        } catch {
            # The browser dropped the connection (reload mid-download).
        } finally {
            $res.Close()
        }
    }
} finally {
    $listener.Stop()
}
