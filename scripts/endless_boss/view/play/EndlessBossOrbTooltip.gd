## EndlessBossOrbTooltip — ported from src/game/endless-boss/view/play/EndlessBossOrbTooltip.js
## The orb tooltip: the orb, its name, the description of its level (values of the stack, "Lv.1" highlighted at
## level 0); pops in at its base scale beside the orb (delegate), hides after a while.
class_name EndlessBossOrbTooltip
extends BaseNode

var _fromOrb = null
var _orb: EndlessBossHudOrb = null
var _delegate = null
var _baseScale := 1.0
var _tween: Tween = null


static func adoptFrom(placeholder: Control) -> EndlessBossOrbTooltip:
	var t := EndlessBossOrbTooltip.new()
	EventUiUtils.adopt(t, placeholder)
	EndlessBossUi.setContainer(t, t.ui("_layoutRoot"))
	t._orb = EndlessBossHudOrb.createHud()
	t._orb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(t.ui("_nodeOrb") as Control).add_child(t._orb)
	t._orb.position = -t._orb.size * 0.5
	t.visible = false
	return t


func setOrb(orb) -> void:
	_fromOrb = orb
	var data = orb.getBuffData()
	if not data:
		return
	_orb.setBuffData(data)
	var config = EndlessBossConfig.EBOrb.getConfig(data.getType())
	if config == null:
		return
	(ui("_txtName") as Label).text = Localization.text(config.txtName)
	var level: int = data.getLevel()
	var strDesc := Localization.text(config.txtDesc) if level > 0 else Localization.text(config.txtDescLv0)
	var levelDesc := level if level > 0 else 1
	for buffStackConfig in data.getStackConfigs():
		var stacks: Array = buffStackConfig.stacks
		var buffValue: float = float(stacks[levelDesc - 1]) if levelDesc - 1 < stacks.size() else 0.0
		strDesc = strDesc.replace("{amount}", EndlessBossUtils.getStrStatValue(buffStackConfig.buffType, buffValue, true))
	strDesc = HtmlText.richTextStrToHtmlStr(strDesc)
	var highlight := "<stroke = 1;#000000><shadow = 0;-1;#000000><color=#FFFFFF> Lv.1</color></shadow></stroke>"
	strDesc = strDesc.replace("Lv.1", highlight)
	EndlessBossUi._setText(ui("_txtDesc"), strDesc)


func setDelegate(delegate) -> void: _delegate = delegate
func setBaseScale(baseScale: float) -> void: _baseScale = baseScale
func getBaseScale() -> float: return _baseScale


## autoHideTime: seconds (0 = stays)
func show_tooltip(autoHideTime: float = 0, onShow: Callable = Callable(), onHide: Callable = Callable()) -> void:
	if is_instance_valid(_delegate) and _delegate.has_method("onOrbTooltipShow"):
		_delegate.onOrbTooltipShow(_fromOrb)
	visible = true
	modulate.a = 0
	scale = Vector2.ONE * 0.7 * _baseScale
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "scale", Vector2.ONE * 1.1 * _baseScale, 0.15)
	_tween.tween_property(self, "scale", Vector2.ONE * _baseScale, 0.15).set_delay(0.15)
	_tween.tween_property(self, "modulate:a", 1.0, 0.2)
	_tween.chain().tween_callback(func():
		if onShow.is_valid():
			onShow.call())
	if autoHideTime > 0:
		_tween.chain().tween_interval(autoHideTime)
		_tween.chain().tween_callback(func(): hide_tooltip(onHide))


func hide_tooltip(callback: Callable = Callable()) -> float:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "scale", Vector2.ONE * 1.1 * _baseScale, 0.15)
	_tween.tween_property(self, "scale", Vector2.ONE * 0.7 * _baseScale, 0.15).set_delay(0.15)
	_tween.tween_property(self, "modulate:a", 0.0, 0.3)
	_tween.chain().tween_callback(func():
		visible = false
		if callback.is_valid():
			callback.call())
	return 0.3
