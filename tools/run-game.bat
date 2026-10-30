@echo off
rem Double-click launcher for tools\run-game.ps1; extra arguments are passed through.
rem Always -Control, so an agent can attach with sim_ctl.ps1 at any time; skipped
rem when the arguments already mention it (passing a switch twice is an error).
set "ctl=-Control"
echo(%* | findstr /i /c:"-control" >nul && set "ctl="
powershell -ExecutionPolicy Bypass -File "%~dp0run-game.ps1" %ctl% %*
rem Keep the window open on failure so a double-click shows the error.
if errorlevel 1 pause
