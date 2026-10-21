## GuildRewardPopup — ported from src/game/guild/view/GuildRewardPopup.js (layout Res.CLAIM_ITEM_LAYER_CCS): the
## guild gifts (daily request gift...): the gift box opens (spine "win_vang"), the items jump out of it onto a
## 3-column grid, then the title and "claim"; claim (button / tap anywhere / back key) flies them to the inventory
## button, then it closes and the guild's func queue goes on. GuildManager.showRewardPopup creates it.
class_name GuildRewardPopup
extends BaseNode

const BGR_OPACITY := 0.95

var _items: Array = []  # ItemCell
var _isClaimed := false
var _isDoneAnim := false
var _isHiding := false
var _spine: SpineSprite = null
var _bgr: ColorRect = null
var _imgTitle: Control
var _txtTitle: Label
var _txtClaim: Label
var _btnClaim: BaseButton
var _btnInventory: BaseButton


static func create() -> GuildRewardPopup:
	return GuildRewardPopup.new()


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_initBgr()
	_initCCS()
	_initSpine()
	_initState()
	_localize()


func _localize() -> void:
	_txtClaim.text = Localization.text("TXT_CLAIM")
	_txtTitle.text = Localization.text("TXT_YOU_GOT")
	Utility.reloadImageTexture(_imgTitle, "rankingChucMung.png")


func _initCCS() -> void:
	syncAllChild(Res.CLAIM_ITEM_LAYER_CCS)
	_imgTitle = ui("_imgTitle")
	_txtTitle = ui("_txtTitle")
	_txtClaim = ui("_txtClaim")
	_btnClaim = ui("_btnClaim")
	_btnInventory = ui("_btnInventory")
	_btnInventory.visible = false
	_btnClaim.pressed.connect(_onBtnClaimClicked)


## the open gift spine at (window centre x, 330) (Cocos), hidden until play
func _initSpine() -> void:
	_spine = SpineUtils.createFromAtlas(Res.spine_open_gift_atlas)
	if _spine:
		_spine.name = "_spine"
		_spine.visible = false
		add_child(_spine)


## UIUtils.addBlackLayer(this, 180) at 95 %: a tap anywhere claims
func _initBgr() -> void:
	_bgr = ColorRect.new()
	_bgr.name = "_bgr"
	_bgr.color = Color.BLACK
	_bgr.modulate.a = BGR_OPACITY
	_bgr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bgr.mouse_filter = Control.MOUSE_FILTER_STOP
	_bgr.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_onBtnClaimClicked())
	add_child(_bgr)


func _initState() -> void:
	_btnInventory.visible = false
	_imgTitle.visible = false
	_txtTitle.visible = false
	_btnClaim.visible = false


## the title at 86 % of the height, the spine at (centre, 330) once the layer has its size
func _ready() -> void:
	UIUtils.setCocosY(_imgTitle, _rootNode.size.y * 0.86)
	if _spine:
		_spine.position = Vector2(size.x * 0.5, size.y - 330)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_onBtnClaimClicked()


func _onBtnClaimClicked() -> void:
	if not _isDoneAnim or _isClaimed:
		return
	_collectItems()
	_btnInventory.visible = true
	RewardActions.scaleOut(_btnClaim, 0.1)
	RewardActions.scaleIn(_btnInventory, 0.1)


func _collectItems() -> void:
	_isClaimed = true
	var delay := 0.0
	for i in _items.size():
		var item: ItemCell = _items[i]
		if item:
			delay = i * 0.2
			RewardActions.collectItem(item.getID(), item.getAmount(), GameUtils.getWorldPosition(item), _btnInventory,
				self, delay)
			RewardActions.scaleFadeOut(item, 0.1, delay)
	var t := create_tween()
	t.tween_interval(delay + 1.5)
	t.tween_callback(_onItemsCollected)


func _onItemsCollected() -> void:
	_btnInventory.visible = false
	hide_popup()


## hide(): fade out, then removed and the guild's func queue goes on
func hide_popup() -> void:
	if not is_instance_valid(self) or not _isDoneAnim or _isHiding:
		return
	_isHiding = true
	create_tween().tween_property(_bgr, "modulate:a", 0.0, 0.2)
	if _spine:
		_spine.create_tween().tween_property(_spine, "modulate:a", 0.0, 0.2)
	ActionGame.hidePopup(_rootNode, func():
		queue_free()
		GuildManager.getInstance().shiftAndDoFuncQueue())


## items: ItemGiftData; ItemCells (glow, hidden) on a 3-column grid (200 x 130) around (50 %, 63.5 %) (Cocos)
func setItems(items: Array) -> void:
	for item in items:
		if item:
			var cell := ItemCell.create()
			cell.setID(item.getID())
			cell.setAmount(item.getAmount())
			cell.visible = false
			GuildInfoUi.addGlowYellow(cell)
			add_child(cell)
			_items.append(cell)
	var sz := size if size != Vector2.ZERO else BaseNode.DESIGN_SIZE
	EventUiUtils.layoutGrid(_items, Vector2(sz.x * 0.5, sz.y * 0.635), 200, 130, 3)


func getItems() -> Array:
	return _items


func isDoneAnim() -> bool:
	return _isDoneAnim


func play() -> void:
	playAnimOpenBank()


func playAnimOpenBank() -> void:
	if _spine:
		_spine.visible = true
		_spine.get_animation_state().set_animation("win_vang", false, 0)
	var t := create_tween()
	t.tween_interval(0.45)
	t.tween_callback(func(): playEffectJumpGifts(_spine.position if _spine else Vector2(size.x * 0.5, size.y - 330)))


## each item jumps (0.7 s, sine in-out, scale to 1.2) from the box to its grid place
func playEffectJumpGifts(pos: Vector2) -> void:
	var jumpHeight := 330 - size.y * 0.3 + 135
	for item in _items:
		var cell: ItemCell = item
		if cell == null:
			continue
		var jumpPos := cell.position
		cell.scale = Vector2.ZERO
		cell.visible = true
		cell.position = pos
		var t := cell.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		t.tween_method(func(k: float):
			cell.position = pos.lerp(jumpPos, k) - Vector2(0, jumpHeight * 4 * k * (1 - k))
			cell.scale = Vector2.ONE * 1.2 * k, 0.0, 1.0, 0.7)
	showComponents()


func showComponents() -> void:
	var t := create_tween()
	t.tween_interval(1.25)
	t.tween_callback(func():
		_imgTitle.visible = true
		ActionGame.showPopup(_imgTitle))
	t.tween_interval(0.3)
	t.tween_callback(func():
		_isDoneAnim = true
		_btnClaim.visible = true
		ActionGame.showPopup(_btnClaim))
