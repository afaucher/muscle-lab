@echo off
rem Double-click to teach the demons to walk. It tries thousands of walks and keeps the best settings in gaits\.
rem Close the window whenever you like: it saves after every round and carries on from there next time.
setlocal
cd /d "%~dp0"
set /a N=%NUMBER_OF_PROCESSORS%-6
if %N% LSS 1 set N=1
if not exist gaits mkdir gaits
echo Using %N% of %NUMBER_OF_PROCESSORS% processor threads, at low priority.
echo First the unhurt walk, 45 minutes. Then each kind of leg damage, about 7 hours in all.
start "" /b /wait /belownormal godot\bin\tune.exe --model godot\data\demon.mjb --pose godot\data\demon.json --cases intact --minutes 45 --threads %N% --out gaits
start "" /b /wait /belownormal godot\bin\tune.exe --model godot\data\demon.mjb --pose godot\data\demon.json --cases all --minutes 420 --threads %N% --out gaits
echo Finished.
pause
