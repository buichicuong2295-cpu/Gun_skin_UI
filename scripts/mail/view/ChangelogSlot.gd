## ChangelogSlot — ported from src/game/mail/view/ChangelogSlot.js (layout Res.ChangelogSlot_CCS)
## One changelog entry: title, divider, rich text content (HtmlText, unescaped), divider — stacked top to bottom
## (ck.ui.GalleryViewVertical, left aligned); the slot's height follows the content.
class_name ChangelogSlot
extends BaseNode

const CONTENT_MARGIN := 10.0
const CONTENT_FONT_SIZE := 30
const CONTENT_COLOR := Color("#857857")

var data: NewsObject = null
var _width := 0.0
var _richTextContent: HtmlText = null

## the parent list re-lays out when the content height changes (RichTextLabel measures after a frame)
signal size_changed_by_content


func _init() -> void:
	super()
	syncAllChild(Res.ChangelogSlot_CCS)
	var root: Control = ui("_root")
	_width = root.size.x
	# the stack is laid out from this node's top-left; the layout root has no size
	root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	root.position = Vector2.ZERO
	for c in [ui("_labelTitle"), ui("_imgDivideLine01"), ui("_imgDivideLine02")]:
		var n := c as Control
		var h := n.size.y
		n.set_anchors_preset(Control.PRESET_TOP_LEFT)
		n.size = Vector2(_width, h)
	_richTextContent = HtmlText.create(CONTENT_FONT_SIZE, HtmlText.Align.LEFT, HtmlText.Align.BOTTOM, Utility.getDefaultFont())
	_richTextContent.name = "richTextContent"
	_richTextContent.setDefaultFontColor(CONTENT_COLOR)
	_richTextContent.setMode(HtmlText.Mode.WRAP_WIDTH, Vector2(_width - CONTENT_MARGIN * 2, 0))
	_richTextContent.fit_content = true  # height follows the wrapped text
	root.add_child(_richTextContent)
	_richTextContent.finished.connect(relayout)
	relayout()


## setData(data)
func setData(p_data: NewsObject) -> void:
	data = p_data
	(ui("_labelTitle") as Label).text = data.title
	_richTextContent.setString(_unescape(data.description))
	relayout()


## GalleryViewVertical.relayout + fillContainer: title, line 1, content, line 2
func relayout() -> void:
	var y := 0.0
	var title: Control = ui("_labelTitle")
	title.position = Vector2(0, y)
	y += title.size.y
	var line1: Control = ui("_imgDivideLine01")
	line1.position = Vector2(0, y)
	y += line1.size.y
	var contentSize := Vector2(_richTextContent.size.x, maxf(_richTextContent.get_content_height(), 0.0))
	_richTextContent.position = Vector2(CONTENT_MARGIN, y + CONTENT_MARGIN)
	y += contentSize.y + CONTENT_MARGIN * 2
	var line2: Control = ui("_imgDivideLine02")
	line2.position = Vector2(0, y)
	y += line2.size.y
	var root: Control = ui("_root")
	root.size = Vector2(_width, y)
	size = root.size
	custom_minimum_size = size
	size_changed_by_content.emit()


## _.unescape
static func _unescape(s: String) -> String:
	return s.replace("&lt;", "<").replace("&gt;", ">").replace("&quot;", "\"").replace("&#39;", "'").replace("&amp;", "&")
