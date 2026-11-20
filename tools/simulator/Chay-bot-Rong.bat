@echo off
setlocal
if not defined ICA_GODOT_BIN if not defined GODOT_BIN if exist "D:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe" set "ICA_GODOT_BIN=D:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\run-game.ps1" -Scene res://tools/simulator/dragon_rare_bot.tscn
if errorlevel 1 pause
