extends Node3D
## Builds the whole starter village procedurally at startup:
##   * central plaza + well, market stalls, lamps, signpost
##   * cobbled main street, dirt branch paths, stepping-stone lanes
##   * ~18 houses (timber, plaster, stone, two-storey) with yards
##   * inn with hanging sign, general store (future shop), barn + silo
##   * blacksmith's open forge (the one built NPC lives here)
##   * low post-and-rail fences: village boundary with gates, field fences
##   * fields outside the fence: wheat (MultiMesh), vegetable rows,
##     pasture with hay bales, and a small apple orchard
##   * trees, rocks, grass tufts, flowers, distant mountains and clouds
##
## Everything uses shared materials and a handful of MultiMesh draw calls
## for the thousands of wheat/grass/fence instances, so it stays cheap.
## Layout coordinates are hand-planned (see the "x,z" notes per section):
## +X = east, +Z = south, the plaza is at the origin.

const VILLAGE_NAME := "EMBERFALL"

var rng := RandomNumberGenerator.new()

var _collisions: StaticBody3D
var _blockers: Array = []       # Vector3(world_x, world_z, radius)
var _path_segments: Array = []  # [Vector2 a, Vector2 b, width]
var _flicker_lights: Array = [] # {light, base, phase}
var _clouds: Array = []
var _fence_posts: Array = []    # Transform3D list -> MultiMesh
var _fence_rails: Array = []    # Transform3D list -> MultiMesh

# Shared materials
var mat_grass: StandardMaterial3D
var mat_grass_light: StandardMaterial3D
var mat_grass_dark: StandardMaterial3D
var mat_path_stone: Array = []
var mat_dirt: StandardMaterial3D
var mat_soil: StandardMaterial3D
var mat_stone: StandardMaterial3D
var mat_stone_dark: StandardMaterial3D
var mat_wood: StandardMaterial3D
var mat_wood_dark: StandardMaterial3D
var mat_wood_light: StandardMaterial3D
var mat_thatch: StandardMaterial3D
var mat_glass: StandardMaterial3D
var mat_leaf: StandardMaterial3D
var mat_leaf_dark: StandardMaterial3D
var mat_pine: StandardMaterial3D
var mat_trunk: StandardMaterial3D
var mat_shutters: Array = []
var mat_rock: StandardMaterial3D
var mat_mountain: StandardMaterial3D
var mat_snow: StandardMaterial3D
var mat_cloud: StandardMaterial3D

func _ready() -> void:
	rng.seed = 20261226
	_init_materials()
	_collisions = StaticBody3D.new()
	_collisions.name = "WorldCollisions"
	add_child(_collisions)

	_ground()
	_paths_and_plaza()
	_well(Vector3.ZERO)
	_buildings()
	_blacksmith_area()
	_stalls_and_lamps()
	_fields()
	_perimeter_fence()
	_south_gate()
	_west_gate()
	_end_of_road()
	_nature()
	_mountains_and_clouds()
	_world_bounds()
	_finalize_fences()

func _process(_delta: float) -> void:
	var t := float(Time.get_ticks_msec()) / 1000.0
	for entry in _flicker_lights:
		var light: OmniLight3D = entry["light"]
		var base: float = entry["base"]
		var phase: float = entry["phase"]
		light.light_energy = base * (0.88 + 0.16 * sin(t * 13.0 + phase) + 0.07 * sin(t * 29.0 + phase * 2.0))
	for cloud in _clouds:
		var c := cloud as Node3D
		c.position.x += _delta * float(c.get_meta("speed"))
		if c.position.x > 280.0:
			c.position.x = -280.0

# ------------------------------------------------------------------ helpers

func _rf(a: float, b: float) -> float:
	return rng.randf_range(a, b)

func _init_materials() -> void:
	mat_grass = LowPoly.mat(Color(0.33, 0.53, 0.25))
	mat_grass_light = LowPoly.mat(Color(0.42, 0.62, 0.30))
	mat_grass_dark = LowPoly.mat(Color(0.26, 0.44, 0.20))
	mat_dirt = LowPoly.mat(Color(0.62, 0.50, 0.34))
	mat_soil = LowPoly.mat(Color(0.40, 0.29, 0.18))
	mat_stone = LowPoly.mat(Color(0.62, 0.58, 0.51))
	mat_stone_dark = LowPoly.mat(Color(0.45, 0.42, 0.38))
	mat_wood = LowPoly.mat(Color(0.58, 0.40, 0.24))
	mat_wood_dark = LowPoly.mat(Color(0.40, 0.27, 0.16))
	mat_wood_light = LowPoly.mat(Color(0.74, 0.56, 0.35))
	mat_thatch = LowPoly.mat(Color(0.78, 0.62, 0.32))
	mat_glass = LowPoly.mat(Color(0.62, 0.78, 0.90), 0.25, 0.1)
	mat_leaf = LowPoly.mat(Color(0.30, 0.55, 0.22))
	mat_leaf_dark = LowPoly.mat(Color(0.20, 0.42, 0.18))
	mat_pine = LowPoly.mat(Color(0.16, 0.38, 0.20))
	mat_trunk = LowPoly.mat(Color(0.42, 0.28, 0.17))
	mat_rock = LowPoly.mat(Color(0.55, 0.53, 0.50))
	mat_mountain = LowPoly.mat(Color(0.45, 0.50, 0.58))
	mat_snow = LowPoly.mat(Color(0.94, 0.96, 0.98))
	mat_cloud = LowPoly.mat(Color(1.0, 1.0, 1.0, 0.92))
	mat_cloud.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_cloud.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for c in [Color(0.60, 0.54, 0.46), Color(0.54, 0.49, 0.41), Color(0.65, 0.59, 0.50)]:
		mat_path_stone.append(LowPoly.mat(c))
	for c in [Color(0.30, 0.50, 0.24), Color(0.25, 0.42, 0.55), Color(0.68, 0.30, 0.22), Color(0.35, 0.35, 0.38)]:
		mat_shutters.append(LowPoly.mat(c))

func _add_blocker(pos: Vector3, radius: float) -> void:
	_blockers.append(Vector3(pos.x, pos.z, radius))

func _add_collision(pos: Vector3, size: Vector3, rot_y: float = 0.0) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	cs.rotation.y = rot_y
	_collisions.add_child(cs)

func _add_cylinder_collision(pos: Vector3, radius: float, height: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	_collisions.add_child(cs)

func _local_collision(root: Node3D, local_pos: Vector3, size: Vector3) -> void:
	var world_pos := root.position + Basis(Vector3.UP, root.rotation.y) * local_pos
	_add_collision(world_pos, size, root.rotation.y)

func _barrel(parent: Node, pos: Vector3, s: float = 1.0, rot_y: float = 0.0) -> Node3D:
	var g := Node3D.new()
	g.position = pos
	g.rotation.y = rot_y
	parent.add_child(g)
	LowPoly.cylinder(g, Vector3(0, 0.39 * s, 0), 0.30 * s, 0.34 * s, 0.78 * s, mat_wood)
	LowPoly.cylinder(g, Vector3(0, 0.18 * s, 0), 0.355 * s, 0.355 * s, 0.07 * s, mat_wood_dark)
	LowPoly.cylinder(g, Vector3(0, 0.58 * s, 0), 0.335 * s, 0.335 * s, 0.07 * s, mat_wood_dark)
	LowPoly.cylinder(g, Vector3(0, 0.79 * s, 0), 0.29 * s, 0.29 * s, 0.04 * s, mat_wood_light)
	return g

func _crate(parent: Node, pos: Vector3, size: float, rot_y: float = 0.0) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation.y = rot_y
	parent.add_child(g)
	LowPoly.box(g, Vector3(0, size * 0.5, 0), Vector3(size, size, size), mat_wood)
	LowPoly.box(g, Vector3(0, size * 0.5, size * 0.51), Vector3(size * 1.02, size * 0.14, 0.02), mat_wood_dark)
	LowPoly.box(g, Vector3(0, size * 0.5, -size * 0.51), Vector3(size * 1.02, size * 0.14, 0.02), mat_wood_dark)

func _woodpile(parent: Node, pos: Vector3, rot_y: float) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation.y = rot_y
	parent.add_child(g)
	var rows := [[-0.34, 0.17], [0.0, 0.17], [0.34, 0.17], [-0.17, 0.47], [0.17, 0.47], [0.0, 0.75]]
	for r in rows:
		LowPoly.cylinder(g, Vector3(r[0], r[1], 0), 0.16, 0.16, 1.15, mat_wood_dark, Vector3(PI / 2.0, 0, 0), 10)
		LowPoly.cylinder(g, Vector3(r[0], r[1], 0.59), 0.145, 0.145, 0.03, mat_wood_light, Vector3(PI / 2.0, 0, 0), 10)

func _hanging_sign(parent: Node, pos: Vector3, rot_y: float, text: String) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation.y = rot_y
	parent.add_child(g)
	LowPoly.cylinder(g, Vector3(0, 1.45, 0), 0.06, 0.075, 2.9, mat_wood_dark)
	LowPoly.beam(g, Vector3(0, 2.72, 0), Vector3(0, 2.72, 1.15), 0.045, mat_wood_dark)
	LowPoly.beam(g, Vector3(-0.28, 2.70, 1.05), Vector3(-0.28, 2.38, 1.05), 0.015, mat_wood_dark, 6)
	LowPoly.beam(g, Vector3(0.28, 2.70, 1.05), Vector3(0.28, 2.38, 1.05), 0.015, mat_wood_dark, 6)
	LowPoly.box(g, Vector3(0, 2.08, 1.05), Vector3(1.05, 0.55, 0.07), mat_wood)
	LowPoly.label3d(g, text, Vector3(0, 2.08, 1.10), 0.0042, 72, Color(0.96, 0.90, 0.72))

func _puff(parent: Node, pos: Vector3, amount: int, lifetime: float, velocity: float, mesh_radius: float, material: Material, spread: float = 32.0, gravity_up: float = 0.35) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = lifetime
	p.explosiveness = 0.15
	p.randomness = 0.85
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.28
	p.direction = Vector3(0, 1, 0)
	p.spread = spread
	p.gravity = Vector3(0, gravity_up, 0)
	p.initial_velocity_min = velocity * 0.65
	p.initial_velocity_max = velocity
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	var mesh := SphereMesh.new()
	mesh.radius = mesh_radius
	mesh.height = mesh_radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	mesh.material = material
	p.mesh = mesh
	parent.add_child(p)
	return p

# ------------------------------------------------------------------ ground

func _ground() -> void:
	# Far ground base (top at y=0)
	LowPoly.box(self, Vector3(0, -0.26, 0), Vector3(720, 0.5, 720), mat_grass)
	# Village meadow (slightly raised, lighter)
	var meadow := LowPoly.cylinder(self, Vector3(0, 0.015, 6), 82.0, 82.0, 0.05, mat_grass_light, Vector3.ZERO, 40)
	meadow.scale = Vector3(1.0, 1.0, 0.86)
	# Soft colour patches so the grass isn't flat
	for i in range(80):
		var r := _rf(14.0, 52.0)
		var m: Material = mat_grass_dark if i % 2 == 0 else mat_grass_light
		var px := _rf(-200.0, 200.0)
		var pz := _rf(-180.0, 210.0)
		var patch := LowPoly.cylinder(self, Vector3(px, 0.012 + float(i % 5) * 0.004, pz), r, r, 0.04, m, Vector3.ZERO, 18)
		patch.rotation.y = _rf(0.0, TAU)
		patch.scale = Vector3(1.0, 1.0, _rf(0.55, 0.85))

	# Ground collision — the visible ground above is only a mesh; this
	# box (top at y=0) is what the player actually stands on.
	_add_collision(Vector3(0, -0.5, 0), Vector3(720, 1.0, 720))

# ------------------------------------------------------------------ paths & plaza

func _register_path_segment(a: Vector3, b: Vector3, width: float) -> void:
	_path_segments.append([Vector2(a.x, a.z), Vector2(b.x, b.z), width])

func _path(points: Array, width: float, kind: String) -> void:
	for i in range(points.size() - 1):
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		_register_path_segment(a, b, width)
		var dir := b - a
		var length := Vector2(dir.x, dir.z).length()
		var mid := (a + b) * 0.5
		var rot_y := atan2(dir.x, dir.z)
		if kind == "stone":
			LowPoly.box(self, Vector3(mid.x, 0.055, mid.z), Vector3(width, 0.11, length + width * 0.35), mat_path_stone[rng.randi_range(0, 2)], Vector3(0, rot_y, 0))
			_add_collision(Vector3(mid.x, 0.0, mid.z), Vector3(width, 0.22, length + width * 0.35), rot_y)
			# Cobble edging stones
			var perp := Vector3(dir.z, 0, -dir.x).normalized()
			var steps := int(length / 1.7)
			for s in range(steps + 1):
				var t := float(s) / float(maxi(steps, 1))
				var c := a.lerp(b, t)
				for side in [-1.0, 1.0]:
					var ep: Vector3 = c + perp * side * (width * 0.5 + 0.18) + perp * _rf(-0.06, 0.06)
					var stone := LowPoly.sphere(self, Vector3(ep.x, 0.07, ep.z), _rf(0.16, 0.24), mat_path_stone[rng.randi_range(0, 2)], Vector3(1.0, 0.55, 1.0), 8)
					stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:  # dirt with stepping stones
			LowPoly.box(self, Vector3(mid.x, 0.04, mid.z), Vector3(width, 0.08, length + width * 0.3), mat_dirt, Vector3(0, rot_y, 0))
			_add_collision(Vector3(mid.x, 0.0, mid.z), Vector3(width, 0.16, length + width * 0.3), rot_y)
			var perp2 := Vector3(dir.z, 0, -dir.x).normalized()
			var steps2 := int(length / 1.8)
			for s in range(steps2 + 1):
				var t2 := float(s) / float(maxi(steps2, 1))
				var c2 := a.lerp(b, t2) + perp2 * _rf(-0.5, 0.5)
				var st := LowPoly.cylinder(self, Vector3(c2.x, 0.09, c2.z), _rf(0.42, 0.68), _rf(0.48, 0.74), 0.09, mat_path_stone[rng.randi_range(0, 2)], Vector3(0, _rf(0, TAU), 0), 9)
				st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _paths_and_plaza() -> void:
	# Plaza disc with a darker trim ring
	LowPoly.cylinder(self, Vector3(0, 0.06, 0), 10.5, 10.5, 0.12, mat_path_stone[0], Vector3.ZERO, 40)
	LowPoly.cylinder(self, Vector3(0, 0.07, 0), 3.4, 3.4, 0.14, mat_stone_dark, Vector3.ZERO, 24)
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 7.9
	tor.outer_radius = 8.7
	tor.rings = 48
	tor.ring_segments = 6
	tor.material = mat_stone_dark
	ring.mesh = tor
	ring.position = Vector3(0, 0.13, 0)
	ring.scale = Vector3(1.0, 0.35, 1.0)
	add_child(ring)
	_add_cylinder_collision(Vector3(0, 0, 0), 10.5, 0.24)

	# Main street: south gate -> plaza (gentle S-bend)
	_path([Vector3(0, 0, 92), Vector3(0, 0, 70), Vector3(-1.5, 0, 48), Vector3(1.5, 0, 28), Vector3(0, 0, 14)], 5.6, "stone")
	# East-west lanes out of the plaza
	_path([Vector3(-8, 0, 5), Vector3(-26, 0, 3), Vector3(-48, 0, 1), Vector3(-70, 0, -3), Vector3(-84, 0, -7)], 4.4, "stone")
	_path([Vector3(8, 0, 6), Vector3(24, 0, 10), Vector3(44, 0, 18), Vector3(64, 0, 32), Vector3(76, 0, 50)], 4.4, "stone")
	# North lane in front of the plaza houses
	_path([Vector3(-6, 0, -10), Vector3(-18, 0, -12), Vector3(-32, 0, -15)], 4.0, "stone")
	# Dirt branches
	_path([Vector3(6, 0, -8), Vector3(15, 0, -15), Vector3(24, 0, -22), Vector3(31, 0, -28)], 3.4, "dirt")  # to the forge
	_path([Vector3(-1, 0, 46), Vector3(-14, 0, 50), Vector3(-34, 0, 55), Vector3(-54, 0, 58), Vector3(-68, 0, 58)], 3.4, "dirt")  # to vegetable field
	_path([Vector3(31, 0, -28), Vector3(46, 0, -34), Vector3(60, 0, -42), Vector3(70, 0, -48)], 3.0, "dirt")  # to orchard
	# Road south of the gate, running off to the edge of the world
	_path([Vector3(0, 0, 92), Vector3(2, 0, 112), Vector3(-2, 0, 132), Vector3(0, 0, 146)], 5.0, "dirt")

func _well(pos: Vector3) -> void:
	var g := Node3D.new()
	g.position = pos
	add_child(g)
	LowPoly.cylinder(g, Vector3(0, 0.45, 0), 1.05, 1.2, 0.9, mat_stone, Vector3.ZERO, 14)
	LowPoly.cylinder(g, Vector3(0, 0.86, 0), 0.88, 0.88, 0.08, LowPoly.mat(Color(0.10, 0.16, 0.22), 0.2), Vector3.ZERO, 14)  # dark water
	LowPoly.cylinder(g, Vector3(-1.05, 1.35, 0), 0.07, 0.08, 1.9, mat_wood_dark)
	LowPoly.cylinder(g, Vector3(1.05, 1.35, 0), 0.07, 0.08, 1.9, mat_wood_dark)
	LowPoly.cylinder(g, Vector3(0, 2.15, 0), 0.06, 0.06, 2.3, mat_wood, Vector3(0, 0, PI / 2.0))  # crank axle (along X)
	LowPoly.cylinder(g, Vector3(1.25, 2.15, 0), 0.035, 0.035, 0.55, mat_wood_dark, Vector3(PI / 2.0, 0, 0))  # handle
	LowPoly.cylinder(g, Vector3(0, 1.75, 0), 0.015, 0.015, 0.8, mat_wood_dark, Vector3.ZERO, 6)  # rope
	LowPoly.cylinder(g, Vector3(0, 1.28, 0), 0.17, 0.13, 0.28, mat_wood)  # bucket
	LowPoly.gable_roof(g, Vector3(0, 2.32, 0), 3.1, 0.85, 2.2, LowPoly.mat(Color(0.55, 0.28, 0.20)))
	_add_collision(pos + Vector3(0, 0.6, 0), Vector3(2.3, 1.2, 2.3))
	_add_blocker(pos, 2.2)

# ------------------------------------------------------------------ buildings

func _house(spec: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = str(spec.get("name", "House"))
	root.position = Vector3(float(spec["x"]), 0, float(spec["z"]))
	root.rotation.y = float(spec.get("rot", 0.0))
	add_child(root)

	var w := float(spec.get("w", 6.0))
	var d := float(spec.get("d", 5.0))
	var h := float(spec.get("h", 3.0))
	var floors := int(spec.get("floors", 1))
	var roof_h := float(spec.get("roof_h", 1.8))
	var timber := bool(spec.get("timber", true))
	var wall_mat := LowPoly.mat(spec.get("wall", Color(0.92, 0.86, 0.72)))
	var roof_mat := LowPoly.mat(spec.get("roof", Color(0.62, 0.30, 0.22)))
	var shutter_mat: Material = mat_shutters[int(spec.get("shutter", 0)) % mat_shutters.size()]

	LowPoly.box(root, Vector3(0, 0.18, 0), Vector3(w + 0.35, 0.36, d + 0.35), mat_stone_dark)  # foundation
	var floor_h := h / float(floors)
	for f in range(floors):
		var inset := float(f) * 0.35
		var cw := w - inset
		var cd := d - inset
		var y0 := 0.32 + float(f) * floor_h
		LowPoly.box(root, Vector3(0, y0 + floor_h * 0.5, 0), Vector3(cw, floor_h, cd), wall_mat)
		if timber:
			var beam_y := y0 + floor_h * 0.55
			for sz in [-1.0, 1.0]:
				LowPoly.box(root, Vector3(0, beam_y, sz * (cd * 0.5 + 0.03)), Vector3(cw + 0.06, 0.15, 0.06), mat_wood_dark)
			for sx in [-1.0, 1.0]:
				LowPoly.box(root, Vector3(sx * (cw * 0.32), beam_y, 0), Vector3(0.15, floor_h, cd + 0.06), mat_wood_dark)
				for sz in [-1.0, 1.0]:
					LowPoly.box(root, Vector3(sx * (cw * 0.5 - 0.10), y0 + floor_h * 0.5, sz * (cd * 0.5 + 0.03)), Vector3(0.18, floor_h, 0.06), mat_wood_dark)
		# Windows (front pair) + shutters + flower boxes
		if floor_h > 1.5:
			for wx in [-cw * 0.27, cw * 0.27]:
				var wy := y0 + floor_h * 0.62
				var wz := cd * 0.5
				if f == 0 and absf(wx - float(spec.get("door_x", -cw * 0.24))) < 1.1:
					continue  # keep the door window clear
				LowPoly.box(root, Vector3(wx, wy, wz + 0.035), Vector3(0.66, 0.76, 0.08), mat_wood_dark)
				LowPoly.box(root, Vector3(wx, wy, wz + 0.055), Vector3(0.50, 0.60, 0.06), mat_glass)
				LowPoly.box(root, Vector3(wx - 0.45, wy, wz + 0.045), Vector3(0.20, 0.68, 0.04), shutter_mat)
				LowPoly.box(root, Vector3(wx + 0.45, wy, wz + 0.045), Vector3(0.20, 0.68, 0.04), shutter_mat)
				LowPoly.box(root, Vector3(wx, wy - 0.48, wz + 0.12), Vector3(0.72, 0.13, 0.20), mat_wood)
				for k in range(3):
					LowPoly.sphere(root, Vector3(wx - 0.22 + float(k) * 0.22, wy - 0.36, wz + 0.14), 0.07, mat_leaf if k != 1 else LowPoly.mat(Color(0.85, 0.35, 0.45)), Vector3.ONE, 8)
			# One side window per floor
			LowPoly.box(root, Vector3(cw * 0.5 + 0.035, y0 + floor_h * 0.62, 0), Vector3(0.08, 0.70, 0.62), mat_wood_dark)
			LowPoly.box(root, Vector3(cw * 0.5 + 0.055, y0 + floor_h * 0.62, 0), Vector3(0.06, 0.54, 0.46), mat_glass)
			LowPoly.box(root, Vector3(-cw * 0.5 - 0.035, y0 + floor_h * 0.62, 0), Vector3(0.08, 0.70, 0.62), mat_wood_dark)
			LowPoly.box(root, Vector3(-cw * 0.5 - 0.055, y0 + floor_h * 0.62, 0), Vector3(0.06, 0.54, 0.46), mat_glass)

	# Door + step (ground floor, front = local +Z)
	var door_x := float(spec.get("door_x", -w * 0.24))
	LowPoly.box(root, Vector3(door_x, 1.10, d * 0.5 + 0.045), Vector3(0.90, 1.60, 0.09), mat_wood_dark)
	LowPoly.box(root, Vector3(door_x, 1.98, d * 0.5 + 0.06), Vector3(1.15, 0.16, 0.12), mat_wood)
	LowPoly.sphere(root, Vector3(door_x + 0.30, 1.05, d * 0.5 + 0.12), 0.045, LowPoly.mat(Color(0.92, 0.72, 0.30), 0.35, 0.8), Vector3.ONE, 8)
	LowPoly.box(root, Vector3(door_x, 0.22, d * 0.5 + 0.35), Vector3(1.25, 0.16, 0.65), mat_stone)

	# Porch
	if bool(spec.get("porch", false)):
		var pz := d * 0.5
		LowPoly.cylinder(root, Vector3(door_x - 0.95, 1.20, pz + 1.15), 0.06, 0.07, 2.4, mat_wood_dark)
		LowPoly.cylinder(root, Vector3(door_x + 0.95, 1.20, pz + 1.15), 0.06, 0.07, 2.4, mat_wood_dark)
		LowPoly.box(root, Vector3(door_x, 2.48, pz + 0.62), Vector3(2.5, 0.09, 1.5), roof_mat, Vector3(0.18, 0, 0))

	# Roof on the top floor + chimney
	var top_w := w - float(floors - 1) * 0.35
	var top_d := d - float(floors - 1) * 0.35
	var roof_y := 0.32 + h
	LowPoly.gable_roof(root, Vector3(0, roof_y, 0), top_w + 0.85, roof_h, top_d + 0.85, roof_mat)
	var chim_x := top_w * 0.24
	var surf_y := roof_h * (1.0 - absf(chim_x) / (top_w * 0.5))
	LowPoly.box(root, Vector3(chim_x, roof_y + surf_y + 0.30, top_d * 0.16), Vector3(0.55, 1.5, 0.55), mat_stone)
	LowPoly.box(root, Vector3(chim_x, roof_y + surf_y + 1.02, top_d * 0.16), Vector3(0.78, 0.16, 0.78), mat_stone_dark)

	# Yard props (deterministic per house position)
	var side := 1.0 if root.position.x + root.position.z >= 0.0 else -1.0
	_barrel(root, Vector3(side * (w * 0.5 + 0.75), 0, d * 0.28), _rf(0.9, 1.05), _rf(0, TAU))
	_crate(root, Vector3(side * (w * 0.5 + 0.85), 0, -d * 0.22), _rf(0.55, 0.75), _rf(0, TAU))
	if rng.randf() < 0.6:
		_woodpile(root, Vector3(-side * (w * 0.5 + 0.95), 0, -d * 0.1), _rf(-0.3, 0.3))

	_add_collision(root.position + Vector3(0, (h + roof_h) * 0.5, 0), Vector3(w, h + roof_h, d), root.rotation.y)
	_add_blocker(root.position, maxf(w, d) * 0.62 + 1.4)
	_register_path_segment(root.position + Vector3(-w, 0, 0), root.position + Vector3(w, 0, 0), 0.1)  # rough footprint guard for scatter
	return root

func _buildings() -> void:
	var plaster := Color(0.93, 0.87, 0.73)
	var plaster2 := Color(0.90, 0.80, 0.64)
	var stone_wall := Color(0.72, 0.68, 0.60)
	var roof_red := Color(0.62, 0.30, 0.22)
	var roof_brown := Color(0.50, 0.34, 0.22)
	var roof_blue := Color(0.38, 0.42, 0.52)
	var specs: Array = [
		# West side of the main street (fronts face east)
		{"name": "Cottage W1", "x": -11, "z": 26, "rot": PI / 2.0, "w": 6.5, "d": 5.5, "h": 3.1, "roof_h": 1.9, "wall": plaster, "roof": roof_red, "shutter": 0},
		{"name": "Cottage W2", "x": -12, "z": 44, "rot": PI / 2.0, "w": 7.0, "d": 6.0, "h": 3.4, "roof_h": 2.1, "wall": plaster2, "roof": roof_brown, "shutter": 2, "porch": true},
		{"name": "Cottage W3", "x": -11, "z": 62, "rot": PI / 2.0, "w": 6.0, "d": 5.2, "h": 3.0, "roof_h": 1.8, "wall": stone_wall, "roof": roof_blue, "shutter": 1, "timber": false},
		# East side of the main street (fronts face west)
		{"name": "Cottage E1", "x": 11, "z": 34, "rot": -PI / 2.0, "w": 6.5, "d": 5.5, "h": 3.2, "roof_h": 1.9, "wall": plaster2, "roof": roof_brown, "shutter": 1},
		{"name": "House E2", "x": 12, "z": 52, "rot": -PI / 2.0, "w": 7.2, "d": 6.0, "h": 5.6, "floors": 2, "roof_h": 2.0, "wall": plaster, "roof": roof_red, "shutter": 0},
		{"name": "Cottage E3", "x": 11, "z": 69, "rot": -PI / 2.0, "w": 6.0, "d": 5.0, "h": 3.0, "roof_h": 1.7, "wall": plaster, "roof": roof_brown, "shutter": 3, "door_x": 1.3},
		# North side of the plaza (fronts face south)
		{"name": "House N1", "x": -6, "z": -17, "rot": 0.0, "w": 6.4, "d": 5.4, "h": 3.2, "roof_h": 1.9, "wall": plaster, "roof": roof_blue, "shutter": 1, "door_x": 1.4},
		{"name": "House N2", "x": 7, "z": -17, "rot": 0.0, "w": 6.8, "d": 5.6, "h": 3.3, "roof_h": 2.0, "wall": plaster2, "roof": roof_red, "shutter": 2, "porch": true},
		# West lane
		{"name": "Cottage WL1", "x": -27, "z": -5, "rot": 0.15, "w": 6.2, "d": 5.4, "h": 3.1, "roof_h": 1.8, "wall": plaster, "roof": roof_brown, "shutter": 0},
		{"name": "Cottage WL2", "x": -40, "z": -7, "rot": -0.1, "w": 6.6, "d": 5.6, "h": 3.3, "roof_h": 2.0, "wall": stone_wall, "roof": roof_red, "shutter": 3, "timber": false},
		# South-west, near the farm path
		{"name": "Farm Cottage", "x": -23, "z": 40, "rot": PI / 2.0 - 0.2, "w": 6.4, "d": 5.4, "h": 3.1, "roof_h": 1.9, "wall": plaster2, "roof": roof_brown, "shutter": 2},
		# East lane / forge approach
		{"name": "Cottage EL1", "x": 27, "z": 17, "rot": 0.0, "w": 6.2, "d": 5.4, "h": 3.1, "roof_h": 1.8, "wall": plaster, "roof": roof_red, "shutter": 0},
		{"name": "Cottage EL2", "x": 38, "z": 26, "rot": PI, "w": 6.6, "d": 5.8, "h": 3.4, "roof_h": 2.0, "wall": plaster2, "roof": roof_blue, "shutter": 1, "porch": true},
		{"name": "House NE1", "x": 27, "z": -9, "rot": -PI / 2.0, "w": 6.4, "d": 5.4, "h": 3.2, "roof_h": 1.9, "wall": stone_wall, "roof": roof_brown, "shutter": 3, "timber": false},
	]
	for spec in specs:
		_house(spec)

	# --- The Inn (two-storey, plaza north-west) with hanging sign ---
	var inn := _house({"name": "Inn", "x": -16, "z": -16, "rot": 0.35, "w": 9.0, "d": 7.0, "h": 6.0, "floors": 2, "roof_h": 2.3, "wall": plaster, "roof": roof_brown, "shutter": 2, "porch": true, "door_x": 0.0})
	_hanging_sign(inn, Vector3(5.2, 0, 4.4), 0.0, "INN")

	# --- General store (future shop building, east of the plaza) ---
	var store := _house({"name": "General Store", "x": 21, "z": 0, "rot": -PI / 2.0, "w": 7.5, "d": 6.0, "h": 3.6, "roof_h": 2.0, "wall": plaster2, "roof": roof_blue, "shutter": 1, "door_x": 0.0})
	# Striped awning on the front (local +Z)
	var awn_y := 2.62
	var awn_z := 3.0 + 0.85
	LowPoly.box(store, Vector3(0, awn_y, awn_z), Vector3(6.4, 0.09, 1.85), LowPoly.mat(Color(0.68, 0.30, 0.24)), Vector3(0.32, 0, 0))
	for i in range(6):
		var sx := -2.7 + float(i) * 1.08
		var sm: Material = LowPoly.mat(Color(0.93, 0.87, 0.72)) if i % 2 == 0 else LowPoly.mat(Color(0.68, 0.30, 0.24))
		LowPoly.box(store, Vector3(sx, awn_y + 0.06, awn_z), Vector3(0.54, 0.035, 1.88), sm, Vector3(0.32, 0, 0))
	LowPoly.cylinder(store, Vector3(-2.95, 1.18, awn_z + 0.72), 0.055, 0.065, 2.36, mat_wood_dark)
	LowPoly.cylinder(store, Vector3(2.95, 1.18, awn_z + 0.72), 0.055, 0.065, 2.36, mat_wood_dark)
	LowPoly.box(store, Vector3(0, 3.35, 3.06), Vector3(4.4, 0.62, 0.09), mat_wood_dark)
	LowPoly.label3d(store, "GENERAL STORE", Vector3(0, 3.35, 3.14), 0.0042, 72, Color(0.96, 0.90, 0.72))
	_crate(store, Vector3(-2.2, 0, 4.6), 0.7, 0.3)
	_barrel(store, Vector3(-3.1, 0, 4.3), 1.0, 0.5)
	_crate(store, Vector3(2.6, 0, 4.5), 0.6, -0.2)

	# --- Barn + silo on the east fields side ---
	var barn := _house({"name": "Barn", "x": 54, "z": 38, "rot": -0.45, "w": 9.5, "d": 7.5, "h": 3.8, "roof_h": 2.6, "wall": Color(0.62, 0.26, 0.20), "roof": Color(0.42, 0.34, 0.28), "shutter": 3, "timber": false, "door_x": 0.0})
	LowPoly.box(barn, Vector3(0, 1.55, 3.81), Vector3(3.6, 2.9, 0.12), mat_wood_dark)
	for sgn in [-0.6, 0.6]:
		LowPoly.box(barn, Vector3(0, 1.55, 3.90), Vector3(3.3, 0.20, 0.05), mat_wood_light, Vector3(0, 0, sgn))
	var silo := Node3D.new()
	silo.position = Vector3(6.9, 0, 0.6)
	barn.add_child(silo)
	LowPoly.cylinder(silo, Vector3(0, 3.1, 0), 1.25, 1.3, 6.2, LowPoly.mat(Color(0.80, 0.79, 0.75), 0.6, 0.3), Vector3.ZERO, 16)
	for by in [1.6, 3.1, 4.6]:
		LowPoly.cylinder(silo, Vector3(0, by, 0), 1.31, 1.31, 0.12, mat_stone_dark, Vector3.ZERO, 16)
	LowPoly.cone(silo, Vector3(0, 6.9, 0), 1.55, 1.4, LowPoly.mat(Color(0.62, 0.30, 0.22)), Vector3.ZERO, 16)

	_watchtower(Vector3(9.5, 0, 66))

func _watchtower(pos: Vector3) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation.y = 0.35
	add_child(g)
	var foot := [[-1.3, -1.3], [1.3, -1.3], [-1.3, 1.3], [1.3, 1.3]]
	var top := [[-0.95, -0.95], [0.95, -0.95], [-0.95, 0.95], [0.95, 0.95]]
	for i in range(4):
		LowPoly.beam(g, Vector3(foot[i][0], 0, foot[i][1]), Vector3(top[i][0], 4.6, top[i][1]), 0.11, mat_wood_dark)
	# Cross braces
	LowPoly.beam(g, Vector3(-1.22, 1.1, 1.22), Vector3(0.95, 3.4, 0.95), 0.055, mat_wood)
	LowPoly.beam(g, Vector3(1.22, 1.1, 1.22), Vector3(-0.95, 3.4, 0.95), 0.055, mat_wood)
	LowPoly.beam(g, Vector3(1.22, 1.1, -1.22), Vector3(-0.95, 3.4, -0.95), 0.055, mat_wood)
	LowPoly.beam(g, Vector3(-1.22, 1.1, -1.22), Vector3(0.95, 3.4, -0.95), 0.055, mat_wood)
	LowPoly.box(g, Vector3(0, 4.68, 0), Vector3(3.5, 0.18, 3.5), mat_wood)  # platform
	# Railing (gap on the south/ladder side)
	for sz in [-1.0, 1.0]:
		LowPoly.box(g, Vector3(0, 5.45, sz * 1.65), Vector3(3.4, 0.09, 0.09), mat_wood_dark)
	for sx in [-1.0, 1.0]:
		LowPoly.box(g, Vector3(sx * 1.65, 5.45, 0), Vector3(0.09, 0.09, 3.4), mat_wood_dark)
	for sx in [-1.55, -0.55, 0.55, 1.55]:
		LowPoly.cylinder(g, Vector3(sx, 5.15, 1.65), 0.045, 0.045, 0.7, mat_wood_dark)
	# Ladder up the south face
	LowPoly.beam(g, Vector3(-0.32, 0, 1.78), Vector3(-0.32, 4.7, 1.72), 0.04, mat_wood_dark)
	LowPoly.beam(g, Vector3(0.32, 0, 1.78), Vector3(0.32, 4.7, 1.72), 0.04, mat_wood_dark)
	for i in range(9):
		var ly := 0.45 + float(i) * 0.48
		LowPoly.cylinder(g, Vector3(0, ly, 1.76), 0.032, 0.032, 0.64, mat_wood_light, Vector3(0, 0, PI / 2.0), 8)
	# Pyramid roof on corner posts
	for sx in [-1.45, 1.45]:
		for sz in [-1.45, 1.45]:
			LowPoly.cylinder(g, Vector3(sx, 5.35, sz), 0.055, 0.065, 1.4, mat_wood_dark)
	LowPoly.cone(g, Vector3(0, 6.75, 0), 2.9, 1.7, LowPoly.mat(Color(0.62, 0.30, 0.22)), Vector3(0, PI / 4.0, 0), 4)
	LowPoly.sphere(g, Vector3(0, 7.75, 0), 0.14, mat_wood_dark, Vector3.ONE, 8)
	_add_collision(pos + Vector3(0, 2.4, 0), Vector3(3.1, 4.8, 3.1), g.rotation.y)
	_add_blocker(pos, 2.6)

# ------------------------------------------------------------------ blacksmith

func _blacksmith_area() -> void:
	var root := Node3D.new()
	root.name = "BlacksmithForge"
	root.position = Vector3(36, 0, -34)
	root.rotation.y = -0.69  # front (+Z local) faces the forge path / NPC spot
	add_child(root)
	var roof_mat := LowPoly.mat(Color(0.40, 0.33, 0.28))
	var coal_mat := LowPoly.mat(Color(0.08, 0.08, 0.09))

	LowPoly.box(root, Vector3(0, 0.09, 0), Vector3(9.0, 0.18, 7.0), mat_stone)  # floor slab
	LowPoly.box(root, Vector3(0, 1.45, -2.85), Vector3(7.6, 2.9, 0.5), mat_stone_dark)  # back wall
	LowPoly.box(root, Vector3(-3.55, 1.05, -1.3), Vector3(0.45, 2.1, 3.4), mat_stone_dark)  # side walls
	LowPoly.box(root, Vector3(3.55, 1.05, -1.3), Vector3(0.45, 2.1, 3.4), mat_stone_dark)
	# Lean-to roof sloping down toward the front (+Z edge lower)
	LowPoly.box(root, Vector3(0, 3.45, 0.1), Vector3(9.6, 0.16, 7.6), roof_mat, Vector3(0.16, 0, 0))
	for sx in [-4.2, 4.2]:
		LowPoly.cylinder(root, Vector3(sx, 1.55, 3.35), 0.11, 0.13, 3.1, mat_wood_dark)

	# Forge hearth with glowing coals
	LowPoly.box(root, Vector3(-1.6, 0.72, -2.05), Vector3(2.6, 1.25, 1.35), mat_stone)
	LowPoly.box(root, Vector3(-1.6, 0.82, -1.36), Vector3(1.25, 0.62, 0.10), coal_mat)
	var ember_mats := [LowPoly.emissive(Color(1.0, 0.45, 0.10), 2.2), LowPoly.emissive(Color(1.0, 0.65, 0.15), 1.8), LowPoly.emissive(Color(0.9, 0.25, 0.05), 1.6)]
	for i in range(6):
		LowPoly.sphere(root, Vector3(-1.6 + _rf(-0.42, 0.42), 0.62 + _rf(0, 0.10), -1.30), _rf(0.10, 0.17), ember_mats[i % 3], Vector3(1.0, 0.7, 1.0), 8)
	# Chimney through the roof + cap
	LowPoly.box(root, Vector3(-1.6, 3.6, -2.35), Vector3(0.95, 3.4, 0.95), mat_stone_dark)
	LowPoly.box(root, Vector3(-1.6, 5.35, -2.35), Vector3(1.25, 0.18, 1.25), mat_stone)
	# Smoke + floating embers
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.albedo_color = Color(0.62, 0.62, 0.64, 0.38)
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_puff(root, Vector3(-1.6, 5.55, -2.35), 12, 3.6, 1.15, 0.26, smoke_mat, 26.0, 0.32)
	_puff(root, Vector3(-1.6, 1.35, -1.25), 10, 1.25, 0.55, 0.035, ember_mats[1], 40.0, 0.55)
	# Fire light (flickers in _process)
	var fire := OmniLight3D.new()
	fire.position = Vector3(-1.6, 1.25, -0.85)
	fire.light_color = Color(1.0, 0.55, 0.22)
	fire.light_energy = 1.5
	fire.omni_range = 6.0
	fire.shadow_enabled = false
	root.add_child(fire)
	_flicker_lights.append({"light": fire, "base": 1.5, "phase": _rf(0, 6.28)})

	# Anvil on a stump
	var anvil := Node3D.new()
	anvil.position = Vector3(1.1, 0, 0.7)
	anvil.rotation.y = 0.5
	root.add_child(anvil)
	var steel_dark := LowPoly.mat(Color(0.32, 0.34, 0.38), 0.4, 0.8)
	LowPoly.cylinder(anvil, Vector3(0, 0.28, 0), 0.38, 0.46, 0.56, mat_wood_dark, Vector3.ZERO, 12)
	LowPoly.box(anvil, Vector3(0, 0.65, 0), Vector3(0.55, 0.18, 0.35), steel_dark)
	LowPoly.box(anvil, Vector3(0, 0.84, 0), Vector3(0.30, 0.22, 0.25), steel_dark)
	LowPoly.box(anvil, Vector3(0, 1.04, 0), Vector3(1.05, 0.22, 0.34), steel_dark)
	LowPoly.cone(anvil, Vector3(0.74, 1.04, 0), 0.11, 0.45, steel_dark, Vector3(0, 0, -PI / 2.0), 10)

	# Workbench with tools and ingots
	var bench := Node3D.new()
	bench.position = Vector3(3.0, 0, -1.1)
	bench.rotation.y = -0.2
	root.add_child(bench)
	LowPoly.box(bench, Vector3(0, 0.95, 0), Vector3(2.5, 0.12, 1.05), mat_wood)
	for sx in [-1.1, 1.1]:
		for sz in [-0.42, 0.42]:
			LowPoly.box(bench, Vector3(sx, 0.45, sz), Vector3(0.12, 0.9, 0.12), mat_wood_dark)
	LowPoly.box(bench, Vector3(-0.7, 1.06, 0.1), Vector3(0.42, 0.10, 0.14), steel_dark, Vector3(0, 0.4, 0))  # ingots
	LowPoly.box(bench, Vector3(-0.62, 1.16, 0.12), Vector3(0.42, 0.10, 0.14), LowPoly.mat(Color(0.85, 0.65, 0.30), 0.35, 0.85), Vector3(0, 0.15, 0))
	LowPoly.box(bench, Vector3(0.45, 1.05, -0.15), Vector3(0.95, 0.035, 0.09), steel_dark, Vector3(0, -0.3, 0))  # blade blank
	LowPoly.cylinder(bench, Vector3(0.85, 1.05, 0.25), 0.025, 0.025, 0.5, mat_wood_dark, Vector3(PI / 2.0, 0, 0.5), 8)  # hammer handle

	# Weapon rack with leaning swords (front-left)
	var rack := Node3D.new()
	rack.position = Vector3(-3.3, 0, 1.7)
	rack.rotation.y = 0.25
	root.add_child(rack)
	LowPoly.cylinder(rack, Vector3(-1.1, 0.85, 0), 0.055, 0.065, 1.7, mat_wood_dark)
	LowPoly.cylinder(rack, Vector3(1.1, 0.85, 0), 0.055, 0.065, 1.7, mat_wood_dark)
	LowPoly.cylinder(rack, Vector3(0, 1.62, 0), 0.05, 0.05, 2.4, mat_wood, Vector3(0, 0, PI / 2.0), 8)
	for i in range(3):
		var sw := Node3D.new()
		sw.position = Vector3(-0.65 + float(i) * 0.65, 0.95, 0.22)
		sw.rotation.x = -0.20
		rack.add_child(sw)
		LowPoly.cylinder(sw, Vector3(0, -0.55, 0), 0.022, 0.022, 0.20, mat_wood_dark)
		LowPoly.box(sw, Vector3(0, -0.42, 0), Vector3(0.18, 0.035, 0.045), LowPoly.mat(Color(0.92, 0.72, 0.30), 0.35, 0.85))
		LowPoly.box(sw, Vector3(0, 0.02, 0), Vector3(0.075, 0.85, 0.02), steel_dark)

	# Quench trough, coal pile, clutter
	LowPoly.box(root, Vector3(2.9, 0.28, 1.7), Vector3(1.6, 0.55, 0.7), mat_wood_dark)
	LowPoly.box(root, Vector3(2.9, 0.54, 1.7), Vector3(1.42, 0.06, 0.54), LowPoly.mat(Color(0.30, 0.50, 0.68), 0.15))
	for i in range(7):
		LowPoly.sphere(root, Vector3(-3.5 + _rf(-0.5, 0.5), 0.16, -0.9 + _rf(-0.4, 0.4)), _rf(0.16, 0.28), coal_mat, Vector3(1.0, 0.7, 1.0), 8)
	_barrel(root, Vector3(4.1, 0, 0.4), 1.0, 0.4)
	_crate(root, Vector3(-4.3, 0, 2.6), 0.75, 0.4)
	_woodpile(root, Vector3(4.4, 0, -2.2), 0.9)

	# Hanging sign by the entrance
	var sign_g := Node3D.new()
	sign_g.position = Vector3(4.7, 0, 3.1)
	root.add_child(sign_g)
	LowPoly.cylinder(sign_g, Vector3(0, 1.5, 0), 0.06, 0.075, 3.0, mat_wood_dark)
	LowPoly.beam(sign_g, Vector3(0, 2.75, 0), Vector3(-1.15, 2.75, 0), 0.045, mat_wood_dark)
	LowPoly.beam(sign_g, Vector3(-1.0, 2.73, -0.25), Vector3(-1.0, 2.42, -0.25), 0.015, mat_wood_dark, 6)
	LowPoly.beam(sign_g, Vector3(-1.0, 2.73, 0.25), Vector3(-1.0, 2.42, 0.25), 0.015, mat_wood_dark, 6)
	LowPoly.box(sign_g, Vector3(-1.0, 2.12, 0), Vector3(0.07, 0.55, 1.5), mat_wood)
	LowPoly.label3d(sign_g, "BLACKSMITH", Vector3(-1.05, 2.12, 0), 0.0038, 72, Color(0.96, 0.90, 0.72), -PI / 2.0)

	# Colliders (walls, hearth, bench, anvil area)
	_local_collision(root, Vector3(0, 1.45, -2.85), Vector3(7.6, 2.9, 0.6))
	_local_collision(root, Vector3(-3.55, 1.05, -1.3), Vector3(0.55, 2.1, 3.5))
	_local_collision(root, Vector3(3.55, 1.05, -1.3), Vector3(0.55, 2.1, 3.5))
	_local_collision(root, Vector3(-1.6, 0.72, -2.05), Vector3(2.7, 1.4, 1.5))
	_local_collision(root, Vector3(3.0, 0.5, -1.1), Vector3(2.6, 1.0, 1.1))
	_add_blocker(root.position, 5.2)

	# Low yard fence with a gap where the path arrives (world space)
	var basis_y := Basis(Vector3.UP, root.rotation.y)
	var yard_local := [Vector3(-4.9, 0, 3.9), Vector3(-4.9, 0, 0.5), Vector3(-4.9, 0, -3.4), Vector3(4.9, 0, -3.4), Vector3(4.9, 0, 3.9)]
	var yard_world: Array = []
	for p in yard_local:
		yard_world.append(root.position + basis_y * p)
	var gate_world := root.position + basis_y * Vector3(0, 0, 3.9)
	_build_fence_run(yard_world, false, [Vector2(gate_world.x, gate_world.z)])

# ------------------------------------------------------------------ stalls & lamps

func _stall(pos: Vector3, rot_y: float, canopy_color: Color, kind: int) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation.y = rot_y
	add_child(g)
	for sx in [-1.4, 1.4]:
		for sz in [-0.85, 0.85]:
			LowPoly.cylinder(g, Vector3(sx, 1.1, sz), 0.05, 0.06, 2.2, mat_wood_dark)
	LowPoly.box(g, Vector3(0, 0.92, 0), Vector3(3.2, 0.10, 1.9), mat_wood)  # counter top
	LowPoly.box(g, Vector3(0, 0.45, 0.88), Vector3(3.2, 0.85, 0.08), mat_wood_light)  # front panel
	var canopy_mat := LowPoly.mat(canopy_color)
	LowPoly.box(g, Vector3(0, 2.32, 0), Vector3(3.7, 0.07, 2.4), canopy_mat, Vector3(0.18, 0, 0))
	for i in range(5):
		LowPoly.box(g, Vector3(-1.45 + float(i) * 0.72, 2.38, 0), Vector3(0.36, 0.03, 2.42), LowPoly.mat(Color(0.94, 0.89, 0.74)), Vector3(0.18, 0, 0))
	# Goods by stall "kind" (future shop spots — no interaction yet)
	if kind == 0:  # apples & produce crates
		_crate(g, Vector3(-0.95, 0.97, 0.25), 0.62, 0.15)
		_crate(g, Vector3(0.1, 0.97, -0.3), 0.62, -0.1)
		for i in range(6):
			LowPoly.sphere(g, Vector3(-0.95 + _rf(-0.18, 0.18), 1.68, 0.25 + _rf(-0.15, 0.15)), 0.09, LowPoly.mat(Color(0.78, 0.20, 0.16)), Vector3.ONE, 8)
			LowPoly.sphere(g, Vector3(0.1 + _rf(-0.18, 0.18), 1.68, -0.3 + _rf(-0.15, 0.15)), 0.09, LowPoly.mat(Color(0.55, 0.75, 0.25)), Vector3.ONE, 8)
	elif kind == 1:  # cloth rolls
		for i in range(4):
			var cols := [Color(0.65, 0.25, 0.30), Color(0.30, 0.42, 0.65), Color(0.85, 0.65, 0.30), Color(0.40, 0.55, 0.30)]
			LowPoly.cylinder(g, Vector3(-1.0 + float(i) * 0.62, 1.12, 0.25), 0.13, 0.13, 1.5, LowPoly.mat(cols[i]), Vector3(0, 0, PI / 2.0), 12)
	elif kind == 2:  # bread & baskets
		for i in range(5):
			var loaf := LowPoly.sphere(g, Vector3(-1.1 + float(i) * 0.55, 1.08, -0.2), 0.16, LowPoly.mat(Color(0.82, 0.60, 0.34)), Vector3(1.5, 0.8, 1.0), 10)
			loaf.rotation.y = _rf(0, TAU)
		LowPoly.cylinder(g, Vector3(1.25, 1.12, 0.35), 0.22, 0.17, 0.30, mat_wood_light)
	else:  # pots
		for i in range(4):
			var pot_col: Color = [Color(0.70, 0.38, 0.22), Color(0.45, 0.55, 0.48), Color(0.62, 0.48, 0.30), Color(0.50, 0.30, 0.35)][i]
			LowPoly.cylinder(g, Vector3(-1.05 + float(i) * 0.68, 1.17, 0.20), 0.17, 0.23, 0.42, LowPoly.mat(pot_col))
	_add_collision(pos + Vector3(0, 0.8, 0), Vector3(3.3, 1.6, 2.0), rot_y)
	_add_blocker(pos, 2.6)

func _lamp(pos: Vector3, with_light: bool = false) -> void:
	var g := Node3D.new()
	g.position = pos
	add_child(g)
	LowPoly.cylinder(g, Vector3(0, 0.18, 0), 0.20, 0.26, 0.36, mat_stone_dark)
	LowPoly.cylinder(g, Vector3(0, 1.75, 0), 0.05, 0.07, 3.2, LowPoly.mat(Color(0.16, 0.15, 0.16), 0.5, 0.4))
	LowPoly.box(g, Vector3(0, 3.42, 0), Vector3(0.34, 0.44, 0.34), LowPoly.mat(Color(0.16, 0.15, 0.16), 0.5, 0.4))
	LowPoly.box(g, Vector3(0, 3.42, 0), Vector3(0.24, 0.32, 0.24), LowPoly.emissive(Color(1.0, 0.82, 0.45), 1.1))
	LowPoly.cone(g, Vector3(0, 3.78, 0), 0.34, 0.28, LowPoly.mat(Color(0.16, 0.15, 0.16), 0.5, 0.4), Vector3.ZERO, 4).rotation.y = PI / 4.0
	if with_light:
		var l := OmniLight3D.new()
		l.position = Vector3(0, 3.4, 0)
		l.light_color = Color(1.0, 0.82, 0.5)
		l.light_energy = 0.55
		l.omni_range = 7.0
		l.shadow_enabled = false
		g.add_child(l)
	_add_collision(pos + Vector3(0, 1.0, 0), Vector3(0.5, 2.0, 0.5))
	_add_blocker(pos, 0.9)

func _stalls_and_lamps() -> void:
	# Market stalls (future NPC spots) tucked between the plaza exits
	var stall_data := [
		[Vector3(6.5, 0, -6.0), Color(0.68, 0.30, 0.24), 0],
		[Vector3(-6.5, 0, -6.0), Color(0.30, 0.42, 0.65), 1],
		[Vector3(6.5, 0, 6.5), Color(0.85, 0.55, 0.22), 2],
		[Vector3(-6.5, 0, 6.5), Color(0.40, 0.55, 0.30), 3],
	]
	for sd in stall_data:
		var p: Vector3 = sd[0]
		var face := Vector2(-p.x, -p.z).normalized()
		_stall(p, atan2(face.x, face.y), sd[1], int(sd[2]))
	# Lamps around the plaza and along the main street
	_lamp(Vector3(8.5, 0, -8.5), true)
	_lamp(Vector3(-8.5, 0, -8.5))
	_lamp(Vector3(8.5, 0, 8.5))
	_lamp(Vector3(-8.5, 0, 8.5))
	_lamp(Vector3(-4.2, 0, 34))
	_lamp(Vector3(4.4, 0, 52))
	_lamp(Vector3(-4.0, 0, 66))
	# Crossroads signpost south-east of the well
	var sp := Node3D.new()
	sp.position = Vector3(6.8, 0, 11.5)
	add_child(sp)
	LowPoly.cylinder(sp, Vector3(0, 1.3, 0), 0.07, 0.09, 2.6, mat_wood_dark)
	LowPoly.sphere(sp, Vector3(0, 2.68, 0), 0.11, mat_wood_dark, Vector3.ONE, 10)
	var signs := [
		[0.85, "Blacksmith", Vector3(0.55, 2.30, 0.10)],
		[-1.85, "Fields", Vector3(-0.55, 2.02, -0.10)],
		[3.05, "Gate", Vector3(0.10, 1.74, 0.55)],
	]
	for s in signs:
		var board := LowPoly.box(sp, s[2], Vector3(1.55, 0.30, 0.06), mat_wood)
		board.rotation.y = float(s[0])
		var lp: Vector3 = s[2] + Vector3(sin(float(s[0])), 0, cos(float(s[0]))) * 0.05
		LowPoly.label3d(sp, str(s[1]), lp, 0.0032, 72, Color(0.20, 0.13, 0.07), float(s[0]))
	_add_blocker(sp.position, 0.8)

# ------------------------------------------------------------------ fences

func _build_fence_run(points: Array, closed: bool, gates: Array) -> void:
	# points: Array[Vector3] (y ignored), gates: Array[Vector2] gap centres
	var runs: Array = []
	var current: Array = []
	var n := points.size()
	var seg_count := n if closed else n - 1
	for i in range(seg_count):
		var a: Vector3 = points[i]
		var b: Vector3 = points[(i + 1) % n]
		var mid2 := Vector2((a.x + b.x) * 0.5, (a.z + b.z) * 0.5)
		var near_gate := false
		for gv in gates:
			if mid2.distance_to(gv) < 5.2:
				near_gate = true
				break
		if near_gate:
			if current.size() > 1:
				runs.append(current)
			current = []
			continue
		var length := Vector2(b.x - a.x, b.z - a.z).length()
		var steps := maxi(1, int(ceil(length / 2.4)))
		for s in range(steps):
			var p := a.lerp(b, float(s) / float(steps))
			if current.is_empty() or (current.back() as Vector3).distance_to(p) > 0.01:
				current.append(p)
		if current.is_empty() or (current.back() as Vector3).distance_to(b) > 0.01:
			current.append(b)
	if current.size() > 1:
		runs.append(current)
	for run in runs:
		var pts: Array = run
		if closed and pts.size() > 2 and (pts.front() as Vector3).distance_to(pts.back()) < 0.05:
			pts.resize(pts.size() - 1)
		for i in range(pts.size()):
			var p: Vector3 = pts[i]
			_fence_posts.append(Transform3D(Basis(Vector3.UP, _rf(0, TAU)), Vector3(p.x, 0.52, p.z)))
			if i + 1 < pts.size():
				var q: Vector3 = pts[i + 1]
				var rot_y := atan2(q.x - p.x, q.z - p.z)
				var seg_len := Vector2(q.x - p.x, q.z - p.z).length()
				var mid := (p + q) * 0.5
				for ry in [0.45, 0.78]:
					var bx := Basis(Vector3.UP, rot_y).scaled(Vector3(1.0, 1.0, seg_len + 0.06))
					_fence_rails.append(Transform3D(bx, Vector3(mid.x, ry, mid.z)))
				_add_collision(Vector3(mid.x, 0.55, mid.z), Vector3(0.22, 1.1, seg_len + 0.15), rot_y)

func _rect_points(center: Vector2, size: Vector2, rot: float) -> Array:
	var basis_y := Basis(Vector3.UP, rot)
	var locals := [Vector3(-size.x * 0.5, 0, -size.y * 0.5), Vector3(size.x * 0.5, 0, -size.y * 0.5), Vector3(size.x * 0.5, 0, size.y * 0.5), Vector3(-size.x * 0.5, 0, size.y * 0.5)]
	var out: Array = []
	for lp in locals:
		var wp: Vector3 = basis_y * lp
		out.append(Vector3(center.x + wp.x, 0, center.y + wp.z))
	return out

func _finalize_fences() -> void:
	if not _fence_posts.is_empty():
		var post_mesh := CylinderMesh.new()
		post_mesh.top_radius = 0.06
		post_mesh.bottom_radius = 0.085
		post_mesh.height = 1.05
		post_mesh.radial_segments = 8
		post_mesh.material = mat_wood_dark
		_make_multimesh(post_mesh, _fence_posts, "FencePosts")
	if not _fence_rails.is_empty():
		var rail_mesh := BoxMesh.new()
		rail_mesh.size = Vector3(0.09, 0.15, 1.0)
		rail_mesh.material = mat_wood
		_make_multimesh(rail_mesh, _fence_rails, "FenceRails")

func _make_multimesh(mesh: Mesh, xforms: Array, node_name: String, shadow_on: bool = true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	if not shadow_on:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi

func _perimeter_fence() -> void:
	var pts: Array = []
	var count := 56
	var centre := Vector2(0, 6)
	for i in range(count):
		var t := TAU * float(i) / float(count)
		var jitter := _rf(0.985, 1.015)
		pts.append(Vector3(centre.x + cos(t) * 78.0 * jitter, 0, centre.y + sin(t) * 68.0 * jitter))
	_build_fence_run(pts, true, [Vector2(0, 74), Vector2(-77.8, 1)])

func _south_gate() -> void:
	var g := Node3D.new()
	g.position = Vector3(0, 0, 74)
	add_child(g)
	for sx in [-3.7, 3.7]:
		LowPoly.box(g, Vector3(sx, 1.35, 0), Vector3(0.75, 2.7, 0.75), mat_stone)
		LowPoly.box(g, Vector3(sx, 2.85, 0), Vector3(1.05, 0.28, 1.05), mat_stone_dark)
		LowPoly.sphere(g, Vector3(sx, 3.18, 0), 0.22, mat_stone, Vector3.ONE, 10)
	LowPoly.box(g, Vector3(0, 2.95, 0), Vector3(8.2, 0.62, 0.16), mat_wood_dark)
	LowPoly.label3d(g, VILLAGE_NAME, Vector3(0, 2.95, 0.12), 0.0075, 72, Color(0.96, 0.90, 0.72))
	LowPoly.box(g, Vector3(0, 2.32, 0), Vector3(3.4, 0.42, 0.12), mat_wood)
	LowPoly.label3d(g, "VILLAGE", Vector3(0, 2.32, 0.09), 0.0045, 72, Color(0.96, 0.90, 0.72))
	_obstacle_at(Vector3(-3.7, 0, 74), 1.1)
	_obstacle_at(Vector3(3.7, 0, 74), 1.1)

func _west_gate() -> void:
	var g := Node3D.new()
	g.position = Vector3(-77.8, 0, 1)
	add_child(g)
	LowPoly.cylinder(g, Vector3(0, 1.15, -3.1), 0.09, 0.11, 2.3, mat_wood_dark)
	LowPoly.cylinder(g, Vector3(0, 1.15, 3.1), 0.09, 0.11, 2.3, mat_wood_dark)
	LowPoly.box(g, Vector3(0.1, 2.05, 0), Vector3(0.07, 0.42, 2.1), mat_wood)
	LowPoly.label3d(g, "FIELDS", Vector3(0.17, 2.05, 0), 0.0042, 72, Color(0.96, 0.90, 0.72), PI / 2.0)
	_obstacle_at(Vector3(-77.8, 0, -2.1), 0.9)
	_obstacle_at(Vector3(-77.8, 0, 4.1), 0.9)

func _end_of_road() -> void:
	# The south road runs on, but a simple fence + sign marks this
	# step's playable boundary so the world edge feels intentional.
	_build_fence_run([Vector3(-11, 0, 148), Vector3(11, 0, 148)], false, [])
	var g := Node3D.new()
	g.position = Vector3(0, 0, 147.6)
	add_child(g)
	LowPoly.cylinder(g, Vector3(-1.5, 1.05, 0), 0.06, 0.075, 2.1, mat_wood_dark)
	LowPoly.cylinder(g, Vector3(1.5, 1.05, 0), 0.06, 0.075, 2.1, mat_wood_dark)
	LowPoly.box(g, Vector3(0, 1.55, 0), Vector3(3.4, 0.75, 0.08), mat_wood)
	LowPoly.label3d(g, "The road goes on…", Vector3(0, 1.72, -0.07), 0.004, 72, Color(0.96, 0.90, 0.72), PI)
	LowPoly.label3d(g, "(more in a later step)", Vector3(0, 1.38, -0.07), 0.0032, 72, Color(0.85, 0.78, 0.62), PI)

func _obstacle_at(pos: Vector3, radius: float) -> void:
	_add_collision(pos + Vector3(0, 1.0, 0), Vector3(radius * 1.4, 2.0, radius * 1.4))
	_add_blocker(pos, radius + 0.4)

func _world_bounds() -> void:
	var d := 165.0
	_add_collision(Vector3(0, 2, -d), Vector3(340, 4, 2))
	_add_collision(Vector3(0, 2, d), Vector3(340, 4, 2))
	_add_collision(Vector3(-d, 2, 0), Vector3(2, 4, 340))
	_add_collision(Vector3(d, 2, 0), Vector3(2, 4, 340))
	# The end-of-road fence already blocks the south exit; keep the
	# world-edge walls as a safety net behind the scenery.
	pass

# ------------------------------------------------------------------ fields

func _fields() -> void:
	_wheat_field(Vector2(-112, -8), Vector2(56, 38), -0.08)
	_vegetable_field(Vector2(-92, 58), Vector2(46, 30), 0.06)
	_pasture_field(Vector2(100, 54), Vector2(52, 36), -0.10)
	_orchard()

func _field_root(center: Vector2, rot: float, node_name: String) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	root.position = Vector3(center.x, 0, center.y)
	root.rotation.y = rot
	add_child(root)
	return root

func _field_fence(center: Vector2, size: Vector2, rot: float, gate_local: Vector3) -> void:
	var pts := _rect_points(center, size, rot)
	var basis_y := Basis(Vector3.UP, rot)
	var gw: Vector3 = basis_y * gate_local
	_build_fence_run(pts, true, [Vector2(center.x + gw.x, center.y + gw.z)])

func _scarecrow(parent: Node, pos: Vector3, rot_y: float, shirt_color: Color) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation.y = rot_y
	parent.add_child(g)
	var straw := LowPoly.mat(Color(0.85, 0.68, 0.32))
	LowPoly.cylinder(g, Vector3(0, 1.15, 0), 0.045, 0.055, 2.3, mat_wood_dark)
	LowPoly.beam(g, Vector3(-0.85, 1.85, 0), Vector3(0.85, 1.85, 0), 0.04, mat_wood_dark)
	LowPoly.box(g, Vector3(0, 1.55, 0), Vector3(0.52, 0.75, 0.26), LowPoly.mat(shirt_color))  # shirt
	LowPoly.cylinder(g, Vector3(-0.16, 0.85, 0), 0.09, 0.10, 0.75, LowPoly.mat(Color(0.35, 0.30, 0.28)))
	LowPoly.cylinder(g, Vector3(0.16, 0.85, 0), 0.09, 0.10, 0.75, LowPoly.mat(Color(0.35, 0.30, 0.28)))
	LowPoly.sphere(g, Vector3(0, 2.18, 0), 0.21, straw, Vector3(1.0, 1.05, 1.0), 10)  # straw head
	LowPoly.cylinder(g, Vector3(0, 2.38, 0), 0.34, 0.36, 0.035, straw, Vector3.ZERO, 14)  # hat brim
	LowPoly.cone(g, Vector3(0, 2.52, 0), 0.20, 0.26, straw)
	for sx in [-0.88, 0.88]:
		LowPoly.cone(g, Vector3(sx, 1.85, 0), 0.09, 0.28, straw, Vector3(0, 0, PI / 2.0 * signf(sx)), 8)

func _wheat_field(center: Vector2, size: Vector2, rot: float) -> void:
	var root := _field_root(center, rot, "WheatField")
	LowPoly.box(root, Vector3(0, 0.07, 0), Vector3(size.x, 0.14, size.y), LowPoly.mat(Color(0.52, 0.40, 0.22)))
	_local_collision(root, Vector3.ZERO, Vector3(size.x, 0.24, size.y))
	for i in range(7):
		var rz := -size.y * 0.5 + float(i + 1) * (size.y / 8.0)
		LowPoly.box(root, Vector3(0, 0.15, rz), Vector3(size.x - 1.5, 0.06, 0.8), LowPoly.mat(Color(0.60, 0.47, 0.26)))
	# Wheat stalks + heads as two MultiMeshes (2 draw calls for ~1600 plants)
	var stalk_mat := LowPoly.mat(Color.WHITE)
	stalk_mat.vertex_color_use_as_albedo = true
	var stalk_mesh := CylinderMesh.new()
	stalk_mesh.top_radius = 0.020
	stalk_mesh.bottom_radius = 0.040
	stalk_mesh.height = 1.0
	stalk_mesh.radial_segments = 5
	stalk_mesh.material = stalk_mat
	var head_mat := LowPoly.mat(Color.WHITE)
	head_mat.vertex_color_use_as_albedo = true
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.105
	head_mesh.height = 0.21
	head_mesh.radial_segments = 7
	head_mesh.rings = 4
	head_mesh.material = head_mat
	var count := 2600
	var stalk_xforms: Array = []
	var stalk_colors: Array = []
	var head_xforms: Array = []
	var head_colors: Array = []
	var c_dark := Color(0.82, 0.62, 0.26)
	var c_light := Color(0.92, 0.72, 0.30)
	for i in range(count):
		var x := _rf(-size.x * 0.5 + 1.0, size.x * 0.5 - 1.0)
		var z := _rf(-size.y * 0.5 + 1.0, size.y * 0.5 - 1.0)
		var h := _rf(0.80, 1.25)
		var basis_y := Basis(Vector3.UP, _rf(0, TAU)) * Basis(Vector3.RIGHT, _rf(-0.10, 0.10)) * Basis(Vector3.FORWARD, _rf(-0.10, 0.10))
		stalk_xforms.append(Transform3D(basis_y.scaled(Vector3(1.0, h, 1.0)), Vector3(x, 0.12 + h * 0.5, z)))
		stalk_colors.append(c_dark.lerp(c_light, rng.randf()))
		var head_basis := Basis(Vector3.UP, _rf(0, TAU)).scaled(Vector3(_rf(0.9, 1.2), 2.4, _rf(0.9, 1.2)))
		head_xforms.append(Transform3D(head_basis, Vector3(x, 0.14 + h + 0.08, z)))
		head_colors.append(c_light.lerp(Color(0.98, 0.82, 0.42), rng.randf()))
	_make_colored_multimesh(stalk_mesh, stalk_xforms, stalk_colors, root, "WheatStalks")
	_make_colored_multimesh(head_mesh, head_xforms, head_colors, root, "WheatHeads")
	# Haystacks + a scarecrow watching over it
	for hp in [Vector3(-size.x * 0.32, 0, -size.y * 0.28), Vector3(size.x * 0.30, 0, size.y * 0.30)]:
		LowPoly.cone(root, hp + Vector3(0, 1.25, 0), 1.35, 2.5, LowPoly.mat(Color(0.87, 0.71, 0.36)), Vector3.ZERO, 12)
		LowPoly.cylinder(root, hp + Vector3(0, 0.35, 0), 1.42, 1.48, 0.7, LowPoly.mat(Color(0.80, 0.64, 0.32)), Vector3.ZERO, 12)
	_scarecrow(root, Vector3(size.x * 0.30, 0.1, size.y * 0.18), -0.7, Color(0.30, 0.42, 0.62))
	_field_fence(center, size, rot, Vector3(size.x * 0.5, 0, 0))
	_add_blocker(Vector3(center.x, 0, center.y), maxf(size.x, size.y) * 0.55)

func _make_colored_multimesh(mesh: Mesh, xforms: Array, colors: Array, parent: Node, node_name: String) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

func _vegetable_field(center: Vector2, size: Vector2, rot: float) -> void:
	var root := _field_root(center, rot, "VegetableField")
	LowPoly.box(root, Vector3(0, 0.06, 0), Vector3(size.x, 0.12, size.y), mat_soil)
	_local_collision(root, Vector3.ZERO, Vector3(size.x, 0.24, size.y))
	var leaf_mat := LowPoly.mat(Color.WHITE)
	leaf_mat.vertex_color_use_as_albedo = true
	var crop_mesh := SphereMesh.new()
	crop_mesh.radius = 0.30
	crop_mesh.height = 0.60
	crop_mesh.radial_segments = 8
	crop_mesh.rings = 5
	crop_mesh.material = leaf_mat
	var xforms: Array = []
	var colors: Array = []
	var greens := [Color(0.30, 0.58, 0.22), Color(0.38, 0.66, 0.26), Color(0.25, 0.50, 0.28), Color(0.45, 0.62, 0.24)]
	for r in range(6):
		var rz := -size.y * 0.5 + 3.5 + float(r) * ((size.y - 7.0) / 5.0)
		if r == 5:
			continue  # last strip is the pumpkin patch, handled below
		LowPoly.box(root, Vector3(0, 0.20, rz), Vector3(size.x - 4.0, 0.26, 1.15), LowPoly.mat(Color(0.48, 0.35, 0.22)))
		var n := 46
		for i in range(n):
			var x := -size.x * 0.5 + 2.5 + float(i) * ((size.x - 5.0) / float(n - 1)) + _rf(-0.25, 0.25)
			var s := _rf(0.7, 1.25)
			var b := Basis(Vector3.UP, _rf(0, TAU)).scaled(Vector3(s, s * _rf(0.45, 0.65), s))
			xforms.append(Transform3D(b, Vector3(x, 0.42, rz + _rf(-0.25, 0.25))))
			colors.append(greens[rng.randi_range(0, 3)])
	_make_colored_multimesh(crop_mesh, xforms, colors, root, "LeafyCrops")
	# Pumpkin patch strip
	var pz2 := -size.y * 0.5 + 3.5 + 5.0 * ((size.y - 7.0) / 5.0)
	LowPoly.box(root, Vector3(0, 0.16, pz2), Vector3(size.x - 4.0, 0.14, 2.4), LowPoly.mat(Color(0.44, 0.33, 0.20)))
	var pumpkin_mat := LowPoly.mat(Color(0.88, 0.48, 0.14))
	for i in range(16):
		var px := _rf(-size.x * 0.5 + 3.0, size.x * 0.5 - 3.0)
		var pp := _rf(-0.8, 0.8)
		var pr := _rf(0.26, 0.46)
		LowPoly.sphere(root, Vector3(px, 0.20 + pr * 0.62, pz2 + pp), pr, pumpkin_mat, Vector3(1.0, 0.78, 1.0), 12)
		LowPoly.cylinder(root, Vector3(px, 0.24 + pr * 1.45, pz2 + pp), 0.030, 0.045, 0.14, mat_leaf_dark, Vector3(0.3, 0, 0.2), 6)
	_scarecrow(root, Vector3(size.x * 0.5 - 3.0, 0.1, -size.y * 0.5 + 4.0), 2.4, Color(0.68, 0.30, 0.24))
	_field_fence(center, size, rot, Vector3(size.x * 0.5, 0, 0))
	_add_blocker(Vector3(center.x, 0, center.y), maxf(size.x, size.y) * 0.55)

func _pasture_field(center: Vector2, size: Vector2, rot: float) -> void:
	var root := _field_root(center, rot, "PastureField")
	LowPoly.box(root, Vector3(0, 0.05, 0), Vector3(size.x, 0.10, size.y), mat_grass_light)
	_local_collision(root, Vector3.ZERO, Vector3(size.x, 0.20, size.y))
	LowPoly.cylinder(root, Vector3(-size.x * 0.28, 0.09, size.y * 0.18), 3.2, 3.2, 0.07, mat_dirt, Vector3.ZERO, 18)  # worn patch by the gate
	# Hay bales
	var straw := LowPoly.mat(Color(0.86, 0.69, 0.34))
	var straw_dark := LowPoly.mat(Color(0.72, 0.56, 0.28))
	for i in range(8):
		var bale := Node3D.new()
		bale.position = Vector3(_rf(-size.x * 0.42, size.x * 0.42), 0.78, _rf(-size.y * 0.42, size.y * 0.42))
		bale.rotation.y = _rf(0, TAU)
		root.add_child(bale)
		LowPoly.cylinder(bale, Vector3.ZERO, 0.78, 0.78, 1.25, straw, Vector3(0, 0, PI / 2.0), 14)
		for off in [-0.38, 0.0, 0.38]:
			LowPoly.cylinder(bale, Vector3(off, 0, 0), 0.80, 0.80, 0.07, straw_dark, Vector3(0, 0, PI / 2.0), 14)
	# Water trough
	LowPoly.box(root, Vector3(size.x * 0.25, 0.32, -size.y * 0.28), Vector3(2.4, 0.55, 0.8), mat_wood_dark)
	LowPoly.box(root, Vector3(size.x * 0.25, 0.58, -size.y * 0.28), Vector3(2.2, 0.07, 0.62), LowPoly.mat(Color(0.32, 0.52, 0.70), 0.15))
	# A few hand-placed flowers in the pasture grass (global scatter avoids fields)
	for i in range(14):
		var fx := _rf(-size.x * 0.45, size.x * 0.45)
		var fz := _rf(-size.y * 0.45, size.y * 0.45)
		LowPoly.cylinder(root, Vector3(fx, 0.16, fz), 0.018, 0.022, 0.32, mat_leaf_dark, Vector3.ZERO, 5)
		LowPoly.sphere(root, Vector3(fx, 0.36, fz), 0.075, LowPoly.mat(Color(0.95, 0.85, 0.35) if i % 2 == 0 else Color(0.92, 0.45, 0.60)), Vector3.ONE, 8)
	_field_fence(center, size, rot, Vector3(-size.x * 0.5, 0, 0) if false else Vector3(-size.x * 0.5, 0, size.y * 0.25))
	_add_blocker(Vector3(center.x, 0, center.y), maxf(size.x, size.y) * 0.58)

func _orchard() -> void:
	var centre := Vector2(82, -54)
	LowPoly.cylinder(self, Vector3(centre.x, 0.03, centre.y), 17.0, 17.0, 0.06, mat_grass_light, Vector3.ZERO, 28)
	for r in range(3):
		for c in range(4):
			var p := Vector3(centre.x - 13.5 + float(c) * 9.0 + _rf(-1.2, 1.2), 0, centre.y - 9.0 + float(r) * 9.0 + _rf(-1.2, 1.2))
			LowPoly.cylinder(self, p + Vector3(0, 0.07, 0), 1.7, 1.85, 0.09, mat_dirt, Vector3.ZERO, 14)
			_tree(p, "apple", _rf(0.9, 1.15))
	_add_blocker(Vector3(centre.x, 0, centre.y), 8.0)

# ------------------------------------------------------------------ nature

func _tree(pos: Vector3, kind: String, s: float = 1.0) -> Node3D:
	var g := Node3D.new()
	g.position = pos
	g.rotation.y = _rf(0, TAU)
	g.scale = Vector3.ONE * s
	add_child(g)
	if kind == "pine":
		LowPoly.cylinder(g, Vector3(0, 0.7, 0), 0.13, 0.19, 1.4, mat_trunk)
		LowPoly.cone(g, Vector3(0, 1.9, 0), 1.25, 2.1, mat_pine, Vector3.ZERO, 10)
		LowPoly.cone(g, Vector3(0, 3.1, 0), 0.95, 1.9, mat_pine, Vector3.ZERO, 10)
		LowPoly.cone(g, Vector3(0, 4.2, 0), 0.62, 1.6, mat_pine, Vector3.ZERO, 10)
	elif kind == "birch":
		var birch_mat := LowPoly.mat(Color(0.92, 0.90, 0.84))
		LowPoly.cylinder(g, Vector3(0, 1.30, 0), 0.10, 0.14, 2.6, birch_mat)
		LowPoly.cylinder(g, Vector3(0, 0.85, 0), 0.145, 0.15, 0.09, mat_wood_dark)
		LowPoly.cylinder(g, Vector3(0, 1.55, 0), 0.125, 0.135, 0.09, mat_wood_dark)
		LowPoly.sphere(g, Vector3(0, 3.05, 0), 1.05, mat_leaf, Vector3(1.0, 1.1, 1.0), 12)
		LowPoly.sphere(g, Vector3(0.55, 2.55, 0.25), 0.70, mat_leaf, Vector3.ONE, 10)
		LowPoly.sphere(g, Vector3(-0.5, 2.6, -0.2), 0.65, mat_leaf_dark, Vector3.ONE, 10)
	else:  # oak / apple share a trunk + canopy blobs
		LowPoly.cylinder(g, Vector3(0, 1.05, 0), 0.17, 0.26, 2.1, mat_trunk)
		LowPoly.cylinder(g, Vector3(0.35, 1.95, 0.10), 0.08, 0.12, 1.1, mat_trunk, Vector3(0, 0, -0.6))
		LowPoly.cylinder(g, Vector3(-0.32, 1.9, -0.08), 0.07, 0.11, 1.0, mat_trunk, Vector3(0.3, 0, 0.6))
		var canopies := [Vector3(0, 3.0, 0), Vector3(0.85, 2.55, 0.25), Vector3(-0.8, 2.6, -0.15), Vector3(0.15, 2.45, -0.75)]
		var radii := [1.25, 0.85, 0.8, 0.75]
		for i in range(canopies.size()):
			LowPoly.sphere(g, canopies[i], radii[i], mat_leaf if i % 2 == 0 else mat_leaf_dark, Vector3(1.0, 0.92, 1.0), 12)
		if kind == "apple":
			var apple_mat := LowPoly.mat(Color(0.80, 0.18, 0.14), 0.5)
			for i in range(9):
				var a := _rf(0, TAU)
				var b := _rf(-0.5, 0.9)
				var rr := _rf(0.75, 1.15)
				LowPoly.sphere(g, Vector3(cos(a) * rr, 2.75 + sin(b) * 0.7, sin(a) * rr), 0.085, apple_mat, Vector3.ONE, 8)
	_add_collision(pos + Vector3(0, 1.2 * s, 0), Vector3(0.75 * s, 2.4 * s, 0.75 * s))
	_add_blocker(pos, 1.15 * s)
	return g

func _rock(pos: Vector3, s: float) -> void:
	var r := LowPoly.sphere(self, pos + Vector3(0, 0.22 * s, 0), 0.6 * s, mat_rock, Vector3(_rf(0.8, 1.3), _rf(0.5, 0.8), _rf(0.8, 1.2)), 8)
	r.rotation.y = _rf(0, TAU)
	_add_blocker(pos, 0.7 * s)

func _point_seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := 0.0
	if ab.length_squared() > 0.001:
		t = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)

func _is_blocked(p: Vector2, margin: float) -> bool:
	if p.length() < 12.8 + margin:  # plaza + well
		return true
	for b in _blockers:
		var bv: Vector3 = b
		if Vector2(bv.x, bv.y).distance_to(p) < bv.z + margin:
			return true
	for seg in _path_segments:
		if _point_seg_dist(p, seg[0], seg[1]) < float(seg[2]) * 0.5 + margin:
			return true
	return false

func _scatter(count: int, center: Vector2, size: Vector2, margin: float) -> Array:
	var pts: Array = []
	var attempts := 0
	while pts.size() < count and attempts < count * 40 + 200:
		attempts += 1
		var p := Vector2(center.x + _rf(-size.x * 0.5, size.x * 0.5), center.y + _rf(-size.y * 0.5, size.y * 0.5))
		if _is_blocked(p, margin):
			continue
		pts.append(Vector3(p.x, 0, p.y))
	return pts

func _nature() -> void:
	# Hand-placed trees along the streets and plaza corners
	var manual := [
		[Vector3(-8.5, 0, 20), "oak"], [Vector3(8.5, 0, 24), "oak"], [Vector3(-8.5, 0, 38), "birch"],
		[Vector3(8.5, 0, 44), "oak"], [Vector3(-8.5, 0, 56), "pine"], [Vector3(8.5, 0, 60), "birch"],
		[Vector3(14, 0, -11), "oak"], [Vector3(-14, 0, 11), "oak"], [Vector3(13, 0, 14), "apple"],
		[Vector3(-20, 0, -22), "oak"], [Vector3(18, 0, -24), "pine"], [Vector3(-34, 0, 8), "oak"],
		[Vector3(30, 0, 30), "birch"], [Vector3(-16, 0, 66), "pine"], [Vector3(16, 0, 68), "oak"],
		[Vector3(-48, 0, -14), "pine"], [Vector3(-52, 0, 14), "oak"], [Vector3(58, 0, -18), "oak"],
	]
	for entry in manual:
		_tree(entry[0], str(entry[1]), _rf(0.95, 1.25))
	# Scattered trees inside the fence line
	var tree_pts := _scatter(38, Vector2(0, 4), Vector2(132, 112), 1.6)
	for p in tree_pts:
		var pv: Vector3 = p
		# Stay inside the village ellipse (with a little margin)
		var e := (pv.x / 74.0) * (pv.x / 74.0) + ((pv.z - 6.0) / 64.0) * ((pv.z - 6.0) / 64.0)
		if e > 1.0:
			continue
		var roll := rng.randf()
		var kind := "oak" if roll < 0.55 else ("pine" if roll < 0.82 else "birch")
		_tree(pv, kind, _rf(0.9, 1.35))
	# Rocks
	_rock(Vector3(44, 0, -18), 1.2)
	_rock(Vector3(-58, 0, 30), 1.5)
	_rock(Vector3(66, 0, 12), 0.9)
	for p in _scatter(20, Vector2(0, 4), Vector2(160, 140), 0.6):
		_rock(p, _rf(0.5, 1.3))
	# Grass tufts — one MultiMesh cone, instance colours
	var tuft_mat := LowPoly.mat(Color.WHITE)
	tuft_mat.vertex_color_use_as_albedo = true
	var tuft_mesh := CylinderMesh.new()
	tuft_mesh.top_radius = 0.0
	tuft_mesh.bottom_radius = 0.15
	tuft_mesh.height = 0.42
	tuft_mesh.radial_segments = 5
	tuft_mesh.material = tuft_mat
	var tuft_xforms: Array = []
	var tuft_colors: Array = []
	var g_dark := Color(0.24, 0.46, 0.19)
	var g_light := Color(0.45, 0.66, 0.28)
	for p in _scatter(1300, Vector2(0, 8), Vector2(250, 215), 0.35):
		var pv2: Vector3 = p
		var s := _rf(0.7, 1.5)
		var b := Basis(Vector3.UP, _rf(0, TAU)).scaled(Vector3(s, s * _rf(0.8, 1.4), s))
		tuft_xforms.append(Transform3D(b, Vector3(pv2.x, 0.21 * s, pv2.z)))
		tuft_colors.append(g_dark.lerp(g_light, rng.randf()))
	_make_colored_multimesh(tuft_mesh, tuft_xforms, tuft_colors, self, "GrassTufts")
	# Wildflowers dotted about the village grass
	var stem_mat := LowPoly.mat(Color(0.25, 0.48, 0.20))
	var stem_mesh := CylinderMesh.new()
	stem_mesh.top_radius = 0.016
	stem_mesh.bottom_radius = 0.022
	stem_mesh.height = 0.34
	stem_mesh.radial_segments = 5
	stem_mesh.material = stem_mat
	var headf_mat := LowPoly.mat(Color.WHITE)
	headf_mat.vertex_color_use_as_albedo = true
	var headf_mesh := SphereMesh.new()
	headf_mesh.radius = 0.075
	headf_mesh.height = 0.15
	headf_mesh.radial_segments = 8
	headf_mesh.rings = 4
	headf_mesh.material = headf_mat
	var stem_xforms: Array = []
	var head_xforms: Array = []
	var head_cols: Array = []
	var flower_cols := [Color(0.96, 0.82, 0.30), Color(0.94, 0.55, 0.65), Color(0.95, 0.94, 0.90), Color(0.70, 0.55, 0.95)]
	for p in _scatter(240, Vector2(0, 6), Vector2(150, 130), 0.5):
		var pv3: Vector3 = p
		stem_xforms.append(Transform3D(Basis.IDENTITY, Vector3(pv3.x, 0.17, pv3.z)))
		head_xforms.append(Transform3D(Basis.IDENTITY, Vector3(pv3.x, 0.37, pv3.z)))
		head_cols.append(flower_cols[rng.randi_range(0, 3)])
	_make_multimesh(stem_mesh, stem_xforms, "FlowerStems", false)
	_make_colored_multimesh(headf_mesh, head_xforms, head_cols, self, "FlowerHeads")

func _mountains_and_clouds() -> void:
	for i in range(11):
		var t := TAU * float(i) / 11.0 + _rf(-0.1, 0.1)
		# Leave a gap for the south road view
		if sin(t) > 0.82 and absf(cos(t)) < 0.45:
			continue
		var radius := _rf(225.0, 285.0)
		var px := cos(t) * radius
		var pz := 10.0 + sin(t) * radius
		var mh := _rf(42.0, 80.0)
		var mr := _rf(34.0, 62.0)
		var mtn := LowPoly.cone(self, Vector3(px, mh * 0.5 - 2.0, pz), mr, mh, mat_mountain, Vector3(0, _rf(0, TAU), 0), 6)
		mtn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var snow_h := mh * 0.28
		var snow := LowPoly.cone(self, Vector3(px, mh - snow_h * 0.5 - 1.9, pz), mr * 0.36, snow_h, mat_snow, Vector3(0, mtn.rotation.y, 0), 6)
		snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Drifting low-poly clouds
	for i in range(7):
		var cloud := Node3D.new()
		cloud.position = Vector3(_rf(-240, 240), _rf(42, 60), _rf(-190, 190))
		cloud.set_meta("speed", _rf(0.7, 1.6))
		add_child(cloud)
		var blobs := rng.randi_range(3, 5)
		for b in range(blobs):
			var s := LowPoly.sphere(cloud, Vector3(_rf(-3.5, 3.5), _rf(-0.5, 0.5), _rf(-1.5, 1.5)), _rf(1.8, 3.4), mat_cloud, Vector3(1.4, 0.48, 1.0), 10)
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_clouds.append(cloud)
