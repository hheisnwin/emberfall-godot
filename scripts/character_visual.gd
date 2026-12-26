class_name CharacterVisual
extends Node3D
## Procedural low-poly humanoid: jointed body (hips/torso/head/shoulders/
## elbows/thighs/shins), swappable hair, class gear and weapons, plus
## AnimationPlayer clips for idle / walk / run (and a hammer-work loop
## used by the blacksmith NPC).
##
## The whole appearance is driven by a config Dictionary (see
## CharacterConfig.default_config). Colours update live by tweaking shared
## materials, so the creation screen can recolour instantly. If you later
## import a GLTF character, hide this builder's meshes and parent your
## model/model animations under this node instead — the player and NPC
## scripts only talk to play_animation() and set_config().

var config: Dictionary = {}
var _built := false
var _initial_anim := "idle"

var ap: AnimationPlayer

# Joints (names matter: animation tracks address them by path)
var hips: Node3D
var torso: Node3D
var head_pivot: Node3D
var shoulder_l: Node3D
var shoulder_r: Node3D
var elbow_l: Node3D
var elbow_r: Node3D
var hand_l: Node3D
var hand_r: Node3D
var thigh_l: Node3D
var thigh_r: Node3D
var shin_l: Node3D
var shin_r: Node3D

# Swappable appearance groups
var hair_short: Node3D
var hair_long: Node3D
var hair_pony: Node3D
var beard_group: Node3D
var apron_group: Node3D
var gear_head_warrior: Node3D
var gear_head_ranger: Node3D
var gear_head_mage: Node3D
var gear_torso_warrior: Node3D
var gear_torso_ranger: Node3D
var gear_torso_mage: Node3D
var weapon_right_root: Node3D
var weapon_left_root: Node3D

# Live-updated materials
var skin_mat: StandardMaterial3D
var hair_mat: StandardMaterial3D
var outfit_mat: StandardMaterial3D
var accent_mat: StandardMaterial3D
var pants_mat: StandardMaterial3D
var boot_mat: StandardMaterial3D
var leather_mat: StandardMaterial3D
var wood_mat: StandardMaterial3D
var wood_dark_mat: StandardMaterial3D
var steel_mat: StandardMaterial3D
var gold_mat: StandardMaterial3D
var dark_mat: StandardMaterial3D
var cream_mat: StandardMaterial3D
var red_mat: StandardMaterial3D
var book_mat: StandardMaterial3D

func _ready() -> void:
	if not _built:
		_build_all()
	if config.is_empty():
		config = CharacterConfig.default_config("warrior")
	apply_config(config)
	play_animation(_initial_anim)

## Public entry point used by the player controller and NPCs.
## Safe to call before entering the tree (build is deferred to _ready),
## and cheap to call repeatedly for live colour changes.
func set_config(cfg: Dictionary) -> void:
	config = cfg.duplicate(true)
	if _built:
		apply_config(config)
	elif is_inside_tree():
		_build_all()
		apply_config(config)
		play_animation(_initial_anim)

func play_animation(anim_name: String) -> void:
	if ap == null:
		return
	if ap.has_animation(anim_name) and ap.current_animation != anim_name:
		ap.play(anim_name)

func get_height_scale() -> float:
	return float(config.get("height_scale", 1.0))

# ------------------------------------------------------------------ build

func _build_all() -> void:
	_built = true
	_initial_anim = "work" if str(config.get("animation_set", "default")) == "blacksmith" else "idle"
	_build_materials()
	_build_body()
	_make_animations()

func _build_materials() -> void:
	skin_mat = LowPoly.mat(Color(0.95, 0.74, 0.55))
	hair_mat = LowPoly.mat(Color(0.32, 0.18, 0.08))
	outfit_mat = LowPoly.mat(Color(0.5, 0.3, 0.2))
	accent_mat = LowPoly.mat(Color(0.92, 0.72, 0.30))
	pants_mat = LowPoly.mat(Color(0.3, 0.22, 0.16))
	boot_mat = LowPoly.mat(Color(0.32, 0.20, 0.11))
	leather_mat = LowPoly.mat(Color(0.45, 0.29, 0.15))
	wood_mat = LowPoly.mat(Color(0.62, 0.44, 0.26))
	wood_dark_mat = LowPoly.mat(Color(0.42, 0.28, 0.16))
	steel_mat = LowPoly.mat(Color(0.78, 0.82, 0.88), 0.35, 0.85)
	gold_mat = LowPoly.mat(Color(0.92, 0.70, 0.28), 0.35, 0.85)
	dark_mat = LowPoly.mat(Color(0.10, 0.08, 0.06))
	cream_mat = LowPoly.mat(Color(0.94, 0.89, 0.74))
	red_mat = LowPoly.mat(Color(0.75, 0.22, 0.18))
	book_mat = LowPoly.mat(Color(0.48, 0.16, 0.14))

func _joint(parent: Node, node_name: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	parent.add_child(n)
	return n

func _build_body() -> void:
	# --- Hips / torso / head chain ---
	hips = _joint(self, "Hips", Vector3(0, 0.92, 0))
	LowPoly.box(hips, Vector3(0, -0.03, 0), Vector3(0.34, 0.20, 0.23), pants_mat)  # pelvis

	torso = _joint(hips, "Torso", Vector3(0, 0.05, 0))
	LowPoly.box(torso, Vector3(0, 0.28, 0), Vector3(0.46, 0.52, 0.26), outfit_mat)  # torso
	LowPoly.box(torso, Vector3(0, 0.28, -0.135), Vector3(0.06, 0.44, 0.012), accent_mat)  # front trim
	LowPoly.box(torso, Vector3(0, 0.03, 0), Vector3(0.48, 0.09, 0.28), leather_mat)  # belt
	LowPoly.cylinder(torso, Vector3(0, 0.57, 0), 0.10, 0.12, 0.08, accent_mat)  # collar

	head_pivot = _joint(torso, "Head", Vector3(0, 0.56, 0))
	LowPoly.sphere(head_pivot, Vector3(0, 0.15, 0), 0.165, skin_mat, Vector3(1.0, 1.12, 0.96))  # head
	# Face (character forward is -Z)
	LowPoly.box(head_pivot, Vector3(-0.062, 0.18, -0.150), Vector3(0.035, 0.05, 0.02), dark_mat)
	LowPoly.box(head_pivot, Vector3(0.062, 0.18, -0.150), Vector3(0.035, 0.05, 0.02), dark_mat)
	LowPoly.box(head_pivot, Vector3(0, 0.12, -0.162), Vector3(0.045, 0.055, 0.035), skin_mat)  # nose
	LowPoly.box(head_pivot, Vector3(0, 0.055, -0.145), Vector3(0.075, 0.016, 0.015), dark_mat)  # mouth
	LowPoly.sphere(head_pivot, Vector3(-0.16, 0.15, 0), 0.04, skin_mat, Vector3(0.55, 1.0, 0.8))
	LowPoly.sphere(head_pivot, Vector3(0.16, 0.15, 0), 0.04, skin_mat, Vector3(0.55, 1.0, 0.8))

	_build_hair_and_headgear()
	_build_torso_gear()

	# --- Arms ---
	shoulder_l = _joint(torso, "ShoulderL", Vector3(-0.29, 0.48, 0))
	shoulder_r = _joint(torso, "ShoulderR", Vector3(0.29, 0.48, 0))
	for side in [[shoulder_l, "L"], [shoulder_r, "R"]]:
		var shoulder: Node3D = side[0]
		var suffix: String = side[1]
		LowPoly.sphere(shoulder, Vector3.ZERO, 0.095, outfit_mat)  # deltoid
		LowPoly.box(shoulder, Vector3(0, -0.17, 0), Vector3(0.155, 0.34, 0.17), outfit_mat)  # upper arm
		var elbow := _joint(shoulder, "Elbow" + suffix, Vector3(0, -0.34, 0))
		LowPoly.box(elbow, Vector3(0, -0.15, 0), Vector3(0.13, 0.30, 0.145), skin_mat)  # forearm
		var hand := _joint(elbow, "Hand" + suffix, Vector3(0, -0.32, 0))
		LowPoly.sphere(hand, Vector3.ZERO, 0.062, skin_mat, Vector3(1.0, 0.85, 1.1))  # hand
		if suffix == "L":
			elbow_l = elbow
			hand_l = hand
		else:
			elbow_r = elbow
			hand_r = hand
	weapon_left_root = _joint(hand_l, "WeaponLeft", Vector3.ZERO)
	weapon_right_root = _joint(hand_r, "WeaponRight", Vector3.ZERO)

	# --- Legs ---
	thigh_l = _joint(hips, "ThighL", Vector3(-0.11, -0.03, 0))
	thigh_r = _joint(hips, "ThighR", Vector3(0.11, -0.03, 0))
	for side in [[thigh_l, "L"], [thigh_r, "R"]]:
		var thigh: Node3D = side[0]
		var suffix2: String = side[1]
		LowPoly.box(thigh, Vector3(0, -0.21, 0), Vector3(0.17, 0.42, 0.19), pants_mat)  # thigh
		var shin := _joint(thigh, "Shin" + suffix2, Vector3(0, -0.40, 0))
		LowPoly.box(shin, Vector3(0, -0.19, 0), Vector3(0.15, 0.38, 0.17), pants_mat)  # shin
		LowPoly.cylinder(shin, Vector3(0, -0.37, 0), 0.105, 0.115, 0.12, boot_mat)  # boot cuff
		LowPoly.box(shin, Vector3(0, -0.445, -0.045), Vector3(0.17, 0.11, 0.30), boot_mat)  # boot/foot
		if suffix2 == "L":
			shin_l = shin
		else:
			shin_r = shin

func _build_hair_and_headgear() -> void:
	# Hair styles (toggle by config)
	hair_short = Node3D.new()
	hair_short.name = "HairShort"
	head_pivot.add_child(hair_short)
	LowPoly.hemisphere(hair_short, Vector3(0, 0.20, 0.01), 0.175, hair_mat, Vector3(1.02, 0.95, 1.04))

	hair_long = Node3D.new()
	hair_long.name = "HairLong"
	head_pivot.add_child(hair_long)
	LowPoly.hemisphere(hair_long, Vector3(0, 0.20, 0.01), 0.177, hair_mat, Vector3(1.02, 0.95, 1.04))
	LowPoly.box(hair_long, Vector3(0, 0.02, 0.135), Vector3(0.30, 0.44, 0.07), hair_mat)

	hair_pony = Node3D.new()
	hair_pony.name = "HairPonytail"
	head_pivot.add_child(hair_pony)
	LowPoly.hemisphere(hair_pony, Vector3(0, 0.20, 0.01), 0.175, hair_mat, Vector3(1.02, 0.95, 1.04))
	LowPoly.sphere(hair_pony, Vector3(0, 0.31, 0.09), 0.075, hair_mat)  # bun
	var tail := LowPoly.sphere(hair_pony, Vector3(0, 0.10, 0.18), 0.07, hair_mat, Vector3(0.75, 1.9, 0.75))
	tail.rotation.x = 0.35

	beard_group = Node3D.new()
	beard_group.name = "Beard"
	head_pivot.add_child(beard_group)
	LowPoly.sphere(beard_group, Vector3(0, 0.03, -0.115), 0.11, hair_mat, Vector3(1.15, 0.85, 0.65))

	# Class headgear
	gear_head_warrior = Node3D.new()
	gear_head_warrior.name = "WarriorHelm"
	head_pivot.add_child(gear_head_warrior)
	LowPoly.hemisphere(gear_head_warrior, Vector3(0, 0.205, 0.005), 0.187, steel_mat, Vector3(1.05, 0.98, 1.05))
	LowPoly.box(gear_head_warrior, Vector3(0, 0.10, -0.168), Vector3(0.05, 0.17, 0.025), steel_mat)  # nasal guard
	var plume := LowPoly.box(gear_head_warrior, Vector3(0, 0.41, 0.03), Vector3(0.035, 0.16, 0.26), accent_mat)
	plume.rotation.x = -0.18

	gear_head_ranger = Node3D.new()
	gear_head_ranger.name = "RangerHood"
	head_pivot.add_child(gear_head_ranger)
	var hood := LowPoly.cone(gear_head_ranger, Vector3(0, 0.31, 0.02), 0.235, 0.42, outfit_mat, Vector3(0.06, 0, 0.08))
	hood.scale = Vector3(1.0, 1.0, 1.08)
	LowPoly.box(gear_head_ranger, Vector3(0, 0.02, 0.185), Vector3(0.30, 0.30, 0.04), outfit_mat)

	gear_head_mage = Node3D.new()
	gear_head_mage.name = "MageHat"
	head_pivot.add_child(gear_head_mage)
	LowPoly.cylinder(gear_head_mage, Vector3(0, 0.285, 0), 0.27, 0.27, 0.035, outfit_mat, Vector3.ZERO, 16)  # brim
	LowPoly.cone(gear_head_mage, Vector3(0.02, 0.51, 0), 0.175, 0.48, outfit_mat, Vector3(0, 0, 0.10))
	LowPoly.cylinder(gear_head_mage, Vector3(0.005, 0.315, 0), 0.165, 0.175, 0.07, accent_mat)  # band

func _build_torso_gear() -> void:
	# Blacksmith apron (optional, NPCs)
	apron_group = Node3D.new()
	apron_group.name = "Apron"
	torso.add_child(apron_group)
	LowPoly.box(apron_group, Vector3(0, 0.20, -0.145), Vector3(0.40, 0.52, 0.02), leather_mat)

	# Warrior: steel pauldrons
	gear_torso_warrior = Node3D.new()
	gear_torso_warrior.name = "WarriorPauldrons"
	torso.add_child(gear_torso_warrior)
	LowPoly.sphere(gear_torso_warrior, Vector3(-0.32, 0.50, 0), 0.115, steel_mat, Vector3(1.0, 0.75, 1.0))
	LowPoly.sphere(gear_torso_warrior, Vector3(0.32, 0.50, 0), 0.115, steel_mat, Vector3(1.0, 0.75, 1.0))

	# Ranger: cloak + quiver of arrows on the back
	gear_torso_ranger = Node3D.new()
	gear_torso_ranger.name = "RangerGear"
	torso.add_child(gear_torso_ranger)
	var cloak := LowPoly.box(gear_torso_ranger, Vector3(0, 0.16, 0.175), Vector3(0.46, 0.62, 0.03), pants_mat)
	cloak.rotation.x = 0.06
	var quiver := Node3D.new()
	quiver.position = Vector3(0.15, 0.32, 0.20)
	quiver.rotation.z = -0.5
	gear_torso_ranger.add_child(quiver)
	LowPoly.cylinder(quiver, Vector3.ZERO, 0.055, 0.05, 0.42, leather_mat)
	for i in range(3):
		var ax := -0.03 + float(i) * 0.03
		LowPoly.cylinder(quiver, Vector3(ax, 0.30, 0), 0.011, 0.011, 0.30, wood_mat)
		LowPoly.cone(quiver, Vector3(ax, 0.49, 0), 0.032, 0.09, red_mat)

	# Mage: flowing cape
	gear_torso_mage = Node3D.new()
	gear_torso_mage.name = "MageCape"
	torso.add_child(gear_torso_mage)
	var cape := LowPoly.box(gear_torso_mage, Vector3(0, 0.15, 0.18), Vector3(0.48, 0.66, 0.03), accent_mat)
	cape.rotation.x = 0.07
	LowPoly.sphere(gear_torso_mage, Vector3(-0.32, 0.50, 0), 0.10, accent_mat, Vector3(1.0, 0.7, 1.0))
	LowPoly.sphere(gear_torso_mage, Vector3(0.32, 0.50, 0), 0.10, accent_mat, Vector3(1.0, 0.7, 1.0))

# ------------------------------------------------------------------ config

func apply_config(cfg: Dictionary) -> void:
	config = cfg.duplicate(true)
	var skin: Color = cfg.get("skin_color", Color(0.95, 0.74, 0.55))
	var hair_c: Color = cfg.get("hair_color", Color(0.32, 0.18, 0.08))
	var outfit: Color = cfg.get("outfit_color", Color(0.5, 0.3, 0.2))
	var accent: Color = cfg.get("accent_color", Color(0.92, 0.72, 0.30))
	skin_mat.albedo_color = skin
	hair_mat.albedo_color = hair_c
	outfit_mat.albedo_color = outfit
	accent_mat.albedo_color = accent
	pants_mat.albedo_color = outfit.darkened(0.45)

	var style := str(cfg.get("hair_style", "short"))
	hair_short.visible = style == "short"
	hair_long.visible = style == "long"
	hair_pony.visible = style == "ponytail"
	beard_group.visible = bool(cfg.get("beard", false))
	apron_group.visible = bool(cfg.get("apron", false))

	var cls := str(cfg.get("class_id", "warrior"))
	gear_head_warrior.visible = cls == "warrior"
	gear_torso_warrior.visible = cls == "warrior"
	gear_head_ranger.visible = cls == "ranger"
	gear_torso_ranger.visible = cls == "ranger"
	gear_head_mage.visible = cls == "mage"
	gear_torso_mage.visible = cls == "mage"

	var h := float(cfg.get("height_scale", 1.0))
	scale = Vector3.ONE * h

	_build_weapons(str(cfg.get("weapon_id", "")))

# ------------------------------------------------------------------ weapons

func _glow(parent: Node, pos: Vector3, color: Color, energy: float, omni_range: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = omni_range
	l.shadow_enabled = false
	parent.add_child(l)

func _build_weapons(weapon_id: String) -> void:
	LowPoly.clear_children(weapon_right_root)
	LowPoly.clear_children(weapon_left_root)
	match weapon_id:
		"sword_shield":
			_build_sword(weapon_right_root, 1.0, 1.0)
			_build_shield(weapon_left_root)
		"greatsword":
			_build_sword(weapon_right_root, 1.5, 1.6)
		"bow":
			_build_bow(weapon_right_root)
		"dual_daggers":
			_build_dagger(weapon_right_root)
			_build_dagger(weapon_left_root)
		"battle_staff":
			_build_staff(weapon_right_root)
		"wand_orb":
			_build_wand(weapon_right_root)
			_build_spellbook(weapon_left_root)
		"hammer":
			_build_hammer(weapon_right_root)
		_:  # "none" or unknown: empty hands
			pass

func _build_sword(parent: Node, length_scale: float, width_scale: float) -> void:
	LowPoly.cylinder(parent, Vector3(0, 0.07, 0), 0.024, 0.024, 0.20, wood_dark_mat)  # grip
	LowPoly.sphere(parent, Vector3(0, -0.05, 0), 0.04, gold_mat)  # pommel
	LowPoly.box(parent, Vector3(0, 0.19, 0), Vector3(0.22 * width_scale, 0.04, 0.05), gold_mat)  # guard
	var blade_len := 0.62 * length_scale
	LowPoly.box(parent, Vector3(0, 0.21 + blade_len * 0.5, 0), Vector3(0.085 * width_scale, blade_len, 0.02), steel_mat)
	var tip := LowPoly.cone(parent, Vector3(0, 0.21 + blade_len + 0.07 * length_scale, 0), 0.055 * width_scale, 0.15 * length_scale, steel_mat, Vector3(0, PI / 4.0, 0), 4)
	tip.scale = Vector3(1.0, 1.0, 0.35)

func _build_shield(parent: Node) -> void:
	var g := Node3D.new()
	g.position = Vector3(-0.07, -0.10, 0)
	parent.add_child(g)
	LowPoly.cylinder(g, Vector3(0.012, 0, 0), 0.35, 0.35, 0.04, steel_mat, Vector3(0, 0, PI / 2.0), 20)  # rim
	LowPoly.cylinder(g, Vector3(-0.012, 0, 0), 0.30, 0.30, 0.05, accent_mat, Vector3(0, 0, PI / 2.0), 20)  # face
	LowPoly.sphere(g, Vector3(-0.06, 0, 0), 0.07, gold_mat)  # boss
	LowPoly.box(g, Vector3(-0.045, 0, 0), Vector3(0.02, 0.42, 0.09), steel_mat)  # cross emblem
	LowPoly.box(g, Vector3(-0.045, 0, 0), Vector3(0.02, 0.09, 0.42), steel_mat)

func _build_dagger(parent: Node) -> void:
	LowPoly.cylinder(parent, Vector3(0, 0.04, 0), 0.020, 0.020, 0.12, leather_mat)
	LowPoly.box(parent, Vector3(0, 0.11, 0), Vector3(0.11, 0.03, 0.04), gold_mat)
	LowPoly.box(parent, Vector3(0, 0.28, 0), Vector3(0.055, 0.30, 0.016), steel_mat)
	var tip := LowPoly.cone(parent, Vector3(0, 0.48, 0), 0.038, 0.11, steel_mat, Vector3(0, PI / 4.0, 0), 4)
	tip.scale = Vector3(1.0, 1.0, 0.35)

func _build_bow(parent: Node) -> void:
	var points: Array = []
	for i in range(7):
		var t := -1.0 + float(i) * (2.0 / 6.0)
		points.append(Vector3(0, t * 0.58, -0.22 * t * t))
	for i in range(points.size() - 1):
		LowPoly.beam(parent, points[i], points[i + 1], 0.021, wood_dark_mat)
	LowPoly.cylinder(parent, Vector3.ZERO, 0.028, 0.028, 0.16, leather_mat)  # grip
	LowPoly.beam(parent, points[0], points[points.size() - 1], 0.006, cream_mat, 6)  # string
	# Nocked arrow
	LowPoly.beam(parent, Vector3(0, 0, 0.18), Vector3(0, 0, -0.60), 0.012, wood_mat, 6)
	LowPoly.cone(parent, Vector3(0, 0, -0.66), 0.03, 0.12, steel_mat, Vector3(-PI / 2.0, 0, 0), 8)
	LowPoly.box(parent, Vector3(0, 0.03, 0.14), Vector3(0.015, 0.07, 0.09), red_mat)
	LowPoly.box(parent, Vector3(0.03, 0, 0.14), Vector3(0.07, 0.015, 0.09), red_mat)

func _build_staff(parent: Node) -> void:
	LowPoly.cylinder(parent, Vector3(0, 0.45, 0), 0.030, 0.038, 1.5, wood_dark_mat)  # shaft
	LowPoly.cylinder(parent, Vector3(0, 0.18, 0), 0.046, 0.046, 0.05, gold_mat)  # bands
	LowPoly.cylinder(parent, Vector3(0, 0.92, 0), 0.046, 0.046, 0.05, gold_mat)
	LowPoly.cylinder(parent, Vector3(0, 1.27, 0), 0.105, 0.032, 0.18, gold_mat)  # crown
	var orb_mat := LowPoly.emissive(Color(0.72, 0.35, 1.0), 2.0)
	LowPoly.sphere(parent, Vector3(0, 1.48, 0), 0.115, orb_mat)
	for i in range(3):
		var a := TAU * float(i) / 3.0
		var c := LowPoly.cone(parent, Vector3(cos(a) * 0.13, 1.40, sin(a) * 0.13), 0.035, 0.16, orb_mat)
		c.rotation = Vector3(sin(a) * 0.7, 0, -cos(a) * 0.7)
	_glow(parent, Vector3(0, 1.48, 0), Color(0.72, 0.35, 1.0), 0.7, 2.4)

func _build_wand(parent: Node) -> void:
	var g := Node3D.new()
	g.rotation.x = 0.55
	parent.add_child(g)
	LowPoly.cylinder(g, Vector3(0, 0.10, 0), 0.016, 0.026, 0.42, wood_dark_mat)
	var orb_mat := LowPoly.emissive(Color(0.35, 0.90, 0.85), 1.9)
	LowPoly.sphere(g, Vector3(0, 0.38, 0), 0.085, orb_mat)
	_glow(g, Vector3(0, 0.38, 0), Color(0.35, 0.90, 0.85), 0.55, 1.8)

func _build_spellbook(parent: Node) -> void:
	var g := Node3D.new()
	g.position = Vector3(0, -0.06, -0.04)
	g.rotation.x = 0.30
	parent.add_child(g)
	LowPoly.box(g, Vector3.ZERO, Vector3(0.26, 0.34, 0.05), book_mat)  # cover
	LowPoly.box(g, Vector3(0.012, 0, -0.012), Vector3(0.23, 0.30, 0.03), cream_mat)  # pages
	LowPoly.box(g, Vector3(0, 0, -0.032), Vector3(0.06, 0.10, 0.012), gold_mat)  # clasp

func _build_hammer(parent: Node) -> void:
	LowPoly.cylinder(parent, Vector3(0, 0.10, 0), 0.025, 0.025, 0.55, wood_mat)
	LowPoly.box(parent, Vector3(0, 0.40, 0), Vector3(0.09, 0.11, 0.26), steel_mat)
	LowPoly.box(parent, Vector3(0, 0.40, 0.14), Vector3(0.10, 0.12, 0.03), gold_mat)
	LowPoly.box(parent, Vector3(0, 0.40, -0.14), Vector3(0.10, 0.12, 0.03), gold_mat)

# ------------------------------------------------------------------ animation

func _rot_track(anim: Animation, path: String, times: Array, values: Array) -> void:
	var idx := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(idx, NodePath(path))
	anim.value_track_set_update_mode(idx, Animation.UPDATE_CONTINUOUS)
	for i in range(times.size()):
		anim.track_insert_key(idx, float(times[i]), values[i])

func _make_animations() -> void:
	ap = AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	add_child(ap)
	var lib := AnimationLibrary.new()
	lib.add_animation("idle", _make_idle_anim())
	lib.add_animation("walk", _make_walk_run_anim(false))
	lib.add_animation("run", _make_walk_run_anim(true))
	lib.add_animation("work", _make_work_anim())
	ap.add_animation_library("", lib)

func _make_idle_anim() -> Animation:
	var a := Animation.new()
	a.length = 2.4
	a.loop_mode = Animation.LOOP_LINEAR
	var times: Array = [0.0, 0.6, 1.2, 1.8, 2.4]
	var torso_vals: Array = []
	var head_vals: Array = []
	var hips_vals: Array = []
	var shoulder_l_vals: Array = []
	var shoulder_r_vals: Array = []
	for i in range(5):
		var ph := TAU * float(i) / 4.0
		var br := sin(ph)
		torso_vals.append(Vector3(-0.02 + br * 0.018, 0.0, br * 0.012))
		head_vals.append(Vector3(0.03 + br * 0.010, sin(ph) * 0.07, 0.0))
		hips_vals.append(Vector3(0, 0.92 + br * 0.006, 0))
		shoulder_l_vals.append(Vector3(0.06 + br * 0.02, 0, -0.07))
		shoulder_r_vals.append(Vector3(0.38 + br * 0.015, 0, 0.08))
	_rot_track(a, "Hips/Torso:rotation", times, torso_vals)
	_rot_track(a, "Hips/Torso/Head:rotation", times, head_vals)
	_rot_track(a, "Hips:position", times, hips_vals)
	_rot_track(a, "Hips/Torso/ShoulderL:rotation", times, shoulder_l_vals)
	_rot_track(a, "Hips/Torso/ShoulderR:rotation", times, shoulder_r_vals)
	_rot_track(a, "Hips/Torso/ShoulderL/ElbowL:rotation", times,
		[Vector3(0.30, 0, 0), Vector3(0.30, 0, 0), Vector3(0.30, 0, 0), Vector3(0.30, 0, 0), Vector3(0.30, 0, 0)])
	_rot_track(a, "Hips/Torso/ShoulderR/ElbowR:rotation", times,
		[Vector3(0.50, 0, 0), Vector3(0.50, 0, 0), Vector3(0.50, 0, 0), Vector3(0.50, 0, 0), Vector3(0.50, 0, 0)])
	# Legs mostly still, tiny weight shift
	_rot_track(a, "Hips/ThighL:rotation", times,
		[Vector3(0.03, 0, 0), Vector3(0.0, 0, 0), Vector3(-0.03, 0, 0), Vector3(0.0, 0, 0), Vector3(0.03, 0, 0)])
	_rot_track(a, "Hips/ThighR:rotation", times,
		[Vector3(-0.03, 0, 0), Vector3(0.0, 0, 0), Vector3(0.03, 0, 0), Vector3(0.0, 0, 0), Vector3(-0.03, 0, 0)])
	return a

func _make_walk_run_anim(is_run: bool) -> Animation:
	var dur := 0.55 if is_run else 0.80
	var swing := 0.95 if is_run else 0.55
	var lean := -0.20 if is_run else -0.04
	var bob := 0.045 if is_run else 0.025
	var a := Animation.new()
	a.length = dur
	a.loop_mode = Animation.LOOP_LINEAR
	var times: Array = [0.0, dur * 0.25, dur * 0.5, dur * 0.75, dur]
	var thigh_l_vals: Array = []
	var thigh_r_vals: Array = []
	var shin_l_vals: Array = []
	var shin_r_vals: Array = []
	var arm_l_vals: Array = []
	var arm_r_vals: Array = []
	var torso_vals: Array = []
	var head_vals: Array = []
	var hips_vals: Array = []
	var elbow_l_vals: Array = []
	for i in range(5):
		var ph := TAU * float(i) / 4.0
		var c := cos(ph)
		var s := sin(ph)
		thigh_l_vals.append(Vector3(c * swing, 0, 0))
		thigh_r_vals.append(Vector3(-c * swing, 0, 0))
		shin_l_vals.append(Vector3(-0.15 - 0.70 * maxf(0.0, -s) * (1.15 if is_run else 1.0), 0, 0))
		shin_r_vals.append(Vector3(-0.15 - 0.70 * maxf(0.0, s) * (1.15 if is_run else 1.0), 0, 0))
		arm_l_vals.append(Vector3(-c * swing * 0.65 + 0.08, 0, -0.07))
		arm_r_vals.append(Vector3(0.38 + c * swing * 0.15, 0, 0.08))
		elbow_l_vals.append(Vector3(0.30 + maxf(0.0, -c) * 0.25, 0, 0))
		torso_vals.append(Vector3(lean, s * 0.09, sin(ph * 2.0) * 0.02))
		head_vals.append(Vector3(-lean * 0.45, s * 0.04, 0))
		hips_vals.append(Vector3(0, 0.92 + cos(ph * 2.0) * bob, 0))
	_rot_track(a, "Hips/ThighL:rotation", times, thigh_l_vals)
	_rot_track(a, "Hips/ThighR:rotation", times, thigh_r_vals)
	_rot_track(a, "Hips/ThighL/ShinL:rotation", times, shin_l_vals)
	_rot_track(a, "Hips/ThighR/ShinR:rotation", times, shin_r_vals)
	_rot_track(a, "Hips/Torso/ShoulderL:rotation", times, arm_l_vals)
	_rot_track(a, "Hips/Torso/ShoulderR:rotation", times, arm_r_vals)
	_rot_track(a, "Hips/Torso/ShoulderL/ElbowL:rotation", times, elbow_l_vals)
	_rot_track(a, "Hips/Torso/ShoulderR/ElbowR:rotation", times,
		[Vector3(0.50, 0, 0), Vector3(0.55, 0, 0), Vector3(0.50, 0, 0), Vector3(0.45, 0, 0), Vector3(0.50, 0, 0)])
	_rot_track(a, "Hips/Torso:rotation", times, torso_vals)
	_rot_track(a, "Hips/Torso/Head:rotation", times, head_vals)
	_rot_track(a, "Hips:position", times, hips_vals)
	return a

## Blacksmith hammer loop: raise slowly, strike fast, pause, repeat.
func _make_work_anim() -> Animation:
	var a := Animation.new()
	a.length = 2.4
	a.loop_mode = Animation.LOOP_LINEAR
	var times: Array = [0.0, 0.85, 1.15, 1.32, 1.60, 2.4]
	_rot_track(a, "Hips/Torso/ShoulderR:rotation", times, [
		Vector3(0.35, 0, 0.08), Vector3(-1.95, 0, 0.08), Vector3(-2.05, 0, 0.08),
		Vector3(0.85, 0, 0.08), Vector3(0.55, 0, 0.08), Vector3(0.35, 0, 0.08)])
	_rot_track(a, "Hips/Torso/ShoulderR/ElbowR:rotation", times, [
		Vector3(0.50, 0, 0), Vector3(0.90, 0, 0), Vector3(1.00, 0, 0),
		Vector3(0.25, 0, 0), Vector3(0.40, 0, 0), Vector3(0.50, 0, 0)])
	_rot_track(a, "Hips/Torso/ShoulderL:rotation", times, [
		Vector3(0.75, 0, -0.15), Vector3(0.75, 0, -0.15), Vector3(0.75, 0, -0.15),
		Vector3(0.75, 0, -0.15), Vector3(0.75, 0, -0.15), Vector3(0.75, 0, -0.15)])
	_rot_track(a, "Hips/Torso/ShoulderL/ElbowL:rotation", times, [
		Vector3(0.50, 0, 0), Vector3(0.50, 0, 0), Vector3(0.50, 0, 0),
		Vector3(0.50, 0, 0), Vector3(0.50, 0, 0), Vector3(0.50, 0, 0)])
	_rot_track(a, "Hips/Torso:rotation", times, [
		Vector3(-0.03, 0, 0), Vector3(0.08, 0, 0), Vector3(0.06, 0, 0),
		Vector3(-0.28, 0, 0), Vector3(-0.12, 0, 0), Vector3(-0.03, 0, 0)])
	_rot_track(a, "Hips/Torso/Head:rotation", times, [
		Vector3(0.05, 0, 0), Vector3(-0.05, 0, 0), Vector3(-0.02, 0, 0),
		Vector3(0.18, 0, 0), Vector3(0.10, 0, 0), Vector3(0.05, 0, 0)])
	_rot_track(a, "Hips:position", times, [
		Vector3(0, 0.92, 0), Vector3(0, 0.935, 0), Vector3(0, 0.935, 0),
		Vector3(0, 0.905, 0), Vector3(0, 0.915, 0), Vector3(0, 0.92, 0)])
	return a
