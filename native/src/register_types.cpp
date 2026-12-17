#include <gdextension_interface.h>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include "bullet_server.h"

#include "ignite_native.h"

using namespace godot;

static void initialize_ignite(ModuleInitializationLevel level) {
	if (level == MODULE_INITIALIZATION_LEVEL_SCENE) {
		GDREGISTER_CLASS(IgniteNative);
		GDREGISTER_RUNTIME_CLASS(BulletServer);
	}
}

static void uninitialize_ignite(ModuleInitializationLevel level) {
}

extern "C" GDExtensionBool GDE_EXPORT ignite_library_init(GDExtensionInterfaceGetProcAddress get_proc_address,
		const GDExtensionClassLibraryPtr library, GDExtensionInitialization *initialization) {
	GDExtensionBinding::InitObject init(get_proc_address, library, initialization);
	init.register_initializer(initialize_ignite);
	init.register_terminator(uninitialize_ignite);
	init.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return init.init();
}
