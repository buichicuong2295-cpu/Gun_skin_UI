## RankingNewViews — the small views of src/game/ranking/view: RankingNewItem.js + RankingNewUserItem.js (Item),
## RankingGiftSmall.js (GiftSmall), RankingGift.js (Gift), RankingNewUserDetail.js (UserDetail),
## RankingNewWelcomePopup.js (WelcomePopup), RankingNewTutorialLayer.js (TutorialLayer),
## RankingNewPopupCongrat.js (CongratPopup), RankingNewPopupCongratTop.js (CongratTopPopup), RankingMascotLayer.js
## (MascotLayer). Layouts Res.new_ranking_*.
class_name RankingNewViews
extends RefCounted

## GameTuning.POPUP_ZODER + 1: the congrat / tutorial popups go above the other popups
const Z_ORDER_TOP := PopupManager.POPUP_ZORDER + 1

## ranks_config of RankingNewConstants.js: gift item id -> rank medal frame
const RANK_GIFT_IMAGES := {10201: "Rank_0_0.png", 10202: "Rank_0_1.png", 10203: "Rank_0_2.png", 10206: "Rank_1_0.png",
	10207: "Rank_1_1.png", 10208: "Rank_1_2.png", 10211: "Rank_2_0.png", 10212: "Rank_2_1.png", 10213: "Rank_2_2.png",
	10216: "Rank_3_0.png", 10217: "Rank_3_1.png", 10218: "Rank_3_2.png", 10221: "Rank_4_0.png", 10222: "Rank_4_1.png",
	10223: "Rank_4_2.png", 10226: "Rank_5_0.png", 10227: "Rank_5_1.png", 10228: "Rank_5_2.png", 10231: "Rank_6_0.png",
	10232: "Rank_6_1.png", 10233: "Rank_6_2.png", 10236: "Rank_7_0.png", 10237: "Rank_7_1.png", 10238: "Rank_7_2.png",
	10241: "Rank_8_0.png", 10242: "Rank_8_1.png", 10243: "Rank_8_2.png"}


static func _setText(n, s: String) -> void:
	if n is Label:
		n.text = s
	elif n != null and n.has_method(&"setString"):
		n.setString(s)


static func _isMe(userId: int) -> bool:
	return userId == int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))


## a gift of a rank (small, 0.7): icon + amount (shown above 1); zero-size origin at the gift centre
class GiftSmall extends BaseNode:
	var scle := 0.7

	func _init(s: float = 0.7) -> void:
		super()
		scle = s
		syncAllChild(Res.new_ranking_gift_small_ccs)
		var bgr: Control = ui("imageBgr")
		bgr.scale = Vector2.ONE * scle
		_rootNode.position = -_rootNode.size * 0.5

	## convertPos(p) = p - imageBgr.size * 0.5 * scle is the layer's bottom-left (anchor (0, 0)): its centre (our origin)
	## is (layer - imageBgr * scle) / 2 right of and above p (11 px at 0.7: a third gift ran over the score)
	func convertPosOffset() -> Vector2:
		var d := (_rootNode.size - (ui("imageBgr") as Control).size * scle) * 0.5
		return Vector2(d.x, -d.y)

	func setInfo(id: int, amount: float, maxCharacter: int = 4) -> void:
		var l := ui("labelAmount") as Label
		l.text = GameUtils.formatTextAmountItem(id, amount, maxCharacter)
		l.visible = amount > 1
		var icon: Control = ui("imageIcon")
		Utility.reloadImageTexture(icon, RANK_GIFT_IMAGES.get(id, ItemUtils.getItemImage(id)))
		icon.pivot_offset = icon.size * 0.5
		icon.scale = Vector2.ONE * 0.7


## a gift of the congratulation popups (bigger, amount hidden for the rank medals)
class Gift extends BaseNode:
	func _init(s: float = 1.0) -> void:
		super()
		syncAllChild(Res.new_ranking_gift_ccs)
		(ui("imageBgr") as Control).scale = Vector2.ONE * s
		_rootNode.position = -_rootNode.size * 0.5

	func setInfo(id: int, amount: float) -> void:
		(ui("labelAmount") as Label).text = MeowUtils.formatNumber(amount, 4, true)
		var icon: Control = ui("imageIcon")
		if id >= ItemConstants.ITEM_ID.GIFT_RANKING_1_1 and id <= ItemConstants.ITEM_ID.GIFT_RANKING_8_3:
			ui("labelAmount").visible = false
			icon.pivot_offset = icon.size * 0.5
			icon.scale = Vector2.ONE * 0.95
		Utility.reloadImageTexture(icon, ItemUtils.getItemImage(id))


## a row of the table (RankingNewItem) or my row under it (RakingNewUserItem); origin = the row centre
class Item extends BaseNode:
	var _rankInfo: RankingNewModule.Player = null
	var _isMine := false
	var _gifts: Array = []
	var avatar: Avatar = null

	func _init(isMine: bool = false) -> void:
		super()
		_isMine = isMine
		syncAllChild(Res.new_ranking_my_ranking_ccs if isMine else Res.new_ranking_user_item_ccs)
		name = "slot"
		var bgr: Control = ui("_imgBgr")
		bgr.mouse_filter = Control.MOUSE_FILTER_STOP
		bgr.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
				onClicked())
		_initAvatar()

	func _initAvatar(border: String = "") -> void:
		if avatar and is_instance_valid(avatar):
			avatar.queue_free()
		var holder: Control = ui("_imgAvatar")
		avatar = Avatar.create("", Avatar.AVATAR_TYPE_SQUARE, border)
		holder.add_child(avatar)
		avatar.position = holder.size * 0.5
		avatar.adaptWithSize(holder.size.x, holder.size.y)

	func onClicked() -> void:
		Sound.playSoundEffect(SoundEffects.button_click)
		var layer := RankingNewLayer.getCurrent()
		if layer == null:
			return
		if _isMine:
			layer.onClickMyRanking()
		else:
			layer.showUserDetails(_rankInfo, self)

	func getRankInfo() -> RankingNewModule.Player:
		return _rankInfo

	func updateRankInfo(info: RankingNewModule.Player) -> void:
		if info == null:
			return
		_rankInfo = info
		avatar.setUserID(info.userID)
		var url := AvatarModule.getInstance().checkAndSendAvatarReq(info.userID)
		avatar.updateAvatar(url)
		var flag := GameUtils.getFlag(info.country)
		var imgFlag: Control = ui("_imgFlag")
		imgFlag.visible = flag != ""
		if flag != "":
			Utility.reloadImageTexture(imgFlag, flag)
		# the name (anchor (0, 0.5)) right of the flag, or where the flag is when there is none; one line, not clipped
		# (meow.utils.sortenString keeps it short): the clip cut the top of the glyphs
		var nameLbl := ui("_labelName") as Label
		# on the offsets (a recycled row may be out of the tree: Control.position would use a zero parent size)
		var w: float = (ui("_imgBgr") as Control).size.x
		var flagX := imgFlag.anchor_left * w + imgFlag.offset_left + imgFlag.pivot_offset.x
		var nameX := flagX + imgFlag.size.x * 0.5 + 5 if flag != "" else flagX - imgFlag.size.x * 0.5
		var nameW := nameLbl.size.x
		nameLbl.offset_left = nameX - nameLbl.anchor_left * w
		nameLbl.offset_right = nameLbl.offset_left + nameW
		nameLbl.clip_text = false
		RankingNewViews._setText(nameLbl, MeowUtils.sortenString(info.userName, 15, "..."))
		# setFontSize(35) + meow.cc.fixTextWidth(165): a long score shrinks instead of running under the gifts
		var point := ui("_labelPoint") as Label
		point.clip_text = false
		point.text = MeowUtils.formatNumber(info.score, 15, true)
		point.set_meta(&"_defaultFontSize", 35)
		TextUtils.fitTextWidth(point, 165)
		updateRank()

	func updateRank() -> void:
		var r := _rankInfo.rank
		var lbl := ui("_labelRank") as Label
		lbl.text = str(r)
		Utility.reloadImageTexture(ui("_imgIconPoint"), ItemUtils.getItemImage(ItemConstants.ITEM_ID.RANKING_POINT))
		(ui("_imgIconPoint") as Control).scale = Vector2.ONE * 0.45
		Utility.reloadImageTexture(ui("_imgRank"), RankingNewModule.getInstance().getImageRank(r))
		var styles := {1: [45, Color8(252, 231, 91), Color8(145, 22, 22)], 2: [42, Color8(209, 200, 218), Color8(23, 78, 154)],
			3: [40, Color8(203, 155, 125), Color8(104, 32, 10)]}
		var st: Array = styles.get(r, [35, Color.WHITE, Color8(14, 89, 128)])
		var ls := Utility._settings(lbl)
		ls.font_size = st[0]
		ls.font_color = st[1]
		Utility.setOutline(lbl, st[2], 3)
		if hasUi("_imgBgr2"):
			var b2: Control = ui("_imgBgr2")
			if RankingNewViews._isMe(_rankInfo.userID):
				b2.visible = true
				b2.modulate = Color8(88, 88, 226)
			else:
				b2.modulate = Color.WHITE
				b2.visible = r % 2 == 1
		_clearRewards()
		_addRewards()

	func getRank() -> int:
		return _rankInfo.rank if _rankInfo else -1

	func _clearRewards() -> void:
		for g in _gifts:
			if is_instance_valid(g):
				g.queue_free()
		_gifts = []

	## the rank's gifts at the right (58 apart)
	func _addRewards() -> void:
		var bgr: Control = ui("_imgBgr")
		var bx := bgr.size.x * 0.9
		var y := bgr.size.y * (1.0 - 0.38)
		for i in _rankInfo.rewards.size():
			var r: Dictionary = _rankInfo.rewards[i]
			var g := GiftSmall.new(0.7)
			bgr.add_child(g)
			g.setInfo(r["itemId"], r["itemAmount"])
			g.position = Vector2(bx - i * 58, y) + g.convertPosOffset()
			_gifts.append(g)

	func popup() -> void:
		pivot_offset = Vector2.ZERO
		var t := create_tween()
		t.tween_property(self, "scale", Vector2.ONE * 1.2, 0.25)
		t.tween_property(self, "scale", Vector2.ONE * 0.9, 0.15)
		t.tween_property(self, "scale", Vector2.ONE, 0.1)


## a player's card (tap a row): avatar, name, id / level (searched), gold, message / add friend
class UserDetail extends BaseNode:
	var id := -111
	var info: RankingNewModule.Player = null
	var isMe := false
	var avatar: Avatar = null

	func _init() -> void:
		super()
		syncAllChild(Res.new_ranking_user_detail_ccs)
		name = "userDetails"
		(ui("_imgPanel") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
		RankingNewViews._setText(ui("_labelMess"), Localization.text("txt_send_message"))
		RankingNewViews._setText(ui("_labelAddFriend"), Localization.text("txt_add_friend"))
		(ui("_btnAddFriend") as BaseButton).pressed.connect(_onBtnAddFriendClicked)
		(ui("_btnMess") as BaseButton).pressed.connect(func(): FriendModule.getInstance().showGuiSendMessage(id))
		_initAvatar("")

	func _initAvatar(border: String) -> void:
		var url := avatar.getUrl() if avatar and is_instance_valid(avatar) else ""
		if avatar and is_instance_valid(avatar):
			avatar.queue_free()
		var holder: Control = ui("_imgAvatar")
		avatar = Avatar.create(url, Avatar.AVATAR_TYPE_SQUARE, border)
		holder.add_child(avatar)
		avatar.position = holder.size * holder.scale * 0.5
		avatar.adaptWithSize(holder.size.x * holder.scale.x, holder.size.y * holder.scale.y)

	func _onBtnAddFriendClicked() -> void:
		FriendModule.getInstance().sendAddFriendRequest(id)
		RankingNewModule.getInstance().addFriend(id)
		(ui("_btnAddFriend") as BaseButton).disabled = true

	func setInfo(p: RankingNewModule.Player) -> void:
		info = p
		avatar.updateAvatar(AvatarModule.getInstance().checkAndSendAvatarReq(p.userID))
		var n := p.userName
		RankingNewViews._setText(ui("_labelName"), n.substr(0, 15) + "..." if n.length() > 15 else n)
		RankingNewViews._setText(ui("_labelGold"), MeowUtils.formatNumber(p.gold, 15, true))
		var me := LobbyModule.getInstance().getMyUserInfo()
		isMe = int(me.get("userId", 0)) == p.userID
		(ui("_btnMess") as BaseButton).disabled = isMe
		(ui("_btnAddFriend") as BaseButton).disabled = isMe
		if isMe:
			RankingNewViews._setText(ui("_labelId"), Localization.text("txt_id") + ": " + str(p.userID))
			RankingNewViews._setText(ui("_labelLevel"), "Lv: " + str(me.get("level", 0)))
		else:
			RankingNewViews._setText(ui("_labelId"), Localization.text("txt_id") + ":  ...")
			RankingNewViews._setText(ui("_labelLevel"), "Lv: ...")

	func setId(uid: int, lv: int, hudId: int, isFriend: bool) -> void:
		id = uid
		RankingNewViews._setText(ui("_labelId"), Localization.text("txt_id") + ": " + str(uid))
		RankingNewViews._setText(ui("_labelLevel"), "Lv: " + str(lv))
		if hudId > 0 and ItemsManager.getInstance().getItemConfig(hudId):
			_initAvatar(Avatar.getMinigameAvatarFrame(hudId))  # hud.getMinigameAvatarFrame()
		if not isMe:
			(ui("_btnAddFriend") as BaseButton).disabled = isFriend or RankingNewModule.getInstance().getFriendInfo(uid) != null

	func getId() -> int:
		return id

	func show_() -> void:
		visible = true
		modulate.a = 0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.15)

	## RootPopup._closeOnTouch (EventUtils.onTouched(this, true, close)): a touch outside the panel (it swallows its own)
	## closes the card and is swallowed (no row / button under it)
	var _closing := false

	func _input(event: InputEvent) -> void:
		if not visible or _closing:
			return
		var isPress: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) 			or GameUtils.isRealTouch(event)
		if not isPress:
			return
		var panel: Control = ui("_imgPanel")
		if panel.get_global_rect().has_point(panel.get_canvas_transform().affine_inverse() * event.position):
			return
		get_viewport().set_input_as_handled()
		if not event.pressed:
			hide_()

	func hide_() -> void:
		_closing = true
		var t := create_tween()
		t.tween_property(self, "modulate:a", 0.0, 0.15)
		t.tween_callback(func():
			visible = false
			_closing = false)


## before the first table: how to play, play now (join a room), the guide
class WelcomePopup extends PopupBehavior:
	func _init() -> void:
		super()
		syncAllChild(Res.new_ranking_welcome_ccs)
		_initPopup(200)
		(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
		(ui("_btnPlay") as BaseButton).pressed.connect(func():
			var lobby := StreakRewardPopup._lobbyLayer()
			if lobby and lobby.has_method(&"_onBtnPlayClicked"):
				lobby._onBtnPlayClicked())
		(ui("_btnInfo") as BaseButton).pressed.connect(TutorialLayer.showLayer)
		RankingNewViews._setText(ui("_txtPlay"), Localization.text("LOGIN_PLAY_NOW"))
		RankingNewViews._setText(ui("_labelTip"), Localization.text("txt_ranking_tip"))
		Utility.reloadImageTexture(ui("_imgTitle"), "XepHang.png")

	func _ready() -> void:
		super()
		if RankingNewModule.getInstance().hasReward():
			RankingNewModule.getInstance().getNetwork().sendRankingRewardRequest()


## the guide: 3 steps + the update time, popping one after the other; any tap closes
class TutorialLayer extends PopupBehavior:
	var _stepNodes: Array = []

	static func showLayer() -> void:
		var parent := PopupManager.getParentForPopup()
		if parent == null or parent.get_node_or_null("RankingNewTutorialLayer"):
			return
		var l := TutorialLayer.new()
		PopupManager.showLayer(l, "RankingNewTutorialLayer", parent)
		l.z_index = RankingNewViews.Z_ORDER_TOP

	func _init() -> void:
		super()
		syncAllChild(Res.new_ranking_tutorial_ccs)
		_initPopup(225)
		RankingNewViews._setText(ui("_labelClose"), Localization.text("txt_ok").to_upper())
		RankingNewViews._setText(ui("_labelTitle"), Localization.text("txt_guide").to_upper())
		RankingNewViews._setText(ui("_labelStep1"), "1. " + Localization.text("TXT_CATCH_FISH_GET_SCORE"))
		RankingNewViews._setText(ui("_labelStep2"), "2. " + Localization.text("TXT_COMPARE_SCORE"))
		RankingNewViews._setText(ui("_labelStep3"), "3. " + Localization.text("TXT_GET_REWARD_WHEN_TIMEOUT"))
		RankingNewViews._setText(ui("_labelUpdateTime"), StrUtils.formatStr(Localization.text("TXT_RANKING_UPDATE_TIME"), [10]))
		_stepNodes = ["_nodeStep1", "_imgArrow1", "_nodeStep2", "_imgArrow2", "_nodeStep3", "_imgUpdateTime"].map(func(n): return ui(n))
		for n in _stepNodes:
			n.scale = Vector2.ZERO

	func _onShowDone() -> void:
		super()
		for i in _stepNodes.size():
			var n: Control = _stepNodes[i]
			n.pivot_offset = n.size * 0.5
			var t := n.create_tween()
			t.tween_interval(i * 0.4)
			t.tween_property(n, "scale", Vector2.ONE, 0.2)


## the gifts of a rank (3 per row, 120 apart) on a popup at y% (Cocos, from the bottom)
static func _layoutGifts(popup: Control, gifts: Array, yPercent: float, yTwoRows: float, scale2: float) -> Array:
	var out := []
	var n := gifts.size()
	var numCol := mini(n, 3)
	var numRow := ceili(n / 3.0)
	var bx := popup.size.x * 0.5 - numCol * 0.5 * 120 + 60
	var by := popup.size.y * yPercent + numRow * 60 - 60
	var s := 1.0
	if numRow >= 2:
		s = scale2
		by = popup.size.y * yTwoRows
	for i in n:
		var g := Gift.new(s)
		popup.add_child(g)
		g.setInfo(gifts[i]["itemId"], gifts[i]["itemAmount"])
		g.position = Vector2(bx + 120 * (i % 3), popup.size.y - (by - floori(i / 3.0) * 120))
		out.append(g)
	return out


## a table ended (rank 4+): the rank, the group, the gifts
class CongratPopup extends PopupBehavior:
	var _rewards: Array = []

	static func showPopup(gifts: Array, rank: int, channel: int, cb: Callable) -> void:
		var parent := PopupManager.getParentForPopup()
		if parent == null or parent.get_node_or_null("RankingNewPopupCongratulation"):
			return
		var p := CongratPopup.new()
		PopupManager.showLayer(p, "RankingNewPopupCongratulation", parent)
		p.z_index = RankingNewViews.Z_ORDER_TOP
		p.setInfo(gifts, rank, channel)
		p.setHideCallback(cb)

	func _init() -> void:
		super()
		syncAllChild(Res.new_ranking_popup_congrat_ccs)
		_initPopup(200)
		(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
		RankingNewViews._setText(ui("_labelReward"), Localization.text("TXT_LUCKY_STAR_REWARD"))
		Utility.reloadImageTexture(ui("_imgTitle"), "rankingChucMung.png")

	func setInfo(gifts: Array, rank: int, channel: int) -> void:
		if gifts.is_empty():
			return
		_rewards = RankingNewViews._layoutGifts(ui("_imgPopup"), gifts, 0.35, 0.37, 0.9)
		RankingNewViews._setText(ui("_labelContent"), Localization.text("TXT_RANKING_CONGRATS_CONTENT").replace("@rank@", str(rank + 1)) \
			.replace("@channel@", RankingNewModule.getInstance().getGroupName(channel)))

	func getRewards() -> Array:
		return _rewards


## a table ended in the top 3: the trophy (Top_1..3), the gifts
class CongratTopPopup extends PopupBehavior:
	var _rewards: Array = []

	static func showPopup(gifts: Array, rank: int, cb: Callable) -> void:
		var parent := PopupManager.getParentForPopup()
		if parent == null or parent.get_node_or_null("RankingNewPopupCongratulation"):
			return
		var p := CongratTopPopup.new()
		PopupManager.showLayer(p, "RankingNewPopupCongratulation", parent)
		p.z_index = RankingNewViews.Z_ORDER_TOP
		p.setInfo(gifts, rank)
		p.setHideCallback(cb)

	func _init() -> void:
		super()
		syncAllChild(Res.new_ranking_popup_congrat_top_ccs)
		_initPopup(200)
		(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
		RankingNewViews._setText(ui("_labelShare"), Localization.text("text_share"))
		RankingNewViews._setText(ui("_labelReward"), Localization.text("TXT_LUCKY_STAR_REWARD"))
		ui("_btnShare").visible = false  # TODO(GĐ4): ShareImageModule

	func setInfo(gifts: Array, rank: int) -> void:
		if gifts.is_empty():
			return
		_rewards = RankingNewViews._layoutGifts(ui("_imgPopup"), gifts, 0.43, 0.43, 1.0)
		Utility.reloadImageTexture(ui("_imgRank"), "Top_%d.png" % (rank + 1) if rank >= 0 and rank <= 2 else "Top_1.png")

	func getRewards() -> Array:
		return _rewards


## the last hours of a table (top 20): the mascot reminds of the x2 exp item; any tap closes
class MascotLayer extends PopupBehavior:
	func _init() -> void:
		super()
		syncAllChild(Res.new_ranking_mascot_ccs)
		_initPopup(200)
		RankingNewViews._setText(ui("labelOk"), Localization.text("txt_ok").to_upper())
		RankingNewViews._setText(ui("labelHint"), Localization.text("TXT_RANKING_CALLOUT"))
		var note := "<font color=#1A1A1A>%s</font> <img src=#icon_exp_x2.png scale=0.4> <font color=#1A1A1A>%s</font>" % [
			Localization.text("TXT_RANKING_HINT_1"), Localization.text("TXT_RANKING_HINT_2")]
		var t = ui("textNote")
		if t is Label:
			t = HtmlText.createFromText(t, true)
		if t != null and t.has_method(&"setString"):
			t.setString(note)
		var btn = ui("btnClose")
		if btn is BaseButton:
			(btn as BaseButton).pressed.connect(_onBtnCloseClicked)

	func _onShowDone() -> void:
		super()
		var m: Control = ui("imageMascot")
		var frames := ["TiencaHocSinh_01.png", "TiencaHocSinh_02.png"]
		var state := {"i": 0}
		var timer := Timer.new()
		timer.wait_time = 0.35
		timer.autostart = true
		timer.timeout.connect(func():
			state["i"] = (state["i"] + 1) % 2
			Utility.reloadImageTexture(m, frames[state["i"]]))
		add_child(timer)
		var y0 := m.position.y
		var t := m.create_tween().set_loops()
		t.tween_property(m, "position:y", y0 - 15, 1.0)
		t.tween_property(m, "position:y", y0, 1.0)
