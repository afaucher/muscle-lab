@echo off
rem Newer walk trainer. Close tune.cmd first; this carries on from the same results.
setlocal
cd /d "%~dp0"
set /a N=%NUMBER_OF_PROCESSORS%-6
if %N% LSS 1 set N=1
start "" /b /wait /belownormal godot\bin\trainer.exe --model godot\data\demon.mjb --pose godot\data\demon.json --cases all --minutes 480 --threads %N% --out gaits
echo Finished.
pause
