extends Node
## Sound effects (autoload "Sfx"). Every sound is synthesised in code from
## a short recipe of tones and noise, so the game needs no audio files.
## Call `Sfx.play("hit")`. Volume comes from the master bus, which the
## Sound volume setting controls.

const MIX_RATE := 22050
const PLAYERS := 12
## The same sound will not restart within this many seconds, so a sweep
## that hits five enemies at once does not get five times as loud.
const MIN_GAP := 0.045

## Each sound is a list of voices mixed together. A voice is a dictionary:
##   w: "sine", "tri", "square", "saw" or "noise"
##   f: start frequency in Hz, to: end frequency (defaults to f)
##   at: start time, d: length (seconds), v: volume 0..1
##   a: attack time, c: decay curve (higher fades faster, 0 holds)
##   lp: low-pass for noise, 0..1 (lower is darker)
const RECIPES := {
	# Menus
	"tap": [{"w": "sine", "f": 950, "to": 650, "d": 0.06, "v": 0.45}],
	"pick": [{"w": "tri", "f": 523, "d": 0.09, "v": 0.45},
		{"w": "tri", "f": 784, "at": 0.06, "d": 0.18, "v": 0.45}],
	"reward": [{"w": "tri", "f": 523, "d": 0.12, "v": 0.35},
		{"w": "tri", "f": 659, "at": 0.06, "d": 0.12, "v": 0.35},
		{"w": "tri", "f": 784, "at": 0.12, "d": 0.12, "v": 0.35},
		{"w": "tri", "f": 1047, "at": 0.18, "d": 0.5, "v": 0.4},
		{"w": "sine", "f": 2093, "at": 0.18, "d": 0.5, "v": 0.12},
		{"w": "noise", "at": 0.18, "d": 0.4, "v": 0.08, "lp": 0.9, "c": 3}],
	"coins": [{"w": "square", "f": 1319, "d": 0.08, "v": 0.14, "c": 0},
		{"w": "square", "f": 1760, "at": 0.07, "d": 0.3, "v": 0.14}],

	# Answering
	"swipe": [{"w": "noise", "d": 0.2, "v": 0.35, "lp": 0.12, "a": 0.07, "c": 1.5}],
	"correct": [{"w": "tri", "f": 660, "d": 0.12, "v": 0.45},
		{"w": "tri", "f": 990, "at": 0.08, "d": 0.28, "v": 0.45},
		{"w": "sine", "f": 1980, "at": 0.08, "d": 0.2, "v": 0.1}],
	"wrong": [{"w": "square", "f": 220, "to": 150, "d": 0.3, "v": 0.2, "c": 1},
		{"w": "square", "f": 233, "to": 160, "d": 0.3, "v": 0.16, "c": 1}],

	# Fighting
	"hit": [{"w": "sine", "f": 200, "to": 60, "d": 0.14, "v": 0.8},
		{"w": "noise", "d": 0.07, "v": 0.4, "lp": 0.5}],
	"crit": [{"w": "sine", "f": 220, "to": 50, "d": 0.2, "v": 0.9},
		{"w": "noise", "d": 0.1, "v": 0.5, "lp": 0.7},
		{"w": "tri", "f": 1400, "to": 1900, "at": 0.02, "d": 0.22, "v": 0.25}],
	"die": [{"w": "square", "f": 520, "to": 70, "d": 0.32, "v": 0.18, "c": 1},
		{"w": "noise", "d": 0.22, "v": 0.3, "lp": 0.3}],
	"hurt": [{"w": "sine", "f": 130, "to": 45, "d": 0.26, "v": 1.0},
		{"w": "noise", "d": 0.15, "v": 0.5, "lp": 0.18}],
	"block": [{"w": "tri", "f": 1800, "d": 0.14, "v": 0.3},
		{"w": "tri", "f": 2650, "d": 0.09, "v": 0.18},
		{"w": "noise", "d": 0.03, "v": 0.2, "lp": 0.8}],
	"heal": [{"w": "sine", "f": 523, "d": 0.2, "v": 0.3},
		{"w": "sine", "f": 659, "at": 0.06, "d": 0.2, "v": 0.3},
		{"w": "sine", "f": 784, "at": 0.12, "d": 0.2, "v": 0.3},
		{"w": "sine", "f": 1047, "at": 0.18, "d": 0.3, "v": 0.3}],
	"shield": [{"w": "tri", "f": 400, "to": 820, "d": 0.3, "v": 0.3, "c": 1},
		{"w": "sine", "f": 1240, "at": 0.1, "d": 0.28, "v": 0.14}],
	"freeze": [{"w": "sine", "f": 2400, "to": 1600, "d": 0.3, "v": 0.18},
		{"w": "tri", "f": 3200, "at": 0.04, "d": 0.2, "v": 0.1},
		{"w": "noise", "d": 0.25, "v": 0.12, "lp": 0.95, "c": 3}],

	# Weapon effects
	"zap": [{"w": "saw", "f": 1300, "to": 250, "d": 0.16, "v": 0.2},
		{"w": "noise", "d": 0.16, "v": 0.3, "lp": 1.0}],
	"boom": [{"w": "noise", "d": 0.6, "v": 0.9, "lp": 0.07, "c": 1.6},
		{"w": "sine", "f": 95, "to": 30, "d": 0.5, "v": 0.7}],
	"throw": [{"w": "noise", "d": 0.13, "v": 0.3, "lp": 0.3, "a": 0.04, "c": 1.5},
		{"w": "sine", "f": 600, "to": 950, "d": 0.1, "v": 0.08}],
	"beam": [{"w": "saw", "f": 300, "to": 1200, "d": 0.4, "v": 0.14, "c": 1},
		{"w": "sine", "f": 600, "to": 2400, "d": 0.4, "v": 0.14, "c": 1}],
	"vortex": [{"w": "saw", "f": 160, "to": 60, "d": 0.6, "v": 0.18, "a": 0.1, "c": 1},
		{"w": "noise", "d": 0.6, "v": 0.4, "lp": 0.05, "a": 0.2, "c": 1}],

	# Run moments
	"level_up": [{"w": "square", "f": 523, "d": 0.16, "v": 0.15},
		{"w": "square", "f": 659, "at": 0.08, "d": 0.16, "v": 0.15},
		{"w": "square", "f": 784, "at": 0.16, "d": 0.16, "v": 0.15},
		{"w": "square", "f": 1047, "at": 0.24, "d": 0.45, "v": 0.17},
		{"w": "tri", "f": 523, "at": 0.24, "d": 0.45, "v": 0.3}],
	"wave": [{"w": "tri", "f": 392, "d": 0.14, "v": 0.4},
		{"w": "tri", "f": 523, "at": 0.12, "d": 0.32, "v": 0.45},
		{"w": "noise", "d": 0.08, "v": 0.25, "lp": 0.15}],
	"boss": [{"w": "saw", "f": 110, "d": 0.9, "v": 0.22, "a": 0.03, "c": 1},
		{"w": "saw", "f": 116.5, "d": 0.9, "v": 0.18, "a": 0.03, "c": 1},
		{"w": "sine", "f": 55, "d": 1.0, "v": 0.7, "c": 1},
		{"w": "noise", "d": 0.5, "v": 0.5, "lp": 0.05}],
	"game_over": [{"w": "tri", "f": 392, "d": 0.28, "v": 0.4},
		{"w": "tri", "f": 330, "at": 0.25, "d": 0.28, "v": 0.4},
		{"w": "tri", "f": 262, "at": 0.5, "d": 0.8, "v": 0.45, "c": 1.2},
		{"w": "sine", "f": 131, "at": 0.5, "d": 0.8, "v": 0.3, "c": 1.2}],
}

## Sounds that get a small random pitch change each time, so repeats do
## not sound robotic.
const VARIED := ["hit", "crit", "die", "hurt", "block", "zap", "throw", "swipe", "tap"]

var _streams := {}
var _last_played := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	# Keep playing in the pause menu.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in PLAYERS:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	# Build the sounds a few per frame so startup does not stall.
	for id: String in RECIPES:
		if not _streams.has(id):
			_streams[id] = build(RECIPES[id])
			await get_tree().process_frame


func play(id: String, volume_db := 0.0) -> void:
	if not RECIPES.has(id):
		push_warning("Unknown sound: " + id)
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_played.get(id, -1.0) < MIN_GAP:
		return
	_last_played[id] = now
	if not _streams.has(id):
		_streams[id] = build(RECIPES[id])
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[id]
	p.volume_db = volume_db
	p.pitch_scale = randf_range(0.92, 1.08) if id in VARIED else 1.0
	p.play()


## Mixes a recipe into a 16 bit mono sample.
static func build(voices: Array) -> AudioStreamWAV:
	var length := 0.0
	for voice: Dictionary in voices:
		length = maxf(length, voice.get("at", 0.0) + voice.d)
	var count := int(length * MIX_RATE) + 1
	var mix := PackedFloat32Array()
	mix.resize(count)
	for voice: Dictionary in voices:
		_add_voice(mix, voice)
	var peak := 0.0
	for s in mix:
		peak = maxf(peak, absf(s))
	var gain := 0.9 / peak if peak > 0.9 else 1.0
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, int(clampf(mix[i] * gain, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	return wav


static func _add_voice(mix: PackedFloat32Array, voice: Dictionary) -> void:
	var wave: String = voice.w
	var f0: float = voice.get("f", 440.0)
	var f1: float = voice.get("to", f0)
	var dur: float = voice.d
	var vol: float = voice.get("v", 0.5)
	var attack: float = voice.get("a", 0.004)
	var curve: float = voice.get("c", 2.0)
	var lp: float = voice.get("lp", 1.0)
	var start := int(voice.get("at", 0.0) * MIX_RATE)
	var n := int(dur * MIX_RATE)
	var phase := 0.0
	var low := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		var x := float(i) / n
		var env := minf(1.0, t / attack) if attack > 0.0 else 1.0
		if curve > 0.0:
			env *= pow(1.0 - x, curve)
		else:
			env *= minf(1.0, (1.0 - x) * 20.0)
		# Exponential sweep sounds more natural than a straight one.
		var freq := f0 * pow(f1 / f0, x)
		phase = fmod(phase + freq / MIX_RATE, 1.0)
		var s := 0.0
		match wave:
			"sine":
				s = sin(phase * TAU)
			"tri":
				s = 4.0 * absf(phase - 0.5) - 1.0
			"square":
				s = 1.0 if phase < 0.5 else -1.0
			"saw":
				s = 2.0 * phase - 1.0
			"noise":
				low += (randf_range(-1.0, 1.0) - low) * lp
				s = low * (1.0 + (1.0 - lp) * 2.0)
		var j := start + i
		if j < mix.size():
			mix[j] += s * env * vol
