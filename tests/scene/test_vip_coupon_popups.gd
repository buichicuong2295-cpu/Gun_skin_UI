## VIP coupon popups offline: a gold VIP coupon ending in 3 h -> on the first lobby enter, the expired-coupon popup
## ("expires in 03h 00m", once per user), then the claim popup (once per coupon expiry; claim -> the gold VIP popup).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_vip_coupon_popups.gd [shot_dir]
extends Node

const IID := ItemConstants.ITEM_ID

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var lm := LobbyModule.getInstance()
	var me := lm.getMyUserInfo()
	me["userId"] = 780000 + randi() % 1000
	me["level"] = 60
	lm._inventoryItemsMap[IID.VIP_COUPON_GOLD] = {"itemId": IID.VIP_COUPON_GOLD, "val1": 60}
	var exp := TimeUtil.now() + 3 * 3600 + 30
	var coupon := ItemVipCoupon.Coupon.createFromObject({"itemId": IID.VIP_COUPON_GOLD, "expiredSec": [exp]})
	ItemVipCoupon.getInstance().setCouponNew([coupon])
	var pack := VipData.Info.new()  # (the VIP popup needs VIP data)
	pack.setType(VipConstants.TYPE_GOLD)
	VipData.getInstance().setPacks([pack])
	lm.getData()["timesEnterMenu"] = 0
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(1.6).timeout
	var scene := get_tree().current_scene
	var lobby := scene as LobbyLayer
	var info := lobby.getExtendInfo()
	_check("tags: membership + 3 VIP", info != null and info.getTags().size() == 4 and info.getIconByTag(UserNodeInfo.Tag.TYPE.VIP_GOLD) != null)
	var noti := scene.get_node_or_null(PopupNotiExpiredVipCoupon.POPUP_NAME) as PopupNotiExpiredVipCoupon
	_check("expired coupon popup", noti != null)
	_check("once per user", not PopupNotiExpiredVipCoupon.canShow())
	await _shot("vip_coupon_expire")
	if noti:
		noti._onBtnCloseClicked()
		await get_tree().create_timer(0.7).timeout
	var claim := scene.get_node_or_null("VipClaimCouponPopup") as VipClaimCouponPopup
	_check("then the claim popup", claim != null)
	await _shot("vip_coupon_claim")
	if claim:
		claim.toClose()
		await get_tree().create_timer(0.4).timeout
		await _shot("vip_coupon_fly")
		await get_tree().create_timer(1.0).timeout  # (flies to the gold VIP tag: 0.35 s + 0.5 s)
	# VipManager.showPopup opens on the VIP shop info answer (SHOP_INFO SHOP_VIP)
	var shopVip := ShopModule.ShopInfoResponse.new()
	shopVip.paymentType = ShopConstant.SHOP_TYPE.SHOP_VIP
	ShopModule.getInstance().cmdReceiveShopInfo(shopVip)
	await get_tree().create_timer(0.3).timeout
	_check("claim -> the VIP popup",scene.get_children().any(func(c): return c is VipPopup))
	_check("claim popup once per expiry", lobby.getFuncsQueue().is_empty())
	ItemVipCoupon.getInstance().setCouponNew([])
	VipData.getInstance().setPacks([])
	return _fail
