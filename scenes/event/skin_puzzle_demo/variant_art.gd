extends RefCounted

const Progress := preload("res://scenes/event/skin_puzzle_demo/progress.gd")
const GUN_SKIN_ART := "res://scenes/event/skin_puzzle_demo/gun_skin_art/"
const GUN_SKIN_SETS := [
	["Ca Sĩ Nhí", "carrot", [
		["Công chúa Hoa Đào", "carrot-blossom-v3"], ["Công chúa Bong Bóng", "carrot-bubble-v3"],
		["Công chúa Bánh Ngọt", "carrot-cake-v3"], ["Công chúa Tinh Tú", "carrot-stars-v7"],
	]],
	["Kẻ Lật Kèo", "trickster", [
		["Tết Âm Lịch", "trickster-tet"], ["Rạp Xiếc", "trickster-circus"],
		["Thám Tử", "trickster-detective"], ["Ảo Thuật Vũ Trụ", "trickster-prestige"],
	]],
	["Song Kiếm", "swords", [
		["Ninja", "swords-ninja"], ["Tiên Hiệp", "swords-celestial"],
		["Kẹo Ngọt", "swords-candy"], ["Song Kiếm Nhật Thực", "swords-prestige"],
	]],
	["Vịt Vàng", "duck", [
		["Trái Cây", "duck-fruit"], ["Máy Bay Phản Lực", "duck-jet"],
		["Tàu Ngầm Mèo", "duck-cat"], ["Hạm Đội Vàng", "duck-prestige"],
	]],
]
const DRAGONS := [
	preload("res://scenes/event/skin_puzzle_demo/dragon_skins/dragon_ocean.png"),
	preload("res://scenes/event/skin_puzzle_demo/dragon_skins/dragon_nature.png"),
	preload("res://scenes/event/skin_puzzle_demo/dragon_skins/dragon_inferno.png"),
	preload("res://scenes/event/skin_puzzle_demo/dragon_skins/dragon_thunder.png"),
	preload("res://scenes/event/skin_puzzle_demo/card_ui/platinum_reward.png"),
]
const DRAGON_SPINE_SKINS := ["ocean", "nature", "inferno", "thunder", "platinum"]
const DRAGON_NAMES := ["Rồng Đại Dương", "Rồng Thiên Nhiên", "Rồng Hỏa Ngục", "Rồng Thiên Lôi", "Rồng Bạch Kim"]
const CARROT_SPINE_SKINS := ["blossom", "bubble", "cake", "stars"]
const SWORD_SPINE_SKINS := ["ninja", "celestial", "candy", "prestige"]


static func gun_skin_art(key: String) -> Texture2D:
	var path := GUN_SKIN_ART + key + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


static func equipped_dragon_art() -> Texture2D:
	return null


static func equipped_gun_art() -> Texture2D:
	var skin := equipped_gun_skin(Progress.shared())
	return null if skin.has("spine_skin") else skin.get("art")


static func equipped_gun_skin(progress: RefCounted) -> Dictionary:
	var dragon_variant: int = progress.equipped_variant("dragon")
	var dragon_skin := spine_gun_skin("dragon", dragon_variant)
	if not dragon_skin.is_empty():
		return dragon_skin
	for skin: Array in GUN_SKIN_SETS:
		var collection: String = skin[1]
		var variant: int = progress.equipped_variant(collection)
		if variant < 0:
			continue
		if collection in ["swords", "carrot"]:
			return spine_gun_skin(collection, variant)
		var options: Array = skin[2]
		var index: int = options.size() - 1 if variant == Progress.BOARD_COUNT else variant
		if index < options.size():
			var art := gun_skin_art(options[index][1])
			if art:
				return {"collection": collection, "base_id": Progress.GUN_COLLECTION_ITEMS[collection],
					"name": options[index][0], "art": art}
	return {}


static func spine_gun_skin(collection: String, variant: int) -> Dictionary:
	if collection == "dragon" and variant >= 0 and variant < DRAGON_SPINE_SKINS.size():
		return {"collection": collection, "base_id": 20997, "name": DRAGON_NAMES[variant],
			"art": DRAGONS[variant], "spine_skin": DRAGON_SPINE_SKINS[variant]}
	if collection in ["swords", "carrot"] and [0,1,2,Progress.BOARD_COUNT].has(variant):
		var index := 3 if variant == Progress.BOARD_COUNT else variant
		for group: Array in GUN_SKIN_SETS:
			if group[1] == collection:
				var option: Array = group[2][index]
				return {"collection": collection, "base_id": Progress.gun_collection_item(collection), "name": option[0],
					"art": gun_skin_art(option[1]), "spine_skin": CARROT_SPINE_SKINS[index] if collection == "carrot" else SWORD_SPINE_SKINS[index]}
	return {}
