extends Control
## The effect list: filter by source, kind and renderer check, search, tap one to view it.

signal open(list: Array, index: int)

var src_pick: OptionButton
var kind_pick: OptionButton
var check_pick: OptionButton
var search: LineEdit
var items: ItemList
var status: Label
var shown: Array = []

const CHECKS := ["any check", "ok", "degraded", "broken", "not checked"]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.1, 0.12)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	add_child(col)
	var head := HFlowContainer.new()
	head.add_theme_constant_override("h_separation", 10)
	col.add_child(head)
	var t := Label.new()
	t.text = "g3e effects"
	t.add_theme_font_size_override("font_size", 28)
	head.add_child(t)
	src_pick = _pick(head)
	kind_pick = _pick(head)
	check_pick = _pick(head)
	for c in CHECKS:
		check_pick.add_item(c)
	search = LineEdit.new()
	search.placeholder_text = "search"
	search.custom_minimum_size = Vector2(220, 52)
	search.text_changed.connect(func(_t: String) -> void: refresh())
	head.add_child(search)
	var reload := Button.new()
	reload.text = "Check for updates"
	reload.custom_minimum_size = Vector2(0, 52)
	reload.pressed.connect(func() -> void: G3EData.load_all(true))
	head.add_child(reload)
	items = ItemList.new()
	items.size_flags_vertical = Control.SIZE_EXPAND_FILL
	items.add_theme_constant_override("v_separation", 14)
	items.item_activated.connect(_open)
	items.item_clicked.connect(func(i: int, _p: Vector2, _b: int) -> void: _open(i))
	col.add_child(items)
	status = Label.new()
	status.add_theme_color_override("font_color", Color(0.7, 0.74, 0.8))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(status)
	G3EData.status.connect(func(s: String) -> void: status.text = s)
	G3EData.loaded.connect(_on_loaded)


func _pick(parent: Control) -> OptionButton:
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(180, 52)
	o.item_selected.connect(func(_i: int) -> void: refresh())
	parent.add_child(o)
	return o


func _on_loaded() -> void:
	src_pick.clear()
	src_pick.add_item("all sources")
	for s in G3EData.sources:
		src_pick.add_item(s)
	kind_pick.clear()
	kind_pick.add_item("all kinds")
	var present := {}
	for e in G3EData.effects:
		present[str(e.get("kind", "other"))] = true
	for k in G3EData.kinds:
		if present.has(k):
			kind_pick.add_item(G3EData.kind_label(k))
			kind_pick.set_item_metadata(kind_pick.item_count - 1, k)
	refresh()


func refresh() -> void:
	items.clear()
	shown.clear()
	var src := "" if src_pick.selected <= 0 else src_pick.get_item_text(src_pick.selected)
	var kind := "" if kind_pick.selected <= 0 else str(kind_pick.get_item_metadata(kind_pick.selected))
	var check: String = "" if check_pick.selected <= 0 else CHECKS[check_pick.selected]
	var q := search.text.strip_edges().to_lower()
	for e in G3EData.effects:
		var v: Dictionary = e.get("verify", {})
		var c := str(v.get("compat", "not checked"))
		if src != "" and e.get("source") != src:
			continue
		if kind != "" and e.get("kind") != kind:
			continue
		if check != "" and c != check:
			continue
		if q != "" and str(e["id"]).to_lower().find(q) < 0:
			continue
		shown.append(e)
		items.add_item("%s      %s · %s" % [str(e["id"]).split(".", true, 1)[1], G3EData.kind_label(str(e.get("kind", "other"))), c])
		if c == "broken":
			items.set_item_custom_fg_color(items.item_count - 1, Color(1.0, 0.5, 0.45))
		elif c == "degraded":
			items.set_item_custom_fg_color(items.item_count - 1, Color(1.0, 0.8, 0.45))


func _open(i: int) -> void:
	open.emit(shown, i)
