## Event15Popups — the other layers of Event15 (src/game/event/event15/view/):
## - RewardLayer: Event15RewardLayer.js (the break: the hammer spine on the piggy, the gifts jump out, claim)
## - EffectLayer: Event15EffectLayer.js (a gun skin reward shown big)
## - TutorialLayer: Event15Tutorial.js (3 steps fading in)
class_name Event15Popups
extends RefCounted


# ──────────────────────── Event15RewardLayer ────────────────────────

## a cc.Layer on the claim item layout: the hammer breaks the piggy, the gifts jump to a 3-column grid, "claim"
## flies them to the inventory button, then EVENT15_AFTER_BREAK_PIGGY (after the broke-piggy callback if any)
class RewardLayer extends BaseNode:
	const TIME_SCALE := 1.2

	var _items: Array = []  # ItemCell[]
	var _isDoneAnim := false
	var _packId := 0
	var _spine: EventSpine = null
	var _bgr: ColorRect
	var _imgTitle: Control
	var _txtTitle: Label
	var _txtClaim: Label
	var _btnClaim: BaseButton
	var _btnInventory: BaseButton
	var _claimed := false

	func _init() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_bgr = ColorRect.new()
		_bgr.color = Color.BLACK
		_bgr.modulate.a = 0.95
		_bgr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_bgr.mouse_filter = Control.MOUSE_FILTER_STOP
		_bgr.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
				_onBtnClaimClicked())
		add_child(_bgr)
		syncAllChild(Res.CLAIM_ITEM_LAYER_CCS)
		_imgTitle = ui("_imgTitle")
		_txtTitle = ui("_txtTitle")
		_txtClaim = ui("_txtClaim")
		_btnClaim = ui("_btnClaim")
		_btnInventory = ui("_btnInventory")
		_btnClaim.pressed.connect(_onBtnClaimClicked)
		_txtClaim.text = Localization.text("TXT_CLAIM")
		_txtTitle.text = Localization.text("TXT_YOU_GOT")
		Utility.reloadImageTexture(_imgTitle, "rankingChucMung.png")
		_btnInventory.visible = false
		_imgTitle.visible = false
		_txtTitle.visible = false
		_btnClaim.visible = false

	## the title at 0.86 of the height, the hammer on the piggy (x: the screen centre)
	func _ready() -> void:
		EventUiUtils.setY(_imgTitle, _rootNode.size.y * 0.86)
		_spine = EventSpine.create(Res.spine_event15_hammer_atlas)
		_spine.visible = false
		add_child(_spine)
		var spineWorld := Vector2(320, 640)
		var popup = Event15Manager.getInstance().getPopup()
		var icon: Control = popup.getFishyBankIcon() if popup else null
		if icon:
			spineWorld = Vector2(GameUtils.getWinSize(self).x * 0.5, GameUtils.getWorldPosition(icon).y)
		_spine.position = GameUtils.toLocal(self, spineWorld)
		if _spine.getSprite():
			_spine.getSprite().get_animation_state().set_time_scale(TIME_SCALE)

	func _unhandled_input(event: InputEvent) -> void:
		if visible and event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_onBtnClaimClicked()

	func _onBtnClaimClicked() -> void:
		if not _isDoneAnim or _claimed:
			return
		_claimed = true
		_collectItems()
		_btnInventory.visible = true
		RewardActions.scaleOut(_btnClaim, 0.1)
		RewardActions.scaleIn(_btnInventory, 0.1)

	func _collectItems() -> void:
		var delay := 0.0
		for i in _items.size():
			var item: ItemCell = _items[i]
			delay = i * 0.2
			GameUtils.collectItem(item.getID(), item.getAmount(), GameUtils.getWorldPosition(item), _btnInventory, self, delay)
			RewardActions.scaleFadeOut(item, 0.1, delay)
		var t := create_tween()
		t.tween_interval(delay + 1.5)
		t.tween_callback(_onItemsCollected)

	func _onItemsCollected() -> void:
		_btnInventory.visible = false
		hide_layer()

	func hide_layer() -> void:
		if not _isDoneAnim:
			return
		var t := create_tween()
		t.tween_property(self, "modulate:a", 0.0, 0.2)
		t.tween_callback(func():
			queue_free()
			var mgr := Event15Manager.getInstance()
			var callback := mgr.getBrokePiggyCallback()
			if callback.is_valid():
				callback.call(func(): EventBus.dispatchCustomEvent(CustomEvent.EVENT15_AFTER_BREAK_PIGGY))
			else:
				EventBus.dispatchCustomEvent(CustomEvent.EVENT15_AFTER_BREAK_PIGGY)
			mgr.setBrokePiggyCallback(Callable()))

	## items: Event15Data.Gift[]; a 3-column grid at 0.33 of the height
	func setItems(items: Array, id: int) -> void:
		_packId = id
		for item in items:
			if item:
				var cell := ItemCell.create()
				cell.setID(item.id)
				cell.setAmount(item.amount)
				cell.visible = false
				add_child(cell)
				_items.append(cell)
		var s := _rootNode.size if _rootNode.size != Vector2.ZERO else GameUtils.getWinSize(self)
		EventUiUtils.layoutGrid(_items, Vector2(s.x * 0.5, s.y * 0.33), 150, 130, 3)

	func play() -> void:
		playAnimOpenBank()

	## the "hammer_6" skin breaks the piggy, then idles; the gifts jump out at 0.6 s
	func playAnimOpenBank() -> void:
		_spine.visible = true
		_spine.setSkin(Event15Data.getAnimOpenBankString(6))
		_spine.setAnimation(0, "animation", false)
		_spine.setCompleteListener(func(animName: String):
			if animName == "" or animName == "animation":
				if _spine.getSprite():
					_spine.getSprite().get_animation_state().set_time_scale(1.5)
				_spine.setAnimation(0, "idle", true))
		var t := create_tween()
		t.tween_interval(0.6 / TIME_SCALE)
		t.tween_callback(func(): playEffectJumpGifts(_spine.position))

	func playEffectJumpGifts(pos: Vector2) -> void:
		var spineCocosY := GameUtils.getWinSize(self).y - _spine.position.y
		var jumpHeight := spineCocosY - _rootNode.size.y * 0.3 + 135
		for item in _items:
			var target: Vector2 = item.position
			item.scale = Vector2.ZERO
			item.visible = true
			item.position = pos
			var t: Tween = item.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			t.tween_property(item, "scale", Vector2(1.2, 1.2), 0.7)
			t.parallel().tween_method(func(k: float):
				item.position = pos.lerp(target, k) + Vector2(0, -jumpHeight * 4 * k * (1 - k)), 0.0, 1.0, 0.7)
		showComponents()

	func showComponents() -> void:
		var t := create_tween()
		t.tween_interval(1.25)
		t.tween_callback(func():
			_imgTitle.visible = true
			RewardActions.scaleIn(_imgTitle, 0.2))
		t.tween_interval(0.3)
		t.tween_callback(func():
			_isDoneAnim = true
			_btnClaim.visible = true
			RewardActions.scaleIn(_btnClaim, 0.2))


# ──────────────────────── Event15EffectLayer ────────────────────────

## A gun skin reward: GunSkinRewardItem (violet glow) pops in at the centre (0.25 s back out) with the star net
## particle, stays 4.5 s, then the black layer fades out (0.5 s) and the item fades away (0.3 s). A touch closes it.
class EffectLayer extends Control:
	var callback: Callable = Callable()
	var _bgr: ColorRect = null

	func _init() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_bgr = ColorRect.new()
		_bgr.color = Color(0, 0, 0, 210 / 255.0)
		_bgr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_bgr.mouse_filter = Control.MOUSE_FILTER_STOP
		_bgr.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and not e.pressed:
				if callback.is_valid():
					callback.call()
				queue_free())
		add_child(_bgr)

	func showEffect(itemId: int) -> void:
		if ItemsManager.getInstance().checkItemCategory(itemId, ItemConstants.CATEGORY.GUN_SKIN):
			showGunSkin(itemId)
		else:
			queue_free()

	func showGunSkin(id: int) -> void:
		if not is_inside_tree():
			await ready
		var pos := size * 0.5
		var gunSkin := GunSkinRewardItem.create(id, 1, "name")
		gunSkin.useGlowViolet()
		gunSkin.scale = Vector2.ZERO
		gunSkin.position = pos
		add_child(gunSkin)
		var t := gunSkin.create_tween()
		t.tween_property(gunSkin, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_interval(4.5)
		t.tween_callback(func(): _bgr.create_tween().tween_property(_bgr, "modulate:a", 0.0, 0.5))
		t.tween_property(gunSkin, "modulate:a", 0.0, 0.3)
		t.tween_callback(func():
			remove_child(gunSkin)
			gunSkin.queue_free())
		# star net particle (speed 500) over the item, removed when done
		var particle := UIUtils.addParticleEffect(self, Res.star_net_plist, Vector2(pos.x, size.y - pos.y), true)
		if particle:
			particle.speed = 500


# ──────────────────────── Event15TutorialLayer ────────────────────────

class TutorialLayer extends PopupBehavior:
	var _stepNodes: Array = []
	var _inShow := false

	func _init() -> void:
		super()
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		syncAllChild(Res.EVENT15_TUTORIAL_CCS)
		_btnClose = ui("_btnOk")
		_initPopup(220)
		setKeepOnHide(true)
		Utility.reloadImageTexture(ui("_imgStep_3"), Event15Data.getIconBig()["normal"])
		var tut1 := Localization.text("txt_event15_tut_1").replace("@gift@", "event15_token.png")
		_addStep(ui("_nodeStep_1"), tut1, Vector2(270, 140), Vector2(150, -30))
		_addStep(ui("_nodeStep_2"), Localization.text("txt_event15_tut_2"), Vector2(270, 150), Vector2(150, -45))
		_addStep(ui("_nodeStep_3"), Localization.text("txt_event15_tut_3"), Vector2(300, 150), Vector2(165, -45))
		(ui("_txtOk") as Label).text = Localization.text("txt_ok").to_upper()
		(ui("_txtNote") as Label).text = Localization.text("txt_event15_note")
		(ui("_txtTitle") as Label).text = Localization.text("txt_guide").to_upper()
		_stepNodes = [ui("_nodeStep_1"), ui("_nodeStep_2"), ui("_nodeStep_3"), ui("_txtNote"), ui("_btnOk")]

	## a rich text centred on the Cocos point p of the zero-size step node
	func _addStep(parent: Control, text: String, sz: Vector2, p: Vector2) -> void:
		var rich := CustomRichText.create(text, sz, Utility.getDefaultFont(), 28)
		parent.add_child(rich)
		rich.position = Vector2(p.x, -p.y) - sz * 0.5
		if rich.has_method("setDefaultAlignHorizontal"):
			rich.setDefaultAlignHorizontal(HORIZONTAL_ALIGNMENT_LEFT)

	func playShowAnimation(callback: Callable) -> void:
		callback.call()

	## pops in (0.1 -> 1.1 -> 1), then the steps fade in one after another
	func runActionShow() -> void:
		_inShow = true
		visible = true
		_isHiding = false
		_isShowing = false
		_initEventListeners()
		for n in _stepNodes:
			n.modulate.a = 0
		pivot_offset = size * 0.5
		scale = Vector2(0.1, 0.1)
		modulate.a = 100 / 255.0
		var t := create_tween()
		t.tween_property(self, "scale", Vector2(1.1, 1.1), 0.15)
		t.tween_property(self, "scale", Vector2.ONE, 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(self, "modulate:a", 1.0, 0.25)
		t.tween_callback(func():
			_inShow = false
			for i in _stepNodes.size():
				var n: CanvasItem = _stepNodes[i]
				var f := n.create_tween()
				f.tween_interval(i * 0.3)
				f.tween_property(n, "modulate:a", 1.0, 0.1))
