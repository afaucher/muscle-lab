#!/bin/sh
# Builds the add-on. Needs godot-cpp and the MuJoCo 4.2.0 release unpacked beside this folder, and Eigen.
set -e; cd "$(dirname "$0")"; G=godot-cpp; I="-I$G/include -I$G/gen/include -I$G/gdextension -Igame/native/src -I/usr/include/eigen3 -Ieigen"; S="game/native/src/*.cpp"; F="-O3 -ffast-math -march=x86-64-v2 -std=c++17 -fno-exceptions -DEIGEN_NO_EXCEPTIONS -w -D_USE_MATH_DEFINES"
[ "$1" = win ] || { g++ $F -fPIC -shared $S $I -Imjl/mujoco-4.2.0/include -o game/bin/libdemon.linux.so $G/bin/libgodot-cpp.linux.template_release.x86_64.a -Lmjl/mujoco-4.2.0/lib -lmujoco -Wl,-rpath,'$ORIGIN' -lpthread; cp -L mjl/mujoco-4.2.0/lib/libmujoco.so.4.2.0 game/bin/; }
[ "$1" = linux ] || { x86_64-w64-mingw32-g++-win32 $F -shared $S $I -Imjw/include -o game/bin/demon.windows.dll $G/bin/libgodot-cpp.windows.template_release.x86_64.a mjw/lib/mujoco.lib -static -static-libgcc -static-libstdc++ -Wl,--strip-all; cp mjw/bin/mujoco.dll game/bin/; }
ls -la game/bin
