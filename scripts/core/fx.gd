class_name Fx
extends RefCounted
## Effets visuels légers, plafonnés pour garder 60 FPS sur mobile.

static var active_bursts := 0


static func burst(parent: Node, pos: Vector3, color: Color, amount := 16) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	if active_bursts >= GameConfig.MAX_ACTIVE_BURSTS:
		return
	active_bursts += 1
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = amount
	p.lifetime = 0.6
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.08
	p.scale_amount_max = 0.16
	p.mesh = AssetLib.box(Vector3.ONE)
	p.material_override = AssetLib.neon_material(color, 3.0, true)
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(func():
		active_bursts -= 1
		p.queue_free())


static func floating_text(parent: Node, pos: Vector3, text: String, color: Color) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var l := Label3D.new()
	l.text = text
	l.font_size = 72
	l.pixel_size = 0.01
	l.modulate = color
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.shaded = false
	parent.add_child(l)
	l.global_position = pos + Vector3.UP * 2.0
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "global_position", l.global_position + Vector3.UP * 1.5, 0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.9)
	tw.chain().tween_callback(l.queue_free)
