## GunSkin — src/game/gun-skin (BaseGunSkin / SpineGunSkin / ConfigGunSkin): a spine cannon skin, rebuilt from
## gun_skin_config.json (tools/pipeline/gen_gun_skins.js runs every ConfigGunSkin per chair x super mode in
## cc_sandbox). Idle loops; a shot plays the shoot animation faster (time scale x attack speed) and goes back to idle.
## (reloadAtlas skins: each super mode has its own atlas in byChair, _build recreates the spine.)
## Shop preview: createForShop (BaseGunSkin.create + setUpForShop: the `shop` states, per super mode, no chair),
## showOff (idle 1.5 s, two shots) like the JS. TODO: endless boss time scale (endless boss module).
class_name GunSkin
extends Node2D

const CONFIG_PATH := "res://assets/common/config/gun_skin_config.json"
const TOOTHLESS_COSTUMES := ["ocean", "nature", "inferno", "thunder", "platinum"]
const CARROT_BASE_IDS := [30081, 31017]
const CARROT_COSTUMES := ["blossom", "bubble", "cake", "stars"]
const SWORD_COSTUMES := ["ninja", "celestial", "candy", "prestige"]
const CARROT_ROOM_FIT := {
	0: {
		"blossom": Vector2(0.558087,-10.585136),
		"bubble": Vector2(0.556818,-10.558712),
		"cake": Vector2(0.567130,-9.296634),
		"stars": Vector2(0.571096,-7.881701),
	},
	1: {
		"blossom": Vector2(0.690205,-3.441771),
		"bubble": Vector2(0.688636,-3.409091),
		"cake": Vector2(0.699769,-1.818707),
		"stars": Vector2(0.706294,-0.098339),
	},
	2: {
		"blossom": Vector2(1.038147,4.838215),
		"bubble": Vector2(1.038147,4.189373),
		"cake": Vector2(1.058333,7.067708),
		"stars": Vector2(1.064246,8.956006),
	},
}
const SWORD_ROOM_FIT := {
	"YoneCostumes_1": {
		"ninja": Vector2(1.224,24.111765),
		"celestial": Vector2(1.36,41.911765),
		"candy": Vector2(1.39726,49.788477),
		"prestige": Vector2(1.159091,19.468583),
	},
	"YoneCostumes_2": {
		"ninja": Vector2(1.354839,32.685009),
		"celestial": Vector2(1.507692,51.674208),
		"candy": Vector2(1.547368,59.551084),
		"prestige": Vector2(1.283843,27.812741),
	},
}
const Element := preload("res://scripts/room/logic/toothless_element.gd")
const SwordFX := preload("res://scripts/room/logic/sword_costume_fx.gd")

static var _configs: Dictionary = {}

var itemId := -1
var _cfg: Dictionary = {}
var _state: Dictionary = {}  # byChair[chair][superModeId]
var _spine: SpineSprite = null
var _superModeId := 0
var _indexShoot := 0
var _userId := -1
var _isShop := false
var _costumeSkin := ""
var _costumeChair := 0
var _showOffTween: Tween = null


static func _load() -> void:
	if _configs.is_empty() and FileAccess.file_exists(CONFIG_PATH):
		_configs = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))


static func has(id: int) -> bool:
	_load()
	return _configs.has(str(id))


## BaseGunSkin.create(itemId) + setChair + setSuperModeId
static func create(id: int, chair: int, superModeId: int = 0) -> GunSkin:
	_load()
	if not _configs.has(str(id)):
		return null
	var g := GunSkin.new()
	g.name = "_gunSkin"
	g.itemId = id
	g._cfg = _configs[str(id)]
	g._superModeId = clampi(superModeId, 0, 2)
	g._build(chair)
	return g


## BaseGunSkin.create(itemId) [+ setSuperModeId] + setUpForShop: upright, under the node's origin (medal / guild shop,
## item hint)
static func createForShop(id: int, superModeId: int = 0) -> GunSkin:
	_load()
	if not _configs.has(str(id)) or not (_configs[str(id)] as Dictionary).has("shop"):
		return null
	var g := GunSkin.new()
	g.name = "_gunSkin"
	g.itemId = id
	g._cfg = _configs[str(id)]
	g._isShop = true
	g._superModeId = clampi(superModeId, 0, 2)
	g._build(0)
	return g


func _build(chair: int) -> void:
	_costumeChair = chair
	if _spine:
		_spine.queue_free()
		_spine = null
	if _isShop:
		_state = _cfg["shop"].get(str(_superModeId), {})
	else:
		_state = _cfg["byChair"].get(str(clampi(chair, 0, 3)), {}).get(str(_superModeId), {})
	var sp: Dictionary = _state.get("sprite", {}).duplicate(true)
	if itemId == 20997 and TOOTHLESS_COSTUMES.has(_costumeSkin):
		sp["atlas"] = "texture/spine/gun-skin/ToothlessCostumes.atlas"
		sp["skin"] = _costumeSkin
	elif itemId == 30050 and SWORD_COSTUMES.has(_costumeSkin):
		sp["atlas"] = str(sp["atlas"]).replace("Yone_", "YoneCostumes_")
		sp["skin"] = _costumeSkin
	elif CARROT_BASE_IDS.has(itemId) and CARROT_COSTUMES.has(_costumeSkin):
		sp["atlas"] = "texture/spine/gun-skin/CarrotSingerCostumes.atlas"
		sp["skin"] = _costumeSkin
		if not _isShop:
			# This outfit uses the complete sword/shield form shown by the x10,000 preview.
			var full_form: Dictionary = _configs["31017"]["byChair"][str(clampi(chair,0,3))]["2"]["sprite"]
			for property: String in ["x","y","scaleX","scaleY","rotation"]:
				sp[property] = full_form[property]
	var node := CCNodeTree.build(sp)
	add_child(node)
	_spine = node as SpineSprite
	if _spine == null:
		return
	if itemId == 30050 and not _isShop and SWORD_COSTUMES.has(_costumeSkin):
		# Match the default character's visible height and foot line, preserving costume proportions.
		var room_sizes: Dictionary = SWORD_ROOM_FIT.get(str(sp.get("atlas", "")).get_file().get_basename(), {})
		var fit: Vector2 = room_sizes.get(_costumeSkin, Vector2(1,0))
		_spine.position += (Vector2(0,fit.y)*_spine.scale).rotated(_spine.rotation)
		_spine.scale *= fit.x
	if CARROT_BASE_IDS.has(itemId) and CARROT_COSTUMES.has(_costumeSkin):
		_spine.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if not _isShop:
			var fit: Vector2 = CARROT_ROOM_FIT[2].get(_costumeSkin,Vector2(1,0))
			_spine.position += (Vector2(0,fit.y)*_spine.scale).rotated(_spine.rotation)
			_spine.scale *= fit.x
	Element.apply_spine_fx(_spine, _costumeSkin)
	if itemId == 30050:
		SwordFX.apply(_spine, _costumeSkin)
	var skin = sp.get("skin")
	if skin is String and skin != "":
		_spine.get_skeleton().set_skin_by_name(skin)
		_spine.get_skeleton().set_slots_to_setup_pose()
	_applyMixes(sp.get("mixes", []))
	_spine.animation_completed.connect(_onAnimationCompleted)
	playAnimIdle()


## setMix(from, to, d): stored on the (shared) skeleton data once per atlas
func _applyMixes(mixes: Array) -> void:
	var data := _spine.skeleton_data_res
	if data == null or mixes.is_empty() or data.has_meta(&"gun_skin_mixes"):
		return
	var arr: Array[SpineAnimationMix] = []
	for m in mixes:
		var mix := SpineAnimationMix.new()
		mix.from = m[0]
		mix.to = m[1]
		mix.mix = m[2]
		arr.append(mix)
	data.animation_mixes = arr
	data.set_meta(&"gun_skin_mixes", true)


func set_costume_skin(skin_name: String) -> void:
	var supported := (itemId == 20997 and TOOTHLESS_COSTUMES.has(skin_name)) or (itemId == 30050 and SWORD_COSTUMES.has(skin_name)) or (CARROT_BASE_IDS.has(itemId) and CARROT_COSTUMES.has(skin_name))
	var next := skin_name if supported else ""
	if next == _costumeSkin:
		return
	_costumeSkin = next
	_build(_costumeChair)


func getWidth() -> float:
	return _cfg.get("width", 120)


func getIdleAnimationName() -> String:
	return _state.get("idle", _cfg.get("idle", "idle"))


func _isRotatingShootAnim() -> bool:
	return _cfg.get("rotatingShootAnims") is Array and (_superModeId > 0 or _cfg.get("rotateShootAnimsInAllModes", false))


func getShootAnimationName() -> String:
	if _isRotatingShootAnim():
		var anims: Array = _cfg["rotatingShootAnims"]
		return anims[_indexShoot % anims.size()]
	var byMode = _cfg.get("shootByModeId")
	if byMode is Dictionary:
		return byMode.get(str(_superModeId), byMode.get("0", "shoot"))
	return _state.get("shoot", _cfg.get("shoot", "shoot"))


func isShootAnimationName(n: String) -> bool:
	var rot = _cfg.get("rotatingShootAnims")
	if rot is Array and rot.has(n):
		return true
	return n == getShootAnimationName() or n == _cfg.get("shootSuper", "shoot_super")


func playAnimIdle() -> void:
	if _spine == null:
		return
	_spine.get_animation_state().set_animation(getIdleAnimationName(), true, 0)
	_spine.get_animation_state().set_time_scale(1.0)


## playAnimShoot: time scale x (1 + item / pegasus attack speed bonus)
func playAnimShoot() -> void:
	if _spine == null:
		return
	var bonus := ItemsManager.getInstance().getItemsBuffWithAttributeTypeCached(ItemConstants.ATTRIBUTE_TYPE.BONUS_ATTACKS_SPEED) / 100.0
	var pegasus := SkillInfo.getPegasusInfo(_userId)
	if pegasus and _userId == LobbyModule.getInstance().getMyUserInfo().get("userId", -2):
		bonus += pegasus.bonusAttackSpeed * 0.01
	_spine.get_animation_state().set_time_scale(_cfg.get("timeScale", 2.5) * (1 + bonus))
	var n: String = _cfg.get("shootSuper", "shoot_super") if _cfg.get("useShootSuperInSuperMode", false) and _superModeId > 0 else getShootAnimationName()
	_spine.get_animation_state().set_animation(n, false, 0)
	if _isRotatingShootAnim():
		_indexShoot += 1


func _onAnimationCompleted(_s, _state_, entry) -> void:
	var anim = entry.get_animation() if entry else null
	if anim == null or isShootAnimationName(anim.get_name()):
		playAnimIdle()


func setUserId(id: int) -> void:
	_userId = id


func setSuperModeId(id: int, chair: int) -> void:
	if clampi(id, 0, 2) == _superModeId:
		return
	_superModeId = clampi(id, 0, 2)
	_build(chair)


func stopAnim() -> void:
	if _spine:
		_spine.get_animation_state().clear_tracks()


## showOff: idle, 1.5 s, shoot, 0.2 s, shoot, 0.2 s, forever
func showOff() -> void:
	if _showOffTween:
		_showOffTween.kill()
	_showOffTween = create_tween().set_loops()
	_showOffTween.tween_callback(playAnimIdle)
	_showOffTween.tween_interval(1.5)
	_showOffTween.tween_callback(playAnimShoot)
	_showOffTween.tween_interval(0.2)
	_showOffTween.tween_callback(playAnimShoot)
	_showOffTween.tween_interval(0.2)


func isSuperMode() -> bool:
	return _superModeId > 0



# ──────────────────────── Stickers (GunSkinRegistry._applyStickerConfig) ────────────────────────

func onCaughtBoss() -> void:
	_applyStickerConfig(_cfg.get("onCaughtBoss"))


func onBankrupt() -> void:
	_applyStickerConfig(_cfg.get("onBankrupt"))


## {value} | {byMode: {normal, super}} | {bySuperModeId: {0, 1, 2}} -> sent as a chat emo (a sticker frame)
func getSticker(cfg) -> String:
	if not cfg is Dictionary:
		return ""
	if cfg.get("value"):
		return str(cfg["value"])
	if cfg.get("byMode") is Dictionary:
		return str(cfg["byMode"].get("super" if _superModeId > 0 else "normal", ""))
	if cfg.get("bySuperModeId") is Dictionary:
		return str(cfg["bySuperModeId"].get(str(_superModeId), ""))
	return ""


func _applyStickerConfig(cfg) -> void:
	var s := getSticker(cfg)
	if s != "":
		RoomModule.getInstance().cmdSendChatEmo(s)
