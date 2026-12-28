extends Node

var BG := Color(0.08, 0.07, 0.10)
var PANEL := Color(0.15, 0.14, 0.19)
var PANEL_ALT := Color(0.20, 0.18, 0.24)
var TEXT := Color(0.93, 0.91, 0.87)
var ACCENT := Color(0.87, 0.69, 0.30)
var BUFF := Color(0.35, 0.80, 0.45)
var DEBUFF := Color(0.88, 0.36, 0.36)
var MUTED := Color(0.55, 0.55, 0.62)
const ICON_EXTS := ["png", "webp", "svg"]

func theme() -> Theme:
	var t := Theme.new()
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", ACCENT)
	t.set_color("font_color", "RichTextLabel", TEXT)
	t.set_font_size("font_size", "Label", 20)
	t.set_font_size("font_size", "Button", 20)
	t.set_stylebox("panel", "PanelContainer", _box(PANEL))
	t.set_stylebox("normal", "Button", _box(PANEL_ALT))
	t.set_stylebox("hover", "Button", _box(PANEL_ALT.lightened(0.12)))
	t.set_stylebox("pressed", "Button", _box(PANEL_ALT.darkened(0.2)))
	t.set_stylebox("disabled", "Button", _box(PANEL.darkened(0.15)))
	t.set_stylebox("panel", "PopupPanel", _box(PANEL))
	return t

func _box(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

func screen(control: Control) -> VBoxContainer:
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	control.add_child(bg)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	control.add_child(scroll)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.custom_minimum_size = Vector2(760, 0)
	center.add_child(box)
	return box

func title(text: String, size: int = 40) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ACCENT)
	return l

func label(text: String, color: Color = TEXT, size: int = 20, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	return l

func button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 40)
	return b

func texture_for(dir_name: String, id: String) -> Texture2D:
	for ext in ICON_EXTS:
		var path := "res://assets/icons/%s/%s.%s" % [dir_name, id, ext]
		if ResourceLoader.exists(path):
			return load(path)
	return null

func icon(dir_name: String, id: String, size: int = 48) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = texture_for(dir_name, id)
	tr.custom_minimum_size = Vector2(size, size)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return tr

func good_icon(good_id: String, size: int = 34) -> TextureRect:
	return icon("goods", good_id, size)

func node_icon(subtype: String, node_type: String, size: int = 68) -> TextureRect:
	return icon("nodes", "city" if node_type == "city" else subtype, size)

func status_icon(status_id: String, size: int = 34) -> TextureRect:
	var rect := icon("statuses", status_id, size)
	if rect.texture != null:
		return rect
	var def = DataLoader.statuses.get(status_id)
	var color: Color = BUFF
	if def != null and def.kind == "debuff":
		color = DEBUFF
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	for y in range(2, 14):
		for x in range(2, 14):
			if absi(x * 2 - 15) + absi(y * 2 - 15) <= 15:
				image.set_pixel(x, y, color)
	rect.texture = ImageTexture.create_from_image(image)
	return rect

func toast(root: Control, text: String) -> void:
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(holder)

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_ALT
	style.set_corner_radius_all(6)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	var text_label := label(text, ACCENT, 18)
	text_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	panel.add_child(text_label)
	holder.add_child(panel)

	await root.get_tree().process_frame
	panel.position = Vector2((root.size.x - panel.size.x) * 0.5, 130)

	var tween := root.create_tween()
	tween.tween_interval(1.5)
	tween.tween_property(panel, "modulate:a", 0.0, 0.6)
	tween.tween_callback(holder.queue_free)
