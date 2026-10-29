## GuiBCBetTable — ported from src/game/mini-game/menu/baucua/ui/GuiBCBetTable.js (layout Res.GBCBetTable)
## The table with the 6 animal cards (3 x 2 grid), "Đặt đế" / "Khui nhà" text effects, dark highlight layer behind
## the winning cards. Node = Cocos widget (zero size, origin = Cocos position = table centre).
class_name GuiBCBetTable
extends BaseNode

const Z_TABLE := 1
const Z_CARDS := 2
const Z_TEXT_EFFECT := 333
const Z_HIGHLIGHT_LAYER := 4
const N_CARDS := 6
const TEXT_EFFECT_FIRST_POSX := -142.0
const TEXT_EFFECT_FIRST_OPACITY := 0.0

var listCards: Array = []
var highLightLayer: ColorRect = null


func _init() -> void:
	super()
	syncAllChild(Res.GBCBetTable)
	# JS this.width is the cc.Layer size = the window: text effects are limited to 90 % of it
	_reloadLimited(ui("imageDatDe"), "txt_dat_de_vn.png", BaseNode.DESIGN_SIZE.x * 0.9)
	_reloadLimited(ui("imageKhuiNha"), "txt_khui_nha_vn.png", BaseNode.DESIGN_SIZE.x * 0.9)
	addBetButtons()
	resetZOrders()


## Utility.reloadImageTexture(img, frame, PLIST, SIZE.WIDTH, maxWidth)
static func _reloadLimited(img: Control, frame: String, maxWidth: float) -> void:
	Utility.reloadImageTexture(img, frame)
	if img.size.x > maxWidth:
		img.scale = Vector2.ONE * (maxWidth / img.size.x)


## Cocos local z orders as sibling orders (CCZOrder), not z_index: z_index adds up from BCScene.Z_HIGHLIGHT and sorts
## over the whole screen, so the dark layer (6 + 4) covered the result animals of guiBCResultEffect (7 + 3)
func resetZOrders() -> void:
	CCZOrder.setLocalZOrder(ui("imageTable"), Z_TABLE)
	for c in listCards:
		CCZOrder.setLocalZOrder(c, Z_CARDS)
	CCZOrder.setLocalZOrder(ui("imageDatDe"), Z_TEXT_EFFECT)
	CCZOrder.setLocalZOrder(ui("imageKhuiNha"), Z_TEXT_EFFECT)
	if highLightLayer:
		CCZOrder.setLocalZOrder(highLightLayer, Z_HIGHLIGHT_LAYER)


func addBetButtons() -> void:
	listCards = []
	var table: Control = ui("imageTable")
	for i in N_CARDS:
		var card := GuiBCBetCard.create(i)
		table.add_child(card)
		listCards.append(card)
	layoutBtns()


func resetBetButtons() -> void:
	layoutBtns()
	for c in listCards:
		if is_instance_valid(c):
			c.resetBetButtonPosition()


## meow.utils.layoutGrid(cards, (w / 2, h / 2), 135, 140, 3)
func layoutBtns() -> void:
	var table: Control = ui("imageTable")
	var center := table.size * 0.5
	var rows := ceili(listCards.size() / 3.0)
	var yFirst := center.y + (rows - 1) / 2.0 * 140
	for r in rows:
		var n := mini(listCards.size() - r * 3, 3)
		var xFirst := center.x - 0.5 * (n - 1) * 135
		for i in n:
			var c: Control = listCards[r * 3 + i]
			c.position = Vector2(xFirst + 135 * i, table.size.y - (yFirst - r * 140))


## full-window dark layer inside the table (under the cards that won)
func addHighLightLayer() -> void:
	var table: Control = ui("imageTable")
	highLightLayer = ColorRect.new()
	highLightLayer.color = Color(0, 0, 0, 150.0 / 255)
	highLightLayer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.add_child(highLightLayer)
	var win := GameUtils.getWinSize(self)
	highLightLayer.size = win
	highLightLayer.global_position = Vector2.ZERO
	highLightLayer.visible = false
	CCZOrder.setLocalZOrder(highLightLayer, Z_HIGHLIGHT_LAYER)


## card origins in Cocos world space
func getListBetBtnPositions() -> Array:
	var out := []
	for c in listCards:
		out.append(GameUtils.getWorldPosition(c))
	return out


func updateFlagCanBet(canBet: bool) -> void:
	for c in listCards:
		if c:
			c.setCanBet(canBet)


func showHighlightResults(listResults: Array) -> void:
	if not highLightLayer:
		return
	highLightLayer.visible = true
	highLightLayer.modulate.a = 0
	highLightLayer.create_tween().tween_property(highLightLayer, "modulate:a", 1.0, 0.5)  # fadeTo 150 of a 150-alpha layer
	for r in listResults:
		if r >= 0 and r < listCards.size():
			CCZOrder.setLocalZOrder(listCards[r], Z_HIGHLIGHT_LAYER + 1)


func hideHighlightResults() -> void:
	if highLightLayer:
		var t := highLightLayer.create_tween()
		t.tween_property(highLightLayer, "modulate:a", 0.0, 0.5)
		t.tween_callback(func(): highLightLayer.visible = false)
	for c in listCards:
		CCZOrder.setLocalZOrder(c, Z_CARDS)


## the text slides in from the left (anchor x = 1), squashes, waits, slides out to x = 1028, fading
func _textEffect(img: Control, onDone: Callable, extraDelay: float) -> void:
	var table: Control = ui("imageTable")
	Sound.playSoundEffect(SoundEffects.bc_dat_de)
	img.pivot_offset = Vector2(img.size.x, img.size.y * 0.5)  # anchor (1, 0.5)
	var sx := img.scale.x
	var sy := img.scale.y
	var cocosX := table.size.x * 0.5 + img.size.x * 0.5 * sx
	var toX := cocosX - img.pivot_offset.x
	img.position.x = TEXT_EFFECT_FIRST_POSX - img.pivot_offset.x
	img.modulate.a = TEXT_EFFECT_FIRST_OPACITY
	img.visible = true
	var m := img.create_tween()
	m.tween_property(img, "position:x", toX, 6.0 / 30)
	m.tween_interval(25.0 / 30)
	m.tween_property(img, "position:x", 1028 - img.pivot_offset.x, 5.0 / 30)
	var s := img.create_tween()
	s.tween_property(img, "scale", Vector2(0.2 * sx, sy), 6.0 / 30)
	s.tween_property(img, "scale", Vector2(1.2 * sx, sy), 3.0 / 30)
	s.tween_property(img, "scale", Vector2(0.8 * sx, sy), 3.0 / 30)
	s.tween_property(img, "scale", Vector2(sx, sy), 2.0 / 30)
	var f := img.create_tween()
	f.tween_property(img, "modulate:a", 1.0, 5.0 / 30)
	f.tween_interval(25.0 / 30)
	f.tween_property(img, "modulate:a", 0.0, 5.0 / 30)
	f.tween_interval(1.0 / 30 + extraDelay)  # spawn lasts 36 frames (move), fade 35
	f.tween_callback(func():
		img.position.x = TEXT_EFFECT_FIRST_POSX - img.pivot_offset.x
		img.modulate.a = TEXT_EFFECT_FIRST_OPACITY
		img.visible = false
		onDone.call())


func doActionDatDe() -> void:
	_textEffect(ui("imageDatDe"), func(): BCModule.getInstance().onActionDatDeDone(), 0.0)


func doActionKhuiNha() -> void:
	_textEffect(ui("imageKhuiNha"), func(): BCModule.getInstance().onActionKhuiNhaDone(), 0.1)


## cards jump one after another (0.13 s apart); the last one turns betting on
func doActionBetButtonsNhun() -> void:
	var dt := 0.13
	var delay := 0.0
	for i in listCards.size():
		if i == listCards.size() - 1:
			listCards[i].doActionNhun(delay, func(): BCModule.getInstance().updateFlagCanBet(true))
		else:
			listCards[i].doActionNhun(delay)
			delay += dt


func doActionBetButtonsTakeResults(result: int, resultType: int, isLastCard: bool) -> void:
	if result >= 0 and result < listCards.size():
		listCards[result].doActionTakeResult(resultType, isLastCard)


func doActionUserBet(spawnPosition: Vector2, choose: int, amount: float, totalBetAmount: float) -> void:
	if choose >= 0 and choose < listCards.size():
		listCards[choose].doActionUserBet(spawnPosition, amount, totalBetAmount)


func doActionPlayerBet(playerId: int, spawnPosition: Vector2, choose: int, amount: float, totalBetAmount: float) -> void:
	if choose >= 0 and choose < listCards.size():
		listCards[choose].doActionPlayerBet(playerId, spawnPosition, amount, totalBetAmount)


func doActionClearLoseDiamonds(listResults: Array, listUserBets: Array) -> void:
	if listResults.size() != 3:
		return
	for c in listCards:
		if not c:
			continue
		var t: int = c.getType()
		if not listResults.has(t):
			c.runActionDiamondsDisappear()
			c.runActionHideNumberFrame()
		elif listUserBets[t] > 0:
			c.showWinLights()


func doActionUpdateDiamonds(listResults: Array, listUserBets: Array) -> void:
	if listResults.size() != 3:
		return
	var time := 0.0
	var hasUpdateAction := false
	for c in listCards:
		if not c:
			continue
		var t: int = c.getType()
		var bet: float = listUserBets[t]
		if listResults.has(t) and bet > 0:
			var combo := listResults.count(t)
			time = 0.5
			c.doActionUpdateNumDiamonds(bet, bet + combo * bet, time)
			hasUpdateAction = true
		else:
			c.runActionHideNumberFrame()
	var d := create_tween()
	d.tween_interval(time * 1.1)
	d.tween_callback(func(): BCModule.getInstance().onActionUpdateDiamondsOnTableDone(hasUpdateAction))


func resetBetTable() -> void:
	resetBetButtons()
	for c in listCards:
		if c:
			c.clearDiamonds()
			c.resetBet()


func userResetBet() -> void:
	for c in listCards:
		if c:
			c.userResetBet()


func doActionPlayersTakeWinDiamonds(time: float) -> void:
	for c in listCards:
		if c:
			c.doActionPlayersTakeWinDiamonds(time)


## world position (Cocos) next to card 2, for the tutorial callout
func getTutorialPosition() -> Vector2:
	var p := GameUtils.getWorldPosition(listCards[2])
	return Vector2(p.x - 10, p.y - 25)
