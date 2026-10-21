## InviteHelp — ported from src/game/inviteFriend/ui/inviteHelp.js (JS class inviteHelp, layout Res.inviteHelp)
## The invite friends guide: 3 pages (share the link / the friend reaches level N / get the gifts) in a page view,
## arrows and a swipe turn the pages, the dots under it show the page. Close / a tap outside / back closes it.
class_name InviteHelp
extends PopupBehavior

const N_PAGES := 3
const SWIPE_MIN := 40.0
const SCROLL_TIME := 0.3

var currentPage := 0
var numToken := 5
var _pages: Array = []  # panelPage0..2
var _pageWidth := 0.0
var _dragFrom = null  # Vector2 while a swipe is held
var _scrollTween: Tween = null


func _init(token: int = 5) -> void:
	super()
	numToken = token
	syncAllChild(Res.inviteHelp)
	_btnClose = ui("btnClose") as BaseButton
	_initPopup(150)  # _addBlackLayer: black 150
	(ui("imagePanel") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	addEffectChangePage()
	localize()
	currentPage = 0
	_adjust()


func _ready() -> void:
	super()
	_fitPage0()
	show_popup()  # onEnter: runActionAppear


## Godot lines are taller than Cocos ones: page 1's text stays above the share / copy buttons (laid out in the tree)
func _fitPage0() -> void:
	var page0 := ui("labelContentPage0") as Label
	var buttonsTop: float = (ui("imageContentP00") as Control).position.y
	TextUtils.adjustFontSizeWithArea(page0, Vector2(page0.size.x, buttonsTop - page0.position.y))


func _adjust() -> void:
	(ui("imagePage" + str(currentPage)) as Control).scale = Vector2.ONE * 0.8


func playShowAnimation(callback: Callable) -> void:
	ActionGame.showPopup(ovr_rootNode(), callback)  # meow.cc.actionMaker.showPopup
	if _bgr:
		_bgr.modulate.a = 0.0
		_bgr.create_tween().tween_property(_bgr, "modulate:a", _bgrOpacity, 0.2)


func localize() -> void:
	Utility.reloadImageTexture(ui("imageTitle"), "text_guide.png")
	var page0 := ui("labelContentPage0") as Label
	page0.text = Localization.text("TXT_INVITE_FRIEND_TUTORIAL_1")
	var share := ui("labelBtShare") as Label
	share.text = Localization.text("text_share")
	(ui("labelBtCopy") as Label).text = Localization.text("TXT_INVITE_FRIEND_COPY")
	# anchor (0, 0.5) at 0.22 of the button
	share.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	share.position.x = (share.get_parent() as Control).size.x * 0.22
	var data := InviteFriendModule.getInstance().getDataInfo()
	var level: int = data.unlockLevel if data else 50
	(ui("labelContentPage10") as Label).text = Localization.text("TXT_INVITE_FRIEND_TUTORIAL_21").replace("@num@", str(level))
	(ui("labelContentPage12") as Label).text = Localization.text("TXT_INVITE_FRIEND_TUTORIAL_22")
	(ui("labelContentPage20") as Label).text = Localization.text("TXT_INVITE_FRIEND_TUTORIAL_3")


## the page view: the clipped content, its 3 pages side by side; a swipe turns the page (EVENT_TURNING)
func addEffectChangePage() -> void:
	var view := ui("pageViewContent") as Control
	view.clip_contents = true
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.gui_input.connect(_onPageViewInput)
	_pageWidth = view.size.x
	_pages = []
	for i in N_PAGES:
		var p := ui("panelPage" + str(i)) as Control
		p.mouse_filter = Control.MOUSE_FILTER_PASS
		_pages.append(p)


func _onPageViewInput(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_dragFrom = e.position
		elif _dragFrom != null:
			var dx: float = e.position.x - _dragFrom.x
			_dragFrom = null
			if dx <= -SWIPE_MIN and currentPage < N_PAGES - 1:
				goToPage(currentPage + 1)
			elif dx >= SWIPE_MIN and currentPage > 0:
				goToPage(currentPage - 1)
		accept_event()


func getCurrentPageIndex() -> int:
	return currentPage


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("btnNextPage"):
		goToPage(currentPage + 1)
	elif sender == ui("btnPrevPage"):
		goToPage(currentPage - 1)


func goToPage(idx: int) -> void:
	if idx < 0:
		idx = 1
	if idx > 2:
		idx = 0
	if currentPage == idx:
		return
	(ui("imagePage" + str(currentPage)) as Control).scale = Vector2.ONE * 0.6
	currentPage = idx
	(ui("imagePage" + str(currentPage)) as Control).scale = Vector2.ONE * 0.8
	scrollToPage(idx)


## pageViewContent.scrollToPage(idx)
func scrollToPage(idx: int) -> void:
	if _scrollTween and _scrollTween.is_valid():
		_scrollTween.kill()
	_scrollTween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	for i in _pages.size():
		_scrollTween.tween_property(_pages[i], "position:x", (i - idx) * _pageWidth, SCROLL_TIME)


func _onBtnCloseClicked() -> void:
	onBtnCloseClicked()


func onBtnCloseClicked() -> void:
	if _isShowing or _isHiding:
		return
	runActionDisappear()


## meow.cc.actionMaker.hidePopup then removed
func runActionDisappear() -> void:
	hide_popup()
