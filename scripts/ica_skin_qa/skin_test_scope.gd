extends RefCounted

const CONFIG := "res://protocol/skin_test_catalog.json"
const Progress := preload("res://scenes/event/skin_puzzle_demo/progress.gd")
const Art := preload("res://scenes/event/skin_puzzle_demo/variant_art.gd")
static var _definitions: Array = []

static func collections() -> Array:
	if _definitions.is_empty():
		var data = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
		_definitions = data.get("collections", []) if data is Dictionary else []
	return _definitions

static func definition(id: String) -> Dictionary:
	for entry in collections():
		if entry["id"] == id:
			return entry
	return {}

static func contains(id: String) -> bool:
	return not definition(id).is_empty()

static func item_allowed(id: int) -> bool:
	for entry in collections():
		if int(entry["base_id"]) == id or entry.get("aliases", []).has(id):
			return true
	return false

static func base_id(id: String) -> int:
	var entry := definition(id)
	for alias in entry.get("aliases", []):
		if ItemsManager.getInstance().hasItem(int(alias)):
			return int(alias)
	return int(entry.get("base_id", -1))

static func variant_count(id: String) -> int:
	return definition(id).get("variants", []).size()

static func variant_id(id: String, index: int) -> int:
	return Progress.BOARD_COUNT if index == variant_count(id) - 1 else index

static func variant_art(id: String, index: int) -> Texture2D:
	if id == "dragon":
		return Art.DRAGONS[index] if index >= 0 and index < Art.DRAGONS.size() else null
	for group in Art.GUN_SKIN_SETS:
		if group[1] == id and index >= 0 and index < group[2].size():
			return Art.gun_skin_art(group[2][index][1])
	return null

static func restore_equipment() -> void:
	var p = Progress.shared()
	var current := ItemSet.getMine().getGunSkin()
	if current and item_allowed(current.getId()):
		return
	for entry in collections():
		var id := str(entry["id"])
		if p.equipped_variant(id) >= 0 and ItemsManager.getInstance().hasItem(base_id(id)):
			ItemSet.getMine().setGunSkin(ItemsManager.getInstance().getItemInventory(base_id(id)))
			InventoryNetworkHandler.getInstance().sendEquipRequest(ItemSet.getMine().getItemIds())
			return
