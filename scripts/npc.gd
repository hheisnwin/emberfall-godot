class_name VillageNPC
extends Node3D
## Reusable villager NPC: procedural visual, a "[E] Talk" prompt when the
## player is close, turning to face the player, formatted dialogue lines
## and shop data for the shop UI.
##
## To add a new NPC later: instance res://scenes/npc.tscn, set the exports
## (display_name, role_id, appearance colours, dialogue_lines, has_shop,
## shop_title, shop_items) in the inspector, place it in the village.
## Roles give presets: "blacksmith" (hammer, apron, beard, work anim),
## "guard" (sword & shield), "merchant" / "farmer" / "villager" (plain).

@export var display_name := "Bram"
@export var role_id := "blacksmith"
@export var has_shop := true
@export var shop_title := "Blacksmith Shop"
@export var dialogue_lines: Array[String] = [
	"Well met, {name}! Mind the sparks — you're standing in my forge.",
	"I'm Bram Flintheart, smith of Emberfall. A {class} by trade, aye? You'll want that {weapon} kept sharp out there.",
	"Experimental dialogue for now — in the next step my shop opens properly: buying, selling and repairs.",
	"Until then, the village is yours to wander. Mind the fences, and say hello to the fields for me.",
]
## Shop items: Array of Dictionaries {id, name, description, price, available}.
## Flip "available" to true in a later step when buying/selling is built.
@export var shop_items: Array = []
# Appearance (tweak per-NPC in the inspector)
@export var skin_color := Color(0.62, 0.42, 0.28)
@export var hair_color := Color(0.28, 0.24, 0.22)
@export var hair_style := "short"
@export var outfit_color := Color(0.36, 0.24, 0.15)
@export var accent_color := Color(0.55, 0.20, 0.15)
@export var height_scale := 1.03

var visual: CharacterVisual
var prompt: Label3D
var _player: Node3D
var _base_yaw := 0.0

func _ready() -> void:
	add_to_group("interactables")
	add_to_group("npcs")
	_base_yaw = rotation.y

	# Solid capsule so the player can't walk through the NPC
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.7
	shape.shape = cap
	shape.position = Vector3(0, 0.9, 0)
	body.add_child(shape)
	add_child(body)

	visual = CharacterVisual.new()
	visual.name = "Visual"
	add_child(visual)
	visual.set_config(_build_role_config())
	visual.play_animation("work" if role_id == "blacksmith" else "idle")

	prompt = LowPoly.label3d(self, "[E] Talk to " + display_name, Vector3(0, 2.25, 0), 0.0075, 72, Color(1.0, 0.95, 0.75), 0.0, true)
	prompt.visible = false

	if shop_items.is_empty():
		shop_items = _default_shop_items()

func _process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		return
	var to_player := _player.global_position - global_position
	var d := Vector2(to_player.x, to_player.z).length()
	prompt.visible = d < 3.6
	var target_yaw := _base_yaw
	if d < 7.0 and d > 0.05:
		target_yaw = atan2(-to_player.x, -to_player.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 4.0))

## Dialogue lines with {name} / {class} / {weapon} placeholders filled
## from the player's creation choices — handy for experimental lines.
func get_dialogue_lines(player_cfg: Dictionary) -> Array:
	var hero_name := str(player_cfg.get("name", "Hero"))
	var cls := str(player_cfg.get("class_id", "warrior"))
	var weapon := str(player_cfg.get("weapon_id", ""))
	var lines: Array = []
	for line in dialogue_lines:
		lines.append(line.replace("{name}", hero_name)
			.replace("{class}", CharacterConfig.get_class_name(cls))
			.replace("{weapon}", CharacterConfig.get_weapon_name(cls, weapon)))
	return lines

func get_shop_items() -> Array:
	return shop_items.duplicate(true)

func _default_shop_items() -> Array:
	if role_id == "blacksmith":
		return [
			{"id": "iron_sword", "name": "Iron Sword", "description": "A dependable blade, freshly forged.", "price": 120, "available": false},
			{"id": "repair", "name": "Repair Service", "description": "Bram fixes chips, dents and sad blades.", "price": 25, "available": false},
			{"id": "crafting", "name": "Custom Crafting", "description": "Bring ore and plans — coming next step.", "price": 0, "available": false},
		]
	return []

func _build_role_config() -> Dictionary:
	var cfg := {
		"name": display_name,
		"class_id": "npc",
		"weapon_id": "none",
		"skin_color": skin_color,
		"hair_color": hair_color,
		"hair_style": hair_style,
		"outfit_color": outfit_color,
		"accent_color": accent_color,
		"height_scale": height_scale,
		"animation_set": "default",
	}
	match role_id:
		"blacksmith":
			cfg["weapon_id"] = "hammer"
			cfg["beard"] = true
			cfg["apron"] = true
			cfg["animation_set"] = "blacksmith"
		"guard":
			cfg["class_id"] = "warrior"
			cfg["weapon_id"] = "sword_shield"
		"merchant", "farmer", "villager":
			pass
	return cfg
