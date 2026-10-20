## ChangelogPopup — ported from src/game/mail/view/ChangelogPopup.js (layout Res.ChangelogPopup_CCS)
## Changelog entries (ChangelogSlot, newest first) in the content scroll view (ScrollList, cc2gd rule 9).
## Opening it marks every entry seen (inbox red dot).
class_name ChangelogPopup
extends PopupBehavior

var _listChangelog: Array = []
var _listChangelogSlots: Array = []
var _layoutContent: ScrollList = null


## ChangelogPopup.showPopup(callback): one popup on the running scene, callback when it hides
static func showPopup(callback: Callable = Callable()) -> ChangelogPopup:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null("ChangelogPopup"):
		return null
	var popup := ChangelogPopup.new()
	popup.setHideCallback(callback)
	# TODO(GĐ3): SystemModule.sendClientLogRequest("ChangelogPopup")
	return PopupManager.showLayer(popup, "ChangelogPopup", parent) as ChangelogPopup


func _init() -> void:
	super()
	syncAllChild(Res.ChangelogPopup_CCS)
	_initPopup()
	var sv: ScrollContainer = ui("_scrollViewContent")
	sv.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sv.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	ui("_scrollViewContent_Content").visible = false  # _layoutContent is replaced by the gallery view
	_layoutContent = ScrollList.new()
	_layoutContent.separation = 0
	_layoutContent.size = sv.size
	_layoutContent.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_layoutContent.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.add_child(_layoutContent)
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched(_imgPopup, true, true)
	(ui("_labelTitle") as Label).text = Localization.text("txt_changelog")
	(ui("_labelEmpty") as Label).text = Localization.text("inbox_empty_text")


func _ready() -> void:
	super()
	_refresh()
	MailData.getInstance().awareAllChangelog()
	MailModule.getInstance().refreshRedDotMenu()


func _refresh() -> void:
	setListChangelog(MailData.getInstance().getListChangelog())


func setListChangelog(listChangelog: Array) -> void:
	_listChangelog = listChangelog
	_listChangelogSlots = []
	_layoutContent.clear_items()
	for data in _listChangelog:
		var slot := createChangelogSlot(data)
		_listChangelogSlots.append(slot)
		_layoutContent.add_item(slot)
		slot.setData(data)
	_layoutContent.scroll_to_top()


func createChangelogSlot(_data: NewsObject) -> ChangelogSlot:
	var slot := ChangelogSlot.new()
	slot.size_changed_by_content.connect(func(): _layoutContent._relayout.call_deferred())
	return slot
