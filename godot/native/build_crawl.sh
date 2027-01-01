#!/bin/sh
# windows: makes ../bin/coach_crawl_N.exe, which needs mujoco.dll beside it.   ./build_crawl.sh N
cd "$(dirname "$0")"; R=${R:-/home/claude/godot}; x86_64-w64-mingw32-g++-win32 -O3 -ffast-math -march=x86-64-v2 -std=c++17 -w -Isrc -I/usr/include/eigen3 -D_USE_MATH_DEFINES -I$R/mjw/include crawltest.cpp src/muscle_body.cpp src/crawl.cpp src/learned.cpp src/arms.cpp src/touch.cpp src/abilities.cpp $R/mjw/lib/mujoco.lib -static -Wl,--strip-all -o ../bin/coach_crawl_$1.exe
