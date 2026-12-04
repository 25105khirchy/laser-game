extends Node
## Audio 100 % procédural (synthèse à l'exécution) : aucune ressource externe,
## donc libre de droits par construction. Autoload "AudioManager".
## - bruitages : générés au démarrage dans des AudioStreamWAV (pool de lecteurs)
## - musique : boucle d'inspiration maure (tidinit, ardin, tbal) de 14,4 s générée
##   dans un thread (WorkerThreadPool)
## - porte "sons surprenants" : musique ralentie + bruitages farfelus aléatoires

const RATE := 22050
const POOL := 8

var muted := false
var _sfx := {}                       # nom -> Array[AudioStreamWAV] (variantes)
var _players: Array[AudioStreamPlayer] = []
var _laser: AudioStreamPlayer
var _music: AudioStreamPlayer
var _weird_t := 0.0
var _music_task := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		_players.append(p)
	_laser = AudioStreamPlayer.new()
	_laser.volume_db = -16.0
	add_child(_laser)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -11.0
	add_child(_music)

	_build_sfx()
	_laser.stream = _sfx["laser"][0]
	_music_task = WorkerThreadPool.add_task(_build_music)
	GameState.weird_audio_changed.connect(_on_weird)


# ------------------------------------------------------------------ API

func play(sound: String, pitch_jitter := 0.06) -> void:
	if muted or not _sfx.has(sound):
		return
	var variants: Array = _sfx[sound]
	for p in _players:
		if not p.playing:
			p.stream = variants.pick_random()
			var pitch := randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
			if GameState.weird_audio:
				pitch *= randf_range(0.5, 1.8)
			p.pitch_scale = pitch
			p.play()
			return


func set_laser(on: bool) -> void:
	if on and not _laser.playing and not muted:
		_laser.pitch_scale = 0.7 if GameState.weird_audio else 1.0
		_laser.play()
	elif not on and _laser.playing:
		_laser.stop()


func set_muted(v: bool) -> void:
	muted = v
	_music.stream_paused = v
	if v:
		_laser.stop()


func _process(delta: float) -> void:
	if GameState.weird_audio and GameState.running and not get_tree().paused:
		_weird_t -= delta
		if _weird_t <= 0.0:
			_weird_t = randf_range(2.5, 5.0)
			play("weird", 0.0)


## Attendre la fin du thread de synthèse avant destruction (sinon call_deferred
## sur une instance libérée si on quitte pendant la génération).
func _exit_tree() -> void:
	_music.stop()
	_laser.stop()
	for p in _players:
		p.stop()
	if _music_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_music_task)
		_music_task = -1


func _on_weird(on: bool) -> void:
	_music.pitch_scale = 0.78 if on else 1.0
	if on:
		_weird_t = 0.5


func _on_music_ready(stream: AudioStreamWAV) -> void:
	_music.stream = stream
	if not muted:
		_music.play()


# ------------------------------------------------------------------ Synthèse

static func _sq(ph: float) -> float:
	return 1.0 if sin(ph) >= 0.0 else -1.0

static func _saw(ph: float) -> float:
	return 2.0 * fposmod(ph / TAU, 1.0) - 1.0

## Phase d'un balayage linéaire f0 -> f1 sur dur (continue, sans clic).
static func _sweep(f0: float, f1: float, t: float, dur: float) -> float:
	return TAU * (f0 * t + (f1 - f0) * t * t / (2.0 * dur))


func _synth(dur: float, fn: Callable, loop := false) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var s: float = fn.call(float(i) / RATE)
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = n
	return w


func _build_sfx() -> void:
	# Laser continu (boucle : fréquences multiples de 1/0.4 s pour une boucle sans clic)
	var laser_fn := func(t): return 0.35 * _saw(TAU * 110.0 * t) + 0.25 * sin(TAU * 880.0 * t + 3.0 * sin(TAU * 5.0 * t))
	_sfx["laser"] = [_synth(0.4, laser_fn, true)]
	var lp := [0.0]   # état du filtre passe-bas (référence partagée avec la lambda)
	_sfx["explosion"] = [_synth(0.8, func(t):
		lp[0] += (randf_range(-1.0, 1.0) - lp[0]) * 0.12
		return lp[0] * 2.2 * exp(-5.0 * t))]
	_sfx["pickup"] = [_synth(0.25, func(t): return 0.35 * _sq(_sweep(660, 1320, t, 0.25)) * exp(-6.0 * t))]
	_sfx["hit"] = [_synth(0.18, func(t): return 0.6 * _saw(_sweep(220, 70, t, 0.18)) * exp(-10.0 * t))]
	_sfx["door"] = [_synth(0.35, func(t): return 0.6 * sin(_sweep(300, 900, t, 0.35)) * minf(t * 40.0, 1.0) * exp(-4.0 * t))]
	_sfx["penalty"] = [_synth(0.35, func(t): return 0.35 * _sq(_sweep(220, 110, t, 0.35)) * exp(-3.0 * t))]
	_sfx["badge"] = [_synth(0.12, func(t): return 0.6 * sin(_sweep(1200, 1700, t, 0.12)) * exp(-12.0 * t))]
	_sfx["shield"] = [_synth(0.3, func(t): return 0.4 * (sin(TAU * 520 * t) + sin(TAU * 780 * t)) * (0.6 + 0.4 * sin(TAU * 30 * t)) * exp(-6.0 * t))]
	_sfx["teleport"] = [_synth(0.5, func(t): return 0.5 * sin(_sweep(300, 1500, t, 0.5) + 4.0 * sin(TAU * 30.0 * t)) * exp(-3.0 * t))]
	_sfx["shoot"] = [_synth(0.15, func(t): return 0.3 * _sq(_sweep(900, 400, t, 0.15)) * exp(-12.0 * t))]
	_sfx["tick"] = [_synth(0.05, func(t): return 0.5 * sin(TAU * 1500 * t) * exp(-60.0 * t))]
	_sfx["game_over"] = [_synth(0.9, func(t): return 0.4 * _saw(_sweep(440, 110, t, 0.9)) * exp(-2.0 * t))]
	var notes := [523.25, 659.25, 783.99, 1046.5]
	_sfx["combo"] = [_synth(0.6, func(t):
		var k := mini(int(t / 0.15), 3)
		return 0.35 * _sq(TAU * notes[k] * t) * exp(-8.0 * fmod(t, 0.15)))]
	# Sons surprenants (porte SOUND)
	_sfx["weird"] = [
		_synth(0.5, func(t): return 0.5 * sin(TAU * (200.0 + 150.0 * sin(TAU * 12.0 * t)) * t) * exp(-3.0 * t)),   # boing
		_synth(0.4, func(t): return 0.3 * _sq(TAU * 600.0 * t + 6.0 * sin(TAU * 18.0 * t)) * exp(-4.0 * t)),        # canard
		_synth(0.7, func(t): return 0.5 * sin(TAU * (400.0 + 1200.0 * sin(PI * t / 0.7)) * t) * 0.8),              # sifflet
		_synth(0.3, func(t): return randf_range(-0.5, 0.5) * (1.0 if fmod(t, 0.06) < 0.03 else 0.0)),             # grésillement
	]


## Musique d'inspiration maure (Mauritanie), entièrement synthétisée :
## - tidinit (luth à 4 cordes) : notes pincées brillantes, notes répétées et
##   ornements (petites notes d'appui), mode "lekhal" (échelle de ré : ré mi fa sol
##   la si♭ do)
## - ardin (harpe) : basses graves pincées, longue résonance
## - tbal (grand tambour) : frappes graves + claques, rythme ternaire 12/8
## - claquements de mains sur les temps forts
## Boucle de 6 mesures 12/8 (croche = 0,2 s => 14,4 s). Les queues de notes sont
## repliées au début du tampon : la boucle est sans couture.
const EIGHTH := 0.2
const MODE := [293.66, 329.63, 349.23, 392.0, 440.0, 466.16, 523.25, 587.33, 659.25]   # ré4 -> mi5
const MELODY := [   # degrés de MODE par croche (-1 = silence), 6 mesures × 12
	0, 0, 2, 3, 2, 0, 4, 4, 3, 2, 0, -1,
	0, 0, 2, 3, 4, 5, 4, 3, 2, 3, -1, -1,
	7, 7, 6, 5, 4, 5, 4, 3, 2, 3, 2, 0,
	4, 4, 4, 5, 4, 3, 2, 3, 2, 0, -1, -1,
	0, 2, 0, 3, 2, 0, 4, 3, 4, 5, 4, 3,
	2, 3, 2, 0, -1, 0, 2, 1, 0, 0, -1, -1,
]
const HARP := [[0, 73.42], [6, 110.0], [0, 73.42], [6, 98.0], [0, 87.31], [6, 110.0],
	[0, 73.42], [6, 110.0], [0, 98.0], [6, 87.31], [0, 73.42], [6, 73.42]]   # [croche, Hz] par demi-mesure


func _build_music() -> void:
	var bars := 6
	var n := int(bars * 12 * EIGHTH * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	# Tidinit
	for i in MELODY.size():
		var deg: int = MELODY[i]
		if deg < 0:
			continue
		var start := int(i * EIGHTH * RATE)
		var accent := 1.0 if i % 3 == 0 else 0.75
		# Ornement maure : petite note d'appui (degré inférieur) avant les temps
		if i % 6 == 0 and deg > 0:
			_pluck(buf, start - int(0.045 * RATE), MODE[deg - 1], 0.06, 0.16, 18.0, 5)
		_pluck(buf, start, MODE[deg], 0.55, 0.22 * accent, 6.0, 6)
	# Ardin : basse grave, longue résonance
	for half in bars * 2:
		var h: Array = HARP[half % HARP.size()]
		var start := int(((half / 2) * 12 + int(h[0])) * EIGHTH * RATE)
		_pluck(buf, start, h[1], 1.6, 0.3, 2.2, 4)
		_pluck(buf, start, h[1] * 1.5, 1.2, 0.12, 2.8, 3)
	# Tbal (12/8) + mains
	for bar in bars:
		for e in 12:
			var start := int((bar * 12 + e) * EIGHTH * RATE)
			if e == 0 or e == 6:
				_drum(buf, start, 0.75, true)
			elif e == 3 or e == 9:
				_drum(buf, start, 0.45, true)
			elif e == 8 or e == 10:
				_drum(buf, start, 0.3, false)
			if e == 3 or e == 9:
				_clap(buf, start)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(clampf(buf[i] * 0.62, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	call_deferred("_on_music_ready", w)


## Corde pincée additive : harmoniques qui s'éteignent d'autant plus vite qu'elles
## sont aiguës (timbre de luth), attaque très courte. Index replié (boucle).
static func _pluck(buf: PackedFloat32Array, start: int, f: float, dur: float, amp: float, decay: float, harmonics: int) -> void:
	var n := buf.size()
	var count := int(dur * RATE)
	var weights := [1.0, 0.55, 0.38, 0.25, 0.16, 0.1, 0.06]
	# Enveloppes calculées par récurrence (une multiplication par échantillon)
	var env := PackedFloat32Array()
	var mul := PackedFloat32Array()
	var w := PackedFloat32Array()
	for h in harmonics:
		var k := h + 1
		env.append(weights[h] * amp)
		mul.append(exp(-(decay + k * 1.8) / RATE))
		w.append(TAU * f * k / RATE)
	for i in count:
		var s := 0.0
		for h in harmonics:
			s += env[h] * sin(w[h] * i)
			env[h] *= mul[h]
		buf[posmod(start + i, n)] += s * minf(i / (RATE / 400.0), 1.0)


## Tbal : frappe grave (balayage 95 -> 50 Hz) ou claque (bruit + tonique courte).
static func _drum(buf: PackedFloat32Array, start: int, amp: float, low: bool) -> void:
	var n := buf.size()
	var count := int((0.45 if low else 0.15) * RATE)
	for i in count:
		var t := float(i) / RATE
		var s: float
		if low:
			s = sin(TAU * (50.0 * t + 45.0 * (1.0 - exp(-25.0 * t)) / 25.0)) * exp(-7.0 * t)
		else:
			s = (randf_range(-1.0, 1.0) * 0.6 + sin(TAU * 210.0 * t)) * exp(-35.0 * t)
		buf[posmod(start + i, n)] += s * amp


## Claquement de mains : 3 micro-impacts de bruit rapprochés.
static func _clap(buf: PackedFloat32Array, start: int) -> void:
	var n := buf.size()
	for burst in 3:
		var off := start + int(burst * 0.011 * RATE)
		for i in int(0.05 * RATE):
			var t := float(i) / RATE
			buf[posmod(off + i, n)] += randf_range(-1.0, 1.0) * exp(-60.0 * t) * 0.16
