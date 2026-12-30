#!/bin/sh
# linux: ./build_tune.sh    windows: ./build_tune.sh win   (makes ../../bin/coach_walk_21.exe, which needs mujoco.dll beside it)
cd "$(dirname "$0")"; R=${R:-/home/claude/godot}; F="-O3 -ffast-math -march=x86-64-v2 -std=c++17 -w -I../src -I/usr/include/eigen3 tune.cpp ../src/muscle_body.cpp ../src/touch.cpp"
if [ "$1" = win ]; then x86_64-w64-mingw32-g++-win32 $(echo $F | sed s/x86-64-v2/x86-64-v3/) -Wa,-muse-unaligned-vector-move -D_USE_MATH_DEFINES -I$R/mjw/include $R/mjw/lib/mujoco.lib -static -Wl,--strip-all -o ../../bin/coach_walk_21.exe
else g++ $F -I$R/mjl/mujoco-4.2.0/include -L$R/mjl/mujoco-4.2.0/lib -lmujoco -Wl,-rpath,$R/mjl/mujoco-4.2.0/lib -lpthread -o /tmp/tune3; fi
# the blows:  coach_arms_1.exe
A="-O3 -ffast-math -march=x86-64-v2 -std=c++17 -w -I../src -I/usr/include/eigen3 blows.cpp ../src/arms.cpp ../src/muscle_body.cpp ../src/touch.cpp"
if [ "$1" = win ]; then x86_64-w64-mingw32-g++-win32 $A -D_USE_MATH_DEFINES -I$R/mjw/include $R/mjw/lib/mujoco.lib -static -Wl,--strip-all -o ../../bin/coach_arms_1.exe
else g++ $A -I$R/mjl/mujoco-4.2.0/include -L$R/mjl/mujoco-4.2.0/lib -lmujoco -Wl,-rpath,$R/mjl/mujoco-4.2.0/lib -lpthread -o /tmp/blows; fi
