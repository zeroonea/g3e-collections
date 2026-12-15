extends Node
## g3e-client root: the browser (list) and the viewer (one effect on its stage).
## Flags (after `--`, or env G3E_ARGS): --index=<url|path>, --open=<effect id>, --tour=<seconds per effect>,
## --sources=<id,id | all> (download these sources at start; otherwise only the index + packs already on the device)
## (walks every effect: a smoke test that each scene loads and plays on its stage; harness events g3e_show).

const Viewer := preload("res://scripts/viewer.gd")
const Browser := preload("res://scripts/browser.gd")

var viewer: Node3D
var browser: Control
var tour := 0.0
var _tour_t := 0.0
var _auto_done := false


func _ready() -> void:
	add_to_group("harness_state")
	var theme := Theme.new()
	theme.default_font_size = 20
	var ui := CanvasLayer.new()
	add_child(ui)
	browser = Browser.new()
	browser.theme = theme
	ui.add_child(browser)
	viewer = Viewer.new()
	add_child(viewer)
	for c in viewer.ui.get_children():
		if c is Control:
			c.theme = theme
	viewer.hide_viewer()
	browser.open.connect(_show)
	viewer.back.connect(func() -> void:
		viewer.hide_viewer()
		browser.visible = true)
	G3EData.loaded.connect(_on_loaded)


func _arg(name: String) -> String:
	var v: String = G3EData.arg(name)
	if v == "":
		for a in OS.get_environment("G3E_ARGS").split(" ", false):
			if a.begins_with("--" + name + "="):
				v = a.substr(name.length() + 3)
	return v


func _on_loaded() -> void:
	if _auto_done:
		return
	var open := _arg("open")
	tour = float(_arg("tour")) if _arg("tour") != "" else 0.0
	if tour > 0.0 and not G3EData.effects.is_empty():
		_auto_done = true
		_show(G3EData.effects.duplicate(), 0)
	elif open != "":
		for i in G3EData.effects.size():
			if G3EData.effects[i]["id"] == open:
				_auto_done = true
				_show(G3EData.effects.duplicate(), i)


func _show(list: Array, i: int) -> void:
	browser.visible = false
	viewer.show_list(list, i)
	_tour_t = 0.0


func _process(dt: float) -> void:
	if tour > 0.0 and viewer.visible:
		_tour_t += dt / maxf(Engine.time_scale, 0.01)
		if _tour_t >= tour:
			_tour_t = 0.0
			if viewer.idx + 1 >= viewer.list.size():
				tour = 0.0
				var h := get_node_or_null("/root/AgentHarness")
				if h:
					h.event("g3e_tour_done", {"effects": viewer.list.size()})
				return
			viewer.call("_step", 1)


func harness_state() -> Dictionary:
	var e: Dictionary = viewer.current() if viewer.visible else {}
	return {"effects": G3EData.effects.size(), "sources": G3EData.sources, "error": G3EData.error,
		"showing": e.get("id", ""), "stage": G3EData.stage_of(e) if not e.is_empty() else ""}
