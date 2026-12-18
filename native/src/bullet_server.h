#pragma once
#include <godot_cpp/classes/node2d.hpp>
#include <godot_cpp/classes/multi_mesh.hpp>
#include <godot_cpp/classes/quad_mesh.hpp>
#include <godot_cpp/classes/texture2d.hpp>
#include <vector>

// 弾1発ぶんのデータ。ノードではなく、ただの値(軽い)
struct BulletData
{
    bool grazed = false;        // グレイズ済みか(1発につき1回だけ数えるため)
    int type = 0;               // 弾の種類の番号(BulletServer の types の並び順)
    float age = 0.0f;           // 生まれてからの秒数(コマ送りの計算に使う)
    godot::Vector2 position;    // 位置(画面の座標)
    godot::Vector2 velocity;    // 速度(1秒あたりに進む量)
};

// 弾の種類ごとの設定(見た目・コマ送り・当たり判定の半径)
struct BulletType
{
    godot::Ref<godot::Texture2D> texture;      // 弾の画像(コマが横に並んだシート)
    godot::Ref<godot::MultiMesh> multi_mesh;   // この種類の弾だけをまとめて描く入れ物
    int hframes = 1;                           // シートの横のコマ数
    float frame_time = 0.07f;                  // 1コマの秒数
    float hit_radius = 4.0f;                   // 当たり判定の半径
};

// 敵の弾をまとめて動かし、描き、自機との当たり判定を取る。
// Godot 側(GDScript)からは「BulletServer」というノードとして使う。
//
// シグナル(Godot へのお知らせ):
//   player_hit        自機に弾が当たった
//   grazed(count)     自機の近くを弾が通った(count = このフレームで増えたグレイズ数)
class BulletServer : public godot::Node2D
{
    GDCLASS(BulletServer, godot::Node2D)
    
    std::vector<BulletData> bullets;    // いま飛んでいる弾すべて
    std::vector<BulletType> types;      // 登録された弾の種類(register_type で増える)
    
    static constexpr int MAX_BULLETS = 5000;    // 同時に出せる弾の上限(種類ごとの MultiMesh の大きさも同じ)
    
    godot::Vector2 player_position = godot::Vector2(-1000, -1000);   // 自機の位置(GDScript が毎フレーム教える。最初は画面外)
    float graze_radius = 18.0f;         // グレイズになる距離
    bool graze_active = true;
    
protected:
    // GDScript から呼べるメソッドとシグナルを登録する
    static void _bind_methods();
    
public:
    // ノードが画面に入ったときに1回呼ばれる
    void _ready() override;
    // 自機の位置を教える(毎フレーム呼ぶ)
    void set_player_position(godot::Vector2 position);
    //グレイズになる距離を買える
    void set_graze_radius(float radius);
    //グレイズのON/OFF切り替え
    void set_graze_active(bool active);
    // 弾の種類を登録して、その番号を返す。size は1コマ分の見た目の大きさ
    int register_type(const godot::Ref<godot::Texture2D> &texture, int hframes, float frame_time, float hit_radius, godot::Vector2 size);
    // 弾を1発出す。type は register_type が返した番号
    void spawn(godot::Vector2 position, godot::Vector2 velocity, int type);
    // いま飛んでいる弾の数
    int get_count() const;
    // 物理の1フレームごとに呼ばれる(移動 → 当たり判定 → 画面に反映)
    void _physics_process(double delta) override;
    // 描画のときに呼ばれる(種類ごとに MultiMesh を描く)
    void _draw() override;
};
