#include "demon.h"
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
using namespace godot;
static void begin(ModuleInitializationLevel l) { if (l == MODULE_INITIALIZATION_LEVEL_SCENE) GDREGISTER_CLASS(Demon); }
static void end(ModuleInitializationLevel) {}
extern "C" GDExtensionBool GDE_EXPORT demon_init(GDExtensionInterfaceGetProcAddress g, GDExtensionClassLibraryPtr l, GDExtensionInitialization *r) { GDExtensionBinding::InitObject i(g, l, r); i.register_initializer(begin); i.register_terminator(end); i.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE); return i.init(); }
