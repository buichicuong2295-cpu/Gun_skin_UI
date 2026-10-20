## LayoutUtils — helpers for converted fixed-size widgets built in code.
## A Control's anchors are only resolved against its parent's size once it is in the tree; widgets that are laid out
## (Cocos positions read / written) before being added — ItemCell, milestones, cells — would read positions as if the
## parent were 0 x 0. freezeAnchors() turns every anchored descendant into plain top-left offsets computed from the
## parents' design sizes, so positions are right in and out of the tree. Do not use on stretched (full-screen) layouts.
class_name LayoutUtils
extends RefCounted


static func freezeAnchors(root: Control) -> void:
	for c in root.get_children():
		if c is Control:
			_freeze(c as Control, root.size)
			freezeAnchors(c as Control)


static func _freeze(c: Control, ps: Vector2) -> void:
	var l := c.anchor_left * ps.x + c.offset_left
	var r := c.anchor_right * ps.x + c.offset_right
	var t := c.anchor_top * ps.y + c.offset_top
	var b := c.anchor_bottom * ps.y + c.offset_bottom
	c.anchor_left = 0
	c.anchor_right = 0
	c.anchor_top = 0
	c.anchor_bottom = 0
	c.offset_left = l
	c.offset_right = r
	c.offset_top = t
	c.offset_bottom = b
