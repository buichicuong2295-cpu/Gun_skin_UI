## Language (offline): the text sheets follow the language like LanguageMgr.addTextSheet — ResMgr frames and the
## layouts' images (BaseNode._collect) of text-*-vn swap to text-*-en for English, an open layout follows
## EVENT_LOCALIZE, and back; the texts follow (lang_EN.json); the saved language ("cache_language") is applied by
## Localization.setOptionLanguage (main.gd boot) when the market lists it, else the config's defaultLang.
## The saved value is only set in memory (UserData is never saved here: other runs share the storage).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_language.gd [shot_dir]
extends Node

const VN_FRAME := "res://assets/markets/vn/texture/sheet/frames/text-0-vn/ChucMung.png.tres"
const EN_FRAME := "res://assets/markets/vn/texture/sheet/frames/text-0-en/ChucMung.png.tres"

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(file: String) -> void:
	if _shots == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(file))


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _enText(key: String) -> String:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GC.marketPath("localizeText/lang_EN.json")))
	return raw["text"].get(key, key)


func _setCached(lang: int) -> void:
	var cfg := UserData._store()
	if lang == LangsConfig.NONE:
		if cfg.has_section_key(UserData.SECTION, Localization.CACHE_LANGUAGE_KEY):
			cfg.erase_section_key(UserData.SECTION, Localization.CACHE_LANGUAGE_KEY)
	else:
		cfg.set_value(UserData.SECTION, Localization.CACHE_LANGUAGE_KEY, lang)


## the language popup's switch (PopupLanguage.onChangeLanguage without the cache write / profile packet)
func _switch(lang: int) -> void:
	Localization.replaceTextSheet(lang)
	Localization.changeLanguage(lang)
	Localization.setLanguage(lang)
	EventBus.dispatchCustomEvent(CustomEvent.EVENT_LOCALIZE)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	var screen := Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child.call_deferred(screen)
	await get_tree().process_frame
	get_tree().current_scene = screen
	var hasSaved := UserData._store().has_section_key(UserData.SECTION, Localization.CACHE_LANGUAGE_KEY)
	var saved = UserData._store().get_value(UserData.SECTION, Localization.CACHE_LANGUAGE_KEY) if hasSaved else null

	# boot without a saved language: the config's defaultLang (VN)
	_setCached(LangsConfig.NONE)
	_check("boot, nothing saved: VN", Localization.setOptionLanguage() == LangsConfig.VN and GC.DEFAULT_LANGUAGE == LangsConfig.VN)
	_check("VN: ResMgr ChucMung.png is the vn sheet's", ResMgr.getFrame("ChucMung.png").resource_path == VN_FRAME
		and ResMgr.getTexturePath("ChucMung.png") == VN_FRAME)
	var vnCongrat := Localization.text("txt_congrat")

	# a layout with a text sheet title (ClaimItemLayer: ChucMung.png)
	var layer := BaseNode.new()
	layer.syncAllChild(Res.CLAIM_ITEM_LAYER_CCS)
	screen.add_child(layer)
	var title: TextureRect = layer.ui("_imgTitle")
	_check("layout title: vn image", title.texture.resource_path == VN_FRAME)
	await _wait(0.2)
	await _shot("lang_vn_title.png")

	# switch to English: the open layout's image, ResMgr frames, the texts
	_switch(LangsConfig.GL)
	_check("EN: the open layout's title swapped (EVENT_LOCALIZE)", title.texture.resource_path == EN_FRAME)
	_check("EN: ResMgr ChucMung.png is the en sheet's", ResMgr.getFrame("ChucMung.png").resource_path == EN_FRAME
		and ResMgr.getTexture(VN_FRAME).resource_path == EN_FRAME)
	_check("EN: a frame the en sheet lacks keeps the vn one", ResMgr.getFrame("title_language.png") != null
		and ResMgr.getFrame("title_language.png").resource_path.contains("/text-2-vn/"))
	_check("EN: texts from lang_EN.json", Localization.text("txt_congrat") == _enText("txt_congrat")
		and Localization.text("txt_congrat") != vnCongrat)
	var popup := OfferCouponReceivePopup.showPopup(ItemConstants.ITEM_ID.OFFER_COUPON_01, 1, screen)
	await _wait(0.5)
	_check("EN: a new layout's localize keys", popup != null and (popup.ui("_txtTitle") as Label).text
		== _enText("txt_congrat").to_upper() and (popup.ui("_txtClaim") as Label).text == _enText("txt_claim"))
	await _shot("lang_en_popup.png")
	if popup:
		popup.queue_free()
	await _wait(0.1)
	await _shot("lang_en_title.png")

	# back to Vietnamese: the layout's own frame again
	_switch(LangsConfig.VN)
	_check("VN again: title restored", title.texture.resource_path == VN_FRAME and Localization.text("txt_congrat") == vnCongrat)

	# a layout made while English, shown after a restart in English
	_setCached(LangsConfig.GL)
	_check("boot with English saved: EN", Localization.setOptionLanguage() == LangsConfig.GL and GC.DEFAULT_LANGUAGE == LangsConfig.GL
		and Localization.text("txt_congrat") == _enText("txt_congrat"))
	var layer2 := BaseNode.new()
	layer2.syncAllChild(Res.CLAIM_ITEM_LAYER_CCS)
	screen.add_child(layer2)
	_check("boot EN: a new layout's title is the en image", (layer2.ui("_imgTitle") as TextureRect).texture.resource_path == EN_FRAME)
	# a saved language the market does not list: the default
	_setCached(LangsConfig.TH)
	_check("saved TH (not in listLang): VN", Localization.setOptionLanguage() == LangsConfig.VN
		and ResMgr.getFrame("ChucMung.png").resource_path == VN_FRAME)

	# restore (in memory only)
	if saved == null:
		_setCached(LangsConfig.NONE)
	else:
		UserData._store().set_value(UserData.SECTION, Localization.CACHE_LANGUAGE_KEY, saved)
	Localization.setOptionLanguage()
	layer.queue_free()
	layer2.queue_free()
	return _fail
