#!/bin/sh
# linux: ./build_tune.sh    windows: ./build_tune.sh win   (makes win/tune.exe, needs mujoco.dll beside it)
R=/home/claude/godot; F="-O3 -ffast-math -march=x86-64-v2 -std=c++17 -w -I. -I/usr/include/eigen3 tune.cpp muscle_body.cpp"
if [ "$1" = win ]; then mkdir -p win; x86_64-w64-mingw32-g++-win32 $F -D_USE_MATH_DEFINES -I$R/mjw/include $R/mjw/lib/mujoco.lib -static -o win/tune.exe && cp $R/mjw/bin/mujoco.dll demon.mjb demon.json win/ && ls -la win
else g++ $F -I$R/mjl/mujoco-4.2.0/include -L$R/mjl/mujoco-4.2.0/lib -lmujoco -Wl,-rpath,$R/mjl/mujoco-4.2.0/lib -lpthread -o tune; fi
