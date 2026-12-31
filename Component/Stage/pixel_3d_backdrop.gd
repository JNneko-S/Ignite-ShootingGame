extends Node2D
class_name Pixel3DBackdrop
## 336×448 ドット絵解像度 SubViewport ＋ 実 Godot 3D カメラによる斑鳩風 3D 建築背景。
##   - 世界観を統一した専用ドット絵建築素材（Assets/Stage3D/*.png）を使用
##   - 地面（海面／中央高速道／紅蓮エネルギー溝）と左右ビル街区の座標を厳密分離し、構造物の重なりを完全排除
##   - 高架トラス鉄橋は必ず左右対になる実ビルの壁面間（X = -9.6..+9.6）へ構造接続
##   - 屋上には Y軸固定ビルボード（Sprite3D / BILLBOARD_FIXED_Y）でドット絵鉄塔・レーダーを配置
##   - 真横飛行（azimuth=+90°）→ 巨大ランドマークビル旋回 → 横流れ雲海突入のフル3Dオービットに対応

enum Style { SKY_TOWERS, CITY_INDUSTRIAL, FORTRESS_CRIMSON }

const VIEW_RES := Vector2i(336, 448)

const _PATH_SKY_OCEAN := "res://Assets/Stage3D/sky_ocean.png"
const _PATH_SKY_FOAM := "res://Assets/Stage3D/sky_sea_foam.png"
const _PATH_SKY_TOWER := "res://Assets/Stage3D/sky_facade_tower.png"
const _PATH_SKY_HERO := "res://Assets/Stage3D/sky_facade_hero.png"
const _PATH_SKY_SPIRE := "res://Assets/Stage3D/sky_facade_spire.png"
const _PATH_SKY_DEAD := "res://Assets/Stage3D/sky_facade_dead.png"
const _PATH_SKY_RUIN := "res://Assets/Stage3D/sky_facade_ruin.png"
const _PATH_SKY_ROOF := "res://Assets/Stage3D/sky_roof_deck.png"
const _PATH_SKY_TRUSS := "res://Assets/Stage3D/sky_bridge_truss.png"
const _PATH_MAST := "res://Assets/Stage3D/sky_billboard_mast.png"
const _PATH_MAST_DEAD := "res://Assets/Stage3D/sky_billboard_mast_dead.png"
const _PATH_RUIN_CROWN := "res://Assets/Stage3D/sky_billboard_ruin_crown.png"
const _PATH_CRANE := "res://Assets/Stage3D/sky_billboard_crane.png"

const _PATH_CITY_GROUND := "res://Assets/Stage3D/city_ground.png"
const _PATH_CITY_TOWER := "res://Assets/Stage3D/city_facade_tower.png"
const _PATH_CITY_ROOF := "res://Assets/Stage3D/city_roof_deck.png"
const _PATH_CITY_SKYLINE := "res://Assets/Stage3D/city_skyline_silhouette.png"
## 2面本編と完全に同一の線路グラウンド（240x90・track_x = [46.5, 67.5, 165.5, 186.5]）
const _PATH_RAIL_GROUND := "res://Assets/Full Shmup Asset Pack/Backgrounds/Train Stage/Loop this at the end.png"
const _PATH_RAIL_GANTRY := "res://Assets/Stage3D/rail_gantry_truss.png"
## 2面ボス列車（TrainLimitedCarry）と完全に同一の実スプライト群
const _PATH_BOSS_MAIN := "res://Assets/Full Shmup Asset Pack/Backgrounds/Train Stage/Train Boss/Wagon_Main_strip7.png"
const _PATH_BOSS_W3 := "res://Assets/Full Shmup Asset Pack/Backgrounds/Train Stage/Train Boss/Wagon_3.png"
const _PATH_BOSS_W2 := "res://Assets/Full Shmup Asset Pack/Backgrounds/Train Stage/Train Boss/Wagon_2.png"
const _PATH_BOSS_W1 := "res://Assets/Full Shmup Asset Pack/Backgrounds/Train Stage/Train Boss/Wagon_1.png"
const _PATH_BOSS_W0 := "res://Assets/Full Shmup Asset Pack/Backgrounds/Train Stage/Train Boss/Wagon_0.png"
const _PATH_BOSS_W1_TOP1 := "res://Assets/Full Shmup Asset Pack/Backgrounds/Train Stage/Train Boss/Wagon_1_Top1.png"
const _PATH_BOSS_W1_TOP0 := "res://Assets/Full Shmup Asset Pack/Backgrounds/Train Stage/Train Boss/Wagon_1_Top0.png"
const _PATH_BOSS_CANNON2 := "res://Assets/Full Shmup Asset Pack/Backgrounds/Train Stage/Train Boss/Main_Cannon_2_strip7.png"
const _PATH_BOSS_CANNON1 := "res://Assets/Full Shmup Asset Pack/Backgrounds/Train Stage/Train Boss/Main_Cannon_strip7.png"
const _PATH_BOSS_TURRET_DBL := "res://Assets/Full Shmup Asset Pack/Backgrounds/Train Stage/Train Boss/Wgn_Turret_DoubleCannon_strip6.png"

const _PATH_FORT_GROUND := "res://Assets/Stage3D/fortress_ground.png"
const _PATH_FORT_TOWER := "res://Assets/Stage3D/fortress_facade_tower.png"
const _PATH_FORT_ROOF := "res://Assets/Stage3D/fortress_roof_deck.png"
const _PATH_FORT_SHAFT := "res://Assets/Stage3D/fortress_shaft_wall.png"
const _PATH_FORT_SHUTTER := "res://Assets/Stage3D/fortress_blast_shutter.png"
const _PATH_STAGE4_BG := "res://Assets/Full Shmup Asset Pack/Backgrounds/Industy/BG.png"
## EX面（氷海ステージ）GREAT THING風3D急浮上演出専用素材＆本編レピド実スプライト
const _PATH_ARCTIC_WATER := "res://Assets/Stage3D/sea_arctic_water.png"
const _PATH_ARCTIC_HORIZON := "res://Assets/Stage3D/sea_arctic_horizon.png"
const _PATH_ARCTIC_FLOE := "res://Assets/Stage3D/sea_arctic_floe.png"
const _PATH_ARCTIC_HULL_SIDE := "res://Assets/Stage3D/sea_arctic_hull_side.png"
const _PATH_ARCTIC_SUB_HULL := "res://Assets/Stage3D/sea_arctic_sub_hull.png"
const _PATH_ARCTIC_SUB_DECK := "res://Assets/Stage3D/sea_arctic_sub_deck.png"
const _PATH_ARCTIC_SUB_FIN := "res://Assets/Stage3D/sea_arctic_sub_fin.png"
const _PATH_ARCTIC_BOIL := "res://Assets/Stage3D/sea_arctic_boil.png"
const _PATH_LEPIDO_BODY := "res://Assets/Full Shmup Asset Pack/Backgrounds/Sea Ice Stage/Boss/SubMarine_strip4_loopit in ping pong mode.png"
const _PATH_LEPIDO_MAIN := "res://Assets/Full Shmup Asset Pack/Backgrounds/Sea Ice Stage/Boss/SubMarine_MainTurret_strip4.png"
const _PATH_LEPIDO_WATER := "res://Assets/Full Shmup Asset Pack/Backgrounds/Sea Ice Stage/Boss/SubMarine_WatterEffect_strip4.png"

## 建築モジュールの厳密寸法（すべての建物・橋脚・道路をこのグリッドへ整列）
const BAY_SPACING : float = 18.0      # Z軸方向の区画ピッチ
const BAY_COUNT : int = 9             # 合計 162m のシームレスループ
const CORRIDOR_WIDTH : float = 48.0   # 中央道路・街区帯の横幅（city_ground の道路幅 X=-8.6..+8.6 と一致）
const INNER_TOWER_X : float = 11.6    # 内側タワー列の X（幅4.0m → 内壁 X=±9.6m で道路縁 ±8.6m から1m離隔）
const OUTER_TOWER_X : float = 18.8    # 外側スカイライン列の X

@export var style : Style = Style.SKY_TOWERS
@export var scroll_speed : float = 15.0
@export_range(0.0, 1.0) var intensity : float = 1.0
@export var azimuth_deg : float = 0.0
@export_range(10.0, 90.0) var pitch_deg : float = 90.0
@export var roll_deg : float = 0.0
@export var orbit_radius : float = 20.5
@export var pivot_height : float = 0.0
@export var auto_sway : bool = true
@export var show_sky : bool = true

var _vp : SubViewport
var _screen : Sprite2D
var _world_root : Node3D
var _camera : Camera3D
var _env : Environment
var _sun : DirectionalLight3D

# テクスチャキャッシュ（未インポート環境でも直接ロード可能な安全ローダ経由）
var _tex_sky_ocean : Texture2D
var _tex_sky_foam : Texture2D
var _tex_sky_tower : Texture2D
var _tex_sky_hero : Texture2D
var _tex_sky_spire : Texture2D
var _tex_sky_dead : Texture2D
var _tex_sky_ruin : Texture2D
var _tex_sky_roof : Texture2D
var _tex_sky_truss : Texture2D
var _tex_mast : Texture2D
var _tex_mast_dead : Texture2D
var _tex_ruin_crown : Texture2D
var _tex_crane : Texture2D
var _tex_city_ground : Texture2D
var _tex_city_tower : Texture2D
var _tex_city_roof : Texture2D
var _tex_city_skyline : Texture2D
var _tex_rail_ground : Texture2D
var _tex_rail_gantry : Texture2D
var _tex_boss_main : Texture2D
var _tex_boss_w3 : Texture2D
var _tex_boss_w2 : Texture2D
var _tex_boss_w1 : Texture2D
var _tex_boss_w0 : Texture2D
var _tex_boss_w1_top1 : Texture2D
var _tex_boss_w1_top0 : Texture2D
var _tex_boss_cannon2 : Texture2D
var _tex_boss_cannon1 : Texture2D
var _tex_boss_turret_dbl : Texture2D
var _tex_fort_ground : Texture2D
var _tex_fort_tower : Texture2D
var _tex_fort_roof : Texture2D
var _tex_fort_shaft : Texture2D
var _tex_fort_shutter : Texture2D
var _tex_stage4_bg : Texture2D
var _tex_arctic_water : Texture2D
var _tex_arctic_horizon : Texture2D
var _tex_arctic_floe : Texture2D
var _tex_arctic_hull_side : Texture2D
var _tex_arctic_sub_hull : Texture2D
var _tex_arctic_sub_deck : Texture2D
var _tex_arctic_sub_fin : Texture2D
var _tex_arctic_boil : Texture2D
var _tex_lepido_body : Texture2D
var _tex_lepido_main : Texture2D
var _tex_lepido_water : Texture2D

# 建築部位ごとの専用マテリアル（すべて NEAREST・アスペクト比統一）
var _ground_corridor_mat : StandardMaterial3D
var _ground_outer_mat : StandardMaterial3D
var _ground_corridor_mesh : MeshInstance3D
var _ground_outer_l : MeshInstance3D
var _ground_outer_r : MeshInstance3D

var _wall_mat_tall : StandardMaterial3D
var _wall_mat_mid : StandardMaterial3D
var _wall_mat_low : StandardMaterial3D
var _wall_mat_dead : StandardMaterial3D
var _wall_mat_ruin : StandardMaterial3D
var _hero_wall_mat : StandardMaterial3D
var _spire_wall_mat : StandardMaterial3D
var _caisson_mat : StandardMaterial3D
var _roof_mat : StandardMaterial3D
var _truss_mat : StandardMaterial3D
var _gantry_truss_mat : StandardMaterial3D
var _wire_mat : StandardMaterial3D
var _wire_hi_mat : StandardMaterial3D
var _foam_mat : StandardMaterial3D
var _horizon_mat : StandardMaterial3D
var _horizon_ring : MeshInstance3D

var _hero_tower : Node3D
var _hero_foam : MeshInstance3D
var _approach_train : Node3D
var _bays : Array[Node3D] = []
var _bay_bridges : Array[Node3D] = []
var _foam_rings : Array[MeshInstance3D] = []
## SKY_TOWERS 専用の荒廃・津波半壊バリエーション管理（CITY / FORTRESS 時は無傷のまま切替！）
var _sky_ruin_nodes : Array[Node3D] = []
var _sky_intact_swaps : Array[Node3D] = []
var _sky_ruin_bridges : Array[Node3D] = []
var _tsunami_sequence_active : bool = false
## 2面開幕専用：開放鉄道コリドー（架線門・弛む3D電線・複々線・遠景の都市シルエット）モード
const RAIL_GANTRY_SPACING : float = 16.0
const RAIL_GANTRY_COUNT : int = 12
var _rail_gantries : Array[Node3D] = []
var _rail_corridor_mode : bool = false

## 4面開幕専用：静寂の縦穴ダイブ（八角形3D排気シャフト＋底部ブラストハッチ）
const SHAFT_RING_SPACING : float = 8.0
const SHAFT_RING_COUNT : int = 12
var _shaft_dive_mode : bool = false
var _shaft_transparent_exit : bool = false
var _shaft_hatch_y : float = -24.0
var _shaft_root : Node3D
var _shaft_rings : Array[Node3D] = []
var _shaft_hatch_l : MeshInstance3D
var _shaft_hatch_r : MeshInstance3D
var _shaft_hatch_rim : Node3D
var _shaft_furnace : MeshInstance3D
var _shaft_wall_mat : StandardMaterial3D
var _shaft_slit_mat : StandardMaterial3D
var _shutter_mat_r : StandardMaterial3D
var _shutter_mat_l : StandardMaterial3D
var _furnace_mat : StandardMaterial3D

## 4面中盤専用：疑似3D隔壁ブチ破りコリドー（装甲トレンチ＋3連ブラストシャッター＋飛散3D破片）
const BREACH_BAY_SPACING : float = 14.0
const BREACH_BAY_COUNT : int = 10
var _breach_corridor_mode : bool = false
var _breach_root : Node3D
var _breach_bays : Array[Node3D] = []
var _breach_walls : Array[Dictionary] = []
var _breach_debris_root : Node3D
var _breach_debris : Array[Dictionary] = []
var _debris_steel_mat : StandardMaterial3D
var _debris_ember_mat : StandardMaterial3D

## EX面専用：氷海3D＆ダライアス外伝 GREAT THING 風「レピド・コンパス」急浮上ワールド
var _arctic_breach_mode : bool = false
var _arctic_root : Node3D
var _arctic_sub : Node3D
var _arctic_sub_wake : MeshInstance3D
var _arctic_sub_wake_mat : StandardMaterial3D
var _arctic_shadow : Node3D
var _arctic_shadow_mat : StandardMaterial3D
var _arctic_eye_mat : StandardMaterial3D
var _arctic_boil_ring : MeshInstance3D
var _arctic_boil_mat : StandardMaterial3D
var _arctic_floes : Array[Dictionary] = []

var _sway_x : float = 0.0
var _hero_z : float = 0.0

func _ready() -> void:
	z_as_relative = false
	z_index = -4 # RailGround(-10)・Stage2RailPerspective(-6)・SkyBackground(-20) より確実に手前!
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_load_textures()
	_build_subviewport()
	_build_3d_world()
	set_style(style)
	_sync_screen_sprite()
	_update_camera()

static func _load_pixel_tex(res_path : String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var res := load(res_path) as Texture2D
		if res:
			return res
	var abs_path := ProjectSettings.globalize_path(res_path)
	var img := Image.load_from_file(abs_path)
	if img:
		return ImageTexture.create_from_image(img)
	return null

func _load_textures() -> void:
	_tex_sky_ocean = _load_pixel_tex(_PATH_SKY_OCEAN)
	_tex_sky_foam = _load_pixel_tex(_PATH_SKY_FOAM)
	_tex_sky_tower = _load_pixel_tex(_PATH_SKY_TOWER)
	_tex_sky_hero = _load_pixel_tex(_PATH_SKY_HERO)
	_tex_sky_spire = _load_pixel_tex(_PATH_SKY_SPIRE)
	_tex_sky_dead = _load_pixel_tex(_PATH_SKY_DEAD)
	_tex_sky_ruin = _load_pixel_tex(_PATH_SKY_RUIN)
	_tex_sky_roof = _load_pixel_tex(_PATH_SKY_ROOF)
	_tex_sky_truss = _load_pixel_tex(_PATH_SKY_TRUSS)
	_tex_mast = _load_pixel_tex(_PATH_MAST)
	_tex_mast_dead = _load_pixel_tex(_PATH_MAST_DEAD)
	_tex_ruin_crown = _load_pixel_tex(_PATH_RUIN_CROWN)
	_tex_crane = _load_pixel_tex(_PATH_CRANE)
	_tex_city_ground = _load_pixel_tex(_PATH_CITY_GROUND)
	_tex_city_tower = _load_pixel_tex(_PATH_CITY_TOWER)
	_tex_city_roof = _load_pixel_tex(_PATH_CITY_ROOF)
	_tex_city_skyline = _load_pixel_tex(_PATH_CITY_SKYLINE)
	_tex_rail_ground = _load_pixel_tex(_PATH_RAIL_GROUND)
	_tex_rail_gantry = _load_pixel_tex(_PATH_RAIL_GANTRY)
	_tex_boss_main = _load_pixel_tex(_PATH_BOSS_MAIN)
	_tex_boss_w3 = _load_pixel_tex(_PATH_BOSS_W3)
	_tex_boss_w2 = _load_pixel_tex(_PATH_BOSS_W2)
	_tex_boss_w1 = _load_pixel_tex(_PATH_BOSS_W1)
	_tex_boss_w0 = _load_pixel_tex(_PATH_BOSS_W0)
	_tex_boss_w1_top1 = _load_pixel_tex(_PATH_BOSS_W1_TOP1)
	_tex_boss_w1_top0 = _load_pixel_tex(_PATH_BOSS_W1_TOP0)
	_tex_boss_cannon2 = _load_pixel_tex(_PATH_BOSS_CANNON2)
	_tex_boss_cannon1 = _load_pixel_tex(_PATH_BOSS_CANNON1)
	_tex_boss_turret_dbl = _load_pixel_tex(_PATH_BOSS_TURRET_DBL)
	_tex_fort_ground = _load_pixel_tex(_PATH_FORT_GROUND)
	_tex_fort_tower = _load_pixel_tex(_PATH_FORT_TOWER)
	_tex_fort_roof = _load_pixel_tex(_PATH_FORT_ROOF)
	_tex_fort_shaft = _load_pixel_tex(_PATH_FORT_SHAFT)
	_tex_fort_shutter = _load_pixel_tex(_PATH_FORT_SHUTTER)
	_tex_stage4_bg = _load_pixel_tex(_PATH_STAGE4_BG)
	_tex_arctic_water = _load_pixel_tex(_PATH_ARCTIC_WATER)
	_tex_arctic_horizon = _load_pixel_tex(_PATH_ARCTIC_HORIZON)
	_tex_arctic_floe = _load_pixel_tex(_PATH_ARCTIC_FLOE)
	_tex_arctic_hull_side = _load_pixel_tex(_PATH_ARCTIC_HULL_SIDE)
	_tex_arctic_sub_hull = _load_pixel_tex(_PATH_ARCTIC_SUB_HULL)
	_tex_arctic_sub_deck = _load_pixel_tex(_PATH_ARCTIC_SUB_DECK)
	_tex_arctic_sub_fin = _load_pixel_tex(_PATH_ARCTIC_SUB_FIN)
	_tex_arctic_boil = _load_pixel_tex(_PATH_ARCTIC_BOIL)
	_tex_lepido_body = _load_pixel_tex(_PATH_LEPIDO_BODY)
	_tex_lepido_main = _load_pixel_tex(_PATH_LEPIDO_MAIN)
	_tex_lepido_water = _load_pixel_tex(_PATH_LEPIDO_WATER)

func _build_subviewport() -> void:
	_vp = SubViewport.new()
	_vp.size = VIEW_RES
	_vp.own_world_3d = true
	_vp.transparent_bg = not show_sky
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	_vp.scaling_3d_scale = 1.0
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)

	_screen = Sprite2D.new()
	_screen.texture = _vp.get_texture()
	_screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_screen.centered = false
	add_child(_screen)

func _build_3d_world() -> void:
	_world_root = Node3D.new()
	_vp.add_child(_world_root)

	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_energy = 0.92
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_depth_begin = 34.0
	_env.fog_depth_end = 112.0
	_env.fog_depth_curve = 1.35
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = _env
	_world_root.add_child(we)

	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-46.0, -34.0, 0.0)
	_sun.light_energy = 1.18
	_world_root.add_child(_sun)

	_camera = Camera3D.new()
	_camera.fov = 52.0
	_camera.near = 0.25
	_camera.far = 220.0
	_camera.current = true
	_world_root.add_child(_camera)

	# 建築アスペクト比に合わせた専用マテリアル群（全ピクセル密度を統一！）
	_ground_corridor_mat = _make_mat(_tex_sky_ocean, Vector3(6.0, 32.0, 1.0))
	_ground_outer_mat = _make_mat(_tex_sky_ocean, Vector3(14.0, 32.0, 1.0))
	_wall_mat_tall = _make_mat(_tex_sky_tower, Vector3(1.0, 1.5, 1.0))   # 12m級タワー（6階ぶん）
	_wall_mat_mid = _make_mat(_tex_sky_tower, Vector3(1.0, 1.0, 1.0))    # 8m級タワー（4階ぶん）
	_wall_mat_low = _make_mat(_tex_sky_tower, Vector3(1.0, 0.75, 1.0))   # 6m級タワー（3階ぶん）
	_wall_mat_dead = _make_mat(_tex_sky_dead, Vector3(1.0, 1.0, 1.0))    # 荒廃・電波途絶ビル壁面
	_wall_mat_ruin = _make_mat(_tex_sky_ruin, Vector3(1.0, 1.0, 1.0))    # 津波半壊・鉄筋露出壁面
	_hero_wall_mat = _make_mat(_tex_sky_hero, Vector3(1.0, 1.0, 1.0))    # 巨大ランドマーク主塔（1:2完全一致）
	_spire_wall_mat = _make_mat(_tex_sky_spire, Vector3(1.0, 1.0, 1.0))  # 海にそびえ立つ主塔（縦リブ海塔）
	_caisson_mat = _make_mat(_tex_sky_roof, Vector3(1.0, 0.35, 1.0))     # 海中基礎ケーソン側面
	_roof_mat = _make_mat(_tex_sky_roof, Vector3(1.0, 1.0, 1.0))

	_truss_mat = StandardMaterial3D.new()
	_truss_mat.albedo_texture = _tex_sky_truss
	_truss_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_truss_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	_truss_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_truss_mat.alpha_scissor_threshold = 0.4
	_truss_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_truss_mat.uv1_scale = Vector3(2.0, 1.0, 1.0)

	_gantry_truss_mat = StandardMaterial3D.new()
	_gantry_truss_mat.albedo_texture = _tex_rail_gantry
	_gantry_truss_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_gantry_truss_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	_gantry_truss_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_gantry_truss_mat.alpha_scissor_threshold = 0.4
	_gantry_truss_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_gantry_truss_mat.uv1_scale = Vector3(1.0, 1.0, 1.0)

	_wire_mat = StandardMaterial3D.new()
	_wire_mat.albedo_color = Color(0.10, 0.12, 0.16)
	_wire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_wire_hi_mat = StandardMaterial3D.new()
	_wire_hi_mat.albedo_color = Color(0.32, 0.36, 0.44)
	_wire_hi_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_foam_mat = StandardMaterial3D.new()
	_foam_mat.albedo_texture = _tex_sky_foam
	_foam_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_foam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_foam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	# 1) 地表／海面（中央 48m 街区帯 ＋ 左右 110m 外縁帯 ＝ 幅268m×奥行260m）
	#    道路・溝は厳密に X = -8.6..+8.6 に収まり、X = ±11.6 の建物とは1pxも重ならない！
	_ground_corridor_mesh = _make_ground_plane(CORRIDOR_WIDTH, 260.0, 0.0, _ground_corridor_mat)
	_ground_outer_l = _make_ground_plane(110.0, 260.0, -(CORRIDOR_WIDTH * 0.5 + 55.0), _ground_outer_mat)
	_ground_outer_r = _make_ground_plane(110.0, 260.0, +(CORRIDOR_WIDTH * 0.5 + 55.0), _ground_outer_mat)

	# 360° 全方位オービット用の夕焼け水平線シリンダー
	_horizon_mat = StandardMaterial3D.new()
	_horizon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_horizon_mat.disable_fog = true
	_horizon_mat.cull_mode = BaseMaterial3D.CULL_FRONT
	_horizon_ring = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 155.0
	cyl.bottom_radius = 155.0
	cyl.height = 46.0
	cyl.radial_segments = 24
	cyl.cap_top = false
	cyl.cap_bottom = false
	_horizon_ring.mesh = cyl
	_horizon_ring.material_override = _horizon_mat
	_horizon_ring.position = Vector3(0.0, 15.0, 0.0)
	_world_root.add_child(_horizon_ring)

	# 2) オービット主役の巨大ランドマーク3Dタワー（基礎ケーソン＋白波＋中層デッキ＋ビルボード鉄塔）
	_hero_tower = _build_hero_tower()
	_hero_tower.visible = false
	_world_root.add_child(_hero_tower)

	# 2b) 2面ボス接近パース用の3D装甲特急列車（中央線路 X=0 を走破する4両編成）
	_approach_train = _build_approach_train()
	_approach_train.visible = false
	_world_root.add_child(_approach_train)

	# 3) 厳密な建築グリッドに沿った左右タワー列＆構造接続トラス鉄橋（9区画 × 18m = 162m ループ）
	#    SKY_TOWERS では左(+Z: i=0)→右(-Z: i=8、津波襲来方向!)へ向かうほど決定論的に荒廃＆半壊が増加!
	#    damage_grade: 0=稼働中の海上塔 / 1=停電・折れた無力な電波塔 / 2=津波損壊 / 3=津波直撃の半壊ビル
	var inner_heights : Array[float] = [10.5, 13.0, 9.5, 12.0, 10.5, 12.5, 9.5, 11.5, 10.0]
	var outer_heights : Array[float] = [14.5, 12.0, 15.0, 11.5, 14.0, 12.5, 14.0, 11.5, 13.0]
	var bay_in_grade : Array[int]  = [0, 0, 1, 1, 2, 2, 3, 3, 3]
	var bay_out_grade : Array[int] = [0, 0, 0, 1, 1, 2, 2, 3, 3]
	var half_span := float(BAY_COUNT) * BAY_SPACING * 0.5
	for i in BAY_COUNT:
		var bay := Node3D.new()
		bay.position = Vector3(0.0, 0.0, half_span - float(i) * BAY_SPACING)
		_world_root.add_child(bay)
		_bays.append(bay)

		var h_in_l : float = inner_heights[i]
		var h_in_r : float = inner_heights[(i + 3) % BAY_COUNT]
		var g_in : int = bay_in_grade[i]
		var g_out : int = bay_out_grade[i]
		# 内側タワー左右（X = ±11.6、幅3.8×奥行4.4 → 海上塔シルエットを強調＆道路縁から完全離隔!）
		_add_building_to(bay, Vector3(-INNER_TOWER_X, 0.0, 0.0), 3.8, h_in_l, 4.4, (i % 2 == 0), g_in)
		_add_building_to(bay, Vector3(+INNER_TOWER_X, 0.0, 0.0), 3.8, h_in_r, 4.4, (i % 2 == 1), g_in)

		# 外側スカイライン棟（X = ±18.8、奥行きをずらして横視点のシルエットに重厚な層を作る）
		# -Z 寄り(右寄り)の棟は +Z 寄り(左寄り)より 1段荒廃が進む決定論配置!
		var z_off : float = 5.5 if (i % 2 == 0) else -5.5
		var g_out_l : int = g_out if z_off > 0.0 else mini(g_out + 1, 3)
		var g_out_r : int = mini(g_out + 1, 3) if z_off > 0.0 else g_out
		_add_building_to(bay, Vector3(-OUTER_TOWER_X, 0.0, z_off), 4.4, outer_heights[i], 5.0, (i % 3 == 0), g_out_l)
		_add_building_to(bay, Vector3(+OUTER_TOWER_X, 0.0, -z_off), 4.4, outer_heights[(i + 4) % BAY_COUNT], 5.0, (i % 3 == 1), g_out_r)

		# 3区画おきに左右の内側タワーを実構造で繋ぐ高架トラス鉄橋（津波直撃区画 i>=6 は SKY_TOWERS で崩落鉄橋へ！）
		if i % 3 == 0:
			var bridge := _build_truss_bridge(minf(h_in_l, h_in_r) * 0.56, i >= 6)
			bay.add_child(bridge)
			_bay_bridges.append(bridge)
		else:
			_bay_bridges.append(null)

	# 4) 2面開幕専用の疑似3D鉄道インフラ（列車の通る架線門・弛む3D電線＆架線・信号柱・14区画×12m）
	_build_rail_gantry_corridor()

	# 5) 4面開幕（縦穴ダイブ）＆ 4面中盤（疑似3D隔壁ブチ破りコリドー）
	_build_stage4_shaft_world()
	_build_stage4_breach_world()

	# 6) EX面（氷海）GREAT THING 風・巨大潜水艦「レピド・コンパス」3D急浮上ワールド
	_build_arctic_breach_world()

func _make_ground_plane(w : float, d : float, x_pos : float, mat : Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(w, d)
	mi.mesh = pm
	mi.material_override = mat
	mi.position = Vector3(x_pos, 0.0, 0.0)
	_world_root.add_child(mi)
	return mi

## 1棟の建築モジュールを構築（基礎ケーソン＋白波リング＋無傷版本体＋SKY_TOWERS専用の荒廃/津波半壊版）
## sky_damage: 0=稼働中の海上塔 / 1=停電・折れた無力な電波塔 / 2=津波損壊(上部右欠け) / 3=津波直撃の半壊ビル(-Z側が大破)
func _add_building_to(parent : Node3D, pos : Vector3, bw : float, bh : float, bd : float, use_mast : bool, sky_damage : int = 0) -> void:
	var b := Node3D.new()
	b.position = pos
	parent.add_child(b)

	# 1) 基礎ケーソン台座（水際・地面にしっかり接地する装甲基礎）
	var caisson := MeshInstance3D.new()
	var c_box := BoxMesh.new()
	c_box.size = Vector3(bw + 1.2, 1.2, bd + 1.2)
	caisson.mesh = c_box
	caisson.position = Vector3(0.0, 0.6, 0.0)
	caisson.material_override = _caisson_mat
	b.add_child(caisson)

	# 2) 海上テーマ時のみ表示する水際白波リング（津波半壊棟は砕け波を広く演出！）
	var foam := MeshInstance3D.new()
	var f_plane := PlaneMesh.new()
	var foam_pad : float = 4.6 if sky_damage >= 3 else 3.2
	f_plane.size = Vector2(bw + foam_pad, bd + foam_pad)
	foam.mesh = f_plane
	foam.position = Vector3(0.0, 0.05, -0.4 if sky_damage >= 3 else 0.0)
	foam.material_override = _foam_mat
	b.add_child(foam)
	_foam_rings.append(foam)

	# 3) 無傷版タワー本体（CITY / FORTRESS 全棟、および SKY_TOWERS の Grade 0 棟で使用）
	var intact := Node3D.new()
	b.add_child(intact)
	_build_intact_tower_body(intact, bw, bh, bd, use_mast)

	# 4) SKY_TOWERS 専用の荒廃／津波半壊バージョン（Grade 1..3 のときだけ切替表示！）
	if sky_damage > 0:
		_sky_intact_swaps.append(intact)
		var ruined := Node3D.new()
		ruined.visible = false
		b.add_child(ruined)
		_build_damaged_sea_tower(ruined, bw, bh, bd, sky_damage)
		_sky_ruin_nodes.append(ruined)

func _build_intact_tower_body(parent : Node3D, bw : float, bh : float, bd : float, use_mast : bool) -> void:
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(bw, bh, bd)
	body.mesh = box
	body.position = Vector3(0.0, bh * 0.5 + 0.4, 0.0)
	if bh >= 10.5:
		body.material_override = _wall_mat_tall
	elif bh >= 8.0:
		body.material_override = _wall_mat_mid
	else:
		body.material_override = _wall_mat_low
	parent.add_child(body)

	var top_y := bh + 0.4

	var roof := MeshInstance3D.new()
	var r_plane := PlaneMesh.new()
	r_plane.size = Vector2(bw, bd)
	roof.mesh = r_plane
	roof.position = Vector3(0.0, top_y + 0.03, 0.0)
	roof.material_override = _roof_mat
	parent.add_child(roof)

	# 塔らしさを強調する上層段差ペントハウス
	var pent := MeshInstance3D.new()
	var p_box := BoxMesh.new()
	p_box.size = Vector3(bw * 0.56, 1.35, bd * 0.56)
	pent.mesh = p_box
	pent.position = Vector3(0.0, top_y + 0.675, 0.0)
	pent.material_override = _caisson_mat
	parent.add_child(pent)

	var bb := Sprite3D.new()
	bb.texture = _tex_mast if use_mast else _tex_crane
	bb.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bb.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	bb.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	bb.shaded = false
	bb.pixel_size = 0.062
	var bb_h := float(bb.texture.get_height()) * bb.pixel_size if bb.texture else 3.4
	bb.position = Vector3(0.0, top_y + 1.32 + bb_h * 0.5, 0.0)
	parent.add_child(bb)

## 荒廃・電波途絶・津波半壊（-Z＝画面右側が津波の衝撃で抉れて崩壊！）の3D海上塔
func _build_damaged_sea_tower(parent : Node3D, bw : float, bh : float, bd : float, grade : int) -> void:
	if grade == 1:
		# Grade 1: 停電・塩害で荒廃し、屋上の電波塔が左へ折れて機能停止（電波が役に立たない!）
		var body := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(bw, bh, bd)
		body.mesh = box
		body.position = Vector3(0.0, bh * 0.5 + 0.4, 0.0)
		body.material_override = _wall_mat_dead
		parent.add_child(body)

		var top_y := bh + 0.4
		var roof := MeshInstance3D.new()
		var rp := PlaneMesh.new()
		rp.size = Vector2(bw, bd)
		roof.mesh = rp
		roof.position = Vector3(0.0, top_y + 0.03, 0.0)
		roof.material_override = _roof_mat
		parent.add_child(roof)

		var pent := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(bw * 0.52, 1.1, bd * 0.52)
		pent.mesh = pb
		pent.position = Vector3(0.0, top_y + 0.55, 0.0)
		pent.material_override = _caisson_mat
		parent.add_child(pent)

		# 折れて左(+Z)へ曲がった無力な電波塔（+X横カメラから見て左へ倒れている!）
		var mast := Sprite3D.new()
		mast.texture = _tex_mast_dead
		mast.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mast.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		mast.double_sided = true
		mast.shaded = false
		mast.pixel_size = 0.068
		mast.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		var mh := float(mast.texture.get_height()) * mast.pixel_size if mast.texture else 4.0
		mast.position = Vector3(0.0, top_y + 1.05 + mh * 0.5, 0.0)
		parent.add_child(mast)
		return

	# Grade 2 & 3: 津波が右(-Z)から直撃して右側が抉れ落ちた3D半壊ビル!
	var lower_h : float = bh * (0.58 if grade == 2 else 0.40)
	var upper_h : float = bh * (0.34 if grade == 2 else 0.30)

	# 下半身（津波破孔＋鉄筋露出テクスチャ）
	var lower := MeshInstance3D.new()
	var l_box := BoxMesh.new()
	l_box.size = Vector3(bw, lower_h, bd)
	lower.mesh = l_box
	lower.position = Vector3(0.0, lower_h * 0.5 + 0.4, 0.0)
	lower.material_override = _wall_mat_ruin if grade >= 3 else _wall_mat_dead
	parent.add_child(lower)

	# 残存する左半分(+Z側)の上部構造（右=-Z側が津波に吹き飛ばされて欠けている!）
	var stay_d : float = bd * (0.56 if grade == 2 else 0.44)
	var upper := MeshInstance3D.new()
	var u_box := BoxMesh.new()
	u_box.size = Vector3(bw * 0.96, upper_h, stay_d)
	upper.mesh = u_box
	upper.position = Vector3(0.0, lower_h + upper_h * 0.5 + 0.4, (bd - stay_d) * 0.5)
	upper.material_override = _wall_mat_ruin
	parent.add_child(upper)

	# 右(-Z)側へ斜めに抉れ落ちた半壊断面＆鉄筋露出ドット絵クラウン（+X視点で左高→右低に厳密整列!）
	var crown := Sprite3D.new()
	crown.texture = _tex_ruin_crown
	crown.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	crown.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	crown.double_sided = true
	crown.shaded = false
	crown.pixel_size = bd / 56.0
	crown.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	var ch := float(crown.texture.get_height()) * crown.pixel_size if crown.texture else 3.2
	crown.position = Vector3(0.0, lower_h + 0.35 + ch * 0.46, 0.0)
	parent.add_child(crown)

	# 津波の衝撃で左(+Z)へへし折れた電波塔（Grade 2 は残存上部、Grade 3 は崩落段差に傾いて残存）
	var dead_mast := Sprite3D.new()
	dead_mast.texture = _tex_mast_dead
	dead_mast.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	dead_mast.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	dead_mast.double_sided = true
	dead_mast.shaded = false
	dead_mast.pixel_size = 0.062
	dead_mast.rotation_degrees = Vector3(0.0, 90.0, 12.0 if grade >= 3 else 0.0)
	var dm_h := float(dead_mast.texture.get_height()) * dead_mast.pixel_size if dead_mast.texture else 3.6
	dead_mast.position = Vector3(0.0, lower_h + upper_h + 0.25 + dm_h * 0.45, (bd - stay_d) * 0.48)
	parent.add_child(dead_mast)

	# Grade 3（最右端・津波直撃）: 崩れ落ちた屋上スラブ塊が右(-Z)側の波打ち際へ斜めに突き刺さっている!
	if grade >= 3:
		var debris := MeshInstance3D.new()
		var d_box := BoxMesh.new()
		d_box.size = Vector3(bw * 0.78, 1.15, bd * 0.62)
		debris.mesh = d_box
		debris.position = Vector3(0.0, 1.35, -bd * 0.42)
		debris.rotation_degrees = Vector3(28.0, 0.0, 0.0)
		debris.material_override = _caisson_mat
		parent.add_child(debris)

## 左右の内側タワー壁面（X = -9.6 .. +9.6）を実構造で繋ぐ高架オープン・トラス鉄橋（津波区画は崩落版へ切替可）
func _build_truss_bridge(deck_y : float, collapse_in_sky : bool = false) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(0.0, deck_y, 0.0)
	var span_x := (INNER_TOWER_X - 1.9) * 2.0 + 0.6
	var truss_h := 1.75
	var depth_z := 1.6

	var intact_br := Node3D.new()
	root.add_child(intact_br)

	for sz : float in [-depth_z * 0.5, depth_z * 0.5]:
		var side := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(span_x, truss_h)
		side.mesh = q
		side.position = Vector3(0.0, 0.0, sz)
		side.material_override = _truss_mat
		intact_br.add_child(side)

	var top_deck := MeshInstance3D.new()
	var td_box := BoxMesh.new()
	td_box.size = Vector3(span_x, 0.22, depth_z)
	top_deck.mesh = td_box
	top_deck.position = Vector3(0.0, truss_h * 0.5 - 0.11, 0.0)
	top_deck.material_override = _caisson_mat
	intact_br.add_child(top_deck)

	var bot_deck := MeshInstance3D.new()
	var bd_box := BoxMesh.new()
	bd_box.size = Vector3(span_x, 0.18, depth_z)
	bot_deck.mesh = bd_box
	bot_deck.position = Vector3(0.0, -truss_h * 0.5 + 0.09, 0.0)
	bot_deck.material_override = _caisson_mat
	intact_br.add_child(bot_deck)

	for sx : float in [-(span_x * 0.5 - 0.55), +(span_x * 0.5 - 0.55)]:
		var bracket := MeshInstance3D.new()
		var br_box := BoxMesh.new()
		br_box.size = Vector3(1.1, truss_h + 0.8, depth_z + 0.4)
		bracket.mesh = br_box
		bracket.position = Vector3(sx, -0.25, 0.0)
		bracket.material_override = _caisson_mat
		intact_br.add_child(bracket)

	if collapse_in_sky:
		_sky_intact_swaps.append(intact_br)
		# 津波で中央が崩落し、両端の折れた橋桁だけが斜めに垂れ下がった半壊鉄橋!
		var broken_br := Node3D.new()
		broken_br.visible = false
		root.add_child(broken_br)
		for side_sign : float in [-1.0, 1.0]:
			var stub := Node3D.new()
			stub.position = Vector3(side_sign * (span_x * 0.5 - 2.8), -0.9, 0.0)
			stub.rotation_degrees = Vector3(0.0, 0.0, side_sign * 22.0)
			broken_br.add_child(stub)
			var sq := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(5.6, truss_h)
			sq.mesh = qm
			sq.material_override = _truss_mat
			stub.add_child(sq)
			var sb := MeshInstance3D.new()
			var sbm := BoxMesh.new()
			sbm.size = Vector2(5.6, 0.24).x * Vector3(1.0, 0.0, 0.0) + Vector3(0.0, 0.24, depth_z)
			sb.mesh = sbm
			sb.position = Vector3(0.0, truss_h * 0.5 - 0.12, 0.0)
			sb.material_override = _caisson_mat
			stub.add_child(sb)
		_sky_ruin_nodes.append(broken_br)

	return root

## オービット主役の「海にそびえ立つ塔」（装甲防波基礎＋4方向バットレス＋細身の縦リブ主塔＋展望環＋尖塔アンテナ！）
func _build_hero_tower() -> Node3D:
	var root := Node3D.new()

	# 1) 巨大な海上防波ケーソン＋広がる白波リング
	var caisson := MeshInstance3D.new()
	var c_box := BoxMesh.new()
	c_box.size = Vector3(9.2, 1.8, 9.2)
	caisson.mesh = c_box
	caisson.position = Vector3(0.0, 0.9, 0.0)
	caisson.material_override = _caisson_mat
	root.add_child(caisson)

	_hero_foam = MeshInstance3D.new()
	var hf_plane := PlaneMesh.new()
	hf_plane.size = Vector2(13.6, 13.6)
	_hero_foam.mesh = hf_plane
	_hero_foam.position = Vector3(0.0, 0.06, 0.0)
	_hero_foam.material_override = _foam_mat
	root.add_child(_hero_foam)

	# 4方向の外装防波バットレス脚（海面から塔が力強くそびえ立つシルエット！）
	for ang_i in 4:
		var fin := MeshInstance3D.new()
		var f_box := BoxMesh.new()
		f_box.size = Vector3(1.4, 5.4, 2.4)
		fin.mesh = f_box
		var ang := float(ang_i) * PI * 0.5
		fin.position = Vector3(sin(ang) * 3.1, 1.5 + 2.3, cos(ang) * 3.1)
		fin.rotation = Vector3(0.0, ang, 0.0)
		fin.material_override = _caisson_mat
		root.add_child(fin)

	# 2) 下部装甲基壇
	var base := MeshInstance3D.new()
	var b_box := BoxMesh.new()
	b_box.size = Vector3(6.2, 3.6, 6.2)
	base.mesh = b_box
	base.position = Vector3(0.0, 1.8 + 1.8, 0.0)
	base.material_override = _wall_mat_low
	root.add_child(base)

	var base_roof := MeshInstance3D.new()
	var br_plane := PlaneMesh.new()
	br_plane.size = Vector2(6.2, 6.2)
	base_roof.mesh = br_plane
	base_roof.position = Vector3(0.0, 5.43, 0.0)
	base_roof.material_override = _roof_mat
	root.add_child(base_roof)

	# 3) 細身で天を衝く主塔シャフト（専用96×192海塔ドット絵 sky_facade_spire.png を使用!）
	var shaft := MeshInstance3D.new()
	var s_box := BoxMesh.new()
	s_box.size = Vector3(4.0, 12.0, 4.0)
	shaft.mesh = s_box
	shaft.position = Vector3(0.0, 5.4 + 6.0, 0.0)
	shaft.material_override = _spire_wall_mat
	root.add_child(shaft)

	# 4) 中層張り出し展望リングデッキ（旋回時に「塔」の立体感が際立つ段差フランジ!）
	var deck := MeshInstance3D.new()
	var d_box := BoxMesh.new()
	d_box.size = Vector3(6.6, 0.72, 6.6)
	deck.mesh = d_box
	deck.position = Vector3(0.0, 11.4, 0.0)
	deck.material_override = _caisson_mat
	root.add_child(deck)

	var deck_top := MeshInstance3D.new()
	var dt_plane := PlaneMesh.new()
	dt_plane.size = Vector2(6.6, 6.6)
	deck_top.mesh = dt_plane
	deck_top.position = Vector3(0.0, 11.78, 0.0)
	deck_top.material_override = _roof_mat
	root.add_child(deck_top)

	# 5) 細く絞り込まれた上層尖塔（ビルではなく「塔」に見せるテーパー造形!）
	var upper_spire := MeshInstance3D.new()
	var us_box := BoxMesh.new()
	us_box.size = Vector3(2.8, 4.2, 2.8)
	upper_spire.mesh = us_box
	upper_spire.position = Vector3(0.0, 17.4 + 2.1, 0.0)
	upper_spire.material_override = _spire_wall_mat
	root.add_child(upper_spire)

	var top_deck := MeshInstance3D.new()
	var td_plane := PlaneMesh.new()
	td_plane.size = Vector2(4.0, 4.0)
	top_deck.mesh = td_plane
	top_deck.position = Vector3(0.0, 17.43, 0.0)
	top_deck.material_override = _roof_mat
	root.add_child(top_deck)

	var crown := MeshInstance3D.new()
	var cr_box := BoxMesh.new()
	cr_box.size = Vector3(1.8, 1.4, 1.8)
	crown.mesh = cr_box
	crown.position = Vector3(0.0, 21.6 + 0.7, 0.0)
	crown.material_override = _caisson_mat
	root.add_child(crown)

	# 6) 天空へ伸びる中央主尖塔アンテナ＋左右補助マスト（海にそびえ立つ塔の象徴シルエット!）
	var main_mast := Sprite3D.new()
	main_mast.texture = _tex_mast
	main_mast.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	main_mast.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	main_mast.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	main_mast.shaded = false
	main_mast.pixel_size = 0.095
	var mm_h := float(main_mast.texture.get_height()) * main_mast.pixel_size if main_mast.texture else 5.8
	main_mast.position = Vector3(0.0, 22.9 + mm_h * 0.5, 0.0)
	root.add_child(main_mast)

	for sx : float in [-1.15, 1.15]:
		var sub_mast := Sprite3D.new()
		sub_mast.texture = _tex_mast
		sub_mast.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sub_mast.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sub_mast.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sub_mast.shaded = false
		sub_mast.pixel_size = 0.056
		var sm_h := float(sub_mast.texture.get_height()) * sub_mast.pixel_size if sub_mast.texture else 3.4
		sub_mast.position = Vector3(sx, 21.5 + sm_h * 0.5, 0.0)
		root.add_child(sub_mast)

	return root

## 2面ボス列車接近パース用の3D装甲特急（本編2面ボス「バクリアー[特急]」と完全同一の5両実スプライト構成！）
func _build_approach_train() -> Node3D:
	var root := Node3D.new()
	# 本編 train_limited.tscn と同じ暖色メタリック色調 Color(1.1, 0.9, 0.85) を適用!
	var boss_tint := Color(1.1, 0.9, 0.85)

	var side_steel_mat := StandardMaterial3D.new()
	side_steel_mat.albedo_color = Color(0.56, 0.60, 0.66) * boss_tint
	side_steel_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	side_steel_mat.roughness = 0.95

	var side_blue_mat := StandardMaterial3D.new()
	side_blue_mat.albedo_color = Color(0.50, 0.60, 0.72) * boss_tint
	side_blue_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX

	var side_red_mat := StandardMaterial3D.new()
	side_red_mat.albedo_color = Color(0.68, 0.36, 0.36) * boss_tint
	side_red_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX

	var under_mat := StandardMaterial3D.new()
	under_mat.albedo_color = Color(0.22, 0.24, 0.28)
	under_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX

	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.96, 0.78)
	lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp_mat.disable_fog = true

	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(1.0, 0.94, 0.72, 0.14)
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mat.disable_fog = true

	# 本編2面ボスの5両そのまま（Main -> W3 -> W2 -> W1 -> W0）を実スプライト比率で並べる!
	# 1 tile = 24.0m (240px) の比率に合わせて、ボス列車は中央スパン X = -0.35（幅 8.6m）を跨いで走る!
	var wagon_defs : Array[Dictionary] = [
		{"tex": _tex_boss_main, "hframes": 7, "w": 8.6, "len": 16.5, "h": 2.45, "side": side_blue_mat, "is_main": true, "is_w1": false},
		{"tex": _tex_boss_w3,   "hframes": 1, "w": 8.2, "len": 12.2, "h": 2.25, "side": side_steel_mat, "is_main": false, "is_w1": false},
		{"tex": _tex_boss_w2,   "hframes": 1, "w": 8.2, "len": 12.2, "h": 2.25, "side": side_steel_mat, "is_main": false, "is_w1": false},
		{"tex": _tex_boss_w1,   "hframes": 1, "w": 8.2, "len": 12.2, "h": 2.15, "side": side_steel_mat, "is_main": false, "is_w1": true},
		{"tex": _tex_boss_w0,   "hframes": 1, "w": 8.2, "len": 12.2, "h": 2.25, "side": side_steel_mat, "is_main": false, "is_w1": false},
	]

	var cursor_z : float = 0.0
	for idx in wagon_defs.size():
		var wd : Dictionary = wagon_defs[idx]
		var cw : float = float(wd["w"])
		var clen : float = float(wd["len"])
		var ch : float = float(wd["h"])
		var z_center : float = cursor_z - clen * 0.5
		cursor_z -= clen + 0.55

		var car := Node3D.new()
		car.position = Vector3(-0.35, 0.0, z_center)
		root.add_child(car)

		# 台車アンダーフレーム
		var bogie := MeshInstance3D.new()
		var bg_box := BoxMesh.new()
		bg_box.size = Vector3(cw * 0.92, 0.72, clen - 0.6)
		bogie.mesh = bg_box
		bogie.position = Vector3(0.0, 0.36, 0.0)
		bogie.material_override = under_mat
		car.add_child(bogie)

		# 側面装甲車体（Main は先頭青鋼＋後部赤鉄の2トーンで本編スプライトと完全一致!）
		if bool(wd["is_main"]):
			var front_len := clen * 0.70
			var rear_len := clen * 0.30
			var f_body := MeshInstance3D.new()
			var fb := BoxMesh.new()
			fb.size = Vector3(cw * 0.88, ch, front_len)
			f_body.mesh = fb
			f_body.position = Vector3(0.0, 0.72 + ch * 0.5, clen * 0.5 - front_len * 0.5)
			f_body.material_override = side_blue_mat
			car.add_child(f_body)

			var r_body := MeshInstance3D.new()
			var rb := BoxMesh.new()
			rb.size = Vector3(cw * 0.90, ch * 0.94, rear_len)
			r_body.mesh = rb
			r_body.position = Vector3(0.0, 0.72 + ch * 0.47, -clen * 0.5 + rear_len * 0.5)
			r_body.material_override = side_red_mat
			car.add_child(r_body)
		else:
			var body := MeshInstance3D.new()
			var bd_box := BoxMesh.new()
			bd_box.size = Vector3(cw * 0.86, ch, clen * 0.96)
			body.mesh = bd_box
			body.position = Vector3(0.0, 0.72 + ch * 0.5, 0.0)
			body.material_override = wd["side"]
			car.add_child(body)

		# 屋根面：本編2面ボス（TrainLimited）の実スプライトを1pxも変えずそのまま貼付!
		# （rotation.y = 180° でスプライト上端＝先頭ノーズをカメラ側 +Z へ正確に向ける!）
		var roof_y : float = 0.72 + ch + 0.04
		var roof_tex : Texture2D = wd["tex"]
		var hfr : int = int(wd["hframes"])
		var roof_mat := _make_boss_sprite_mat(roof_tex, hfr, boss_tint)
		var roof := MeshInstance3D.new()
		var rf_plane := PlaneMesh.new()
		rf_plane.size = Vector2(cw, clen)
		roof.mesh = rf_plane
		roof.position = Vector3(0.0, roof_y, 0.0)
		roof.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		roof.material_override = roof_mat
		car.add_child(roof)

		# W1 の上部装甲カバー（Wagon_1_Top1 / Wagon_1_Top0）も本編通り載せる!
		if bool(wd["is_w1"]):
			for top_pair in [[_tex_boss_w1_top1, 2.5], [_tex_boss_w1_top0, -2.5]]:
				var t_tex : Texture2D = top_pair[0]
				var t_z : float = float(top_pair[1])
				if t_tex:
					var tp := MeshInstance3D.new()
					var tpm := PlaneMesh.new()
					tpm.size = Vector2(cw * 0.82, clen * 0.36)
					tp.mesh = tpm
					tp.position = Vector3(0.0, roof_y + 0.14, t_z)
					tp.rotation_degrees = Vector3(0.0, 180.0, 0.0)
					tp.material_override = _make_boss_sprite_mat(t_tex, 1, boss_tint)
					car.add_child(tp)

		# 実ボスの砲塔スプライトを屋根上の定位置へ立体配置!
		if bool(wd["is_main"]):
			_add_boss_turret_deck(car, Vector3(0.0, roof_y + 0.38, clen * 0.24), Vector2(2.6, 3.2), _tex_boss_cannon2, 7, boss_tint, under_mat)
			_add_boss_turret_deck(car, Vector3(0.0, roof_y + 0.34, clen * 0.02), Vector2(2.3, 2.8), _tex_boss_cannon1, 7, boss_tint, under_mat)

			# 先頭3本爪装甲バンパー（Wagon_Main の特徴的な青鋼ノーズを立体化）
			for px : float in [-2.6, 0.0, 2.6]:
				var prong := MeshInstance3D.new()
				var pb := BoxMesh.new()
				pb.size = Vector3(1.5, 1.35, 1.8)
				prong.mesh = pb
				prong.position = Vector3(px, 1.15, clen * 0.5 + 0.55)
				prong.rotation_degrees = Vector3(18.0, 0.0, 0.0)
				prong.material_override = side_blue_mat
				car.add_child(prong)

			# ツイン前照灯＆線路前方へ伸びるヘッドライト光束
			for lx : float in [-1.85, 1.85]:
				var lamp := MeshInstance3D.new()
				var lm_box := BoxMesh.new()
				lm_box.size = Vector3(0.85, 0.52, 0.25)
				lamp.mesh = lm_box
				lamp.position = Vector3(lx, 2.35, clen * 0.5 + 0.16)
				lamp.material_override = lamp_mat
				car.add_child(lamp)

				var beam := MeshInstance3D.new()
				var bm_plane := PlaneMesh.new()
				bm_plane.size = Vector2(2.6, 22.0)
				beam.mesh = bm_plane
				beam.position = Vector3(lx * 1.1, 0.28, clen * 0.5 + 11.4)
				beam.material_override = beam_mat
				car.add_child(beam)
		else:
			for tx : float in [-1.85, 1.85]:
				_add_boss_turret_deck(car, Vector3(tx, roof_y + 0.28, clen * 0.16), Vector2(1.4, 2.0), _tex_boss_turret_dbl, 6, boss_tint, under_mat)

	return root

static func _make_boss_sprite_mat(tex : Texture2D, hframes : int, tint : Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = tint
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.4
	if hframes > 1:
		mat.uv1_scale = Vector3(1.0 / float(hframes), 1.0, 1.0)
	return mat

static func _add_boss_turret_deck(parent : Node3D, pos : Vector3, sz : Vector2, tex : Texture2D, hframes : int, tint : Color, base_mat : Material) -> void:
	var ped := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(sz.x * 0.72, 0.42, sz.y * 0.62)
	ped.mesh = pb
	ped.position = Vector3(pos.x, pos.y - 0.18, pos.z)
	ped.material_override = base_mat
	parent.add_child(ped)
	if tex:
		var top := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = sz
		top.mesh = pm
		top.position = Vector3(pos.x, pos.y + 0.05, pos.z)
		top.material_override = _make_boss_sprite_mat(tex, hframes, tint)
		parent.add_child(top)

## 2面開幕・ボス接近用の疑似3D鉄道架線門（列車の通る門）＆弛む3D電線・架線・信号柱を構築
## 本編「Loop this at the end.png」(240x90 -> 24m x 9m) の実線路座標 [-7.35, -5.25, +4.55, +6.65] へ厳密整列!
func _build_rail_gantry_corridor() -> void:
	var half_span := float(RAIL_GANTRY_COUNT) * RAIL_GANTRY_SPACING * 0.5
	var track_xs : Array[float] = [-7.35, -5.25, 4.55, 6.65]
	var post_x : float = 10.6
	var gate_h : float = 8.6

	for i in RAIL_GANTRY_COUNT:
		var span := Node3D.new()
		span.position = Vector3(0.0, 0.0, half_span - float(i) * RAIL_GANTRY_SPACING)
		span.visible = false
		_world_root.add_child(span)
		_rail_gantries.append(span)

		# 1) 左右の鋼鉄架線柱（H型トラス柱＋コンクリート基礎台座）
		for sx : float in [-post_x, post_x]:
			var base := MeshInstance3D.new()
			var b_box := BoxMesh.new()
			b_box.size = Vector3(1.15, 0.85, 1.15)
			base.mesh = b_box
			base.position = Vector3(sx, 0.42, 0.0)
			base.material_override = _caisson_mat
			span.add_child(base)

			var col := MeshInstance3D.new()
			var c_box := BoxMesh.new()
			c_box.size = Vector3(0.55, gate_h, 0.55)
			col.mesh = c_box
			col.position = Vector3(sx, gate_h * 0.5 + 0.3, 0.0)
			col.material_override = _caisson_mat
			span.add_child(col)

			# 外側へ張り出す高圧送電線用の腕金（クロスアーム）
			var arm := MeshInstance3D.new()
			var a_box := BoxMesh.new()
			a_box.size = Vector3(2.2, 0.22, 0.24)
			arm.mesh = a_box
			arm.position = Vector3(sx + signf(sx) * 0.9, gate_h - 0.5, 0.0)
			arm.material_override = _caisson_mat
			span.add_child(arm)

			var arm2 := MeshInstance3D.new()
			var a2_box := BoxMesh.new()
			a2_box.size = Vector3(1.8, 0.18, 0.20)
			arm2.mesh = a2_box
			arm2.position = Vector3(sx + signf(sx) * 0.75, gate_h - 1.8, 0.0)
			arm2.material_override = _caisson_mat
			span.add_child(arm2)

		# 2) 線路を跨ぐ「列車の通る門」（オープン透過トラス梁＋碍子＋信号灯）
		var beam_w := post_x * 2.0 + 0.4
		for bz : float in [-0.26, 0.26]:
			var beam := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(beam_w, 1.55)
			beam.mesh = qm
			beam.position = Vector3(0.0, gate_h - 0.65, bz)
			beam.material_override = _gantry_truss_mat
			span.add_child(beam)

		var cap := MeshInstance3D.new()
		var cap_box := BoxMesh.new()
		cap_box.size = Vector3(beam_w, 0.20, 0.62)
		cap.mesh = cap_box
		cap.position = Vector3(0.0, gate_h + 0.12, 0.0)
		cap.material_override = _caisson_mat
		span.add_child(cap)

		# 3) 4本の線路頭上を連続して走る架線（直線トロリー線＋弛む吊架線＋垂下ドロッパー）
		for tx : float in track_xs:
			# パンタグラフが触れる直線トロリー線
			var contact := MeshInstance3D.new()
			var cw := BoxMesh.new()
			cw.size = Vector3(0.08, 0.08, RAIL_GANTRY_SPACING)
			contact.mesh = cw
			contact.position = Vector3(tx, 6.25, -RAIL_GANTRY_SPACING * 0.5)
			contact.material_override = _wire_hi_mat
			span.add_child(contact)

			# 門から門へ放物線状に弛む吊架線（4セグメントの滑らかなカテナリー曲線!）
			_add_catenary_wire(span, tx, 7.25, 0.55, RAIL_GANTRY_SPACING, 0.08, _wire_mat)

			# トロリー線と吊架線を繋ぐ垂直ドロッパー線
			for dk in 3:
				var dz := -RAIL_GANTRY_SPACING * (float(dk + 1) / 4.0)
				var u := (float(dk + 1) / 4.0) * 2.0 - 1.0
				var top_y := 7.25 - 0.55 * (1.0 - u * u)
				var dh := maxf(top_y - 6.25, 0.2)
				var drop := MeshInstance3D.new()
				var db := BoxMesh.new()
				db.size = Vector3(0.05, dh, 0.05)
				drop.mesh = db
				drop.position = Vector3(tx, 6.25 + dh * 0.5, dz)
				drop.material_override = _wire_mat
				span.add_child(drop)

		# 4) 線路両脇の高圧送電線（横斜め視点で空＆都市シルエットを横切る印象的な電線！）
		for sx : float in [-1.0, 1.0]:
			_add_catenary_wire(span, sx * (post_x + 1.55), gate_h - 0.45, 0.85, RAIL_GANTRY_SPACING, 0.11, _wire_mat)
			_add_catenary_wire(span, sx * (post_x + 1.25), gate_h - 1.75, 0.72, RAIL_GANTRY_SPACING, 0.09, _wire_hi_mat)

		# 5) 2スパンおきの沿線リレーボックス・軌道制御盤
		if i % 2 == 0:
			var box_side := 1.0 if (i % 4 == 0) else -1.0
			var relay := MeshInstance3D.new()
			var rb := BoxMesh.new()
			rb.size = Vector3(1.2, 1.6, 1.5)
			relay.mesh = rb
			relay.position = Vector3(box_side * (post_x + 1.4), 0.8, -RAIL_GANTRY_SPACING * 0.45)
			relay.material_override = _wall_mat_low
			span.add_child(relay)

func _add_catenary_wire(parent : Node3D, x_pos : float, anchor_y : float, sag : float, span_len : float, thickness : float, mat : Material) -> void:
	var segs := 4
	for s in segs:
		var t0 := float(s) / float(segs)
		var t1 := float(s + 1) / float(segs)
		var u0 := t0 * 2.0 - 1.0
		var u1 := t1 * 2.0 - 1.0
		var p0 := Vector3(x_pos, anchor_y - sag * (1.0 - u0 * u0), -t0 * span_len)
		var p1 := Vector3(x_pos, anchor_y - sag * (1.0 - u1 * u1), -t1 * span_len)
		var mid := (p0 + p1) * 0.5
		var diff := p1 - p0
		var seg_len := diff.length()
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(thickness, thickness, seg_len + 0.06)
		mi.mesh = bm
		mi.position = mid
		mi.rotation.x = atan2(diff.y, -diff.z)
		mi.material_override = mat
		parent.add_child(mi)

## 4面開幕専用：静寂の縦穴ダイブ（八角形3D排気シャフト＋紅蓮警告スリット＋底部開閉ハッチ）
func _build_stage4_shaft_world() -> void:
	_shaft_wall_mat = _make_mat(_tex_fort_shaft, Vector3(1.0, 1.0, 1.0))
	_shaft_slit_mat = StandardMaterial3D.new()
	_shaft_slit_mat.albedo_color = Color(1.0, 0.24, 0.16)
	_shaft_slit_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shaft_slit_mat.disable_fog = false

	_shutter_mat_r = _make_mat(_tex_fort_shutter, Vector3(1.0, 1.0, 1.0))
	_shutter_mat_l = _make_mat(_tex_fort_shutter, Vector3(-1.0, 1.0, 1.0))
	_shutter_mat_l.uv1_offset = Vector3(1.0, 0.0, 0.0)

	# CinemaLab 等の単体プレビュー時だけ表示する4面実ステージ背景床（本編 Stage4 では透過穴から本物の Scroller を見せる!）
	_furnace_mat = StandardMaterial3D.new()
	_furnace_mat.albedo_texture = _tex_stage4_bg if _tex_stage4_bg else _tex_fort_ground
	_furnace_mat.albedo_color = Color.WHITE
	_furnace_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_furnace_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_furnace_mat.disable_fog = true
	if _tex_stage4_bg:
		# Industy/BG.png (240x3600相当) の4面開始地点下端領域を自然な比率で切り出して表示!
		var aspect_y := float(_tex_stage4_bg.get_width()) / maxf(float(_tex_stage4_bg.get_height()), 1.0)
		_furnace_mat.uv1_scale = Vector3(1.0, aspect_y * 1.35, 1.0)
		_furnace_mat.uv1_offset = Vector3(0.0, 1.0 - aspect_y * 1.35, 0.0)
	else:
		_furnace_mat.uv1_scale = Vector3(2.0, 2.0, 1.0)

	_shaft_root = Node3D.new()
	_shaft_root.visible = false
	_world_root.add_child(_shaft_root)

	var radius : float = 9.4
	var face_w : float = 2.0 * radius * tan(PI / 8.0) + 0.25
	for i in SHAFT_RING_COUNT:
		var ring := Node3D.new()
		ring.position = Vector3(0.0, 20.0 - float(i) * SHAFT_RING_SPACING, 0.0)
		_shaft_root.add_child(ring)
		_shaft_rings.append(ring)

		for side in 8:
			var ang := float(side) * (TAU / 8.0)
			var panel := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(face_w, SHAFT_RING_SPACING)
			panel.mesh = qm
			panel.position = Vector3(sin(ang) * radius, 0.0, cos(ang) * radius)
			# 内側中心(0,0,0)を向かせる
			panel.rotation = Vector3(0.0, ang + PI, 0.0)
			panel.material_override = _shaft_wall_mat
			ring.add_child(panel)

			# 内側へ張り出す水平装甲リブ（縦穴の遠近感・立体感を強烈に出す！）
			var rib := MeshInstance3D.new()
			var rb := BoxMesh.new()
			rb.size = Vector3(face_w * 0.96, 0.72, 1.25)
			rib.mesh = rb
			rib.position = Vector3(sin(ang) * (radius - 0.58), SHAFT_RING_SPACING * 0.45, cos(ang) * (radius - 0.58))
			rib.rotation = Vector3(0.0, ang, 0.0)
			rib.material_override = _caisson_mat
			ring.add_child(rib)

			# 4方位（上下左右）に走る紅蓮の警告スリット灯
			if side % 2 == 0:
				var slit := MeshInstance3D.new()
				var sb := BoxMesh.new()
				sb.size = Vector3(0.32, SHAFT_RING_SPACING * 0.52, 0.18)
				slit.mesh = sb
				slit.position = Vector3(sin(ang) * (radius - 0.12), 0.0, cos(ang) * (radius - 0.12))
				slit.rotation = Vector3(0.0, ang, 0.0)
				slit.material_override = _shaft_slit_mat
				ring.add_child(slit)

	# 縦穴最下部の開閉式ブラストハッチ＆八角形開口リム枠（本編では扉の奥が実透明になり本物の4面ステージが覗く!）
	var hatch_y : float = -24.0
	_shaft_furnace = MeshInstance3D.new()
	var fp := PlaneMesh.new()
	fp.size = Vector2(36.0, 48.0)
	_shaft_furnace.mesh = fp
	_shaft_furnace.position = Vector3(0.0, hatch_y - 10.0, 0.0)
	_shaft_furnace.material_override = _furnace_mat
	_shaft_root.add_child(_shaft_furnace)

	_shaft_hatch_rim = Node3D.new()
	_shaft_hatch_rim.position = Vector3(0.0, hatch_y, 0.0)
	_shaft_root.add_child(_shaft_hatch_rim)
	for side in 8:
		var ang := float(side) * (TAU / 8.0)
		var rim_bar := MeshInstance3D.new()
		var rbm := BoxMesh.new()
		rbm.size = Vector3(face_w * 1.04, 1.65, 1.55)
		rim_bar.mesh = rbm
		rim_bar.position = Vector3(sin(ang) * (radius - 0.35), 0.35, cos(ang) * (radius - 0.35))
		rim_bar.rotation = Vector3(0.0, ang, 0.0)
		rim_bar.material_override = _caisson_mat
		_shaft_hatch_rim.add_child(rim_bar)

	_shaft_hatch_l = MeshInstance3D.new()
	var hl := BoxMesh.new()
	hl.size = Vector3(11.0, 1.2, 22.0)
	_shaft_hatch_l.mesh = hl
	_shaft_hatch_l.position = Vector3(-5.5, hatch_y, 0.0)
	_shaft_hatch_l.rotation_degrees = Vector3(0.0, 0.0, 180.0)
	_shaft_hatch_l.material_override = _shutter_mat_r
	_shaft_root.add_child(_shaft_hatch_l)

	_shaft_hatch_r = MeshInstance3D.new()
	var hr := BoxMesh.new()
	hr.size = Vector3(11.0, 1.2, 22.0)
	_shaft_hatch_r.mesh = hr
	_shaft_hatch_r.position = Vector3(5.5, hatch_y, 0.0)
	_shaft_hatch_r.material_override = _shutter_mat_r
	_shaft_root.add_child(_shaft_hatch_r)

## 4面中盤専用：疑似3D隔壁ブチ破りコリドー（装甲トレンチ＋3連ブラストシャッター＋飛散3D破片プール）
func _build_stage4_breach_world() -> void:
	_debris_steel_mat = StandardMaterial3D.new()
	_debris_steel_mat.albedo_color = Color(0.28, 0.20, 0.24)
	_debris_steel_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX

	_debris_ember_mat = StandardMaterial3D.new()
	_debris_ember_mat.albedo_color = Color(1.0, 0.42, 0.16)
	_debris_ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_debris_ember_mat.disable_fog = true

	_breach_root = Node3D.new()
	_breach_root.visible = false
	_world_root.add_child(_breach_root)

	# 1) 左右の高壁装甲トレンチ＋頭上オープンアーチ梁（10区画 × 14m = 140m シームレスループ）
	var half_span := float(BREACH_BAY_COUNT) * BREACH_BAY_SPACING * 0.5
	var wall_x : float = 10.4
	var wall_h : float = 13.6
	for i in BREACH_BAY_COUNT:
		var bay := Node3D.new()
		bay.position = Vector3(0.0, 0.0, half_span - float(i) * BREACH_BAY_SPACING)
		_breach_root.add_child(bay)
		_breach_bays.append(bay)

		for sx : float in [-1.0, 1.0]:
			# 内向き装甲壁面
			var wall := MeshInstance3D.new()
			var wq := QuadMesh.new()
			wq.size = Vector2(BREACH_BAY_SPACING, wall_h)
			wall.mesh = wq
			wall.position = Vector3(sx * wall_x, wall_h * 0.5, 0.0)
			wall.rotation_degrees = Vector3(0.0, -sx * 90.0, 0.0)
			wall.material_override = _shaft_wall_mat
			bay.add_child(wall)

			# 壁面から突き出す重装甲支柱リブ
			var pillar := MeshInstance3D.new()
			var pb := BoxMesh.new()
			pb.size = Vector3(1.6, wall_h + 0.6, 1.4)
			pillar.mesh = pb
			pillar.position = Vector3(sx * (wall_x - 0.65), wall_h * 0.5, 0.0)
			pillar.material_override = _caisson_mat
			bay.add_child(pillar)

			# 側壁下部の紅蓮ガイド光
			var strip := MeshInstance3D.new()
			var stb := BoxMesh.new()
			stb.size = Vector3(0.22, 0.42, BREACH_BAY_SPACING * 0.68)
			strip.mesh = stb
			strip.position = Vector3(sx * (wall_x - 0.14), 2.1, 0.0)
			strip.material_override = _shaft_slit_mat
			bay.add_child(strip)

		# 頭上を跨ぐオープン装甲アーチ（低角度チェイス視点で猛速に頭上を過ぎ、真上視点では邪魔にならない細さ！）
		var arch := MeshInstance3D.new()
		var ab := BoxMesh.new()
		ab.size = Vector3(wall_x * 2.0 + 1.2, 0.95, 1.25)
		arch.mesh = ab
		arch.position = Vector3(0.0, wall_h - 0.4, 0.0)
		arch.material_override = _caisson_mat
		bay.add_child(arch)

	# 2) 3連3Dブラストシャッター隔壁（閉鎖→自機が壁ごと粉砕突破!）
	_breach_walls.clear()
	for w_idx in 3:
		var root := Node3D.new()
		root.position = Vector3(0.0, 0.0, -34.0 - float(w_idx) * 34.0)
		_breach_root.add_child(root)

		# 隔壁外枠（左右の重厚ドア枠＋上部リンテル梁＋赤色警告ビーコン）
		var frame := Node3D.new()
		root.add_child(frame)
		for sx : float in [-1.0, 1.0]:
			var jamb := MeshInstance3D.new()
			var jb := BoxMesh.new()
			jb.size = Vector3(2.2, 12.2, 2.4)
			jamb.mesh = jb
			jamb.position = Vector3(sx * 9.8, 6.1, 0.0)
			jamb.material_override = _caisson_mat
			frame.add_child(jamb)

			var beacon := MeshInstance3D.new()
			var bb := BoxMesh.new()
			bb.size = Vector3(1.1, 0.9, 1.1)
			beacon.mesh = bb
			beacon.position = Vector3(sx * 7.2, 11.8, 0.6)
			beacon.material_override = _shaft_slit_mat
			frame.add_child(beacon)

		var lintel := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3(21.6, 2.0, 2.6)
		lintel.mesh = lb
		lintel.position = Vector3(0.0, 11.4, 0.0)
		lintel.material_override = _caisson_mat
		frame.add_child(lintel)

		# 左・右の可動式ブラストシャッター扉（左扉をZ軸180°回転させ、中央 X=0 で黄黒の警戒縞＋紅蓮シールが左右対称に噛み合う!）
		var door_l := MeshInstance3D.new()
		var dl_box := BoxMesh.new()
		dl_box.size = Vector3(9.4, 10.6, 1.55)
		door_l.mesh = dl_box
		door_l.position = Vector3(-4.7, 5.3, 0.0)
		door_l.rotation_degrees = Vector3(0.0, 0.0, 180.0)
		door_l.material_override = _shutter_mat_r
		root.add_child(door_l)

		var door_r := MeshInstance3D.new()
		var dr_box := BoxMesh.new()
		dr_box.size = Vector3(9.4, 10.6, 1.55)
		door_r.mesh = dr_box
		door_r.position = Vector3(4.7, 5.3, 0.0)
		door_r.material_override = _shutter_mat_r
		root.add_child(door_r)

		# ぶち破ったあとの残骸枠（両端に残るねじ切れた鋼板スタブ＋灼熱の破断面!）
		var broken := Node3D.new()
		broken.visible = false
		root.add_child(broken)
		for sx : float in [-1.0, 1.0]:
			var stub_top := MeshInstance3D.new()
			var st_b := BoxMesh.new()
			st_b.size = Vector3(2.8, 3.6, 1.5)
			stub_top.mesh = st_b
			stub_top.position = Vector3(sx * 8.2, 8.6, 0.4)
			stub_top.rotation_degrees = Vector3(12.0, -sx * 18.0, sx * 14.0)
			stub_top.material_override = _shutter_mat_r if sx > 0.0 else _shutter_mat_l
			broken.add_child(stub_top)

			var stub_bot := MeshInstance3D.new()
			var sb_b := BoxMesh.new()
			sb_b.size = Vector3(3.1, 3.4, 1.5)
			stub_bot.mesh = sb_b
			stub_bot.position = Vector3(sx * 8.0, 2.0, 0.5)
			stub_bot.rotation_degrees = Vector3(-14.0, -sx * 24.0, -sx * 18.0)
			stub_bot.material_override = _shutter_mat_r if sx > 0.0 else _shutter_mat_l
			broken.add_child(stub_bot)

			# 灼熱に赤く焼けた破断面エッジ
			var glow := MeshInstance3D.new()
			var gb := BoxMesh.new()
			gb.size = Vector3(0.45, 7.2, 0.55)
			glow.mesh = gb
			glow.position = Vector3(sx * 6.9, 5.2, 0.6)
			glow.material_override = _debris_ember_mat
			broken.add_child(glow)

		_breach_walls.append({
			"root": root,
			"door_l": door_l,
			"door_r": door_r,
			"broken": broken,
			"shattered": false,
		})

	# 3) 壁粉砕時に飛び散る実3D破片レイヤー
	_breach_debris_root = Node3D.new()
	_breach_root.add_child(_breach_debris_root)

## EX面専用：氷海3D＆実スプライト巨大潜水艦「レピド・コンパス」急浮上ワールドを構築
func _build_arctic_breach_world() -> void:
	_arctic_root = Node3D.new()
	_arctic_root.visible = false
	_world_root.add_child(_arctic_root)

	# 1) 海面下を這う巨大魚影（本編 SubMarine_strip4 の実シルエットそのもの!!）＋怪しく光る双眸ソナーアイ
	_arctic_shadow = Node3D.new()
	_arctic_shadow.visible = false
	_arctic_root.add_child(_arctic_shadow)

	_arctic_shadow_mat = StandardMaterial3D.new()
	_arctic_shadow_mat.albedo_texture = _tex_lepido_body
	_arctic_shadow_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_arctic_shadow_mat.uv1_scale = Vector3(0.25, 1.0, 1.0)
	_arctic_shadow_mat.albedo_color = Color(0.03, 0.14, 0.18, 0.0)
	_arctic_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arctic_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var sh_body := MeshInstance3D.new()
	var sh_pm := PlaneMesh.new()
	sh_pm.size = Vector2(5.6, 13.0)
	sh_body.mesh = sh_pm
	sh_body.position = Vector3(0.0, 0.05, 0.0)
	sh_body.material_override = _arctic_shadow_mat
	_arctic_shadow.add_child(sh_body)

	_arctic_eye_mat = StandardMaterial3D.new()
	_arctic_eye_mat.albedo_color = Color(0.32, 0.96, 1.0, 0.0)
	_arctic_eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arctic_eye_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for ex : float in [-0.62, 0.62]:
		var eye := MeshInstance3D.new()
		var ep := PlaneMesh.new()
		ep.size = Vector2(0.36, 0.56)
		eye.mesh = ep
		eye.position = Vector3(ex, 0.08, 4.3)
		eye.material_override = _arctic_eye_mat
		_arctic_shadow.add_child(eye)

	# 2) 海面沸騰ホワイトウォーター輪（角のない円形ドット絵泡リング sea_arctic_boil.png!）
	_arctic_boil_mat = StandardMaterial3D.new()
	_arctic_boil_mat.albedo_texture = _tex_arctic_boil if _tex_arctic_boil else _tex_sky_foam
	_arctic_boil_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_arctic_boil_mat.albedo_color = Color(0.92, 0.99, 1.0, 0.0)
	_arctic_boil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arctic_boil_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_arctic_boil_ring = MeshInstance3D.new()
	var bp := PlaneMesh.new()
	bp.size = Vector2(14.5, 16.5)
	_arctic_boil_ring.mesh = bp
	_arctic_boil_ring.position = Vector3(0.0, 0.09, 0.0)
	_arctic_boil_ring.material_override = _arctic_boil_mat
	_arctic_boil_ring.visible = false
	_arctic_root.add_child(_arctic_boil_ring)

	# 3) 周囲に浮かぶ不規則ドット絵3D流氷群（sea_arctic_floe.png アルファカット抜きの立体氷盤!）
	var floe_mat := StandardMaterial3D.new()
	floe_mat.albedo_texture = _tex_arctic_floe
	floe_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	floe_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	floe_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	floe_mat.alpha_scissor_threshold = 0.45
	floe_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var floe_under_mat := StandardMaterial3D.new()
	floe_under_mat.albedo_texture = _tex_arctic_floe
	floe_under_mat.albedo_color = Color(0.44, 0.60, 0.64)
	floe_under_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	floe_under_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	floe_under_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	floe_under_mat.alpha_scissor_threshold = 0.45
	floe_under_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var floe_specs : Array[Array] = [
		[-5.6, -2.5, 4.4, 4.8, -1.0, -0.35],
		[ 5.8, -1.8, 4.6, 5.0,  1.0, -0.25],
		[-5.2,  3.8, 4.0, 4.4, -1.0,  0.55],
		[ 5.4,  3.4, 4.2, 4.6,  1.0,  0.50],
		[-10.4, -6.5, 5.8, 6.4, -0.65, -0.30],
		[ 10.8, -5.8, 5.6, 6.2,  0.65, -0.25],
		[-9.6,  5.5, 5.2, 5.6, -0.60,  0.45],
		[ 10.0,  6.0, 5.4, 5.4,  0.60,  0.48],
		[-14.5, -14.0, 7.2, 7.6, -0.35, -0.2],
		[ 14.8, -13.5, 7.0, 7.4,  0.35, -0.2],
	]
	_arctic_floes.clear()
	for idx in floe_specs.size():
		var sp : Array = floe_specs[idx]
		var floe := Node3D.new()
		var base_pos := Vector3(float(sp[0]), 0.16, float(sp[1]))
		floe.position = base_pos
		floe.rotation_degrees = Vector3(0.0, float(idx * 53 % 360), 0.0)
		_arctic_root.add_child(floe)

		# 3層オフセットのドット絵氷盤で「ギザギザ不規則かつ厚みのある流氷」を表現!
		for layer_i in 3:
			var pl := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			var sc := 1.0 - float(layer_i) * 0.04
			pm.size = Vector2(float(sp[2]) * sc, float(sp[3]) * sc)
			pl.mesh = pm
			pl.position = Vector3(0.0, 0.24 - float(layer_i) * 0.13, 0.0)
			pl.material_override = floe_mat if layer_i == 0 else floe_under_mat
			floe.add_child(pl)

		_arctic_floes.append({
			"node": floe,
			"base": base_pos,
			"push": Vector3(float(sp[4]) * 5.2, 0.0, float(sp[5]) * 3.4),
			"tilt_dir": float(sp[4]),
			"is_inner": idx < 4,
			"base_yaw": floe.rotation_degrees.y,
		})

	# 4) 巨大立体3D装甲潜水艦「レピド・コンパス」（板ポリ完全廃止！楕円円筒耐圧船殻＋双胴バラストタンク＋
	#    肉厚3D後退潜舵＆尾翼＋司令塔セイル＋3D連装主砲塔＋副砲塔＋ミサイルハッチ＋垂直尾翼の完全ソリッド3D造形!）
	#    真上トップダウン(r=22m)で本編2D Lepido (5.05m x 11.82m) の輪郭・比率・配色と 1:1 完全一致!
	_arctic_sub = Node3D.new()
	_arctic_sub.visible = false
	_arctic_root.add_child(_arctic_sub)

	var hull_mat := _make_mat(_tex_arctic_sub_hull if _tex_arctic_sub_hull else _tex_arctic_hull_side, Vector3(1.0, 1.0, 1.0))
	var pod_mat := _make_mat(_tex_arctic_sub_hull if _tex_arctic_sub_hull else _tex_arctic_hull_side, Vector3(1.0, 0.85, 1.0))
	var deck_mat := _make_mat(_tex_arctic_sub_deck if _tex_arctic_sub_deck else _tex_arctic_hull_side, Vector3(1.0, 1.2, 1.0))
	var fin_mat := _make_mat(_tex_arctic_sub_fin if _tex_arctic_sub_fin else _tex_arctic_hull_side, Vector3(1.0, 1.0, 1.0))
	fin_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var gun_metal_mat := StandardMaterial3D.new()
	gun_metal_mat.albedo_color = Color(0.24, 0.29, 0.34)
	gun_metal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX

	var turret_mat := StandardMaterial3D.new()
	turret_mat.albedo_color = Color(0.47, 0.55, 0.61)
	turret_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX

	var dark_recess_mat := StandardMaterial3D.new()
	dark_recess_mat.albedo_color = Color(0.11, 0.14, 0.18)
	dark_recess_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX

	var gold_band_mat := StandardMaterial3D.new()
	gold_band_mat.albedo_color = Color(0.76, 0.64, 0.32)
	gold_band_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX

	var crimson_silo_mat := StandardMaterial3D.new()
	crimson_silo_mat.albedo_color = Color(0.38, 0.13, 0.15) # 本編 SubMarine_strip4 の暗い紅蓮ミサイル格子へ完全統一!
	crimson_silo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX

	var visor_cyan_mat := StandardMaterial3D.new()
	visor_cyan_mat.albedo_color = Color(0.36, 0.92, 1.0)
	visor_cyan_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var jet_glow_mat := StandardMaterial3D.new()
	jet_glow_mat.albedo_color = Color(0.45, 0.85, 0.96)
	jet_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# 4a) 主耐圧円筒船殻（楕円断面：横幅2.85m × 高さ1.85m の丸みある本格潜水艦胴体!）
	var hull_mid := MeshInstance3D.new()
	var hm_cyl := CylinderMesh.new()
	hm_cyl.top_radius = 1.24
	hm_cyl.bottom_radius = 1.30
	hm_cyl.height = 6.10
	hm_cyl.radial_segments = 18
	hull_mid.mesh = hm_cyl
	hull_mid.position = Vector3(0.0, 0.30, -0.35)
	hull_mid.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	hull_mid.scale = Vector3(1.12, 1.0, 0.72)
	hull_mid.material_override = hull_mat
	_arctic_sub.add_child(hull_mid)

	# 4b) 流線形の鮫型艦首ノーズ（+Z へ3段階テーパー＋丸型ソナードーム先端!）
	var bow_1 := MeshInstance3D.new()
	var b1_cyl := CylinderMesh.new()
	b1_cyl.bottom_radius = 1.24
	b1_cyl.top_radius = 0.88
	b1_cyl.height = 1.75
	b1_cyl.radial_segments = 18
	bow_1.mesh = b1_cyl
	bow_1.position = Vector3(0.0, 0.28, 3.52)
	bow_1.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	bow_1.scale = Vector3(1.10, 1.0, 0.70)
	bow_1.material_override = hull_mat
	_arctic_sub.add_child(bow_1)

	var bow_2 := MeshInstance3D.new()
	var b2_cyl := CylinderMesh.new()
	b2_cyl.bottom_radius = 0.88
	b2_cyl.top_radius = 0.42
	b2_cyl.height = 1.20
	b2_cyl.radial_segments = 16
	bow_2.mesh = b2_cyl
	bow_2.position = Vector3(0.0, 0.24, 4.95)
	bow_2.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	b2_cyl.rings = 1
	bow_2.scale = Vector3(1.06, 1.0, 0.64)
	bow_2.material_override = hull_mat
	_arctic_sub.add_child(bow_2)

	var bow_cap := MeshInstance3D.new()
	var bc_sph := SphereMesh.new()
	bc_sph.radius = 0.44
	bc_sph.height = 0.88
	bc_sph.radial_segments = 14
	bc_sph.rings = 8
	bow_cap.mesh = bc_sph
	bow_cap.position = Vector3(0.0, 0.22, 5.52)
	bow_cap.scale = Vector3(1.05, 0.60, 1.22)
	bow_cap.material_override = hull_mat
	_arctic_sub.add_child(bow_cap)

	# 艦首両頬の紅蓮ソナー・注水スリット
	for sx : float in [-1.0, 1.0]:
		var bvent := MeshInstance3D.new()
		var bv_box := BoxMesh.new()
		bv_box.size = Vector3(0.18, 0.16, 0.56)
		bvent.mesh = bv_box
		bvent.position = Vector3(sx * 0.72, 0.20, 4.55)
		bvent.rotation_degrees = Vector3(0.0, -sx * 18.0, 0.0)
		bvent.material_override = crimson_silo_mat
		_arctic_sub.add_child(bvent)

	# 4c) 艦尾テーパー船体＋中央背ビレ弾頭ケーシング＋双発水流ジェット推進ナセル（-Z側!）
	var stern_core := MeshInstance3D.new()
	var sc_cyl := CylinderMesh.new()
	sc_cyl.top_radius = 1.28
	sc_cyl.bottom_radius = 0.56
	sc_cyl.height = 2.45
	sc_cyl.radial_segments = 16
	stern_core.mesh = sc_cyl
	stern_core.position = Vector3(0.0, 0.30, -4.55)
	stern_core.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	stern_core.scale = Vector3(1.05, 1.0, 0.68)
	stern_core.material_override = hull_mat
	_arctic_sub.add_child(stern_core)

	# 背面の弾頭状中央フェアリング（SubMarine_strip4 上端中央の特徴的ノーズ形状!）
	var stern_spine := MeshInstance3D.new()
	var ss_cap := CapsuleMesh.new()
	ss_cap.radius = 0.48
	ss_cap.height = 2.80
	ss_cap.radial_segments = 12
	stern_spine.mesh = ss_cap
	stern_spine.position = Vector3(0.0, 0.92, -4.15)
	stern_spine.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	stern_spine.scale = Vector3(1.05, 1.0, 0.72)
	stern_spine.material_override = deck_mat
	_arctic_sub.add_child(stern_spine)

	# 双発装甲ジェット推進ナセル＆ノズル（左右）
	for sx : float in [-1.0, 1.0]:
		var nac := MeshInstance3D.new()
		var nc_cyl := CylinderMesh.new()
		nc_cyl.top_radius = 0.44
		nc_cyl.bottom_radius = 0.38
		nc_cyl.height = 2.15
		nc_cyl.radial_segments = 12
		nac.mesh = nc_cyl
		nac.position = Vector3(sx * 0.98, 0.42, -4.65)
		nac.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		nac.scale = Vector3(1.0, 1.0, 0.85)
		nac.material_override = gun_metal_mat
		_arctic_sub.add_child(nac)

		var noz := MeshInstance3D.new()
		var nz_cyl := CylinderMesh.new()
		nz_cyl.top_radius = 0.28
		nz_cyl.bottom_radius = 0.28
		nz_cyl.height = 0.20
		noz.mesh = nz_cyl
		noz.position = Vector3(sx * 0.98, 0.42, -5.72)
		noz.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		noz.material_override = jet_glow_mat
		_arctic_sub.add_child(noz)

	# 4d) 両舷の大型円筒バラストタンク（サドルポッド）＋金帯＋前部魚雷ポッド!
	for sx : float in [-1.0, 1.0]:
		var saddle := MeshInstance3D.new()
		var sd_cap := CapsuleMesh.new()
		sd_cap.radius = 0.48
		sd_cap.height = 4.65
		sd_cap.radial_segments = 14
		saddle.mesh = sd_cap
		saddle.position = Vector3(sx * 1.44, 0.26, -1.15)
		saddle.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		saddle.scale = Vector3(0.96, 1.0, 0.84)
		saddle.material_override = pod_mat
		_arctic_sub.add_child(saddle)

		# サドルポッド外周を巻く金色の識別装甲帯（本編レピドの象徴的ゴールド帯!）
		var gband := MeshInstance3D.new()
		var gb_cyl := CylinderMesh.new()
		gb_cyl.top_radius = 0.50
		gb_cyl.bottom_radius = 0.50
		gb_cyl.height = 0.34
		gb_cyl.radial_segments = 14
		gband.mesh = gb_cyl
		gband.position = Vector3(sx * 1.44, 0.26, -1.05)
		gband.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		gband.scale = Vector3(0.97, 1.0, 0.85)
		gband.material_override = gold_band_mat
		_arctic_sub.add_child(gband)

		# 前部魚雷発射管ポッド（ミサイル甲板両脇）
		var fpod := MeshInstance3D.new()
		var fp_cap := CapsuleMesh.new()
		fp_cap.radius = 0.33
		fp_cap.height = 3.10
		fp_cap.radial_segments = 12
		fpod.mesh = fp_cap
		fpod.position = Vector3(sx * 1.08, 0.20, 2.75)
		fpod.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		fpod.scale = Vector3(0.95, 1.0, 0.82)
		fpod.material_override = pod_mat
		_arctic_sub.add_child(fpod)

	# 4e) 甲板上の立体装甲上部構造物（司令塔セイル・艦橋スリット・潜望鏡マスト・3D連装主砲塔・副砲塔・VLSハッチ!）
	var spine_main := MeshInstance3D.new()
	var sm_box := BoxMesh.new()
	sm_box.size = Vector3(2.12, 0.44, 4.55)
	spine_main.mesh = sm_box
	spine_main.position = Vector3(0.0, 1.04, -0.82)
	spine_main.material_override = deck_mat
	_arctic_sub.add_child(spine_main)

	var spine_fwd := MeshInstance3D.new()
	var sf_box := BoxMesh.new()
	sf_box.size = Vector3(1.62, 0.34, 2.95)
	spine_fwd.mesh = sf_box
	spine_fwd.position = Vector3(0.0, 0.96, 2.48)
	spine_fwd.material_override = deck_mat
	_arctic_sub.add_child(spine_fwd)

	# 潜水艦の顔：重装甲司令塔（コニングタワー／セイル）＋シアン艦橋バイザー＋潜望鏡＆レーダーマスト!
	var sail := MeshInstance3D.new()
	var sl_box := BoxMesh.new()
	sl_box.size = Vector3(1.36, 0.68, 1.62)
	sail.mesh = sl_box
	sail.position = Vector3(0.0, 1.48, -2.28)
	sail.material_override = turret_mat
	_arctic_sub.add_child(sail)

	var sail_cap := MeshInstance3D.new()
	var slc_box := BoxMesh.new()
	slc_box.size = Vector3(1.14, 0.24, 1.30)
	sail_cap.mesh = slc_box
	sail_cap.position = Vector3(0.0, 1.88, -2.35)
	sail_cap.material_override = deck_mat
	_arctic_sub.add_child(sail_cap)

	var visor := MeshInstance3D.new()
	var vs_box := BoxMesh.new()
	vs_box.size = Vector3(0.96, 0.14, 0.10)
	visor.mesh = vs_box
	visor.position = Vector3(0.0, 1.66, -1.45)
	visor.material_override = visor_cyan_mat
	_arctic_sub.add_child(visor)

	for mx_pair in [[-0.26, 0.85, -2.55], [0.22, 0.62, -2.15]]:
		var mast := MeshInstance3D.new()
		var mc := CylinderMesh.new()
		mc.top_radius = 0.055
		mc.bottom_radius = 0.075
		mc.height = float(mx_pair[1])
		mast.mesh = mc
		mast.position = Vector3(float(mx_pair[0]), 2.0 + float(mx_pair[1]) * 0.5, float(mx_pair[2]))
		mast.material_override = gun_metal_mat
		_arctic_sub.add_child(mast)

	# 3D連装主砲塔（本編 MainTurret 実位置 Z = -0.72 へ立体配置!）
	var main_turret := Node3D.new()
	main_turret.position = Vector3(0.0, 1.28, -0.72)
	_arctic_sub.add_child(main_turret)

	var mt_base := MeshInstance3D.new()
	var mtb_c := CylinderMesh.new()
	mtb_c.top_radius = 0.66
	mtb_c.bottom_radius = 0.72
	mtb_c.height = 0.30
	mt_base.mesh = mtb_c
	mt_base.position = Vector3(0.0, 0.12, 0.0)
	mt_base.material_override = gun_metal_mat
	main_turret.add_child(mt_base)

	var mt_head := MeshInstance3D.new()
	var mth_b := BoxMesh.new()
	mth_b.size = Vector3(1.12, 0.44, 1.38)
	mt_head.mesh = mth_b
	mt_head.position = Vector3(0.0, 0.42, -0.05)
	mt_head.material_override = turret_mat
	main_turret.add_child(mt_head)

	for bx : float in [-0.24, 0.24]:
		var barrel := MeshInstance3D.new()
		var br_c := CylinderMesh.new()
		br_c.top_radius = 0.095
		br_c.bottom_radius = 0.115
		br_c.height = 1.65
		barrel.mesh = br_c
		barrel.position = Vector3(bx, 0.44, 1.05)
		barrel.rotation_degrees = Vector3(86.0, 0.0, 0.0)
		barrel.material_override = gun_metal_mat
		main_turret.add_child(barrel)

	# 3D副砲塔（本編 SubTurret 実位置 Z = +1.50!）
	var sub_turret := Node3D.new()
	sub_turret.position = Vector3(0.0, 1.15, 1.50)
	_arctic_sub.add_child(sub_turret)

	var st_base := MeshInstance3D.new()
	var stb_c := CylinderMesh.new()
	stb_c.top_radius = 0.42
	stb_c.bottom_radius = 0.48
	stb_c.height = 0.28
	st_base.mesh = stb_c
	st_base.position = Vector3(0.0, 0.12, 0.0)
	st_base.material_override = dark_recess_mat
	sub_turret.add_child(st_base)

	var st_cup := MeshInstance3D.new()
	var stc_b := BoxMesh.new()
	stc_b.size = Vector3(0.62, 0.28, 0.72)
	st_cup.mesh = stc_b
	st_cup.position = Vector3(0.0, 0.34, 0.0)
	st_cup.material_override = turret_mat
	sub_turret.add_child(st_cup)

	var st_bar := MeshInstance3D.new()
	var stbar_c := CylinderMesh.new()
	stbar_c.top_radius = 0.075
	stbar_c.bottom_radius = 0.085
	stbar_c.height = 0.96
	st_bar.mesh = stbar_c
	st_bar.position = Vector3(0.0, 0.36, 0.62)
	st_bar.rotation_degrees = Vector3(88.0, 0.0, 0.0)
	st_bar.material_override = gun_metal_mat
	sub_turret.add_child(st_bar)

	# 垂直発射ミサイルサイロハッチ2基（本編 HatchFront / HatchRear 実位置 Z = +2.55, +3.16!）
	for hz : float in [2.55, 3.16]:
		var h_frame := MeshInstance3D.new()
		var hf_b := BoxMesh.new()
		hf_b.size = Vector3(1.16, 0.14, 0.50)
		h_frame.mesh = hf_b
		h_frame.position = Vector3(0.0, 1.15, hz)
		h_frame.material_override = dark_recess_mat
		_arctic_sub.add_child(h_frame)

		for sx : float in [-0.28, 0.28]:
			var cell := MeshInstance3D.new()
			var cl_b := BoxMesh.new()
			cl_b.size = Vector3(0.42, 0.08, 0.34)
			cell.mesh = cl_b
			cell.position = Vector3(sx, 1.22, hz)
			cell.material_override = crimson_silo_mat
			_arctic_sub.add_child(cell)

	# 4f) 完全ソリッド肉厚3D後退潜舵（ハイドロプレーン）＆艦尾多段安定翼＆垂直尾翼（板ポリ0枚!!）
	for sx : float in [-1.0, 1.0]:
		# 主潜舵翼（前部中央：Z=+1.75 付近から後方へ鋭く後退!）
		_add_solid_3d_wing(_arctic_sub, sx, Vector3(sx * 1.18, 0.38, 1.85), 1.42, 1.45, 0.42, 0.28, 0.12, -0.85, fin_mat)
		# 艦首下部スタビライザーフィン
		_add_solid_3d_wing(_arctic_sub, sx, Vector3(sx * 0.68, 0.16, 4.42), 0.62, 0.82, 0.26, 0.18, 0.08, -0.40, fin_mat)
		# 艦尾第1大型後退安定翼
		_add_solid_3d_wing(_arctic_sub, sx, Vector3(sx * 1.16, 0.40, -3.05), 1.32, 1.25, 0.36, 0.26, 0.11, -0.88, fin_mat)
		# 艦尾第2後退安定翼
		_add_solid_3d_wing(_arctic_sub, sx, Vector3(sx * 1.05, 0.44, -4.35), 1.02, 0.96, 0.28, 0.22, 0.09, -0.78, fin_mat)

	# 潜水艦シルエットを決定づける背面の装甲垂直尾翼（ラダーフィン!）
	var vfin := MeshInstance3D.new()
	vfin.mesh = _make_vertical_tail_fin_mesh(1.95, 0.85, 0.86, 0.24, 0.10, -0.58)
	vfin.position = Vector3(0.0, 1.18, -4.45)
	vfin.material_override = fin_mat
	_arctic_sub.add_child(vfin)

	# 水平巡航時の船体周囲泡リム（SubMarine_WatterEffect_strip4.png：海面高さ Y=0.14 へ設置）
	_arctic_sub_wake_mat = StandardMaterial3D.new()
	_arctic_sub_wake_mat.albedo_texture = _tex_lepido_water
	_arctic_sub_wake_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_arctic_sub_wake_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arctic_sub_wake_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_arctic_sub_wake_mat.uv1_scale = Vector3(0.25, 1.0, 1.0)
	_arctic_sub_wake_mat.albedo_color = Color(0.92, 0.98, 1.0, 0.0)
	_arctic_sub_wake = MeshInstance3D.new()
	var wp := PlaneMesh.new()
	wp.size = Vector2(5.15, 12.0)
	_arctic_sub_wake.mesh = wp
	_arctic_sub_wake.position = Vector3(0.0, 0.14, 0.0)
	_arctic_sub_wake.material_override = _arctic_sub_wake_mat
	_arctic_sub.add_child(_arctic_sub_wake)

## 肉厚のあるソリッド3D後退翼（6面完全閉合 ArrayMesh）を生成して追加（どの角度から見てもぺらっぺらにならない!）
static func _add_solid_3d_wing(parent : Node3D, side : float, root_pos : Vector3, span : float, root_chord : float, tip_chord : float, root_t : float, tip_t : float, sweep_z : float, mat : Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 := 0.0
	var x1 := side * span
	var rzf := root_chord * 0.5
	var rzb := -root_chord * 0.5
	var tzf := sweep_z + tip_chord * 0.5
	var tzb := sweep_z - tip_chord * 0.5
	var rt := root_t * 0.5
	var tt := tip_t * 0.5

	var rft := Vector3(x0,  rt, rzf)
	var rbt := Vector3(x0,  rt, rzb)
	var rfb := Vector3(x0, -rt, rzf)
	var rbb := Vector3(x0, -rt, rzb)
	var tft := Vector3(x1,  tt, tzf)
	var tbt := Vector3(x1,  tt, tzb)
	var tfb := Vector3(x1, -tt, tzf)
	var tbb := Vector3(x1, -tt, tzb)

	# 上面・下面・前縁・後縁・翼端・翼根の6面をすべて立体閉合!
	_st_quad(st, rft, tft, tbt, rbt) # Top
	_st_quad(st, rbb, tbb, tfb, rfb) # Bottom
	_st_quad(st, rfb, tfb, tft, rft) # Leading edge
	_st_quad(st, rbt, tbt, tbb, rbb) # Trailing edge
	_st_quad(st, tft, tfb, tbb, tbt) # Tip cap
	_st_quad(st, rbt, rbb, rfb, rft) # Root cap

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.position = root_pos
	mi.material_override = mat
	parent.add_child(mi)

## 潜水艦の垂直尾翼（立体テーパー背ビレ・ArrayMesh）を生成
static func _make_vertical_tail_fin_mesh(base_chord : float, top_chord : float, height : float, base_t : float, top_t : float, sweep_z : float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bzf := base_chord * 0.5
	var bzb := -base_chord * 0.5
	var tzf := sweep_z + top_chord * 0.5
	var tzb := sweep_z - top_chord * 0.5
	var bt := base_t * 0.5
	var tt := top_t * 0.5

	var bfl := Vector3(-bt, 0.0, bzf)
	var bfr := Vector3( bt, 0.0, bzf)
	var bbl := Vector3(-bt, 0.0, bzb)
	var bbr := Vector3( bt, 0.0, bzb)
	var tfl := Vector3(-tt, height, tzf)
	var tfr := Vector3( tt, height, tzf)
	var tbl := Vector3(-tt, height, tzb)
	var tbr := Vector3( tt, height, tzb)

	_st_quad(st, bfl, bbl, tbl, tfl) # Left face
	_st_quad(st, bbr, bfr, tfr, tbr) # Right face
	_st_quad(st, bfr, bfl, tfl, tfr) # Leading edge
	_st_quad(st, bbl, bbr, tbr, tbl) # Trailing edge
	_st_quad(st, tfl, tbl, tbr, tfr) # Top cap
	st.generate_normals()
	return st.commit()

static func _st_quad(st : SurfaceTool, a : Vector3, b : Vector3, c : Vector3, d : Vector3) -> void:
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
	st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(b)
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(c)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(c)
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(d)

static func _make_mat(tex : Texture2D, uv_scale : Vector3) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	mat.roughness = 1.0
	mat.metallic = 0.0
	mat.uv1_scale = uv_scale
	return mat

func set_style(s : int) -> void:
	style = s as Style
	if _env == null:
		return
	var show_foam := false
	match style:
		Style.SKY_TOWERS:
			show_foam = true
			_env.background_color = Color(0.38, 0.46, 0.66)
			_env.ambient_light_color = Color(0.76, 0.76, 0.88)
			_env.fog_light_color = Color(0.56, 0.54, 0.66)
			_sun.light_color = Color(1.0, 0.86, 0.76)
			_horizon_mat.albedo_color = Color(0.64, 0.56, 0.64)
			_ground_corridor_mat.albedo_texture = _tex_sky_ocean
			_ground_corridor_mat.albedo_color = Color.WHITE
			_ground_corridor_mat.uv1_scale = Vector3(5.0, 28.0, 1.0)
			_ground_outer_mat.albedo_texture = _tex_sky_ocean
			_ground_outer_mat.albedo_color = Color.WHITE
			_ground_outer_mat.uv1_scale = Vector3(12.0, 28.0, 1.0)
			_wall_mat_tall.albedo_texture = _tex_sky_tower
			_wall_mat_mid.albedo_texture = _tex_sky_tower
			_wall_mat_low.albedo_texture = _tex_sky_tower
			_hero_wall_mat.albedo_texture = _tex_sky_hero
			_roof_mat.albedo_texture = _tex_sky_roof
			_caisson_mat.albedo_texture = _tex_sky_roof
			_caisson_mat.albedo_color = Color(0.78, 0.82, 0.90)
			_truss_mat.albedo_color = Color(0.95, 0.97, 1.0)
		Style.CITY_INDUSTRIAL:
			_env.background_color = Color(0.13, 0.16, 0.21)
			_env.ambient_light_color = Color(0.66, 0.70, 0.78)
			_env.fog_light_color = Color(0.18, 0.22, 0.29)
			_sun.light_color = Color(0.98, 0.92, 0.84)
			_horizon_mat.albedo_color = Color(0.26, 0.30, 0.38)
			# 中央 48m 帯に uv1_scale.x = 1.0 を貼ることで、道路(X=-8.6..+8.6)と左右ビル(X=±11.6)が1pxも重ならない!
			_ground_corridor_mat.albedo_texture = _tex_city_ground
			_ground_corridor_mat.albedo_color = Color.WHITE
			_ground_corridor_mat.uv1_scale = Vector3(1.0, 16.0, 1.0)
			_ground_outer_mat.albedo_texture = _tex_city_roof
			_ground_outer_mat.albedo_color = Color(0.66, 0.70, 0.76)
			_ground_outer_mat.uv1_scale = Vector3(12.0, 28.0, 1.0)
			_wall_mat_tall.albedo_texture = _tex_city_tower
			_wall_mat_mid.albedo_texture = _tex_city_tower
			_wall_mat_low.albedo_texture = _tex_city_tower
			_hero_wall_mat.albedo_texture = _tex_sky_hero
			_roof_mat.albedo_texture = _tex_city_roof
			_caisson_mat.albedo_texture = _tex_city_roof
			_caisson_mat.albedo_color = Color(0.78, 0.80, 0.84)
			_truss_mat.albedo_color = Color(0.92, 0.90, 0.86)
		Style.FORTRESS_CRIMSON:
			_env.background_color = Color(0.15, 0.06, 0.09)
			_env.ambient_light_color = Color(0.78, 0.56, 0.60)
			_env.fog_light_color = Color(0.24, 0.09, 0.12)
			_sun.light_color = Color(1.0, 0.74, 0.66)
			_horizon_mat.albedo_color = Color(0.42, 0.15, 0.18)
			_ground_corridor_mat.albedo_texture = _tex_fort_ground
			_ground_corridor_mat.albedo_color = Color.WHITE
			_ground_corridor_mat.uv1_scale = Vector3(1.0, 16.0, 1.0)
			_ground_outer_mat.albedo_texture = _tex_fort_roof
			_ground_outer_mat.albedo_color = Color(0.72, 0.58, 0.62)
			_ground_outer_mat.uv1_scale = Vector3(12.0, 28.0, 1.0)
			_wall_mat_tall.albedo_texture = _tex_fort_tower
			_wall_mat_mid.albedo_texture = _tex_fort_tower
			_wall_mat_low.albedo_texture = _tex_fort_tower
			_hero_wall_mat.albedo_texture = _tex_sky_hero
			_roof_mat.albedo_texture = _tex_fort_roof
			_caisson_mat.albedo_texture = _tex_fort_roof
			_caisson_mat.albedo_color = Color(0.84, 0.64, 0.68)
			_truss_mat.albedo_color = Color(0.95, 0.76, 0.76)

	for f in _foam_rings:
		if is_instance_valid(f):
			f.visible = show_foam
	if is_instance_valid(_hero_foam):
		_hero_foam.visible = show_foam
	# SKY_TOWERS 時のみ荒廃・電波途絶・津波半壊ビル群を有効化（2面/4面は無傷ビルを維持!）
	var use_ruins := (style == Style.SKY_TOWERS)
	for n in _sky_intact_swaps:
		if is_instance_valid(n):
			n.visible = not use_ruins
	for n in _sky_ruin_nodes:
		if is_instance_valid(n):
			n.visible = use_ruins
	if _spire_wall_mat:
		_spire_wall_mat.albedo_texture = _tex_sky_spire if use_ruins else _tex_sky_hero
	_apply_rail_corridor_mode()

## 2面開幕専用：開放鉄道コリドー（架線門・電線・複々線・遠景の都市シルエット）の有効/無効を切替
func set_rail_corridor_mode(enabled : bool) -> void:
	_rail_corridor_mode = enabled
	_apply_rail_corridor_mode()

## 4面開幕専用：静寂の縦穴ダイブ（八角形排気シャフト3D）の有効/無効を切替
## transparent_exit = true のとき底部開口が完全透過になり、ハッチが開いた先から本物の Stage4 背景がそのまま見える!
func set_shaft_dive_mode(enabled : bool, transparent_exit : bool = false) -> void:
	_shaft_dive_mode = enabled
	_shaft_transparent_exit = enabled and transparent_exit
	if enabled:
		_breach_corridor_mode = false
		_rail_corridor_mode = false
		_arctic_breach_mode = false
	if _vp:
		_vp.transparent_bg = _shaft_transparent_exit or (not show_sky)
	if _env:
		_env.background_mode = Environment.BG_CLEAR_COLOR if _shaft_transparent_exit else Environment.BG_COLOR
	if is_instance_valid(_shaft_furnace):
		_shaft_furnace.visible = enabled and not _shaft_transparent_exit
	_apply_rail_corridor_mode()

## 4面縦穴ダイブ：底部ハッチの開き具合(0..1)と深さ(Y位置)を制御し、全シャフトリングをハッチより上へ厳密接続!
func set_shaft_hatch(open_01 : float, hatch_y : float = -24.0) -> void:
	var u := clampf(open_01, 0.0, 1.0)
	_shaft_hatch_y = hatch_y
	if is_instance_valid(_shaft_hatch_l):
		_shaft_hatch_l.position = Vector3(-5.5 - u * 11.5, hatch_y, 0.0)
	if is_instance_valid(_shaft_hatch_r):
		_shaft_hatch_r.position = Vector3(5.5 + u * 11.5, hatch_y, 0.0)
	if is_instance_valid(_shaft_hatch_rim):
		_shaft_hatch_rim.position = Vector3(0.0, hatch_y, 0.0)
	if is_instance_valid(_shaft_furnace):
		_shaft_furnace.position = Vector3(0.0, hatch_y - 12.0, 0.0)
	# 全12段の八角形シャフト壁をハッチの上面(hatch_y + 4.0)から上方向へ1つの剛体構造として厳密連結!
	# → ハッチを抜けた先に余計な壁が一切残らず、開口部が画面4辺の外へ抜けてそのまま4面ステージへ出る!
	for i in _shaft_rings.size():
		var r := _shaft_rings[i]
		if is_instance_valid(r):
			r.position.y = hatch_y + SHAFT_RING_SPACING * 0.5 + float(i) * SHAFT_RING_SPACING

## 4面中盤専用：疑似3D隔壁ブチ破りコリドーの有効/無効を切替
func set_breach_corridor_mode(enabled : bool) -> void:
	_breach_corridor_mode = enabled
	if enabled:
		_shaft_dive_mode = false
		_rail_corridor_mode = false
		_arctic_breach_mode = false
	else:
		_clear_breach_debris()
	_apply_rail_corridor_mode()

## EX面専用：氷海3D GREAT THING 風・巨大潜水艦急浮上モードの有効/無効を切替
func set_arctic_breach_mode(enabled : bool) -> void:
	_arctic_breach_mode = enabled
	if enabled:
		_shaft_dive_mode = false
		_breach_corridor_mode = false
		_rail_corridor_mode = false
	_apply_rail_corridor_mode()

## EX面：3D潜水艦レピド・コンパスの姿勢を更新（pitch_deg < 0 で艦首(+Z)が天へ跳ね上がる!）
func set_arctic_sub_pose(pos : Vector3, sub_pitch_deg : float, sub_roll_deg : float = 0.0, sub_scale : float = 1.0, vis : bool = true) -> void:
	if not is_instance_valid(_arctic_sub):
		return
	_arctic_sub.visible = vis
	_arctic_sub.position = pos
	_arctic_sub.rotation_degrees = Vector3(sub_pitch_deg, 0.0, sub_roll_deg)
	# 真上トップダウンで本編2D Lepido(137x321*1.15)と全長・全幅を1px誤差レベルで一致させる比率(0.94)
	_arctic_sub.scale = Vector3.ONE * (maxf(sub_scale, 0.05) * 0.94)

## EX面：海面下の巨大魚影＆双眸ソナーアイの濃さと位置を更新
func set_arctic_shadow(alpha : float, z_pos : float = 0.0) -> void:
	if not is_instance_valid(_arctic_shadow):
		return
	var a := clampf(alpha, 0.0, 1.0)
	_arctic_shadow.visible = a > 0.01
	_arctic_shadow.position = Vector3(0.0, 0.0, z_pos)
	if _arctic_shadow_mat:
		_arctic_shadow_mat.albedo_color.a = a * 0.72
	if _arctic_eye_mat:
		_arctic_eye_mat.albedo_color.a = a * 0.92

## EX面：周囲の3D流氷の割れ・押し退け進行度(0..1)を更新
func set_arctic_ice_crack(u : float) -> void:
	var k := clampf(u, 0.0, 1.0)
	var ease_k := 1.0 - pow(1.0 - k, 2.2)
	for f in _arctic_floes:
		var node : Node3D = f["node"]
		if not is_instance_valid(node):
			continue
		var base : Vector3 = f["base"]
		var push : Vector3 = f["push"]
		var inner : bool = bool(f["is_inner"])
		var heave := sin(minf(k * 1.45, 1.0) * PI) * (1.25 if inner else 0.45)
		node.position = base + push * ease_k + Vector3(0.0, heave, 0.0)
		var td : float = float(f["tilt_dir"])
		node.rotation_degrees = Vector3(
			heave * 12.0,
			float(f["base_yaw"]) + td * ease_k * 24.0,
			-td * (heave * 18.0 + ease_k * 8.0)
		)

## EX面：海面の沸騰泡リング(boil_01)と船体水面リム(wake_01)の濃さを更新
func set_arctic_breach_fx(boil_01 : float, wake_01 : float, boil_z : float = 0.0, boil_scale : float = 1.0) -> void:
	if is_instance_valid(_arctic_boil_ring) and _arctic_boil_mat:
		var b := clampf(boil_01, 0.0, 1.0)
		_arctic_boil_ring.visible = b > 0.01
		_arctic_boil_ring.position = Vector3(0.0, 0.09, boil_z)
		_arctic_boil_ring.scale = Vector3(boil_scale, 1.0, boil_scale)
		_arctic_boil_mat.albedo_color.a = b * 0.85
	if _arctic_sub_wake_mat:
		_arctic_sub_wake_mat.albedo_color.a = clampf(wake_01, 0.0, 1.0) * 0.88

## 3Dワールド座標を現在の2Dキャンバス（ワールド）座標へ正確投影（2D水柱・滝エフェクトを3D船体へ1px同期!）
func project_3d_to_world2d(world_pos : Vector3) -> Vector2:
	if _camera == null or _screen == null:
		return CameraView.visible_rect(self).get_center()
	var uv_px := _camera.unproject_position(world_pos)
	return _screen.global_position + Vector2(uv_px.x * _screen.scale.x, uv_px.y * _screen.scale.y)

## 3連隔壁シャッターをすべて無傷状態へリセット
func reset_breach_walls() -> void:
	_clear_breach_debris()
	for i in _breach_walls.size():
		var w : Dictionary = _breach_walls[i]
		w["shattered"] = false
		var dl : MeshInstance3D = w["door_l"]
		var dr : MeshInstance3D = w["door_r"]
		var br : Node3D = w["broken"]
		if is_instance_valid(dl):
			dl.visible = true
			dl.position = Vector3(-4.7, 5.3, 0.0)
		if is_instance_valid(dr):
			dr.visible = true
			dr.position = Vector3(4.7, 5.3, 0.0)
		if is_instance_valid(br):
			br.visible = false

## 指定番号(0..2)の隔壁シャッターの Z 位置と開閉率(0=完全閉鎖, 1=全開)を更新
func set_breach_wall(idx : int, z_pos : float, open_01 : float) -> void:
	if idx < 0 or idx >= _breach_walls.size():
		return
	var w : Dictionary = _breach_walls[idx]
	var root : Node3D = w["root"]
	if is_instance_valid(root):
		root.position.z = z_pos
	if bool(w["shattered"]):
		return
	var u := clampf(open_01, 0.0, 1.0)
	var dl : MeshInstance3D = w["door_l"]
	var dr : MeshInstance3D = w["door_r"]
	if is_instance_valid(dl):
		dl.position.x = -4.7 - u * 7.2
	if is_instance_valid(dr):
		dr.position.x = 4.7 + u * 7.2

## 指定番号(0..2)の閉じた隔壁シャッターを粉砕し、実3D鋼板＆灼熱破片をカメラ方向へ盛大に吹き飛ばす!!
func shatter_breach_wall(idx : int, final_wall : bool = false) -> void:
	if idx < 0 or idx >= _breach_walls.size():
		return
	var w : Dictionary = _breach_walls[idx]
	if bool(w["shattered"]):
		return
	w["shattered"] = true
	var dl : MeshInstance3D = w["door_l"]
	var dr : MeshInstance3D = w["door_r"]
	var br : Node3D = w["broken"]
	var root : Node3D = w["root"]
	if is_instance_valid(dl):
		dl.visible = false
	if is_instance_valid(dr):
		dr.visible = false
	if is_instance_valid(br):
		br.visible = true
	if not is_instance_valid(_breach_debris_root) or not is_instance_valid(root):
		return

	var base_z : float = root.position.z
	var count : int = 28 if final_wall else 22
	for k in count:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var is_ember := (k % 3 == 0)
		var is_hero_slab := (not is_ember and k < 8)
		if is_ember:
			bm.size = Vector3(randf_range(0.65, 1.55), randf_range(0.55, 1.35), randf_range(0.45, 0.95))
			mi.material_override = _debris_ember_mat
		elif is_hero_slab:
			# 警戒縞の付いた巨大な隔壁鋼板ブロックが画面手前へ豪快に吹っ飛ぶ!
			bm.size = Vector3(randf_range(2.6, 4.4), randf_range(2.2, 3.8), randf_range(0.75, 1.35))
			mi.material_override = _shutter_mat_r
		else:
			bm.size = Vector3(randf_range(1.4, 2.8), randf_range(1.2, 2.5), randf_range(0.55, 1.1))
			mi.material_override = _shutter_mat_r if (k % 2 == 0) else _debris_steel_mat
		mi.mesh = bm
		var side := -1.0 if (k % 2 == 0) else 1.0
		var ox := side * randf_range(0.5, 5.6)
		var oy := randf_range(1.4, 9.2)
		mi.position = Vector3(ox, oy, base_z + randf_range(-0.6, 0.8))
		mi.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		_breach_debris_root.add_child(mi)

		# 破片が視界内でしっかり視認できる速度で外側＆カメラ方向(+Z)へ豪快に回転飛散!
		var burst_speed := 1.18 if final_wall else 1.0
		var vz := randf_range(9.5, 17.5) if is_hero_slab else randf_range(15.0, 29.0)
		_breach_debris.append({
			"node": mi,
			"vel": Vector3(
				side * randf_range(3.8, 12.5) * burst_speed,
				randf_range(-0.5, 8.8) * burst_speed,
				vz * burst_speed
			),
			"rot": Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0)),
			"life": 1.6,
		})

func _clear_breach_debris() -> void:
	for d in _breach_debris:
		var n : Node3D = d["node"]
		if is_instance_valid(n):
			n.queue_free()
	_breach_debris.clear()

func _apply_rail_corridor_mode() -> void:
	if _env == null:
		return
	var shaft_on := _shaft_dive_mode
	var breach_on := _breach_corridor_mode and not shaft_on
	var arctic_on := _arctic_breach_mode and not shaft_on and not breach_on
	var rail_on := _rail_corridor_mode and (style == Style.CITY_INDUSTRIAL) and not shaft_on and not breach_on and not arctic_on
	var normal_city := not rail_on and not shaft_on and not breach_on and not arctic_on

	for bay in _bays:
		if is_instance_valid(bay):
			bay.visible = normal_city
	for g in _rail_gantries:
		if is_instance_valid(g):
			g.visible = rail_on
	if is_instance_valid(_shaft_root):
		_shaft_root.visible = shaft_on
	if is_instance_valid(_breach_root):
		_breach_root.visible = breach_on
	if is_instance_valid(_arctic_root):
		_arctic_root.visible = arctic_on

	# 縦穴ダイブ時は通常の平面地面・水平線リングを隠し、深淵の八角形シャフトだけを描画！
	if is_instance_valid(_ground_corridor_mesh):
		_ground_corridor_mesh.visible = not shaft_on
	if is_instance_valid(_ground_outer_l):
		_ground_outer_l.visible = not shaft_on and not breach_on
	if is_instance_valid(_ground_outer_r):
		_ground_outer_r.visible = not shaft_on and not breach_on

	if not shaft_on and _env:
		_env.background_mode = Environment.BG_COLOR
		if _vp:
			_vp.transparent_bg = not show_sky

	if arctic_on:
		# EX面氷海（Stage_Base_strip3.png 水色 RGB 40,84,88 へ完全一致させた北極海3D＋氷山オーロラ地平線!）
		_env.background_color = Color(0.06, 0.14, 0.19)
		_env.ambient_light_color = Color(0.84, 0.92, 0.94)
		_env.fog_light_color = Color(0.14, 0.30, 0.34)
		_env.fog_depth_begin = 38.0
		_env.fog_depth_end = 138.0
		_sun.light_color = Color(0.92, 0.98, 1.0)
		_ground_corridor_mat.albedo_texture = _tex_arctic_water
		_ground_corridor_mat.albedo_color = Color.WHITE
		_ground_corridor_mat.uv1_scale = Vector3(5.0, 26.0, 1.0)
		_ground_corridor_mat.uv1_offset.x = 0.0
		_ground_outer_mat.albedo_texture = _tex_arctic_water
		_ground_outer_mat.albedo_color = Color.WHITE
		_ground_outer_mat.uv1_scale = Vector3(12.0, 26.0, 1.0)
		_ground_outer_mat.uv1_offset.x = 0.0
		if _horizon_mat:
			_horizon_mat.albedo_texture = _tex_arctic_horizon
			_horizon_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			_horizon_mat.albedo_color = Color.WHITE
			_horizon_mat.uv1_scale = Vector3(4.0, 1.0, 1.0)
		if _horizon_ring:
			_horizon_ring.position = Vector3(0.0, 13.0, 0.0)
			_horizon_ring.scale = Vector3(1.0, 1.05, 1.0)
		return

	if shaft_on:
		_env.background_mode = Environment.BG_CLEAR_COLOR if _shaft_transparent_exit else Environment.BG_COLOR
		_env.background_color = Color(0.0, 0.0, 0.0, 0.0) if _shaft_transparent_exit else Color(0.03, 0.02, 0.05)
		_env.ambient_light_color = Color(0.72, 0.60, 0.68)
		_env.fog_light_color = Color(0.05, 0.03, 0.06)
		_env.fog_depth_begin = 22.0
		_env.fog_depth_end = 82.0
		_sun.light_color = Color(1.0, 0.78, 0.68)
		if is_instance_valid(_shaft_furnace):
			_shaft_furnace.visible = not _shaft_transparent_exit
		if _horizon_ring:
			_horizon_ring.visible = false
		return

	if breach_on:
		_env.background_color = Color(0.09, 0.03, 0.05)
		_env.ambient_light_color = Color(0.84, 0.62, 0.64)
		_env.fog_light_color = Color(0.20, 0.06, 0.08)
		_env.fog_depth_begin = 26.0
		_env.fog_depth_end = 104.0
		_sun.light_color = Color(1.0, 0.78, 0.68)
		_ground_corridor_mat.albedo_texture = _tex_fort_ground
		_ground_corridor_mat.albedo_color = Color.WHITE
		_ground_corridor_mat.uv1_scale = Vector3(1.0, 16.0, 1.0)
		_ground_corridor_mat.uv1_offset.x = 0.0
		if _horizon_mat:
			_horizon_mat.albedo_texture = null
			_horizon_mat.albedo_color = Color(0.32, 0.09, 0.11)
		return

	if rail_on:
		# 2面開幕＆列車接近：本編「Loop this at the end.png」(240x90 -> 24m x 9m) を1:1比率で全面シームレス敷設!
		_env.background_color = Color(0.18, 0.21, 0.28)
		_env.ambient_light_color = Color(0.84, 0.82, 0.84)
		_env.fog_light_color = Color(0.32, 0.33, 0.40)
		_env.fog_depth_begin = 32.0
		_env.fog_depth_end = 128.0
		_sun.light_color = Color(1.0, 0.92, 0.82)
		_ground_corridor_mat.albedo_texture = _tex_rail_ground
		_ground_corridor_mat.albedo_color = Color.WHITE
		_ground_corridor_mat.uv1_scale = Vector3(2.0, 260.0 / 9.0, 1.0) # 48m幅に2枚=1枚24m、260m奥行に9m単位
		_ground_corridor_mat.uv1_offset.x = 0.5 # 中央1枚が厳密に X=-12..+12 へ収まる!
		_ground_outer_mat.albedo_texture = _tex_rail_ground
		_ground_outer_mat.albedo_color = Color(0.92, 0.90, 0.88)
		_ground_outer_mat.uv1_scale = Vector3(110.0 / 24.0, 260.0 / 9.0, 1.0)
		_ground_outer_mat.uv1_offset.x = 0.5
		if _horizon_mat:
			_horizon_mat.albedo_texture = _tex_city_skyline
			_horizon_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			_horizon_mat.albedo_color = Color.WHITE
			_horizon_mat.uv1_scale = Vector3(6.5, 1.0, 1.0)
		if _horizon_ring:
			_horizon_ring.position = Vector3(0.0, 14.5, 0.0)
			_horizon_ring.scale = Vector3(1.0, 1.15, 1.0)
	else:
		if _ground_corridor_mat:
			_ground_corridor_mat.uv1_offset.x = 0.0
		if _ground_outer_mat:
			_ground_outer_mat.uv1_offset.x = 0.0
		if _horizon_mat:
			_horizon_mat.albedo_texture = null
			_horizon_mat.uv1_scale = Vector3.ONE
		if _horizon_ring:
			_horizon_ring.position = Vector3(0.0, 15.0, 0.0)
			_horizon_ring.scale = Vector3.ONE

func set_camera_pose(new_pitch_deg : float, new_roll_deg : float = 0.0) -> void:
	set_camera_orbit(0.0, new_pitch_deg, new_roll_deg, 27.5, 0.0)

func set_camera_orbit(az_deg : float, el_deg : float, r_deg : float = 0.0, radius : float = 20.5, piv_y : float = 0.0) -> void:
	azimuth_deg = az_deg
	pitch_deg = clampf(el_deg, 10.0, 90.0)
	roll_deg = r_deg
	orbit_radius = maxf(radius, 8.0)
	pivot_height = piv_y
	_update_camera()

func set_hero_tower(enabled : bool, z_pos : float = 0.0) -> void:
	_hero_z = z_pos
	if _hero_tower == null:
		return
	_hero_tower.visible = enabled
	_hero_tower.position = Vector3(0.0, 0.0, z_pos)
	_update_bridge_clearances()

## 3面開幕の津波グラデーション列を決定論的に初期化（左=+Z無傷 → 中央=電波途絶 → 右=-Z津波半壊!）
## ラップアラウンドによる順序逆転を防ぎ、右へ進むほど荒廃・半壊が増える配置を厳密保証する!
func reset_tsunami_skyline(start_z : float = 34.0) -> void:
	_tsunami_sequence_active = true
	for i in _bays.size():
		if is_instance_valid(_bays[i]):
			_bays[i].position.z = start_z - float(i) * BAY_SPACING
	_update_bridge_clearances()

func clear_tsunami_skyline_lock() -> void:
	_tsunami_sequence_active = false

## 2面ボス接近パース用の3D装甲特急を表示＆線路座標(Z)へ配置
func set_approach_train(enabled : bool, z_pos : float = -60.0) -> void:
	if _approach_train == null:
		return
	_approach_train.visible = enabled
	_approach_train.position = Vector3(0.0, 0.0, z_pos)

## フォグ距離と大気カラーを直接制御（ブラックスワン戦の上空→雲中→海上降下用）
func set_atmosphere(bg_col : Color, fog_col : Color, horizon_col : Color, fog_begin : float, fog_end : float) -> void:
	if _env == null:
		return
	_env.background_color = bg_col
	_env.fog_light_color = fog_col
	_env.fog_depth_begin = fog_begin
	_env.fog_depth_end = fog_end
	if _horizon_mat:
		_horizon_mat.albedo_color = horizon_col

func set_altitude_haze(u : float) -> void:
	if _env == null:
		return
	var k := clampf(u, 0.0, 1.0)
	if style == Style.SKY_TOWERS:
		var base_fog := Color(0.56, 0.54, 0.66)
		var high_sky := Color(0.45, 0.53, 0.69)
		_env.fog_light_color = base_fog.lerp(high_sky, k)
		_env.background_color = Color(0.38, 0.46, 0.66).lerp(high_sky, k)

func set_show_sky(enabled : bool) -> void:
	show_sky = enabled
	if _vp:
		_vp.transparent_bg = not enabled
	if _horizon_ring:
		_horizon_ring.visible = enabled

func get_projected_forward_angle() -> float:
	if _camera == null:
		return -PI * 0.5
	var p0 := Vector3(0.0, pivot_height, 0.0)
	var p1 := Vector3(0.0, pivot_height, -10.0)
	var s0 := _camera.unproject_position(p0)
	var s1 := _camera.unproject_position(p1)
	var d := s1 - s0
	if d.length_squared() < 0.001:
		return -PI * 0.5
	return d.angle()

## 巨大ランドマークビル表示中は、中心(X=0)を跨ぐトラス橋がビル本体へめり込まないよう自動退避！
func _update_bridge_clearances() -> void:
	var hero_on := is_instance_valid(_hero_tower) and _hero_tower.visible
	for i in _bays.size():
		var br := _bay_bridges[i]
		if br == null or not is_instance_valid(br):
			continue
		if not hero_on:
			br.visible = true
		else:
			br.visible = absf(_bays[i].position.z - _hero_z) > 9.5

func _process(delta : float) -> void:
	if _vp == null or _screen == null:
		return
	var active := visible and intensity > 0.01
	_screen.visible = active
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if not active:
		return

	_screen.modulate.a = clampf(intensity, 0.0, 1.0)
	_sync_screen_sprite()

	var target_sway := 0.0
	if auto_sway:
		var view := CameraView.visible_rect(self)
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if is_instance_valid(player) and view.size.x > 1.0:
			target_sway = clampf((player.global_position.x - view.get_center().x) / (view.size.x * 0.5), -1.0, 1.0)
	_sway_x = lerpf(_sway_x, target_sway, clampf(delta * 5.0, 0.0, 1.0))

	# 地表UVと全建築区画を +Z 方向へ完全同期スクロール
	var step := scroll_speed * delta
	if absf(step) > 0.0001:
		if _ground_corridor_mat:
			var uv_c := _ground_corridor_mat.uv1_scale.y / 260.0
			_ground_corridor_mat.uv1_offset.y = fposmod(_ground_corridor_mat.uv1_offset.y - step * uv_c, 1.0)
		if _ground_outer_mat:
			var uv_o := _ground_outer_mat.uv1_scale.y / 260.0
			_ground_outer_mat.uv1_offset.y = fposmod(_ground_outer_mat.uv1_offset.y - step * uv_o, 1.0)

	var total_span := float(BAY_COUNT) * BAY_SPACING
	var wrap_max := total_span * 0.5
	for bay in _bays:
		bay.position.z += step
		if not _tsunami_sequence_active and bay.position.z > wrap_max:
			bay.position.z -= total_span
	if _rail_corridor_mode:
		var rail_span := float(RAIL_GANTRY_COUNT) * RAIL_GANTRY_SPACING
		var rail_max := rail_span * 0.5
		for g in _rail_gantries:
			g.position.z += step
			if g.position.z > rail_max:
				g.position.z -= rail_span
	if _shaft_dive_mode:
		# 単体プレビュー(CinemaLab)時のみ、開口部の奥に見える4面実背景(Industy/BG.png)も下へスクロールさせる!
		if not _shaft_transparent_exit and _furnace_mat and _tex_stage4_bg:
			_furnace_mat.uv1_offset.y = fposmod(_furnace_mat.uv1_offset.y - delta * 0.022, 1.0)
	if _breach_corridor_mode:
		var b_span := float(BREACH_BAY_COUNT) * BREACH_BAY_SPACING
		var b_max := b_span * 0.5
		for bb in _breach_bays:
			bb.position.z += step
			if bb.position.z > b_max:
				bb.position.z -= b_span
		if not _breach_debris.is_empty():
			var alive : Array[Dictionary] = []
			for d in _breach_debris:
				d["life"] = float(d["life"]) - delta
				var n : Node3D = d["node"]
				if float(d["life"]) <= 0.0 or not is_instance_valid(n):
					if is_instance_valid(n):
						n.queue_free()
					continue
				var v : Vector3 = d["vel"]
				v.y -= 14.0 * delta
				d["vel"] = v
				n.position += v * delta
				var rv : Vector3 = d["rot"]
				n.rotation += rv * delta
				alive.append(d)
			_breach_debris = alive
	_update_bridge_clearances()

	_update_camera()

func _update_camera() -> void:
	if _camera == null:
		return
	var el_deg := clampf(pitch_deg, 10.0, 89.6)
	var az_wrapped := absf(wrapf(azimuth_deg, -180.0, 180.0))
	if el_deg >= 84.0 and az_wrapped < 1.0:
		# 真上トップダウン専用：up を -Z に厳密固定し、自機横移動スウェイでも道路・建物が一切斜め回転しない！
		var sx := _sway_x if auto_sway else 0.0
		var target := Vector3(sx * 1.4, pivot_height, 0.0)
		var cam_pos := Vector3(sx * 4.2, orbit_radius, 0.05)
		_camera.position = cam_pos
		_camera.look_at(target, Vector3(0.0, 0.0, -1.0))
		if absf(roll_deg) > 0.01:
			_camera.rotate_object_local(Vector3.FORWARD, deg_to_rad(roll_deg))
		if _horizon_ring:
			_horizon_ring.visible = false
		return

	var el := deg_to_rad(el_deg)
	var az := deg_to_rad(azimuth_deg)
	var horiz := cos(el) * orbit_radius
	var pivot := Vector3(0.0, pivot_height, 0.0)
	var cam_pos := pivot + Vector3(sin(az) * horiz, sin(el) * orbit_radius, cos(az) * horiz)

	_camera.position = cam_pos
	_camera.look_at(pivot, Vector3.UP)
	if absf(roll_deg) > 0.01:
		_camera.rotate_object_local(Vector3.FORWARD, deg_to_rad(roll_deg))
	if _horizon_ring:
		_horizon_ring.visible = show_sky and el_deg < 76.0

func _sync_screen_sprite() -> void:
	if _screen == null:
		return
	var view := CameraView.visible_rect(self)
	if view.size.x <= 1.0 or view.size.y <= 1.0:
		return
	# カメラシェイクや横スウェイ時にも画面端に1pxも隙間が出ないよう24pxオーバースキャン
	var padded := view.grow(24.0)
	_screen.global_position = padded.position
	_screen.scale = Vector2(padded.size.x / float(VIEW_RES.x), padded.size.y / float(VIEW_RES.y))
