extends Control
## The effect list: filter by author / source, pack, kind and renderer check, search, tap one to view it.
## A progress bar shows downloads (index + packs from GitHub).

signal open(list: Array, index: int)

var src_pick: OptionButton
var pack_pick: OptionButton
var kind_pick: OptionButton
var check_pick: OptionButton
var search: LineEdit
var items: ItemList
var status: Label
var bar: ProgressBar
var bar_label: Label
var shown: Array = []
# touch: drag scrolls the list (with a fling), a tap (press + release without a drag) opens the effect
var _pressing := false
var _dragged := false
var _press_y := 0.0
var _press_pos := Vector2.ZERO
var _scroll_from := 0.0
var _velocity := 0.0
var _last_y := 0.0
var _last_t := 0
const DRAG_PX := 12.0
const FLING_DECAY := 4.0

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
	items = ItemList.new()
	items.size_flags_vertical = Control.SIZE_EXPAND_FILL
	items.add_theme_constant_override("v_separation", 14)
	items.gui_input.connect(_list_input)
	col.add_child(items)
	status = Label.new()
	status.add_theme_color_override("font_color", Color(0.7, 0.74, 0.8))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(status)
	G3EData.status.connect(func(s: String) -> void: status.text = s)
	G3EData.progress.connect(_on_progress)
	G3EData.loaded.connect(_on_loaded)


## Left button / touch on the list: drag = scroll, tap = open. The list's own press handling is skipped (it opened
## the effect on touch down, so a list could not be scrolled by finger). Wheel events pass through.
func _list_input(ev: InputEvent) -> void:
	var sb := items.get_v_scroll_bar()
	var mb := ev as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_pressing = true
			_dragged = absf(_velocity) > 200.0   # a touch that stops a fling is not a tap
			_velocity = 0.0
			_press_y = mb.position.y
			_press_pos = mb.position
			_last_y = mb.position.y
			_last_t = Time.get_ticks_msec()
			_scroll_from = sb.value
		elif _pressing:
			_pressing = false
			if not _dragged:
				# the press position: Android's touch -> mouse release can report another point
				var i := items.get_item_at_position(_press_pos, true)
				if i >= 0:
					_open(i)
		items.accept_event()
		return
	var mm := ev as InputEventMouseMotion
	if mm and _pressing:
		var dy := mm.position.y - _press_y
		if not _dragged and absf(dy) > DRAG_PX:
			_dragged = true
		if _dragged:
			sb.value = _scroll_from - dy
			var now := Time.get_ticks_msec()
			var dt := maxf(float(now - _last_t), 1.0) / 1000.0
			_velocity = lerpf(_velocity, -(mm.position.y - _last_y) / dt, 0.5)
			_last_y = mm.position.y
			_last_t = now
		items.accept_event()


func _process(delta: float) -> void:
	if _pressing or absf(_velocity) < 20.0:
		return
	var sb := items.get_v_scroll_bar()
	sb.value += _velocity * delta
	_velocity *= exp(-FLING_DECAY * delta)
	if sb.value <= sb.min_value or sb.value >= sb.max_value - sb.page:
		_velocity = 0.0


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
	items.clear()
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
		shown.append(e)
		items.add_item("%s      %s · %s · %s" % [str(e["id"]).split(".", true, 1)[1], e.get("author", ""),
			G3EData.kind_label(str(e.get("kind", "other"))), c])
		if c == "broken":
			items.set_item_custom_fg_color(items.item_count - 1, Color(1.0, 0.5, 0.45))
		elif c == "degraded":
			items.set_item_custom_fg_color(items.item_count - 1, Color(1.0, 0.8, 0.45))


func _open(i: int) -> void:
	open.emit(shown, i)
