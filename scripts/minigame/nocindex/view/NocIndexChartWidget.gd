## NocIndexChartWidget — ported from src/game/mini-game/menu/nocindex/view/market/NocIndexChartWidgetMesh.js
## (the variant NocIndexChartWidget.create builds: USE_MESH = true; same logic as NocIndexChartWidget.js)
## Price line chart on a dark plot: soft-edged line (strip of "other/noc_line_soft.png" segments + round joints),
## additive gradient fill under it (big chart), grid / dotted current-price line / price chip / high-low labels,
## pulsing end dot. A new tick grows the last point (or slides the window) with an ease-out over POINT_ANIM_SEC.
## compact = the sparkline of the market slot (line + frame only). Node2D: origin = widget centre.
class_name NocIndexChartWidget
extends Node2D

const DEFAULT_SIZE := Vector2(500, 300)
const PADDING := {left = 10.0, right = 72.0, top = 20.0, bottom = 24.0}
const PADDING_COMPACT := {left = 4.0, right = 4.0, top = 4.0, bottom = 4.0}
const LABEL_MARGIN_RIGHT := 16.0
const DEFAULT_CAPACITY := 30
const Y_HEADROOM := 0.18
const BG_FILL := Color8(24, 28, 38)
const BG_BORDER := Color8(58, 66, 82)
const GRID_COLOR := Color8(48, 55, 70)
const LABEL_COLOR := Color8(255, 255, 255)
const LEAD_PAD_MIN := 5
const POINT_ANIM_SEC := 1.5
const LINE_FRAME := "other/noc_line_soft.png"
const DOT_FRAME := "other/noc_dot_soft.png"
const SEG_OVERLAP := 1.0
const WIDTH_GAIN := 5.2
const FILL_ENABLED := true
const FILL_FRAME := "other/noc_fill_grad.png"
const GLOW_LINE_FRAME := "other/noc_line_glow.png"
const FILL_HEIGHT_RATIO := 1.0
const FILL_OPACITY := 120
const FILL_FALLBACK_TAIL := 0.65

var _size := DEFAULT_SIZE
var _compact := false
var _padding: Dictionary = PADDING
var _trendColor := NocIndexUtils.colorUp()
var _history: Array = []
var _currentPrice = null
var _pointAnim = null  # {from, to, t, dur}
var _slideMode := false
var _capacity := 0
var _lineTex: Texture2D = null
var _dotTex: Texture2D = null
var _fillTex: Texture2D = null
var _fillLayer: Node2D = null
var _lineLayer: Node2D = null
var _endDot: Node2D = null
var _txtCurrentPrice: Label = null
var _txtPriceHigh: Label = null
var _txtPriceLow: Label = null
# what _draw paints (computed by _render)
var _pts: Array = []
var _dotted = null  # [x1, x2, y]
var _fillCols: Array = []


static func create(sz: Vector2 = DEFAULT_SIZE, compact: bool = false) -> NocIndexChartWidget:
	var c := NocIndexChartWidget.new()
	c._setup(sz, compact)
	return c


func _setup(sz: Vector2, compact: bool) -> void:
	_size = sz
	_compact = compact
	_padding = PADDING_COMPACT if compact else PADDING
	_lineTex = ResMgr.getFrame(LINE_FRAME)
	_dotTex = ResMgr.getFrame(DOT_FRAME)
	_initFillTexture()
	_fillLayer = Node2D.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_fillLayer.material = add
	_fillLayer.draw.connect(_drawFill)
	add_child(_fillLayer)
	_lineLayer = Node2D.new()  # over the fill (z 1 in the JS)
	_lineLayer.draw.connect(func():
		if _pts.size() >= 2:
			_drawStrip(1.3 if not _compact else 0.9))
	add_child(_lineLayer)
	_initEndDot()
	_initLabels()


## the gradient column of the fill: noc_fill_grad, else the lower part of the gaussian glow (big chart only)
func _initFillTexture() -> void:
	if not FILL_ENABLED or _compact:
		return
	_fillTex = ResMgr.getFrame(FILL_FRAME)
	if _fillTex:
		return
	var g := ResMgr.getFrame(GLOW_LINE_FRAME) as AtlasTexture
	if not g:
		return
	var r := g.region
	var half := r.size.y / 2
	var a := AtlasTexture.new()
	a.atlas = g.atlas
	a.region = Rect2(r.position.x, r.position.y + half, r.size.x, half * FILL_FALLBACK_TAIL)
	_fillTex = a


func _initEndDot() -> void:
	_endDot = Node2D.new()
	CCZOrder.setLocalZOrder(_endDot, 3)  # sibling order (z_index leaked over the popups above the chart)
	_endDot.visible = false
	_endDot.draw.connect(func():
		var R := 2.5 if _compact else 4.0
		var c := _trendColor
		_endDot.draw_circle(Vector2.ZERO, R + 2, Color(c, 70 / 255.0))
		_endDot.draw_circle(Vector2.ZERO, R, Color(c, 1.0)))
	add_child(_endDot)
	var t := _endDot.create_tween().set_loops()
	t.tween_property(_endDot, "scale", Vector2.ONE * 1.35, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(_endDot, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _mkLabel(fontSize: int, color: Color) -> Label:
	var l := Label.new()
	var ls := LabelSettings.new()
	ls.font = Utility.getDefaultFont()
	ls.font_size = fontSize
	ls.font_color = color
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _initLabels() -> void:
	if _compact:
		return
	_txtCurrentPrice = _mkLabel(22, _trendColor)
	CCZOrder.setLocalZOrder(_txtCurrentPrice, 2)
	_txtCurrentPrice.label_settings.outline_color = Color8(50, 30, 0)
	_txtCurrentPrice.label_settings.outline_size = 2 * Utility.OUTLINE_FACTOR
	_txtPriceHigh = _mkLabel(16, LABEL_COLOR)
	CCZOrder.setLocalZOrder(_txtPriceHigh, 1)
	_txtPriceLow = _mkLabel(16, LABEL_COLOR)
	CCZOrder.setLocalZOrder(_txtPriceLow, 1)


## Cocos point in the widget (y up from the bottom-left) -> local (origin = centre)
func _p(x: float, y: float) -> Vector2:
	return Vector2(x - _size.x * 0.5, _size.y * 0.5 - y)


## a label placed by its anchor (ax, ay: Cocos anchor) at a Cocos point
func _placeLabel(l: Label, text: String, x: float, y: float, ax: float, ay: float) -> void:
	l.text = text
	l.size = l.get_combined_minimum_size()
	l.position = _p(x, y) - Vector2(l.size.x * ax, l.size.y * (1 - ay))


func setSize(sz: Vector2) -> void:
	_size = sz
	_render()


func setHistory(history: Array) -> void:
	var next := _padHistory(history.duplicate())
	var prev := _history
	if _sameHistory(prev, next):
		return
	var appended := _isSingleAppend(prev, next)
	var slid := not appended and _isWindowSlide(prev, next)
	_history = next
	_updateTrend(next)
	if (appended or slid) and next.size() >= 2:
		_startPointAnim(next[-2], next[-1], slid)
	else:
		_stopPointAnim()
		_render()


## the colour of the last segment: up / flat green, down red
func _updateTrend(h: Array) -> void:
	if h.size() < 2:
		return
	var c := NocIndexUtils.colorByDelta(h[-1] - h[-2])
	if c == _trendColor:
		return
	_trendColor = c
	_endDot.queue_redraw()
	if _txtCurrentPrice:
		_txtCurrentPrice.label_settings.font_color = c


func _sameHistory(a: Array, b: Array) -> bool:
	return a == b


## pad the front to LEAD_PAD_MIN points with copies of the first one (eaten by the next real points)
func _padHistory(h: Array) -> Array:
	if h.is_empty() or h.size() >= LEAD_PAD_MIN:
		return h
	var pad := []
	for i in range(h.size(), LEAD_PAD_MIN):
		pad.append(h[0])
	return pad + h


func _isWindowSlide(prev: Array, next: Array) -> bool:
	if prev.size() != next.size() or next.size() < 2:
		return false
	for i in next.size() - 1:
		if next[i] != prev[i + 1]:
			return false
	return true


func _isSingleAppend(prev: Array, next: Array) -> bool:
	if next.size() != prev.size() + 1:
		return false
	for i in prev.size():
		if prev[i] != next[i]:
			return false
	return true


func _startPointAnim(from: float, to: float, slide: bool) -> void:
	_stopPointAnim()
	_pointAnim = {from = from, to = to, t = 0.0, dur = POINT_ANIM_SEC}
	_slideMode = slide
	_render()


func _process(dt: float) -> void:
	if _pointAnim == null:
		return
	_pointAnim.t += dt
	if _pointAnim.t >= _pointAnim.dur:
		_stopPointAnim()
	_render()


func _stopPointAnim() -> void:
	_pointAnim = null
	_slideMode = false


func setCurrentPrice(price) -> void:
	_currentPrice = price
	_render()


func refresh() -> void:
	_render()


static func _easeOut(t: float) -> float:
	t = clampf(t, 0, 1)
	var inv := 1 - t
	return 1 - inv * inv * inv


## compute the line / fill / labels for the current history (Cocos coordinates inside the widget)
func _render() -> void:
	var pad := _padding
	var plotL: float = pad.left
	var plotR: float = _size.x - pad.right
	var plotB: float = pad.bottom
	var plotT: float = _size.y - pad.top
	var plotW := plotR - plotL
	var plotH := plotT - plotB
	_pts = []
	_dotted = null
	_fillCols = []
	var h := _history
	if h.is_empty():
		_endDot.visible = false
		if _txtCurrentPrice:
			_txtCurrentPrice.text = "--"
			_txtPriceHigh.text = ""
			_txtPriceLow.text = ""
		queue_redraw()
		_fillLayer.queue_redraw()
		_lineLayer.queue_redraw()
		return
	var dataMin: float = h.min()
	var dataMax: float = h.max()
	var mn := dataMin
	var mx := dataMax
	var range_ := mx - mn
	if range_ < 0.01:
		range_ = maxf(1, mx * 0.05)
		mn = mx - range_ / 2
		mx = mn + range_
	var headroom := range_ * Y_HEADROOM
	mn -= headroom
	mx += headroom
	range_ = mx - mn
	var n := h.size()
	var e := 1.0
	var animLast = null
	if _pointAnim != null:
		e = _easeOut(_pointAnim.t / _pointAnim.dur)
		animLast = _pointAnim.from + (_pointAnim.to - _pointAnim.from) * e
	var animating := animLast != null
	var cur: float
	if animating:
		cur = animLast
	elif _currentPrice == null:
		cur = h[n - 1]
	else:
		cur = _currentPrice
	var curY := plotB + ((cur - mn) / range_) * plotH
	var N := maxi(2, _capacity if _capacity else DEFAULT_CAPACITY)
	var step := plotW / (N - 1)
	var scrolling := n > N
	var sliding := animating and (scrolling or _slideMode)
	var start := n - N if scrolling else 0
	var visibleN := n - start
	var slide := step * (1 - e) if sliding else 0.0
	var jStart := -1 if sliding else 0
	var curX := plotR
	for j in range(jStart, visibleN):
		var idx := start + j
		var isNew := animating and idx == n - 1
		var val: float = animLast if isNew else (h[0] if idx < 0 else h[idx])
		var px: float
		if isNew and not sliding:
			px = plotL + step * ((visibleN - 2) + e)
		else:
			px = plotL + step * j + slide
		var py := plotB + ((val - mn) / range_) * plotH
		_pts.append(Vector2(px, py))
		if idx == n - 1:
			curX = px
			curY = py
	if _pts.size() >= 3:
		_pts = _smoothCentripetal(_pts, 3 if _compact else 5)
	if _fillTex and _pts.size() >= 2:
		var fadeH := plotH * FILL_HEIGHT_RATIO
		for i in range(1, _pts.size()):
			var p1: Vector2 = _pts[i - 1]
			var p2: Vector2 = _pts[i]
			var w := p2.x - p1.x
			if w <= 0.01:
				continue
			var topY := (p1.y + p2.y) * 0.5
			var fh := minf(fadeH, topY - plotB)
			if fh <= 1:
				continue
			_fillCols.append([p1.x, p2.x, topY, fh])
	_endDot.position = _p(curX, curY)
	_endDot.visible = true
	if not _compact:
		_dotted = [plotL, curX, curY]
		_placeLabel(_txtCurrentPrice, NocIndexUtils.formatPrice(cur), curX + 8, curY, 0, 0.5)
		var scaleX := _size.x - LABEL_MARGIN_RIGHT
		_placeLabel(_txtPriceHigh, NocIndexUtils.formatPrice(dataMax), scaleX, plotB + ((dataMax - mn) / range_) * plotH, 1, 0.5)
		_placeLabel(_txtPriceLow, NocIndexUtils.formatPrice(dataMin), scaleX, plotB + ((dataMin - mn) / range_) * plotH, 1, 0.5)
	queue_redraw()
	_fillLayer.queue_redraw()
	_lineLayer.queue_redraw()


func _draw() -> void:
	# dark plot over the whole widget + border, grid
	var r := Rect2(_p(0, _size.y), _size)
	draw_rect(r, BG_FILL)
	draw_rect(r, BG_BORDER, false, 1)
	var pad := _padding
	if not _compact and not _history.is_empty():
		var plotB: float = pad.bottom
		var plotH: float = _size.y - pad.top - plotB
		for g in range(1, 4):
			var gy := plotB + plotH * g / 4.0
			draw_line(_p(pad.left, gy), _p(_size.x - pad.right, gy), GRID_COLOR, 0.5)
	if _dotted != null:
		var c := Color(_trendColor, 180 / 255.0)
		var x: float = _dotted[0]
		while x < _dotted[1]:
			var xEnd := minf(x + 6, _dotted[1])
			draw_line(_p(x, _dotted[2]), _p(xEnd, _dotted[2]), c, 0.5)
			x = xEnd + 4


## each segment = the soft white line texture rotated along it, stretched by its length, tinted; round joints
func _drawStrip(w: float) -> void:
	var L := _lineLayer
	var thick := w * WIDTH_GAIN
	if not _lineTex:
		for i in range(1, _pts.size()):
			L.draw_line(_p(_pts[i - 1].x, _pts[i - 1].y), _p(_pts[i].x, _pts[i].y), Color(_trendColor, 0.35), w + 1.6, true)
			L.draw_line(_p(_pts[i - 1].x, _pts[i - 1].y), _p(_pts[i].x, _pts[i].y), _trendColor, w, true)
		return
	for i in range(1, _pts.size()):
		var a := _p(_pts[i - 1].x, _pts[i - 1].y)
		var b := _p(_pts[i].x, _pts[i].y)
		var len := a.distance_to(b)
		if len < 0.001:
			continue
		L.draw_set_transform((a + b) * 0.5, (b - a).angle())
		L.draw_texture_rect(_lineTex, Rect2(-(len + SEG_OVERLAP) * 0.5, -thick * 0.5, len + SEG_OVERLAP, thick), false, _trendColor)
	L.draw_set_transform(Vector2.ZERO)
	if _dotTex:
		for p in _pts:
			L.draw_texture_rect(_dotTex, Rect2(_p(p.x, p.y) - Vector2.ONE * thick * 0.5, Vector2.ONE * thick), false, _trendColor)


## additive gradient columns under the line (top edge on the segment, fading down)
func _drawFill() -> void:
	if not _fillTex:
		return
	var c := Color(_trendColor, FILL_OPACITY / 255.0)
	for col in _fillCols:
		var top := _p(col[0], col[2])
		_fillLayer.draw_texture_rect(_fillTex, Rect2(top, Vector2(col[1] - col[0], col[3])), false, c)


## capacity = ticks in one session (one point per PriceTickMs): fixed spacing from the left
func setTimeRange(startTs: float, endTs: float) -> void:
	var span := endTs - startTs
	var tick := float(NocIndexConstants.PriceTickMs)
	if span > 0 and tick > 0:
		_capacity = maxi(2, roundi(span / tick) + 1)


## Catmull-Rom centripetal (alpha 0.5): through every point, few overshoots; ends doubled
static func _smoothCentripetal(pts: Array, seg: int) -> Array:
	var n := pts.size()
	if n < 3:
		return pts
	var out := []
	var tNext := func(ti: float, pi: Vector2, pj: Vector2) -> float:
		var d := pi.distance_to(pj)
		return ti + pow(1e-6 if d < 1e-6 else d, 0.5)
	for i in n - 1:
		var p0: Vector2 = pts[0 if i == 0 else i - 1]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[i + 1]
		var p3: Vector2 = pts[i + 2 if i + 2 < n else n - 1]
		var t0 := 0.0
		var t1: float = tNext.call(t0, p0, p1)
		var t2: float = tNext.call(t1, p1, p2)
		var t3: float = tNext.call(t2, p2, p3)
		if t1 == t0: t1 = t0 + 1e-6
		if t2 == t1: t2 = t1 + 1e-6
		if t3 == t2: t3 = t2 + 1e-6
		if i == 0:
			out.append(p1)
		for k in range(1, seg + 1):
			var t := t1 + (t2 - t1) * (float(k) / seg)
			var a1 := (t1 - t) / (t1 - t0) * p0 + (t - t0) / (t1 - t0) * p1
			var a2 := (t2 - t) / (t2 - t1) * p1 + (t - t1) / (t2 - t1) * p2
			var a3 := (t3 - t) / (t3 - t2) * p2 + (t - t2) / (t3 - t2) * p3
			var b1 := (t2 - t) / (t2 - t0) * a1 + (t - t0) / (t2 - t0) * a2
			var b2 := (t3 - t) / (t3 - t1) * a2 + (t - t1) / (t3 - t1) * a3
			out.append((t2 - t) / (t2 - t1) * b1 + (t - t1) / (t2 - t1) * b2)
	return out
