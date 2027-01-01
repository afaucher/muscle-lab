@echo off
rem What does the graphics card spend its time on? Opens the game for about a minute, turns one thing off at a time and measures. Close other heavy programs first.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\godot\run.ps1" -Gpu %*
pause
