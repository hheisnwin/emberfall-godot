class_name CharacterConfig
extends RefCounted
## Single source of truth for character classes, weapons and default
## appearance values. The creation screen reads from here, and the
## character visual builder applies the chosen config. To add a class,
## weapon or hair style later, edit this file only.

static func get_class_ids() -> Array:
	return ["warrior", "ranger", "mage"]

static func get_hair_styles() -> Dictionary:
	return {
		"short": "Short",
		"long": "Long",
		"ponytail": "Ponytail",
		"bald": "None / Bald",
	}

static func get_classes() -> Dictionary:
	return {
		"warrior": {
			"display_name": "Warrior",
			"tagline": "Front-line fighter",
			"description": "Tough and fearless. Gets stuck in up close, sword swinging and shield raised.",
			"weapons": {
				"sword_shield": {
					"display_name": "Sword & Shield",
					"description": "Balanced blade and a sturdy round shield. The classic adventurer loadout.",
				},
				"greatsword": {
					"display_name": "Greatsword",
					"description": "A two-handed slab of steel. Slower swings, much bigger hits (combat comes in a later step).",
				},
			},
			"defaults": {
				"skin_color": Color(0.95, 0.74, 0.55),
				"hair_color": Color(0.32, 0.18, 0.08),
				"hair_style": "short",
				"outfit_color": Color(0.55, 0.21, 0.16),
				"accent_color": Color(0.92, 0.72, 0.30),
			},
		},
		"ranger": {
			"display_name": "Ranger",
			"tagline": "Swift wilderness scout",
			"description": "Fastest of the three. Strikes from range with a bow, or slips in close with twin daggers.",
			"weapons": {
				"bow": {
					"display_name": "Bow",
					"description": "A tall hunting bow with arrows always nocked. Precision at a distance.",
				},
				"dual_daggers": {
					"display_name": "Dual Daggers",
					"description": "One blade in each hand. Built for quick, close-in hit-and-run fighting.",
				},
			},
			"defaults": {
				"skin_color": Color(0.82, 0.57, 0.37),
				"hair_color": Color(0.16, 0.10, 0.05),
				"hair_style": "long",
				"outfit_color": Color(0.25, 0.42, 0.20),
				"accent_color": Color(0.55, 0.36, 0.18),
			},
		},
		"mage": {
			"display_name": "Mage",
			"tagline": "Master of the arcane",
			"description": "Fragile but devastating. Channels raw magic through a staff, or a wand and floating orb.",
			"weapons": {
				"battle_staff": {
					"display_name": "Battle Staff",
					"description": "A tall staff crowned with a glowing arcane orb. Powerful, elegant, dangerous.",
				},
				"wand_orb": {
					"display_name": "Wand & Orb",
					"description": "A short wand paired with a spellbook and a floating orb of raw magic.",
				},
			},
			"defaults": {
				"skin_color": Color(0.93, 0.77, 0.64),
				"hair_color": Color(0.72, 0.68, 0.78),
				"hair_style": "ponytail",
				"outfit_color": Color(0.38, 0.20, 0.62),
				"accent_color": Color(0.35, 0.85, 0.80),
			},
		},
	}

static func get_class_data(class_id: String) -> Dictionary:
	var classes := get_classes()
	if classes.has(class_id):
		return classes[class_id]
	return classes["warrior"]

static func get_class_name(class_id: String) -> String:
	return str(get_class_data(class_id).get("display_name", class_id))

static func get_weapon_ids(class_id: String) -> Array:
	var weapons: Dictionary = get_class_data(class_id).get("weapons", {})
	var ids: Array = []
	for key in weapons.keys():
		ids.append(key)
	return ids

static func get_weapon_name(class_id: String, weapon_id: String) -> String:
	var weapons: Dictionary = get_class_data(class_id).get("weapons", {})
	if weapons.has(weapon_id):
		return str(weapons[weapon_id].get("display_name", weapon_id))
	return weapon_id

static func get_weapon_description(class_id: String, weapon_id: String) -> String:
	var weapons: Dictionary = get_class_data(class_id).get("weapons", {})
	if weapons.has(weapon_id):
		return str(weapons[weapon_id].get("description", ""))
	return ""

## A complete appearance config with sane defaults for a class.
## Shape: {name, class_id, weapon_id, skin_color, hair_color, hair_style,
##         outfit_color, accent_color, height_scale}
static func default_config(class_id: String = "warrior", hero_name: String = "Aria") -> Dictionary:
	var data := get_class_data(class_id)
	var defaults: Dictionary = data.get("defaults", {})
	var weapon_ids := get_weapon_ids(class_id)
	return {
		"name": hero_name,
		"class_id": class_id,
		"weapon_id": weapon_ids[0] if weapon_ids.size() > 0 else "",
		"skin_color": defaults.get("skin_color", Color(0.95, 0.74, 0.55)),
		"hair_color": defaults.get("hair_color", Color(0.3, 0.18, 0.08)),
		"hair_style": defaults.get("hair_style", "short"),
		"outfit_color": defaults.get("outfit_color", Color(0.4, 0.3, 0.2)),
		"accent_color": defaults.get("accent_color", Color(0.9, 0.7, 0.3)),
		"height_scale": 1.0,
	}
