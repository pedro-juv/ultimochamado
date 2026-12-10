class_name Synth
extends RefCounted
## Sintetizador simples: gera efeitos e músicas em AudioStreamWAV (mono, 16 bits).
## Cada instância tem seu próprio buffer, então pode rodar numa thread.

const RATE := 22050

var b := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()


func _init(seconds: float, seed_value: int = 1) -> void:
	b.resize(maxi(int(seconds * RATE), 1))
	_rng.seed = seed_value


static func midi(n: float) -> float:
	return 440.0 * pow(2.0, (n - 69.0) / 12.0)


func tone(start: float, dur: float, f0: float, f1: float, wave: String, vol: float, attack: float = 0.003, decay: float = 1.0, duty: float = 0.5, vibrato: float = 0.0) -> void:
	var i0 := int(start * RATE)
	var n := int(dur * RATE)
	var phase := 0.0
	for i in n:
		var idx := i0 + i
		if idx >= b.size():
			break
		var t := float(i) / n
		var f := lerpf(f0, f1, t)
		if vibrato > 0.0:
			f *= 1.0 + sin(float(i) / RATE * 38.0) * vibrato
		phase += f / RATE
		var p := phase - floorf(phase)
		var s := 0.0
		match wave:
			"sine":
				s = sin(TAU * p)
			"saw":
				s = 2.0 * p - 1.0
			"tri":
				s = 4.0 * absf(p - 0.5) - 1.0
			_:
				s = 1.0 if p < duty else -1.0
		var env := pow(1.0 - t, decay)
		var a := float(i) / RATE
		if a < attack:
			env *= a / attack
		b[idx] += s * env * vol


func noise(start: float, dur: float, vol: float, cut0: float, cut1: float, decay: float = 1.0, highpass: bool = false, attack: float = 0.002) -> void:
	var i0 := int(start * RATE)
	var n := int(dur * RATE)
	var low := 0.0
	for i in n:
		var idx := i0 + i
		if idx >= b.size():
			break
		var t := float(i) / n
		var cut := lerpf(cut0, cut1, t)
		var k := clampf(1.0 - exp(-TAU * cut / RATE), 0.0, 1.0)
		var raw := _rng.randf_range(-1.0, 1.0)
		low += (raw - low) * k
		var s := (raw - low) if highpass else low
		var env := pow(1.0 - t, decay)
		var a := float(i) / RATE
		if a < attack:
			env *= a / attack
		b[idx] += s * env * vol * (1.0 if highpass else 1.6)


func soft_clip(gain: float = 1.0) -> void:
	for i in b.size():
		var x := b[i] * gain
		b[i] = x / (1.0 + absf(x))


func to_wav(loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(b.size() * 2)
	for i in b.size():
		bytes.encode_s16(i * 2, int(clampf(b[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = bytes
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = b.size()
	return s


## Trilha synthwave escura: baixo, arpejo, pad e bateria. Progressão em acordes menores.
static func track(bpm: float, roots: Array, seed_value: int, intense: bool) -> AudioStreamWAV:
	var beat := 60.0 / bpm
	var step := beat / 4.0
	var bars := roots.size()
	var s := Synth.new(bars * 4.0 * beat + 0.01, seed_value)
	var arp_shape := [0, 7, 12, 15, 12, 7, 3, 7] if not intense else [0, 12, 7, 15, 0, 12, 19, 15]
	for bar in bars:
		var root: int = roots[bar]
		var bar_t := bar * 4.0 * beat
		# pad: acorde menor sustentado
		for iv: int in [0, 3, 7]:
			for det: float in [-0.12, 0.12]:
				s.tone(bar_t, 4.0 * beat, midi(root + 12 + iv + det), midi(root + 12 + iv + det), "saw", 0.018, 0.35, 0.4)
		for st in 16:
			var t := bar_t + st * step
			# baixo em colcheias (oitavado no contratempo)
			if st % 2 == 0:
				var n := root - 12 + (12 if st % 8 == 6 else 0)
				s.tone(t, step * 1.7, midi(n), midi(n), "tri", 0.3, 0.004, 1.4)
				s.tone(t, step * 1.2, midi(n), midi(n), "square", 0.05, 0.004, 2.0)
			# arpejo em semicolcheias
			var an: int = root + 24 + int(arp_shape[st % arp_shape.size()])
			s.tone(t, step * 0.85, midi(an), midi(an), "square", 0.045 if not intense else 0.055, 0.002, 2.2, 0.25)
			# bateria
			if st % 8 == 0 or (intense and st % 4 == 0):
				s.tone(t, 0.18, 130.0, 42.0, "sine", 0.55, 0.001, 2.5)
			if st % 8 == 4:
				s.noise(t, 0.16, 0.28, 3500.0, 1200.0, 2.0)
				s.tone(t, 0.08, 220.0, 160.0, "tri", 0.15, 0.001, 2.0)
			if st % 2 == 1 or intense:
				s.noise(t, 0.035, 0.12 if st % 2 == 1 else 0.06, 9000.0, 9000.0, 3.0, true)
	s.soft_clip(1.3)
	return s.to_wav(true)
