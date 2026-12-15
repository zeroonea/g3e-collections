extends Control
## The effect list: filter by author / source, pack, kind and renderer check, search, tap one to view it.
## A progress bar shows downloads (index + packs from GitHub).

signal open(list: Array, index: int)

var src_pick: OptionButton
var pack_pick: OptionButton
var kind_pick: OptionButton
var check_pick: OptionButton
var search: LineEdit
var scroll: ScrollContainer
var items: VBoxContainer
var status: Label
var src_box: VBoxContainer
var bar: ProgressBar
var bar_label: Label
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
	head.add_theme_constant_override("v_separation", 6)
	col.add_child(head)
	var t := Label.new()
	t.text = "g3e effects"
	t.add_theme_font_size_override("font_size", 28)
	head.add_child(t)
	src_pick = _pick(head, 230)
	src_pick.item_selected.connect(func(_i: int) -> void: _fill_packs())
	pack_pick = _pick(head, 230)
	kind_pick = _pick(head, 200)
	check_pick = _pick(head, 150)
	for c in CHECKS:
		check_pick.add_item(c)
	search = LineEdit.new()
	search.placeholder_text = "search"
	search.custom_minimum_size = Vector2(200, 52)
	search.text_changed.connect(func(_t: String) -> void: refresh())
	head.add_child(search)
	var reload := Button.new()
	reload.text = "Check for updates"
	reload.custom_minimum_size = Vector2(0, 52)
	reload.pressed.connect(func() -> void: G3EData.load_all(true))
	head.add_child(reload)
	# the index's sources: nothing is downloaded until the user taps Download on one
	src_box = VBoxContainer.new()
	col.add_child(src_box)
	var prog := HBoxContainer.new()
	col.add_child(prog)
	bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 26)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.show_percentage = false
	prog.add_child(bar)
	bar_label = Label.new()
	bar_label.custom_minimum_size = Vector2(360, 0)
	prog.add_child(bar_label)
	prog.visible = false
	# a ScrollContainer of flat buttons: drag scrolls by finger (its children PASS the touch to it, GOE's UIKit
	# touch_scroll rule), a tap without a drag presses the row
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.scroll_deadzone = 8
	col.add_child(scroll)
	items = VBoxContainer.new()
	items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items.add_theme_constant_override("separation", 0)
	scroll.add_child(items)
	status = Label.new()
	status.add_theme_color_override("font_color", Color(0.7, 0.74, 0.8))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(status)
	G3EData.status.connect(func(s: String) -> void: status.text = s)
	G3EData.progress.connect(_on_progress)
	G3EData.loaded.connect(_on_loaded)


func _pick(parent: Control, w: int) -> OptionButton:
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(w, 52)
	o.clip_text = true
	o.item_selected.connect(func(_i: int) -> void: refresh())
	parent.add_child(o)
	return o


func _on_progress(label: String, done: int, total: int) -> void:
	var prog := bar.get_parent() as Control
	var finished := total > 0 and done >= total
	prog.visible = not finished
	bar.max_value = maxf(float(total), 1.0)
	bar.value = float(done) if total > 0 else 0.0
	bar_label.text = "  %s  %s%s" % [label, String.humanize_size(done),
		(" / " + String.humanize_size(total)) if total > 0 else ""]


func _on_loaded() -> void:
	(bar.get_parent() as Control).visible = false
	_fill_sources()
	src_pick.clear()
	src_pick.add_item("all authors / sources")
	for s in G3EData.sources:
		src_pick.add_item("%s (%s) · %d" % [s["author"], s["id"], s["effects"]])
		src_pick.set_item_metadata(src_pick.item_count - 1, s["id"])
	kind_pick.clear()
	kind_pick.add_item("all kinds")
	var present := {}
	for e in G3EData.effects:
		present[str(e.get("kind", "other"))] = true
	for k in G3EData.kinds:
		if present.has(k):
			kind_pick.add_item(G3EData.kind_label(k))
			kind_pick.set_item_metadata(kind_pick.item_count - 1, k)
	_fill_packs()


## One row per source of the index: id, effects, pack size and its state; a button downloads (or updates) it.
func _fill_sources() -> void:
	for c in src_box.get_children():
		c.queue_free()
	for s in G3EData.index.get("sources", []):
		var id := str(s["id"])
		var state := G3EData.source_state(s)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var l := Label.new()
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		var size_txt := String.humanize_size(G3EData.pack_size(s))
		l.text = "%s   %d effects · %s" % [id, int(s.get("effects", 0)), size_txt]
		row.add_child(l)
		if state == "loaded":
			l.add_theme_color_override("font_color", Color(0.55, 0.85, 0.6))
			l.text += " · downloaded"
		else:
			var b := Button.new()
			b.text = ("Update " if state == "update" else "Download ") + size_txt
			b.custom_minimum_size = Vector2(0, 46)
			b.focus_mode = Control.FOCUS_NONE
			b.pressed.connect(func() -> void:
				for x in src_box.get_children():
					for y in x.get_children():
						if y is Button:
							(y as Button).disabled = true
				b.text = "Downloading ..."
				G3EData.load_source(id))
			row.add_child(b)
		src_box.add_child(row)


func _selected_source() -> String:
	return "" if src_pick.selected <= 0 else str(src_pick.get_item_metadata(src_pick.selected))


## Packs of the chosen source (every source's packs when none is chosen).
func _fill_packs() -> void:
	var src := _selected_source()
	pack_pick.clear()
	pack_pick.add_item("all packs")
	var seen := {}
	for e in G3EData.effects:
		var key := "%s/%s" % [e["source"], e["pack"]]
		if (src == "" or e["source"] == src) and not seen.has(key):
			seen[key] = true
			pack_pick.add_item(str(e["pack"]) if src != "" else key)
			pack_pick.set_item_metadata(pack_pick.item_count - 1, key)
	refresh()


func refresh() -> void:
	for c in items.get_children():
		c.queue_free()
	shown.clear()
	var src := _selected_source()
	var pack := "" if pack_pick.selected <= 0 else str(pack_pick.get_item_metadata(pack_pick.selected))
	var kind := "" if kind_pick.selected <= 0 else str(kind_pick.get_item_metadata(kind_pick.selected))
	var check: String = "" if check_pick.selected <= 0 else CHECKS[check_pick.selected]
	var q := search.text.strip_edges().to_lower()
	for e in G3EData.effects:
		var v: Dictionary = e.get("verify", {})
		var c := str(v.get("compat", "not checked"))
		if src != "" and e.get("source") != src:
			continue
		if pack != "" and "%s/%s" % [e["source"], e["pack"]] != pack:
			continue
		if kind != "" and e.get("kind") != kind:
			continue
		if check != "" and c != check:
			continue
		if q != "" and str(e["id"]).to_lower().find(q) < 0 and str(e.get("author", "")).to_lower().find(q) < 0:
			continue
		var row := Button.new()
		row.flat = true
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.custom_minimum_size = Vector2(0, 46)
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.focus_mode = Control.FOCUS_NONE
		row.text = "%s      %s · %s · %s" % [str(e["id"]).split(".", true, 1)[1], e.get("author", ""),
			G3EData.kind_label(str(e.get("kind", "other"))), c]
		var fg := Color(0.82, 0.84, 0.88)
		if c == "broken":
			fg = Color(1.0, 0.5, 0.45)
		elif c == "degraded":
			fg = Color(1.0, 0.8, 0.45)
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			row.add_theme_color_override(k, fg)
		row.pressed.connect(_open.bind(shown.size()))
		shown.append(e)
		items.add_child(row)


func _open(i: int) -> void:
	open.emit(shown, i)
