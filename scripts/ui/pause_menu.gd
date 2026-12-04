class_name PauseMenu
extends Control
## Pause (bouton II ou passage de l'app en arrière-plan).

signal resume_requested
signal quit_requested


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var vb := UiTheme.screen(self, 480)
	vb.add_child(UiTheme.label("PAUSE", 56, GameConfig.NEON_CYAN))
	var resume := UiTheme.button("CONTINUER")
	resume.pressed.connect(func(): resume_requested.emit())
	vb.add_child(resume)
	var quit := UiTheme.button("ABANDONNER")
	quit.pressed.connect(func(): quit_requested.emit())
	vb.add_child(quit)
