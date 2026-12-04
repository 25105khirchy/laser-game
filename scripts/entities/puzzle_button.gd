class_name PuzzleButton
extends Area3D
## Dalle de pression des énigmes : affiche un texte (chiffre, mot, nombre...) dans
## une couleur donnée. La logique (bonne / mauvaise dalle) est dans PuzzleRoom.

signal stepped(button: PuzzleButton)

const C = preload("res://scripts/core/game_config.gd")

var order := 0                     # index / valeur métier fixés par l'énigme
var text := ""                     # vide -> numéro (order + 1)
var text_color := C.NEON_CYAN      # couleur du texte (énigme des couleurs)
var pad_color := C.NEON_CYAN       # couleur de la dalle (énigme mémoire couleurs)
var activated := false
var _pad: MeshInstance3D
var _label: Label3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = C.L_PLAYER
	monitorable = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.2, 1.0, 1.2)
	cs.shape = box
	cs.position.y = 0.5
	add_child(cs)
	_pad = MeshInstance3D.new()
	_pad.mesh = AssetLib.cylinder(0.65, 0.08, 20)
	_pad.position.y = 0.04
	_pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pad)
	_label = Label3D.new()
	_label.text = text if text != "" else str(order + 1)
	_label.font_size = 96 if _label.text.length() <= 3 else 64
	_label.pixel_size = 0.008
	_label.outline_size = 18
	_label.outline_modulate = Color(0, 0, 0, 0.85)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.shaded = false
	_label.position.y = 1.3
	add_child(_label)
	set_activated(false)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if body is Player:
		stepped.emit(self)


func set_activated(v: bool) -> void:
	activated = v
	_label.modulate = C.NEON_GREEN if v else text_color
	_pad.material_override = AssetLib.neon_material(C.NEON_GREEN if v else pad_color, 3.0 if v else 1.3)


## Retour visuel d'une erreur (dalle rouge brève).
func flash_wrong() -> void:
	_pad.material_override = AssetLib.neon_material(C.NEON_RED, 3.0)
	await get_tree().create_timer(0.5, false).timeout
	if is_inside_tree():
		set_activated(activated)
