extends Node
## Exporte la musique procédurale en WAV pour l'écouter hors du jeu :
##   godot --headless --path . res://tests/export_music.tscn
## Sortie : docs/propositions/musique_maure.wav

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	while AudioManager._music.stream == null:
		await get_tree().process_frame
	print("Musique générée en %d ms" % (Time.get_ticks_msec() - t0))
	var path := ProjectSettings.globalize_path("res://docs/propositions/musique_maure.wav")
	(AudioManager._music.stream as AudioStreamWAV).save_to_wav(path)
	print("WAV : ", path)
	get_tree().quit()
