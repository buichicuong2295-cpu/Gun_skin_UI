## OfferCouponUtils — src/game/item/data/extend/ItemOfferCouponConfigData.js: the html description of an offer coupon
## item ("+N% gold / gems in the offer packs", the running coupons, the max count) for the coupon icon tooltip
## (uiFrom "ItemHint"), OfferCouponTip ("OfferCouponTip") and the inventory (any other).
class_name OfferCouponUtils
extends RefCounted


## HtmlTextBuilder.create(text).color(c).fontSize(s).build()
static func htmlText(text: String, color: String = "", fontSize: int = 0, skew: int = 0) -> String:
	var attrs := ""
	if fontSize > 0:
		attrs += " size=%d" % fontSize
	if color != "":
		attrs += " color=" + color
	if skew != 0:
		attrs += " skew=%d" % skew
	return "<font%s>%s</font>" % [attrs, text] if attrs != "" else text


## HtmlTextBuilder.create().appendImage(frame, scale).build()
static func htmlImage(frame: String, scale: float) -> String:
	return "<img src=#%s scale=%s>" % [frame, StrUtils._str(scale)]


## the inventory item's val1: the bonus percent of that coupon kind (0 before ResponseItemsConsts)
static func getPercent(itemId: int) -> float:
	return float(LobbyModule.getInstance().getInventoryItem(itemId).get("val1", 0))


## _getItemDesc: the description key with {percent} (yellow) and the gold / gem icons
static func getItemDesc(itemId: int, percentHtml: String = "", iconScale: float = 0.5) -> String:
	var config := ItemsManager.getInstance().getItemConfig(itemId)
	var descString := config.getDescription() if config else Localization.text("txt_offer_coupon_description")
	if percentHtml == "":
		percentHtml = htmlText(StrUtils._str(getPercent(itemId)) + "%", "#ffff00")
	return descString.replace("{percent}", percentHtml) \
		.replace("{gold_icon}", htmlImage("common_small_gold.png", iconScale)) \
		.replace("{gem_icon}", htmlImage("common_small_diamond.png", iconScale))


## _getMaxAmountStr: "max: N <name>" (grey, slanted) when the item has a max count (extra value 3)
static func getMaxAmountStr(itemId: int) -> String:
	var inv := LobbyModule.getInstance().getInventoryItem(itemId)
	var extra = inv.get("extraValues", inv.get("extra", []))
	var maxCount := float(extra[3]) if extra is Array and extra.size() > 3 else 0.0
	if maxCount <= 0:
		return ""
	var s := Localization.text("txt_max_item_count").replace("{amount}", StrUtils._str(maxCount)) \
		.replace("{itemName}", Localization.text("txt_offer_coupon"))
	return htmlText(s, "#cecece", 0, 8)


## getHtmlDescription(uiFrom)
static func getHtmlDescription(itemId: int, uiFrom: String = "") -> String:
	var descString := getItemDesc(itemId)
	if uiFrom == "ItemHint":
		return descString
	var listCouponStr := OfferManager.getInstance().getCouponListStr(itemId)
	if listCouponStr != "":
		descString += "\n" + listCouponStr
	if uiFrom == "OfferCouponTip":
		return descString
	var maxAmountStr := getMaxAmountStr(itemId)
	if maxAmountStr != "":
		descString += "\n" + maxAmountStr
	return descString


## OfferLayerBase001._animUpdateTxtAmount: an amount of an offer popup with the coupon bonus (text: a Label or a
## TextWithIcon showing `current`). First time a session (OfferManager.isCouponTrailAnimated false): after 0.15 s the
## coupon icon pops and a wand flies from it to the text, then the text turns green and counts up from the amount
## without the bonus (0.3 s); when the amounts were already animated in this popup (valueAnimated): green at once.
static func animUpdateTxtAmount(host: Node, couponIcon: Control, text: Control, current: float, percent: float,
		maxChar: int, valueAnimated: bool) -> void:
	var target := current
	var fromValue := floorf(current / (1 + percent / 100.0))
	var setValue := func(v: float):
		if is_instance_valid(text):
			setAmountText(text, "x" + MeowUtils.formatNumber(floorf(v), maxChar, true))  # StrUtils.formatNumber: commas
	var updateText := func():
		if not is_instance_valid(text):
			return
		var color := Color(OfferConstant.OFFER_COUPON.TEXT_COLOR)
		var outline := Color(OfferConstant.OFFER_COUPON.TEXT_OUTLINE_COLOR)
		if text is TextWithIcon:
			(text as TextWithIcon).setColor(color)
			(text as TextWithIcon).enableOutline(outline, 2)
		elif text is Label:
			Utility.setTextColor(text as Label, color)
			Utility.setOutline(text as Label, outline, 2)
		if valueAnimated:
			setValue.call(target)
		else:  # AnimationUtils.updateValue(text, from, target, 0.3)
			text.create_tween().tween_method(setValue, fromValue, target, 0.3)
	if OfferManager.getInstance().isCouponTrailAnimated() or not is_instance_valid(couponIcon) or not host.is_inside_tree():
		updateText.call()
		return
	host.get_tree().create_timer(0.15).timeout.connect(func():  # a short delay to see it
		if not is_instance_valid(couponIcon) or not is_instance_valid(text) or not is_instance_valid(host):
			return
		var t := couponIcon.create_tween()
		t.tween_property(couponIcon, "scale", Vector2.ONE * 1.1, 0.1)
		t.tween_property(couponIcon, "scale", Vector2.ONE, 0.1)
		OfferCouponTrail.createAnimFromToNode(host, couponIcon, text, updateText))


static func setAmountText(text: Control, s: String) -> void:
	if text is TextWithIcon:
		(text as TextWithIcon).setString(s)
	elif text is Label:
		(text as Label).text = s
