extends RefCounted
## GOE T682: SILENT replacement of the plugin's EffekseerSound.gd (same interface, the path the plugin loads by
## default). GOE effects carry no sound: game sound comes from the m3d cue table through the audio director
## (`Audio.post`), the only script that may make an AudioStreamPlayer (tools/audio_lint_test.gd). An effect with a
## sound node plays nothing here.

func load_sound(path) -> Resource:
	return load(path)


func play(_params: Dictionary) -> void:
	pass


func stop(_handle: int) -> void:
	pass


func pause(_handle: int, _paused: bool) -> void:
	pass


func check_playing(_handle: int) -> bool:
	return false


func stop_tag(_tag: int) -> void:
	pass


func pause_tag(_tag: int, _paused: bool) -> void:
	pass


func check_playing_tag(_tag: int) -> bool:
	return false


func stop_all() -> void:
	pass
