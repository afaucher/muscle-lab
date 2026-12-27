@echo off
rem Trains limps, one injury after another, for up to 8 hours. Safe to close: it saves as it goes and carries on next time.
setlocal
cd /d "%~dp0"
set /a N=%NUMBER_OF_PROCESSORS%-6
if %N% LSS 1 set N=1
start "" /b /wait /belownormal godot\bin\trainer.exe --model godot\data\demon.mjb --pose godot\data\demon.json --cases calf_r,shin_r,glutes_r,hamstrings_seized_r,quads_r,leg_dead_r,both_quads --minutes 480 --threads %N% --out gaits
echo Finished.
pause
