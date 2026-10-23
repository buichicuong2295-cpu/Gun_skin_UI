## NocIndexConstants — ported from src/game/mini-game/menu/nocindex/NocIndexConstants.js (+ NocIndexNetworkProtocol.js)
## NocIndex ("Sàn Nến"): trade 3 commodities with candles during a session, ranking points, milestones, funding.
class_name NocIndexConstants
extends RefCounted

## colour palette of the mockups (Color = new value each time, like the JS functions)
const Color_WHITE := Color8(255, 255, 255)
const Color_LABEL_BROWN := Color8(99, 62, 33)
const Color_LABEL_BEIGE := Color8(196, 187, 148)
const Color_PROFIT := Color8(41, 132, 30)
const Color_LOSS := Color8(161, 19, 0)
const Color_TAB_BLUE := Color8(87, 157, 254)
const Color_NAME_BLUE := Color8(54, 67, 156)
const Color_AI_PURPLE := Color8(102, 35, 203)
const Color_MILESTONE := Color8(255, 246, 0)

## EventBus event names
const Event := {
	InfoLoaded = "NocIndexInfoLoaded",
	UpdateAsset = "NocIndexUpdateAsset",
	PriceUpdated = "NocIndexPriceUpdated",
	NewsReceived = "NocIndexNewsReceived",
	BalanceChanged = "NocIndexBalanceChanged",
	TradeExecuted = "NocIndexTradeExecuted",
	SessionEntered = "NocIndexSessionEntered",
	FreeCandleGranted = "NocIndexFreeCandleGranted",
	RewardPreviewUpdated = "NocIndexRewardPreviewUpdated",
	RankingUpdated = "NocIndexRankingUpdated",
	SettleReceived = "NocIndexSettleReceived",
	DailyRankingPending = "NocIndexDailyRankingPending",
	DailyRankingClaimed = "NocIndexDailyRankingClaimed",
	MilestoneUpdated = "NocIndexMilestoneUpdated",
	PaymentRewardUpdated = "NocIndexPaymentRewardUpdated",
	SessionEnded = "NocIndexSessionEnded",
	TutorialUpdated = "NocIndexTutorialUpdated",
	TutorialCandleArrived = "NocIndexTutorialCandleArrived",
	OfferUpdated = "NocIndexOfferUpdated",  # the 1st-pay / repay offer changed: new / gone / expired / gold-gem pick
}

## onboarding steps (GDD tutorial §1.4)
const TutorialStep := {
	WELCOME = 0, GRANT_CANDLE = 1, SESSION = 2, MARKET = 3, OPEN_TRADE = 4, BUY = 5, PRICE_UP = 6, SELL = 7,
	REWARD_MECHANIC = 8, CLAIM = 9, GRADUATE = 10,
}

## prices are fixed point: price_x10000
const PriceScale := 10000
const WarnRemainMs := 2 * 60 * 1000
const RequiredLevel := 220
const FreeCandleFakeAmount := 1000

const Tab := {MARKET = 0, NEWS = 1, RANKING = 2, FUNDING = 3}
const Commodity := {FUEL = 1, STEEL = 2, BANK = 3}
const TradeSide := {BUY = 1, SELL = 2}
const RewardItemId := {GOLD = -2, DIAMOND = -3, SHELL = -4}
const CandleItemId := 15
## RequestPersonalizedOfferList.context: "funding_tab" lets the server decide the auto popup (1st-pay offer)
const OfferContext := {ENTER = "", FUNDING_TAB = "funding_tab"}
const RankingPointItemId := 20650
const DefaultConversionRates := [
	{itemId = -2, exchangeRateX10000 = 160000},
	{itemId = -4, exchangeRateX10000 = 800},
	{itemId = -3, exchangeRateX10000 = 100},
]
const NewsKind := {NEWS = 1, RUMOR = 2, SYSTEM = 3}
## commodity id -> localize key + frame (client side, not from the server)
const ItemConfig := {
	1: {name = "txt_nocindex_oil", icon = "icons/item_oil.png"},
	2: {name = "txt_nocindex_steel", icon = "icons/item_steel.png"},
	3: {name = "txt_nocindex_bank", icon = "icons/item_bank.png"},
}

## price poll cadence (ms), FeatureConfig.tick_seconds overrides it
static var PriceTickMs := 20 * 1000


# ──────────────────────── NocIndexNetworkProtocol ────────────────────────

static func isOk(result: int) -> bool:
	return result == ProtoEnum.nocindex.NocIndexResult.NOCINDEX_RESULT_SUCCESS


## localize text of a failed result (only PRICE_MISMATCH has its own key)
static func failMessage(result: int) -> String:
	var key := "txt_failed_please_check_again"
	if result == ProtoEnum.nocindex.NocIndexResult.NOCINDEX_RESULT_PRICE_MISMATCH:
		key = "txt_noc_index_trade_locked"
	return Localization.text(key)
