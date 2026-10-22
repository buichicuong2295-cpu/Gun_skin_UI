## EndlessBossPaymentIcon — ported from src/game/endless-boss/view/payment/EndlessBossPaymentIcon.js
## "Chế tạo" (forge) button: rotating light, burning fire frames, the idle pulse every 3 s while purchases are left,
## red dot from the payment data (shown on the payment tab button of the layer); opens the payment tab.
class_name EndlessBossPaymentIcon
extends BaseNode

const FIRE_FRAMES := ["endless-boss-payment/icon/fire1.png", "endless-boss-payment/icon/fire1_2.png",
	"endless-boss-payment/icon/fire1_3.png"]
const FIRE_FRAME_TIME := 0.15
const IDLE_EVERY := 3.0

var _layer = null  # EndlessBossLayer
var _idleTimer: Timer = null
var _fireTween: Tween = null


static func create(scale: float = 1) -> EndlessBossPaymentIcon:
	var p := EndlessBossPaymentIcon.new()
	p.syncAllChild(Ccs.EndlessBossPaymentIcon)
	var root: Control = p.ui("_root")
	root.scale = Vector2.ONE * scale
	p.custom_minimum_size = root.size * scale
	p.size = root.size * scale
	p.pivot_offset = p.size * 0.5
	root.position = Vector2.ZERO
	root.pivot_offset = Vector2.ZERO
	p.name = "EndlessBossPaymentIcon"
	p._initState()
	(p.ui("_btn") as BaseButton).pressed.connect(p._onClicked)
	return p


func setLayer(layer) -> void:
	_layer = layer


func _initState() -> void:
	(ui("_imgReddot") as Control).visible = false
	var light: Control = ui("_imgLight1")
	light.pivot_offset = light.size * 0.5
	var t := light.create_tween().set_loops()
	t.tween_property(light, "rotation", TAU, 4.0).from(0.0)
	_runFireFrames()
	(ui("_txt") as Label).text = Localization.text("txt_endless_boss_payment")


## ActionUtils.frameByFrame on _spriteFire1 (Sprite2D), forever
func _runFireFrames() -> void:
	var sp: Sprite2D = ui("_spriteFire1")
	var i := [0]
	var t := sp.create_tween().set_loops()
	t.tween_callback(func():
		sp.texture = ResMgr.getTexture(FIRE_FRAMES[i[0]])
		i[0] = (i[0] + 1) % FIRE_FRAMES.size())
	t.tween_interval(FIRE_FRAME_TIME)


func refreshIcon() -> void:
	refreshReddot()
	var isMax := not EndlessBossManager.getInstance().getPaymentData().hasRemainPaymentTimeToday()
	if is_instance_valid(_idleTimer):
		_idleTimer.stop()
	if isMax:
		return
	if not is_instance_valid(_idleTimer):
		_idleTimer = Timer.new()
		_idleTimer.wait_time = IDLE_EVERY
		_idleTimer.timeout.connect(scheduleIdle)
		add_child(_idleTimer)
	if _idleTimer.is_inside_tree():
		_idleTimer.start()
	else:
		_idleTimer.autostart = true  # starts when it enters the tree
	scheduleIdle()


## the ccs "idle" timeline + the fire pulse
func scheduleIdle() -> void:
	playAction("idle")
	var sp: Sprite2D = ui("_spriteFire1")
	sp.scale = Vector2.ONE
	sp.modulate.a = 0.5
	if _fireTween:
		_fireTween.kill()
	_fireTween = sp.create_tween()
	_fireTween.tween_interval(20.0 / 60)
	_fireTween.tween_property(sp, "scale", Vector2.ONE * 1.2, 15.0 / 60)
	_fireTween.parallel().tween_property(sp, "modulate:a", 0.7, 15.0 / 60)
	_fireTween.tween_interval(40.0 / 60)
	_fireTween.tween_property(sp, "scale", Vector2.ONE, 30.0 / 60)
	_fireTween.parallel().tween_property(sp, "modulate:a", 0.5, 30.0 / 60)


## the red dot is the payment tab button one
func refreshReddot() -> void:
	var redDot := EndlessBossManager.getInstance().getPaymentData().hasReddot()
	if _layer and is_instance_valid(_layer):
		_layer.setBtnTabPaymentRedDotVisible(redDot)


func _onClicked() -> void:
	var layer = EndlessBossManager.getInstance().getLayer()
	if layer:
		layer.gotoPaymentTab()


func _enter_tree() -> void:
	refreshIcon()
	EventBus.addListenerToNode(self, CustomEvent.ENDLESS_BOSS_PAYMENT_REFRESH_REDDOT, func(_d): refreshReddot())


func _exit_tree() -> void:
	if EndlessBossManager.getInstance().getPaymentIcon() == self:
		EndlessBossManager.getInstance().setPaymentIcon(null)


func showIcon() -> void:
	visible = true
	EndlessBossManager.getInstance().setPaymentIcon(self)
	ActionGame.doZoomIn(self)
