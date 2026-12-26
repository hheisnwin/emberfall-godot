class_name PlayerController
extends CharacterBody3D
## Third-person character controller.
##
## Movement is camera-relative WASD (arrows work too), Shift to sprint,
## Space to jump. The camera rig lives outside the player body (added to
## the scene root in _ready) and orbits with a captured mouse, a held
## right-mouse drag, or slowly rotates on the creation-screen turntable.
## Zooming (mouse wheel) raycasts so the camera pulls in instead of
## clipping through houses and trees.
##
## Main owns the UI state: it flips controls_enabled / camera_enabled /
## turntable as the creation screen, dialogue and shop open and close.

signal interact_requested(target: Node3D)

var controls_enabled := false
var camera_enabled := true
var turntable := false
var config: Dictionary = {}

var visual: CharacterVisual
var _collision_shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _dust: CPUParticles3D

var cam_rig: Node3D
var cam: Camera3D
var cam_yaw := 0.0
var cam_pitch := -0.38
var cam_dist_target := 7.5
var cam_dist := 7.5

var walk_speed := 5.2
var sprint_speed := 8.4
var jump_velocity := 7.0
var gravity := 22.0

var _anim_state := ""
var _jump_held := false

func _ready() -> void:
	add_to_group("player")
	floor_snap_length = 0.4
	gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 22.0))

	# Collision capsule
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.34
	_capsule.height = 1.7
	_collision_shape = CollisionShape3D.new()
	_collision_shape.shape = _capsule
	_collision_shape.position = Vector3(0, 0.9, 0)
	add_child(_collision_shape)

	# Visual (procedural character; swap for a GLTF model here later)
	visual = CharacterVisual.new()
	visual.name = "Visual"
	add_child(visual)
	if config.is_empty():
		config = visual.config.duplicate(true)
	else:
		visual.set_config(config)

	_build_camera_rig()
	_build_dust()
	_update_camera(0.0)

func _build_camera_rig() -> void:
	cam_rig = Node3D.new()
	cam_rig.name = "CameraRig"
	cam_rig.top_level = true  # positioned in global space every frame (see _update_camera); also avoids adding to a parent that is still setting up
	add_child(cam_rig)
	cam = Camera3D.new()
	cam.name = "Camera3D"
	cam.fov = 60.0
	cam.near = 0.08
	cam.far = 800.0
	cam.current = true
	cam_rig.add_child(cam)
	cam.position = Vector3(0, 0, cam_dist)

func _build_dust() -> void:
	_dust = CPUParticles3D.new()
	_dust.amount = 10
	_dust.lifetime = 0.45
	_dust.explosiveness = 0.8
	_dust.randomness = 0.8
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_dust.emission_sphere_radius = 0.18
	_dust.direction = Vector3(0, 1, 0)
	_dust.spread = 60.0
	_dust.gravity = Vector3(0, 0.6, 0)
	_dust.initial_velocity_min = 0.4
	_dust.initial_velocity_max = 1.0
	_dust.scale_amount_min = 0.5
	_dust.scale_amount_max = 1.1
	var puff_mat := StandardMaterial3D.new()
	puff_mat.albedo_color = Color(0.85, 0.78, 0.62, 0.45)
	puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = 0.07
	puff_mesh.height = 0.14
	puff_mesh.radial_segments = 8
	puff_mesh.rings = 4
	puff_mesh.material = puff_mat
	_dust.mesh = puff_mesh
	_dust.position = Vector3(0, 0.08, 0)
	_dust.emitting = false
	add_child(_dust)

# ------------------------------------------------------------------ config

func apply_config(cfg: Dictionary) -> void:
	config = cfg.duplicate(true)
	if visual != null:
		visual.set_config(config)
	var hs := float(config.get("height_scale", 1.0))
	if _capsule != null:
		_capsule.height = 1.7 * hs
	if _collision_shape != null:
		_collision_shape.position = Vector3(0, 0.9 * hs, 0)

func get_config() -> Dictionary:
	return config.duplicate(true)

func set_controls_enabled(v: bool) -> void:
	controls_enabled = v
	if not v:
		velocity.x = 0.0
		velocity.z = 0.0

func set_camera_enabled(v: bool) -> void:
	camera_enabled = v

func set_turntable(v: bool) -> void:
	turntable = v

# ------------------------------------------------------------------ movement

func _physics_process(delta: float) -> void:
	var speed_2d := 0.0
	if controls_enabled:
		var ix := 0.0
		var iz := 0.0
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
			iz -= 1.0
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
			iz += 1.0
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
			ix -= 1.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
			ix += 1.0
		var wish := Basis(Vector3.UP, cam_yaw) * Vector3(ix, 0, iz)
		if wish.length() > 1.0:
			wish = wish.normalized()
		var sprinting := Input.is_physical_key_pressed(KEY_SHIFT)
		var target_speed := sprint_speed if sprinting else walk_speed
		velocity.x = move_toward(velocity.x, wish.x * target_speed, 42.0 * delta)
		velocity.z = move_toward(velocity.z, wish.z * target_speed, 42.0 * delta)
		if wish.length() > 0.10:
			var target_yaw := atan2(-wish.x, -wish.z)
			visual.rotation.y = lerp_angle(visual.rotation.y, target_yaw, minf(1.0, delta * 10.0))
		# Jump (no auto-repeat while held)
		if Input.is_physical_key_pressed(KEY_SPACE):
			if is_on_floor() and not _jump_held:
				velocity.y = jump_velocity
				_jump_held = true
		else:
			_jump_held = false
	else:
		velocity.x = move_toward(velocity.x, 0.0, 42.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 42.0 * delta)

	if is_on_floor():
		if velocity.y < 0.0:
			velocity.y = -0.5
	else:
		velocity.y -= gravity * delta

	move_and_slide()
	speed_2d = Vector2(velocity.x, velocity.z).length()
	_update_animation(speed_2d)
	_dust.emitting = controls_enabled and is_on_floor() and speed_2d > 6.0

func _update_animation(speed_2d: float) -> void:
	var target := "idle"
	if speed_2d > 6.2:
		target = "run"
	elif speed_2d > 0.6:
		target = "walk"
	if target != _anim_state:
		_anim_state = target
		visual.play_animation(target)

# ------------------------------------------------------------------ camera

func _process(delta: float) -> void:
	if turntable:
		cam_yaw += delta * 0.45
	if camera_enabled:
		_update_camera(delta)

func _update_camera(delta: float) -> void:
	if cam_rig == null:
		return
	var target_pos := global_position + Vector3(0, 1.55, 0)
	var basis := Basis(Vector3.UP, cam_yaw) * Basis(Vector3.RIGHT, cam_pitch)
	cam_rig.global_transform = Transform3D(basis, target_pos)
	var desired := target_pos + basis * Vector3(0, 0, cam_dist_target)
	var world := get_world_3d()
	if world != null:
		var query := PhysicsRayQueryParameters3D.create(target_pos, desired)
		query.exclude = [get_rid()]
		var hit := world.direct_space_state.intersect_ray(query)
		var want := cam_dist_target
		if not hit.is_empty():
			var hit_dist := target_pos.distance_to(hit["position"])
			want = clampf(hit_dist * 0.92, 0.9, cam_dist_target)
		if delta <= 0.0:
			cam_dist = want
		elif want < cam_dist:
			cam_dist = lerpf(cam_dist, want, minf(1.0, delta * 20.0))
		else:
			cam_dist = lerpf(cam_dist, want, minf(1.0, delta * 6.0))
	cam.position = Vector3(0, 0, cam_dist)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and camera_enabled:
		var me := event as InputEventMouseMotion
		var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		var dragging := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		if captured or dragging:
			cam_yaw -= me.relative.x * 0.0028
			cam_pitch = clampf(cam_pitch - me.relative.y * 0.0022, -1.05, 0.18)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and camera_enabled:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				cam_dist_target = clampf(cam_dist_target - 0.8, 3.5, 12.0)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				cam_dist_target = clampf(cam_dist_target + 0.8, 3.5, 12.0)
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.physical_keycode == KEY_E and controls_enabled:
			var target := _find_nearest_npc(3.6)
			if target != null:
				interact_requested.emit(target)
				get_viewport().set_input_as_handled()

func _find_nearest_npc(max_dist: float) -> Node3D:
	var best: Node3D = null
	var best_d := max_dist
	for n in get_tree().get_nodes_in_group("interactables"):
		var nd := n as Node3D
		if nd == null:
			continue
		var d := global_position.distance_to(nd.global_position)
		if d < best_d:
			best_d = d
			best = nd
	return best
