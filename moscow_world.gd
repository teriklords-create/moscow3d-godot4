extends Node3D

var checkpoint_mesh: MeshInstance3D
var current_target := Vector3(190, 0.2, 140)
var current_target_name := "Кремль и Красная площадь"
var current_pay := 5500

const LANDMARKS = [
	{"name": "МГУ • Воробьёвы горы", "pos": Vector3(-220, 0.2, -260), "pay": 4200},
	{"name": "Кремль и Красная площадь", "pos": Vector3(190, 0.2, 140), "pay": 5500},
	{"name": "Москва-Сити (Пресня)", "pos": Vector3(-280, 0.2, 180), "pay": 6800},
	{"name": "Останкинская телебашня", "pos": Vector3(240, 0.2, -320), "pay": 8500},
]

func _ready() -> void:
	_build_ground_and_roads()
	_build_landmarks()
	_build_buildings_and_trees()
	_build_checkpoint()

func _make_noise_mat(col: Color, rough := 0.85, metal := 0.0, freq := 0.05, uv_scale := 40.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	var noise := FastNoiseLite.new()
	noise.frequency = freq
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	m.albedo_texture = tex
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	return m

func _make_mat(col: Color, rough := 0.8, metal := 0.0, emit := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 1.6
	return m

func _add_box(pos: Vector3, sz: Vector3, mat: Material, with_collision := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = sz
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	if with_collision:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = sz
		cs.shape = shape
		sb.position = pos
		sb.add_child(cs)
		add_child(sb)
	return mi

func _add_cyl(pos: Vector3, top_r: float, bot_r: float, h: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = top_r
	cyl.bottom_radius = bot_r
	cyl.height = h
	cyl.radial_segments = 14
	mi.mesh = cyl
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi

func _build_ground_and_roads() -> void:
	var snow_mat := _make_noise_mat(Color(0.86, 0.91, 0.96), 0.92, 0.0, 0.04, 60.0)
	_add_box(Vector3(0, -0.5, 0), Vector3(1200, 1.0, 1200), snow_mat, true)

	var river_mat := _make_noise_mat(Color(0.18, 0.34, 0.52), 0.25, 0.25, 0.03, 30.0)
	_add_box(Vector3(0, 0.02, 85), Vector3(1200, 0.04, 54), river_mat, false)

	var road_mat := _make_noise_mat(Color(0.22, 0.24, 0.28), 0.88, 0.0, 0.12, 80.0)
	var line_mat := _make_mat(Color(0.95, 0.95, 0.95), 0.5)
	var roads = [
		[Vector3(0, 0.04, 0), Vector3(18, 0.06, 960)],
		[Vector3(0, 0.04, 0), Vector3(960, 0.06, 18)],
		[Vector3(-240, 0.04, 0), Vector3(16, 0.06, 920)],
		[Vector3(220, 0.04, 0), Vector3(16, 0.06, 920)],
		[Vector3(0, 0.04, -260), Vector3(920, 0.06, 16)],
		[Vector3(0, 0.04, 180), Vector3(920, 0.06, 16)],
		[Vector3(0, 0.04, -460), Vector3(940, 0.06, 20)],
		[Vector3(0, 0.04, 460), Vector3(940, 0.06, 20)],
		[Vector3(-460, 0.04, 0), Vector3(20, 0.06, 940)],
		[Vector3(460, 0.04, 0), Vector3(20, 0.06, 940)],
	]
	for r in roads:
		_add_box(r[0], r[1], road_mat, false)
		var is_z: bool = r[1].z > r[1].x
		var l_sz := Vector3(0.32, 0.07, r[1].z * 0.96) if is_z else Vector3(r[1].x * 0.96, 0.07, 0.32)
		_add_box(r[0] + Vector3(0, 0.01, 0), l_sz, line_mat, false)

func _build_landmarks() -> void:
	_add_box(Vector3(-18, 2.75, 14), Vector3(16, 5.5, 14), _make_noise_mat(Color(0.35, 0.42, 0.52), 0.85, 0.0, 0.08, 6.0), true)
	_add_box(Vector3(-18, 6.2, 14), Vector3(12, 1.2, 0.4), _make_mat(Color(0.32, 0.81, 0.40), 0.3, 0.0, true), false)

	var brick := _make_noise_mat(Color(0.65, 0.18, 0.18), 0.85, 0.0, 0.15, 12.0)
	var green_roof := _make_mat(Color(0.17, 0.54, 0.24))
	var ruby := _make_mat(Color(1.0, 0.15, 0.15), 0.2, 0.0, true)
	_add_box(Vector3(190, 4.5, 120), Vector3(64, 9, 46), brick, true)
	_add_box(Vector3(190, 14, 146), Vector3(10, 28, 10), brick, true)
	_add_cyl(Vector3(190, 35, 146), 0.5, 5.2, 14, green_roof)
	_add_box(Vector3(190, 43.5, 146), Vector3(2.8, 2.8, 2.8), ruby, false)

	var glass1 := _make_mat(Color(0.12, 0.52, 0.88), 0.12, 0.85)
	var glass2 := _make_mat(Color(0.25, 0.80, 0.88), 0.12, 0.85)
	_add_box(Vector3(-295, 57, 165), Vector3(16, 114, 16), glass1, true)
	_add_box(Vector3(-270, 47, 155), Vector3(14, 94, 14), glass2, true)
	_add_box(Vector3(-315, 52, 195), Vector3(15, 104, 15), glass2, true)
	_add_box(Vector3(-265, 41, 195), Vector3(14, 82, 14), glass1, true)

	var stone := _make_noise_mat(Color(0.88, 0.90, 0.92), 0.8, 0.0, 0.08, 10.0)
	var gold := _make_mat(Color(1.0, 0.83, 0.23), 0.22, 0.8)
	_add_box(Vector3(-220, 12, -285), Vector3(58, 24, 30), stone, true)
	_add_box(Vector3(-220, 31, -285), Vector3(22, 62, 22), stone, true)
	_add_cyl(Vector3(-220, 74, -285), 0.2, 4.0, 24, gold)

	_add_cyl(Vector3(240, 65, -345), 3.2, 11.0, 130, stone)
	_add_cyl(Vector3(240, 155, -345), 0.4, 2.0, 52, ruby)

func _build_buildings_and_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var bld_mats = [
		_make_noise_mat(Color(0.36, 0.40, 0.48), 0.85, 0.0, 0.1, 8.0),
		_make_noise_mat(Color(0.46, 0.50, 0.58), 0.85, 0.0, 0.1, 8.0),
		_make_noise_mat(Color(0.54, 0.57, 0.62), 0.85, 0.0, 0.1, 8.0),
	]
	var tree_mat := _make_mat(Color(0.11, 0.28, 0.20))

	for i in range(60):
		var bx := rng.randf_range(-420.0, 420.0)
		var bz := rng.randf_range(-420.0, 420.0)
		if abs(bx) < 32 or abs(bz) < 32 or abs(bx + 240) < 28 or abs(bx - 220) < 28:
			continue
		if abs(bz + 260) < 30 or abs(bz - 180) < 30 or abs(bz - 85) < 42:
			continue
		var h := rng.randf_range(18.0, 45.0)
		_add_box(Vector3(bx, h * 0.5, bz), Vector3(rng.randf_range(16, 28), h, rng.randf_range(16, 28)), bld_mats[i % 3], true)

	for i in range(70):
		var tx := rng.randf_range(-430.0, 430.0)
		var tz := rng.randf_range(-430.0, 430.0)
		if abs(tx) < 18 or abs(tz) < 18 or abs(tz - 85) < 35:
			continue
		_add_cyl(Vector3(tx, 3.8, tz), 0.2, 2.5, 7.6, tree_mat)

func _build_checkpoint() -> void:
	checkpoint_mesh = _add_cyl(current_target + Vector3(0, 18, 0), 5.0, 5.0, 36.0, _make_mat(Color(0.32, 0.85, 0.42, 0.35), 0.2, 0.0, true))
	var m: StandardMaterial3D = checkpoint_mesh.material_override
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

func pick_next_order() -> void:
	var lm = LANDMARKS[randi() % LANDMARKS.size()]
	current_target = lm["pos"]
	current_target_name = lm["name"]
	current_pay = lm["pay"]
	if checkpoint_mesh:
		checkpoint_mesh.position = current_target + Vector3(0, 18, 0)
