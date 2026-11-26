param([string]$Godot = 'D:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe')
$ErrorActionPreference = 'Stop'
$taskRoot = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$logDir = Join-Path $taskRoot 'qa_logs'
$taskData = Join-Path $logDir ('ui-v2-data-' + (Get-Date -Format 'yyyyMMdd_HHmmss'))
New-Item -ItemType Directory -Force $taskData | Out-Null
$savedPort = $env:PORT
$savedHost = $env:HOST
$savedData = $env:DATA_DIR
$savedDiagnostics = $env:ICA_QA_DIAGNOSTICS
$taskListener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)
$taskListener.Start()
$taskPort = $taskListener.LocalEndpoint.Port
$taskListener.Stop()
$env:PORT = [string]$taskPort
$env:HOST = '127.0.0.1'
$env:DATA_DIR = $taskData
$env:ICA_QA_DIAGNOSTICS = '1'
$backend = $null
$verifier = $null
try {
    $taskServerLog = Join-Path $taskData 'server.log'
    $taskServerErrors = Join-Path $taskData 'server-errors.log'
    $backend = Start-Process (Get-Command node).Source -ArgumentList @('src/server.js') -WorkingDirectory $PSScriptRoot -WindowStyle Hidden -PassThru -RedirectStandardOutput $taskServerLog -RedirectStandardError $taskServerErrors
    for ($attempt = 0; $attempt -lt 30; $attempt++) {
        if ($backend.HasExited) { throw 'Temporary QA backend failed to start. Check ui-v2-server-errors.log.' }
        if (Select-String -Path $taskServerLog -Pattern 'qa_ready' -Quiet) {
            try { $health = Invoke-RestMethod ('http://127.0.0.1:' + $taskPort + '/healthz'); break } catch {}
        }
        Start-Sleep -Milliseconds 100
    }
    if (-not $health.ok) { throw 'Temporary QA backend was not ready.' }
    $arguments = @('--headless', '--verbose', '--path', "`"$taskRoot`"", 'res://tests/scene/skin_qa_headless.tscn', '--', '--qa-verification', ('--qa-port=' + $taskPort))
    $verifier = Start-Process $Godot -ArgumentList $arguments -WorkingDirectory $taskRoot -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $logDir 'ui-v2-flow.log') -RedirectStandardError (Join-Path $logDir 'ui-v2-flow-errors.log')
    @{server=$backend.Id;verifier=$verifier.Id;port=$taskPort;data=$taskData} | ConvertTo-Json | Set-Content (Join-Path $logDir 'ui-v2-processes.json')
    if (-not $verifier.WaitForExit(180000)) { throw 'Headless verification timed out.' }
    $line = Select-String -Path (Join-Path $logDir 'ui-v2-flow.log') -Pattern '\[SkinQA_RESULT\] (.+)' | Select-Object -Last 1
    if (-not $line) { throw 'Headless verification produced no result.' }
    $result = $line.Matches[0].Groups[1].Value | ConvertFrom-Json
    $scriptErrors = Select-String -Path (Join-Path $logDir 'ui-v2-flow-errors.log') -Pattern 'SCRIPT ERROR|Parse Error|Failed loading resource|Error loading resource|Resource file not found'
    if ($result.failures.Count -gt 0 -or $scriptErrors -or $verifier.ExitCode -ne 0) { throw 'Headless verification failed. Check ui-v2-flow logs.' }
    $result | ConvertTo-Json -Compress
} finally {
    if ($verifier -and -not $verifier.HasExited) { & taskkill /PID $verifier.Id /T /F | Out-Null }
    if ($backend -and -not $backend.HasExited) { Stop-Process -Id $backend.Id -Force }
    $env:PORT = $savedPort
    $env:HOST = $savedHost
    $env:DATA_DIR = $savedData
    $env:ICA_QA_DIAGNOSTICS = $savedDiagnostics
}
