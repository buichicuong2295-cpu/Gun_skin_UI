## UserNodeInfo — ported from src/game/lobby/ui/LobbyUserExtendInfo.js (UserNodeInfo + UserTagInfo as inner class Tag)
## The tags under my name in the lobby: membership card, then VIP gold / platinum / diamond (grey when I don't have it),
## 58 apart; tap a VIP tag = that VIP's popup. Rebuilt on LOBBY_EXTEND_INFO_UPDATE (VIP / membership / reborn info).
## Zero-size node; each tag hangs from its point (anchor (0.5, 1)).
## Tap the membership tag = the membership popup (MemberShipModule.showPopup).
class_name UserNodeInfo
extends Control

const DX := 58.0

var _tags: Array = []  # Tag


static func create() -> UserNodeInfo:
	var n := UserNodeInfo.new()
	n.name = "_extendInfo"
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return n


func _ready() -> void:
	_syncData()
	EventBus.addListenerToNode(self, CustomEvent.LOBBY_EXTEND_INFO_UPDATE, func(_v = null): _syncData())


func _syncData() -> void:
	_clear()
	_syncMemberShip()
	_syncVip()
	_layout()


func _clear() -> void:
	for t in _tags:
		if is_instance_valid(t):
			t.queue_free()
	_tags = []


func _syncMemberShip() -> void:
	var icon := Tag.create(Tag.TYPE.MEMBER_SHIP)
	icon.name = "MemberShipIcon"
	icon.setGrayScale(MemberShipModule.getInstance().isActive())
	add_child(icon)
	_tags.append(icon)


func _syncVip() -> void:
	for vipType in [VipConstants.TYPE_GOLD, VipConstants.TYPE_PLATINUM, VipConstants.TYPE_DIAMOND]:
		var icon := Tag.create(Tag.vipType2TagType(vipType))
		icon.setGrayScale(VipData.getInstance().hasVipType(vipType))
		add_child(icon)
		_tags.append(icon)


func _layout() -> void:
	for i in _tags.size():
		_tags[i].position = Vector2(DX * i, 0)


## getIconByTag(type): the tag of that type (VIP gold: where the claimed gold coupon flies)
func getIconByTag(type: int) -> Tag:
	for t in _tags:
		if t.getType() == type:
			return t
	return null


func getTags() -> Array:
	return _tags


## UserTagInfo: a medal base (base_medal.png, membership base_medal_2.png) with the VIP / card icon
class Tag extends Control:
	const TYPE := {NONE = 0, REBORN = 1, VIP_GOLD = 2, VIP_PLATINUM = 3, VIP_DIAMOND = 4, MEMBER_SHIP = 5}

	var _type := 0
	var _imgTag: TextureRect = null
	var _icon: TextureRect = null

	static func create(type: int) -> Tag:
		var t := Tag.new()
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t._imgTag = TextureRect.new()
		t._imgTag.mouse_filter = Control.MOUSE_FILTER_STOP
		t.add_child(t._imgTag)
		t._imgTag.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
				t._onTouched())
		t.setType(type)
		return t

	static func vipType2TagType(vipType: int) -> int:
		match vipType:
			VipConstants.TYPE_GOLD: return TYPE.VIP_GOLD
			VipConstants.TYPE_PLATINUM: return TYPE.VIP_PLATINUM
			VipConstants.TYPE_DIAMOND: return TYPE.VIP_DIAMOND
		return TYPE.NONE

	func setType(type: int) -> void:
		_type = type
		_setIcon(type)

	func getType() -> int:
		return _type

	func _setBase(file: String) -> void:
		_imgTag.texture = ResMgr.getFrame(file)
		if _imgTag.texture:
			_imgTag.size = _imgTag.texture.get_size()
		_imgTag.position = Vector2(-_imgTag.size.x * 0.5, 0)  # anchor (0.5, 1): hangs from the tag's point

	func _setIcon(type: int) -> void:
		if _icon and is_instance_valid(_icon):
			_icon.queue_free()
		_icon = null
		_setBase("base_medal.png")
		var file := ""
		var s := 1.0
		match type:
			TYPE.VIP_GOLD: file = "icon_vip_gold_tag.png"
			TYPE.VIP_PLATINUM: file = "icon_vip_platinum_tag.png"
			TYPE.VIP_DIAMOND: file = "icon_vip_diamond_tag.png"
			TYPE.MEMBER_SHIP:
				file = str(MemberShipModule.getInstance().getCurrentCardIcon().get("smallIcon", ""))
				s = 0.6
				_setBase("base_medal_2.png")
		if file == "":
			return
		_icon = TextureRect.new()
		_icon.texture = ResMgr.getFrame(file)
		_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _icon.texture:
			_icon.size = _icon.texture.get_size()
		_icon.pivot_offset = _icon.size * 0.5
		_icon.scale = Vector2.ONE * s
		# (imgTag w * 0.5, h * 0.4) y up
		_icon.position = Vector2(_imgTag.size.x * 0.5, _imgTag.size.y * 0.6) - _icon.pivot_offset
		_imgTag.add_child(_icon)
		if type == TYPE.MEMBER_SHIP:  # the animated card icon (Than Long / Con Bang)
			MemberShipUtils.applyIconSpine(_icon, MemberShipData.getInstance().getCurrentMemberId(), true)

	func _onTouched() -> void:
		match _type:
			TYPE.VIP_GOLD: VipManager.getInstance().showPopup(VipConstants.TYPE_GOLD)
			TYPE.VIP_PLATINUM: VipManager.getInstance().showPopup(VipConstants.TYPE_PLATINUM)
			TYPE.VIP_DIAMOND: VipManager.getInstance().showPopup(VipConstants.TYPE_DIAMOND)
			TYPE.MEMBER_SHIP: MemberShipModule.getInstance().showPopup()

	## setGrayScale(has): grey when I don't have it
	func setGrayScale(has: bool) -> void:
		if _icon:
			GameUtils.setGrayScaleEnabled(_icon, not has)

	func getIconNode() -> Control:
		return _imgTag
