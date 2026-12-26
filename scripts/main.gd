extends Node3D
## Entry point and coordinator for the village scene.
##
## Owns the flow between the three UI layers and the player:
##   CharacterCreation (live preview on the player in the plaza)
##     -> gameplay (mouse captured, WASD movement)
##     -> [E] near an NPC -> DialogueUI
##     -> dialogue finished + NPC has a shop -> ShopUI
##     -> shop closed -> back to gameplay
## It also sets up the sky/fog/tonemapping in code so main.tscn stays tiny.
##
## Developer hook: run the project with `-- --auto-test` (e.g. headless)
## to walk creation -> gameplay -> blacksmith dialogue -> shop and have
## it print AUTO_TEST_OK when the whole flow works.

@onready var player: PlayerController = $Player
@onready var blacksmith: VillageNPC = $Blacksmith
@onready var dialogue_ui: DialogueUI = $DialogueUI
@onready var shop_ui: ShopUI = $ShopUI
@onready var creation_ui: CharacterCreationUI = $CharacterCreation

var _in_gameplay := false

func _ready() -> void:
	_setup_environment()
	# Live preview: creation defaults applied to the player standing in the plaza
	player.apply_config(creation_ui.get_config())
	player.set_controls_enabled(false)
	player.set_camera_enabled(true)
	player.set_turntable(true)
	player.cam_dist_target = 5.2  # closer framing for the creation preview
	player.cam_dist = 5.2

	player.interact_requested.connect(_on_interact_requested)
	creation_ui.preview_changed.connect(player.apply_config)
	creation_ui.turntable_toggled.connect(player.set_turntable)
	creation_ui.started.connect(_on_character_started)
	dialogue_ui.dialogue_finished.connect(_on_dialogue_finished)
	shop_ui.shop_closed.connect(_on_shop_closed)
	shop_ui.purchase_attempted.connect(_on_purchase_attempted)

	if "--auto-test" in OS.get_cmdline_user_args():
		_auto_test.call_deferred()
	elif "--screenshot" in OS.get_cmdline_user_args():
		_screenshot_test.call_deferred()

func _setup_environment() -> void:
	var we := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we == null:
		we = WorldEnvironment.new()
		we.name = "WorldEnvironment"
		add_child(we)
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.25, 0.48, 0.82)
	sm.sky_horizon_color = Color(0.62, 0.72, 0.82)
	sm.ground_bottom_color = Color(0.25, 0.35, 0.18)
	sm.ground_horizon_color = Color(0.55, 0.58, 0.48)
	sm.sky_energy_multiplier = 0.7
	sm.ground_energy_multiplier = 0.6
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.42
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.85
	env.background_energy_multiplier = 0.7
	# Subtle exponential haze so distant mountains soften a touch.
	env.fog_enabled = true
	env.fog_light_color = Color(0.74, 0.78, 0.84)
	env.set("fog_density", 0.0012)
	we.environment = env

func _on_character_started(cfg: Dictionary) -> void:
	player.apply_config(cfg)
	player.set_turntable(false)
	player.cam_yaw = 0.0  # settle behind the player for a clean first view
	player.cam_pitch = -0.38
	player.cam_dist_target = 7.5
	player.set_controls_enabled(true)
	player.set_camera_enabled(true)
	_in_gameplay = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_interact_requested(target: Node3D) -> void:
	if not _in_gameplay or dialogue_ui.visible or shop_ui.visible:
		return
	var npc := target as VillageNPC
	if npc == null:
		return
	player.set_controls_enabled(false)
	player.set_camera_enabled(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialogue_ui.start_dialogue(npc.display_name, npc.get_dialogue_lines(player.get_config()), npc)

func _on_dialogue_finished(target: Node) -> void:
	var npc := target as VillageNPC
	if npc != null and npc.has_shop:
		shop_ui.open_shop(npc.shop_title, npc.get_shop_items())
	else:
		_resume_gameplay()

func _on_shop_closed() -> void:
	_resume_gameplay()

func _on_purchase_attempted(item: Dictionary) -> void:
	# Trading (gold/inventory) arrives in a later step; items are
	# currently marked unavailable, so this is just a future hook.
	print("[Shop] Purchase requested (not wired yet): ", item.get("id", "?"))

func _resume_gameplay() -> void:
	if not _in_gameplay:
		return
	player.set_controls_enabled(true)
	player.set_camera_enabled(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if not _in_gameplay:
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.physical_keycode == KEY_ESCAPE:
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not dialogue_ui.visible and not shop_ui.visible and not creation_ui.visible:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				get_viewport().set_input_as_handled()

# ------------------------------------------------------------------ auto-test

func _auto_test() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_on_character_started(creation_ui.get_config())
	await get_tree().physics_frame
	player.global_position = blacksmith.global_position + Vector3(-1.6, 0.1, 1.8)
	player.velocity = Vector3.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	_on_interact_requested(blacksmith)
	await get_tree().process_frame
	if not dialogue_ui.visible:
		push_error("AUTO_TEST_FAIL: dialogue did not open")
		get_tree().quit(1)
		return
	var guard := 0
	while dialogue_ui.visible and guard < 24:
		dialogue_ui.advance()
		guard += 1
		await get_tree().process_frame
	if not shop_ui.visible:
		push_error("AUTO_TEST_FAIL: shop did not open after dialogue")
		get_tree().quit(1)
		return
	shop_ui.close_shop()
	await get_tree().process_frame
	if not player.controls_enabled:
		push_error("AUTO_TEST_FAIL: player controls not restored")
		get_tree().quit(1)
		return
	var cfg := player.get_config()
	print("AUTO_TEST_OK hero=%s class=%s weapon=%s" % [
		str(cfg.get("name", "?")),
		str(cfg.get("class_id", "?")),
		str(cfg.get("weapon_id", "?")),
	])
	get_tree().quit()

func _screenshot_test() -> void:
	# Creation screen over the plaza (turntable running)
	await get_tree().create_timer(4.0).timeout
	await _save_shot("creation.png")
	creation_ui._on_start_pressed()
	await get_tree().create_timer(3.0).timeout
	await _save_shot("plaza.png")
	player.global_position = Vector3(26.5, 0.3, -24.0)
	player.velocity = Vector3.ZERO
	player.cam_yaw = -0.77
	await get_tree().create_timer(3.0).timeout
	await _save_shot("blacksmith.png")
	player.global_position = Vector3(-78, 0.3, -4)
	player.cam_yaw = 1.45
	await get_tree().create_timer(3.0).timeout
	await _save_shot("wheat.png")
	print("DIAG village_children=", $Village.get_child_count())
	print("DIAG player_pos=", player.global_position, " npc_pos=", blacksmith.global_position)
	print("SCREENSHOTS_DONE")
	get_tree().quit()

func _save_shot(file_name: String) -> void:
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var path := "user://" + file_name
	if img != null and img.save_png(path) == OK:
		print("SCREENSHOT_SAVED ", path, " ", img.get_size())
	else:
		push_warning("Screenshot failed: " + file_name)
