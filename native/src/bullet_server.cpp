#include "bullet_server.h"

using namespace godot;

void BulletServer::_bind_methods() {
    ClassDB::bind_method(D_METHOD("spawn", "position", "velocity"), &BulletServer::spawn);
    ClassDB::bind_method(D_METHOD("get_count"), &BulletServer::get_count);
    ClassDB::bind_method(D_METHOD("set_texture", "texture"), &BulletServer::set_texture);
    ClassDB::bind_method(D_METHOD("set_player_position", "position"), &BulletServer::set_player_position);
    ADD_SIGNAL(MethodInfo("player_hit"));
    ADD_SIGNAL(MethodInfo("grazed", PropertyInfo(Variant::INT, "count")));
}

void BulletServer::_ready() {
    Ref<QuadMesh> quad;
    quad.instantiate();
    quad->set_size(Vector2(8, -8));
    
    multi_mesh.instantiate();
    multi_mesh->set_transform_format(MultiMesh::TRANSFORM_2D);
    multi_mesh->set_mesh(quad);
    multi_mesh->set_instance_count(MAX_BULLETS);
    multi_mesh->set_visible_instance_count(0);
    
    set_texture_filter(TEXTURE_FILTER_NEAREST);
}

void BulletServer::set_player_position(Vector2 position) {
    player_position = position;
}

void BulletServer::set_texture(const Ref<Texture2D> &new_texture) {
    texture = new_texture;
}

void BulletServer::spawn(Vector2 position, Vector2 velocity) {
    if (bullets.size() >= MAX_BULLETS) {
        return;
    }
    BulletData bullet;
    bullet.position = position;
    bullet.velocity = velocity;
    bullets.push_back(bullet);
}

int BulletServer::get_count() const
{
    return static_cast<int>(bullets.size());
}

void BulletServer::_physics_process(double delta) 
{
    for (auto& bullet : bullets) {
        bullet.position += bullet.velocity * static_cast<float>(delta);
    }
    
    Rect2 area(-16, -16, 368, 480);
    int grazes =0;
    bool hit = false;
    for (int i = static_cast<int>(bullets.size()) - 1; i >= 0; i--)
    {
        BulletData &bullet = bullets[i];
        float distance = bullet.position.distance_to(player_position);
        bool remove = !area.has_point(bullet.position);
        if (distance <= hit_radius)
        {
            hit = true;
            remove = true;
        }
        else if (distance <= graze_radius && !bullet.grazed)
        {
            grazes++;
            bullet.grazed = true;
        }
        
        if (remove) {
            bullets[i] = bullets.back();
            bullets.pop_back();
        }
    }
    
    for (int i = 0; i < static_cast<int>(bullets.size()); i++) {
        multi_mesh->set_instance_transform_2d(i, Transform2D(0.0f, bullets[i].position));
    }
    multi_mesh->set_visible_instance_count(static_cast<int>(bullets.size()));
    queue_redraw();
    
    if (hit) {
        emit_signal("player_hit");
    }
    if (grazes > 0) {
        emit_signal("grazed", grazes);
    }
}

void BulletServer::_draw() {
    draw_multimesh(multi_mesh, texture);
}