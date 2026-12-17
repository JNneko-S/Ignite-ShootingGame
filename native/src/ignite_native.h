#pragma once

#include <godot_cpp/classes/ref_counted.hpp>

class IgniteNative : public godot::RefCounted {
	GDCLASS(IgniteNative, godot::RefCounted)

protected:
	static void _bind_methods();

public:
	godot::String version() const;
	int count_in_circle(const godot::PackedVector2Array &points, godot::Vector2 center, float radius) const;
};
