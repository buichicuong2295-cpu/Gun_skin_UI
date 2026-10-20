## NocIndexNewsTab — ported from src/game/mini-game/menu/nocindex/view/news/NocIndexNewsTab.js
## (+ NocIndexNewsSlot.js as the inner class NewsSlot) Market news list (ScrollList in _layoutList), "N tin" count,
## empty state; opening it marks everything read (silent NewsReceived clears the tab badge). The tab hides the news
## toast, so it extends 50 px down over the space kept for it.
class_name NocIndexNewsTab
extends BaseNode

const SLOT_GAP := 10.0
const BOTTOM_EXTENSION := 50.0

var _news: Array = []
var _list: ScrollList = null


static func adoptFrom(placeholder: Control) -> NocIndexNewsTab:
	var t := NocIndexNewsTab.new()
	EventUiUtils.adopt(t, placeholder)
	return t


func fit(sz: Vector2) -> void:
	var panel: Control = ui("_panelContainer")
	NocIndexUi.setPanelSize(panel, Vector2(panel.size.x, sz.y + BOTTOM_EXTENSION))
	position.y += BOTTOM_EXTENSION * 0.5
	_news = NocIndexData.getInstance().getNews().duplicate()
	(ui("_txtTitle") as Label).text = Localization.text("txt_noc_index_news_title")
	_refreshCount()
	_buildList()
	EventBus.addListenerToNode(self, NocIndexConstants.Event.NewsReceived, func(d):
		if d and d.get("silent", false):
			return
		_news = NocIndexData.getInstance().getNews().duplicate()
		_refreshCount()
		_fillList()
		_updateEmptyPlaceholder()
		_markAllRead())
	_markAllRead()
	_updateEmptyPlaceholder()


func onTabSelected() -> void:
	pass


func _refreshCount() -> void:
	(ui("_txtCount") as Label).text = Localization.text("txt_noc_index_news_count").replace("{count}", str(_news.size()))


func _buildList() -> void:
	var area: Control = ui("_layoutList")
	_list = ScrollList.new()
	_list.separation = SLOT_GAP
	_list.item_align = ScrollList.ItemAlign.CENTER
	_list.clip_contents = true
	area.add_child(_list)
	_list.size = area.size
	_fillList()


func _fillList() -> void:
	_list.clear_items()
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(1, 0)
	_list.add_item(pad)
	for n in _news:
		var slot := NewsSlot.create()
		_list.add_item(slot)
		slot.setInfo(n)


## all read + a silent NewsReceived so the tab bar clears the badge
func _markAllRead() -> void:
	var data := NocIndexData.getInstance()
	if data.countUnreadNews() == 0:
		return
	data.markAllNewsRead()
	EventBus.dispatchCustomEvent(NocIndexConstants.Event.NewsReceived, {silent = true})


func _updateEmptyPlaceholder() -> void:
	var hasNews := not _news.is_empty()
	(ui("_layoutEmpty") as Control).visible = not hasNews
	(ui("_layoutList") as Control).visible = hasNews
	if not hasNews:
		(ui("_txtEmpty") as Label).text = Localization.text("txt_noc_index_news_empty")


## NocIndexNewsSlot: one news item, frame / tag / icon / title by kind, time, content (purple for the AI comments)
class NewsSlot extends BaseNode:
	const FRAME_DEFAULT := "board_frame/frame_news_1.png"
	const TAG_DEFAULT := "button/tag_TinTuc.png"
	const ICON_DEFAULT := "icons/icon_TinTuc.png"
	const EMOJI_DEFAULT := "icons/icon_TinTuc.png"
	const TITLE_KEY_DEFAULT := "txt_noc_index_tag_news"
	const CONTENT_COLOR_DEFAULT := Color8(80, 60, 40)
	const CONTENT_COLOR_BY_TYPE := {3: Color8(102, 35, 203)}
	const FRAME_BY_TYPE := {1: "board_frame/frame_news_1.png", 2: "board_frame/frame_news_2.png", 3: "board_frame/frame_news_3.png"}
	const TAG_BY_TYPE := {1: "button/tag_TinTuc.png", 2: "button/tag_TinDon.png", 3: "button/tag_AIBinhLuan.png"}
	const ICON_BY_TYPE := {1: "icons/icon_TinTuc.png", 2: "icons/icon_TinDon.png", 3: "icons/icon_AIBinhLuan.png"}
	const TITLE_KEY_BY_TYPE := {1: "txt_noc_index_tag_news", 2: "txt_noc_index_tag_rumor", 3: "txt_noc_index_tag_ai"}
	const EMOJI_BY_TYPE := {1: "icons/icon_TinTuc.png", 2: "icons/icon_TinDon.png", 3: "icons/icon_AIBinhLuan.png"}

	var _newsItem: NocIndexData.News = null

	static func create() -> NewsSlot:
		var s := NewsSlot.new()
		s.syncAllChild(Ccs.NocIndexNewsSlot)
		var panel: Control = s.ui("_panelContainer")
		s.size = panel.size
		s.custom_minimum_size = panel.size
		s._rootNode.position = panel.size * 0.5
		return s

	func setInfo(n: NocIndexData.News) -> void:
		_newsItem = n
		refresh()

	func refresh() -> void:
		if not _newsItem:
			return
		var kind := _newsItem.getKind()
		UIUtils.loadTexture(ui("_imgBg"), FRAME_BY_TYPE.get(kind, FRAME_DEFAULT))
		UIUtils.loadTexture(ui("_imgTag"), TAG_BY_TYPE.get(kind, TAG_DEFAULT))
		UIUtils.loadTexture(ui("_imgIcon"), ICON_BY_TYPE.get(kind, ICON_DEFAULT))
		if hasUi("_imgEmoji"):
			UIUtils.loadTexture(ui("_imgEmoji"), EMOJI_BY_TYPE.get(kind, EMOJI_DEFAULT))
		(ui("_txtTitle") as Label).text = Localization.text(TITLE_KEY_BY_TYPE.get(kind, TITLE_KEY_DEFAULT))
		(ui("_txtTime") as Label).text = NocIndexUtils.formatHHMM(_newsItem.getPublishTs())
		var c: Label = ui("_txtContent")
		c.text = _newsItem.getContent()
		Utility.setTextColor(c, CONTENT_COLOR_BY_TYPE.get(kind, CONTENT_COLOR_DEFAULT))

	func getNews() -> NocIndexData.News:
		return _newsItem
