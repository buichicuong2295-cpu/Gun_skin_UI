## NocIndexNewsNotify — ported from src/game/mini-game/menu/nocindex/view/news/NocIndexNewsNotify.js
## (layout Ccs.NocIndexNewsNotify, the _notify node of the popup) "New news" toast at the bottom when not on the news
## tab: slides up (back out) + fades in, holds 5 s, slides down + fades out. Lower while the trade popup is open.
## JS show / hide -> showNews / hideNews.
class_name NocIndexNewsNotify
extends BaseNode

const MAX_CONTENT_CHARS := 150
const PERCENT_Y_TRADE_POPUP := 0.05
const SLIDE_DIST := 160.0
const HOLD_TIME := 5.0

var _homeY = null  # Godot y of the rest position
var _tween: Tween = null
var _moveTween: Tween = null


static func adoptFrom(placeholder: Control) -> NocIndexNewsNotify:
	var n := NocIndexNewsNotify.new()
	EventUiUtils.adopt(n, placeholder)
	n.visible = false
	return n


## centred in the parent (the layout put it off-centre to leave room for the old offer icon at the bottom); the
## scene calls it after adopting
func centerX() -> void:
	var w := offset_right - offset_left
	anchor_left = 0.5
	anchor_right = 0.5
	offset_left = -w * 0.5
	offset_right = offset_left + w


func setInfo(news: NocIndexData.News) -> void:
	if not news:
		return
	var kind := news.getKind()
	var S := NocIndexNewsTab.NewsSlot
	UIUtils.loadTexture(ui("_imgBg"), S.FRAME_BY_TYPE.get(kind, S.FRAME_DEFAULT))
	UIUtils.loadTexture(ui("_imgTag"), S.TAG_BY_TYPE.get(kind, S.TAG_DEFAULT))
	UIUtils.loadTexture(ui("_imgIcon"), S.ICON_BY_TYPE.get(kind, S.ICON_DEFAULT))
	(ui("_txtTitle") as Label).text = Localization.text(S.TITLE_KEY_BY_TYPE.get(kind, S.TITLE_KEY_DEFAULT))
	(ui("_txtContent") as Label).text = NocIndexUtils.cutText(news.getContent(), MAX_CONTENT_CHARS)


## Godot y for percentY of the parent height (Cocos y up); null = the layout position
func _targetY(percentY) -> float:
	if percentY == null:
		return _homeY
	var parent := get_parent() as Control
	var ph: float = parent.size.y if parent else GameUtils.getWinSize(self).y
	return ph - ph * float(percentY)


func showNews(news: NocIndexData.News, percentY = null) -> void:
	if news:
		setInfo(news)
	if _homeY == null:
		_homeY = position.y
	var targetY := _targetY(percentY)
	if _tween:
		_tween.kill()
	if _moveTween:
		_moveTween.kill()
	visible = true
	modulate.a = 0
	position.y = targetY + SLIDE_DIST
	_tween = create_tween()
	_tween.tween_property(self, "position:y", targetY, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(self, "modulate:a", 1.0, 0.22)
	_tween.tween_interval(HOLD_TIME)
	_tween.tween_property(self, "position:y", SLIDE_DIST, 0.3).as_relative()
	_tween.parallel().tween_property(self, "modulate:a", 0.0, 0.3)
	_tween.tween_callback(func():
		visible = false
		position.y = _homeY)


## move while showing (the trade popup opens / closes), the show sequence keeps running
func reposition(percentY = null) -> void:
	if not visible or _homeY == null:
		return
	if _moveTween:
		_moveTween.kill()
	_moveTween = create_tween()
	_moveTween.tween_property(self, "position:y", _targetY(percentY), 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func hideNews() -> void:
	if _tween:
		_tween.kill()
	if _moveTween:
		_moveTween.kill()
	visible = false
	if _homeY != null:
		position.y = _homeY
