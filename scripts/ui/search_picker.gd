class_name SearchPicker
extends Button
## Button that opens a searchable list. Used for the 1,267 species / 656 items / 882 moves / 254 abilities.

signal picked(key: String)

const MAX_SHOWN: int = 600

var entries: Array = [] # [{key: String, label: String}]
var current_key: String = ""

var _labels: Dictionary = {}
var _popup: PopupPanel
var _search: LineEdit
var _list: ItemList
var _shown: Array[String] = []


func _init() -> void:
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	clip_text = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(280, 0)
	_popup = PopupPanel.new()
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(420, 380)
	_search = LineEdit.new()
	_search.placeholder_text = "Type to search..."
	_search.clear_button_enabled = true
	_search.text_changed.connect(_filter)
	_search.text_submitted.connect(_on_submit)
	box.add_child(_search)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(_on_item)
	box.add_child(_list)
	_popup.add_child(box)
	add_child(_popup)
	pressed.connect(_open)


func set_entries(new_entries: Array, selected: String = "") -> void:
	entries = new_entries
	_labels.clear()
	for e: Dictionary in entries:
		_labels[String(e["key"])] = String(e["label"])
	select_key(selected, false)


func select_key(key: String, emit: bool = false) -> void:
	current_key = key
	text = String(_labels.get(key, "(none)" if key == "" else key))
	if emit:
		picked.emit(key)


func _open() -> void:
	_search.text = ""
	_filter("")
	var pos := Vector2i(get_screen_position()) + Vector2i(0, int(size.y))
	_popup.popup(Rect2i(pos, Vector2i(440, 400)))
	_search.grab_focus()


func _filter(query: String) -> void:
	var q: String = query.strip_edges().to_lower()
	_list.clear()
	_shown.clear()
	for e: Dictionary in entries:
		if _shown.size() >= MAX_SHOWN:
			break
		var label: String = String(e["label"])
		if q == "" or label.to_lower().contains(q) or String(e["key"]).contains(q):
			_list.add_item(label)
			_shown.append(String(e["key"]))


func _on_submit(_t: String) -> void:
	if _shown.size() > 0:
		_on_item(0)


func _on_item(idx: int) -> void:
	if idx < 0 or idx >= _shown.size():
		return
	var key: String = _shown[idx]
	_popup.hide()
	select_key(key, true)
