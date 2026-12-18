#include "bullet_server.h"

using namespace godot;

// GDScript から使えるようにする(メソッド名・引数名・シグナル)
void BulletServer::_bind_methods() {
    ClassDB::bind_method(D_METHOD("register_type", "texture", "hframes", "frame_time", "hit_radius", "size"), &BulletServer::register_type);
    ClassDB::bind_method(D_METHOD("spawn", "position", "velocity", "type"), &BulletServer::spawn);
    ClassDB::bind_method(D_METHOD("get_count"), &BulletServer::get_count);
    ClassDB::bind_method(D_METHOD("set_player_position", "position"), &BulletServer::set_player_position);
    ClassDB::bind_method(D_METHOD("set_graze_radius", "radius"), &BulletServer::set_graze_radius);
    ClassDB::bind_method(D_METHOD("set_graze_active", "active"), &BulletServer::set_graze_active);
    ADD_SIGNAL(MethodInfo("player_hit"));
    ADD_SIGNAL(MethodInfo("grazed", PropertyInfo(Variant::VECTOR2, "position"), PropertyInfo(Variant::INT, "density")));
}

// ドット絵がぼやけないように、拡大は最近傍にする
void BulletServer::_ready() {
    set_texture_filter(TEXTURE_FILTER_NEAREST);
}

// 自機の位置を覚える(当たり判定とグレイズの基準)
void BulletServer::set_player_position(Vector2 position) {
    player_position = position;
}

// グレイズする/しないを切り替える
void BulletServer::set_graze_active(bool active) {
    graze_active = active;
}

void BulletServer::set_graze_radius(float radius)
{
    graze_radius = radius;
}



// 弾の種類を登録して、その番号を返す(spawn の type に使う)
int BulletServer::register_type(const Ref<Texture2D> &texture, int hframes, float frame_time, float hit_radius, Vector2 size) {
    BulletType type;
    type.texture = texture;
    type.hframes = hframes;
    type.frame_time = frame_time;
    type.hit_radius = hit_radius;
    
    // 弾1発の見た目になる四角。縦を負にしているのは、画像が上下逆にならないようにするため
    Ref<QuadMesh> quad;
    quad.instantiate();
    quad->set_size(Vector2(size.x, -size.y));
    
    // MultiMesh は同じ形をまとめて1回で描く仕組み。コマ番号を渡すために、弾ごとのデータ(custom data)を使う
    // ※ 数を決める set_instance_count より前に、形式を決めておく必要がある
    type.multi_mesh.instantiate();
    type.multi_mesh->set_transform_format(MultiMesh::TRANSFORM_2D);
    type.multi_mesh->set_use_custom_data(true);
    type.multi_mesh->set_mesh(quad);
    type.multi_mesh->set_instance_count(MAX_BULLETS);
    type.multi_mesh->set_visible_instance_count(0);
    
    types.push_back(type);
    return static_cast<int>(types.size()) - 1;
}

// 弾を1発出す(上限を超えたときと、未登録の種類は出さない)
void BulletServer::spawn(Vector2 position, Vector2 velocity, int type) {
    if (bullets.size() >= MAX_BULLETS) {
        return;
    }
    if (type < 0 || type >= static_cast<int>(types.size())) {
        return;   // 登録されていない種類は出さない
    }
    BulletData bullet;
    bullet.type = type;
    bullet.position = position;
    bullet.velocity = velocity;
    bullets.push_back(bullet);
}

// いま飛んでいる弾の数
int BulletServer::get_count() const
{
    return static_cast<int>(bullets.size());
}

// 1フレームごとの流れ: ① 全弾を動かす ② 当たり判定・画面外を消す ③ 描画用データを書く ④ シグナルを出す
void BulletServer::_physics_process(double delta) 
{
    // ① 位置を進め、経過時間を足す
    for (auto& bullet : bullets) {
        bullet.position += bullet.velocity * static_cast<float>(delta);
        bullet.age += static_cast<float>(delta);
    }
    
    // ② 弾を後ろから順に調べる(消すときに、順番がずれないようにするため)
    Rect2 area(-16, -16, 368, 480);
    std::vector<Vector2> graze_positions;
    int density = 0;
    if (graze_active)
    {
        for (const BulletData &bullet : bullets)
        {
            if (bullet.position.distance_to(player_position) <= graze_radius)
            {
                density++;
            }
        }
    }
    bool hit = false;
    for (int i = static_cast<int>(bullets.size()) - 1; i >= 0; i--)
    {
        BulletData &bullet = bullets[i];
        float distance = bullet.position.distance_to(player_position);
        bool remove = !area.has_point(bullet.position);
        if (distance <= types[bullet.type].hit_radius)
        {
            hit = true;
            remove = true;
        }
        else if (graze_active && distance <= graze_radius && !bullet.grazed)
        {
            graze_positions.push_back(bullet.position);
            bullet.grazed = true;
        }
        
        // 消す弾は、最後の弾と入れ替えてから末尾を捨てる(途中を詰めるより速い。弾の順番は変わる)
        if (remove) {
            bullets[i] = bullets.back();
            bullets.pop_back();
        }
    }
    
    // ③ 種類ごとに、その種類の弾だけを MultiMesh の先頭から詰めて書く
    // frame = 経過時間から求めたコマ番号。(コマ番号, コマ数) をシェーダーに渡す
    std::vector<int> counts(types.size(), 0);
    for (const BulletData &bullet : bullets) {
        BulletType &type = types[bullet.type];
        int index = counts[bullet.type]++;
        type.multi_mesh->set_instance_transform_2d(index, Transform2D(0.0f, bullet.position));
        int frame = static_cast<int>(bullet.age / type.frame_time) % type.hframes;
        type.multi_mesh->set_instance_custom_data(index, Color(static_cast<float>(frame), static_cast<float>(type.hframes), 0, 0));
    }
    for (size_t t = 0; t < types.size(); t++) {
        types[t].multi_mesh->set_visible_instance_count(counts[t]);
    }
    queue_redraw();
    
    // ④ シグナルは、全部の処理が終わってから出す(受け取った側が弾を触っても壊れないように)
    if (hit) {
        emit_signal("player_hit");
    }
    for (const Vector2 &position : graze_positions) {
        emit_signal("grazed", position, density);
    }
}

// 種類ごとに MultiMesh を描く(1種類 = 1回の描画)
void BulletServer::_draw() {
    for (const BulletType &type : types) {
        draw_multimesh(type.multi_mesh, type.texture);
    }
}