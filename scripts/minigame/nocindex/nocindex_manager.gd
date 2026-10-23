## NocIndexManager — ported from src/game/mini-game/menu/nocindex/NocIndexManager.js
## Entry of NocIndex: preload the info for the lobby red dot (login / when the server flag arrives), open the
## scene (an overlay on the running screen), clear state on login. The NocIndex offer (PersonalizedOffer, placement
## "nocindex"): asked on entering, its packets come through ProphecyManager's handler (routed by placement / offer id).
## TODO(GĐ6): ResourceDownloader group NOC_INDEX
class_name NocIndexManager
extends RefCounted

const OFFER_PLACEMENT := "nocindex"

static var _instance: NocIndexManager = null

var _data: NocIndexData = null
var _network: NocIndexNetworkHandler = null
var _scene: Node = null
var _icon: Node = null
var _infoPreloaded := false
var _openDailyRankingClaimPending := false  # open the scene on the ranking tab and claim the daily reward there
var _offerExpireGen := 0  # bumped on every apply / clear: an older expire timer does nothing


static func getInstance() -> NocIndexManager:
	if _instance == null:
		_instance = NocIndexManager.new()
	return _instance


func _init() -> void:
	_data = NocIndexData.getInstance()
	_network = NocIndexNetworkHandler.getInstance()
	# GameFunction.js: the NOCINDEX_FEATURE_ENABLED flag only arrives with SYSTEM_GAME_FUNCS
	SystemModule.getInstance().addDelegate(self)


func getData() -> NocIndexData: return _data
func getNetwork() -> NocIndexNetworkHandler: return _network


## the ordinary Gold payment-pack cache: NOCINDEX_INFO.payment_packages maps those packs to candle rewards
func getPaymentShopData() -> ShopModuleData:
	return ShopModule.getInstance().getCacheShopData(ShopConstant.SHOP_TYPE.SHOP_GOLD)


func setScene(s: Node) -> void: _scene = s
func getScene() -> Node: return _scene if is_instance_valid(_scene) else null


## the embedded ranking (RankingCommonPopup) claim: the server takes it in the scene's flow only, so the scene opens
## on the ranking tab and claims there (NocIndexScene.consumeOpenDailyRankingClaim / _tryOpenDailyRankingClaim)
func openAndClaimDailyRanking() -> void:
	_openDailyRankingClaimPending = true
	var scene = getScene()
	if scene and scene.has_method(&"consumeOpenDailyRankingClaim"):
		scene.consumeOpenDailyRankingClaim()
		return
	goToMinigame()


func consumeOpenDailyRankingClaimPending() -> bool:
	if not _openDailyRankingClaimPending:
		return false
	_openDailyRankingClaimPending = false
	return true


func hasOpenDailyRankingClaimPending() -> bool: return _openDailyRankingClaimPending
func clearOpenDailyRankingClaimPending() -> void: _openDailyRankingClaimPending = false
func setIcon(i: Node) -> void: _icon = i
func getIcon() -> Node: return _icon if is_instance_valid(_icon) else null


## (re)login: data and handler live for the whole process
func clearLogin() -> void:
	_infoPreloaded = false
	_openDailyRankingClaimPending = false
	_clearOfferExpireTimer()
	_data.clearLogin()
	_network.clearPriceRequestPending()


## snapshot for the lobby red dot only (deduped: login + the server flag)
func preloadInfo() -> void:
	if not SystemModule.isOn("NOCINDEX_FEATURE_ENABLED"):
		return
	if _infoPreloaded:
		return
	_infoPreloaded = true
	_network.sendInfoRequest()


func clearInfoPreload() -> void:
	_infoPreloaded = false


## SystemModule delegate (GameFunction.refresh)
func onGameFunctionsResponse(_r) -> void:
	preloadInfo()


func goToMinigame() -> void:
	if not SystemModule.isOn("NOCINDEX_FEATURE_ENABLED"):
		return
	# no gold threshold for NocIndex (trading / funding check inside)
	_withFreshShopInfo(func():
		_network.sendInfoRequest()
		requestOffer(NocIndexConstants.OfferContext.ENTER)
		_showScene())


## the Gold shop info again (the funding packs), then the Diamond one without waiting (ShopModule has one callback
## slot; the Diamond cache is asked only at login, a new account's channels were narrower then), then cb
func _withFreshShopInfo(cb: Callable) -> void:
	var shop := ShopModule.getInstance()
	if not shop.canSendShopInfo:
		cb.call()
		return
	shop.cmdSendShopInfo(ShopConstant.SHOP_TYPE.SHOP_GOLD, func(_r = null):
		ShopModule.getInstance().cmdSendShopInfo(ShopConstant.SHOP_TYPE.SHOP_DIAMOND)
		cb.call())


## NOCINDEX_INFO again with the scene's bootstrap (RankingCommon, before an embedded daily ranking claim: the server
## wants the feature flow, not a claim right after a ranking snapshot); callback after the request is sent
func requestFreshInfo(callback: Callable = Callable()) -> void:
	_withFreshShopInfo(func():
		_network.sendInfoRequest()
		if callback.is_valid():
			callback.call())


func _showScene() -> void:
	var parent := ScreenMgr.getCurrScreen()
	if not is_instance_valid(parent) or parent.has_node("NocIndexScene"):
		return
	var menu = MiniGameManager.getInstance().getMenu()
	if menu and menu.has_method(&"quickHide"):
		menu.quickHide()
	NocIndexScene.new().showScene()


# ──────────────────────── Offer (PersonalizedOffer, placement "nocindex") ────────────────────────
# PERSONALIZED_OFFER_* come to ProphecyManager.Network, routed here by placement / offer id. The server also pushes
# the list by itself (e.g. after a payment) while the user is not in NocIndex: only the data is updated.

## context: NocIndexConstants.OfferContext
func requestOffer(context: String = "") -> void:
	ProphecyManager.getInstance().getNetworkHandler().sendOfferRequest(OFFER_PLACEMENT, context)


## payment.ResponsePersonalizedOfferList (the proto dropped `eligible`: a listed offer is purchasable)
func onOfferResponse(response: Dictionary) -> void:
	var offer = null
	for o in (response.get("offers", []) if response.get("offers") is Array else []):
		if o is Dictionary and str(o.get("placement", "")) == OFFER_PLACEMENT:
			offer = o
			break
	_applyOffer(offer)


func _applyOffer(offer) -> void:
	_clearOfferExpireTimer()
	var d: NocIndexOfferData = NocIndexOfferData.create(offer) if offer is Dictionary else null
	_data.setOffer(d if d and d.isActive() else null)
	var current := _data.getOffer()
	if current:
		var gen := _offerExpireGen
		var tree := Engine.get_main_loop() as SceneTree
		if tree:
			tree.create_timer((current.getRemainMs() + 1000) / 1000.0).timeout.connect(func():
				if gen == _offerExpireGen:
					_onOfferExpired())
	EventBus.dispatchCustomEvent(NocIndexConstants.Event.OfferUpdated)


## the server gives a new offer after one ran out when the user still qualifies: asked again only inside NocIndex
func _onOfferExpired() -> void:
	_applyOffer(null)
	if getScene():
		requestOffer(NocIndexConstants.OfferContext.ENTER)


func _clearOfferExpireTimer() -> void:
	_offerExpireGen += 1


func getOffer() -> NocIndexOfferData:
	return _data.getOffer()


## offerID is the NocIndex offer held (routing of the shared packets)
func isOwnOffer(offerID: int) -> bool:
	var offer := _data.getOffer()
	return offer != null and offer.getOfferId() == offerID


## the gold / gem the offer gives with the top up (GOLD / GEM): sent on the offer side only; the NocIndex pick
## (sendSelectRewardType) is synced at the payment
func selectOfferPaymentReward(itemId: int) -> void:
	var offer := _data.getOffer()
	if offer == null:
		return
	offer.setSelectedPaymentRewardItemId(itemId)
	ProphecyManager.getInstance().getNetworkHandler().sendSelectPaymentReward(offer.getOfferId(), itemId, true)


## payment.ResponsePersonalizedOfferSelectPaymentReward
func onSelectPaymentRewardResponse(response: Dictionary) -> void:
	var offer := _data.getOffer()
	if offer == null or offer.getOfferId() != int(response.get("offerID", 0)):
		return
	offer.setSelectedPaymentRewardItemId(int(response.get("paymentRewardItemId", 0)))
	EventBus.dispatchCustomEvent(NocIndexConstants.Event.OfferUpdated)
