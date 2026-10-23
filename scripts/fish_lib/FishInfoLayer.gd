## FishInfoLayer — src/game/fish-lib/view/FishInfoLayer.js (layout Ccs.FishInfoLayer): a fish's picture (its swimming
## spine / frames for the bosses), name and description; "Catch" joins the map the fish lives in (or shows that the
## map is locked). Opened by the info button of a FishCell, one at a time ("popup_fish_info").
## The jackpot skins (dragon / lion / turtle) show their idle spine. The festival fish carries the Event16 token /
## event names and prize.
class_name FishInfoLayer
extends PopupBehavior

const POPUP_NAME := "popup_fish_info"
const SHADOW_DY := 4.5
const SHADOW_PADDING := 140.0
const INFO_PADDING := 10.0
const T := RoomConstants.FishType
## the review fish: [scale, rotation, dy] (createFishSpine / addFishSpine / createFishFrames)
## the jackpot skins: their JackpotSpine spine, Cocos dy of the jackpot node (addFishSpine)
const JACKPOT_REVIEW := {T.JACKPOT_DRAGON: [JackpotInfo.SKIN.DRAGON, -50.0], T.JACKPOT_LION: [JackpotInfo.SKIN.LION, 0.0],
	T.JACKPOT_TURTLE: [JackpotInfo.SKIN.TURTLE, 0.0]}
const REVIEW := {
	T.THUNDER_CAT: [1.5, 180, 0], T.FESTIVAL_FISH: [1.7, 0, 0], T.PIRANHA: [1.5, -30, 0], T.WHEEL_BOSS: [1.5, 0, 0],
	T.OCTOPUS_MERMAID: [1.5, 0, 0], T.GOLDEN_CARP: [1.5, 0, 0], T.ELECTRIC_EEL: [1.0, 0, -100],
	T.KING_DRAGON: [0.55, 0, 20], T.DRAGON_MERMAID: [1.0, 0, 50], T.METAL_DRAGON: [0.6, 0, 0], T.WOOD_DRAGON: [0.6, 0, 0],
	T.WATER_DRAGON: [0.6, 0, 0], T.FIRE_DRAGON: [0.6, 0, 0], T.EARTH_DRAGON: [0.6, 0, 0], T.PEGASUS_WHITE: [1.0, 0, -70],
	T.PEGASUS_SKY: [1.0, 0, -70], T.PEGASUS_DIVINE: [1.0, 0, -70], T.FISH_TIENCAVANG: [1.2, 0, 0],
	T.MERMAID_UNICORN: [1.0, 0, 0], T.MEGALOT: [1.0, 0, 50], T.LION: [1.5, 180, 0]}

var _fishID := -1
var _htmlTextInfo: HtmlText = null
var _review: Node2D = null


## FishCell._onBtnInfoClicked: the one popup of the running screen, refilled
static func showForFish(fishConfig: FishConfigData) -> FishInfoLayer:
	var parent := PopupManager.getParentForPopup()
	if parent == null or fishConfig == null:
		return null
	var popup := parent.get_node_or_null(POPUP_NAME) as FishInfoLayer
	if popup == null:
		popup = FishInfoLayer.new()
		popup.name = POPUP_NAME
		parent.add_child(popup)
	else:
		parent.move_child(popup, -1)
	popup._setData(fishConfig)
	popup.show_popup()
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.FishInfoLayer)
	_initPopup()
	(ui("_btnCatch") as BaseButton).pressed.connect(_onBtnCatchClicked)
	(ui("_imgPanel") as Control).mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched(_imgPanel)
	_htmlTextInfo = HtmlText.createFromText(ui("_txtInfo"))
	(ui("_txtCatch") as Label).text = Localization.text("TXT_CATCH_FISH").replace("%s", "").strip_edges()
	var panel = ui("_imgPanel")
	if panel is NinePatchRect:
		(panel as NinePatchRect).texture = load(Res.popup_10)


## "Catch": the map of the fish (the trial one too), else its lock popup; no map -> no button
func _onBtnCatchClicked() -> void:
	var module := MapSagaModule.getInstance()
	var map := module.getSuitableMap(_fishID)
	if map == null:
		ui("_btnCatch").visible = false
		return
	if map.isUnlocked() or map.getMapId() == module.getTrialMapId():
		map.checkAndSendJoinRoomRequest()
	else:
		module.showLockPopup(map.getMapId())


func _setData(fishConfig: FishConfigData) -> void:
	if fishConfig == null:
		return
	_fishID = fishConfig.getID()
	var fishName := Localization.text(fishConfig.getNameKey())
	var info := customTextInfo(Localization.text(fishConfig.getInfo()).replace("fish_name@", fishName))
	var txtName: Label = ui("_txtName")
	txtName.text = fishName
	TextUtils.fitTextWidth(txtName, 450)
	Utility.reloadImageTexture(ui("_imgBoss"), fishConfig.getAvatar())
	_htmlTextInfo.setDefaultFontColor(Color("#F6D366"))
	_htmlTextInfo.setDefaultOutline(Color("#000000"), 2)
	_htmlTextInfo.setString(info)
	var desc: Control = ui("_panelDescription")
	var shadow: Control = ui("_imgPanelShadow")
	var h := maxf(_htmlTextInfo.getRealContentSize().y + INFO_PADDING, 150)
	UIUtils.setCocosHeight(desc, h)
	UIUtils.setCocosHeight(shadow, h + SHADOW_PADDING)
	UIUtils.setCocosY(_htmlTextInfo, h / 2)
	UIUtils.setCocosY(shadow, h / 2 + SHADOW_DY)
	_adjustImgBoss()


## the numbers some descriptions carry
func customTextInfo(info: String) -> String:
	match _fishID:
		T.FESTIVAL_FISH:
			# the event's token / name; the prize sent by the server, 0: the fish_config value ("x80") (0618d4cc0c)
			var e16Config := Event16Manager.getInstance().getConfig()
			var prize: float = Event16Data.getInstance().getFestivalMermaidPrize()
			var prizeStr := ""
			if prize > 0:
				prizeStr = MeowUtils.formatNumber(prize, 6, true)
			else:
				var cfg := FishConfigManager.getInstance().getConfigByID(_fishID)
				prizeStr = str(cfg.getValue() if cfg else "").trim_prefix("x")
			info = info.replace("{item}", e16Config.getEventTokenName()).replace("{eventName}", e16Config.getEventName()) 				.replace("{prize}", prizeStr)
		T.METAL_DRAGON, T.WOOD_DRAGON, T.WATER_DRAGON, T.FIRE_DRAGON, T.EARTH_DRAGON:
			var cfg := FishConfigManager.getInstance().getConfigByID(_fishID)
			info = info.replace("@num@", str(cfg.getValue() if cfg else ""))
		T.PEGASUS_WHITE:
			info = info.replace("@num@", "100").replace("@num1@", "15%")
		T.PEGASUS_SKY:
			info = info.replace("@num@", "400").replace("@num1@", "25%")
		T.PEGASUS_DIVINE:
			info = info.replace("@num@", "800").replace("@num1@", "30%")
	return info


## the picture's place and scale per fish; the bosses swim instead (their spine / frames, the picture hidden)
func _adjustImgBoss() -> void:
	var img: Control = ui("_imgBoss")
	var panel: Control = ui("_imgPanel")
	img.visible = true
	img.pivot_offset = img.size * 0.5
	img.scale = Vector2.ONE
	for c in img.get_children():
		c.queue_free()
	var px := 0.5
	var py := 0.57
	match _fishID:
		T.FISH_CATHANTAI:
			py = 0.565
			img.scale = Vector2.ONE * 2
		T.FISH_COC:
			img.scale = Vector2.ONE * 2
			var aura := TextureRect.new()
			aura.texture = ResMgr.getFrame("aura_00000.png")
			aura.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if aura.texture:
				aura.size = aura.texture.get_size()
				aura.position = img.size * 0.5 - aura.size * 0.5
			aura.show_behind_parent = true
			img.add_child(aura)
			py = 0.54
		T.FISH_FOX:
			px = 0.55
			py = 0.54
			img.scale = Vector2.ONE * 1.8
		T.FISH_GA:
			px = 0.55
			py = 0.6
			img.scale = Vector2.ONE * 2
		T.JACKPOT:
			py = 0.54
			img.scale = Vector2.ONE * 1.7
		T.DRAGON:
			py = 0.55
			img.scale = Vector2.ONE * 1.5
	UIUtils.setCocosPosition(img, Vector2(panel.size.x * px, panel.size.y * py))
	_addReviewFish(img)


func _addReviewFish(img: Control) -> void:
	if is_instance_valid(_review):
		_review.queue_free()
	_review = null
	if JACKPOT_REVIEW.has(_fishID):
		_addReviewJackpot(img)
		return
	if not REVIEW.has(_fishID):
		return
	var fish: Fish
	match _fishID:
		T.LION: fish = Lion.new()
		T.THUNDER_CAT: fish = ThunderCat.new()
		T.MEGALOT: fish = Megalot.new()
		_: fish = Fish.new()
	fish.name = "_reviewFish"
	var panel: Control = ui("_imgPanel")
	panel.add_child(fish)
	fish.setUpForReview(_fishID)
	if fish.spineSkin == null and fish._animFrames.size() <= 1 and not fish is Megalot:
		fish.queue_free()  # no swimming picture captured: keep the avatar
		return
	var r: Array = REVIEW[_fishID]
	fish.scale = Vector2.ONE * float(r[0])
	fish.rotation_degrees = r[1]
	fish.position = img.position + img.pivot_offset + Vector2(0, -float(r[2]))  # Cocos dy (y up)
	img.visible = false
	_review = fish


## JackpotDragon / Lion / Turtle in the panel: the idle spine where the jackpot node puts it (JackpotSpine._adjust)
func _addReviewJackpot(img: Control) -> void:
	var r: Array = JACKPOT_REVIEW[_fishID]
	var cfg: Dictionary = JackpotSpine.CONFIG[r[0]]
	var spine := SpineUtils.createFromAtlas(cfg["spine"])
	if spine == null:
		return
	spine.name = "_reviewJackpot"
	spine.get_animation_state().set_animation("idle", true, 0)
	spine.scale = Vector2.ONE * float(cfg["scale"])
	(ui("_imgPanel") as Control).add_child(spine)
	spine.position = img.position + img.pivot_offset + Vector2(0, -float(cfg["spineY"]) - float(r[1]))  # Cocos y up
	_review = spine
	img.visible = false
