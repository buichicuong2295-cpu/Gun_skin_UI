## EndlessBossRankingPopupPlayer — ported from src/game/endless-boss/view/ranking/EndlessBossRankingPopupPlayer.js
## (+ EndlessBossRankingUserInfoTab.js = an EndlessBossShopTabButton) A ranked player: name, score with the ranking
## token, power, finished map; the equipment / skin tabs from the other user info (asked to the server when missing
## or older than 5 minutes).
class_name EndlessBossRankingPopupPlayer
extends PopupBehavior

var _info: UserRankingData = null
var _btnTabs: Array = []
var _btnTabEquipment: EndlessBossShopTabButton = null
var _btnTabSkin: EndlessBossShopTabButton = null
var _nodeTabEquipment: EndlessBossRankingEquipment = null
var _nodeTabSkin: EndlessBossRankingSkin = null


static func showPopup(parent: Node, info: UserRankingData) -> EndlessBossRankingPopupPlayer:
	var p := EndlessBossRankingPopupPlayer.new()
	p._info = info
	p.syncAllChild(Ccs.EndlessBossRankingPopupPlayer)
	EndlessBossUi.preferOwnNodes(p)
	p._initBgr(100)
	p._initPopup(100)
	p._nodeTabEquipment = EndlessBossRankingEquipment.adoptFrom(p.ui("_nodeTabEquipment"))
	p._nodeTabSkin = EndlessBossRankingSkin.adoptFrom(p.ui("_nodeTabSkin"))
	p._initTabs()
	PopupManager.showLayer(p, "EndlessBossRankingPopupPlayer", parent)
	p._onEnter()
	return p


func _initTabs() -> void:
	_btnTabEquipment = EndlessBossShopTabButton.adoptFrom(ui("_btnTabEquipment"))
	_btnTabSkin = EndlessBossShopTabButton.adoptFrom(ui("_btnTabSkin"))
	_btnTabEquipment.set_meta(&"tab", _nodeTabEquipment)
	_btnTabSkin.set_meta(&"tab", _nodeTabSkin)
	_btnTabs = [_btnTabEquipment, _btnTabSkin]
	for i in _btnTabs.size():
		var btnTab: EndlessBossShopTabButton = _btnTabs[i]
		btnTab.setData(i + 1, Localization.text(EndlessBossShopTab.TABS[i].name))
		btnTab.setPressCallback(_onBtnTabPressed)
	EndlessBossUi.alignCenterNodes(_btnTabs, 20)
	_onBtnTabPressed(_btnTabEquipment)


func _ready() -> void:
	super()
	# the tabs layout (anchored) has no width before the tree: centre the tabs again on its real width
	EndlessBossUi.alignCenterNodes(_btnTabs, 20)


func _onBtnTabPressed(sender: EndlessBossShopTabButton) -> void:
	for btn in _btnTabs:
		var isSelected: bool = btn == sender
		btn.setSelected(isSelected)
		(btn.get_meta(&"tab") as CanvasItem).visible = isSelected


## onEnter
func _onEnter() -> void:
	if not _info:
		return
	var mgr := EndlessBossManager.getInstance()
	var userInfo := mgr.getData().getOtherUserInfo(_info.getUserID())
	if userInfo and not userInfo.isExpired():
		onOtherUserInfo()
	else:
		EventBus.addListenerToNode(self, CustomEvent.ENDLESS_BOSS_RANKING_USER_INFO, func(_d): onOtherUserInfo())
		mgr.getNetwork().sendRequestOtherUserInfo(_info.getUserID())
	(ui("_txtUserName") as Label).text = _info.getUserName()
	(ui("_txtScore") as Label).text = MeowUtils.formatNumber(_info.getUserScore(), 4, true)
	var icon: Control = ui("_imgIconScore")
	var iconSize := icon.size
	Utility.reloadImageTexture(icon, EndlessBossUtils.getImgTokenRanking(mgr.getCurrentRankingType()))
	var tex: Texture2D = (icon as TextureRect).texture if icon is TextureRect else null
	if tex:
		icon.scale = Vector2.ONE * minf(iconSize.x / tex.get_size().x, iconSize.y / tex.get_size().y)


func onOtherUserInfo() -> void:
	if not is_instance_valid(self) or not _info:
		return
	var userInfo := EndlessBossManager.getInstance().getData().getOtherUserInfo(_info.getUserID())
	if userInfo and not userInfo.isExpired():
		_nodeTabEquipment.updateUserInfo(userInfo)
		_nodeTabSkin.updateUserInfo(userInfo)
		(ui("_txtPower") as Label).text = MeowUtils.formatNumber(userInfo.getTotalPower(), 9, true)
		(ui("_txtAchievement") as Label).text = Localization.text("txt_map_format").replace("%s", str(userInfo.getFinishedScenarioID())) \
			.replace("%d", str(userInfo.getFinishedScenarioID()))
