## EndlessBossPaymentStickBoxWidget — ported from src/game/endless-boss/view/payment/EndlessBossPaymentStickBoxWidget.js
## The forge anvil of the payment tab: the prop table, the gem spine (skin "gem1".."gem6" = the pack index), the black
## background. States: buy (table hidden) / can use (table shown, the "canUse" pop when a pack is bought). The roll:
## the "use" timeline, the gem spine hammering (3 sounds), the table fades after 3 s, then the chest open popup
## (EndlessBossChestOpenPopup) of the forged chests; its hide or a skip ends the roll (onRollDone).
class_name EndlessBossPaymentStickBoxWidget
extends BaseNode

## the Cocos point of the prop table at rest (resetCCSAnimCanUse / resetCCSAnimUse)
const TABLE_POS := Vector2(-2, 173)

var _popup = null  # EndlessBossPaymentLayer
var _openChestPopup: EndlessBossChestOpenPopup = null
var _spineResult: EventSpine = null
var _onRollDone: Callable = Callable()
var _soundTween: Tween = null


static func create() -> EndlessBossPaymentStickBoxWidget:
	var w := EndlessBossPaymentStickBoxWidget.new()
	w.syncAllChild(Ccs.EndlessBossPaymentStickBoxWidget)
	w.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(w._rootNode)
	w._init_widget()
	return w


## the widget instanced by the payment layer
static func adoptFrom(placeholder: Control) -> EndlessBossPaymentStickBoxWidget:
	var w := EndlessBossPaymentStickBoxWidget.new()
	EventUiUtils.adopt(w, placeholder)
	w._init_widget()
	return w


func _init_widget() -> void:
	(ui("_blackBackground") as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	initSpines()


func reset() -> void:
	pass


func setPopup(popup) -> void:
	_popup = popup


func initSpines() -> void:
	_spineResult = EventSpine.attach(ui("_spineResult"), Res.spine_endless_boss_payment_gem)
	var payment := EndlessBossManager.getInstance().getPaymentData()
	var pack = payment.getPurchasePack(payment.getDefaultPackID())
	if pack:
		onSelectPack(pack)


## endless_boss.ResponsePurchaseUse
func playAnimRoll(result: Dictionary, onRollDone: Callable) -> void:
	_onRollDone = onRollDone
	var packID := int(result.get("packID", 0))
	var pack = EndlessBossManager.getInstance().getPaymentData().getPurchasePack(packID)
	onSelectPack({packID = packID, index = pack.get("index", 0) if pack else 0})
	EventUiUtils.playTimeline(self, "use", 1, 1.0, func():
		if not is_instance_valid(self):
			return
		if _spineResult:
			_spineResult.setAnimation(0, "animation", false)
		playSoundHammerSmith()
		EndlessBossUi.fadeOut(ui("_imgPropTable"), 0.5, func():
			if is_instance_valid(self):
				showPopupOpenChest(result), 3))


func showPopupOpenChest(result: Dictionary) -> void:
	_openChestPopup = EndlessBossChestOpenPopup.showPopup(null, result.get("chestRewards", []))
	_openChestPopup.setHideCallback(onRollDone)
	_openChestPopup.setOnSkipCallback(skipAnim)
	if is_instance_valid(_popup):
		_popup.hideSkipBtn()


## hammer, hammer, gear upgrade
func playSoundHammerSmith() -> void:
	stopSoundHammerSmith()
	_soundTween = create_tween()
	_soundTween.tween_interval(0.7)
	_soundTween.tween_callback(func(): Sound.playSoundEffect(SoundEffects.endless_boss_hammer_smith))
	_soundTween.tween_interval(0.7)
	_soundTween.tween_callback(func(): Sound.playSoundEffect(SoundEffects.endless_boss_hammer_smith))
	_soundTween.tween_interval(1)
	_soundTween.tween_callback(func(): Sound.playSoundEffect(SoundEffects.endless_boss_gear_upgrade))


func stopSoundHammerSmith() -> void:
	if _soundTween:
		_soundTween.kill()
		_soundTween = null


func onRollDone() -> void:
	EndlessBossUi.fadeOut(ui("_blackBackground"))
	var cb := _onRollDone
	_onRollDone = Callable()
	if cb.is_valid():
		cb.call()


## the open chest popup dropped (no callbacks), the sounds stopped, the roll done now. (A skip before the table
## faded also stops that fade: the JS lets it end and opens the chest popup after the result popup.)
func skipAnim() -> void:
	Sound.stopAllEffects()
	EndlessBossUi._killTween(ui("_imgPropTable"), &"_ebFadeTween")
	if is_instance_valid(_openChestPopup):
		_openChestPopup.setHideCallback(Callable())
		_openChestPopup.setOnSkipCallback(Callable())
		_openChestPopup.visible = false
		_openChestPopup.queue_free()
	_openChestPopup = null
	stopSoundHammerSmith()
	onRollDone()


## resetCCSAnimCanUse: the table hidden
func setStateBuy() -> void:
	_resetAnim(0.0)


## resetCCSAnimUse: the table shown
func setStateCanUse() -> void:
	_resetAnim(1.0)


func _resetAnim(tableAlpha: float) -> void:
	if _action:
		_action.stop()
	var black: CanvasItem = ui("_blackBackground")
	var table: Control = ui("_imgPropTable")
	var spine: CanvasItem = ui("_spineResult")
	for n in [black, table, spine]:
		EndlessBossUi._killTween(n, &"_ebFadeTween")
	black.modulate.a = 0
	EventUiUtils.setPos(table, TABLE_POS)
	table.modulate.a = tableAlpha
	spine.modulate.a = 0


func playCanUse() -> void:
	EventUiUtils.playTimeline(self, "canUse")


## endless_boss.PurchasePack (+ "index"): the gem skin of the pack
func onSelectPack(pack) -> void:
	if not pack or not _spineResult:
		return
	var index = pack.get("index")
	var skinIndex := clampi(int(index) if index != null else 1, 1, 6)
	_spineResult.setSkin("gem" + str(skinIndex))


func isRolling() -> bool:
	return _onRollDone.is_valid()
