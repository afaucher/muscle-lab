@echo off
rem Trains the demon on this PC: an hour on getting up, an hour on falling, rolling over and crawling, then limps, one injury after another.
rem Safe to close at any time: it saves as it goes, carries on next time, and the game picks up what it has learned when it starts.
setlocal
cd /d "%~dp0"
set /a THREADS=%NUMBER_OF_PROCESSORS%-6
if %THREADS% LSS 1 set THREADS=1
set FALLS=1
set GOOD=150
set SEEDS=24
set EACH=2
set SIGMA=.35
start "" /b /wait /belownormal godot\bin\crawltrainer.exe godot\data\demon.mjb godot\native\stand.txt up 60 gaits\up.txt
set SIGMA=
set EACH=
start "" /b /wait /belownormal godot\bin\crawltrainer.exe godot\data\demon.mjb godot\native\stand.txt whole 60 gaits
start "" /b /wait /belownormal godot\bin\trainer.exe --model godot\data\demon.mjb --pose godot\data\demon.json --cases calf_r,shin_r,glutes_r,hamstrings_seized_r,quads_r,leg_dead_r,both_quads --minutes 480 --threads %THREADS% --out gaits
echo Finished.
pause
