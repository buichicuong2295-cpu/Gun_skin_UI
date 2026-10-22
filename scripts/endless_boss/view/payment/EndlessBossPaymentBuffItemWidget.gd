## EndlessBossPaymentBuffItemWidget — ported from src/game/endless-boss/view/payment/EndlessBossPaymentBuffItemWidget.js
## A buff icon (fit in 70 x 70) + its duration. (No JS view creates it: kept for the layout.)
class_name EndlessBossPaymentBuffItemWidget
extends BaseNode


static func create() -> EndlessBossPaymentBuffItemWidget:
	var w := EndlessBossPaymentBuffItemWidget.new()
	w.syncAllChild(Ccs.EndlessBossPaymentBuffItemWidget)
	EndlessBossUi.setContainer(w, w.ui("_root"))
	return w


## ItemBuffData: getConfig().getIcon(), getDuration() (seconds)
func setData(buffItemData) -> void:
	var img: Control = ui("_imgBuff")
	Utility.reloadImageTexture(img, buffItemData.getConfig().getIcon())
	EventUiUtils.fitMin(img, 70, 70)
	(ui("_txtAmount") as Label).text = TimeUtil.formatDurationTime(buffItemData.getDuration())
