## MemberShipCardPanel — ported from src/game/member-ship/view/MemberShipCardPanel.js (layout Ccs.MemberShipCardPanel)
## The leveling popup's card line: every available card (MemberShipCard) CARD_DX apart on a progress line, clipped to
## 3 cards around the chosen one; choose / next / back slide the line (0.25 s) and call the change-card callback.
## Zero-size node, origin = the panel centre (container 450 x 270).
class_name MemberShipCardPanel
extends BaseNode

const CARD_DX := 150.0

var _cards: Array = []  # MemberShipCard
var _currentCardId := -1
var _changeCardCallback := Callable()
var _synced := false


static func create() -> MemberShipCardPanel:
	return MemberShipCardPanel.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.MemberShipCardPanel)
	name = "MemberShipCardPanel"


func _ready() -> void:
	if not _synced:
		_synced = true
		_syncData()


func _syncData() -> void:
	# the cards are by rank: the line follows that order, not the member ids
	var cards := MemberShipData.getInstance().getInfos()
	var currentId := MemberShipData.getInstance().getCurrentMemberId()
	var nodeCard := ui("_nodeCard") as Control
	for i in cards.size():
		var info: MemberShipCardInfo = cards[i]
		if info == null or not info.isAvailable():
			continue
		var cardId: int = info.getMemberId()
		var card := MemberShipCard.create()
		nodeCard.add_child(card)
		card.deactive()
		card.setCardInfo(cardId, i + 1)
		card.setTouchedCallback(chooseCard)
		if cardId == MemberShipConstants.MEMBER_ID.NOT_AVAILABLE:
			card.disable()
		elif cardId == currentId:
			card.active()
			_currentCardId = currentId
		_cards.append(card)
	if cards.is_empty():
		return
	var width := CARD_DX * 2
	UIUtils.setCocosWidth(ui("_imgProgressBg"), width + 80)
	# meow.utils.layoutGrid(cards, (0, 5), CARD_DX, 0, n, 1) in _nodeCard (zero size)
	var xFirst := -(_cards.size() - 1) * CARD_DX * 0.5
	for i in _cards.size():
		_cards[i].position = Vector2(xFirst + CARD_DX * i, -5)
	moveToCurrentCard(0)


func getCards() -> Array:
	return _cards


func getCurrentCardId() -> int:
	return _currentCardId


## the move of _nodeCard that centres the chosen card (the first / last one stay one step inside)
func getPanelCardX() -> float:
	var x := 0.0
	var cardIndex := -1
	for i in _cards.size():
		var card: MemberShipCard = _cards[i]
		if card and card.getCardId() == _currentCardId:
			x = card.position.x
			cardIndex = i
	var bg := ui("_imgProgressBg") as Control
	var nodeCard := ui("_nodeCard") as Control
	var centerX := bg.size.x * 0.5
	var dx := -x + (centerX - nodeCard.position.x)
	if cardIndex == 0:
		dx -= CARD_DX
	elif cardIndex == _cards.size() - 1:
		dx += CARD_DX
	return dx


func moveToCurrentCard(time: float) -> void:
	var dx := getPanelCardX()
	var nodeCard := ui("_nodeCard") as Control
	if nodeCard.has_meta(&"move_tween"):
		var old = nodeCard.get_meta(&"move_tween")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
	var target := nodeCard.position.x + dx
	if time <= 0:
		nodeCard.position.x = target
	else:
		var t := nodeCard.create_tween()
		t.tween_property(nodeCard, "position:x", target, time)
		nodeCard.set_meta(&"move_tween", t)
	if _changeCardCallback.is_valid():
		_changeCardCallback.call(_currentCardId)


func chooseCard(cardId: int) -> void:
	if cardId == _currentCardId:
		return
	_currentCardId = cardId
	moveToCurrentCard(0.25)
	for card in _cards:
		if card and card.getCardId() != cardId:
			card.checkAndActionDeactive()


func _activateCard(cardId: int) -> void:
	for card in _cards:
		if card and card.getCardId() == cardId and not card.isActiving():
			card.actionActive()


## the rank right above / below by rank (not member id + 1)
func moveNext() -> void:
	var nextId := MemberShipData.getInstance().getNextMemberId(_currentCardId)
	if nextId != MemberShipConstants.MEMBER_ID.NOT_AVAILABLE:
		chooseCard(nextId)
		_activateCard(_currentCardId)


func moveBack() -> void:
	var previousId := MemberShipData.getInstance().getPreviousMemberId(_currentCardId)
	if previousId != MemberShipConstants.MEMBER_ID.NOT_AVAILABLE:
		chooseCard(previousId)
		_activateCard(_currentCardId)


func setChangeCardCallBack(cb: Callable) -> void:
	_changeCardCallback = cb


## the touch area (JS getContentSize: the container)
func getContainer() -> Control:
	return ui("_pnlContainer") as Control
