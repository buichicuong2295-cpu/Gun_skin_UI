## GuiShopBase — ported from src/game/shop/ui/GuiShopBase.js (layout Res.GShopBase) + GuiTabButton.js (inner class
## TabButton, layout Res.GTabButton). VN market.
## The shop screen (over the current screen): title (gold / gems shop), my gold and gems (tap the other one = that
## shop), one GuiShopTab per pay channel in the content area, the channel tabs at the bottom (ZLP last, its
## sale tag), exit at the bottom-left, the VietQR guide button on the VietQR tab.
## TODO(GĐ4): VipIconFeature (VIP payment bonus) next to the title.
class_name GuiShopBase
extends BaseNode

const CHANNEL := ShopConstant.CHANNEL
const SHOP_TYPE := ShopConstant.SHOP_TYPE
const NODE_NAME := "GuiShopBase"

var shopType := 0
var listTabs: Array = []  # GuiShopTab
var listTabButtons: Array = []  # TabButton
var tabButtonsNode: Control = null
var _btnExit: TextureButton = null
var btnGuide: TextureButton = null
var _channel := 0
var _callback := Callable()
var _tabsInfo: Array = []
var _minPrice: float = 0


static func create(type: int, tabsInfo: Array) -> GuiShopBase:
	var s := GuiShopBase.new()
	s._build(type, tabsInfo)
	return s


func _build(type: int, tabsInfo: Array) -> void:
	name = NODE_NAME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP  # the shop takes every touch
	syncAllChild(Res.GShopBase)
	_rootNode.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ui("imageBackground") as TextureRect
	bg.texture = load(Res.background_shop) as Texture2D
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	# Utility.scaleBgrToFull: the image is stretched to the screen (the awning stays at the top on tablets)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	shopType = type if type != 0 else ShopModuleData.getInstance().getShopType()
	_tabsInfo = tabsInfo
	(ui("btnGold") as BaseButton).pressed.connect(onBtnGoldClicked)
	(ui("btnDiamond") as BaseButton).pressed.connect(onBtnDiamondClicked)
	ui("btnHelp").visible = false
	(ui("btnHelp") as BaseButton).pressed.connect(onShowHelp)  # the channel mission guide
	initState()
	localize()
	ui("imageLine").visible = false


## the tabs and the channel buttons are placed from the laid-out screen (in the tree)
func _ready() -> void:
	initTabs(shopType, _tabsInfo)
	initTabButtons(_tabsInfo)
	_addBtnExit()
	if OS.is_debug_build() and GC.SERVER_ID == GC.SERVER_SANDBOX:
		_add_skin_collection_button()
	addBtnGuide()
	OfferNetworkManager.getInstance().addDelegate(self)
	EventBus.addListenerToNode(self, CustomEvent.ON_BUY_VIP, func(_v = null): pass)


func _add_skin_collection_button() -> void:
	var button := Button.new()
	button.text = "Trang phục"
	button.icon = load("res://scenes/event/skin_puzzle_demo/icon_skin.png")
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 31)
	button.add_theme_font_size_override("font_size", 20)
	_rootNode.add_child(button)
	button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	button.offset_left = -166.0
	button.offset_right = -14.0
	button.offset_top = 92.0
	button.offset_bottom = 139.0
	button.pressed.connect(func():
		load("res://scenes/event/skin_puzzle_demo/lobby_icon.gd").open_collection_shop())


func _exit_tree() -> void:
	OfferNetworkManager.getInstance().removeDelegate(self)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		onBtnBackClicked()


## the tab content area (image_TabContent): under the title down to the channel buttons
func _tabRect() -> Rect2:
	var c: Control = ui("imageTabContent")
	var title: Control = ui("imageTitle")
	var buttons: Control = ui("imagePannelChannelButtons")
	var top := title.position.y + title.size.y + 10
	var bottom := buttons.position.y - 10
	return Rect2(c.position.x, top, c.size.x, bottom - top)


func initTabs(type: int, tabsInfo: Array) -> void:
	if type == 0:
		type = ShopModuleData.getInstance().getShopType()
	listTabs = []
	var bg: Control = ui("imageBackground")
	var r := _tabRect()
	for info in tabsInfo:
		if ShopConstant.checkNoOfferShopType(type) and ShopConstant.checkAndFilterPacks(info.listPacks, type).is_empty():
			continue
		var tab := GuiShopTab.create(type, r.size, info)
		tab.setMinPrice(_minPrice)
		tab.position = r.position
		tab.visible = false
		bg.add_child(tab)
		listTabs.append(tab)
	ShopModuleData.getInstance().setShopType(type)


## the channel buttons side by side (ZLP last), scaled to fit the width
func initTabButtons(tabsInfo: Array) -> void:
	listTabButtons = []
	if tabButtonsNode:
		tabButtonsNode.queue_free()
	tabButtonsNode = Control.new()
	tabButtonsNode.name = "tabButtons"
	tabButtonsNode.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rootNode.add_child(tabButtonsNode)
	var infos := tabsInfo.duplicate()
	for i in infos.size():
		if infos[i].channel == CHANNEL.ZLP:
			var z = infos[i]
			infos.remove_at(i)
			infos.append(z)
			break
	infos = infos.filter(func(info):
		return not (ShopConstant.checkNoOfferShopType(shopType) and ShopConstant.checkAndFilterPacks(info.listPacks, shopType).is_empty()))
	var n := infos.size()
	var x := 0.0
	var total := 0.0
	for i in n:
		var info = infos[i]
		var b := TabButton.create(ShopConstant.getChannelNameKey(info.channel), info.channel, shopType)
		b.onActive = activeChannel
		tabButtonsNode.add_child(b)
		listTabButtons.append(b)
		var w := b.getWidth()
		x += w * 0.5 if i == 0 else listTabButtons[i - 1].getWidth() * 0.5 + w * 0.5
		x -= (n - i - 1)
		b.position = Vector2(x, 0)
		total += w
		b.setType(TabButton.TYPE_FIRST_TAB if i == 0 else (TabButton.TYPE_LAST_TAB if i == n - 1 else TabButton.TYPE_NORMAL))
		if info.channel == CHANNEL.ZLP:
			b.addPromotion()
	var win: Vector2 = size if size.x > 0 else Vector2(640, 1136)
	var s := 1.0
	if total > win.x * 0.95:
		s = win.x * 0.95 / total
	tabButtonsNode.scale = Vector2.ONE * s
	var panel: Control = ui("imagePannelChannelButtons")
	tabButtonsNode.position = Vector2(win.x * 0.5 - total * s * 0.5, panel.position.y + panel.size.y * 0.5)
	if n == 1 and listTabButtons.size() > 0:
		listTabButtons[0].visible = false
		activeChannel(infos[0].channel)


## the exit button at the bottom-left (the tabs shift right when there are many)
func _addBtnExit() -> void:
	_btnExit = TextureButton.new()
	_btnExit.name = "_btnBackShop"
	_btnExit.texture_normal = ResMgr.getFrame("btn_exit_blue.png")
	if _btnExit.texture_normal:
		_btnExit.size = _btnExit.texture_normal.get_size()
	_btnExit.scale = Vector2.ONE * 0.9
	_btnExit.pivot_offset = Vector2(0, _btnExit.size.y * 0.5)
	_btnExit.pressed.connect(onBtnBackClicked)
	var shift := 0.0
	if listTabButtons.size() >= 4:
		shift = 40
		if listTabButtons.size() == 5:
			tabButtonsNode.scale = Vector2.ONE * 0.92
			shift = 70
		elif listTabButtons.size() >= 6:
			tabButtonsNode.scale = Vector2.ONE * 0.775
			shift = 70
	tabButtonsNode.position.x += shift
	_rootNode.add_child(_btnExit)
	_btnExit.position = Vector2(10, tabButtonsNode.position.y - _btnExit.size.y * 0.5)


func initState() -> void:
	ui("labelHint").visible = false
	ui("labelTitle").visible = false
	ui("imageTitle").visible = true


func localize() -> void:
	(ui("labelTitle") as Label).text = Localization.text(ShopConstant.getTitleKey(shopType))
	var title: TextureRect = ui("imageTitle")
	Utility.reloadImageTexture(title, ShopConstant.getTitleImage(shopType))
	if title.texture:
		var h := title.texture.get_size().y
		if h > 140:
			title.scale = Vector2.ONE * (140.0 / h)
	for l in [ui("labelGold"), ui("labelDiamond")]:
		Utility._settings(l as Label).font = Utility.getNumberFont()


func showGui() -> void:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return
	if get_parent():
		get_parent().remove_child(self)
	parent.add_child(self)
	modulate.a = 0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.4)


func hideGui() -> void:
	if get_parent():
		queue_free()


func onBtnBackClicked() -> void:
	if _callback.is_valid():
		_callback.call()
	ShopModule.getInstance().closeShop()


func onBtnGoldClicked() -> void:
	if shopType != SHOP_TYPE.SHOP_GOLD:
		onBtnBackClicked()
		ShopModule.getInstance().openShop(SHOP_TYPE.SHOP_GOLD)


func onBtnDiamondClicked() -> void:
	if shopType != SHOP_TYPE.SHOP_DIAMOND:
		onBtnBackClicked()
		ShopModule.getInstance().openShop(SHOP_TYPE.SHOP_DIAMOND)


func hideAllTabs() -> void:
	for t in listTabs:
		t.visible = false


func getTabByChannel(channel: int) -> GuiShopTab:
	for t in listTabs:
		if t.channel == channel:
			return t
	return null


func getTabButtonByChannel(channel: int) -> TabButton:
	for b in listTabButtons:
		if b.channel == channel:
			return b
	return null


func isActivingChannelVietQr() -> bool:
	return _channel == CHANNEL.BANK_TRANSFER


func activeChannel(channel: int = -1) -> void:
	if channel <= 0 or getTabByChannel(channel) == null:
		channel = listTabs[0].channel if listTabs.size() > 0 else CHANNEL.IAP_GOOGLE
	_channel = channel
	ui("btnHelp").visible = ChannelMissionConstants.hasHelp(channel)
	if btnGuide:
		btnGuide.visible = isActivingChannelVietQr()
	hideAllTabs()
	var tab := getTabByChannel(channel)
	if tab:
		tab.show_()
	for b in listTabButtons:
		b.deactive()
	var btn := getTabButtonByChannel(channel)
	if btn:
		btn.active()


## the payment guide of the active channel (channelMission)
func onShowHelp() -> void:
	ChannelMissionModule.getInstance().showMissionHelpPopup(_channel, false)


func getActiveChannel() -> int:
	return _channel


func setUserGold(value: float) -> void:
	if OS.is_debug_build() and GC.SERVER_ID == GC.SERVER_SANDBOX:
		value = load("res://scenes/event/skin_puzzle_demo/progress.gd").sandbox_gold(value)
	(ui("labelGold") as Label).text = MeowUtils.formatNumber(value, 9, true)


func setUserDiamond(value: float) -> void:
	(ui("labelDiamond") as Label).text = MeowUtils.formatNumber(value, 9, true)


## the VietQR guide ("?" where the help button is)
func addBtnGuide() -> void:
	var help: Control = ui("btnHelp")
	btnGuide = TextureButton.new()
	btnGuide.texture_normal = ResMgr.getFrame("icon_guide.png")
	if btnGuide.texture_normal:
		btnGuide.size = btnGuide.texture_normal.get_size()
	btnGuide.pivot_offset = btnGuide.size * 0.5
	btnGuide.scale = Vector2.ONE * 1.5
	btnGuide.visible = false
	help.get_parent().add_child(btnGuide)
	btnGuide.position = help.position + help.size * 0.5 - btnGuide.size * 0.5
	btnGuide.pressed.connect(func():
		if isActivingChannelVietQr():
			VietQrGuidePopup.showPopup())


func resetBonus() -> void:
	for t in listTabs:
		t.resetBonus()


func onOfferInfoResponse(_r = null) -> void:
	for t in listTabs:
		t.syncDataOffer()


func refreshZLPPromotion() -> void:
	for t in listTabs:
		t.refreshZLPPromotion()


func setCallback(cb: Callable) -> void:
	_callback = cb


func scrollToPrice(price: float) -> void:
	if price <= 0:
		return
	for t in listTabs:
		if t.visible:
			t.scrollToPackPrice(price)


## setMinPrice(price): the tabs only show the packs >= price
func setMinPrice(price: float) -> void:
	_minPrice = price
	for t in listTabs:
		t.setMinPrice(price)


func getListTabs() -> Array:
	return listTabs


## GuiTabButton (layout Res.GTabButton): a channel tab (half capsule at the ends), white title when active
class TabButton extends BaseNode:
	const TYPE_NORMAL := 0
	const TYPE_FIRST_TAB := 1
	const TYPE_LAST_TAB := 2
	const COLOR_ACTIVE := Color8(255, 255, 255)
	const COLOR_NORMAL := Color8(145, 154, 158)

	var channel := 0
	var shopType := 0
	var onActive := Callable()

	static func create(titleKey: String, ch: int, type: int) -> TabButton:
		var b := TabButton.new()
		b.syncAllChild(Res.GTabButton)
		b.channel = ch
		b.shopType = type
		b.name = "_tabChannel" + str(ch)
		b.setTitle(titleKey)
		b.ui("imageSelected").visible = false
		(b.ui("btnTab") as BaseButton).pressed.connect(func():
			if b.onActive.is_valid():
				b.onActive.call(b.channel))
		return b

	func setTitle(titleKey: String) -> void:
		var l := ui("labelTitle") as Label
		var ls := Utility._settings(l)
		ls.font = Utility.getDefaultFont()
		ls.font_size = 22
		l.text = Localization.text(titleKey)
		TextUtils.fitTextWidth(l, (ui("btnTab") as Control).size.x - 10)

	func setType(t: int) -> void:
		var btn := ui("btnTab") as Control
		var sel := ui("imageSelected") as Control
		var file := "ui_tab_square.png" if t == TYPE_NORMAL else "ui_tab_half_capsule.png"
		UIUtils.loadButtonTextures(btn, file, file, file)
		Utility.reloadImageTexture(sel, file.replace(".png", "_selected.png"))
		if t == TYPE_LAST_TAB:
			btn.pivot_offset = btn.size * 0.5
			btn.scale.x = -absf(btn.scale.x)
			sel.pivot_offset = sel.size * 0.5
			sel.scale.x = -absf(sel.scale.x)

	func getWidth() -> float:
		var btn := ui("btnTab") as Control
		return btn.size.x * absf(btn.scale.x) - 2

	func active() -> void:
		ui("imageSelected").visible = true
		Utility._settings(ui("labelTitle") as Label).font_color = COLOR_ACTIVE

	func deactive() -> void:
		ui("imageSelected").visible = false
		Utility._settings(ui("labelTitle") as Label).font_color = COLOR_NORMAL

	## the ZLP sale tag (first pay 90% / repay 50%), level 50+ or reborn
	func addPromotion() -> void:
		if ShopConstant.checkNoOfferShopType(shopType):
			return
		var me := LobbyModule.getInstance().getMyUserInfo()
		if int(me.get("level", 0)) < 50 and int(me.get("levelReborn", 0)) < 1:
			return
		var sm := ShopModule.getInstance()
		var file := ""
		if sm.getZLPPromoFirstPay().size() > 0 and SystemModule.isOn("USE_EVENT_ZALOPAY_1ST"):
			file = "zlp_sale_90.png"
		elif sm.getZLPPromoRePay().size() > 0 and SystemModule.isOn("USE_EVENT_ZALOPAY_RE"):
			file = "zlp_sale_50.png"
		else:
			return
		var img := TextureRect.new()
		img.name = "promotionTag"
		img.texture = ResMgr.getFrame(file)
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if img.texture:
			img.size = img.texture.get_size()
		img.pivot_offset = img.size * 0.5
		img.scale = Vector2.ONE * 0.4
		add_child(img)
		var btn := ui("btnTab") as Control
		img.position = Vector2(0, -btn.size.y * 0.7) - img.size * 0.5
