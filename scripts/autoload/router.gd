extends Node
## Стек экранов (ТЗ §9.8). Экраны инстанцируются в контейнер, переданный Main.

signal screen_changed(screen_name: String)

var _screens: Dictionary = {}
var _stack: Array[String] = []
var _container: Control = null

func set_container(container: Control) -> void:
	_container = container

func register(name: String, scene: PackedScene) -> void:
	_screens[name] = scene

func current_name() -> String:
	return _stack.back() if not _stack.is_empty() else ""

func push(name: String, params: Dictionary = {}) -> void:
	if not _screens.has(name) or _container == null:
		push_error("Router.push: неизвестный экран '%s'" % name)
		return
	if not _stack.is_empty():
		var prev: Node = _container.get_child(_container.get_child_count() - 1)
		if prev != null:
			prev.visible = false
	var screen: Node = (_screens[name] as PackedScene).instantiate()
	_container.add_child(screen)
	_stack.append(name)
	if screen.has_method("setup"):
		screen.call("setup", params)
	screen_changed.emit(name)

func pop() -> void:
	if _stack.size() <= 1:
		return
	var top: Node = _container.get_child(_container.get_child_count() - 1)
	top.queue_free()
	_container.remove_child(top)
	_stack.pop_back()
	var prev: Node = _container.get_child(_container.get_child_count() - 1)
	if prev != null:
		prev.visible = true
		if prev.has_method("on_shown"):
			prev.call("on_shown")
	screen_changed.emit(current_name())

func replace(name: String, params: Dictionary = {}) -> void:
	while not _stack.is_empty():
		var top: Node = _container.get_child(_container.get_child_count() - 1)
		_container.remove_child(top)
		top.queue_free()
		_stack.pop_back()
	push(name, params)