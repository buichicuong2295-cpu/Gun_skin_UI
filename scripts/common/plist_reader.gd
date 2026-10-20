## PlistReader — Apple XML property list -> Dictionary / Array / String / float / int / bool (cc.plistParser)
class_name PlistReader
extends RefCounted


static func readFile(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var root = parse(f.get_buffer(f.get_length()))
	return root if root is Dictionary else {}


static func parse(buffer: PackedByteArray) -> Variant:
	var xml := XMLParser.new()
	if xml.open_buffer(buffer) != OK:
		return null
	while xml.read() == OK:
		if xml.get_node_type() == XMLParser.NODE_ELEMENT and xml.get_node_name() != "plist":
			return _value(xml)
	return null


## the value of the element the parser stands on (its closing tag consumed)
static func _value(xml: XMLParser) -> Variant:
	var tag := xml.get_node_name()
	if xml.is_empty():
		match tag:
			"true": return true
			"false": return false
			"dict": return {}
			"array": return []
			_: return ""
	match tag:
		"dict":
			var d := {}
			var key := ""
			while xml.read() == OK:
				var t := xml.get_node_type()
				if t == XMLParser.NODE_ELEMENT_END:
					return d
				if t != XMLParser.NODE_ELEMENT:
					continue
				if xml.get_node_name() == "key":
					key = _text(xml)
				else:
					d[key] = _value(xml)
			return d
		"array":
			var a := []
			while xml.read() == OK:
				var t := xml.get_node_type()
				if t == XMLParser.NODE_ELEMENT_END:
					return a
				if t == XMLParser.NODE_ELEMENT:
					a.append(_value(xml))
			return a
		"real":
			return _text(xml).to_float()
		"integer":
			return _text(xml).to_int()
		_:
			return _text(xml)  # string, date, data


## text content up to the closing tag
static func _text(xml: XMLParser) -> String:
	var s := ""
	while xml.read() == OK:
		var t := xml.get_node_type()
		if t == XMLParser.NODE_TEXT or t == XMLParser.NODE_CDATA:
			s += xml.get_node_data()
		elif t == XMLParser.NODE_ELEMENT_END:
			break
	return s.strip_edges()
