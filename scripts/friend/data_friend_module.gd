## DataFriendModule — ported from src/game/friend/logic/DataFriendModule.js (+ DataFriendInfo.js, DataFriendRequest.js,
## DataFriendSearch.js as FriendInfo / FriendRequest / FriendSearch): my friends, friend requests to me, the searched
## user, and the friend limits (FRIEND_CONSTANTS).
class_name DataFriendModule
extends RefCounted

const SORT_BY_STREAK := -99  # questAction value: friends sorted by streak

static var _instance: DataFriendModule = null

var _listFriends: Array = []  # FriendInfo
var _listRequests: Array = []  # FriendRequest
var _listSearchedFriends: Array = []  # FriendSearch
var _facebookInviteCnt := -111
var _currentRewardRequests := -111
var _msgSuggestClearFriend := ""
var _maxFriends := -111
var _maxRequests := -111
var _maxFreeGoldCntPerFriend := -111
var _maxGiftCntPerFriend := -111
var _maxGiftCntPerDay := -111
var _maxFacebookInvite := -111
var _fbGoldPerUser := -111
var _maxRewardRequests := -111
var _rewardPerRequest := -111
var _isInviteLayerShown := false


static func getInstance() -> DataFriendModule:
	if _instance == null:
		_instance = DataFriendModule.new()
	return _instance


func reset() -> void:
	_listFriends = []
	_listRequests = []
	_listSearchedFriends = []
	_facebookInviteCnt = -111
	_currentRewardRequests = -111
	_msgSuggestClearFriend = ""
	_maxFriends = -111
	_maxRequests = -111
	_maxFreeGoldCntPerFriend = -111
	_maxGiftCntPerFriend = -111
	_maxGiftCntPerDay = -111
	_maxFacebookInvite = -111
	_fbGoldPerUser = -111
	_maxRewardRequests = -111
	_rewardPerRequest = -111


# ──────────────────────── Friends ────────────────────────

func getNumberOfFriends() -> int: return _listFriends.size()
func getListFriends() -> Array: return _listFriends


func getFriend(id: int) -> FriendInfo:
	for f in _listFriends:
		if f.getId() == id:
			return f
	return null


func updateFriend(friend: FriendInfo) -> void:
	for i in _listFriends.size():
		if _listFriends[i].getId() == friend.getId():
			_listFriends[i] = friend
			return


func addFriend(friend: FriendInfo) -> void: _listFriends.append(friend)
func clearListFriends() -> void: _listFriends = []


func removeFriend(id: int) -> void:
	for i in _listFriends.size():
		if _listFriends[i].getId() == id:
			_listFriends.remove_at(i)
			return


func hasFriend(id: int) -> bool:
	return getFriend(id) != null


## sorted for the list (quest: who can still get free gold / a gift first; streak; default: gifts, online, streak, gold)
func getListFriendsSortedByConditions(questAction: int = 0) -> Array:
	if questAction == QuestConstants.QUEST_ACTION.FRIEND_GIFT:
		_listFriends.sort_custom(func(a, b): return a.canSendFreeGold() and not b.canSendFreeGold())
	elif questAction == QuestConstants.QUEST_ACTION.SEND_GIFT_FRIEND:
		_listFriends.sort_custom(func(a, b): return a.canSendGift() and not b.canSendGift())
	elif questAction == SORT_BY_STREAK:
		_listFriends.sort_custom(_compareByStreak)
	else:
		_listFriends.sort_custom(_compareFriends)
	return _listFriends


static func _compareByStreak(a: FriendInfo, b: FriendInfo) -> bool:
	if a.getStreak() != b.getStreak():
		return a.getStreak() > b.getStreak()
	return a.getCurrentStatus().isOnline() and not b.getCurrentStatus().isOnline()


static func _compareFriends(a: FriendInfo, b: FriendInfo) -> bool:
	if a.hasGift() != b.hasGift():
		return a.hasGift()
	if a.hasGift() and b.hasGift() and a.getToMeGiftCnt() != b.getToMeGiftCnt():
		return a.getToMeGiftCnt() > b.getToMeGiftCnt()
	var oa := a.getCurrentStatus().isOnline()
	var ob := b.getCurrentStatus().isOnline()
	if oa != ob:
		return oa
	if oa and ob and a.getLastOnline() != b.getLastOnline():
		return a.getLastOnline() > b.getLastOnline()
	if a.getStreak() != b.getStreak():
		return a.getStreak() > b.getStreak()
	return a.getGold() > b.getGold()


func getTotalGift() -> int:
	var n := 0
	for f in _listFriends:
		if f and f.hasGift():
			n += f.getToMeGiftCnt()
	return n


# ──────────────────────── Requests ────────────────────────

func getNumberOfRequests() -> int: return _listRequests.size()
func getListRequests() -> Array: return _listRequests


func getRequest(id: int) -> FriendRequest:
	for r in _listRequests:
		if r.getId() == id:
			return r
	return null


func addRequest(r: FriendRequest) -> void: _listRequests.append(r)
func clearListRequests() -> void: _listRequests = []


func removeRequest(id: int) -> void:
	for i in _listRequests.size():
		if _listRequests[i].getId() == id:
			_listRequests.remove_at(i)
			return


func hasRequest(id: int) -> bool:
	return getRequest(id) != null


func updateRequest(friend: FriendInfo) -> void:
	var r := getRequest(friend.getId())
	if r:
		r.setName(friend.getName())
		r.setAvatar(friend.getAvatar())


# ──────────────────────── Search ────────────────────────

func getNumberOfSearchedFriends() -> int: return _listSearchedFriends.size()
func getListSearchedFriends() -> Array: return _listSearchedFriends


func getSearchedFriend(id: int) -> FriendSearch:
	for f in _listSearchedFriends:
		if f.getId() == id:
			return f
	return null


func addSearchedFriend(f: FriendSearch) -> void: _listSearchedFriends.append(f)
func clearListSearchedFriends() -> void: _listSearchedFriends = []


func removeSearchedFriend(id: int) -> void:
	for i in _listSearchedFriends.size():
		if _listSearchedFriends[i].getId() == id:
			_listSearchedFriends.remove_at(i)
			return


func hasSearchedFriend(id: int) -> bool:
	return getSearchedFriend(id) != null


# ──────────────────────── Limits ────────────────────────

func setMaxFreeGoldCntPerFriend(v: int) -> void: _maxFreeGoldCntPerFriend = v
func getMaxFreeGoldCnt() -> int: return _maxFreeGoldCntPerFriend
func setMaxGiftCntPerFriend(v: int) -> void: _maxGiftCntPerFriend = v
func getMaxGiftCntPerFriend() -> int: return _maxGiftCntPerFriend
func setMaxGiftCntPerDay(v: int) -> void: _maxGiftCntPerDay = v
func getMaxGiftCntPerDay() -> int: return _maxGiftCntPerDay
func setMaxFacebookInvite(v: int) -> void: _maxFacebookInvite = v
func getMaxFacebookInvite() -> int: return _maxFacebookInvite
func setFacebookInviteCnt(v: int) -> void: _facebookInviteCnt = v
func getFacebookInviteCnt() -> int: return _facebookInviteCnt
func setFacebookGoldPerFriend(v: int) -> void: _fbGoldPerUser = v
func getFacebookGoldPerFriend() -> int: return _fbGoldPerUser
func setMaxFriends(v: int) -> void: _maxFriends = v
func getMaxFriends() -> int: return _maxFriends
func setMaxRequests(v: int) -> void: _maxRequests = v
func getMaxRequests() -> int: return _maxRequests
func setIsInviteLayerShown(v: bool) -> void: _isInviteLayerShown = v
func isInviteLayerShown() -> bool: return _isInviteLayerShown
func setMaxRewardRequests(v: int) -> void: _maxRewardRequests = v
func getMaxRewardRequests() -> int: return _maxRewardRequests
func setCurrentRewardRequests(v: int) -> void: _currentRewardRequests = v
func getCurrentRewardRequests() -> int: return _currentRewardRequests
func setRewardPerRequest(v: int) -> void: _rewardPerRequest = v
func getRewardPerRequest() -> int: return _rewardPerRequest
func setSuggestClearFriendMessage(m: String) -> void: _msgSuggestClearFriend = m
func getSuggestClearFriendMessage() -> String: return _msgSuggestClearFriend
func haveSuggestClearFriend() -> bool: return _msgSuggestClearFriend != ""


func canInviteFacebook() -> bool:
	return _facebookInviteCnt < _maxFacebookInvite


## DataFriendInfo (online / in-room status from InviteFriendToBoardModule)
class FriendInfo extends RefCounted:
	var _id := -111
	var _name := ""
	var _avatar := ""
	var _level := -111
	var _gold := -111.0
	var _gems := -111
	var _hudId := -111
	var _toMeGiftCnt := -111
	var _freeGoldCnt := -111
	var _giftCnt := -111
	var _country := 0
	var _isOnline := false
	var _lastOnline := 0
	var _streak := 0

	func getId() -> int: return _id
	func setId(v: int) -> void: _id = v
	func getName() -> String: return _name
	func setName(v: String) -> void: _name = v
	func getAvatar() -> String: return _avatar
	func setAvatar(v: String) -> void: _avatar = v
	func getLevel() -> int: return _level
	func setLevel(v: int) -> void: _level = v
	func getGold() -> float: return _gold
	func setGold(v: float) -> void: _gold = v
	func getGems() -> int: return _gems
	func setGems(v: int) -> void: _gems = v
	func getHudId() -> int: return _hudId
	func setHudId(v: int) -> void: _hudId = v
	func getToMeGiftCnt() -> int: return _toMeGiftCnt
	func setToMeGiftCnt(v: int) -> void: _toMeGiftCnt = v
	func getFreeGoldCnt() -> int: return _freeGoldCnt
	func setFreeGoldCnt(v: int) -> void: _freeGoldCnt = v
	func getGiftCnt() -> int: return _giftCnt
	func setGiftCnt(v: int) -> void: _giftCnt = v
	func getCountry() -> int: return _country
	func setCountry(v: int) -> void: _country = v
	func isOnline() -> bool: return _isOnline
	func setIsOnline(v: bool) -> void: _isOnline = v
	func getLastOnline() -> int: return _lastOnline
	func setLastOnline(v: int) -> void: _lastOnline = v
	func getStreak() -> int: return _streak
	func setStreak(v: int) -> void: _streak = v

	func hasGift() -> bool: return _toMeGiftCnt > 0
	func hasHud() -> bool: return _hudId > 0
	func resetToMeGiftCnt() -> void: _toMeGiftCnt = 0

	func canSendFreeGold() -> bool:
		return _freeGoldCnt < DataFriendModule.getInstance().getMaxFreeGoldCnt()

	func canSendGift() -> bool:
		return _giftCnt < DataFriendModule.getInstance().getMaxGiftCntPerFriend()

	func getDisplayName() -> String:
		return _name if _name != "" else Localization.text("TXT_RANKING_TITLE_CHANNEL") + " " + str(_id)

	func getCurrentStatus() -> InviteFriendToBoardModule.FriendCurrentStatus:
		return InviteFriendToBoardModule.getInstance().getFriendCurrentStatus(_id)


## DataFriendRequest: someone who asked to be my friend
class FriendRequest extends RefCounted:
	var _id := 0
	var _name := ""
	var _avatar := ""
	var _hudId := 0

	func getId() -> int: return _id
	func setId(v: int) -> void: _id = v
	func getName() -> String: return _name
	func setName(v: String) -> void: _name = v
	func getAvatar() -> String: return _avatar
	func setAvatar(v: String) -> void: _avatar = v
	func getHudId() -> int: return _hudId
	func setHudId(v: int) -> void: _hudId = v

	func getDisplayName() -> String:
		return _name if _name != "" else str(_id)


## DataFriendSearch: the user found by id / name
class FriendSearch extends RefCounted:
	var _id := -111
	var _name := ""
	var _avatar := ""
	var _isFriend := false
	var _hudId := 0
	var _level := 1
	var _country := 0

	func getId() -> int: return _id
	func setId(v: int) -> void: _id = v
	func getName() -> String: return _name
	func setName(v: String) -> void: _name = v
	func getAvatar() -> String: return _avatar
	func setAvatar(v: String) -> void: _avatar = v
	func isFriend() -> bool: return _isFriend
	func setIsFriend(v: bool) -> void: _isFriend = v
	func getHudId() -> int: return _hudId
	func setHudId(v: int) -> void: _hudId = v
	func getLevel() -> int: return _level
	func setLevel(v: int) -> void: _level = v
	func getCountry() -> int: return _country
	func setCountry(v: int) -> void: _country = v

	func getDisplayName() -> String:
		return _name if _name != "" else Localization.text("TXT_RANKING_TITLE_CHANNEL") + " " + str(_id)
