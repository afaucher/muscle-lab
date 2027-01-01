@echo off
rem Double-click to play.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0godot\run.ps1" %*
if errorlevel 1 pause
