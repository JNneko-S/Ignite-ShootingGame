#include "ignite_native.h"

#include <godot_cpp/core/class_db.hpp>

using namespace godot;

void IgniteNative::_bind_methods() {
	ClassDB::bind_method(D_METHOD("version"), &IgniteNative::version);
	ClassDB::bind_method(D_METHOD("count_in_circle", "points", "center", "radius"), &IgniteNative::count_in_circle);
}

int IgniteNative::count_in_circle(const PackedVector2Array &points, Vector2 center, float radius) const {
	int count = 0;
	for (int i = 0; i < points.size(); i++) {
		Vector2 point = points[i];
		if ((point - center).length() <= radius) {
			count++;
		}
	}
	return count;
}

String IgniteNative::version() const {
	return "ignite native 0.1";
}
