extends RefCounted

signal changed
const PearlRewardOverlay := preload("res://scenes/event/skin_puzzle_demo/pearl_reward_overlay.gd")

const SAVE_PATH := "user://skin_puzzle_prototype_v1.cfg"
const SAVE_VERSION := 2
const BOARD_COUNT := 4
const COLLECTION_IDS := ["dragon", "fox", "phoenix", "lion", "carrot", "trickster", "swords", "duck"]
const GUN_COLLECTION_ITEMS := {"carrot": 30081, "trickster": 20992, "swords": 30050, "duck": 30093}
const BASE_SKIN_IDS := [5900, 5800, 5700, 0]
const PIECE_COUNT := 9
const FULL_BOARD := (1 << PIECE_COUNT) - 1
const PIECES_PER_COLOR := 3
const COLOR_NAMES := ["Xanh lá", "Tím", "Vàng"]
const GOLD := 2
const GOLD_FINAL_GUARANTEE := 5
const DRAGON_FORGE_GUARANTEE := 5
const DRAGON_STARTER_BOARD := 1
const DRAGON_STARTER_MILESTONES := [1, 3, 5, 7, 9, 11, 13, 15, 17]
const Fish := RoomConstants.FishType
const EASY_BOSSES := [
	Fish.FISH_TIENCAVANG, Fish.FISH_CATHANTAI, Fish.FISH_COC,
	Fish.MINI_JACKPOT, Fish.FESTIVAL_FISH, Fish.OCTOPUS_MERMAID, Fish.GOLDEN_CARP,
]
const HARD_BOSSES := [
	Fish.FISH_GA, Fish.FISH_FOX, Fish.THUNDER_CAT, Fish.PIRANHA, Fish.ELECTRIC_EEL,
	Fish.DRAGON_MERMAID, Fish.PEGASUS_WHITE, Fish.PEGASUS_SKY, Fish.MERMAID_UNICORN,
]
const PIECE_COSTS := [[5, 15, 30], [40, 60, 85], [70, 100, 150]]
const SUCCESS_PERCENTS := [[75, 70, 65], [65, 60, 60], [55, 50, 50]]
## The prestige skin (Hàng Hiệu) has its own 9 piece board. It opens once every skin of the collection is claimed, and
## is forged like the others but is harder: dearer pieces, lower chances, a longer miss guarantee.
const PRESTIGE := BOARD_COUNT  # board / variant index of the prestige skin
const PRESTIGE_COSTS := [[10, 30, 60], [80, 120, 170], [140, 200, 300]]
const PRESTIGE_SUCCESS_PERCENTS := [[60, 55, 50], [50, 45, 40], [40, 35, 30]]
const PRESTIGE_FINAL_GUARANTEE := 8
const PEARL_WEEK_LIMIT := 250
const PEARL_DISCOUNT_LIMIT := 20
const PEARL_DISCOUNT_PRICE := 1_000
const PEARL_STANDARD_PRICE := 30_000
const FORGE_FAILED := -1
const FORGE_UNAVAILABLE := -2

static var _shared: RefCounted
static var _shared_user_id := -1

var _save_path: String
var _save_blocked := false
var _owner_id := 0
var _pearls := 0
var _exchange_gold_spent := 0
var _exchange_week := -1
var _exchange_week_quantity := 0
var _ready_notice_seen: Dictionary = {}
var _equipped_skins: Dictionary = {}
var _reward_claims: Dictionary = {}
var _dragon_starter := {"days": 0, "last_day": -1, "pieces": 0}
var _dragon_forge_misses: Dictionary = {}
var collection_id := "dragon"
var _collections: Dictionary = {}
var _boards: Array[int] = [0, 0, 0, 0]
var _claimed: int = 0
var _rng := RandomNumberGenerator.new()
var _gold_final_misses: Array[int] = [0, 0, 0, 0]
var _forge_requests: Dictionary = {}
var _undo_history: Array[Dictionary] = []
var _boss_rewards: Dictionary = {}
var _element_order: Array[int] = []
var _unseen_pearls := 0
var _pearl_notice_version := 0
var owns_base: bool = false
var claimed_prestige: bool = false
var _tried: Dictionary = {}   # "collection:variant" of the skins the player has worn at least once (a new skin is not)
var _prestige_pieces: int = 0   # pieces of the prestige board of the current collection
var _prestige_misses: int = 0   # misses on its last gold piece (the guarantee)


func _init(save_path: String = SAVE_PATH) -> void:
	_save_path = save_path
	var save := ConfigFile.new()
	var primary_exists := FileAccess.file_exists(_save_path)
	var backup_exists := FileAccess.file_exists(_save_path + ".bak")
	if not primary_exists and not backup_exists:
		_shuffle_elements()
		_save_blocked = not _save()
		return

	var primary_error := _read_save(_save_path, save)
	var recovering := primary_error != OK
	if recovering:
		save = ConfigFile.new()
		if primary_error == ERR_UNAVAILABLE or _read_save(_save_path + ".bak", save) != OK:
			_block_save()
			_shuffle_elements()
			return
		if primary_exists:
			if primary_error not in [ERR_PARSE_ERROR, ERR_FILE_CORRUPT]:
				_block_save()
			else:
				var archive := "%s.corrupt-%d-%d" % [_save_path, OS.get_process_id(), Time.get_ticks_usec()]
				if DirAccess.copy_absolute(_save_path, archive) != OK:
					_block_save()
	_owner_id = int(save.get_value("demo", "owner_id", 0))
	_collections = save.get_value("demo", "collections", {})
	_ready_notice_seen = save.get_value("demo", "ready_notice_seen", {})
	_equipped_skins = save.get_value("demo", "equipped_skins", {})
	var saved_tried = save.get_value("demo", "tried", {})
	_tried = saved_tried if saved_tried is Dictionary else {}
	for worn in _equipped_skins:  # a skin worn before this was tracked counts as tried
		_tried["%s:%d" % [worn, int(_equipped_skins[worn])]] = true
	var migrate_wallet := not save.has_section_key("forge", "pearls")
	_pearls = maxi(0, int(save.get_value("forge", "pearls", 0)))
	_exchange_gold_spent = maxi(0, int(save.get_value("forge", "exchange_gold_spent", 0)))
	_exchange_week = int(save.get_value("forge", "exchange_week", -1))
	_exchange_week_quantity = clampi(int(save.get_value("forge", "exchange_week_quantity", 0)), 0, PEARL_WEEK_LIMIT)
	if migrate_wallet:
		_pearls = maxi(0, int(save.get_value("forge", "universal_pearls", 0)))
		if save.has_section("boss_power"):
			for tier in save.get_section_keys("boss_power"):
				_pearls += maxi(0, int(save.get_value("boss_power", tier, 0)))
		else:
			_pearls += maxi(0, int(save.get_value("forge", "power", 0)))
			_pearls += floori(maxi(0, int(save.get_value("forge", "coins", 0))) / 10.0)
	_forge_requests = save.get_value("forge", "requests", {})
	_boss_rewards = save.get_value("forge", "boss_rewards", {})
	owns_base = bool(save.get_value("demo", "owns_base", false))
	_claimed = int(save.get_value("demo", "claimed", 0)) & 15
	claimed_prestige = bool(save.get_value("demo", "claimed_prestige", false))
	_prestige_pieces = int(save.get_value("demo", "prestige_pieces", 0)) & FULL_BOARD
	_prestige_misses = clampi(int(save.get_value("demo", "prestige_misses", 0)), 0, PRESTIGE_FINAL_GUARANTEE - 1)
	_revoke_unforged_prestige()
	for board in BOARD_COUNT:
		_boards[board] = int(save.get_value("boards", str(board), 0)) & FULL_BOARD
		_gold_final_misses[board] = clampi(int(save.get_value("gold_misses", str(board), 0)), 0, GOLD_FINAL_GUARANTEE - 1)
	_reward_claims = save.get_value("forge", "reward_claims", {})
	_dragon_starter = save.get_value("demo", "dragon_starter", _dragon_starter)
	_dragon_forge_misses = save.get_value("forge", "dragon_misses", {})
	_unseen_pearls = clampi(int(save.get_value("forge", "unseen_pearls", 0)), 0, pearl_total())
	var saved_order: Array = save.get_value("demo", "element_order", [])
	for board in saved_order:
		if board is int and board >= 0 and board < BOARD_COUNT and not _element_order.has(board):
			_element_order.append(board)
	if _element_order.size() != BOARD_COUNT:
		_shuffle_elements(true)
		migrate_wallet = true
	if not _save_blocked:
		if recovering or migrate_wallet:
			_save_blocked = not _save()
		elif not backup_exists or _read_save(_save_path + ".bak", ConfigFile.new()) != OK:
			_backup_save()


## Earlier versions gave the prestige skin as soon as the other skins were claimed, without forging it. It now has its
## own board, so a prestige skin without its nine forged pieces is taken back (the player forges it from the board).
func _revoke_unforged_prestige() -> void:
	if claimed_prestige and _prestige_pieces != FULL_BOARD:
		claimed_prestige = false
	for id in _collections:
		var state: Dictionary = _collections[id]
		if bool(state.get("prestige", false)) and (int(state.get("prestige_pieces", 0)) & FULL_BOARD) != FULL_BOARD:
			state["prestige"] = false


func can_save_progress() -> bool:
	return not _save_blocked


func _block_save() -> void:
	_save_blocked = true
	push_warning("Skin puzzle progress could not be loaded safely: %s" % _save_path)


static func _read_save(path: String, save: ConfigFile) -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var error := save.load(path)
	if error != OK:
		return error
	if not (save.has_section("demo") or save.has_section("forge") or save.has_section("boards") or save.has_section("boss_power")):
		return ERR_FILE_CORRUPT
	var version = save.get_value("demo", "schema_version", 0)
	if not version is int or version < 0:
		return ERR_FILE_CORRUPT
	if version > SAVE_VERSION:
		return ERR_UNAVAILABLE

	if version >= 1:
		# ConfigFile can parse a valid prefix of a truncated save.
		if not save.has_section_key("forge", "pearls") or not save.has_section_key("demo", "collections"):
			return ERR_FILE_CORRUPT
		for board in BOARD_COUNT:
			if not save.get_value("boards", str(board), null) is int:
				return ERR_FILE_CORRUPT
			if not save.get_value("gold_misses", str(board), null) is int:
				return ERR_FILE_CORRUPT
	elif not _has_legacy_progress(save):
		return ERR_FILE_CORRUPT

	for key in ["collections", "ready_notice_seen", "equipped_skins"]:
		if not save.get_value("demo", key, {}) is Dictionary:
			return ERR_FILE_CORRUPT
	for key in ["requests", "boss_rewards", "reward_claims"]:
		if not save.get_value("forge", key, {}) is Dictionary:
			return ERR_FILE_CORRUPT
	if not save.get_value("demo", "element_order", []) is Array:
		return ERR_FILE_CORRUPT
	for key in ["pearls", "universal_pearls", "power", "coins", "exchange_gold_spent", "exchange_week", "exchange_week_quantity", "unseen_pearls"]:
		var value = save.get_value("forge", key, 0)
		if not (value is int or (value is float and is_finite(value))):
			return ERR_FILE_CORRUPT
	if version >= 2 and (not save.has_section_key("demo", "dragon_starter") or not save.has_section_key("forge", "dragon_misses")):
		return ERR_FILE_CORRUPT
	var starter = save.get_value("demo", "dragon_starter", {"days": 0, "last_day": -1, "pieces": 0})
	if not starter is Dictionary:
		return ERR_FILE_CORRUPT
	var days = starter.get("days")
	var last_day = starter.get("last_day")
	var pieces = starter.get("pieces")
	if not (days is int and days >= 0 and days <= DRAGON_STARTER_MILESTONES[-1]
			and last_day is int and last_day >= -1 and pieces is int and pieces >= 0 and pieces <= FULL_BOARD):
		return ERR_FILE_CORRUPT
	var dragon_misses = save.get_value("forge", "dragon_misses", {})
	if not dragon_misses is Dictionary:
		return ERR_FILE_CORRUPT
	for key in dragon_misses:
		var count = dragon_misses[key]
		if not (key is int and key >= 0 and key < BOARD_COUNT * COLOR_NAMES.size()
				and count is int and count >= 0 and count < DRAGON_FORGE_GUARANTEE):
			return ERR_FILE_CORRUPT
	for state in save.get_value("demo", "collections", {}).values():
		if not state is Dictionary:
			return ERR_FILE_CORRUPT
		for key in ["boards", "misses", "order"]:
			var values = state.get(key, [])
			if not values is Array:
				return ERR_FILE_CORRUPT
			if key != "order" and state.has(key) and values.size() != BOARD_COUNT:
				return ERR_FILE_CORRUPT
			for value in values:
				if not value is int:
					return ERR_FILE_CORRUPT
	return OK


static func _has_legacy_progress(save: ConfigFile) -> bool:
	for key in ["pearls", "universal_pearls", "power", "coins"]:
		if save.has_section_key("forge", key):
			return true
	for key in ["owns_base", "claimed", "claimed_prestige", "element_order", "collections"]:
		if save.has_section_key("demo", key):
			return true
	for board in BOARD_COUNT:
		if save.has_section_key("boards", str(board)):
			return true
	return save.has_section("boss_power") and not save.get_section_keys("boss_power").is_empty()


func _backup_save() -> void:
	var backup_path := _save_path + ".bak"
	var temp_path := backup_path + ".tmp"
	var error := DirAccess.copy_absolute(_save_path, temp_path)
	if error == OK:
		error = DirAccess.rename_absolute(temp_path, backup_path)
	if error != OK:
		push_warning("Could not update skin puzzle progress backup: %s" % error_string(error))


func select_collection(id: String) -> void:
	if id == collection_id or not COLLECTION_IDS.has(id):
		return
	_store_collection()
	collection_id = id
	var state: Dictionary = _collections.get(id, {})
	_boards.assign(state.get("boards", [0, 0, 0, 0]))
	_gold_final_misses.assign(state.get("misses", [0, 0, 0, 0]))
	_element_order.assign(state.get("order", []))
	_claimed = int(state.get("claimed", 0))
	claimed_prestige = bool(state.get("prestige", false))
	_prestige_pieces = int(state.get("prestige_pieces", 0)) & FULL_BOARD
	_prestige_misses = clampi(int(state.get("prestige_misses", 0)), 0, PRESTIGE_FINAL_GUARANTEE - 1)
	owns_base = bool(state.get("base", false))
	if _element_order.is_empty():
		_shuffle_elements()


func _store_collection() -> void:
	_collections[collection_id] = {
		"boards": _boards.duplicate(), "misses": _gold_final_misses.duplicate(),
		"order": _element_order.duplicate(), "claimed": _claimed,
		"prestige": claimed_prestige, "base": owns_base,
		"prestige_pieces": _prestige_pieces, "prestige_misses": _prestige_misses,
	}


func collection_status(id: String) -> Dictionary:
	if id == collection_id:
		_store_collection()
	return _collections.get(id, {})


func board_count() -> int:
	return 3 if GUN_COLLECTION_ITEMS.has(collection_id) else BOARD_COUNT


func has_base_skin(id: String) -> bool:
	if id == "carrot":
		var items := ItemsManager.getInstance()
		if items.hasItem(30081) or items.hasItem(31017):
			return true
		if int(LobbyModule.getInstance().getMyUserInfo().get("userId",0)) > 0:
			return false
	if id == "dragon":
		return ItemsManager.getInstance().hasItem(20997) or bool(collection_status(id).get("base", false))
	if GUN_COLLECTION_ITEMS.has(id):
		return ItemsManager.getInstance().hasItem(GUN_COLLECTION_ITEMS[id]) or bool(collection_status(id).get("base", false))
	var index := COLLECTION_IDS.find(id)
	if index < 0:
		return false
	var skin_id: int = BASE_SKIN_IDS[index]
	if skin_id > 0 and (InventoryUtils.checkItemIsFishSkinDefault(skin_id) or ItemsManager.getInstance().hasItem(skin_id)):
		return true
	return bool(collection_status(id).get("base", false))


static func gun_collection_item(id: String) -> int:
	var canonical: int = GUN_COLLECTION_ITEMS.get(id, -1)
	if id != "carrot":
		return canonical
	var current := ItemSet.getMine().getGunSkin()
	if current and [30081,31017].has(current.getId()):
		return current.getId()
	return 31017 if not ItemsManager.getInstance().hasItem(30081) and ItemsManager.getInstance().hasItem(31017) else 30081


static func shared():
	var user_id := int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))
	if _shared == null or _shared_user_id != user_id:
		var progress_script = load("res://scenes/event/skin_puzzle_demo/progress.gd")
		var path := SAVE_PATH
		if user_id > 0:
			var account_path := "user://skin_puzzle_prototype_%d.cfg" % user_id
			if FileAccess.file_exists(account_path) or FileAccess.file_exists(account_path + ".bak"):
				path = account_path
			else:
				var legacy := ConfigFile.new()
				if _read_save(SAVE_PATH, legacy) != OK:
					legacy = ConfigFile.new()
					_read_save(SAVE_PATH + ".bak", legacy)
				var owner_id := int(legacy.get_value("demo", "owner_id", 0))
				if owner_id > 0 and owner_id != user_id:
					path = account_path
		_shared = progress_script.new(path)
		_shared_user_id = user_id
		if user_id > 0 and _shared._owner_id == 0 and _shared.can_save_progress():
			_shared._owner_id = user_id
			_shared._save()
	return _shared


static func sandbox_gold(game_gold: float) -> float:
	if not PrototypeQA.enabled() and (not OS.is_debug_build() or GC.SERVER_ID != GC.SERVER_SANDBOX):
		return game_gold
	return shared().exchange_gold_available(int(game_gold))


static func reward_activity(source: String, claim_ids: Array, pearls_per_claim := 1) -> void:
	if not PrototypeQA.enabled() and (not OS.is_debug_build() or GC.SERVER_ID != GC.SERVER_SANDBOX):
		return
	var user_id := int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))
	if user_id <= 0:
		return
	var progress = shared()
	var starter_day := _local_day(TimeUtil.now()) if source == "daily_set" else -1
	progress.grant_activity("%d/%s" % [user_id, source], claim_ids, pearls_per_claim, starter_day)


func grant_activity(source: String, claim_ids: Array, pearls_per_claim := 1, starter_day := -1) -> int:
	if pearls_per_claim <= 0:
		return 0
	var added: Array[String] = []
	for claim_id in claim_ids:
		var key := "%s/%s" % [source, claim_id]
		if not _reward_claims.has(key):
			_reward_claims[key] = true
			added.append(key)
	var amount := added.size() * pearls_per_claim
	if amount > 0 and not _credit_activity_pearls(amount, starter_day):
		for key in added:
			_reward_claims.erase(key)
		return 0
	return amount


static func _local_day(unix_time: float) -> int:
	return floori((unix_time + 7 * 3600) / 86400.0)


func dragon_starter_days() -> int:
	return _dragon_starter.days


func dragon_starter_done_today() -> bool:
	return int(_dragon_starter.last_day) >= _local_day(TimeUtil.now())


func dragon_starter_next_day() -> int:
	var board := _board_pieces(DRAGON_STARTER_BOARD, "dragon")
	if board == FULL_BOARD or owns_variant("dragon", DRAGON_STARTER_BOARD):
		return 0
	for day: int in DRAGON_STARTER_MILESTONES:
		if day > dragon_starter_days():
			return day
	return 0


func _credit_activity_pearls(amount: int, starter_day: int) -> bool:
	var before := _dragon_starter.duplicate()
	if starter_day > int(_dragon_starter.last_day) and dragon_starter_next_day() > 0:
		_dragon_starter.last_day = starter_day
		_dragon_starter.days += 1
		if DRAGON_STARTER_MILESTONES.has(dragon_starter_days()):
			var board := _board_pieces(DRAGON_STARTER_BOARD, "dragon")
			for slot in PIECE_COUNT:
				var bit := 1 << slot
				if (board & bit) == 0:
					_dragon_starter.pieces |= bit
					break
	if add_universal_pearls(amount):
		return true
	_dragon_starter = before
	return false


func add_universal_pearls(amount: int, undo_label := "") -> bool:
	if amount <= 0:
		return false
	var before := _capture_undo(undo_label) if not undo_label.is_empty() else {}
	_pearls += amount
	_unseen_pearls += amount
	if before.is_empty():
		if not _save():
			_pearls -= amount
			_unseen_pearls -= amount
			return false
	elif not _commit_undo(before):
		return false
	PearlRewardOverlay.show_reward(amount)
	return true


func exchange_gold_available(game_gold: int) -> int:
	return maxi(0, game_gold - _exchange_gold_spent)


static func pearl_exchange_week(unix_time: float) -> int:
	# Unix epoch starts on Thursday. Align to Monday at midnight in UTC+7.
	return floori((unix_time + 7 * 3600 - 4 * 86400) / 604800.0)


func pearls_exchanged_in_week(week: int) -> int:
	return _exchange_week_quantity if _exchange_week == week else 0


func pearl_exchange_cost(amount: int, week: int) -> int:
	var used := pearls_exchanged_in_week(week)
	if amount <= 0 or amount > PEARL_WEEK_LIMIT - used:
		return -1
	var discounted := mini(amount, maxi(0, PEARL_DISCOUNT_LIMIT - used))
	return discounted * PEARL_DISCOUNT_PRICE + (amount - discounted) * PEARL_STANDARD_PRICE


func buy_pearls_with_gold(game_gold: int, cost: int, amount: int, quoted_week: int) -> bool:
	var week := pearl_exchange_week(TimeUtil.now())
	var current_cost := pearl_exchange_cost(amount, week)
	if quoted_week != week or current_cost <= 0 or current_cost != cost or exchange_gold_available(game_gold) < current_cost:
		return false
	var before := _capture_undo("đổi vàng lấy ngọc")
	_exchange_week_quantity = pearls_exchanged_in_week(week) + amount
	_exchange_week = week
	_exchange_gold_spent += current_cost
	_pearls += amount
	_unseen_pearls += amount
	return _commit_undo(before)


func _shuffle_elements(keep_started := false) -> void:
	_element_order.clear()
	var remaining: Array[int] = []
	for board in board_count():
		if keep_started and _board_pieces(board, collection_id) != 0 and not is_claimed(board):
			_element_order.append(board)
		else:
			remaining.append(board)
	remaining.shuffle()
	_element_order.append_array(remaining)


func next_element(skip_complete := false) -> int:
	for board in _element_order:
		if not is_claimed(board) and (not skip_complete or not is_complete(board)):
			return board
	return -1


func pearl_total() -> int:
	return _pearls


func unseen_pearls() -> int:
	return mini(_unseen_pearls, pearl_total())


func acknowledge_pearls(amount: int = -1, ready := false) -> void:
	var before := _unseen_pearls
	var was_ready := has_seen_ready_notice()
	_unseen_pearls -= before if amount < 0 else mini(before, amount)
	if ready:
		_ready_notice_seen[collection_id] = true
	if before == _unseen_pearls and (not ready or was_ready):
		return
	if _save():
		_pearl_notice_version += 1
	else:
		_unseen_pearls = before
		if not was_ready:
			_ready_notice_seen.erase(collection_id)


func has_seen_ready_notice() -> bool:
	return _ready_notice_seen.has(collection_id)


func clear_ready_notice() -> void:
	if not _ready_notice_seen.erase(collection_id):
		return
	if not _save():
		_ready_notice_seen[collection_id] = true


func owns_variant(id: String, variant: int) -> bool:
	var state := collection_status(id)
	if variant == BOARD_COUNT:
		return bool(state.get("prestige", false))
	return variant >= 0 and variant < BOARD_COUNT and (int(state.get("claimed", 0)) & (1 << variant)) != 0


func equipped_variant(id: String) -> int:
	var variant := int(_equipped_skins.get(id, -1))
	return variant if owns_variant(id, variant) else -1


func equip_variant(id: String, variant: int) -> bool:
	if not COLLECTION_IDS.has(id) or (variant != -1 and not owns_variant(id, variant)):
		return false
	if not can_save_progress():
		return false
	var previous := _equipped_skins.duplicate()
	var previous_tried := _tried.duplicate()
	if variant == -1:
		_equipped_skins.erase(id)
	else:
		if GUN_COLLECTION_ITEMS.has(id) or id == "dragon":
			for collection in GUN_COLLECTION_ITEMS:
				_equipped_skins.erase(collection)
			if GUN_COLLECTION_ITEMS.has(id):
				_equipped_skins.erase("dragon")
		_equipped_skins[id] = variant
		_tried["%s:%d" % [id, variant]] = true
	if _save():
		return true
	_tried = previous_tried
	_equipped_skins = previous
	return false


func clear_equipped_variants() -> bool:
	if not can_save_progress():
		return false
	var previous := _equipped_skins.duplicate()
	_equipped_skins.clear()
	if _save():
		return true
	_equipped_skins = previous
	return false


static func boss_reward(fish_type: int) -> int:
	if EASY_BOSSES.has(fish_type):
		return 1
	if HARD_BOSSES.has(fish_type):
		return 2
	return 3 if RoomConstants.COUNTED_BOSSES.has(fish_type) else 0


func record_boss_catch(fish_type: int, event_id: String, counts_for_starter := true) -> int:
	if event_id.is_empty():
		return 0
	if _boss_rewards.has(event_id):
		return int(_boss_rewards[event_id])
	var reward := boss_reward(fish_type)
	if reward == 0:
		return 0
	_boss_rewards[event_id] = reward
	var starter_day := _local_day(TimeUtil.now()) if counts_for_starter else -1
	if not _credit_activity_pearls(reward, starter_day):
		_boss_rewards.erase(event_id)
		return 0
	return reward


func has_boss_reward(event_id: String) -> bool:
	return _boss_rewards.has(event_id)


func color_count(board: int, color: int) -> int:
	var count := 0
	for offset in PIECES_PER_COLOR:
		if has_piece(board, color * PIECES_PER_COLOR + offset):
			count += 1
	return count


func guarantee_left(board: int, color: int) -> int:
	var count := color_count(board, color)
	if count >= PIECES_PER_COLOR:
		return 0
	if board == PRESTIGE:
		return PRESTIGE_FINAL_GUARANTEE - _prestige_misses if color == GOLD and count == PIECES_PER_COLOR - 1 else 0
	if collection_id == "dragon":
		var misses := int(_dragon_forge_misses.get(board * COLOR_NAMES.size() + color, 0))
		if color == GOLD and count == PIECES_PER_COLOR - 1:
			misses = maxi(misses, _gold_final_misses[board])
		return DRAGON_FORGE_GUARANTEE - misses
	if color == GOLD and count == PIECES_PER_COLOR - 1:
		return GOLD_FINAL_GUARANTEE - _gold_final_misses[board]
	return 0


func _set_forge_misses(board: int, color: int, misses: int) -> void:
	if board == PRESTIGE:
		if color == GOLD and color_count(board, color) == PIECES_PER_COLOR - 1:
			_prestige_misses = misses
		return
	if collection_id == "dragon":
		var key := board * COLOR_NAMES.size() + color
		if misses == 0:
			_dragon_forge_misses.erase(key)
		else:
			_dragon_forge_misses[key] = misses
	if color == GOLD and color_count(board, color) == PIECES_PER_COLOR - 1:
		_gold_final_misses[board] = misses


func forge_cost(board: int, color: int) -> int:
	var count := color_count(board, color)
	if count >= PIECES_PER_COLOR:
		return 0
	return (PRESTIGE_COSTS if board == PRESTIGE else PIECE_COSTS)[color][count]


func forge_chance(board: int, color: int) -> int:
	var count := color_count(board, color)
	if count >= PIECES_PER_COLOR:
		return 0
	return 100 if guarantee_left(board, color) == 1 else (PRESTIGE_SUCCESS_PERCENTS if board == PRESTIGE else SUCCESS_PERCENTS)[color][count]


func forge_piece(board: int, color: int, request_id: String, target_piece := -1) -> int:
	if request_id.is_empty():
		return FORGE_UNAVAILABLE
	if _forge_requests.has(request_id):
		return int(_forge_requests[request_id])
	var before := _capture_undo("lượt ghép", board)
	var result := FORGE_UNAVAILABLE
	if ((board == PRESTIGE and prestige_unlocked() and not claimed_prestige) or (board >= 0 and board < board_count())) and color >= 0 and color < COLOR_NAMES.size():
		result = _try_forge(board, color, target_piece)
	_forge_requests[request_id] = result
	var saved := _save() if result == FORGE_UNAVAILABLE else _commit_undo(before)
	if not saved:
		_forge_requests.erase(request_id)
		return FORGE_UNAVAILABLE
	return result


func _try_forge(board: int, color: int, target_piece := -1) -> int:
	var first := color * PIECES_PER_COLOR
	var last := first + PIECES_PER_COLOR
	if target_piece != -1 and (target_piece < first or target_piece >= last or has_piece(board, target_piece)):
		return FORGE_UNAVAILABLE
	var chance := forge_chance(board, color)
	var cost := forge_cost(board, color)
	if chance == 0 or _pearls < cost:
		return FORGE_UNAVAILABLE
	_pearls -= cost
	var guaranteed_in := guarantee_left(board, color)
	if chance < 100 and _roll_forge() > chance:
		if guaranteed_in > 0:
			var limit := PRESTIGE_FINAL_GUARANTEE if board == PRESTIGE else (DRAGON_FORGE_GUARANTEE if collection_id == "dragon" else GOLD_FINAL_GUARANTEE)
			_set_forge_misses(board, color, limit - guaranteed_in + 1)
		return FORGE_FAILED
	if target_piece >= 0:
		first = target_piece
		last = target_piece + 1
	for piece in range(first, last):
		if not has_piece(board, piece):
			if guaranteed_in > 0:
				_set_forge_misses(board, color, 0)
			if board == PRESTIGE:
				_prestige_pieces |= 1 << piece
			else:
				_boards[board] |= 1 << piece
			return piece
	return FORGE_UNAVAILABLE


func _roll_forge() -> int:
	return _rng.randi_range(1, 100)



func _board_pieces(board: int, collection: String) -> int:
	if board == PRESTIGE:
		return _prestige_pieces if collection == collection_id else int(_collections.get(collection, {}).get("prestige_pieces", 0)) & FULL_BOARD
	var boards: Array = _boards if collection == collection_id else _collections.get(collection, {}).get("boards", [0, 0, 0, 0])
	var pieces := int(boards[board])
	if collection == "dragon" and board == DRAGON_STARTER_BOARD:
		pieces |= int(_dragon_starter.pieces)
	return pieces


func has_piece(board: int, piece: int) -> bool:
	return (_board_pieces(board, collection_id) & (1 << piece)) != 0


func count_pieces(board: int) -> int:
	var count := 0
	for piece in PIECE_COUNT:
		if has_piece(board, piece):
			count += 1
	return count


func count_total_pieces() -> int:
	var count := 0
	for board in board_count():
		count += count_pieces(board)
	return count


func count_claimed() -> int:
	var count := 0
	for board in board_count():
		if is_claimed(board):
			count += 1
	return count


func is_complete(board: int) -> bool:
	return _board_pieces(board, collection_id) == FULL_BOARD


func is_claimed(board: int) -> bool:
	return (_claimed & (1 << board)) != 0


func acquire_base() -> void:
	if owns_base:
		return
	var before := _capture_undo("mua Skin Gốc")
	owns_base = true
	_commit_undo(before)


## True when a skin is NEW to the player and not used yet: its board is full and it is not claimed, or it is claimed but has
## never been worn. A skin that was worn once never counts again, even after the player switches to another one.
## `variant` is the board index, or BOARD_COUNT for the prestige skin.
func variant_needs_attention(id: String, variant: int) -> bool:
	if not has_base_skin(id) or equipped_variant(id) == variant or _tried.has("%s:%d" % [id, variant]):
		return false
	var state := collection_status(id)
	if variant == BOARD_COUNT:
		return bool(state.get("prestige", false)) or (int(state.get("prestige_pieces", 0)) & FULL_BOARD) == FULL_BOARD
	if variant < 0 or variant >= BOARD_COUNT:
		return false
	if (int(state.get("claimed", 0)) & (1 << variant)) != 0:
		return true
	var boards: Array = state.get("boards", [0, 0, 0, 0])
	return (int(boards[variant]) & FULL_BOARD) == FULL_BOARD


## How many skins of this collection are new and not used yet: drives the red dots of the banner and the lobby icon.
func claimable_in(id: String) -> int:
	var total := 3 if GUN_COLLECTION_ITEMS.has(id) else BOARD_COUNT
	var count := 0
	for variant in total + 1:
		var index := BOARD_COUNT if variant == total else variant
		if variant_needs_attention(id, index):
			count += 1
	return count


func claimable_count() -> int:
	var count := 0
	for id in ["dragon"] + GUN_COLLECTION_ITEMS.keys():
		count += claimable_in(id)
	return count


func claim_skin(board: int) -> bool:
	if board < 0 or board >= board_count() or not has_base_skin(collection_id) or not is_complete(board) or is_claimed(board):
		return false
	var before := _capture_undo("nhận skin nguyên tố", board)
	_claimed |= 1 << board
	return _commit_undo(before)


## The prestige board can be forged once every skin of the collection is claimed (and the base gun is owned).
func prestige_unlocked() -> bool:
	return count_claimed() == board_count() and has_base_skin(collection_id)


## Claiming needs the prestige board forged complete: collecting the other skins no longer gives it.
func claim_prestige() -> bool:
	if not prestige_unlocked() or claimed_prestige or not is_complete(PRESTIGE):
		return false
	var before := _capture_undo("nhận skin hàng hiệu", BOARD_COUNT)
	claimed_prestige = true
	return _commit_undo(before)


func can_undo() -> bool:
	return not _undo_history.is_empty()


func undo_last_action() -> Dictionary:
	if not can_undo():
		return {}
	var current := _capture_undo("")
	var action: Dictionary = _undo_history.pop_back()
	select_collection(str(action.collection))
	var after_action := _capture_undo("")
	_restore_board_state(action)
	_pearls -= int(action.pearl_delta)
	if int(action.notice_version) == _pearl_notice_version:
		_unseen_pearls -= int(action.unseen_delta)
	_unseen_pearls = clampi(_unseen_pearls, 0, _pearls)
	if _save():
		return action
	_restore_board_state(after_action)
	select_collection(str(current.collection))
	_restore_board_state(current)
	_pearls = current.pearls
	_unseen_pearls = current.unseen
	_undo_history.append(action)
	return {}


func _capture_undo(label: String, board := -1) -> Dictionary:
	return {
		"label": label,
		"collection": collection_id,
		"board": board,
		"boards": _boards.duplicate(),
		"misses": _gold_final_misses.duplicate(),
		"dragon_misses": _dragon_forge_misses.duplicate(),
		"claimed": _claimed,
		"prestige": claimed_prestige,
		"prestige_pieces": _prestige_pieces,
		"prestige_misses": _prestige_misses,
		"base": owns_base,
		"exchange_gold_spent": _exchange_gold_spent,
		"exchange_week": _exchange_week,
		"exchange_week_quantity": _exchange_week_quantity,
		"pearls": _pearls,
		"unseen": _unseen_pearls,
		"notice_version": _pearl_notice_version,
	}


func _commit_undo(before: Dictionary) -> bool:
	before.pearl_delta = _pearls - int(before.pearls)
	before.unseen_delta = _unseen_pearls - int(before.unseen)
	_undo_history.append(before)
	if _save():
		return true
	_undo_history.pop_back()
	_restore_board_state(before)
	_pearls = before.pearls
	_unseen_pearls = before.unseen
	return false


func _restore_board_state(snapshot: Dictionary) -> void:
	_boards.assign(snapshot.boards)
	_gold_final_misses.assign(snapshot.misses)
	_dragon_forge_misses = snapshot.dragon_misses.duplicate()
	_claimed = snapshot.claimed
	claimed_prestige = snapshot.prestige
	_prestige_pieces = snapshot.prestige_pieces
	_prestige_misses = snapshot.prestige_misses
	owns_base = snapshot.base
	_exchange_gold_spent = snapshot.exchange_gold_spent
	_exchange_week = snapshot.exchange_week
	_exchange_week_quantity = snapshot.exchange_week_quantity


func reset() -> void:
	_undo_history.clear()
	_collections.clear()
	_ready_notice_seen.clear()
	_equipped_skins.clear()
	_tried.clear()
	collection_id = "dragon"
	_boards.fill(0)
	_claimed = 0
	_pearls = 0
	_exchange_gold_spent = 0
	_exchange_week = -1
	_exchange_week_quantity = 0
	_reward_claims.clear()
	_forge_requests.clear()
	_boss_rewards.clear()
	_gold_final_misses.fill(0)
	_dragon_forge_misses.clear()
	_dragon_starter = {"days": 0, "last_day": -1, "pieces": 0}
	owns_base = false
	claimed_prestige = false
	_prestige_pieces = 0
	_prestige_misses = 0
	_unseen_pearls = 0
	_shuffle_elements()
	_save()


func _save() -> bool:
	if _save_blocked:
		return false
	_store_collection()
	var dragon: Dictionary = _collections.get("dragon", {})
	var save := ConfigFile.new()
	save.set_value("forge", "pearls", _pearls)
	save.set_value("forge", "exchange_gold_spent", _exchange_gold_spent)
	save.set_value("forge", "exchange_week", _exchange_week)
	save.set_value("forge", "exchange_week_quantity", _exchange_week_quantity)
	save.set_value("forge", "requests", _forge_requests)
	save.set_value("forge", "boss_rewards", _boss_rewards)
	save.set_value("forge", "reward_claims", _reward_claims)
	save.set_value("forge", "dragon_misses", _dragon_forge_misses)
	save.set_value("forge", "unseen_pearls", unseen_pearls())
	save.set_value("demo", "schema_version", SAVE_VERSION)
	save.set_value("demo", "owner_id", _owner_id)
	save.set_value("demo", "collections", _collections)
	save.set_value("demo", "ready_notice_seen", _ready_notice_seen)
	save.set_value("demo", "equipped_skins", _equipped_skins)
	save.set_value("demo", "tried", _tried)
	save.set_value("demo", "dragon_starter", _dragon_starter)
	save.set_value("demo", "element_order", dragon.get("order", []))
	save.set_value("demo", "owns_base", dragon.get("base", false))
	save.set_value("demo", "claimed", dragon.get("claimed", 0))
	save.set_value("demo", "claimed_prestige", dragon.get("prestige", false))
	save.set_value("demo", "prestige_pieces", dragon.get("prestige_pieces", 0))
	save.set_value("demo", "prestige_misses", dragon.get("prestige_misses", 0))
	for board in BOARD_COUNT:
		save.set_value("boards", str(board), dragon.get("boards", [0, 0, 0, 0])[board])
		save.set_value("gold_misses", str(board), dragon.get("misses", [0, 0, 0, 0])[board])
	var temp_path := _save_path + ".tmp"
	var error := save.save(temp_path)
	if error == OK:
		error = DirAccess.rename_absolute(temp_path, _save_path)
	if error != OK:
		push_warning("Could not save skin puzzle prototype progress: %s" % error_string(error))
		return false
	_backup_save()
	changed.emit()
	return true
