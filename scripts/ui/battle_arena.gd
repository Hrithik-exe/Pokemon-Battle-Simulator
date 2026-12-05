extends Control
## Team select + live battle view. The engine resolves a whole turn at once, so each log line is
## stored with a snapshot of the field and then replayed on a timer.

const TEAM_SIZE := 6
const MAX_TURNS := 500
const DEFAULT_TEAMS := [
	["Garchomp", "Rotom-Wash", "Scizor", "Gengar", "Tyranitar", "Clefable"],
	["Ferrothorn", "Starmie", "Volcarona", "Dragonite", "Lucario", "Alakazam"],
]
const TEAM_NAMES: Array[String] = ["Team A", "Team B"]
const TYPE_COLORS := {
	&"normal": Color("8a8a6a"), &"fire": Color("d9602b"), &"water": Color("3f74d6"), &"electric": Color("b8920f"),
	&"grass": Color("4e9a3a"), &"ice": Color("3f9c9c"), &"fighting": Color("a8322b"), &"poison": Color("8a3d8f"),
	&"ground": Color("a8863a"), &"flying": Color("7a6fc4"), &"psychic": Color("d14673"), &"bug": Color("7f8f1c"),
	&"rock": Color("8f7d2f"), &"ghost": Color("5b4a86"), &"dragon": Color("5a31d6"), &"dark": Color("5a4a3f"),
	&"steel": Color("77778f"), &"fairy": Color("c0668a"),
}

var engine: BattleEngine
var picks: Array = [[], []] # slot Buttons per team; each button's text is the Pokemon name
var picker: PopupPanel
var search: LineEdit
var results: ItemList
var editing: Button
var teams: Array = [[], []] # species names of the current battle
var queue: Array = [] # {text, snap}
var battle_done := false
var paused := false

var select_screen: Control
var battle_screen: Control
var cards: Array = [{}, {}]
var log_box: RichTextLabel
var turn_label: Label
var pause_button: Button
var timer: Timer
var delay := 0.8


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("1b1e27")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	select_screen = _build_select_screen()
	_build_picker()
	battle_screen = _build_battle_screen()
	battle_screen.get_parent().hide()
	timer = Timer.new()
	timer.timeout.connect(_advance)
	add_child(timer)


# ---------------------------------------------------------------- team select
func _build_select_screen() -> Control:
	var root := _screen()
	root.add_child(_label("Pick both teams (the first slot leads)", 24))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 32)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(columns)

	for side in 2:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 8)
		columns.add_child(col)
		col.add_child(_label(TEAM_NAMES[side], 20))
		for slot in TEAM_SIZE:
			var button := _button(BattleRoster.names()[0], func() -> void: pass)
			button.pressed.connect(_open_picker.bind(button))
			_set_pick(button, DEFAULT_TEAMS[side][slot])
			col.add_child(button)
			picks[side].append(button)
		col.add_child(_button("Randomize " + TEAM_NAMES[side], _randomize_team.bind(side)))

	root.add_child(_button("Start Battle", _start_from_picks))
	return root


func _set_pick(button: Button, mon_name: String) -> void:
	button.set_meta("mon", mon_name)
	var types: Array = BattleRoster.entry(mon_name).types
	button.text = "%s   (%s)" % [mon_name, " / ".join(types.map(func(t: String) -> String: return t.capitalize()))]


func _randomize_team(side: int) -> void:
	var pool: Array = BattleRoster.names()
	pool.shuffle()
	for slot in TEAM_SIZE:
		_set_pick(picks[side][slot], pool[slot])


func _start_from_picks() -> void:
	for side in 2:
		teams[side] = picks[side].map(func(b: Button) -> String: return b.get_meta("mon"))
	_start_battle()


# ---------------------------------------------------------------- searchable picker
func _build_picker() -> void:
	picker = PopupPanel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("272b37")
	style.border_color = Color("4a6fa5")
	style.set_border_width_all(2)
	style.set_content_margin_all(10)
	picker.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	picker.add_child(box)
	search = LineEdit.new()
	search.placeholder_text = "Search by name, type or Pokedex number"
	search.text_changed.connect(_filter)
	search.text_submitted.connect(func(_t: String) -> void:
		if results.item_count > 0:
			_choose(0))
	box.add_child(search)
	results = ItemList.new()
	results.size_flags_vertical = Control.SIZE_EXPAND_FILL
	results.item_clicked.connect(func(i: int, _pos: Vector2, mouse: int) -> void:
		if mouse == MOUSE_BUTTON_LEFT:
			_choose(i))
	results.item_activated.connect(_choose)
	box.add_child(results)
	add_child(picker)


func _open_picker(button: Button) -> void:
	editing = button
	search.clear()
	_filter("")
	picker.popup_centered(Vector2i(460, 520))
	search.grab_focus()


func _filter(query: String) -> void:
	var q := query.strip_edges().to_lower()
	results.clear()
	for mon_name: String in BattleRoster.names():
		var e: Dictionary = BattleRoster.entry(mon_name)
		var number := str(int(e.num))
		if q == "" or mon_name.to_lower().contains(q) or q in e.types or q == number:
			var i := results.add_item("#%s  %s" % [number.pad_zeros(4), mon_name])
			results.set_item_metadata(i, mon_name)


func _choose(index: int) -> void:
	_set_pick(editing, results.get_item_metadata(index))
	picker.hide()


# ---------------------------------------------------------------- battle view
func _build_battle_screen() -> Control:
	var root := _screen()
	turn_label = _label("", 20)
	root.add_child(turn_label)

	var field := HBoxContainer.new()
	field.add_theme_constant_override("separation", 24)
	root.add_child(field)
	for side in 2:
		field.add_child(_build_card(side))

	log_box = RichTextLabel.new()
	log_box.scroll_following = true
	log_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_box.custom_minimum_size.y = 140
	root.add_child(log_box)

	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 12)
	root.add_child(controls)
	pause_button = _button("Pause", _toggle_pause)
	controls.add_child(pause_button)
	controls.add_child(_button("Step", _step))
	var speed := OptionButton.new()
	var delays: Array[float] = [1.6, 0.8, 0.35, 0.08]
	for text in ["Slow", "Normal", "Fast", "Very fast"]:
		speed.add_item(text)
	speed.select(1)
	speed.item_selected.connect(func(i: int) -> void:
		delay = delays[i]
		if not timer.is_stopped():
			timer.start(delay))
	controls.add_child(speed)
	controls.add_child(_button("Rematch", _start_battle))
	controls.add_child(_button("Change Teams", _back_to_select))
	return root


func _build_card(side: int) -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color("272b37")
	style.set_corner_radius_all(10)
	style.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)

	var card := {"panel": panel}
	box.add_child(_label(TEAM_NAMES[side], 14))
	card.name = _label("", 28)
	box.add_child(card.name)
	card.types = HBoxContainer.new()
	box.add_child(card.types)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 18
	var fill := StyleBoxFlat.new()
	bar.add_theme_stylebox_override("fill", fill)
	box.add_child(bar)
	card.bar = bar
	card.fill = fill
	card.hp = _label("", 16)
	box.add_child(card.hp)
	card.moves = _label("", 14)
	box.add_child(card.moves)
	card.party = HFlowContainer.new()
	box.add_child(card.party)
	cards[side] = card
	return panel


func _start_battle() -> void:
	timer.stop()
	queue.clear()
	log_box.clear()
	battle_done = false
	paused = false
	pause_button.text = "Pause"
	for side in 2:
		cards[side].shown = ""
		cards[side].last_hp = -1

	var a: Array[Battler] = []
	var b: Array[Battler] = []
	for mon_name in teams[0]:
		a.append(BattleRoster.create(mon_name))
	for mon_name in teams[1]:
		b.append(BattleRoster.create(mon_name))

	engine = BattleEngine.new()
	engine.log_message.connect(_record)
	engine.setup_6v6(a, b, AIFlags.CHECK_BAD_MOVE | AIFlags.SEMI_SMART | AIFlags.CHECK_GOOD_MOVE)
	select_screen.get_parent().hide()
	battle_screen.get_parent().show()
	_advance()
	timer.start(delay)


func _record(text: String) -> void:
	text = text.strip_edges().replace("Side 0", TEAM_NAMES[0]).replace("Side 1", TEAM_NAMES[1])
	text = text.replace("WINNER: PLAYER", "WINNER: TEAM A").replace("WINNER: CFRU BOSS AI", "WINNER: TEAM B")
	var snap := []
	for side in 2:
		var mon: Battler = engine.ctx.battlers[side]
		snap.append({
			"name": mon.species_name, "types": mon.types.duplicate(), "hp": mon.hp, "max": mon.max_hp,
			"status": mon.status1, "moves": mon.moves.map(func(m: MoveData) -> String: return m.move_name),
			"party": engine.parties[side].map(func(p: Battler) -> Array: return [p.species_name, p.hp > 0, p == mon]),
		})
	queue.append({"text": text, "snap": snap})


## Shows the next log line, simulating another turn when the queue is empty.
func _advance() -> void:
	if queue.is_empty() and not battle_done:
		if engine.turn >= MAX_TURNS:
			battle_done = true
			log_box.add_text("Turn limit reached: draw.\n")
		else:
			battle_done = not engine.run_next_turn()
	if queue.is_empty():
		timer.stop()
		return
	var event: Dictionary = queue.pop_front()
	log_box.add_text(event.text + "\n")
	if event.text.contains("TURN") or event.text.contains("WINNER"):
		turn_label.text = event.text.replace("-", "").replace("=", "").strip_edges()
	for side in 2:
		_show_mon(side, event.snap[side])


func _show_mon(side: int, mon: Dictionary) -> void:
	var card: Dictionary = cards[side]
	var switched: bool = card.shown != mon.name
	if switched:
		card.shown = mon.name
		card.name.text = mon.name
		card.moves.text = "\n".join(mon.moves)
		_clear(card.types)
		for type in mon.types:
			if type != &"":
				card.types.add_child(_chip(String(type).capitalize(), TYPE_COLORS.get(type, Color.GRAY)))
		card.bar.max_value = mon.max
		card.bar.value = mon.hp
	elif card.last_hp != mon.hp:
		create_tween().tween_property(card.bar, "value", float(mon.hp), minf(delay * 0.7, 0.5))
		card.panel.modulate = Color(1.5, 0.7, 0.7) if mon.hp < card.last_hp else Color(0.7, 1.5, 0.7)
		create_tween().tween_property(card.panel, "modulate", Color.WHITE, minf(delay * 0.8, 0.4))
	card.last_hp = mon.hp

	var ratio: float = float(mon.hp) / mon.max
	card.fill.bg_color = Color("4cc064") if ratio > 0.5 else (Color("e0b030") if ratio > 0.2 else Color("d64545"))
	var status := ""
	if mon.hp == 0:
		status = "FAINTED"
	elif mon.status & BattleContext.STATUS1_BURN:
		status = "BURN"
	elif mon.status & BattleContext.STATUS1_PARALYSIS:
		status = "PARALYZED"
	elif mon.status & BattleContext.STATUS1_PSN_ANY:
		status = "POISONED"
	card.hp.text = "HP %d / %d   %s" % [mon.hp, mon.max, status]

	_clear(card.party)
	for member in mon.party:
		var color := Color("3a4054") if member[1] else Color("5a2e2e")
		if member[2]:
			color = Color("4a6fa5")
		card.party.add_child(_chip(member[0] if member[1] else member[0] + " (out)", color))


# ---------------------------------------------------------------- controls
func _toggle_pause() -> void:
	paused = not paused
	pause_button.text = "Resume" if paused else "Pause"
	if paused:
		timer.stop()
	else:
		timer.start(delay)


func _step() -> void:
	if not paused:
		_toggle_pause()
	_advance()


func _back_to_select() -> void:
	timer.stop()
	battle_screen.get_parent().hide()
	select_screen.get_parent().show()


# ---------------------------------------------------------------- widgets
func _screen() -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 20)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)
	return box


func _label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	return label


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(110, 36)
	button.pressed.connect(action)
	return button


func _chip(text: String, color: Color) -> Label:
	var chip := _label(" %s " % text, 13)
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(5)
	chip.add_theme_stylebox_override("normal", style)
	return chip


func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
