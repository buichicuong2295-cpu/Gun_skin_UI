## NocIndexUtils — ported from src/game/mini-game/menu/nocindex/NocIndexUtils.js
## Number formats (candle prices with up to 2 decimals), number tween on a label, pop of a node, price colours,
## server-clock now, reward estimate.
class_name NocIndexUtils
extends RefCounted

const PRICE_ANIM_SEC := 0.4
const POP_TAG := &"_nocPop"


static func _fmt2(value: float, maxChars: int) -> String:
	var v := roundf(value * 100) / 100
	if fmod(v, 1.0) == 0:
		return _signed(v, maxChars)
	return _signed(snappedf(v, 0.01), maxChars)


## meow.utils.formatNumber on negative values keeps the sign
static func _signed(v: float, maxChars: int) -> String:
	if v < 0:
		return "-" + MeowUtils.formatNumber(-v, maxChars, true)
	return MeowUtils.formatNumber(v, maxChars, true)


static func formatPrice(value) -> String:
	if not (value is float or value is int) or is_nan(float(value)):
		return "0"
	return _fmt2(float(value), 7)


## candles, up to 2 decimals (rounded first so float noise does not turn into a K/M abbreviation)
static func formatCandle(value) -> String:
	if not (value is float or value is int) or is_nan(float(value)):
		return "0"
	return _fmt2(float(value), 9)


## run the number on `label` to `toVal` in `dur` s (ease-out quad), continuing from the shown value
static func tweenLabelNumber(node: Node, label: Label, toVal: float, dur: float, fmt: Callable) -> void:
	if not node or not is_instance_valid(label):
		return
	if label.has_meta(&"_nocTween"):
		var old = label.get_meta(&"_nocTween")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
		label.remove_meta(&"_nocTween")
	var from: float = label.get_meta(&"_nocVal", toVal)
	if dur <= 0 or from == toVal or is_nan(from):
		label.set_meta(&"_nocVal", toVal)
		label.text = fmt.call(toVal)
		return
	var t := label.create_tween()
	t.tween_method(func(k: float):
		var e := 1 - (1 - k) * (1 - k)
		var v := from + (toVal - from) * e
		label.set_meta(&"_nocVal", v)
		label.text = fmt.call(v), 0.0, 1.0, dur)
	t.tween_callback(func():
		label.set_meta(&"_nocVal", toVal)
		label.text = fmt.call(toVal)
		label.remove_meta(&"_nocTween"))
	label.set_meta(&"_nocTween", t)


## a small bounce on a value change (keeps the base scale, a new pop cancels the previous one)
static func popNode(node: CanvasItem, scaleMul: float = 1.25, dur: float = 0.23) -> void:
	if not is_instance_valid(node):
		return
	if not node.has_meta(&"_nocBaseScale"):
		node.set_meta(&"_nocBaseScale", node.scale)
	var base: Vector2 = node.get_meta(&"_nocBaseScale")
	if node.has_meta(POP_TAG):
		var old = node.get_meta(POP_TAG)
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
	if node is Control:
		(node as Control).pivot_offset = (node as Control).size * 0.5
	node.scale = base
	var t := node.create_tween()
	t.tween_property(node, "scale", base * scaleMul, dur * 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(node, "scale", base, dur * 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	node.set_meta(POP_TAG, t)


## chart line colours (on the dark plot)
static func colorUp() -> Color:
	return Color8(0, 200, 80)


static func colorDown() -> Color:
	return Color8(255, 71, 87)


static func colorEven() -> Color:
	return Color8(255, 199, 56)


static func colorByDelta(delta: float) -> Color:
	return colorDown() if delta < 0 else colorUp()


## text colours (on light panels)
static func colorTextUp() -> Color:
	return Color8(41, 132, 30)


static func colorTextDown() -> Color:
	return Color8(161, 19, 0)


static func colorTextByDelta(delta: float) -> Color:
	return colorTextDown() if delta < 0 else colorTextUp()


## profit / loss frame (already coloured: no tint)
static func applyPnlBgFrame(img: Control, pnl: float) -> void:
	if not img:
		return
	img.self_modulate = Color.WHITE
	UIUtils.loadTexture(img, "board_frame/frame_Lai.png" if pnl >= 0 else "board_frame/frame_Lo.png")


## max quantity to buy = floor(candles / price)
static func maxBuy(balance: float, price: float) -> int:
	if price <= 0:
		return 0
	return floori(balance / price)


static func todaySeed() -> int:
	return floori(Time.get_unix_time_from_system() * 1000 / 86400000.0)


## now on the SERVER clock (ms)
static func nowMs() -> float:
	return SystemModule.getInstance().getTimeServer()


## rounded down like the server
static func estimateRewardByRate(candle: float, exchangeRateX10000: float) -> int:
	if candle < 0:
		candle = 0
	if exchangeRateX10000 < 0:
		exchangeRateX10000 = 0
	return floori(candle * exchangeRateX10000 / 10000)


## TimeUtil.formatUnixTime(ms / 1000, "hh:mm") in local time
static func formatHHMM(ms: float) -> String:
	var bias: int = Time.get_time_zone_from_system().get("bias", 0)
	var d := Time.get_datetime_dict_from_unix_time(int(ms / 1000) + bias * 60)
	return "%02d:%02d" % [d.hour, d.minute]


## Utility.getDisplayTextByMaxLength: cut to maxLen characters + "..."
static func cutText(s: String, maxLen: int) -> String:
	return s if s.length() <= maxLen else s.substr(0, maxLen - 3) + "..."
