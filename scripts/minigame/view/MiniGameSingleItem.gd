## MiniGameSingleItem — ported from src/game/mini-game/view/MiniGameSingleItem.js (+ MiniGameItem.js)
## One tile of the mini-game menu: idle spine, title image, invisible button, "unlock at level N" text when locked.
## The JS subclasses (MiniGameDiceGoldItem, MiniGameDiceGemItem, MiniGameFlipFishItem, MiniGameBingoItem,
## MiniGameBasicSlotItem, MiniGamePokerItem, MiniGameEndlessBoss) are one class here, picked by id (create(id)).
## Node = Cocos widget (DESIGN_SIZE, anchor 0.5 = pivot_offset); place with UIUtils.setCocosPosition.
## TODO(GĐ5): NocIndex banner item (MiniGameNocIndexItem, NocIndexIcon.js) with the NocIndex port; endless boss
##            red dot (EndlessBossManager.canPlay / hasPaymentReddot) and enter request.
class_name MiniGameSingleItem
extends Control

const MINIGAME_ID := MiniGameConstants.MINIGAME_ID
const SCALE_SPINE := 0.93
const DESIGN_SIZE := Vector2(259, 245)
const COLOR_LOCK := Color8(50, 50, 50)

## id -> [spine atlas, title frame]
const CONFIG := {
	MINIGAME_ID.DICE_GAME_GOLD: [Res.spine_bcv_button_atlas, "text_BauCua_Vang.png"],
	MINIGAME_ID.DICE_GAME_GEM: [Res.spine_bckc_button_atlas, "text_BauCua_KC.png"],
	MINIGAME_ID.FLIP_FISH: [Res.spine_lc_button_atlas, "text_LatCa.png"],
	MINIGAME_ID.BINGO: [Res.spine_lt_button_atlas, "text_LoTo.png"],
	MINIGAME_ID.SLOT_THREE: [Res.spine_kbht_button_atlas, "text_KhoBauHaiTac.png"],
	MINIGAME_ID.ENDLESS_BOSS: [Res.spine_endless_boss_lobby_boss_octopus, "txt_endless_boss.png"],
}

var _id := 0
var _baseScale := 1.0
var _spine: Node2D = null
var _btn: Button = null
var _title: TextureRect = null
var _textRequiredLevel: Label = null
var _imgBg: TextureRect = null  # endless boss frame
var _tween: Tween = null


## MiniGameItem.create(id): null for ids without a tile yet
static func create(id: int) -> MiniGameSingleItem:
	if not CONFIG.has(id):
		return null
	var item := MiniGameSingleItem.new()
	item._id = id
	item._init_item()
	return item


## MiniGameItem.hasReddot(id): asked without building the item (lobby button uses it too)
static func hasReddot(id: int) -> bool:
	match id:
		MINIGAME_ID.ENDLESS_BOSS:
			return false  # TODO(GĐ5): EndlessBossManager.canPlay() or hasPaymentReddot()
		MINIGAME_ID.NOC_INDEX:
			return false  # TODO(GĐ5): NocIndexData.hasReddot()
	return false


func getID() -> int:
	return _id


func setID(id: int) -> void:
	_id = id


## setBaseScale(scale): layout scale; the press effect scales relative to it
func setBaseScale(s: float) -> void:
	_baseScale = s if s != 0 else 1.0
	scale = Vector2.ONE * _baseScale


func _init_item() -> void:
	name = "btn_minigame_" + MiniGameConstants.keyOf(_id).to_lower()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = DESIGN_SIZE
	pivot_offset = DESIGN_SIZE * 0.5
	_adjust()
	_addSpine()
	_addBtn()
	_addTitle()
	_addTextLevelRequired()
	_setLevelRequired()


## MiniGameEndlessBoss._adjust: frame image under the spine + red dot
func _adjust() -> void:
	if _id != MINIGAME_ID.ENDLESS_BOSS:
		return
	_imgBg = _image("btn_endless_boss.png")
	_imgBg.name = "_imgBg"
	add_child(_imgBg)
	# anchor (0.5, 0) at (w / 2, h * 0.45), scale SCALE_SPINE
	_imgBg.pivot_offset = Vector2(_imgBg.size.x * 0.5, _imgBg.size.y)
	_imgBg.scale = Vector2.ONE * SCALE_SPINE
	_imgBg.position = Vector2(DESIGN_SIZE.x * 0.5, DESIGN_SIZE.y * (1 - 0.45)) - _imgBg.pivot_offset
	var reddot := _image("common_reddot.png")
	reddot.name = "_imgReddot"
	_imgBg.add_child(reddot)
	reddot.position = Vector2(_imgBg.size.x * 0.97, _imgBg.size.y * 0.03) - reddot.size * 0.5
	reddot.visible = hasReddot(_id)


func _addSpine() -> void:
	var sp := SpineUtils.createFromAtlas(CONFIG[_id][0])
	if sp == null:
		return
	_spine = sp
	sp.name = "_spine"
	sp.get_animation_state().set_animation("idle", true, 0)
	add_child(sp)
	if _id == MINIGAME_ID.ENDLESS_BOSS:
		sp.scale = Vector2.ONE * 0.225 * SCALE_SPINE
		sp.position = Vector2(DESIGN_SIZE.x * 0.5, DESIGN_SIZE.y * (1 - 0.7))
	else:
		sp.scale = Vector2.ONE * SCALE_SPINE
		sp.position = DESIGN_SIZE * 0.5


## transparent ccui.Button of DESIGN_SIZE centred at (w / 2, h) (Cocos): covers the upper half and above
func _addBtn() -> void:
	_btn = Button.new()
	_btn.name = "_btn"
	_btn.flat = true
	_btn.focus_mode = Control.FOCUS_NONE
	for s in ["normal", "hover", "pressed", "disabled", "focus"]:
		_btn.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	_btn.size = DESIGN_SIZE
	_btn.position = Vector2(0, -DESIGN_SIZE.y * 0.5)
	add_child(_btn)
	_btn.button_down.connect(func():
		scale = Vector2.ONE * _baseScale * 0.975
		Sound.playSoundEffect(SoundEffects.button_click))
	_btn.button_up.connect(func(): scale = Vector2.ONE * _baseScale)
	_btn.pressed.connect(onClicked)


## title: anchor (0.5, 0) at (w / 2, h * 0.58), scaled down to 90 % of the tile width
func _addTitle() -> void:
	_title = _image(CONFIG[_id][1])
	_title.name = "_title"
	_title.z_index = 1
	add_child(_title)
	_title.pivot_offset = Vector2(_title.size.x * 0.5, _title.size.y)
	_title.position = Vector2(DESIGN_SIZE.x * 0.5, DESIGN_SIZE.y * (1 - 0.58)) - _title.pivot_offset
	if _title.size.x > 0:
		var sx := DESIGN_SIZE.x * 0.9 / _title.size.x
		if sx < 1:
			_title.scale = Vector2(sx, sx)


## "unlock at level N", centred at (btn.w / 2, btn.h * 1.1) in a 95 % text area
func _addTextLevelRequired() -> void:
	var msg := Localization.text("unlock_at").replace("@level@", str(getRequiredLevel()))
	var text := Label.new()
	text.name = "_textRequiredLevel"
	text.text = msg
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var s := LabelSettings.new()
	s.font = Utility.getDefaultFont()
	s.font_size = 35
	s.font_color = Color8(252, 206, 0)
	s.outline_color = Color8(86, 47, 31)
	s.outline_size = 4 * Utility.OUTLINE_FACTOR
	text.label_settings = s
	text.size = DESIGN_SIZE * 0.95
	text.position = Vector2(DESIGN_SIZE.x * 0.5, DESIGN_SIZE.y * (1 - 1.1)) - text.size * 0.5
	text.z_index = 4
	text.visible = false
	add_child(text)
	_textRequiredLevel = text


func _setLevelRequired() -> void:
	var currentLevel: int = int(LobbyModule.getInstance().getMyUserInfo().get("level", 0))
	setEnabled(currentLevel >= getRequiredLevel())


func setEnabled(enabled: bool) -> void:
	setButtonEnabled(enabled)
	_textRequiredLevel.visible = not enabled


func setButtonEnabled(enabled: bool) -> void:
	if _spine:
		_spine.modulate = Color.WHITE if enabled else Color(COLOR_LOCK, 0.9)
	_title.modulate = Color.WHITE if enabled else COLOR_LOCK
	if _imgBg:
		_imgBg.modulate = Color.WHITE if enabled else COLOR_LOCK
	_btn.disabled = not enabled
	_btn.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE


## getRequiredLevel: 1 after reborn, else the server's level for this mini-game
func getRequiredLevel() -> int:
	if int(LobbyModule.getInstance().getMyUserInfo().get("levelReborn", 0)) > 0:
		return 1
	var data: Dictionary = LobbyModule.getInstance()._data
	var FID := UnlockFeatureData.FEATURE_ID
	match _id:
		MINIGAME_ID.DICE_GAME_GOLD:
			return int(data.get("MINIGAME2_LIMIT_LEVEL", 0))
		MINIGAME_ID.DICE_GAME_GEM:
			return int(data.get("MINIGAME1_LIMIT_LEVEL", 0))
		MINIGAME_ID.FLIP_FISH:
			return int(data.get("MINIGAME3_LIMIT_LEVEL", 0))
		MINIGAME_ID.BINGO:
			return int(data.get("MINIGAME5_LIMIT_LEVEL", 0))
		MINIGAME_ID.SLOT_THREE:
			return UnlockFeatureData.getInstance().getLevelRequired(FID.SLOT3)
		MINIGAME_ID.POKER:
			return UnlockFeatureData.getInstance().getLevelRequired(FID.POKER)
		MINIGAME_ID.ENDLESS_BOSS:
			return UnlockFeatureData.getInstance().getLevelRequired(FID.ENDLESS_BOSS)
	return 0


## onClicked: enter the mini-game
func onClicked() -> void:
	match _id:
		MINIGAME_ID.SLOT_THREE:
			SlotThreeManager.getInstance().goToSlot3()
		MINIGAME_ID.DICE_GAME_GOLD:
			BCModule.getInstance().goToMinigame(BCUtils.BC_MODE.GOLD)
		MINIGAME_ID.DICE_GAME_GEM:
			BCModule.getInstance().goToMinigame(BCUtils.BC_MODE.GEM)
		MINIGAME_ID.FLIP_FISH:
			LatCaModule.getInstance().goToMinigame()
		MINIGAME_ID.BINGO:
			BingoManager.getInstance().goToMinigame()
		_:
			# TODO(GĐ5): EndlessBossManager sendEnterRequest
			PopupManager.showPopupUnavailable()


## show(delay): fade in after delay
func show_item(delayTime: float) -> void:
	modulate.a = 0.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(delayTime)
	_tween.tween_property(self, "modulate:a", 1.0, 0.2)


## UIUtils.createImageView(frame, PLIST_TEXTURE): image at its frame size
static func _image(frame: String) -> TextureRect:
	var img := TextureRect.new()
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.texture = ResMgr.getTexture(frame)
	if img.texture:
		img.size = img.texture.get_size()
	return img
