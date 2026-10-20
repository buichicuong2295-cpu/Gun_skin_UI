## EventBus (autoload) — cc.eventManager custom events + EventUtils.addListenerToNode
## JS:  cc.eventManager.dispatchCustomEvent(CUSTOM_EVENT.X, data)
##      EventUtils.getInstance().addListenerToNode(node, CUSTOM_EVENT.X, cb)   // removed with the node
## GD:  EventBus.dispatchCustomEvent(CustomEvent.X, data)
##      EventBus.addListenerToNode(node, CustomEvent.X, cb)                    // removed when node exits the tree
## Callbacks receive one argument: the dispatched data (JS listeners read event.getUserData()).
extends Node

## event name -> Array of [owner: Object (may be null), callback: Callable]
var _listeners: Dictionary = {}


func dispatchCustomEvent(event_name: String, data: Variant = null) -> void:
	if not _listeners.has(event_name):
		return
	for entry in (_listeners[event_name] as Array).duplicate():
		var owner = entry[0]
		var cb: Callable = entry[1]
		if owner != null and not is_instance_valid(owner):
			continue
		if cb.is_valid():
			cb.call(data)
	_compact(event_name)


## Listener bound to `node`: dropped automatically when the node leaves the tree (Cocos removes node listeners on exit)
func addListenerToNode(node: Node, event_name: String, callback: Callable) -> Callable:
	if not is_instance_valid(node):
		push_warning("EventBus.addListenerToNode: invalid node")
		return callback
	_add(event_name, node, callback)
	if not node.tree_exiting.is_connected(removeListenerForNode.bind(node)):
		node.tree_exiting.connect(removeListenerForNode.bind(node), CONNECT_ONE_SHOT)
	return callback


## EventUtils.addUserListenerToNode: event name suffixed with the user id
func addUserListenerToNode(node: Node, event_name: String, user_id: int, callback: Callable) -> Callable:
	return addListenerToNode(node, event_name + str(user_id), callback)


## Global listener (cc.eventManager.addCustomListener without node); remove with removeListener
func addCustomListener(event_name: String, callback: Callable) -> Callable:
	_add(event_name, null, callback)
	return callback


func removeListener(event_name: String, callback: Callable) -> void:
	if not _listeners.has(event_name):
		return
	_listeners[event_name] = (_listeners[event_name] as Array).filter(func(e): return e[1] != callback)


func removeListenerForNode(node: Object) -> void:
	for ev in _listeners.keys():
		_listeners[ev] = (_listeners[ev] as Array).filter(func(e): return e[0] != node)


func _add(event_name: String, owner: Object, callback: Callable) -> void:
	if not _listeners.has(event_name):
		_listeners[event_name] = []
	_listeners[event_name].append([owner, callback])


func _compact(event_name: String) -> void:
	if _listeners.has(event_name):
		_listeners[event_name] = (_listeners[event_name] as Array).filter(func(e): return e[0] == null or is_instance_valid(e[0]))
