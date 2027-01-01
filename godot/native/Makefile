# Builds godot/bin/demon.windows.dll. Close the game first: a DLL in use can't be replaced. From the repo root:
#   mingw32-make -j16 -f godot/native/Makefile GCPP=<godot-cpp> KIT=<native-kit> OUT=<scratch folder>
# mingw32-make and g++ come from WinLibs GCC 16.2.0, unpacked anywhere, its mingw64/bin first in PATH:
#   https://github.com/brechtsanders/winlibs_mingw/releases/tag/16.2.0posix-23.1.3-14.0.0-msvcrt-r3 (the x86_64 zip)
#   sha256 62af32ea58acdea1318ea5dd8eb7017eaee694dd40b269d52a59c769dcfefb82
# GCPP: godot-cpp at commit 27d9dd23 (API 4.5) with gen/ made. KIT: eigen/ and mjw/ (MuJoCo 4.2.0), from native-kit.zip.
# The bindings must be built by the same GCC as the game's code, so the first run builds them too (about 7 minutes).
# ARCH: x86-64-v3 is AVX2, Intel Haswell (2013) and AMD Excavator (2015) or later. On a Ryzen 9 7950X3D it took a quarter
# off a tick; znver4 (AVX-512) and -flto were no faster. The assembler flag is needed: 64-bit Windows keeps the stack
# to 16 bytes, and GCC's aligned AVX moves crash on it.
ARCH ?= x86-64-v3
OUT ?= godot/tmp/native
rwild = $(foreach d,$(wildcard $1/*),$(call rwild,$d,$2) $(filter $2,$d))
N := godot/native/src
API := $(patsubst $(GCPP)/%.cpp,$(OUT)/api/%.o,$(call rwild,$(GCPP)/src,%.cpp) $(call rwild,$(GCPP)/gen/src,%.cpp))
OWN := $(patsubst $(N)/%.cpp,$(OUT)/own/%.o,$(wildcard $(N)/*.cpp))
ALL := -O3 -std=c++17 -fno-exceptions -DNDEBUG -DWINDOWS_ENABLED -DTHREADS_ENABLED -w -I$(GCPP)/include -I$(GCPP)/gen/include -I$(GCPP)/gdextension

godot/bin/demon.windows.dll: $(OWN) $(OUT)/libgodot-cpp.a
	g++ -shared -o $@ $^ $(KIT)/mjw/lib/mujoco.lib -static -static-libgcc -static-libstdc++ -Wl,--strip-all
$(OUT)/libgodot-cpp.a: $(API)
	$(file >$@.txt,$^)
	ar rcs $@ @$@.txt
$(OUT)/api/%.o: $(GCPP)/%.cpp
	@cmake -E make_directory $(@D)
	g++ $(ALL) -march=x86-64-v2 -c $< -o $@
$(OUT)/own/%.o: $(N)/%.cpp $(wildcard $(N)/*.h $(N)/*.inc)
	@cmake -E make_directory $(@D)
	g++ $(ALL) -ffast-math -march=$(ARCH) -Wa,-muse-unaligned-vector-move -DEIGEN_NO_EXCEPTIONS -D_USE_MATH_DEFINES -I$(N) -I$(KIT)/eigen -I$(KIT)/mjw/include -c $< -o $@

# The trainers, from the same source as the game:  mingw32-make -j3 -f godot/native/Makefile trainers KIT=<native-kit> WALK=27 CRAWL=7 ARMS=4
# Give each a new number, compare it with the old one on copies of gaits/ (tune.cpp's --check; the others with 0 minutes), then name it in coach/plan.txt.
WALK ?= 26
CRAWL ?= 6
ARMS ?= 3
TRAINER = g++ -O3 -ffast-math -march=$(ARCH) -Wa,-muse-unaligned-vector-move -std=c++17 -w -D_USE_MATH_DEFINES -I$(N) -I$(KIT)/eigen -I$(KIT)/mjw/include $^ $(KIT)/mjw/lib/mujoco.lib -static -Wl,--strip-all -o $@
trainers: godot/bin/coach_walk_$(WALK).exe godot/bin/coach_crawl_$(CRAWL).exe godot/bin/coach_arms_$(ARMS).exe
godot/bin/coach_walk_$(WALK).exe: godot/native/tune/tune.cpp $(addprefix $(N)/,muscle_body.cpp touch.cpp)
	$(TRAINER)
godot/bin/coach_crawl_$(CRAWL).exe: godot/native/crawltest.cpp $(addprefix $(N)/,muscle_body.cpp crawl.cpp learned.cpp arms.cpp touch.cpp abilities.cpp)
	$(TRAINER)
godot/bin/coach_arms_$(ARMS).exe: godot/native/tune/blows.cpp $(addprefix $(N)/,arms.cpp muscle_body.cpp touch.cpp)
	$(TRAINER)
.PHONY: trainers
