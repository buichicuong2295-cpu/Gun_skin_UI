## The JS update of the event module (2026-10): event13 / 02 / 34 gone (EventActionUtils keeps the action quests),
## EVENT_36 in the constants / lists, the payment tokens' gift bundles (first pay gift of the channel, next Event25 pay
## milestone) with their hint, the active list's hot event banner deadline, the grand prize onMilestoneReached hook,
## the ranking popups' pending state, the Event35 first-entry guide key.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_event_update.gd
extends Node

const EID := EventConstant.EVENT_ID
const IID := ItemConstants.ITEM_ID

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	# constants
	_check("EVENT_36 in, 02 / 13 / 34 out", EID.has("EVENT_36") and not EID.has("EVENT_13") and not EID.has("EVENT_34") \
		and not EID.has("EVENT_02") and EventConstant.EVENT_HAS_RANKING.has(EID.EVENT_36) \
		and EventConstant.EVENT_PRIORITY.has(EID.EVENT_36))
	_check("EventActionUtils (ex Event13Utils)", EventActionUtils.getIconByID(EventActionUtils.MILESTONE_TYPE.LOGIN) == "event13_icon_login.png" \
		and EventActionUtils.getIconByID(99) == "event13_icon.png" \
		and EventActionUtils.checkActionNeedUpdateInfo(EventActionUtils.MILESTONE_TYPE.OPEN_MUSSEL))
	_check("EventManager: Event36 data null until ported, token name", EventManager.getInstance().getEventDataById(EID.EVENT_36) == null \
		or NotifyUtil.globalClass("Event36Manager") != null)
	_check("EventManager: event 36 token name", EventManager.getInstance().getEventNameByToken(IID.EVENT_36_TOKEN) == Localization.text("TXT_EVENT36"))

	# Event25: the next Paid milestone in the Purchase state
	var e25 := Event25Data.getInstance()
	e25.setEnabled(true)
	e25.setEXP(Time.get_unix_time_from_system() + 3600)
	e25.setFinishedToday(false)
	var ms := []
	for i in 3:
		var m := Event25Data.Milestone.new()
		m.setID(i)
		m.setPayValue(0 if i == 0 else 50000 * i)
		m.setRewardType(Event25Data.MS_REWARD_TYPE.Free if i == 0 else Event25Data.MS_REWARD_TYPE.Paid)
		m.setStatus(Event25Data.MS_STATUS.Unlocked if i == 0 else Event25Data.MS_STATUS.Locked)
		m.setGifts([RewardItemData.createWithData(IID.GOLD, 1000 * (i + 1)), RewardItemData.createWithData(IID.GEM, 5)])
		ms.append(m)
	e25.setMilestones(ms)
	_check("Event25: next pay milestone = the first Paid one", e25.getNextPayMilestone() == ms[1])

	# Event15Utils: no channel = the event tokens only; a channel adds the Event25 bundle when the price unlocks it
	var MK := Event15Utils.GIFT_BUNDLE_MARKER_ID
	var ids := func(tokens: Array) -> Array: return tokens.map(func(t): return int(t["id"]))
	_check("no channel: no bundle", not ids.call(Event15Utils.getListTokenEvent(100000)).has(MK.EVENT25_MILESTONE))
	_check("price under the milestone: no Event25 bundle", not ids.call(Event15Utils.getListTokenEvent(20000, ShopConstant.CHANNEL.ATM)).has(MK.EVENT25_MILESTONE))
	var tokens := Event15Utils.getListTokenEvent(100000, ShopConstant.CHANNEL.ATM)
	var e25Token = null
	for t in tokens:
		if int(t["id"]) == MK.EVENT25_MILESTONE:
			e25Token = t
	_check("Event25 bundle token x1 + its icon", e25Token != null and e25Token["amount"] == 1 and e25Token["icon"] == "Icon_NapLientucNew.png" \
		and Event15Utils.isGiftBundleMarker(int(e25Token["id"])))
	var hint = Event15Utils.getGiftBundleHint(MK.EVENT25_MILESTONE)
	_check("Event25 bundle hint: the milestone gifts", hint != null and hint["items"].size() == 2 and hint["items"][0]["id"] == IID.GOLD \
		and hint["items"][0]["amount"] == 2000)
	# the first pay gift of the paying channel
	var fp := OfferFistPayData.getInstance()
	var ch := PaymentChannelInfo.new()
	ch.channel = ShopConstant.CHANNEL.ATM
	ch.channelGifts = [RewardItemData.createWithData(IID.GOLD, 30000)]
	var channels0: Array = fp._channels
	fp._channels = [ch]
	tokens = Event15Utils.getListTokenEvent(100000, ShopConstant.CHANNEL.ATM)
	var fpToken = null
	for t in tokens:
		if int(t["id"]) == MK.OFFER_1ST:
			fpToken = t
	_check("first pay bundle: plate + channel logo", fpToken != null and fpToken["icon"] == Event15Utils.OFFER_1ST_BADGE_ICON \
		and fpToken["overlayIcon"] == ShopConstant.channelToLogo(ShopConstant.CHANNEL.ATM))
	_check("first pay bundle hint", Event15Utils.getGiftBundleHint(MK.OFFER_1ST)["items"][0]["amount"] >= 30000)
	_check("excludeFirstPayGift keeps Event25", not ids.call(Event15Utils.getListTokenEvent(100000, ShopConstant.CHANNEL.ATM,
		{"excludeFirstPayGift": true})).has(MK.OFFER_1ST) and ids.call(Event15Utils.getListTokenEvent(100000,
		ShopConstant.CHANNEL.ATM, {"excludeFirstPayGift": true})).has(MK.EVENT25_MILESTONE))
	_check("other channel: no first pay bundle", not ids.call(Event15Utils.getListTokenEvent(100000, ShopConstant.CHANNEL.SMS)).has(MK.OFFER_1ST))
	_check("Event15Popup wrapper takes the channel", Event15Popup.getListTokenEvent(100000, ShopConstant.CHANNEL.ATM).size() == tokens.size())
	fp._channels = channels0
	e25.clearLogin()

	# active list: the mail box hot event banner deadline
	var al := EventActiveListNetworkHandler.getInstance()
	al.onDisconnect()
	_check("banner hidden before any reply", not al.isHotEventBannerVisible() and al.getBannerVisibleUntil() == 0)
	al._bannerVisibleUntil = al._getNowSec() + 600
	_check("banner visible before the deadline", al.isHotEventBannerVisible())
	al._bannerVisibleUntil = al._getNowSec() - 1
	_check("banner hidden after the deadline", not al.isHotEventBannerVisible())
	al.onDisconnect()

	# EventUserRankingData.createFromRankingUser
	var u := EventUserRankingData.createFromRankingUser({"userId": 7, "userName": "a", "userScore": 12, "lastUpdated": 5})
	_check("createFromRankingUser", u.getUserID() == 7 and u.getUserScore() == 12 and u.getLastUpdated() == 5)

	# Event30 data: the ranking reward gives the red dot in the ranking phase, reset on login
	var e30 := Event30Manager.getInstance().getData()
	e30.setIsRanking(true)
	e30.setHasRankingReward(true)
	_check("Event30 ranking red dot = the ranking reward", e30.hasReddot())
	e30.clearLogin()
	_check("Event30 ranking state reset", not e30.isRanking() and not e30.hasRankingReward())

	# Event35 guide key: per user + event end
	var e35 := Event35Manager.getInstance()
	_check("Event35 guide key", e35._getGuideShownKey().begins_with(Event35Data.GUIDE_SHOWN_KEY))
	return _fail
