#pragma once
#include <godot_cpp/classes/node2d.hpp>
#include <godot_cpp/classes/multi_mesh.hpp>
#include <godot_cpp/classes/quad_mesh.hpp>
#include <godot_cpp/classes/texture2d.hpp>
#include <vector>

struct BulletData
{
    bool grazed = false;
    godot::Vector2 position;
    godot::Vector2 velocity;
};

class BulletServer : public godot::Node2D
{
    GDCLASS(BulletServer, godot::Node2D)
    
    std::vector<BulletData> bullets;
    
    static constexpr int MAX_BULLETS = 5000;
    
    godot::Ref<godot::MultiMesh> multi_mesh;
    godot::Ref<godot::Texture2D> texture;
    godot::Vector2 player_position = godot::Vector2(-1000, -1000);
    float hit_radius = 4.0f;
    float graze_radius = 18.0f;
    
    protected:
        static void _bind_methods();
    
    public:
        void _ready() override;
        void set_player_position(godot::Vector2 position);
        void set_texture(const godot::Ref<godot::Texture2D> &new_texture);
        void spawn(godot::Vector2 position, godot::Vector2 velocity);
        int get_count() const;
        void _physics_process(double delta) override;
        void _draw() override;
};