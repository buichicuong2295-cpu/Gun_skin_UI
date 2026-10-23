## Event35Data — ported from src/game/event/event35/data/Event35Info.js (+ Event35Constants.js, Event35ThemeUtils.js,
## data/Event35BuffInfo.js, Event35ChestInfo.js, Event35MilestoneInfo.js as inner classes; Event35PedestalInfo is
## Event35ChestInfo). Forest treasure tower: torches (token) climb a tower of milestones, each milestone has 1..3
## pedestals (chests); the jump lands on one of them (server side), a buff pedestal boosts the next milestone's gifts.
## Free torches come from the bullets shot in the room (TokenFreeInfo, daily cap).
class_name Event35Data
extends RootEventData

# ──────────────────────── Event35Constants ────────────────────────

const EVENT_CONTENT_HYDRATED := "Event35ContentHydrated"
const EVENT_STATE_CHANGED := "Event35StateChanged"
const EVENT_UPDATE_TOKEN := "Event35UpdateToken"
const EVENT_JUMP_REQUESTED := "Event35JumpRequested"
const EVENT_JUMP_RESOLVED := "Event35JumpResolved"
const EVENT_BUFF_GRANTED := "Event35BuffGranted"
const EVENT_BUFF_CONSUMED := "Event35BuffConsumed"
const EVENT_CYCLE_RESET := "Event35CycleReset"
const EVENT_REQUEST_FAILED := "Event35RequestFailed"
## progress of the bullets to the next free torch changed (the client adds each shot)
const EVENT_FREE_TOKEN_PROGRESS := "Event35FreeTokenProgress"

const MILESTONE_TYPE := {Guaranteed = 1, Regular = 2, Buff = 3, Final = 4}
const CHEST_VARIANT := {Guaranteed = "guaranteed", Normal = "normal", Divine = "divine", Buff = "buff"}
## ica.proto.event35.PedestalType
const PEDESTAL_TYPE := {None = 0, Normal = 1, Divine = 2, Special = 3}
const BUFF_TYPE := {None = 0, GoldBonus25 = 1, GoldBonus50 = 2, GoldBonus100 = 3}
const STATE := {BLOCKED = 1, READY = 2, REQUESTING = 3, REVEALING = 4, RESOLVED = 5}
const THEME := {ForestTreasure = 0}
## local key (per user): the torches seen on the popup last time
const LAST_SEEN_TOKEN_KEY := "event35_last_seen_token_"
## Event35Constants.GuideShownKey: the guide was shown on the first entry (+ userId + endTime: again each round)
const GUIDE_SHOWN_KEY := "openE35"
const DAILY_FREE_CAP := 10
const BULLET_PER_TOKEN := 600
const VND_PER_TOKEN := 500


## a 1-pedestal milestone -> Guaranteed (red), NORMAL -> brown, DIVINE -> gold, SPECIAL -> Buff (blue)
static func variantFromPedestalType(pedestalType: int, count: int) -> String:
	if count == 1:
		return CHEST_VARIANT.Guaranteed
	match pedestalType:
		PEDESTAL_TYPE.Divine: return CHEST_VARIANT.Divine
		PEDESTAL_TYPE.Special: return CHEST_VARIANT.Buff
	return CHEST_VARIANT.Normal


## the server sends the buff as a percent (25 / 50 / 100)
static func buffTypeFromPercent(percent: float) -> int:
	match int(percent):
		25: return BUFF_TYPE.GoldBonus25
		50: return BUFF_TYPE.GoldBonus50
		100: return BUFF_TYPE.GoldBonus100
	return BUFF_TYPE.GoldBonus25 if percent > 0 else BUFF_TYPE.None


## percent -> multiplier text: 25 -> "1.25", 50 -> "1.5", 100 -> "2"
static func buffMultiplierText(percent: float) -> String:
	var s := "%.2f" % (1 + percent / 100.0)
	while s.contains(".") and (s.ends_with("0") or s.ends_with(".")):
		s = s.substr(0, s.length() - 1)
	return s


# ──────────────────────── Event35ThemeUtils ────────────────────────

static func getIcon() -> String:
	return "e35_icon_torch.png" if ResMgr.getTexture("e35_icon_torch.png") else "event27_icon_0.png"

static func getEventNameKey() -> String: return "TXT_EVENT35_0"
static func getTokenIcon() -> String: return "e35_icon_torch.png"
static func getTokenNameKey() -> String: return "txt_event35_token_name_0"


static func getChestClosed(variant: String) -> String:
	match variant:
		CHEST_VARIANT.Guaranteed: return "e35_item_chest_red.png"
		CHEST_VARIANT.Divine: return "e35_item_chest_green.png"
		CHEST_VARIANT.Buff: return "e35_item_chest_blue.png"
	return "e35_item_chest_brown.png"


static func getChestOpened(variant: String) -> String:
	return getChestClosed(variant).replace(".png", "_open.png")


# ──────────────────────── Event35Info ────────────────────────

var _milestones: Array = []  # MilestoneInfo[]
var _currentMilestoneId := 0
var _activeBuff: BuffInfo = null
var _curAccGold := 0.0
var _goldPerToken := float(BULLET_PER_TOKEN)
var _currentTokenFree := 0
var _maxTokenFree := DAILY_FREE_CAP
var _theme := 0


func _init() -> void:
	clearLogin()


func clearLogin() -> void:
	super()
	_milestones = []
	_currentMilestoneId = 0
	_activeBuff = null
	_curAccGold = 0
	_goldPerToken = BULLET_PER_TOKEN
	_currentTokenFree = 0
	_maxTokenFree = DAILY_FREE_CAP
	_theme = THEME.ForestTreasure


## ica.proto.event35.ContentInfo {token, milestones, tokenFree {daily, max, bullet, accBullet}}
func hydrateContentInfo(content: Dictionary) -> bool:
	if content.is_empty():
		return false
	var tokenFree: Dictionary = content.get("tokenFree", {})
	setMilestones(MilestoneInfo.createArrayFromProtobuf(content.get("milestones", [])))
	_curAccGold = float(tokenFree.get("accBullet", 0))
	_goldPerToken = float(tokenFree.get("bullet", BULLET_PER_TOKEN))
	if _goldPerToken == 0:
		_goldPerToken = BULLET_PER_TOKEN
	_currentTokenFree = int(tokenFree.get("daily", 0))
	_maxTokenFree = int(tokenFree.get("max", DAILY_FREE_CAP))
	setToken(float(content.get("token", 0)))
	reconcileProgression()
	EventBus.dispatchCustomEvent(EVENT_CONTENT_HYDRATED, self)
	return true


## the first unresolved milestone is the current one (READY with enough torches), the others BLOCKED
func reconcileProgression() -> void:
	var firstUnresolved: MilestoneInfo = null
	for milestone in _milestones:
		if not milestone or milestone.isResolved():
			continue
		if not firstUnresolved:
			firstUnresolved = milestone
		if not milestone.isRequesting() and not milestone.isRevealing():
			milestone.setState(STATE.BLOCKED)
	if not firstUnresolved:
		_currentMilestoneId = 0
		return
	_currentMilestoneId = firstUnresolved.getID()
	if not firstUnresolved.isRequesting() and not firstUnresolved.isRevealing():
		firstUnresolved.setState(STATE.READY if firstUnresolved.getAccumulateToken() <= _token else STATE.BLOCKED)


func setMilestones(value: Array) -> void: _milestones = value
func getMilestones() -> Array: return _milestones
func setCurrentMilestoneId(value: int) -> void: _currentMilestoneId = value
func getCurrentMilestoneId() -> int: return _currentMilestoneId
func setActiveBuff(value: BuffInfo) -> void: _activeBuff = value
func getActiveBuff() -> BuffInfo: return _activeBuff
func clearActiveBuff() -> void: _activeBuff = null
func getCurAccGold() -> float: return _curAccGold
func getGoldPerToken() -> float: return _goldPerToken
func setGoldPerToken(value: float) -> void: _goldPerToken = value
func setCurrentTokenFree(value: int) -> void: _currentTokenFree = value
func getCurrentTokenFree() -> int: return _currentTokenFree
func setMaxTokenFree(value: int) -> void: _maxTokenFree = value
func getMaxTokenFree() -> int: return _maxTokenFree
func isLimitTokenFree() -> bool: return _currentTokenFree >= _maxTokenFree
func hasTokenFreeToClaim() -> bool: return not isLimitTokenFree()
func setTheme(value: int) -> void: _theme = value
func getTheme() -> int: return _theme


func setCurAccGold(value: float) -> void:
	_curAccGold = value
	EventBus.dispatchCustomEvent(EVENT_FREE_TOKEN_PROGRESS, self)


## bullets for one free torch, always > 0
func getBulletPerToken() -> float:
	return _goldPerToken if _goldPerToken > 0 else float(BULLET_PER_TOKEN)


## 0..1 progress of the bullets to the next free torch (1 once today's cap is reached)
func getFreeTokenProgress() -> float:
	if isLimitTokenFree():
		return 1.0
	return clampf(_curAccGold / getBulletPerToken(), 0, 1)


## the client adds the shot bullets between two server pushes (capped at the next torch; the server grants it)
func addBullet(amount: float) -> void:
	if amount <= 0 or not isAvailable() or isLimitTokenFree():
		return
	var per := getBulletPerToken()
	var capped: float = min(_curAccGold + amount, per)
	if capped == _curAccGold:
		return
	setCurAccGold(capped)


func getMilestoneById(id: int) -> MilestoneInfo:
	for m in _milestones:
		if m and m.getID() == id:
			return m
	return null


func getCurrentMilestone() -> MilestoneInfo:
	return getMilestoneById(_currentMilestoneId)


## the milestone the progress bar heads to: the first one without enough torches (null: every one reached)
func getProgressMilestone(token: float = -1) -> MilestoneInfo:
	if token < 0:
		token = _token
	for m in _milestones:
		if m and m.getAccumulateToken() > token:
			return m
	return null


func getFinalMilestone() -> MilestoneInfo:
	return _milestones[_milestones.size() - 1] if not _milestones.is_empty() else null


func getMilestonesByType(type: int) -> Array:
	return _milestones.filter(func(m): return m and m.getType() == type)


func hasReddot() -> bool:
	var current := getCurrentMilestone()
	return current != null and current.canJump()


func isCompleted() -> bool:
	return not _milestones.is_empty() and getCurrentMilestone() == null


func hasItem(id: int = 0) -> bool:
	for m in _milestones:
		for chest in m.getChests():
			if chest.hasItem(id):
				return true
	return false


func setToken(value: float) -> void:
	super(value)
	if _milestones != null:
		reconcileProgression()
	EventBus.dispatchCustomEvent(EVENT_UPDATE_TOKEN, value)


## the pending part is recorded BEFORE setToken: the popup keeps the bar at the old torches until they fly in
func earnToken(amount: float) -> void:
	if amount <= 0:
		return
	Event35Manager.getInstance().claimTokenFromFreemode(amount)
	setToken(_token + amount)
	EventManager.getInstance().refreshEvent(EventConstant.EVENT_ID.EVENT_35)


# ──────────────────────── Event35BuffInfo ────────────────────────

class BuffInfo extends RefCounted:
	var _type := 0
	var _value := 0.0
	var _sourceMilestoneId := 0
	var _targetMilestoneId := 0

	func setType(v: int) -> void: _type = v
	func getType() -> int: return _type
	func setValue(v: float) -> void: _value = v
	func getValue() -> float: return _value
	func setSourceMilestoneId(v: int) -> void: _sourceMilestoneId = v
	func getSourceMilestoneId() -> int: return _sourceMilestoneId
	func setTargetMilestoneId(v: int) -> void: _targetMilestoneId = v
	func getTargetMilestoneId() -> int: return _targetMilestoneId

	## raw: {type, value, sourceMilestoneId, targetMilestoneId}
	static func createFromObject(raw) -> BuffInfo:
		if not raw or not raw.get("type", 0):
			return null
		var info := BuffInfo.new()
		info.setType(int(raw.get("type", 0)))
		info.setValue(float(raw.get("value", 0)))
		info.setSourceMilestoneId(int(raw.get("sourceMilestoneId", 0)))
		info.setTargetMilestoneId(int(raw.get("targetMilestoneId", raw.get("appliesToMilestoneId", 0))))
		return info


# ──────────────────────── Event35ChestInfo (Event35PedestalInfo) ────────────────────────

class ChestInfo extends RefCounted:
	var _index := 0
	var _variant := ""
	var _weight := 0.0
	var _gifts: Array = []  # ItemGiftData[]
	var _buffType := 0
	var _buffValue := 0.0
	var _pedestalType := 0

	func setIndex(v: int) -> void: _index = v
	func getIndex() -> int: return _index
	func setVariant(v: String) -> void: _variant = v if v != "" else Event35Data.CHEST_VARIANT.Normal
	func getVariant() -> String: return _variant
	func setPedestalType(v: int) -> void: _pedestalType = v
	func getPedestalType() -> int: return _pedestalType
	func setWeight(v: float) -> void: _weight = v
	func getWeight() -> float: return _weight
	func setGifts(v: Array) -> void: _gifts = v
	func getGifts() -> Array: return _gifts
	func getMainGift() -> ItemGiftData: return _gifts[0] if not _gifts.is_empty() else null
	func setBuffType(v: int) -> void: _buffType = v
	func getBuffType() -> int: return _buffType
	func setBuffValue(v: float) -> void: _buffValue = v
	func getBuffValue() -> float: return _buffValue
	func isBuff() -> bool: return _variant == Event35Data.CHEST_VARIANT.Buff

	func hasItem(itemId: int) -> bool:
		for g in _gifts:
			if g and g.getID() == itemId:
				return true
		return false

	## raw: ica.proto.common.DataGift {itemId, amount, days} or {id, amount}
	static func createGift(raw) -> ItemGiftData:
		if raw == null:
			return null
		if raw is ItemGiftData:
			return raw
		var gift := ItemGiftData.new()
		gift.setID(int(raw.get("itemId", raw.get("id", 0))))
		gift.setAmount(float(raw.get("amount", 0)))
		gift.setDays(int(raw.get("days", 0)))
		return gift

	static func createFromObject(raw: Dictionary, fallbackIndex: int) -> ChestInfo:
		var info := ChestInfo.new()
		info.setIndex(int(raw.get("index", fallbackIndex)))
		info.setVariant(str(raw.get("variant", "")))
		info.setWeight(float(raw.get("weight", 0)))
		info.setBuffType(int(raw.get("buffType", 0)))
		info.setBuffValue(float(raw.get("buffValue", 0)))
		info.setPedestalType(int(raw.get("pedestalType", 0)))
		var gifts := []
		for g in raw.get("gifts", []):
			var gift := createGift(g)
			if gift:
				gifts.append(gift)
		info.setGifts(gifts)
		return info


# ──────────────────────── Event35MilestoneInfo ────────────────────────

class MilestoneInfo extends RefCounted:
	var _id := 0
	var _accumulateToken := 0.0
	var _type := 0
	var _pedestals: Array = []  # ChestInfo[]
	var _state: int = Event35Data.STATE.BLOCKED
	var _landedChestIndex := -1
	var _resolvedRewards: Array = []  # ItemGiftData[]

	func setID(v: int) -> void: _id = v
	func getID() -> int: return _id
	func setAccumulateToken(v: float) -> void: _accumulateToken = v
	func getAccumulateToken() -> float: return _accumulateToken
	func setType(v: int) -> void: _type = v if v else Event35Data.MILESTONE_TYPE.Regular
	func getType() -> int: return _type
	func setPedestals(v: Array) -> void: _pedestals = v
	func getPedestals() -> Array: return _pedestals
	func setChests(v: Array) -> void: setPedestals(v)
	func getChests() -> Array: return _pedestals
	func setState(v: int) -> void: _state = v
	func getState() -> int: return _state
	func setLandedChestIndex(v: int) -> void: _landedChestIndex = v
	func getLandedChestIndex() -> int: return _landedChestIndex
	func getLandedPedestalIdx() -> int: return _landedChestIndex
	func setResolvedRewards(v: Array) -> void: _resolvedRewards = v
	func getResolvedRewards() -> Array: return _resolvedRewards

	func getLandedChest() -> ChestInfo:
		return _pedestals[_landedChestIndex] if _landedChestIndex >= 0 and _landedChestIndex < _pedestals.size() else null

	func isBlocked() -> bool: return _state == Event35Data.STATE.BLOCKED
	func canJump() -> bool: return _state == Event35Data.STATE.READY
	func isRequesting() -> bool: return _state == Event35Data.STATE.REQUESTING
	func isRevealing() -> bool: return _state == Event35Data.STATE.REVEALING
	func isResolved() -> bool: return _state == Event35Data.STATE.RESOLVED
	func isJumped() -> bool: return isResolved()
	func isClaimed() -> bool: return isResolved()
	func setClaimed(claimed: bool) -> void:
		setState(Event35Data.STATE.RESOLVED if claimed else Event35Data.STATE.BLOCKED)
	func isGuaranteed() -> bool: return _type == Event35Data.MILESTONE_TYPE.Guaranteed
	func isRegular() -> bool: return _type == Event35Data.MILESTONE_TYPE.Regular
	func isBuff() -> bool: return _type == Event35Data.MILESTONE_TYPE.Buff
	func isFinal() -> bool: return _type == Event35Data.MILESTONE_TYPE.Final

	## raw: ica.proto.event35.MilestoneInfo {id, accumulateToken, claimedType, pedestalInfos}
	static func createFromProtobuf(raw: Dictionary) -> MilestoneInfo:
		var info := MilestoneInfo.new()
		info.setID(int(raw.get("id", 0)))
		info.setAccumulateToken(float(raw.get("accumulateToken", 0)))
		var pedestals := _pedestalsFromProto(raw.get("pedestalInfos", []))
		info.setPedestals(pedestals)
		info.setType(_deriveType(info.getID(), pedestals))
		var claimedType := int(raw.get("claimedType", 0))
		info.setClaimed(claimedType != Event35Data.PEDESTAL_TYPE.None)
		if claimedType != Event35Data.PEDESTAL_TYPE.None:
			info.setLandedChestIndex(pedestalIndexOfType(pedestals, claimedType))
		return info

	## one PedestalInfo = one pedestal: its gifts + the buff percent for the next milestone
	static func _pedestalsFromProto(protoPedestals: Array) -> Array:
		var pedestals := []
		for p in protoPedestals.size():
			var pInfo: Dictionary = protoPedestals[p] if protoPedestals[p] else {}
			var buffValue := float(pInfo.get("buffGranted", 0))
			pedestals.append(ChestInfo.createFromObject({
				"index": p,
				"gifts": pInfo.get("gifts", []),
				"variant": Event35Data.variantFromPedestalType(int(pInfo.get("type", 0)), protoPedestals.size()),
				"pedestalType": int(pInfo.get("type", 0)),
				"buffType": Event35Data.buffTypeFromPercent(buffValue),
				"buffValue": buffValue,
			}, p))
		return pedestals

	## the proto has no type any more: the last id -> Final; a buff pedestal -> Buff; 1 pedestal -> Guaranteed
	static func _deriveType(id: int, pedestals: Array) -> int:
		if id == 1020 or id == 20:
			return Event35Data.MILESTONE_TYPE.Final
		for p in pedestals:
			if p and p.getBuffValue() > 0:
				return Event35Data.MILESTONE_TYPE.Buff
		return Event35Data.MILESTONE_TYPE.Guaranteed if pedestals.size() == 1 else Event35Data.MILESTONE_TYPE.Regular

	## the index of the pedestal of that PedestalType; fallback (type - 1) clamped
	static func pedestalIndexOfType(pedestals: Array, pedestalType: int) -> int:
		for i in pedestals.size():
			if pedestals[i] and pedestals[i].getPedestalType() == pedestalType:
				return i
		return maxi(0, mini(pedestals.size() - 1, pedestalType - 1))

	static func createArrayFromProtobuf(raw: Array) -> Array:
		var result := []
		for r in raw:
			result.append(createFromProtobuf(r if r else {}))
		return result
