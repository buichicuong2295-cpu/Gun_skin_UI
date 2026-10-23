## MailPopup — ported from src/game/mail/view/MailPopup.js (layout Res.MailPopup_CCS)
## Inbox: mails (MailSlot), the "Sự kiện Hot" events row (EventNewsBanner, while the server's banner window is open and
## events run), then hot news (HotNewsSlot) in one list (cc.TableView -> ScrollList over _imgTableView),
## "claim all" when more than one mail has rewards, changelog button + red dot.
## Entering clears the INBOX unlock-feature red dot.
## Not ported: the gc.isLocal() fake banner news (a debug picsum image appended to the hot news).
class_name MailPopup
extends PopupBehavior

const NEWS_HEIGHT := 150.0

var listItems: Array = []
var listHotNews: Array = []
var _showEventNewsBanner := false
var _tableView: ScrollList = null


func _init() -> void:
	super()
	syncAllChild(Res.MailPopup_CCS)
	_initPopup()
	_initTableView()
	_initEvents()
	_initStates()
	_localize()


func _localize() -> void:
	var imgTitle: Control = ui("_imgTitle")
	Utility.reloadImageTexture(imgTitle, "title_hop_thu.png")
	var txtClaimAll: Label = ui("_txtClaimAll")
	txtClaimAll.text = Localization.text("txt_claim_all")
	TextUtils.fitTextWidth(txtClaimAll, (ui("_btnClaimAll") as Control).size.x * 0.85)
	var txtChangelog: Label = ui("_txtChangelog")
	txtChangelog.text = Localization.text("txt_changelog")
	TextUtils.fitTextWidth(txtChangelog, (ui("_btnChangelog") as Control).size.x * 0.85)
	(ui("_labelEmpty") as Label).text = Localization.text("inbox_empty_text")
	if GC.MARKET == LangsConfig.CONFIG[LangsConfig.TH]:
		imgTitle.scale = Vector2(0.8, 0.8)
	elif GC.MARKET == LangsConfig.CONFIG[LangsConfig.BR]:
		imgTitle.scale = Vector2(0.85, 0.85)
	elif GC.MARKET == LangsConfig.CONFIG[LangsConfig.MM]:
		Utility._settings(ui("_labelEmpty")).font_size = 45


## cc.TableView at _imgTableView's rect, above it
func _initTableView() -> void:
	var area: Control = ui("_imgTableView")
	_tableView = ScrollList.new()
	_tableView.position = Vector2.ZERO
	_tableView.size = area.size
	_tableView.separation = 0
	area.add_child(_tableView)


func _initEvents() -> void:
	(ui("_btnClaimAll") as BaseButton).pressed.connect(_claimAll)
	var btnChangelog: Control = ui("_btnChangelog")
	btnChangelog.mouse_filter = Control.MOUSE_FILTER_STOP  # initPressableWidget
	btnChangelog.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_onBtnChangelogClicked())


func _initStates() -> void:
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched(_imgPopup, true, true)
	ui("_imgReddotChangelog").visible = MailData.getInstance().hasChangelogReddot()


func _ready() -> void:
	super()
	_refresh()
	# LobbyScene.refreshReddotInbox: refreshRedDotMenu below (MailConstants.EVENT_REFRESH_RED_DOT)
	UnlockFeatureData.getInstance().setRedDotFeature(UnlockFeatureData.FEATURE_ID.INBOX, false)
	MailData.getInstance().awareAllHotNews()
	MailModule.getInstance().setMailPopup(self)
	MailModule.getInstance().refreshRedDotMenu()
	setBtnClaimAllVisible(MailData.getInstance().hasItemToClaim())


func _exit_tree() -> void:
	if MailModule.getInstance().getMailPopup() == self:
		MailModule.getInstance().setMailPopup(null)


## _refresh: reloadData of the table (mails first, then hot news)
func _refresh() -> void:
	var data := MailData.getInstance()
	listItems = data.getListItems()
	listHotNews = data.getListHotNews()
	_showEventNewsBanner = _computeEventNewsBannerVisible()
	reloadData()
	ui("_labelEmpty").visible = listItems.size() <= 0 and listHotNews.size() <= 0 and not _showEventNewsBanner
	ui("_btnClaimAll").visible = data.hasItemToClaim()
	ui("_btnChangelog").visible = data.hasChangelog()


## the "Sự kiện Hot" row shows within the server's banner window of this cycle, while events run
func _computeEventNewsBannerVisible() -> bool:
	return EventActiveListNetworkHandler.getInstance().isHotEventBannerVisible() and EventNewsBanner.hasContent()


## on screen top to bottom: [mails][events banner][hot news]
func _bannerIndex() -> int:
	return listItems.size()


func _hotNewsStartIndex() -> int:
	return _bannerIndex() + (1 if _showEventNewsBanner else 0)


func numberOfCellsInTableView() -> int:
	return listItems.size() + listHotNews.size() + (1 if _showEventNewsBanner else 0)


func reloadData() -> void:
	if not is_inside_tree():
		call_deferred(&"reloadData")
		return
	var offset := _tableView._scroll_offset
	_tableView.clear_items()
	for idx in numberOfCellsInTableView():
		_tableView.add_item(tableCellAtIndex(idx))
	# TableView.reloadData keeps the offset; ScrollList relayouts deferred, so restore after it
	(func(): _tableView.scroll_to(offset, 0.0)).call_deferred()


## tableCellAtIndex(table, idx): MailSlot (495×180, centred in its cell), EventNewsBanner (496×187) or HotNewsSlot
## (495×150)
func tableCellAtIndex(idx: int) -> Control:
	var inboxCount := listItems.size()
	var hotNewsStart := _hotNewsStartIndex()
	var cell := Control.new()
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if idx < inboxCount:
		cell.custom_minimum_size = MailSlot.SIZE
		cell.size = MailSlot.SIZE
		var slot := MailSlot.new()
		cell.add_child(slot)
		slot.position = MailSlot.SIZE * 0.5
		slot.setInfo(listItems[idx], idx)
	elif idx < hotNewsStart:
		cell.custom_minimum_size = Vector2(MailSlot.SIZE.x, EventNewsBanner.SIZE.y)
		cell.size = cell.custom_minimum_size
		var banner := EventNewsBanner.new()
		cell.add_child(banner)
		banner.refresh()
	else:
		cell.custom_minimum_size = Vector2(MailSlot.SIZE.x, NEWS_HEIGHT)
		cell.size = cell.custom_minimum_size
		var news := HotNewsSlot.new()
		cell.add_child(news)
		news.setInfo(listHotNews[idx - hotNewsStart], idx)
	return cell


func setBtnClaimAllVisible(v: bool) -> void:
	ui("_btnClaimAll").visible = v


func _claimAll() -> void:
	MailModule.getInstance().sendClaimAll()


func _onBtnChangelogClicked() -> void:
	# TODO(GĐ3): SystemModule.sendClientLogRequest("Click_ChangelogPopup")
	ui("_imgReddotChangelog").visible = false
	MailModule.getInstance().showChangelogPopup()
