class_name EventBus
extends RefCounted
## Typed simulation events. The simulation posts them; the presentation (sounds,
## effects, HUD) listens. The simulation never calls presentation code directly.

var _queue: Array[Dictionary] = []
var _listeners: Array[Callable] = []
var history: Array[Dictionary] = []


func listen(cb: Callable) -> void:
	if not _listeners.has(cb):
		_listeners.append(cb)


func unlisten(cb: Callable) -> void:
	_listeners.erase(cb)


func post(type: String, payload := {}) -> void:
	_queue.append({"type": type, "data": payload})


func flush() -> void:
	for e in _queue:
		history.append(e)
		if history.size() > 512:
			history.pop_front()
		for cb in _listeners.duplicate():
			# A scene that was freed must not stop the event from reaching others.
			if not cb.is_valid():
				_listeners.erase(cb)
				continue
			cb.call(e)
	_queue.clear()


func clear() -> void:
	_queue.clear()
	history.clear()
