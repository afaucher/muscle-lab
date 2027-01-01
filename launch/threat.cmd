@echo off
rem How dangerous is each enemy? A stand-in player with your aim fights every kind, alone and in waves. No window opens; the table takes some minutes.
rem   threat.cmd                 every kind
rem   threat.cmd claws+pipe 8 5  only these: 8 rounds each, waves of 5
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\godot\run.ps1" -Threat %*
pause
