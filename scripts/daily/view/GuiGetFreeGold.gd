## GuiGetFreeGold — ported from src/game/daily/ui/GuiGetFreeGold.js (layout Res.guiGetFGold) + QuestFreeSlot.js
## (Res.QuestFSlot): "ways to get gold" list shown from the out-of-gold popup: daily gifts (-> the medal shop with
## the clam), the lucky wheel; each row has a go button that closes the list and goes there. A tap outside closes.
## TODO(GĐ4): share image (Facebook) and invite friend rows.
class_name GuiGetFreeGold
extends PopupBehavior

## QuestGetFreeGold
const QUEST_FREE_GOLD_INVITE_FRIEND := 1
const QUEST_FREE_GOLD_SHARE_IMG_GIVE_CODE := 2
const QUEST_FREE_GOLD_JOIN_WHEEL := 3
const QUEST_FREE_GOLD_OPEN_MAIL_BOX := 4
const DAILY_ATTENDANCE := 5
const SLOT_SIZE := Vector2(507, 105)

var listQuestIds: Array = []
var _scroll: ScrollList = null


static func showGui(parent: Node = null) -> GuiGetFreeGold:
	parent = parent if parent else PopupManager.getParentForPopup()
	if parent == null:
		return null
	var old := parent.get_node_or_null("GuiGetFreeGold")
	if old:
		old.queue_free()
	var gui := GuiGetFreeGold.new()
	PopupManager.showLayer(gui, "GuiGetFreeGold", parent)
	return gui


func _init() -> void:
	super()
	syncAllChild(Res.guiGetFGold)
	_btnClose = ui("btnClose") as BaseButton
	_initPopup()
	var bg: Control = ui("imageBgr")
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	Utility.reloadImageTexture(ui("imageTitle"), "title_bi_kip_luyen_vang.png")
	# the table: 43.5 / 138 from the panel's bottom-left (Cocos), 4.5 rows high
	var bh := bg.offset_bottom - bg.offset_top
	var h := SLOT_SIZE.y * 4.5
	_scroll = ScrollList.new()
	_scroll.separation = 0
	_scroll.position = Vector2(43.5, bh - 138 - h)
	_scroll.size = Vector2(SLOT_SIZE.x, h)
	bg.add_child(_scroll)
	refresh()


func refresh() -> void:
	listQuestIds = []
	if DailyModule.getInstance().haveDailyReward():
		listQuestIds.append(DAILY_ATTENDANCE)
	if SystemModule.isOn("USE_WHEEL"):
		listQuestIds.append(QUEST_FREE_GOLD_JOIN_WHEEL)
	# TODO: QUEST_FREE_GOLD_SHARE_IMG_GIVE_CODE (a Facebook account with a share reward: ShareImageModule not ported)
	if InviteFriendModule.getInstance().getDataInfo():
		listQuestIds.append(QUEST_FREE_GOLD_INVITE_FRIEND)
	_reload()


func _reload() -> void:
	if not _scroll.is_inside_tree():
		_reload.call_deferred()
		return
	for item in _scroll.get_items():
		item.queue_free()
	_scroll.clear_items()
	for i in listQuestIds.size():
		var cell := Control.new()
		cell.custom_minimum_size = SLOT_SIZE
		cell.size = SLOT_SIZE
		var slot := QuestFreeSlot.new()
		slot.setInfo(listQuestIds[i], i)
		cell.add_child(slot)
		_scroll.add_item(cell)


## one way to get gold: text + go button
class QuestFreeSlot extends BaseNode:
	var index := 0

	func _init() -> void:
		super()
		syncAllChild(Res.QuestFSlot)
		(ui("panelBgr") as CanvasItem).modulate.a = 200 / 255.0
		var l: Label = ui("labelQuest")
		l.clip_text = false
		if GC.DEFAULT_LANGUAGE == LangsConfig.TH:
			Utility._settings(l).font_size = 18

	func setInfo(id: int, stt: int) -> void:
		index = id
		ui("panelBgr").visible = stt % 2 == 0
		var key := ""
		match id:
			GuiGetFreeGold.QUEST_FREE_GOLD_INVITE_FRIEND:
				key = "txt_invite_friend"
			GuiGetFreeGold.QUEST_FREE_GOLD_SHARE_IMG_GIVE_CODE:
				key = "txt_share_img_give_code"
			GuiGetFreeGold.QUEST_FREE_GOLD_JOIN_WHEEL:
				key = "txt_title_diamond_slot"
			GuiGetFreeGold.QUEST_FREE_GOLD_OPEN_MAIL_BOX:
				key = "txt_open_mail_box"
			GuiGetFreeGold.DAILY_ATTENDANCE:
				key = "daily_title"
		(ui("labelQuest") as Label).text = Localization.text(key)

	func onTouchEndEvent(sender: Control) -> void:
		if sender == ui("btnOk"):
			DailyModule.getInstance().hideGuiGetFreeGold()
			doGet()

	func doGet() -> void:
		match index:
			GuiGetFreeGold.QUEST_FREE_GOLD_OPEN_MAIL_BOX:
				MailModule.showPopup()
			GuiGetFreeGold.DAILY_ATTENDANCE:
				DailyModule.getInstance().showGuiDaily()
			GuiGetFreeGold.QUEST_FREE_GOLD_JOIN_WHEEL:
				if SystemModule.isOn("USE_WHEEL"):
					WheelNetworkHandler.getInstance().sendWheelEnterRequest()
				else:
					PopupManager.inform(Localization.text("noti_maintaining"), "emo_16.png")  # showPopupMaintaining
			GuiGetFreeGold.QUEST_FREE_GOLD_INVITE_FRIEND:
				_showInviteFriend()

	## the invite friend popup on the lobby, the room or the popup layer (once)
	func _showInviteFriend() -> void:
		var scene := get_tree().current_scene if is_inside_tree() else null
		if scene is LobbyLayer:
			(scene as LobbyLayer).showGuiInviteFriend()
		elif RoomScene.instance:
			InviteFriendModule.getInstance().showguiInviteFriend(RoomScene.instance)
		else:
			var parent := PopupManager.getParentForPopup()
			if parent and not parent.has_node(^"PopupInviteFriend"):
				InviteFriendModule.getInstance().showguiInviteFriend(parent)
