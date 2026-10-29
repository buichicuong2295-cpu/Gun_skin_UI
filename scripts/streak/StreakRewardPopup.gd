## StreakRewardPopup — ported from src/game/streak/ui/StreakRewardPopup.js (layout Ccs.StreakRewardPopup, items
## StreakRewardItemWidget as RewardItemWidget, ItemWidgetBehavior). The rewards of the claimed streak milestones
## (grid of 4 per row) + "top N% with D days"; on hide the items fly to the lobby's currency icons, else to the
## streak popup's inventory image, else to the claim button.
## StreakRewardPopup.create().setRewards(rewards, topPercent, streak) (StreakManager.onStreakClaimMilestoneResponse).
class_name StreakRewardPopup
extends PopupBehavior

var _rewardWidgets: Array = []  # RewardItemWidget


static func create() -> StreakRewardPopup:
	return StreakRewardPopup.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.StreakRewardPopup)
	StreakDailyRewardPopup.setFrame(ui("_imgPopup"), "streak/popup.png")
	_initPopup()
	_initEvents()


func _initEvents() -> void:
	GameUtils.initPressableWidget(ui("_layoutClaim"), _close)


func getRewardWidgets() -> Array:
	return _rewardWidgets


## the items fly to their destination (GameUtils.animCollectItemWidgets)
func _onHide() -> void:
	super()
	var streakPopup = StreakManager.getInstance().getView()
	var fallback: CanvasItem = ui("_layoutClaim")
	if streakPopup and streakPopup.hasUi("_imgInventory"):
		fallback = streakPopup.ui("_imgInventory")
	var lobby := _lobbyLayer()
	var fxParent := _collectParent()
	var delay := 0.0
	for i in _rewardWidgets.size():
		var w: RewardItemWidget = _rewardWidgets[i]
		if not is_instance_valid(w):
			continue
		var desNode: CanvasItem = _lobbyItemDesNode(lobby, w.getItemId()) if lobby else null
		if desNode == null:
			desNode = fallback
		delay = i * 0.2
		GameUtils.collectItem(w.getItemId(), w.getAmount(), GameUtils.getWorldPosition(w), desNode, fxParent, delay)
		# ActionUtils.scaleFadeOut(item, 0.1, delay)
		var t := w.create_tween()
		t.tween_interval(delay)
		t.tween_property(w, "scale", Vector2.ZERO, 0.1)
		t.parallel().tween_property(w, "modulate:a", 0.0, 0.1)


## the running scene draws the icons last; here the screen is under the popups (z_index POPUP_ZORDER): a full-screen
## holder above them (the icons flew under the streak popup), freed once the icons and the "+N" are done
func _collectParent() -> Node:
	return collectFxHolder(_rewardWidgets.size() * 0.2 + 4.0)


## collectFxHolder(lifetime): the holder over the popups for collect icons, freed after lifetime s (StreakPopup's
## VIP daily gifts too)
static func collectFxHolder(lifetime: float) -> Node:
	var screen := PopupManager.getParentForPopup()
	if not is_instance_valid(screen):
		return null
	var holder := Control.new()
	holder.name = "StreakCollectFx"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.z_index = PopupManager.POPUP_ZORDER + 1
	holder.size = GameUtils.getWinSize(screen)
	screen.add_child(holder)
	screen.get_tree().create_timer(lifetime).timeout.connect(holder.queue_free)
	return holder


static func _lobbyLayer() -> LobbyLayer:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return null
	if tree.current_scene is LobbyLayer:
		return tree.current_scene
	return _findLobby(tree.current_scene)


static func _findLobby(n: Node) -> LobbyLayer:
	for c in n.get_children():
		if c is LobbyLayer:
			return c
	return null


## MenuLayer._getItemDesNode: gold / gems / shells go to their currency icon
static func _lobbyItemDesNode(lobby: LobbyLayer, itemId: int) -> CanvasItem:
	var key := ""
	match itemId:
		ItemConstants.ITEM_ID.GOLD:
			key = "_imgIconGold"
		ItemConstants.ITEM_ID.GEM:
			key = "_imgIconDiamond"
		ItemConstants.ITEM_ID.MEDAL:
			key = "_imgIconShell"
		_:
			key = "_btnInventory"
	return lobby.ui(key) as CanvasItem if lobby.hasUi(key) else null


## rewards: RewardItemData
func setRewards(rewards: Array, topPercent: int, streak: int) -> void:
	setTopPercent(topPercent, streak)
	var node: Control = ui("_nodeRewards")
	_rewardWidgets = []
	for r in rewards:
		var w := RewardItemWidget.new()
		node.add_child(w)
		w.setData(r)
		_rewardWidgets.append(w)
	PersonalRecordUtils.layoutGrid(_rewardWidgets, Vector2.ZERO, 120, 120, 4)


func setTopPercent(topPercent: int, streak: int) -> void:
	var txt = ui("_txtTop")
	txt.visible = topPercent > 0
	if topPercent <= 0:
		return
	# HtmlTextBuilder.color("#DEFF01").outline("#AB3005", 3)
	var fmt := "<font color=#DEFF01 outline=#AB3005,3>%s</font>"
	var s := Localization.text("txt_streak_congrat_complete") \
		.replace("{percent}", fmt % (str(topPercent) + "%")).replace("{days}", fmt % str(streak))
	if txt.has_method(&"setString"):
		txt.setString(s)
	elif txt is Label:
		CustomRichText.createFromText(txt as Label).setString(s)


## StreakRewardItemWidget (ItemWidgetBehavior, container 100 x 100): icon fitted + amount; origin = centre
class RewardItemWidget extends BaseNode:
	const CONTAINER := 100.0
	var _itemData: RewardItemData = null

	func _init() -> void:
		super()
		syncAllChild(Ccs.StreakRewardItemWidget)
		name = "StreakRewardItemWidget"

	func setData(r: RewardItemData) -> void:
		_itemData = r
		var icon: Control = ui("_imgIcon")
		Utility.reloadImageTexture(icon, ItemUtils.getItemImage(r.getID()))
		icon.pivot_offset = icon.size * 0.5
		icon.scale = Vector2.ONE
		EventUiUtils.fitMin(icon, CONTAINER, CONTAINER)
		(ui("_txtAmount") as Label).text = GameUtils.formatTextAmountItem(r.getID(), r.getAmount())

	func getItemId() -> int:
		return _itemData.getID() if _itemData else 0

	func getAmount() -> float:
		return _itemData.getAmount() if _itemData else 0.0
