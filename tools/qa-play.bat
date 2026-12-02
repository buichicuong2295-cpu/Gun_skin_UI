@echo off
rem Double-click launcher for tools\qa-play.ps1 (config, import, QA server, game); extra arguments are passed through.
powershell -ExecutionPolicy Bypass -File "%~dp0qa-play.ps1" %*
rem Keep the window open on failure so a double-click shows the error.
if errorlevel 1 pause
