class_name Board3D
extends Node3D

signal board_clicked(hit_type: String, point: int)

const POINT_PITCH := 1.06
const BAR_HALF := 0.5
const PLAY_HALF_Z := 5.1
const TRAY_X := 7.98
const CHECKER_RADIUS := 0.43
const CHECKER_THICKNESS := 0.22

# Warm cream minimalist palette matching the web version
const COL_BG := Color(0.955, 0.953, 0.945)
const COL_FRAME := Color(0.95, 0.945, 0.93)
const COL_FLOOR := Color(0.91, 0.902, 0.882)
const COL_HOME_FLOOR := Color(0.95, 0.895, 0.90)
const COL_BAR := Color(0.865, 0.86, 0.848)
const COL_TRAY := Color(0.88, 0.875, 0.86)
const COL_POINT_TEAL := Color(0.46, 0.74, 0.71)
const COL_POINT_AMBER := Color(0.94, 0.86, 0.56)
const COL_CORAL := Color(0.955, 0.28, 0.42)
const COL_CORAL_INNER := Color(0.985, 0.47, 0.56)
const COL_NAVY := Color(0.16, 0.24, 0.39)
const COL_NAVY_INNER := Color(0.26, 0.36, 0.54)
const COL_SELECT := Color(0.145, 0.388, 0.922)
const COL_DEST := Color(0.145, 0.388, 0.922)
const COL_HINT := Color(0.545, 0.361, 0.965)
const COL_CHEVRON := Color(0.56, 0.60, 0.67)
const COL_PATH_CORAL := Color(0.95, 0.48, 0.55)

var camera: Camera3D
var _board_group: Node3D
var _checkers_group: Node3D
var _highlights_group: Node3D
var _hint_group: Node3D
var _home_highlight_group: Node3D
var _movement_path_group: Node3D
var _movement_curve: Curve3D
var _movement_chevrons: Array[Node3D] = []
var _movement_end_arrow: Node3D
var _dice_group: Node3D

var _player_checkers: Array[Node3D] = []
var _ai_checkers: Array[Node3D] = []
var _dice_nodes: Array[Node3D] = []
var _dice_body_mats: Array[StandardMaterial3D] = []
var _dice_pip_mats: Array[StandardMaterial3D] = []
var _dice_ready_rings: Array[MeshInstance3D] = []

var _source_highlights: Dictionary = {}
var _dest_highlights: Dictionary = {}
var _selected_ring: MeshInstance3D
var _hover_ring: MeshInstance3D
var _bearoff_highlight: MeshInstance3D
var _hint_rings: Array[MeshInstance3D] = []
var _hint_beads: Array[MeshInstance3D] = []
var _hint_start := Vector3.ZERO
var _hint_control := Vector3.ZERO
var _hint_end := Vector3.ZERO
var _hint_active := false

var _active_anims: Array[Dictionary] = []
var _die_anims: Array = [null, null]

var _time := 0.0
var _title_mode := true
var _dice_roll_ready := false
var _show_assist := true
var _selected_point: int = -999
var _movable_sources: Dictionary = {}
var _current_board: Dictionary = {}
var _home_highlight_visible := false
var _movement_path_visible := false

var _base_cam_pos := Vector3(0.55, 24.4, 8.1)
var _base_cam_target := Vector3(0.55, 0.0, -0.25)
var _is_mobile := false

var _checker_mesh_cache: ArrayMesh = null


func _ready() -> void:
	_is_mobile = GameUI._detect_mobile()
	_setup_environment_and_lights()
	_setup_camera()

	_board_group = Node3D.new()
	_checkers_group = Node3D.new()
	_highlights_group = Node3D.new()
	_hint_group = Node3D.new()
	_home_highlight_group = Node3D.new()
	_movement_path_group = Node3D.new()
	_dice_group = Node3D.new()

	add_child(_board_group)
	_board_group.add_child(_checkers_group)
	_board_group.add_child(_highlights_group)
	_board_group.add_child(_hint_group)
	_board_group.add_child(_home_highlight_group)
	_board_group.add_child(_movement_path_group)
	_board_group.add_child(_dice_group)

	_checker_mesh_cache = _build_lathe_checker_mesh()

	_build_board_geometry()
	_build_checkers_pool()
	_build_dice()
	_build_highlights()
	_build_home_board_highlight()
	_build_movement_path()


func _setup_environment_and_lights() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = COL_BG
	# Restore exact previous lighting setup so only the color hue changes
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.86, 0.98)
	env.ambient_light_energy = 0.13
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.88
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.99, 0.98)
	key.light_energy = 0.27
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 36.0
	key.directional_shadow_fade_start = 1.0
	key.shadow_bias = 0.016
	key.shadow_normal_bias = 0.05
	key.shadow_opacity = 0.44
	key.shadow_blur = 2.6
	key.position = Vector3(7.0, 16.0, 9.5)
	key.look_at_from_position(key.position, Vector3.ZERO, Vector3.UP)
	add_child(key)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.88, 0.94, 1.0)
	fill.light_energy = 0.015
	fill.shadow_enabled = false
	fill.position = Vector3(-9.0, 10.0, -7.0)
	fill.look_at_from_position(fill.position, Vector3.ZERO, Vector3.UP)
	add_child(fill)


func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 38.0
	camera.near = 0.5
	camera.far = 200.0
	camera.position = _get_framed_cam_pos()
	add_child(camera)
	camera.look_at(_base_cam_target, Vector3.UP)


func _get_framed_cam_pos() -> Vector3:
	var vp := get_viewport()
	if vp == null:
		return _base_cam_pos
	var vp_size := vp.get_visible_rect().size
	if vp_size.y <= 0.0:
		return _base_cam_pos
	var aspect := vp_size.x / vp_size.y
	# Keep the entire board + bear-off tray framed on narrower / portrait viewports
	var ref_aspect := 1.55
	var zoom := maxf(1.0, ref_aspect / maxf(aspect, 0.25))
	return _base_cam_target + (_base_cam_pos - _base_cam_target) * zoom


static func get_point_x(point: int) -> float:
	if point >= 13 and point <= 18:
		var col := point - 13
		return -BAR_HALF - (5.5 - col) * POINT_PITCH
	if point >= 19 and point <= 24:
		var col := point - 19
		return BAR_HALF + (col + 0.5) * POINT_PITCH
	if point >= 7 and point <= 12:
		var col := 12 - point
		return -BAR_HALF - (5.5 - col) * POINT_PITCH
	var col := 6 - point
	return BAR_HALF + (col + 0.5) * POINT_PITCH


static func is_top_point(point: int) -> bool:
	return point >= 13 and point <= 24


func _get_checker_slot(point: int, stack_index: int) -> Dictionary:
	var x := get_point_x(point)
	var top := is_top_point(point)
	var layer := stack_index / 5
	var pos_in_layer := stack_index % 5
	var dir := 1.0 if top else -1.0
	var base_z := (-PLAY_HALF_Z + 0.52) if top else (PLAY_HALF_Z - 0.52)
	var z := base_z + dir * (float(pos_in_layer) * 0.84 + float(layer) * 0.14)
	var y := 0.06 + CHECKER_THICKNESS * 0.5 + float(layer) * (CHECKER_THICKNESS + 0.015)
	return {"pos": Vector3(x, y, z), "rot": Vector3.ZERO}


func _get_bar_slot(player: int, stack_index: int) -> Dictionary:
	var layer := stack_index / 4
	var idx := stack_index % 4
	var dir := 1.0 if player == BackgammonRules.PLAYER_HUMAN else -1.0
	var z := dir * (0.85 + float(idx) * 0.92)
	var y := 0.24 + CHECKER_THICKNESS * 0.5 + float(layer) * (CHECKER_THICKNESS + 0.015)
	return {"pos": Vector3(0.0, y, z), "rot": Vector3.ZERO}


func _get_bearoff_slot(player: int, index: int) -> Dictionary:
	var dir := -1.0 if player == BackgammonRules.PLAYER_HUMAN else 1.0
	var start_z := (PLAY_HALF_Z - 0.35) if player == BackgammonRules.PLAYER_HUMAN else (-PLAY_HALF_Z + 0.35)
	var z := start_z + dir * (float(index) * 0.265)
	var y := 0.08 + CHECKER_RADIUS
	return {"pos": Vector3(TRAY_X, y, z), "rot": Vector3(PI * 0.5, 0.0, 0.0)}


func _make_std_mat(color: Color, roughness: float = 0.72, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return m


func _make_unshaded_mat(color: Color, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = false
	return m


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_hitbox(size: Vector3, pos: Vector3, hit_type: String, point: int) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.set_meta("hit_type", hit_type)
	body.set_meta("point", point)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	_board_group.add_child(body)


func _create_triangle_mesh(half_base: float, tri_len: float, thickness: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a0 := Vector3(-half_base, 0.0, 0.0)
	var b0 := Vector3(half_base, 0.0, 0.0)
	var c0 := Vector3(0.0, 0.0, tri_len)
	var a1 := Vector3(-half_base, thickness, 0.0)
	var b1 := Vector3(half_base, thickness, 0.0)
	var c1 := Vector3(0.0, thickness, tri_len)

	var add_quad := func(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3):
		st.set_normal(n); st.add_vertex(p0)
		st.set_normal(n); st.add_vertex(p1)
		st.set_normal(n); st.add_vertex(p2)
		st.set_normal(n); st.add_vertex(p0)
		st.set_normal(n); st.add_vertex(p2)
		st.set_normal(n); st.add_vertex(p3)

	# Flat top face (+Y) with explicit upward normal and outward (CW from +Y) winding
	st.set_normal(Vector3.UP); st.add_vertex(a1)
	st.set_normal(Vector3.UP); st.add_vertex(b1)
	st.set_normal(Vector3.UP); st.add_vertex(c1)

	# Flat vertical side faces with explicit outward normals
	add_quad.call(a0, b0, b1, a1, Vector3(0.0, 0.0, -1.0))
	var n_right := Vector3(tri_len, 0.0, half_base).normalized()
	add_quad.call(b0, c0, c1, b1, n_right)
	var n_left := Vector3(-tri_len, 0.0, half_base).normalized()
	add_quad.call(c0, a0, a1, c1, n_left)

	return st.commit()


## Builds a smoothly rounded, pillow-beveled checker body matching the web semigloss aesthetic.
func _build_lathe_checker_mesh() -> ArrayMesh:
	var r := CHECKER_RADIUS
	var h := CHECKER_THICKNESS * 0.5
	# High-subdivision rounded bevel profile (smooth outer fillets + crisp satin recess)
	var profile: Array[Vector2] = [
		Vector2(0.001, -h),
		Vector2(r - 0.068, -h),
		Vector2(r - 0.048, -h + 0.004),
		Vector2(r - 0.030, -h + 0.013),
		Vector2(r - 0.015, -h + 0.027),
		Vector2(r - 0.005, -h + 0.045),
		Vector2(r, -h + 0.068),
		Vector2(r, h - 0.068),
		Vector2(r - 0.005, h - 0.045),
		Vector2(r - 0.015, h - 0.027),
		Vector2(r - 0.030, h - 0.013),
		Vector2(r - 0.048, h - 0.004),
		Vector2(r - 0.068, h),
		Vector2(r * 0.73, h),
		Vector2(r * 0.70, h - 0.003),
		Vector2(r * 0.67, h - 0.010),
		Vector2(r * 0.645, h - 0.020),
		Vector2(r * 0.625, h - 0.028),
		Vector2(0.001, h - 0.028),
	]
	var segs := 72
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(profile.size() - 1):
		var p0 := profile[i]
		var p1 := profile[i + 1]
		var dp := p1 - p0
		# Outward 2D profile normal in (radius, height) plane
		var nr := dp.y
		var ny := -dp.x
		var nlen := sqrt(nr * nr + ny * ny)
		if nlen > 0.0001:
			nr /= nlen
			ny /= nlen

		for s in range(segs):
			var a0 := (float(s) / float(segs)) * TAU
			var a1 := (float(s + 1) / float(segs)) * TAU
			var v00 := Vector3(cos(a0) * p0.x, p0.y, sin(a0) * p0.x)
			var v01 := Vector3(cos(a1) * p0.x, p0.y, sin(a1) * p0.x)
			var v10 := Vector3(cos(a0) * p1.x, p1.y, sin(a0) * p1.x)
			var v11 := Vector3(cos(a1) * p1.x, p1.y, sin(a1) * p1.x)
			var n0 := Vector3(cos(a0) * nr, ny, sin(a0) * nr).normalized()
			var n1 := Vector3(cos(a1) * nr, ny, sin(a1) * nr).normalized()

			# Outward-facing winding with sharp per-band normals (no smoothing across hard bevel edges)
			st.set_normal(n0); st.add_vertex(v00)
			st.set_normal(n1); st.add_vertex(v11)
			st.set_normal(n0); st.add_vertex(v10)
			st.set_normal(n0); st.add_vertex(v00)
			st.set_normal(n1); st.add_vertex(v01)
			st.set_normal(n1); st.add_vertex(v11)

	return st.commit()


func _create_chevron_mesh(half_w: float, back_z: float, tip_z: float, notch_z: float, thickness: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left := Vector3(-half_w, thickness, back_z)
	var right := Vector3(half_w, thickness, back_z)
	var tip := Vector3(0.0, thickness, tip_z)
	var notch := Vector3(0.0, thickness, notch_z)

	# Flat notched dart chevron (+Y top face, explicit upward normal, CW winding from +Y)
	st.set_normal(Vector3.UP); st.add_vertex(left)
	st.set_normal(Vector3.UP); st.add_vertex(notch)
	st.set_normal(Vector3.UP); st.add_vertex(tip)
	st.set_normal(Vector3.UP); st.add_vertex(notch)
	st.set_normal(Vector3.UP); st.add_vertex(right)
	st.set_normal(Vector3.UP); st.add_vertex(tip)

	return st.commit()


func _build_board_geometry() -> void:
	var frame_mat := _make_std_mat(COL_FRAME, 0.72, 0.0)
	var floor_mat := _make_std_mat(COL_FLOOR, 0.85, 0.0)
	var bar_mat := _make_std_mat(COL_BAR, 0.78, 0.0)
	var tray_mat := _make_std_mat(COL_TRAY, 0.82, 0.0)

	var rail_h := 0.42
	var rail_t := 0.42
	var play_half_w := BAR_HALF + 6.0 * POINT_PITCH
	var total_left := -play_half_w - rail_t
	var total_right := TRAY_X + 0.72 + rail_t
	var total_w := total_right - total_left
	var center_x := (total_left + total_right) * 0.5
	var total_d := PLAY_HALF_Z * 2.0 + rail_t * 2.0

	# Seamless warm off-white studio table plane under the board so it casts a soft grounded shadow
	var table_plane := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(90.0, 90.0)
	table_plane.mesh = pm
	table_plane.material_override = _make_std_mat(COL_BG, 1.0, 0.0)
	table_plane.position = Vector3(0.0, -0.46, 0.0)
	table_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_board_group.add_child(table_plane)

	_add_box(_board_group, Vector3(total_w, 0.46, total_d), Vector3(center_x, -0.23, 0.0), frame_mat)
	_add_box(_board_group, Vector3(play_half_w * 2.0, 0.06, PLAY_HALF_Z * 2.0), Vector3(0.0, 0.03, 0.0), floor_mat, false)

	_add_box(_board_group, Vector3(total_w, rail_h, rail_t), Vector3(center_x, rail_h * 0.5, -PLAY_HALF_Z - rail_t * 0.5), frame_mat)
	_add_box(_board_group, Vector3(total_w, rail_h, rail_t), Vector3(center_x, rail_h * 0.5, PLAY_HALF_Z + rail_t * 0.5), frame_mat)
	_add_box(_board_group, Vector3(rail_t, rail_h, PLAY_HALF_Z * 2.0), Vector3(-play_half_w - rail_t * 0.5, rail_h * 0.5, 0.0), frame_mat)
	_add_box(_board_group, Vector3(rail_t, rail_h, PLAY_HALF_Z * 2.0), Vector3(total_right - rail_t * 0.5, rail_h * 0.5, 0.0), frame_mat)

	_add_box(_board_group, Vector3(0.36, rail_h, PLAY_HALF_Z * 2.0), Vector3(play_half_w + 0.18, rail_h * 0.5, 0.0), frame_mat)
	_add_box(_board_group, Vector3(1.42, 0.08, PLAY_HALF_Z * 2.0), Vector3(TRAY_X, 0.04, 0.0), tray_mat, false)
	_add_box(_board_group, Vector3(1.42, 0.28, 0.22), Vector3(TRAY_X, 0.14, 0.0), frame_mat)
	_add_box(_board_group, Vector3(BAR_HALF * 2.0, 0.24, PLAY_HALF_Z * 2.0), Vector3(0.0, 0.12, 0.0), bar_mat)

	_add_hitbox(Vector3(BAR_HALF * 2.0 + 0.2, 0.9, PLAY_HALF_Z), Vector3(0.0, 0.45, PLAY_HALF_Z * 0.5), "bar", BackgammonRules.PLAYER_BAR)
	_add_hitbox(Vector3(1.6, 1.0, PLAY_HALF_Z), Vector3(TRAY_X, 0.5, PLAY_HALF_Z * 0.5), "bearoff", BackgammonRules.PLAYER_OFF)

	var tri_mesh := _create_triangle_mesh(0.47, 4.18, 0.012)
	var teal_mat := _make_std_mat(COL_POINT_TEAL, 0.72, 0.0)
	var amber_mat := _make_std_mat(COL_POINT_AMBER, 0.72, 0.0)

	for pt in range(1, 25):
		var x := get_point_x(pt)
		var top := is_top_point(pt)
		var tri := MeshInstance3D.new()
		tri.mesh = tri_mesh
		tri.material_override = teal_mat if (pt % 2 == 0) else amber_mat
		tri.position = Vector3(x, 0.056, (-PLAY_HALF_Z + 0.02) if top else (PLAY_HALF_Z - 0.02))
		if not top:
			tri.rotation.y = PI
		tri.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_board_group.add_child(tri)

		var hit_z := (-PLAY_HALF_Z + 2.35) if top else (PLAY_HALF_Z - 2.35)
		var hit_w := POINT_PITCH * (1.0 if _is_mobile else 0.96)
		var hit_d := 5.0 if _is_mobile else 4.65
		_add_hitbox(Vector3(hit_w, 1.25 if _is_mobile else 1.0, hit_d), Vector3(x, 0.5, hit_z), "point", pt)

	# Sleek notched dart directional chevrons along center aisle (rendered behind blue highlight rings)
	var chev_mat := _make_unshaded_mat(COL_CHEVRON, 0.65)
	chev_mat.render_priority = -1
	var chev_mesh := _create_chevron_mesh(0.16, -0.22, 0.26, -0.06, 0.012)
	for cx in [-4.2, -2.4, 2.4, 4.2]:
		var cb := MeshInstance3D.new()
		cb.mesh = chev_mesh
		cb.material_override = chev_mat
		cb.position = Vector3(cx, 0.066, 0.42)
		cb.rotation.y = PI * 0.5
		cb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_board_group.add_child(cb)

		var ct := MeshInstance3D.new()
		ct.mesh = chev_mesh
		ct.material_override = chev_mat
		ct.position = Vector3(cx, 0.066, -0.42)
		ct.rotation.y = - PI * 0.5
		ct.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_board_group.add_child(ct)


func _create_ao_disc_material(inner_alpha: float = 0.28) -> StandardMaterial3D:
	var grad := Gradient.new()
	grad.set_color(0, Color(0.14, 0.24, 0.42, inner_alpha))
	grad.set_color(1, Color(0.14, 0.24, 0.42, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = tex
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = 0
	return m


func _create_checker_node(outer_color: Color, inner_color: Color) -> Node3D:
	var g := Node3D.new()

	var body := MeshInstance3D.new()
	body.mesh = _checker_mesh_cache
	var is_coral := outer_color == COL_CORAL
	var outer_mat := _make_std_mat(outer_color, 0.36 if is_coral else 0.42, 0.04 if is_coral else 0.03)
	outer_mat.clearcoat_enabled = true
	outer_mat.clearcoat = 0.42 if is_coral else 0.20
	outer_mat.clearcoat_roughness = 0.26 if is_coral else 0.45
	body.material_override = outer_mat
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	g.add_child(body)

	# Recessed flat inner cap for tactile ring contrast (matching soft satin finish)
	var cap := MeshInstance3D.new()
	var cap_m := CylinderMesh.new()
	cap_m.top_radius = CHECKER_RADIUS * 0.61
	cap_m.bottom_radius = CHECKER_RADIUS * 0.61
	cap_m.height = 0.014
	cap_m.radial_segments = 64
	cap.mesh = cap_m
	var cap_mat := _make_std_mat(inner_color, 0.48, 0.02)
	cap_mat.clearcoat_enabled = true
	cap_mat.clearcoat = 0.14
	cap_mat.clearcoat_roughness = 0.48
	cap.material_override = cap_mat
	cap.position.y = CHECKER_THICKNESS * 0.5 - 0.028
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	g.add_child(cap)

	return g


func _build_checkers_pool() -> void:
	for _i in range(15):
		var pc := _create_checker_node(COL_CORAL, COL_CORAL_INNER)
		_checkers_group.add_child(pc)
		_player_checkers.append(pc)

		var ac := _create_checker_node(COL_NAVY, COL_NAVY_INNER)
		_checkers_group.add_child(ac)
		_ai_checkers.append(ac)


func _create_die_node(_die_index: int) -> Node3D:
	var g := Node3D.new()
	var s := 0.58
	var r := 0.085 # corner rounding radius
	var inner := s - r * 2.0
	var h := s * 0.5

	var body_mat := _make_std_mat(Color(0.955, 0.945, 0.922), 0.22, 0.0)
	body_mat.clearcoat_enabled = true
	body_mat.clearcoat = 0.55
	body_mat.clearcoat_roughness = 0.14
	_dice_body_mats.append(body_mat)

	# Tactile rounded cube built from 3 overlapping core boxes + 12 edge cylinders + 8 corner spheres
	var add_core_box := func(sz: Vector3):
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sz
		m.mesh = bm
		m.material_override = body_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		g.add_child(m)

	add_core_box.call(Vector3(inner, s, inner))
	add_core_box.call(Vector3(s, inner, inner))
	add_core_box.call(Vector3(inner, inner, s))

	var edge_mesh := CylinderMesh.new()
	edge_mesh.top_radius = r
	edge_mesh.bottom_radius = r
	edge_mesh.height = inner
	edge_mesh.radial_segments = 24
	var e := inner * 0.5
	for sx in [-e, e]:
		for sz in [-e, e]:
			var cy := MeshInstance3D.new()
			cy.mesh = edge_mesh; cy.material_override = body_mat
			cy.position = Vector3(sx, 0, sz)
			cy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			g.add_child(cy)
	for sy in [-e, e]:
		for sz in [-e, e]:
			var cx := MeshInstance3D.new()
			cx.mesh = edge_mesh; cx.material_override = body_mat
			cx.position = Vector3(0, sy, sz); cx.rotation.z = PI * 0.5
			cx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			g.add_child(cx)
	for sx in [-e, e]:
		for sy in [-e, e]:
			var cz := MeshInstance3D.new()
			cz.mesh = edge_mesh; cz.material_override = body_mat
			cz.position = Vector3(sx, sy, 0); cz.rotation.x = PI * 0.5
			cz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			g.add_child(cz)

	var corner_mesh := SphereMesh.new()
	corner_mesh.radius = r
	corner_mesh.height = r * 2.0
	corner_mesh.radial_segments = 20
	corner_mesh.rings = 10
	for sx in [-e, e]:
		for sy in [-e, e]:
			for sz in [-e, e]:
				var sp := MeshInstance3D.new()
				sp.mesh = corner_mesh; sp.material_override = body_mat
				sp.position = Vector3(sx, sy, sz)
				sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				g.add_child(sp)

	# Lit glossy near-black disc pips so light/shadows and crisp specular highlights catch naturally
	var pip_mat := _make_std_mat(Color(0.04, 0.05, 0.07), 0.18, 0.05)
	pip_mat.clearcoat_enabled = true
	pip_mat.clearcoat = 0.75
	pip_mat.clearcoat_roughness = 0.12
	_dice_pip_mats.append(pip_mat)
	var pip_mesh := CylinderMesh.new()
	pip_mesh.top_radius = 0.048
	pip_mesh.bottom_radius = 0.048
	pip_mesh.height = 0.010
	pip_mesh.radial_segments = 18

	var d := 0.125
	var ph := h + 0.004

	var add_pip := func(pos: Vector3, rot: Vector3):
		var p := MeshInstance3D.new()
		p.mesh = pip_mesh
		p.material_override = pip_mat
		p.position = pos
		p.rotation = rot
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(p)

	# +Y = 1
	add_pip.call(Vector3(0, ph, 0), Vector3.ZERO)
	# -Y = 6
	for px in [-d, d]:
		for pz in [-d, 0.0, d]:
			add_pip.call(Vector3(px, -ph, pz), Vector3.ZERO)
	# +Z = 2
	var rx := Vector3(PI * 0.5, 0, 0)
	add_pip.call(Vector3(-d, -d, ph), rx)
	add_pip.call(Vector3(d, d, ph), rx)
	# -Z = 5
	for px in [-d, d]:
		for py in [-d, d]:
			add_pip.call(Vector3(px, py, -ph), rx)
	add_pip.call(Vector3(0, 0, -ph), rx)
	# +X = 3
	var rz := Vector3(0, 0, PI * 0.5)
	add_pip.call(Vector3(ph, -d, -d), rz)
	add_pip.call(Vector3(ph, 0, 0), rz)
	add_pip.call(Vector3(ph, d, d), rz)
	# -X = 4
	for py in [-d, d]:
		for pz in [-d, d]:
			add_pip.call(Vector3(-ph, py, pz), rz)

	return g


func set_dice_used_state(used_moves: int, total_moves: int) -> void:
	if _dice_body_mats.size() < 2 or _dice_pip_mats.size() < 2:
		return
	var die_used := [false, false]
	if total_moves == 4:
		die_used[0] = used_moves >= 2
		die_used[1] = used_moves >= 4
	elif total_moves == 2:
		die_used[0] = used_moves >= 1
		die_used[1] = used_moves >= 2

	for i in range(2):
		if die_used[i]:
			_dice_body_mats[i].albedo_color = Color(0.60, 0.62, 0.65)
			_dice_pip_mats[i].albedo_color = Color(0.28, 0.30, 0.34)
		else:
			_dice_body_mats[i].albedo_color = Color(0.955, 0.945, 0.922)
			_dice_pip_mats[i].albedo_color = Color(0.04, 0.05, 0.07)


func _get_die_top_quat(value: int, yaw: float = 0.0) -> Quaternion:
	var euler := Vector3.ZERO
	match value:
		1: euler = Vector3.ZERO
		6: euler = Vector3(PI, 0.0, 0.0)
		2: euler = Vector3(-PI * 0.5, 0.0, 0.0)
		5: euler = Vector3(PI * 0.5, 0.0, 0.0)
		3: euler = Vector3(0.0, 0.0, PI * 0.5)
		4: euler = Vector3(0.0, 0.0, -PI * 0.5)
	var q_face := Quaternion.from_euler(euler)
	var q_yaw := Quaternion(Vector3.UP, yaw)
	return q_yaw * q_face


func _build_dice() -> void:
	for i in range(2):
		var d := _create_die_node(i)
		var rest_x := 3.0 + float(i) * 1.15
		d.position = Vector3(rest_x, 0.35, 0.0)
		d.quaternion = _get_die_top_quat(1 if i == 0 else 6, 0.12 if i == 0 else -0.15)
		_dice_group.add_child(d)
		_dice_nodes.append(d)

		var d_in := 0.44 if _is_mobile else 0.48
		var d_out := 0.67 if _is_mobile else 0.60
		var d_alpha := 0.96 if _is_mobile else 0.82
		var ring := _create_ring(d_in, d_out, COL_DEST, d_alpha)
		(ring.material_override as StandardMaterial3D).no_depth_test = false
		ring.position = Vector3(rest_x, 0.095, 0.0)
		ring.visible = false
		_highlights_group.add_child(ring)
		_dice_ready_rings.append(ring)

	var dice_hit_size := Vector3(3.4, 1.35, 2.5) if _is_mobile else Vector3(2.8, 1.0, 1.8)
	_add_hitbox(dice_hit_size, Vector3(3.57, 0.5, 0.0), "dice", -1)


func _create_ring(inner_r: float, outer_r: float, color: Color, alpha: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 32
	tm.ring_segments = 12
	mi.mesh = tm
	mi.scale = Vector3(1.0, 0.18, 1.0)
	var rmat := _make_unshaded_mat(color, alpha)
	rmat.no_depth_test = true
	rmat.render_priority = 2
	mi.material_override = rmat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _build_highlights() -> void:
	var src_in := 0.40 if _is_mobile else 0.42
	var src_out := 0.59 if _is_mobile else 0.53
	var src_alpha := 0.95 if _is_mobile else 0.80
	var dst_in := 0.28 if _is_mobile else 0.34
	var dst_out := 0.58 if _is_mobile else 0.52
	var dst_alpha := 0.95 if _is_mobile else 0.82
	var sel_in := 0.41 if _is_mobile else 0.44
	var sel_out := 0.65 if _is_mobile else 0.59
	var sel_alpha := 1.0 if _is_mobile else 0.90

	for pt in range(1, 26):
		var pos: Vector3
		if pt == BackgammonRules.PLAYER_BAR:
			pos = Vector3(0.0, 0.255, 0.85)
		else:
			var top := is_top_point(pt)
			pos = Vector3(get_point_x(pt), 0.105, (-PLAY_HALF_Z + 0.58) if top else (PLAY_HALF_Z - 0.58))

		var sr := _create_ring(src_in, src_out, COL_DEST, src_alpha)
		sr.position = pos
		sr.visible = false
		_highlights_group.add_child(sr)
		_source_highlights[pt] = sr

		if pt <= 24:
			var dr := _create_ring(dst_in, dst_out, COL_DEST, dst_alpha)
			dr.position = pos + Vector3(0.0, 0.02, 0.0)
			dr.visible = false
			_highlights_group.add_child(dr)
			_dest_highlights[pt] = dr

	_selected_ring = _create_ring(sel_in, sel_out, COL_SELECT, sel_alpha)
	_selected_ring.visible = false
	_highlights_group.add_child(_selected_ring)

	_hover_ring = _create_ring(0.43, 0.55, COL_DEST, 0.75)
	_hover_ring.visible = false
	_highlights_group.add_child(_hover_ring)

	_bearoff_highlight = _add_box(
		_highlights_group,
		Vector3(1.42, 0.12, PLAY_HALF_Z),
		Vector3(TRAY_X, 0.09, PLAY_HALF_Z * 0.5),
		_make_unshaded_mat(COL_DEST, 0.50 if _is_mobile else 0.35),
		false
	)
	_bearoff_highlight.visible = false

	for _i in range(2):
		var hr := _create_ring(0.41 if _is_mobile else 0.43, 0.64 if _is_mobile else 0.58, COL_DEST, 0.98 if _is_mobile else 0.85)
		hr.visible = false
		_hint_group.add_child(hr)
		_hint_rings.append(hr)

	var bead_mesh := SphereMesh.new()
	bead_mesh.radius = 0.115
	bead_mesh.height = 0.23
	var bead_mat := _make_unshaded_mat(COL_DEST, 0.96)
	for _i in range(8):
		var b := MeshInstance3D.new()
		b.mesh = bead_mesh
		b.material_override = bead_mat
		b.visible = false
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hint_group.add_child(b)
		_hint_beads.append(b)


func _build_home_board_highlight() -> void:
	var home_w := 6.0 * POINT_PITCH
	var cx := BAR_HALF + home_w * 0.5
	var cz := PLAY_HALF_Z * 0.5
	var border_mat := _make_unshaded_mat(COL_PATH_CORAL, 0.92)
	var t := 0.14
	_add_box(_home_highlight_group, Vector3(home_w, 0.03, t), Vector3(cx, 0.08, 0.04), border_mat, false)
	_add_box(_home_highlight_group, Vector3(home_w, 0.03, t), Vector3(cx, 0.08, PLAY_HALF_Z - 0.04), border_mat, false)
	_add_box(_home_highlight_group, Vector3(t, 0.03, PLAY_HALF_Z), Vector3(BAR_HALF + 0.04, 0.08, cz), border_mat, false)
	_add_box(_home_highlight_group, Vector3(t, 0.03, PLAY_HALF_Z), Vector3(BAR_HALF + home_w - 0.04, 0.08, cz), border_mat, false)

	_home_highlight_group.visible = false


## Builds the exact animated coral counter-clockwise tutorial movement path ported from src/board3d.ts.
func _build_movement_path() -> void:
	var path_y := 0.285
	var lane_z := 1.68
	var turn_cx := -4.2
	var start_x := 5.65
	var end_x := 5.35

	var curve := Curve3D.new()
	curve.bake_interval = 0.12
	var top_steps := 16
	for i in range(top_steps + 1):
		var t := float(i) / float(top_steps)
		curve.add_point(Vector3(lerpf(start_x, turn_cx, t), path_y, -lane_z))
	var arc_steps := 20
	for i in range(1, arc_steps):
		var a := -PI * 0.5 - (float(i) / float(arc_steps)) * PI
		curve.add_point(Vector3(turn_cx + cos(a) * lane_z, path_y, sin(a) * lane_z))
	var bot_steps := 16
	for i in range(bot_steps + 1):
		var t := float(i) / float(bot_steps)
		curve.add_point(Vector3(lerpf(turn_cx, end_x, t), path_y, lane_z))
	_movement_curve = curve

	var white_mat := _make_unshaded_mat(Color.WHITE, 0.96)
	white_mat.render_priority = 3
	var coral_mat := _make_unshaded_mat(COL_PATH_CORAL, 0.96)
	coral_mat.render_priority = 4

	var total_len := curve.get_baked_length()
	var rib_segs := 90
	for i in range(rib_segs):
		var p0 := curve.sample_baked((float(i) / float(rib_segs)) * total_len)
		var p1 := curve.sample_baked((float(i + 1) / float(rib_segs)) * total_len)
		var mid := (p0 + p1) * 0.5
		var seg_len := p0.distance_to(p1) + 0.04
		var yaw := -atan2(p1.z - p0.z, p1.x - p0.x)
		var halo := _add_box(_movement_path_group, Vector3(seg_len, 0.012, 0.22), Vector3(mid.x, path_y - 0.006, mid.z), white_mat, false)
		halo.rotation.y = yaw
		var core := _add_box(_movement_path_group, Vector3(seg_len, 0.014, 0.12), Vector3(mid.x, path_y, mid.z), coral_mat, false)
		core.rotation.y = yaw

	var dot_back := MeshInstance3D.new()
	var dbm := CylinderMesh.new()
	dbm.top_radius = 0.20
	dbm.bottom_radius = 0.20
	dbm.height = 0.02
	dot_back.mesh = dbm
	dot_back.material_override = white_mat
	dot_back.position = Vector3(start_x, path_y - 0.004, -lane_z)
	dot_back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_movement_path_group.add_child(dot_back)

	var dot := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.14
	dm.bottom_radius = 0.14
	dm.height = 0.024
	dot.mesh = dm
	dot.material_override = _make_unshaded_mat(COL_CORAL, 1.0)
	(dot.material_override as StandardMaterial3D).render_priority = 4
	dot.position = Vector3(start_x, path_y + 0.002, -lane_z)
	dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_movement_path_group.add_child(dot)

	var chev_back_mesh := _create_chevron_mesh(0.27, -0.26, 0.34, -0.06, 0.014)
	var chev_front_mesh := _create_chevron_mesh(0.21, -0.20, 0.27, -0.05, 0.018)
	var chev_back_mat := _make_unshaded_mat(Color.WHITE, 0.98)
	chev_back_mat.render_priority = 5
	var chev_front_mat := _make_unshaded_mat(COL_CORAL, 1.0)
	chev_front_mat.render_priority = 6

	_movement_chevrons.clear()
	for _i in range(8):
		var g := Node3D.new()
		var back := MeshInstance3D.new()
		back.mesh = chev_back_mesh
		back.material_override = chev_back_mat
		back.position.y = 0.006
		back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var front := MeshInstance3D.new()
		front.mesh = chev_front_mesh
		front.material_override = chev_front_mat
		front.position.y = 0.012
		front.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(back)
		g.add_child(front)
		_movement_path_group.add_child(g)
		_movement_chevrons.append(g)

	_movement_end_arrow = Node3D.new()
	var end_back := MeshInstance3D.new()
	end_back.mesh = _create_chevron_mesh(0.38, -0.34, 0.46, -0.08, 0.016)
	end_back.material_override = chev_back_mat
	end_back.position.y = 0.006
	end_back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var end_front := MeshInstance3D.new()
	end_front.mesh = _create_chevron_mesh(0.31, -0.28, 0.38, -0.07, 0.022)
	end_front.material_override = chev_front_mat
	end_front.position.y = 0.014
	end_front.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_movement_end_arrow.add_child(end_back)
	_movement_end_arrow.add_child(end_front)
	_movement_end_arrow.position = Vector3(end_x + 0.12, path_y, lane_z)
	_movement_end_arrow.rotation.y = PI * 0.5
	_movement_path_group.add_child(_movement_end_arrow)

	_movement_path_group.visible = false


func _update_movement_path() -> void:
	if _movement_curve == null or _movement_chevrons.is_empty():
		return
	var total_len := _movement_curve.get_baked_length()
	var count := _movement_chevrons.size()
	var speed := 0.15
	for i in range(count):
		var u := fmod(float(i) / float(count) + _time * speed, 1.0)
		var d0 := u * total_len
		var d1 := minf(d0 + 0.08, total_len)
		var pt := _movement_curve.sample_baked(d0)
		var pt_next := _movement_curve.sample_baked(d1)
		if d1 - d0 < 0.01:
			pt_next = pt + Vector3(0.08, 0.0, 0.0)
		var tan := (pt_next - pt).normalized()
		var chev := _movement_chevrons[i]
		chev.position = pt
		chev.rotation.y = atan2(tan.x, tan.z)

		var s := 1.0
		if u < 0.06:
			s = u / 0.06
		elif u > 0.90:
			s = (1.0 - u) / 0.10
		chev.scale = Vector3(s, 1.0, s)

	if _movement_end_arrow != null:
		var end_pulse := 1.0 + sin(_time * 4.8) * 0.09
		_movement_end_arrow.scale = Vector3(end_pulse, 1.0, end_pulse)


func set_title_mode(enabled: bool) -> void:
	_title_mode = enabled
	if enabled:
		_hover_ring.visible = false
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func set_home_board_highlight(enabled: bool) -> void:
	_home_highlight_visible = enabled
	_home_highlight_group.visible = enabled


func is_home_board_highlight_visible() -> bool:
	return _home_highlight_visible


func get_home_board_badge_screen_pos() -> Vector2:
	if camera == null:
		return Vector2(-9999, -9999)
	var home_w := 6.0 * POINT_PITCH
	var world_pos := Vector3(BAR_HALF + home_w * 0.5, 0.28, PLAY_HALF_Z + 0.20)
	if camera.is_position_behind(world_pos):
		return Vector2(-9999, -9999)
	return camera.unproject_position(world_pos)


func set_movement_path_visible(enabled: bool) -> void:
	_movement_path_visible = enabled
	_movement_path_group.visible = enabled


func set_dice_roll_ready(ready: bool) -> void:
	_dice_roll_ready = ready
	for i in range(_dice_ready_rings.size()):
		var r: MeshInstance3D = _dice_ready_rings[i]
		r.visible = ready
		if ready and i < _dice_nodes.size():
			var p: Vector3 = _dice_nodes[i].position
			r.position = Vector3(p.x, 0.095, p.z)


func set_assist_indicators(enabled: bool) -> void:
	_show_assist = enabled
	if not enabled:
		for k in _source_highlights.keys():
			_source_highlights[k].visible = false


func _sync_checker_pool(pool: Array[Node3D], target_slots: Array[Dictionary], animate: bool) -> void:
	if not animate:
		for i in range(pool.size()):
			var node := pool[i]
			if i < target_slots.size():
				node.visible = true
				node.position = target_slots[i]["pos"]
				node.rotation = target_slots[i]["rot"]
			else:
				node.visible = false
		return

	# Match already-occupied slots first so moving one checker past another never shifts pool indices!
	var unmatched_nodes: Array[Node3D] = []
	var used_slot := PackedByteArray()
	used_slot.resize(target_slots.size())
	used_slot.fill(0)

	# Build a quick map of each node's effective resting position (end of active anim if mid-flight)
	var active_end: Dictionary = {}
	for a in _active_anims:
		active_end[a["node"]] = a["end"]

	for node in pool:
		if not node.visible:
			unmatched_nodes.append(node)
			continue
		var cur_pos: Vector3 = active_end.get(node, node.position)
		var matched_idx := -1
		var best_dist := 0.18
		for s in range(target_slots.size()):
			if used_slot[s] != 0:
				continue
			var d := cur_pos.distance_to(target_slots[s]["pos"])
			if d < best_dist:
				best_dist = d
				matched_idx = s
		if matched_idx >= 0:
			used_slot[matched_idx] = 1
			# Keep stationary checker right where it belongs
			if not active_end.has(node):
				node.position = target_slots[matched_idx]["pos"]
				node.rotation = target_slots[matched_idx]["rot"]
		else:
			unmatched_nodes.append(node)

	# Animate only the unmatched checkers into the newly occupied slots
	var remaining_slots: Array[Dictionary] = []
	for s in range(target_slots.size()):
		if used_slot[s] == 0:
			remaining_slots.append(target_slots[s])

	for i in range(unmatched_nodes.size()):
		var node := unmatched_nodes[i]
		if i < remaining_slots.size():
			_place_checker(node, remaining_slots[i], true, 0.0)
		else:
			node.visible = false


func sync_board(board: Dictionary, animate: bool = false) -> void:
	_current_board = BackgammonRules.clone_board(board)
	var p_slots: Array[Dictionary] = []
	var a_slots: Array[Dictionary] = []
	var pts: Array = board["points"]

	for pt in range(1, 25):
		var v := int(pts[pt])
		if v > 0:
			for s in range(v):
				p_slots.append(_get_checker_slot(pt, s))
		elif v < 0:
			for s in range(-v):
				a_slots.append(_get_checker_slot(pt, s))

	for s in range(int(board["bar_player"])):
		p_slots.append(_get_bar_slot(BackgammonRules.PLAYER_HUMAN, s))
	for s in range(int(board["bar_ai"])):
		a_slots.append(_get_bar_slot(BackgammonRules.PLAYER_AI, s))
	for s in range(int(board["off_player"])):
		p_slots.append(_get_bearoff_slot(BackgammonRules.PLAYER_HUMAN, s))
	for s in range(int(board["off_ai"])):
		a_slots.append(_get_bearoff_slot(BackgammonRules.PLAYER_AI, s))

	_sync_checker_pool(_player_checkers, p_slots, animate)
	_sync_checker_pool(_ai_checkers, a_slots, animate)


func _place_checker(node: Node3D, slot: Dictionary, animate: bool, delay: float) -> void:
	node.visible = true
	var target_pos: Vector3 = slot["pos"]
	var target_rot: Vector3 = slot["rot"]
	# Cancel any existing animation on this same checker before starting a new one
	for i in range(_active_anims.size() - 1, -1, -1):
		if _active_anims[i]["node"] == node:
			_active_anims.remove_at(i)
	if not animate or node.position.distance_to(target_pos) < 0.05:
		node.position = target_pos
		node.rotation = target_rot
		return
	var dist := node.position.distance_to(target_pos)
	_active_anims.append({
		"node": node,
		"start": node.position,
		"end": target_pos,
		"start_rot": node.rotation,
		"end_rot": target_rot,
		"elapsed": - delay,
		"duration": clampf(0.24 + dist * 0.02, 0.26, 0.44),
		"arc_height": clampf(0.9 + dist * 0.14, 1.0, 2.5),
	})


func set_dice_values(d1: int, d2: int, animate: bool = true) -> void:
	var vals := [d1, d2]
	var rest_xs := [3.0, 4.15]
	for i in range(2):
		var die := _dice_nodes[i]
		var end_pos := Vector3(rest_xs[i] + randf_range(-0.18, 0.18), 0.35, randf_range(-0.35, 0.35))
		var end_quat := _get_die_top_quat(vals[i], randf_range(-0.35, 0.35))
		if i < _dice_ready_rings.size():
			_dice_ready_rings[i].position = Vector3(end_pos.x, 0.095, end_pos.z)
		if not animate:
			die.position = end_pos
			die.quaternion = end_quat
			_die_anims[i] = null
		else:
			var start_pos := Vector3(rest_xs[i] - 1.8, 2.2, 0.2)
			die.position = start_pos
			_die_anims[i] = {
				"start_pos": start_pos,
				"end_pos": end_pos,
				"start_quat": die.quaternion,
				"end_quat": end_quat,
				"spin_axis": Vector3(randf_range(0.5, 1.0), randf_range(0.2, 0.8), randf_range(0.3, 1.0)).normalized(),
				"spin_turns": 2.0 + float(i) * 0.5,
				"elapsed": 0.0,
				"duration": 0.52 + float(i) * 0.08,
			}


func _get_point_checker_count(pt: int) -> int:
	if _current_board.is_empty():
		return 0
	if pt == BackgammonRules.PLAYER_BAR:
		return int(_current_board.get("bar_player", 0))
	if pt >= 1 and pt <= 24:
		return abs(int(_current_board["points"][pt]))
	return 0


func _get_top_checker_pos(pt: int) -> Vector3:
	var count := _get_point_checker_count(pt)
	var idx := maxi(0, count - 1)
	if pt == BackgammonRules.PLAYER_BAR:
		var slot := _get_bar_slot(BackgammonRules.PLAYER_HUMAN, idx)
		return (slot["pos"] as Vector3) + Vector3(0.0, 0.02, 0.0)
	var slot := _get_checker_slot(pt, idx)
	return (slot["pos"] as Vector3) + Vector3(0.0, 0.02, 0.0)


func _get_dest_ring_pos(pt: int, is_bearoff: bool = false) -> Vector3:
	if is_bearoff or pt == BackgammonRules.PLAYER_OFF:
		return Vector3(TRAY_X, 0.5, PLAY_HALF_Z * 0.5)
	var count := 0
	if not _current_board.is_empty() and pt >= 1 and pt <= 24:
		var v := int(_current_board["points"][pt])
		if v > 0:
			count = v
	var slot := _get_checker_slot(pt, count)
	return (slot["pos"] as Vector3) + Vector3(0.0, 0.02, 0.0)


func update_highlights(selected_point: int, legal_moves: Array, hint_move: Dictionary = {}) -> void:
	_selected_point = selected_point
	_movable_sources.clear()
	for m in legal_moves:
		_movable_sources[int(m["from"])] = true

	for pt in _source_highlights.keys():
		var sr: MeshInstance3D = _source_highlights[pt]
		var should_show: bool = _show_assist and _movable_sources.has(pt) and int(pt) != selected_point
		sr.visible = should_show
		if should_show:
			sr.position = _get_top_checker_pos(pt)

	for pt in _dest_highlights.keys():
		_dest_highlights[pt].visible = false
	_bearoff_highlight.visible = false

	if selected_point >= 0:
		_selected_ring.position = _get_top_checker_pos(selected_point)
		_selected_ring.visible = true

		for m in legal_moves:
			if int(m["from"]) != selected_point:
				continue
			if bool(m["is_bear_off"]):
				_bearoff_highlight.visible = true
			else:
				var to_pt := int(m["to"])
				if _dest_highlights.has(to_pt):
					_dest_highlights[to_pt].position = _get_dest_ring_pos(to_pt, false)
					_dest_highlights[to_pt].visible = true
	else:
		_selected_ring.visible = false

	if not hint_move.is_empty():
		_show_hint_arc(hint_move)
	else:
		_clear_hint_arc()


func _point_anchor_pos(pt: int, is_bearoff: bool = false) -> Vector3:
	if is_bearoff or pt == BackgammonRules.PLAYER_OFF:
		return Vector3(TRAY_X, 0.5, PLAY_HALF_Z * 0.5)
	return _get_top_checker_pos(pt)


func _show_hint_arc(move: Dictionary) -> void:
	_hint_active = true
	var from_pt := int(move["from"])
	var to_pt := int(move["to"])
	var bearoff := bool(move["is_bear_off"])
	_hint_start = _get_top_checker_pos(from_pt)
	_hint_end = _get_dest_ring_pos(to_pt, bearoff)
	_hint_control = (_hint_start + _hint_end) * 0.5 + Vector3(0.0, 2.4, 0.0)

	_hint_rings[0].position = _hint_start
	_hint_rings[0].visible = true
	_hint_rings[1].position = _hint_end
	_hint_rings[1].visible = true
	for b in _hint_beads:
		b.visible = true


func _clear_hint_arc() -> void:
	_hint_active = false
	for r in _hint_rings:
		r.visible = false
	for b in _hint_beads:
		b.visible = false


func _process(delta: float) -> void:
	_time += delta

	var target_cam_pos := _get_framed_cam_pos()
	if _title_mode:
		var sway := sin(_time * 0.35) * 1.15
		camera.position = target_cam_pos + Vector3(sway, 0.0, cos(_time * 0.25) * 0.4)
		camera.look_at(_base_cam_target, Vector3.UP)
	else:
		camera.position = camera.position.lerp(target_cam_pos, clampf(delta * 5.0, 0.0, 1.0))
		camera.look_at(_base_cam_target, Vector3.UP)

	var pulse_amp := 0.115 if _is_mobile else 0.075
	var pulse := 1.0 + sin(_time * 4.5) * pulse_amp
	for pt in _source_highlights.keys():
		var sr: MeshInstance3D = _source_highlights[pt]
		if sr.visible:
			sr.scale = Vector3(pulse, 0.18, pulse)
	for pt in _dest_highlights.keys():
		var dr: MeshInstance3D = _dest_highlights[pt]
		if dr.visible:
			dr.scale = Vector3(pulse, 0.18, pulse)
	if _selected_ring.visible:
		_selected_ring.scale = Vector3(pulse, 0.18, pulse)
	if _hover_ring.visible:
		_hover_ring.scale = Vector3(pulse, 0.18, pulse)
	if _bearoff_highlight.visible:
		_bearoff_highlight.scale = Vector3(1.0 + sin(_time * 4.5) * 0.03, 1.0, 1.0 + sin(_time * 4.5) * 0.015)
	if _dice_roll_ready:
		for r in _dice_ready_rings:
			r.scale = Vector3(pulse, 0.18, pulse)

	if _movement_path_visible:
		_update_movement_path()

	if _hint_active:
		for hr in _hint_rings:
			if hr.visible:
				hr.scale = Vector3(pulse, 0.18, pulse)
		var n := _hint_beads.size()
		for i in range(n):
			var t := fmod(_time * 0.55 + float(i) / float(n), 1.0)
			var u := 1.0 - t
			_hint_beads[i].position = u * u * _hint_start + 2.0 * u * t * _hint_control + t * t * _hint_end

	var remaining: Array[Dictionary] = []
	for a in _active_anims:
		a["elapsed"] = float(a["elapsed"]) + delta
		var elapsed := float(a["elapsed"])
		if elapsed < 0.0:
			remaining.append(a)
			continue
		var dur := float(a["duration"])
		var t := clampf(elapsed / dur, 0.0, 1.0)
		var ease_t := 1.0 - pow(1.0 - t, 3.0)
		var node: Node3D = a["node"]
		var pos: Vector3 = (a["start"] as Vector3).lerp(a["end"], ease_t)
		pos.y += sin(t * PI) * float(a["arc_height"])
		node.position = pos
		node.rotation = (a["start_rot"] as Vector3).lerp(a["end_rot"], ease_t)
		if t < 1.0:
			remaining.append(a)
	_active_anims = remaining

	for i in range(2):
		var da = _die_anims[i]
		if da == null:
			continue
		da["elapsed"] = float(da["elapsed"]) + delta
		var t := clampf(float(da["elapsed"]) / float(da["duration"]), 0.0, 1.0)
		var ease_t := 1.0 - pow(1.0 - t, 3.0)
		var die := _dice_nodes[i]
		var pos: Vector3 = (da["start_pos"] as Vector3).lerp(da["end_pos"], ease_t)
		if t < 0.72:
			var bt := t / 0.72
			pos.y += abs(sin(bt * PI * 2.0)) * (1.0 - bt * 0.6) * 0.85
		die.position = pos
		var spin_angle := (1.0 - ease_t) * TAU * float(da["spin_turns"])
		var q_spin := Quaternion(da["spin_axis"], spin_angle)
		die.quaternion = q_spin * (da["end_quat"] as Quaternion)
		if t >= 1.0:
			die.position = da["end_pos"]
			die.quaternion = da["end_quat"]
			_die_anims[i] = null


func _unhandled_input(event: InputEvent) -> void:
	if _title_mode:
		return
	if event is InputEventScreenTouch and event.pressed:
		var hit := _raycast(event.position)
		if not hit.is_empty():
			board_clicked.emit(String(hit["hit_type"]), int(hit["point"]))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var hit := _raycast(event.position)
		if not hit.is_empty():
			board_clicked.emit(String(hit["hit_type"]), int(hit["point"]))
	elif event is InputEventMouseMotion:
		var hit := _raycast(event.position)
		var is_clickable := false
		if not hit.is_empty():
			var hit_type := String(hit["hit_type"])
			var pt := int(hit["point"])
			if hit_type in ["point", "bar"]:
				if _movable_sources.has(pt):
					is_clickable = true
					if pt != _selected_point:
						_hover_ring.position = _point_anchor_pos(pt, false)
						_hover_ring.visible = true
						Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
						return
				elif hit_type == "point" and _dest_highlights.has(pt) and _dest_highlights[pt].visible:
					is_clickable = true
			elif hit_type == "bearoff" and _bearoff_highlight.visible:
				is_clickable = true
			elif hit_type == "dice" and _dice_roll_ready:
				is_clickable = true
		_hover_ring.visible = false
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if is_clickable else Input.CURSOR_ARROW)


func _raycast(screen_pos: Vector2) -> Dictionary:
	if camera == null:
		return {}
	var from := camera.project_ray_origin(screen_pos)
	var to := from + camera.project_ray_normal(screen_pos) * 250.0
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var res := space.intersect_ray(query)
	if res.is_empty():
		return {}
	var collider = res["collider"]
	if collider is Node and collider.has_meta("hit_type"):
		return {
			"hit_type": collider.get_meta("hit_type"),
			"point": collider.get_meta("point"),
		}
	return {}
