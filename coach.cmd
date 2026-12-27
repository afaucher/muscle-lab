@echo off
rem Starts the coach: it trains the demon and decides for itself what to practise next. Close the window to stop.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0coach.ps1"
pause
