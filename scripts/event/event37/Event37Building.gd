## Event37Building — ported from src/game/event/event37/view/Event37Building.js (+ Event37GiftPanelBehavior.js,
## Event37ResultBuilding as ResultBuilding): a station on the map with its rewards bubble. Adopted from the map's
## nested "_buildingN" (zero-size node, origin = the Cocos position; the map's "_station" marker stays inside).
## The generated playCCSAnim* functions are rebuilt here: Active / Claimed / ShowRewards play the converted
## timelines; BuildingN only takes its two position tracks (the converted timeline also carries the default state
## of every node); PopupRewardLeft / Right are tweens like the generated code.
class_name Event37Building
extends BaseNode

var _index := 0
var _itemWidgets: Array = []
var _itemMap := {}
var _isClaimed := false
var _isGrandReward := false
var _isRewardsDropping := false
var _dropRewardsCallback: Callable
var _pressedCallback: Callable
var _hintDelegate: ItemHintDelegate = null
var _popupTween: Tween = null
var _particle: CCParticleSystem = null

var _root: Control
var _layoutRewards: Control
var _layoutBgRewards: Control
var _nodeReward: Control
var _spriteImage: Sprite2D
var _imgCheck: Control
var _imgBgNormal: Control
var _imgBgSpecial: Control
var _txtBuildingName: Label


static func adoptFrom(placeholder: Control) -> Event37Building:
	var b := Event37Building.new()
	EventUiUtils.adopt(b, placeholder)
	b._bind()
	return b


func _getLayoutName() -> String:
	return "Event37Building"


func _bind() -> void:
	_root = ui("_root")
	_layoutRewards = ui("_layoutRewards")
	_layoutBgRewards = ui("_layoutBgRewards")
	_nodeReward = ui("_nodeReward")
	_spriteImage = ui("_spriteImage")
	_imgCheck = ui("_imgCheck")
	_imgBgNormal = ui("_imgBgNormal")
	_imgBgSpecial = ui("_imgBgSpecial")
	_txtBuildingName = _nodes.get("_txtBuildingName")
	var req: Control = _nodes.get("_requiredImgBg")
	if req:
		req.self_modulate.a = 0  # a plain ccui.Layout (size marker); the converter gave it the editor tint
	_layoutRewards.visible = false
	playCCSAnimActive()
	# (not in the result building's layout)
	GameUtils.initPressableWithScaleAttachedNode(_nodes.get("_layoutTouch"), _onTouch, _root)
	GameUtils.initPressableWidget(_nodes.get("_btnChangeGrand"), _onTouch)


## the map's "_station" marker (a child of the instanced layout)
func getStation() -> Control:
	return _rootNode.get_node_or_null("_station")


func getRoot() -> Control:
	return _root


func _getHintParent() -> Node:
	return Event37Manager.getInstance().getScene()


func getIndex() -> int: return _index


func setIndex(value: int) -> void:
	_index = value
	playCCSAnimBuilding(value)
	if value < Event37Data.BUILDING_IMAGES.size():
		_spriteImage.texture = ResMgr.getTexture(Event37Data.BUILDING_IMAGES[value])
	if _txtBuildingName:
		_txtBuildingName.text = Localization.text("txt_event28_place_%d" % value).to_upper()
	_updateRewardImgBgSize()


func _updateRewardImgBgSize() -> void:
	var req: Control = _nodes.get("_requiredImgBg")
	var left: Control = _nodes.get("_imgBgNormalLeft")
	var right: Control = _nodes.get("_imgBgNormalRight")
	if not req or not left or not right:
		return
	var dx := EventUiUtils.getPos(req).x - EventUiUtils.getPos(_imgBgNormal).x
	var reqHalf := req.size.x / 2
	var normalHalf := _imgBgNormal.size.x / 2
	UIUtils.setCocosWidth(left, reqHalf - dx - normalHalf)
	UIUtils.setCocosWidth(right, reqHalf + dx - normalHalf)


func setPressedCallback(cb: Callable) -> void: _pressedCallback = cb


func _onTouch() -> void:
	if _pressedCallback.is_valid():
		_pressedCallback.call(self)


## the "Đổi quà" button, only used on the grand stage
func getBtnChangeGrand() -> Control:
	return _nodes.get("_btnChangeGrand")


## data: Event37Data.GiftData
func setData(data) -> void:
	_layoutRewards.visible = true
	setIsClaimed(data.isClaimed())
	setItems(data.getItems())
	setIsGrandReward(data.isGrandGift())


func setIsClaimed(isClaimed: bool) -> void:
	_isClaimed = true  # (JS sets true whatever the value)
	if isClaimed:
		playCCSAnimClaimed()
	else:
		playCCSAnimActive()
	_layoutRewards.visible = not isClaimed


func isClaimed() -> bool: return _isClaimed


# ──────────────────────── Event37GiftPanelBehavior ────────────────────────

func getRewardParent() -> Control: return _nodeReward
func getItemWidgetDX() -> float: return 120
func getItems() -> Dictionary: return _itemMap
func getItemWidgets() -> Array: return _itemWidgets


func createGiftItemWidget() -> Event37Widgets.GiftItemWidget:
	return Event37Widgets.GiftItemWidget.create(true)


func setItems(itemMap: Dictionary) -> void:
	_itemMap = itemMap
	var parent := getRewardParent()
	if not is_instance_valid(parent):
		return
	for w in _itemWidgets:
		if is_instance_valid(w):
			w.queue_free()
	_itemWidgets = []
	for itemId in itemMap:
		var w := createGiftItemWidget()
		w.setData(itemId, itemMap[itemId])
		parent.add_child(w)
		_itemWidgets.append(w)
		w.setPressedCallback(_onItemPressed)
	EventUiUtils.layoutHorizontal(_itemWidgets, Vector2.ZERO, getItemWidgetDX())


## RewardItemData[] -> merged item map
func setItemList(items: Array) -> void:
	var map := {}
	for it in items:
		map[it.getID()] = map.get(it.getID(), 0) + it.getAmount()
	setItems(map)


func _onItemPressed(itemWidget) -> void:
	if _hintDelegate == null:
		var hp := _getHintParent()
		if not hp:
			return
		_hintDelegate = ItemHintDelegate.new(hp)
	_hintDelegate.showItemHintAtNode(itemWidget.getItemId(), 0, itemWidget.getContainer(), 10)


func hideItemHint() -> void:
	if _hintDelegate:
		_hintDelegate.hideItemHint()


# ──────────────────────── drop rewards ────────────────────────

func runAnimDropRewards() -> void:
	var rt := _root.create_tween()
	rt.tween_property(_root, "scale", Vector2(1.1, 1.1), 0.15)
	rt.tween_property(_root, "scale", Vector2.ONE, 0.15)
	var maxDuration := dropGiftsRandom(_itemWidgets, -50, 50, -100)
	var fadeOutDuration := 0.2
	_layoutBgRewards.create_tween().tween_property(_layoutBgRewards, "modulate:a", 0.0, fadeOutDuration)
	playCCSAnimClaimed()
	_imgCheck.visible = false
	_isRewardsDropping = true
	get_tree().create_timer(maxf(maxDuration, fadeOutDuration)).timeout.connect(func():
		if not is_instance_valid(self):
			return
		_isRewardsDropping = false
		_onRewardsDropped())
	Sound.playSoundEffect(SoundEffects.event28_claim)


func popItemWidgets() -> Array:
	var widgets := _itemWidgets
	_itemWidgets = []
	playCCSAnimClaimed()
	return widgets


func _onRewardsDropped() -> void:
	var cb := _dropRewardsCallback
	_dropRewardsCallback = Callable()
	if cb.is_valid():
		cb.call()


## Utility.changeParent(this, newParent, zOrder) once the rewards finished dropping
func changeParentTo(newParent: Control, zOrder: int) -> void:
	_dropRewardsCallback = func():
		if get_parent() != newParent:
			reparent(newParent, true)
		EventUiUtils.setLocalZOrder(self, zOrder)
	if _isRewardsDropping:
		return
	_onRewardsDropped()


## each gift jumps (height 100, 0.4 s, cubic out, random 0..0.25 s delay) to x + [rangeXMin, rangeXMax], y = destY
## (Cocos, in the reward node); returns the longest duration
func dropGiftsRandom(giftNodes: Array, rangeXMin: float, rangeXMax: float, destY: float) -> float:
	if rangeXMin > rangeXMax:
		var t := rangeXMin
		rangeXMin = rangeXMax
		rangeXMax = t
	var maxDuration := 0.0
	for node in giftNodes:
		var from := EventUiUtils.getPos(node)
		var target := Vector2(from.x + randf_range(rangeXMin, rangeXMax), destY)
		var delay := randf_range(0, 0.25)
		maxDuration = maxf(maxDuration, delay + 0.4)
		var tw: Tween = node.create_tween()
		tw.tween_interval(delay)
		tw.tween_method(func(k: float):  # cc.jumpTo(0.4, target, 100, 1).easing(easeCubicActionOut)
			if is_instance_valid(node):
				EventUiUtils.setPos(node, from.lerp(target, k) + Vector2(0, 100 * 4 * k * (1 - k))),
			0.0, 1.0, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return maxDuration


func setIsGrandReward(isGrand: bool) -> void:
	_isGrandReward = isGrand
	if isGrand:
		createImgLight()
		createParticleStar()
	_imgBgNormal.visible = not isGrand
	_imgBgSpecial.visible = isGrand
	if _txtBuildingName:
		LabelStyle.setTextColor(_txtBuildingName, Color("#FDF879") if isGrand else Color("#FDFFB8"))


func isGrandReward() -> bool: return _isGrandReward


func createImgLight() -> void:
	var img: Control = _nodes.get("_imgLight")
	if img:
		img.visible = true


func createParticleStar() -> void:
	if is_instance_valid(_particle):
		return
	var holder: Control = ui("_nodeParticle")
	_particle = CCParticleSystem.create(Res.star_col_plist)
	_particle.blendSrc = 770
	_particle.blendDst = 1
	_particle.setPositionType(2)
	_particle.scale = Vector2(0.5, 0.5)
	holder.add_child(_particle)
	_particle.position = Vector2.ZERO


func randomPopupReward(delay: float = 0, callback: Callable = Callable()) -> void:
	playCCSAnimPopupReward(randf() < 0.5, delay, callback)


# ──────────────────────── playCCSAnim* ────────────────────────

func playCCSAnimActive() -> void:
	EventUiUtils.playTimeline(self, "Active", 1)


func playCCSAnimClaimed() -> void:
	EventUiUtils.playTimeline(self, "Claimed", 1)


## playCCSAnimBuildingN: the building sprite (set by setIndex), _imgBgNormal and _layoutRewards positions
func playCCSAnimBuilding(n: int) -> void:
	Event37Building.applyTracks(self, "Building%d" % n, [":position"])


## playCCSAnimPopupRewardLeft / Right
func resetCCSAnimPopupReward(left: bool = true) -> void:
	if _popupTween:
		_popupTween.kill()
	_layoutRewards.scale = Vector2(0.3, 0.3)
	_layoutRewards.rotation_degrees = 15 if left else -15
	_layoutRewards.modulate.a = 0


func playCCSAnimPopupReward(left: bool, delay: float = 0, callback: Callable = Callable()) -> void:
	resetCCSAnimPopupReward(left)
	var d := 20.0 / 30
	_popupTween = _layoutRewards.create_tween()
	_popupTween.tween_interval(delay)
	_popupTween.tween_property(_layoutRewards, "scale", Vector2.ONE, d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_popupTween.parallel().tween_property(_layoutRewards, "rotation_degrees", 0.0, d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_popupTween.parallel().tween_property(_layoutRewards, "modulate:a", 1.0, 5.0 / 30)
	_popupTween.tween_callback(func():
		if callback.is_valid():
			callback.call())


## apply the time-0 values of the tracks of `animName` whose path contains one of `filters`
static func applyTracks(node: BaseNode, animName: String, filters: Array) -> void:
	var ap := node._action
	if ap == null or not ap.has_animation(animName):
		return
	var anim := ap.get_animation(animName)
	var root := ap.get_node(ap.root_node)
	for t in anim.get_track_count():
		var path := String(anim.track_get_path(t))
		if not filters.any(func(f): return path.contains(f)):
			continue
		if anim.track_get_type(t) != Animation.TYPE_VALUE or anim.track_get_key_count(t) == 0:
			continue
		var np := anim.track_get_path(t)
		var target := root.get_node_or_null(NodePath(np.get_concatenated_names()))
		if target:
			target.set_indexed(NodePath(":" + np.get_concatenated_subnames()), anim.track_get_key_value(t, 0))


# ──────────────────────── Event37ResultBuilding ────────────────────────

class ResultBuilding extends Event37Building:
	static func create() -> ResultBuilding:
		var b := ResultBuilding.new()
		b.syncAllChild(Ccs.Event37ResultBuilding)
		b.size = Vector2.ZERO
		LayoutUtils.freezeAnchors(b._rootNode)
		b._bind()
		return b

	func _getLayoutName() -> String:
		return "Event37ResultBuilding"

	## (only the gift panel part of the Event37Building ctor runs for the result building)
	func _bind() -> void:
		super()
		_layoutRewards.visible = true

	func getItemWidgetDX() -> float:
		return 140

	func _getHintParent() -> Node:
		return self

	func hideRewardsBg() -> void:
		_layoutBgRewards.create_tween().tween_property(_layoutBgRewards, "modulate:a", 0.0, 0.25)
		hideItemHint()

	func _updateRewardImgBgSize() -> void:
		pass

	## (Event37ResultBuilding layout has no Active / Claimed timeline)
	func playCCSAnimActive() -> void:
		pass

	func playCCSAnimClaimed() -> void:
		pass

	func resetCCSAnimShowRewards() -> void:
		var ap := _action
		if ap and ap.has_animation("ShowRewards"):
			ap.play("ShowRewards")
			ap.seek(0, true)
			ap.pause()

	func playCCSAnimShowRewards(delay: float, callback: Callable) -> void:
		if delay > 0:
			await get_tree().create_timer(delay).timeout
		EventUiUtils.playTimeline(self, "ShowRewards", 1, 1.0, callback)
