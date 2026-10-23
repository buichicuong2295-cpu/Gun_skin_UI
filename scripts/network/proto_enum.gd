## ProtoEnum — GENERATED from client_master tools/protocol @ 34c8a2d5 (.proto enums). Do not edit.
## Usage mirrors JS: Protobuf.endless_boss.BulletType.X -> ProtoEnum.endless_boss.BulletType.X
## Regenerate: node tools/pipeline/gen_proto_schema.js
class_name ProtoEnum
extends RefCounted


class cardcollection:
	enum ReturnCode {
		Success = 0,
		FailWrongID = -5,
		FailNotEnough = -19,
		FailAlready = -20,
		FailNotUnlock = -22,
		FailNotTime = -23,
		FailExpired = -24,
		FailMaintenance = -123,
		FailServerException = -124,
		FailUnknown = -126,
	}
	enum ChestSource {
		Boss = 0,
		FirstSeason = 1,
	}


class common:
	enum BuffType {
		BUFF_NONE = 0,
		BUFF_FISH_PRIZE = 1,
		BUFF_DRAGON_PRIZE = 2,
		BUFF_TIME_ACTIVE = 3,
		BUFF_ITEM_COST = 4,
		BUFF_GUILD_SCORE = 5,
		BUFF_EXP = 6,
	}
	enum ShopType {
		None = 0,
		Gold = -2,
		Diamond = -3,
		PiggyBank = -5,
		VIP = -7,
		AutoShoot = -8,
		Prophecy = 12,
		EndlessBoss = 13,
		NocIndex = 15,
		CardCollection = 16,
	}
	enum ItemType {
		ItemTypeNone = 0,
		ItemTypeConsumable = 1,
		ItemTypeHud = 2,
		ItemTypeWing = 3,
		ItemTypeTail = 4,
		ItemTypeGunSkin = 5,
		ItemTypeGem = 6,
		ItemTypeFishSkin = 7,
		ItemTypeLakeSkin = 8,
		ItemTypeGuildMedal = 9,
		ItemTypeBlindBox = 10,
	}
	enum RankingType {
		RankingTypeNone = 0,
		RankingTypeExp = 1,
		RankingTypeEvent22 = 15,
		RankingTypeEvent21 = 16,
		RankingTypeEvent04 = 17,
		RankingTypeEvent28 = 18,
		RankingTypeEvent31 = 19,
		RankingTypeEvent30 = 20,
		RankingTypeEndlessBossPower = 98,
		RankingTypeEndlessBossMembership = 99,
	}


class endless_boss:
	enum ReturnCode {
		FailNone = 0,
		FailTimestampTooEarly = -1,
		FailTimestampTooLate = -2,
		FailOutOfMap = -3,
		FailDistanceTooFar = -4,
		FailWrongID = -5,
		FailWrongType = -6,
		FailWrongSize = -7,
		FailOutOfBounds = -8,
		FailWrongCriticalHit = -9,
		FailTooEarly = -10,
		FailWrongCollision = -11,
		FailWrongPosition = -12,
		FailWrongRotation = -13,
		FailOverLimit = -14,
		FailWrongFrom = -15,
		FailDuplicate = -16,
		FailMonsterMustFire = -17,
		FailWrongHmac = -18,
		FailNotEnough = -19,
		FailAlready = -20,
		FailWrongAmount = -21,
		FailNotUnlock = -22,
		FailNotTime = -23,
		FailMaintenance = -123,
		FailServerException = -124,
		FailNotImplemented = -125,
		FailUnknown = -126,
		Fail = -127,
		Success = 1,
	}
	enum EntityType {
		EntityNone = 0,
		EntityPlayer = 1,
		EntityMonster = 2,
		EntityBulletGroup = 3,
	}
	enum ActorType {
		ActorNone = 0,
		ActorPlayer = 1,
		Monster1 = 101,
		Monster2 = 102,
		Monster3 = 103,
		Monster4 = 104,
		Monster5 = 105,
		Monster6 = 106,
		Monster7 = 107,
		Monster8 = 108,
		Monster9 = 109,
		Monster10 = 110,
		Monster11 = 111,
		Monster12 = 112,
		Monster13 = 113,
		Monster14 = 114,
		MonsterBoss1 = 10001,
		MonsterBoss2 = 10002,
		MonsterBoss3 = 10003,
	}
	enum SkillType {
		SkillNone = 0,
		Skill01 = 1,
		Skill02 = 2,
		Skill03 = 3,
	}
	enum OrbType {
		OrbNone = 0,
		OrbAttack = 1,
		OrbAttackSpeed = 2,
		OrbMoreBullet = 3,
		OrbHeal = 4,
		OrbCritChance = 5,
		OrbCritDamage = 6,
		OrbV2Attack = 101,
		OrbV2Defense = 102,
		OrbV2Power = 103,
	}
	enum BuffType {
		BuffNone = 0,
		BuffAttack = 1,
		BuffAttackSpeed = 2,
		BuffMoreBullet = 3,
		BuffHeal = 4,
		BuffCritChance = 5,
		BuffCritDamage = 6,
		BuffPercentAttack = 7,
		BuffHP = 8,
		BuffDamageReduction = 9,
		BuffMovementSpeed = 10,
	}
	enum PowerType {
		PowerNone = 0,
		PowerAttack = 1,
		PowerHP = 2,
		PowerCritChance = 3,
		PowerCritDamage = 4,
		PowerAttackSpeed = 5,
		PowerDamageReduction = 6,
		PowerMovementSpeed = 7,
	}
	enum OrbOverflowSkillType {
		None = 0,
		LaserBullet = 1,
		ChainBullet = 2,
		ExtraShield = 3,
		LaserChainCombine = 4,
	}
	enum BulletType {
		BulletNone = 0,
		BulletNormal = 1,
		BulletLinearStream = 2,
		BulletLaser = 3,
		BulletChain = 4,
		BulletLaserChain = 5,
		BulletBounce = 6,
	}
	enum GearType {
		GearNone = 0,
		GearWeapon = 1,
		GearArmor = 2,
		GearHelmet = 3,
		GearBoots = 4,
		GearRing = 5,
		GearNecklace = 6,
	}
	enum Rarity {
		RarityNone = 0,
		Rarity01 = 1,
		Rarity02 = 2,
		Rarity03 = 3,
		Rarity04 = 4,
		Rarity05 = 5,
		Rarity06 = 6,
		Rarity07 = 7,
		Rarity08 = 8,
	}
	enum PlayerCritKey {
		Empty = 0,
		OrbCritChanceStack1 = 1,
		OrbCritChanceStack2 = 2,
		OrbCritChanceStack3 = 3,
		OrbV2PowerOverflow = 101,
		SkillLaserChain = 102,
	}
	enum StreakState {
		Alive = 0,
		Broken = 1,
	}
	enum StreakTodayStatus {
		NotPlayed = 0,
		Played = 1,
	}
	enum PlayResultType {
		PlayResultTypeNone = 0,
		PlayResultTypeWin = 1,
		PlayResultTypeLose = 2,
		PlayResultTypeTimeRunOut = 3,
		PlayResultTypeLeave = 4,
		PlayResultTypeError = 5,
	}
	enum ClientStatusType {
		ClientStatusTypeNone = 0,
		ClientStatusTypePause = 1,
		ClientStatusTypeResume = 2,
		ClientStatusTypeInterrupt = 3,
	}
	enum TutorialGiftType {
		TutorialGiftNone = 0,
		TutorialGiftGunSkin = 1,
	}


class event04:
	enum TurnType {
		ONCE = 0,
		ALL = 1,
	}


class event27:
	enum Theme_ {
		HappyShark = 0,
		Galaxy = 1,
		Samurai = 2,
	}
	enum BubbleType {
		Normal = 0,
		Golden = 1,
	}
	enum GoldenType {
		None = 0,
		Golden01 = 21401,
		Golden02 = 21402,
		Golden03 = 21403,
		Golden04 = 21404,
		Golden05 = 21405,
		Golden06 = 21406,
		Golden07 = 21407,
	}


class event28:
	enum TurnType {
		ONCE = 0,
		ALL = 1,
	}


class event32:
	enum Theme_ {
		HappyShark = 0,
		Galaxy = 1,
		Samurai = 2,
	}
	enum BubbleType {
		Normal = 0,
		Golden = 1,
	}
	enum GoldenType {
		None = 0,
		Golden01 = 21901,
		Golden02 = 21902,
		Golden03 = 21903,
		Golden04 = 21904,
		Golden05 = 21905,
	}


class event35:
	enum PedestalType {
		NONE = 0,
		NORMAL = 1,
		DIVINE = 2,
		SPECIAL = 3,
	}


class event36:
	enum DiveOutcome {
		DIVE_OUTCOME_NONE = 0,
		CONTINUING = 1,
		BUSTED = 2,
		SURFACED_BY_BUOY = 3,
		SURFACED_AT_MAX_TIER = 4,
	}
	enum Event36ResultCode {
		EVENT36_RESULT_UNSPECIFIED = 0,
		EVENT36_RESULT_SUCCESS = 1,
		EVENT36_RESULT_FAIL_CLOSE = 2,
		EVENT36_RESULT_FAIL_STATE = 3,
		EVENT36_RESULT_FAIL_OUT_TOKEN = 4,
		EVENT36_RESULT_FAIL_INVALID = 5,
	}


class event37:
	enum TurnType {
		ONCE = 0,
		ALL = 1,
	}
	enum Event37ResultCode {
		EVENT37_RESULT_UNSPECIFIED = 0,
		EVENT37_RESULT_SUCCESS = 1,
		EVENT37_RESULT_FAIL_CLOSE = 2,
		EVENT37_RESULT_FAIL_OUT_TOKEN = 3,
		EVENT37_RESULT_FAIL_END_JOURNEY = 4,
		EVENT37_RESULT_FAIL_NOT_END = 5,
		EVENT37_RESULT_FAIL_INVALID_OPTION = 6,
		EVENT37_RESULT_FAIL_GRAND_RECEIVED = 7,
		EVENT37_RESULT_FAIL_UNKNOWN = 8,
	}


class gift_voucher:
	enum VoucherType {
		Luxury = 0,
		Limited = 1,
		Standard = 2,
		Premium = 3,
	}


class guild:
	enum ErrorCode {
		INVALID_NAME = 0,
		SUCCESS = 1,
		ERROR = -1,
		NAME_EXIST = -7,
		NOT_ENOUGH_MONEY = -2,
		GUILD_FULL = -2,
		DUPLICATE_ACTION = -3,
		WAITING_TIME_TO_JOIN = -3,
		ALREADY_DONE = -5,
		GUILD_FULL_MAIL = -30,
		INVALID_PLAYER = 4,
		INVALID_USER = -9,
		IMMUTABLE_USER = -10,
		NOT_FOUND = -4,
		ON_KICKED = 2,
	}
	enum LeagueRankChangeType {
		CHANGE_TYPE_UNSPECIFIED = 0,
		PROMOTED = 1,
		DEMOTED = 2,
		MAINTAINED = 3,
	}
	enum GuildContributionType {
		CONTRIBUTION_NONE = 0,
		GOLD = 1,
		TICKET = 2,
		PAY = 3,
	}
	enum GuildQuestType {
		QUEST_NONE = 0,
		USE_ITEM = 1,
		GUN_CATCH = 2,
		BUY_ITEM = 3,
		WIN_MINIGAME = 4,
		GUILD_SCORE = 5,
		CATCH_FISH = 6,
	}
	enum GuildQuestStatus {
		UNKNOWN = 0,
		NOT_STARTED = 1,
		DOING = 2,
		CLAIMED = 3,
		CANCELED = 4,
	}
	enum GuildQuestUpdateType {
		SELECT_QUEST = 0,
		CANCEL_QUEST = 1,
		UPDATE_PROGRESS = 2,
	}


class ingame:
	enum FreeItemTrialAction {
		FREE_ITEM_TRIAL_ACTION_NONE = 0,
		FREE_ITEM_TRIAL_ACTION_SELECT = 1,
		FREE_ITEM_TRIAL_ACTION_DISMISS = 2,
	}
	enum FreeItemTrialState {
		FREE_ITEM_TRIAL_STATE_NONE = 0,
		FREE_ITEM_TRIAL_STATE_PENDING = 1,
		FREE_ITEM_TRIAL_STATE_ACTIVE = 2,
		FREE_ITEM_TRIAL_STATE_EXPIRED = 3,
	}


class membership:
	enum CardBenefit {
		None = 0,
		MapSaga = 1,
		RefreshQuest = 2,
		BuffEventToken = 3,
		BuffGoldLogin = 4,
		BuffGoldSupport = 5,
		Cost = 6,
		GuildContrib = 7,
		GuildScore = 8,
		Energy = 9,
		Freeze = 10,
		GuildImmutable = 11,
		BuyEnergy = 12,
		StreakKeep = 13,
		HowToPay = 101,
	}


class minigame02:
	enum Minigame02Type {
		NONE = 0,
		GOLD = 1,
		TICKET = 2,
	}


class nocindex:
	enum NocIndexResult {
		NOCINDEX_RESULT_UNSPECIFIED = 0,
		NOCINDEX_RESULT_SUCCESS = 1,
		NOCINDEX_RESULT_FEATURE_DISABLED = 2,
		NOCINDEX_RESULT_INVALID_REQUEST = 3,
		NOCINDEX_RESULT_HAS_PENDING_SESSION_CLAIM = 4,
		NOCINDEX_RESULT_SESSION_ENTER_CLOSED = 5,
		NOCINDEX_RESULT_NOT_IN_SESSION = 6,
		NOCINDEX_RESULT_SESSION_ENDED = 7,
		NOCINDEX_RESULT_NOT_ENOUGH_CANDLE = 8,
		NOCINDEX_RESULT_NOT_ENOUGH_POSITION = 9,
		NOCINDEX_RESULT_PRICE_MISMATCH = 10,
		NOCINDEX_RESULT_DUPLICATE_REQUEST = 11,
		NOCINDEX_RESULT_CLAIM_NOT_FOUND = 12,
		NOCINDEX_RESULT_CLAIM_ALREADY_DONE = 13,
		NOCINDEX_RESULT_DAILY_REWARD_NOT_FOUND = 14,
		NOCINDEX_RESULT_RATE_LIMITED = 15,
		NOCINDEX_RESULT_MAINTENANCE = 16,
		NOCINDEX_RESULT_MILESTONE_NOT_REACHED = 17,
		NOCINDEX_RESULT_MILESTONE_REWARD_NOT_FOUND = 18,
		NOCINDEX_RESULT_TUTORIAL_ALREADY_SEEN = 19,
		NOCINDEX_RESULT_TUTORIAL_NOT_STARTED = 20,
		NOCINDEX_RESULT_TUTORIAL_REWARD_ALREADY_CLAIMED = 21,
		NOCINDEX_RESULT_DAILY_FREE_NOT_AVAILABLE = 22,
	}
	enum NocIndexCommodity {
		NOCINDEX_COMMODITY_UNSPECIFIED = 0,
		NOCINDEX_COMMODITY_FUEL = 1,
		NOCINDEX_COMMODITY_STEEL = 2,
		NOCINDEX_COMMODITY_BANK = 3,
	}
	enum NocIndexTradeSide {
		NOCINDEX_TRADE_SIDE_UNSPECIFIED = 0,
		NOCINDEX_TRADE_SIDE_BUY = 1,
		NOCINDEX_TRADE_SIDE_SELL = 2,
	}
	enum NocIndexNewsKind {
		NOCINDEX_NEWS_KIND_UNSPECIFIED = 0,
		NOCINDEX_NEWS_KIND_NEWS = 1,
		NOCINDEX_NEWS_KIND_RUMOR = 2,
		NOCINDEX_NEWS_KIND_SYSTEM = 3,
	}
	enum NocIndexCandleSource {
		NOCINDEX_CANDLE_SOURCE_UNSPECIFIED = 0,
		NOCINDEX_CANDLE_SOURCE_FUNDING_SHOP = 1,
		NOCINDEX_CANDLE_SOURCE_FREE_SESSION = 2,
		NOCINDEX_CANDLE_SOURCE_ACCUMULATE_PAYMENT_EVENT = 3,
		NOCINDEX_CANDLE_SOURCE_DAILY_RANKING_REWARD = 4,
		NOCINDEX_CANDLE_SOURCE_ADMIN = 5,
		NOCINDEX_CANDLE_SOURCE_TUTORIAL = 6,
		NOCINDEX_CANDLE_SOURCE_DAILY_FREE = 7,
	}


class pinball:
	enum PinballResult {
		None = 0,
		Success = 1,
		InMaintenance = 2,
		OutTicket = 3,
	}


class popup:
	enum PopupID {
		OFFER_STATER = 0,
		OFFER_PREMIUM = 1,
		OFFER_INVERSE = 2,
		OFFER_ONBOARD = 3,
		OFFER_PAID = 4,
		OFFER_SEGMENT = 5,
		OFFER_1ST = 6,
		PIGGY_BANK = 7,
		SUPPORT_GOLD = 8,
		VIP = 9,
		OFFER_OTHERS = 100,
	}
	enum LobbyPopupID {
		LOBBY_PIGGY_BANK = 0,
		LOBBY_OFFER = 1,
		LOBBY_VIP = 2,
	}


class prophecy:
	enum RollType {
		NONE = 0,
		SUPER_LUCK = 1,
		LUCK = 2,
		NORMAL = 3,
	}
	enum Theme_ {
		Basic = 0,
		FortuneCookies = 1,
		Aladdin = 2,
	}
	enum Variant {
		A = 0,
		B = 1,
		C = 2,
	}
	enum Result {
		SUCCESS = 0,
		FAIL = 1,
		NOT_EXIST_FISH = 2,
	}
	enum ConvertType {
		BUFF = 0,
	}


class ranking:
	enum RankingType {
		FreeMode = 0,
		EventT1 = 1,
		NocIndex = 2,
		EndlessBossPower = 3,
		EndlessBossMemberShip = 4,
		Guild = 5,
		Royal = 6,
	}


class streak:
	enum StreakWeekdayStatus {
		COMPLETED = 0,
		MISSED = 1,
		FREEZE = 2,
	}


class survey:
	enum SurveyID {
		NONE = 0,
		ONLY_SMS = 1,
		OFFLINE = 10,
		MAP_SAGA_TA1 = 21,
		MAP_SAGA_TA2 = 22,
		VIP = 30,
		PIGGY_BANK_VOUCHER = 40,
		WORLD_BOSS = 50,
	}
