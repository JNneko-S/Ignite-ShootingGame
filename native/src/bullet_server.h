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
    int64_t source_id = 0;      // 撃った敵の instance id(0 = 覚えない)。倒した敵の弾を焼くときに使う
    int type = 0;               // 弾の種類の番号(BulletServer の types の並び順)
    float age = 0.0f;           // 生まれてからの秒数(コマ送りの計算に使う)
    float rotation = 0.0f;      // 絵を回す角度(進む向きに合わせる。生まれたときに1回だけ決める)
    bool seen = false;          // 画面(view_rect)の中に入ったことがあるか
    float entry_age = 0.0f;     // 画面に入ったときの age(生まれてどれだけ経っていたか)
    float seen_time = 0.0f;     // 画面に入ってからの秒数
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
    float half_size = 4.0f;                    // 絵の大きさの半分(画面から完全に出るまで消さないための余裕)
};

// 敵の弾をまとめて動かし、描き、自機との当たり判定を取る。
// Godot 側(GDScript)からは「BulletServer」というノードとして使う。
//
// シグナル(Godot へのお知らせ):
//   player_hit(position, velocity)  自機に弾が当たった(当たった弾1発ごと。position = 弾の位置、velocity = 弾の速度)
//   grazed(position, density)       自機の近くを弾が通った(弾1発ごと。density = そのときグレイズの距離の中にいた弾の数)
class BulletServer : public godot::Node2D
{
    GDCLASS(BulletServer, godot::Node2D)
    
    std::vector<BulletData> bullets;    // いま飛んでいる弾すべて
    std::vector<BulletType> types;      // 登録された弾の種類(register_type で増える)
    
    static constexpr int MAX_BULLETS = 5000;    // 同時に出せる弾の上限(種類ごとの MultiMesh の大きさも同じ)
    static constexpr float LAUNCH_BOOST = 1.7f;           // 撃ち出した直後の速さの倍率
    static constexpr float LAUNCH_TIME = 0.25f;           // 普通の速さに落ち着くまでの秒数
    static constexpr float FAR_AWAY_DISTANCE = 700.0f;   // 画面の外で生まれて入らない弾を、画面からこれだけ離れたら消す
    
    godot::Vector2 player_position = godot::Vector2(-1000, -1000);   // 自機の位置(GDScript が毎フレーム教える。最初は画面外)
    float graze_radius = 18.0f;         // グレイズになる距離
    float player_radius = 3.0f;         // 自機の当たり判定の半径
    godot::Rect2 view_rect;             // 画面に見えている範囲(GDScript が教える)
    bool has_view = false;              // view_rect を教えてもらったか(まだなら、全部見えている扱い)
    float reveal_grace = 0.0f;          // 画面に入ってから、この秒数のあいだは当たらない弾(0 = 守らない)
    bool graze_active = true;
    bool hit_active = true;             // 自機との当たり判定を取るか(無敵中・死亡中・イグナイト中は false)
    bool launch_easing = true;          // 撃ち出しのイージングをするか
    
protected:
    // GDScript から呼べるメソッドとシグナルを登録する
    static void _bind_methods();
    
public:
    // ノードが画面に入ったときに1回呼ばれる
    void _ready() override;
    // 自機の位置を教える(毎フレーム呼ぶ)
    void set_player_position(godot::Vector2 position);
    // グレイズになる距離を変える
    void set_graze_radius(float radius);
    // グレイズする/しないを切り替える
    void set_graze_active(bool active);
    // 自機との当たり判定を取る/取らないを切り替える(無敵中・死亡中・イグナイト中は false)
    void set_hit_active(bool active);
    // 自機の当たり判定の半径(弾の半径との合計より近づくと当たり)
    void set_player_radius(float radius);
    // 画面に見えている範囲を教える(画面外から入ったばかりの弾を守るのに使う)
    void set_view_rect(godot::Rect2 rect);
    // 画面外から入ってきた弾が、入ってから何秒は当たらないか(0 で守らない)
    void set_reveal_grace(float seconds);
    // 飛んでいる弾を全部消す(自機が死んだときなど)
    void clear_bullets();
    // 飛んでいる弾を全部取り出して、サーバーからは消す(ノードの弾に変身させるときに使う)
    godot::Array take_all();
    // 飛んでいる弾の位置を全部返す(近くに弾があるか調べる部品が使う)
    godot::PackedVector2Array get_positions() const;
    // 撃ち出した直後に勢いよく飛び出す動きを、するかどうか
    void set_launch_easing(bool enabled);
    // 弾の種類を登録して、その番号を返す。size は1コマ分の見た目の大きさ
    int register_type(const godot::Ref<godot::Texture2D> &texture, int hframes, float frame_time, float hit_radius, godot::Vector2 size);
    // 弾を1発出す。type は register_type が返した番号
    void spawn(godot::Vector2 position, godot::Vector2 velocity, int type, int64_t source_id = 0);
    // いま飛んでいる弾の数
    int get_count() const;
    // 物理の1フレームごとに呼ばれる(移動 → 当たり判定 → 画面に反映)
    void _physics_process(double delta) override;
    // 描画のときに呼ばれる(種類ごとに MultiMesh を描く)
    void _draw() override;
};
