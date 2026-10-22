## HotNewsSlot — ported from src/game/mail/view/HotNewsSlot.js (layout Res.InboxHotNews, 495×150)
## A hot news row of the inbox: title / description / time + OK button, or a banner picture ("<BANNER/>" title,
## description = picture URL). OK / banner tap: mark read, NEWS_ENTER, open the external link.
## TODO(GĐ6): fanpage / Facebook / Youtube / H5 app deep links and the in-app WebView; all open the system browser now.
class_name HotNewsSlot
extends BaseNode

const MAX_CHARACTER_TITLE := 40
const MAX_CHARACTER_DESCRIPTION := 100
const BANNER_SIZE := Vector2(490, 140)

var data: NewsObject = null
var banner: AsyncSprite = null


func _init() -> void:
	super()
	syncAllChild(Res.InboxHotNews)
	custom_minimum_size = size
	ui("imageReddot").visible = false
	if GC.MARKET == LangsConfig.CONFIG[LangsConfig.MM]:  # gc.ismm()
		Utility._settings(ui("labelTitle")).font_size = 22
	elif GC.MARKET == LangsConfig.CONFIG[LangsConfig.TH]:  # gc.isth()
		Utility._settings(ui("labelDescription")).font_size = 20
	Utility.setOutline(ui("labelTitle"), Color8(47, 47, 47), 2)


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("btnOk"):
		onBtnOKClicked()


## setInfo(newsObject, idx)
func setInfo(newsObject: NewsObject, idx: int) -> void:
	data = newsObject
	ui("imageDark").visible = idx % 2 == 0
	var imageBgr: Control = ui("imageBgr")
	var bannerBgr: Control = ui("imageBannerBgr")
	if newsObject.getType() == NewsObject.TYPE.BANNER:
		for n in ["imageDark", "labelTitle", "labelDescription", "labelTime", "btnOk"]:
			ui(n).visible = false
		banner = AsyncSprite.create(BANNER_SIZE, onFinishLoad)
		imageBgr.add_child(banner)
		banner.updatePath(newsObject.description)
		# centre at (w * 0.5, h * 0.51), Cocos y up
		banner.position = Vector2(imageBgr.size.x * 0.5, imageBgr.size.y * (1 - 0.51)) - BANNER_SIZE * 0.5
		imageBgr.move_child(bannerBgr, -1)  # imageBannerBgr.setLocalZOrder(1)
		bannerBgr.mouse_filter = Control.MOUSE_FILTER_PASS  # touch enabled, not swallowed (the list still drags)
		bannerBgr.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				onBtnOKClicked())
		ui("imageBannerReddot").visible = data.hasRedDot()
	else:
		bannerBgr.visible = false
		var labelTitle: Label = ui("labelTitle")
		labelTitle.text = newsObject.title
		MeowUtils.formatName(labelTitle, labelTitle.size.x, MAX_CHARACTER_TITLE)
		var labelDescription: Label = ui("labelDescription")
		labelDescription.text = MeowUtils.sortenString(newsObject.description, MAX_CHARACTER_DESCRIPTION)
		# shrink the font until the wrapped text fits the label height
		TextUtils.adjustFontSizeWithArea(labelDescription, labelDescription.size)
		(ui("labelTime") as Label).text = MailObject.formatTimeAgo(newsObject.startTime, true)
		ui("imageReddot").visible = data.hasRedDot()


func onBtnOKClicked() -> void:
	if data == null:
		return
	ui("imageReddot").visible = false
	data.read()
	MailModule.getInstance().refreshRedDotMenu()
	MailModule.getInstance().sendNewsEnterRequest(data.getId())
	var externalLink := data.externalLink
	# a plain banner picture without a link: nothing more opens (the events list opens from EventNewsBanner)
	if externalLink == "":
		return
	if externalLink.begins_with("browser:"):
		externalLink = externalLink.substr(8)
	elif externalLink.begins_with("fanpage:"):
		externalLink = externalLink.substr(8)
	OS.shell_open(externalLink)


func onFinishLoad(result: bool) -> void:
	if not result:
		push_warning("[HOTNEWS] LOAD BANNER FAILED " + (data.description if data else ""))
