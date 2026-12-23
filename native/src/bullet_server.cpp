#include "bullet_server.h"

#include <algorithm>

using namespace godot;

// GDScript から使えるようにする(メソッド名・引数名・シグナル)
void BulletServer::_bind_methods() {
    ClassDB::bind_method(D_METHOD("register_type", "texture", "hframes", "frame_time", "hit_radius", "size"), &BulletServer::register_type);
    ClassDB::bind_method(D_METHOD("spawn", "position", "velocity", "type", "source_id"), &BulletServer::spawn, DEFVAL(0));
    ClassDB::bind_method(D_METHOD("get_count"), &BulletServer::get_count);
    ClassDB::bind_method(D_METHOD("set_player_position", "position"), &BulletServer::set_player_position);
    ClassDB::bind_method(D_METHOD("set_graze_radius", "radius"), &BulletServer::set_graze_radius);
    ClassDB::bind_method(D_METHOD("set_graze_active", "active"), &BulletServer::set_graze_active);
    ClassDB::bind_method(D_METHOD("set_hit_active", "active"), &BulletServer::set_hit_active);
    ClassDB::bind_method(D_METHOD("set_player_radius", "radius"), &BulletServer::set_player_radius);
    ClassDB::bind_method(D_METHOD("set_view_rect", "rect"), &BulletServer::set_view_rect);
    ClassDB::bind_method(D_METHOD("set_reveal_grace", "seconds"), &BulletServer::set_reveal_grace);
    ClassDB::bind_method(D_METHOD("clear_bullets"), &BulletServer::clear_bullets);
    ClassDB::bind_method(D_METHOD("take_all"), &BulletServer::take_all);
    ClassDB::bind_method(D_METHOD("get_positions"), &BulletServer::get_positions);
    ClassDB::bind_method(D_METHOD("set_launch_easing", "enabled"), &BulletServer::set_launch_easing);
    ADD_SIGNAL(MethodInfo("grazed", PropertyInfo(Variant::VECTOR2, "position"), PropertyInfo(Variant::INT, "density")));
    ADD_SIGNAL(MethodInfo("player_hit", PropertyInfo(Variant::VECTOR2, "position"), PropertyInfo(Variant::VECTOR2, "velocity")));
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

// 自機との当たり判定を取る/取らないを切り替える(無敵中・死亡中・イグナイト中は弾を消さずに素通りさせる)
void BulletServer::set_hit_active(bool active) {
    hit_active = active;
}

void BulletServer::set_graze_radius(float radius)
{
    graze_radius = radius;
}

void BulletServer::set_player_radius(float radius) {
    player_radius = radius;
}

void BulletServer::set_view_rect(Rect2 rect) {
    view_rect = rect;
    has_view = true;
}

void BulletServer::set_reveal_grace(float seconds) {
    reveal_grace = seconds;
}

void BulletServer::clear_bullets() {
    bullets.clear();
}

// 弾を全部取り出す(1発ごとの Dictionary: position, velocity, type, age, grazed, source_id)。取り出した弾は、サーバーから消える
Array BulletServer::take_all() {
    Array result;
    for (const BulletData &bullet : bullets) {
        Dictionary data;
        data["position"] = bullet.position;
        data["velocity"] = bullet.velocity;
        data["type"] = bullet.type;
        data["age"] = bullet.age;
        data["grazed"] = bullet.grazed;
        data["source_id"] = bullet.source_id;
        result.push_back(data);
    }
    bullets.clear();
    return result;
}

// 飛んでいる弾の位置を全部返す
PackedVector2Array BulletServer::get_positions() const {
    PackedVector2Array result;
    result.resize(static_cast<int64_t>(bullets.size()));
    for (size_t i = 0; i < bullets.size(); i++) {
        result[static_cast<int64_t>(i)] = bullets[i].position;
    }
    return result;
}

void BulletServer::set_launch_easing(bool enabled) {
    launch_easing = enabled;
}

// 弾の種類を登録して、その番号を返す(spawn の type に使う)
int BulletServer::register_type(const Ref<Texture2D> &texture, int hframes, float frame_time, float hit_radius, Vector2 size) {
    BulletType type;
    type.texture = texture;
    // 0 以下だと、コマ番号の計算で 0 で割って落ちる(読み取りに失敗した値が来ても落ちないようにする)
    type.hframes = std::max(hframes, 1);
    type.frame_time = std::max(frame_time, 0.001f);
    type.hit_radius = hit_radius;
    type.half_size = std::max(size.x, size.y) * 0.5f;
    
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
void BulletServer::spawn(Vector2 position, Vector2 velocity, int type, int64_t source_id) {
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
    bullet.source_id = source_id;
    bullet.rotation = velocity.length_squared() > 0.0f ? velocity.angle() + static_cast<float>(Math::PI) / 2.0f : 0.0f;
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
        bullet.age += static_cast<float>(delta);
        // 撃ち出した直後は勢いよく飛び出し、LAUNCH_TIME 秒かけて普通の速さに落ち着く(弾幕が「バッ」と広がる)
        float speed_scale = 1.0f;
        if (launch_easing && bullet.age < LAUNCH_TIME) {
            float u = bullet.age / LAUNCH_TIME;
            speed_scale = LAUNCH_BOOST + (1.0f - LAUNCH_BOOST) * (1.0f - (1.0f - u) * (1.0f - u));
        }
        bullet.position += bullet.velocity * speed_scale * static_cast<float>(delta);
        // 画面に入った瞬間の age と、入ってからの時間を覚える(画面外から入ったばかりの弾を守るため)
        if (!has_view || view_rect.has_point(bullet.position)) {
            if (!bullet.seen) {
                bullet.seen = true;
                bullet.entry_age = bullet.age;
            } else {
                bullet.seen_time += static_cast<float>(delta);
            }
        }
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
    std::vector<std::pair<Vector2, Vector2>> hits;   // 当たった弾の (位置, 速度)
    for (int i = static_cast<int>(bullets.size()) - 1; i >= 0; i--)
    {
        BulletData &bullet = bullets[i];
        float distance = bullet.position.distance_to(player_position);
        bool remove;
        if (has_view) {
            // 絵が完全に画面から出てから消す(端で急に消えて見えないように)。画面に入ったことのない弾は、遠くへ行ったら消す
            Rect2 screen = view_rect.grow(types[bullet.type].half_size);
            remove = (bullet.seen && !screen.has_point(bullet.position))
                    || !view_rect.grow(FAR_AWAY_DISTANCE).has_point(bullet.position);
        } else {
            remove = !area.has_point(bullet.position);   // 画面の範囲を教えてもらうまでは、決まった四角で消す
        }
        // 画面外から入ってきて、まだ間もない弾には当たらない
        bool protected_bullet = reveal_grace > 0.0f && bullet.seen && bullet.entry_age > 0.08f && bullet.seen_time <= reveal_grace;
        if (hit_active && !protected_bullet && distance <= types[bullet.type].hit_radius + player_radius)
        {
            hits.push_back({bullet.position, bullet.velocity});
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
        type.multi_mesh->set_instance_transform_2d(index, Transform2D(bullet.rotation, bullet.position));
        int frame = static_cast<int>(bullet.age / type.frame_time) % type.hframes;
        type.multi_mesh->set_instance_custom_data(index, Color(static_cast<float>(frame), static_cast<float>(type.hframes), 0, 0));
    }
    for (size_t t = 0; t < types.size(); t++) {
        types[t].multi_mesh->set_visible_instance_count(counts[t]);
    }
    queue_redraw();
    
    // ④ シグナルは、全部の処理が終わってから出す(受け取った側が弾を触っても壊れないように)
    for (const auto &h : hits) {
        emit_signal("player_hit", h.first, h.second);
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