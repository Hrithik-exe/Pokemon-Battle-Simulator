class_name TeamBuilder
extends Control
## Team builder + battle viewer. Every CFRU species (incl. variants), ability, item and move is selectable.
## A Pokemon holding the Mega Stone of its own species is forced to Mega Evolve on its first turn.

const DEFAULT_TEAMS: Array = [
	["garchomp_mega", "gengar_mega", "scizor_mega", "tyranitar_mega", "gardevoir_mega", "blastoise_mega"],
	["lucario_mega", "alakazam_mega", "salamence_mega", "metagross_mega", "charizard_mega_y", "gyarados_mega"],
]
const SIDE_NAMES: Array[String] = ["Player Team", "Opponent Team"]

var teams: Array = [[], []] # [side][slot] -> {species: String, item: String, ability: String, moves: Array[String]}
var side: int = 0
var slot: int = 0
var _loading: bool = false

var engine: BattleEngine
var _auto_running: bool = false

var _side_tabs: TabBar
var _slot_list: ItemList
var _species_pick: SearchPicker
var _item_pick: SearchPicker
var _ability_pick: SearchPicker
var _move_picks: Array[SearchPicker] = []
var _info: Label
var _builder_box: Control
var _battle_box: Control
var _log: RichTextLabel
var _next_btn: Button
var _auto_btn: Button
var _status: Label

var _species_entries: Array = []
var _item_entries: Array = []
var _move_entries: Array = []
var _all_abilities: Array = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	MegaData.ensure_loaded()
	_make_entry_lists()
	for sd: int in range(2):
		for i: int in range(6):
			teams[sd].append(_slot_from_mega(DEFAULT_TEAMS[sd][i]))
	_build_ui()
	_refresh_slot_list()
	_load_editor()


# ---------------------------------------------------------------- data helpers
func _make_entry_lists() -> void:
	var sp: Array = MegaData.species_entries().duplicate()
	sp.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["num"]) < int(b["num"]) or (int(a["num"]) == int(b["num"]) and String(a["name"]) < String(b["name"])))
	for e: Dictionary in sp:
		_species_entries.append({"key": String(e["id"]), "label": "#%d %s (%s)" % [int(e["num"]), e["name"], "/".join(e["types"])]})
	var its: Array = MegaData.item_entries().duplicate()
	its.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["name"]) < String(b["name"]))
	_item_entries.append({"key": "", "label": "(none)"})
	for e: Dictionary in its:
		_item_entries.append({"key": String(e["key"]), "label": "%s  [%s]" % [e["name"], String(e["type"]).replace("_", " ")]})
	_move_entries.append({"key": "", "label": "(none)"})
	for k: String in MegaData.move_keys():
		_move_entries.append({"key": k, "label": MegaData.move_label(k)})
	var seen: Dictionary = {}
	for e: Dictionary in MegaData.ability_entries():
		var k: String = String(e["key"])
		if k == "UNUSED" or seen.has(k):
			continue
		seen[k] = true
		_all_abilities.append({"key": k, "name": String(e["name"])})
	_all_abilities.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["name"]) < String(b["name"]))


func _slot_from_mega(id: String) -> Dictionary:
	var e: Dictionary = MegaData.entry(id)
	var mv: Array[String] = []
	for k: Variant in e["moves"]:
		mv.append(String(k))
	return {"species": String(e["species"]).to_lower(), "item": String(e["stone_key"]), "ability": String(e["ability"]), "moves": mv}


func _slot_from_species(sid: String) -> Dictionary:
	var sp: Dictionary = MegaData.species(sid)
	var mv: Array[String] = []
	for k: Variant in sp["moves"]:
		mv.append(String(k))
	while mv.size() < 4:
		mv.append("")
	var item: String = ""
	var stones: Array[String] = MegaData.ids_for_species(sid)
	if stones.size() > 0:
		item = String(MegaData.entry(stones[0])["stone_key"])
	return {"species": sid, "item": item, "ability": String(sp["ability"]), "moves": mv}


func _ability_entries(sid: String) -> Array:
	var legal: Array = MegaData.species(sid).get("abilities", [])
	var out: Array = []
	for k: Variant in legal:
		out.append({"key": String(k), "label": "* %s (legal)" % MegaData.ability_name(String(k))})
	for e: Dictionary in _all_abilities:
		if not legal.has(e["key"]):
			out.append({"key": String(e["key"]), "label": String(e["name"])})
	return out


func build_battler(d: Dictionary) -> Battler:
	return MegaData.build_custom(String(d["species"]), String(d["ability"]), d["moves"], String(d["item"]))


func build_team(sd: int) -> Array[Battler]:
	var out: Array[Battler] = []
	for d: Dictionary in teams[sd]:
		out.append(build_battler(d))
	return out


# ---------------------------------------------------------------- UI construction
func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for m: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(m, 12)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	var title := Label.new()
	title.text = "Team Builder - all CFRU species, abilities, items and moves"
	title.add_theme_font_size_override("font_size", 20)
	root.add_child(title)

	_builder_box = VBoxContainer.new()
	_builder_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_builder_box)
	_battle_box = VBoxContainer.new()
	_battle_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_battle_box.visible = false
	root.add_child(_battle_box)

	_side_tabs = TabBar.new()
	for n: String in SIDE_NAMES:
		_side_tabs.add_tab(n)
	_side_tabs.tab_changed.connect(_on_side_changed)
	_builder_box.add_child(_side_tabs)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	_builder_box.add_child(body)

	_slot_list = ItemList.new()
	_slot_list.custom_minimum_size = Vector2(300, 0)
	_slot_list.item_selected.connect(_on_slot_selected)
	body.add_child(_slot_list)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(grid)

	_species_pick = _add_row(grid, "Pokemon")
	_species_pick.set_entries(_species_entries)
	_species_pick.picked.connect(_on_species_picked)
	_item_pick = _add_row(grid, "Item")
	_item_pick.set_entries(_item_entries)
	_item_pick.picked.connect(_on_item_picked)
	_ability_pick = _add_row(grid, "Ability")
	_ability_pick.picked.connect(_on_ability_picked)
	for i: int in range(4):
		var p: SearchPicker = _add_row(grid, "Move %d" % (i + 1))
		p.set_entries(_move_entries)
		p.picked.connect(_on_move_picked.bind(i))
		_move_picks.append(p)

	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(420, 120)
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(Control.new())
	grid.add_child(_info)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	_builder_box.add_child(buttons)
	var reset_btn := Button.new()
	reset_btn.text = "Reset team"
	reset_btn.pressed.connect(_on_reset_team)
	buttons.add_child(reset_btn)
	var start_btn := Button.new()
	start_btn.text = "Start Battle"
	start_btn.pressed.connect(start_battle)
	buttons.add_child(start_btn)

	_log = RichTextLabel.new()
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.scroll_following = true
	_battle_box.add_child(_log)
	_status = Label.new()
	_battle_box.add_child(_status)
	var bb := HBoxContainer.new()
	bb.add_theme_constant_override("separation", 8)
	_battle_box.add_child(bb)
	_next_btn = Button.new()
	_next_btn.text = "Next Turn"
	_next_btn.pressed.connect(step_turn)
	bb.add_child(_next_btn)
	_auto_btn = Button.new()
	_auto_btn.text = "Auto Run"
	_auto_btn.pressed.connect(_on_auto_run)
	bb.add_child(_auto_btn)
	var back := Button.new()
	back.text = "Back to Builder"
	back.pressed.connect(_on_back)
	bb.add_child(back)


func _add_row(grid: GridContainer, label: String) -> SearchPicker:
	var l := Label.new()
	l.text = label
	grid.add_child(l)
	var p := SearchPicker.new()
	grid.add_child(p)
	return p


# ---------------------------------------------------------------- editor state
func _slot_text(d: Dictionary) -> String:
	var sp: Dictionary = MegaData.species(String(d["species"]))
	var s: String = String(sp.get("name", d["species"]))
	var it: String = String(d["item"])
	if it != "":
		s += " @ " + String(MegaData.item_by_key(it).get("name", it))
	var me: Dictionary = MegaData.mega_entry_for(String(d["species"]), it)
	if not me.is_empty():
		s += "  -> " + String(me["mega_name"])
	return s


func _refresh_slot_list() -> void:
	var keep: int = slot
	_slot_list.clear()
	for i: int in range(6):
		_slot_list.add_item("%d. %s" % [i + 1, _slot_text(teams[side][i])])
	_slot_list.select(keep)


func _load_editor() -> void:
	_loading = true
	var d: Dictionary = teams[side][slot]
	var sid: String = String(d["species"])
	_species_pick.select_key(sid)
	_item_pick.select_key(String(d["item"]))
	_ability_pick.set_entries(_ability_entries(sid), String(d["ability"]))
	for i: int in range(4):
		_move_picks[i].select_key(String(d["moves"][i]))
	_update_info()
	_loading = false


func _update_info() -> void:
	var d: Dictionary = teams[side][slot]
	var sid: String = String(d["species"])
	var sp: Dictionary = MegaData.species(sid)
	var st: Array[int] = MegaData.calc_stats(sp["stats"])
	var legal: Array[String] = []
	for k: Variant in sp["abilities"]:
		legal.append(MegaData.ability_name(String(k)))
	var lines: Array[String] = []
	lines.append("%s | Types: %s" % [sp["name"], "/".join(sp["types"])])
	lines.append("Lv50 stats HP/Atk/Def/SpA/SpD/Spe: %d/%d/%d/%d/%d/%d" % [st[0], st[1], st[2], st[3], st[4], st[5]])
	lines.append("Legal abilities: %s" % ", ".join(legal))
	var desc: String = MegaData.ability_desc(String(d["ability"]))
	if desc != "":
		lines.append("%s: %s" % [MegaData.ability_name(String(d["ability"])), desc])
	var it: String = String(d["item"])
	var me: Dictionary = MegaData.mega_entry_for(sid, it)
	if not me.is_empty():
		var ms: Array = me["mega_base_stats"]
		lines.append("MEGA STONE: will Mega Evolve into %s on its first turn (forced). Mega ability: %s | Types: %s | Base stats %d/%d/%d/%d/%d/%d" % [
			me["mega_name"], MegaData.ability_name(String(me["mega_ability"])), "/".join(me["mega_types"]), ms[0], ms[1], ms[2], ms[3], ms[4], ms[5]])
	elif it != "":
		var item: Dictionary = MegaData.item_by_key(it)
		if String(item.get("type", "")) == "mega_stone":
			lines.append("This Mega Stone does not belong to this species: no Mega Evolution.")
		else:
			lines.append("Held item has no battle effect in the simulator yet (only Mega Stones are implemented).")
	_info.text = "\n".join(lines)


func _on_side_changed(tab: int) -> void:
	side = tab
	slot = 0
	_refresh_slot_list()
	_load_editor()


func _on_slot_selected(idx: int) -> void:
	slot = idx
	_load_editor()


func _on_species_picked(key: String) -> void:
	if _loading or key == "":
		return
	teams[side][slot] = _slot_from_species(key)
	_refresh_slot_list()
	_load_editor()


func _on_item_picked(key: String) -> void:
	if _loading:
		return
	teams[side][slot]["item"] = key
	_refresh_slot_list()
	_update_info()


func _on_ability_picked(key: String) -> void:
	if _loading:
		return
	teams[side][slot]["ability"] = key
	_update_info()


func _on_move_picked(key: String, move_slot: int) -> void:
	if _loading:
		return
	teams[side][slot]["moves"][move_slot] = key


func _on_reset_team() -> void:
	for i: int in range(6):
		teams[side][i] = _slot_from_mega(DEFAULT_TEAMS[side][i])
	_refresh_slot_list()
	_load_editor()


# ---------------------------------------------------------------- battle
func start_battle() -> void:
	_log.clear()
	engine = BattleEngine.new()
	engine.log_message.connect(_on_log)
	var flags: int = AIFlags.CHECK_BAD_MOVE | AIFlags.SEMI_SMART | AIFlags.CHECK_GOOD_MOVE
	engine.setup_6v6(build_team(0), build_team(1), flags)
	_builder_box.visible = false
	_battle_box.visible = true
	_next_btn.disabled = false
	_auto_btn.disabled = false
	_update_status()


func _on_log(text: String) -> void:
	_log.append_text(text + "\n")


func _update_status() -> void:
	if engine == null:
		return
	var a: Battler = engine.ctx.battlers[0]
	var b: Battler = engine.ctx.battlers[1]
	_status.text = "Turn %d | %s %d/%d HP  vs  %s %d/%d HP" % [
		engine.turn, a.species_name, a.hp, a.max_hp, b.species_name, b.hp, b.max_hp]


func step_turn() -> bool:
	if engine == null:
		return false
	var ongoing: bool = engine.run_next_turn()
	_update_status()
	if not ongoing:
		_next_btn.disabled = true
		_auto_btn.disabled = true
		_auto_running = false
	return ongoing


func _on_auto_run() -> void:
	if _auto_running:
		_auto_running = false
		return
	_auto_running = true
	_auto_btn.text = "Pause"
	var guard: int = 300
	while _auto_running and guard > 0 and step_turn():
		guard -= 1
		await get_tree().create_timer(0.25).timeout
	_auto_running = false
	_auto_btn.text = "Auto Run"


func _on_back() -> void:
	_auto_running = false
	_battle_box.visible = false
	_builder_box.visible = true
