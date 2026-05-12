extends Node

## Tạo âm thanh procedural — trống trận, nhạc nền, sfx.
## Autoload singleton — truy cập qua SfxGenerator.

var _cache: Dictionary = {}
const SR := 22050  # Sample rate


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


# ═══════════════════════════════════════════════
# SPLASH INTRO — Nhạc mở đầu hào hùng (Vietnamese folk rising)
# Trống trận + Đàn tranh + Sáo trúc
# ═══════════════════════════════════════════════
func create_splash_intro() -> AudioStreamWAV:
	if _cache.has("splash_intro"):
		return _cache["splash_intro"]
	var dur := 4.0
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	
	# Vietnamese pentatonic: C D E G A (Đô Rê Mi Sol La)
	var penta: Array[float] = [261.63, 293.66, 329.63, 392.0, 440.0]
	
	for i in count:
		var t := float(i) / SR
		var val := 0.0
		var g_fade := minf(t / 0.4, 1.0) * minf((dur - t) / 0.6, 1.0)
		var rise := minf(t / dur, 1.0)
		var rise_sq := rise * rise
		
		# ── Trống trận (war drums) — accelerating rolls ──
		var roll_speed := 4.0 + rise * 20.0  # accelerates from slow to frantic
		var roll_t := fmod(t * roll_speed, 1.0)
		var drum_env := exp(-roll_t * 5.0) * rise_sq * 0.4
		val += sin(roll_t * 50.0 * TAU) * drum_env       # deep body
		val += sin(roll_t * 75.0 * TAU) * drum_env * 0.5  # mid punch
		val += sin(roll_t * 200.0 * TAU) * drum_env * exp(-roll_t * 20.0) * 0.3  # attack transient
		
		# ── Đàn tranh (zither) — plucked ascending pentatonic ──
		var tranh_spd := 0.45 - rise * 0.15  # notes get faster
		var t_idx := int(t / tranh_spd) % penta.size()
		var t_t := fmod(t, tranh_spd)
		var tranh_freq: float = penta[t_idx]
		var tranh_env := exp(-t_t * 5.0) * 0.15 * rise
		val += sin(t * tranh_freq * TAU) * tranh_env
		val += sin(t * tranh_freq * 2.0 * TAU) * tranh_env * 0.45  # bright harmonic
		val += sin(t * tranh_freq * 3.0 * TAU) * tranh_env * 0.2
		# Pluck noise burst
		val += randf_range(-0.4, 0.4) * exp(-t_t * 30.0) * 0.06 * rise
		
		# ── Sáo trúc (bamboo flute) — enters in 2nd half ──
		if t > 1.5:
			var fl_t := t - 1.5
			var fl_rise := minf(fl_t / 1.0, 1.0)
			var fl_idx := int(fl_t / 0.6) % penta.size()
			var fl_note_t := fmod(fl_t, 0.6)
			var fl_freq: float = penta[fl_idx] * 2.0  # octave up
			var fl_atk := minf(fl_note_t / 0.08, 1.0)
			var fl_rel := minf((0.6 - fl_note_t) / 0.15, 1.0)
			var fl_env := fl_atk * fl_rel * 0.1 * fl_rise
			var vib := sin(t * 5.5 * TAU) * 3.0
			val += sin(t * (fl_freq + vib) * TAU) * fl_env
			# Breath noise
			val += randf_range(-0.2, 0.2) * fl_env * 0.3
			val += sin(t * (fl_freq * 2.0 + vib * 0.5) * TAU) * fl_env * 0.12
		
		# ── Building drone (đàn bầu feel) ──
		var drone_freq := 130.81 + rise * 30.0  # C3 rising
		val += sin(t * drone_freq * TAU) * 0.08 * rise
		val += sin(t * drone_freq * 1.5 * TAU) * 0.04 * rise  # fifth
		
		# ── Crescendo energy (noise + shimmer) ──
		val += randf_range(-0.06, 0.06) * rise_sq * rise
		var trem := sin(t * 10.0 * TAU) * 0.4 + 0.6
		val += sin(t * 523.25 * TAU) * 0.03 * rise_sq * trem
		val += sin(t * 659.25 * TAU) * 0.02 * rise_sq * trem
		
		_write_sample(data, i, val * g_fade * 0.8)
	
	var stream := _make_stream(data)
	_cache["splash_intro"] = stream
	return stream


# ═══════════════════════════════════════════════
# LOGO SFX — Dồn dập! Gong + trống dồn + đàn tranh stinger
# Âm thanh xuất hiện logo mạnh mẽ, intense
# ═══════════════════════════════════════════════
func create_logo_sfx() -> AudioStreamWAV:
	if _cache.has("logo_sfx"):
		return _cache["logo_sfx"]
	var dur := 2.5
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	
	for i in count:
		var t := float(i) / SR
		var val := 0.0
		var g_fade := minf(t / 0.01, 1.0) * minf((dur - t) / 0.8, 1.0)
		
		# ── GONG HIT — massive metallic impact ──
		var gong_env := exp(-t * 1.8)
		val += sin(t * 65.0 * TAU) * 0.35 * gong_env    # deep fundamental
		val += sin(t * 130.0 * TAU) * 0.2 * gong_env     # octave
		val += sin(t * 195.0 * TAU) * 0.12 * gong_env    # fifth
		val += sin(t * 390.0 * TAU) * 0.06 * exp(-t * 3.0)  # shimmer
		# Metallic inharmonic overtones (gong character)
		val += sin(t * 312.0 * TAU) * 0.08 * exp(-t * 2.5)
		val += sin(t * 478.0 * TAU) * 0.05 * exp(-t * 3.5)
		val += sin(t * 735.0 * TAU) * 0.03 * exp(-t * 4.0)
		# Gong attack transient
		val += randf_range(-1.0, 1.0) * exp(-t * 40.0) * 0.25
		
		# ── Rapid drum hits (dồn dập — frantic buildup) ──
		# 5 drum hits in rapid succession: t=0.0, 0.12, 0.22, 0.30, 0.36
		var hits: Array[float] = [0.0, 0.12, 0.22, 0.30, 0.36]
		var hit_vol: Array[float] = [0.5, 0.35, 0.4, 0.35, 0.55]
		for hi in hits.size():
			var ht := t - hits[hi]
			if ht >= 0.0 and ht < 0.2:
				var d_env := exp(-ht * 12.0) * hit_vol[hi]
				val += sin(ht * 55.0 * TAU) * d_env
				val += sin(ht * 82.0 * TAU) * d_env * 0.4
				val += sin(ht * 250.0 * TAU) * d_env * exp(-ht * 25.0) * 0.3
		
		# ── Đàn tranh stinger (bright ascending arpeggio) ──
		if t > 0.2 and t < 1.2:
			var st := t - 0.2
			var stinger_notes: Array[float] = [392.0, 523.25, 659.25, 880.0, 1046.5]
			var s_idx := int(st / 0.12) % stinger_notes.size()
			var s_t := fmod(st, 0.12)
			var s_freq: float = stinger_notes[mini(s_idx, stinger_notes.size() - 1)]
			var s_env := exp(-s_t * 8.0) * 0.12 * minf(st / 0.1, 1.0)
			val += sin(t * s_freq * TAU) * s_env
			val += sin(t * s_freq * 2.0 * TAU) * s_env * 0.35
		
		# ── Sustained power chord (after impact settles) ──
		if t > 0.5:
			var ch_t := t - 0.5
			var ch_env := minf(ch_t / 0.3, 1.0) * exp(-ch_t * 1.5) * 0.08
			val += sin(t * 130.81 * TAU) * ch_env  # C3
			val += sin(t * 196.0 * TAU) * ch_env * 0.7   # G3
			val += sin(t * 261.63 * TAU) * ch_env * 0.5   # C4
		
		_write_sample(data, i, val * g_fade * 0.85)
	
	var stream := _make_stream(data)
	_cache["logo_sfx"] = stream
	return stream


# ═══════════════════════════════════════════════
# LOGO DISAPPEAR — Reverse swoosh + echo fade
# ═══════════════════════════════════════════════
func create_logo_disappear_sfx() -> AudioStreamWAV:
	if _cache.has("logo_disappear"):
		return _cache["logo_disappear"]
	var dur := 0.8
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	
	for i in count:
		var t := float(i) / SR
		var val := 0.0
		var phase := t / dur
		
		# Reverse sweep — frequency rises then cuts
		var sweep_env := sin(phase * PI * 0.7) * exp(-t * 2.5) * 0.4
		var sweep_freq := 150.0 + phase * phase * 3000.0
		val += sin(t * sweep_freq * TAU * 0.01) * sweep_env
		val += randf_range(-1.0, 1.0) * sweep_env * 0.35
		
		# Fading gong echo
		var echo_env := exp(-t * 3.0) * 0.15
		val += sin(t * 65.0 * TAU) * echo_env
		val += sin(t * 130.0 * TAU) * echo_env * 0.4
		val += sin(t * 312.0 * TAU) * echo_env * 0.15
		
		# Sub drop
		var drop_freq := 100.0 * exp(-t * 4.0) + 30.0
		val += sin(t * drop_freq * TAU) * exp(-t * 3.0) * 0.2
		
		_write_sample(data, i, val * 0.8)
	
	var stream := _make_stream(data)
	_cache["logo_disappear"] = stream
	return stream


# ═══════════════════════════════════════════════
# DRUM HIT — Tiếng trống trận (splash)
# ═══════════════════════════════════════════════
func create_drum_hit() -> AudioStreamWAV:
	if _cache.has("drum_hit"):
		return _cache["drum_hit"]
	var dur := 1.2
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	
	for i in count:
		var t := float(i) / SR
		var env1 := exp(-t * 4.0)
		var val := sin(t * 55.0 * TAU) * 0.6 * env1
		val += sin(t * 82.0 * TAU) * 0.35 * env1
		val += sin(t * 110.0 * TAU) * 0.2 * exp(-t * 6.0)
		val += sin(t * 300.0 * TAU) * 0.4 * exp(-t * 30.0)
		val += sin(t * 41.0 * TAU) * 0.3 * env1
		_write_sample(data, i, val * 0.85)
	
	var stream := _make_stream(data)
	_cache["drum_hit"] = stream
	return stream


# ═══════════════════════════════════════════════
# SWOOSH — Chuyển cảnh
# ═══════════════════════════════════════════════
func create_swoosh() -> AudioStreamWAV:
	if _cache.has("swoosh"):
		return _cache["swoosh"]
	var dur := 0.6
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	
	for i in count:
		var t := float(i) / SR
		var env := sin(t / dur * PI) * 0.5
		var noise := randf_range(-1.0, 1.0)
		var sweep := sin(t * (150.0 + t * 500.0) * TAU * 0.01)
		_write_sample(data, i, noise * sweep * env)
	
	var stream := _make_stream(data)
	_cache["swoosh"] = stream
	return stream


# ═══════════════════════════════════════════════
# KEY TICK — Tiếng gõ bàn phím cơ
# ═══════════════════════════════════════════════
func create_key_tick() -> AudioStreamWAV:
	if _cache.has("key_tick"):
		return _cache["key_tick"]
	var dur := 0.12
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	
	for i in count:
		var t := float(i) / SR
		var impact := exp(-t * 35.0)
		var val := sin(t * 800.0 * TAU) * 0.25 * impact
		val += sin(t * 1500.0 * TAU) * 0.15 * impact
		val += sin(t * 2000.0 * TAU) * 0.08 * exp(-t * 50.0)
		var spring_t := maxf(t - 0.015, 0.0)
		var spring := exp(-spring_t * 45.0) * 0.12
		val += sin(spring_t * 1200.0 * TAU) * spring
		val += randf_range(-0.18, 0.18) * exp(-t * 40.0)
		_write_sample(data, i, val)
	
	var stream := _make_stream(data)
	_cache["key_tick"] = stream
	return stream


# ═══════════════════════════════════════════════
# CINEMATIC — Nhạc hào hùng, epic, chiến đấu
# Taiko drums + brass melody + power strings
# ═══════════════════════════════════════════════
func create_cinematic_music() -> AudioStreamWAV:
	if _cache.has("cinematic"):
		return _cache["cinematic"]
	var dur := 18.0
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	
	# Heroic melody — pentatonic major (Sol La Đô Rê Mi)
	var hero_notes: Array[float] = [
		196.0, 220.0, 261.63, 293.66, 329.63,   # ascending
		261.63, 329.63, 392.0, 329.63, 261.63,   # peak and back
		220.0, 261.63, 329.63, 392.0, 440.0,     # second rise
		392.0, 329.63, 261.63, 220.0, 196.0,     # resolve
	]
	var bpm := 88.0
	var beat_dur := 60.0 / bpm
	
	for i in count:
		var t := float(i) / SR
		var val := 0.0
		var g_fade := minf(t / 1.5, 1.0) * minf((dur - t) / 2.0, 1.0)
		var phase := t / dur
		var intensity := minf(phase * 1.3, 1.0) * 0.4 + 0.6
		
		# ── Taiko drums — strong, heroic ──
		var drum_t := fmod(t, beat_dur)
		var beat8 := int(t / beat_dur) % 8
		var drum_env := 0.0
		if beat8 == 0 or beat8 == 4:
			drum_env = exp(-drum_t * 4.0) * 0.5 * intensity
		elif beat8 == 2 or beat8 == 6:
			drum_env = exp(-drum_t * 6.0) * 0.3 * intensity
		elif beat8 == 3 or beat8 == 7:
			drum_env = exp(-drum_t * 8.0) * 0.2 * intensity
		val += sin(drum_t * 55.0 * TAU) * drum_env
		val += sin(drum_t * 82.0 * TAU) * drum_env * 0.5
		val += sin(drum_t * 250.0 * TAU) * drum_env * exp(-drum_t * 18.0) * 0.35
		
		# ── Heroic brass melody ──
		var note_dur := beat_dur * 1.5
		var n_idx := int(t / note_dur) % hero_notes.size()
		var n_t := fmod(t, note_dur)
		var freq: float = hero_notes[n_idx]
		var brass_env := exp(-n_t * 1.2) * 0.22 * intensity
		val += sin(t * freq * TAU) * brass_env
		val += sin(t * freq * 2.0 * TAU) * brass_env * 0.4
		val += sin(t * freq * 3.0 * TAU) * brass_env * 0.15
		var vib := sin(t * 5.0 * TAU) * 2.5
		val += sin(t * (freq + vib) * TAU) * brass_env * 0.1
		
		# ── Power fifths (hòa âm mạnh) ──
		var chord_idx := int(t / (beat_dur * 4.0)) % 4
		var roots: Array[float] = [130.81, 146.83, 164.81, 130.81]
		var root: float = roots[chord_idx]
		var ch_env := 0.1 * intensity
		val += sin(t * root * TAU) * ch_env
		val += sin(t * root * 1.5 * TAU) * ch_env * 0.7
		val += sin(t * root * 2.0 * TAU) * ch_env * 0.35
		
		# ── Strings (energy, tremolo) ──
		var str_trem := sin(t * 9.0 * TAU) * 0.35 + 0.65
		val += sin(t * 329.63 * TAU) * 0.04 * intensity * str_trem
		val += sin(t * 392.0 * TAU) * 0.03 * intensity * str_trem
		val += sin(t * 523.25 * TAU) * 0.02 * intensity * str_trem
		
		# ── Sub bass pulse ──
		var sub_t := fmod(t, beat_dur * 2.0)
		var sub_env := exp(-sub_t * 3.0) * 0.12 * intensity
		val += sin(sub_t * 41.0 * TAU) * sub_env
		
		_write_sample(data, i, val * g_fade * 0.75)
	
	var stream := _make_stream(data)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = int(SR * 2.0)
	stream.loop_end = count - int(SR * 2.0)
	_cache["cinematic"] = stream
	return stream


# ═══════════════════════════════════════════════
# MENU — Vietnamese Folk Mix, 82 BPM
# Đàn tranh + Sáo trúc + Trống con + Đàn bầu
# Hào hùng, tươi sáng — Heroic & Bright
# ═══════════════════════════════════════════════
func create_menu_melody() -> AudioStreamWAV:
	if _cache.has("menu_melody"):
		return _cache["menu_melody"]
	var dur := 20.0
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	
	# Vietnamese pentatonic major: C D E G A (Đô Rê Mi Sol La)
	var scale_lo: Array[float] = [130.81, 146.83, 164.81, 196.0, 220.0]
	var scale_mid: Array[float] = [261.63, 293.66, 329.63, 392.0, 440.0]
	var scale_hi: Array[float] = [523.25, 587.33, 659.25, 783.99, 880.0]
	
	# Đàn tranh main melody — heroic ascending/descending pattern
	var tranh_mel: Array[int] = [
		0, 2, 4, 3, 4, 2, 3, 4,   # ascending heroic phrase
		3, 4, 2, 0, 1, 3, 2, 0,   # resolving phrase
		2, 3, 4, 3, 2, 4, 3, 1,   # variation
		0, 1, 2, 4, 3, 2, 1, 0,   # gentle resolution
	]
	
	# Sáo trúc counter-melody — slower, lyrical
	var flute_mel: Array[int] = [4, 3, 2, 4, 3, 0, 2, 3, 4, 2, 0, 1]
	
	var bpm := 82.0
	var beat_dur := 60.0 / bpm
	
	for i in count:
		var t := float(i) / SR
		var val := 0.0
		var g_fade := minf(t / 1.5, 1.0) * minf((dur - t) / 2.0, 1.0)
		var phase := t / dur
		var intensity := 0.7 + phase * 0.3  # gradually brightens
		
		# ── Đàn tranh (16-string zither) — main melody ──
		var tranh_spd := beat_dur * 0.75  # upbeat tempo
		var tr_idx := int(t / tranh_spd) % tranh_mel.size()
		var tr_t := fmod(t, tranh_spd)
		var tr_note: float = scale_mid[tranh_mel[tr_idx]]
		var tr_env := exp(-tr_t * 4.5) * 0.16 * intensity
		# Plucked string with bright harmonics
		val += sin(t * tr_note * TAU) * tr_env
		val += sin(t * tr_note * 2.0 * TAU) * tr_env * 0.5    # 2nd harmonic (bright)
		val += sin(t * tr_note * 3.0 * TAU) * tr_env * 0.25   # 3rd harmonic
		val += sin(t * tr_note * 4.0 * TAU) * tr_env * 0.1    # sparkle
		# Pluck attack noise
		val += randf_range(-0.3, 0.3) * exp(-tr_t * 40.0) * 0.05 * intensity
		
		# ── Trống con (small drum) — light rhythmic pattern ──
		var beat8 := int(t / (beat_dur * 0.5)) % 8
		var d_t := fmod(t, beat_dur * 0.5)
		# Pattern: X . x . X . . x  (X=accent, x=ghost)
		if beat8 == 0 or beat8 == 4:
			# Accent hit
			var d_env := exp(-d_t * 10.0) * 0.15 * intensity
			val += sin(d_t * 180.0 * TAU) * d_env        # higher pitched small drum
			val += sin(d_t * 280.0 * TAU) * d_env * 0.3   # overtone
			val += randf_range(-0.5, 0.5) * exp(-d_t * 35.0) * 0.04  # stick attack
		elif beat8 == 2 or beat8 == 7:
			# Ghost hit
			var d_env := exp(-d_t * 14.0) * 0.07 * intensity
			val += sin(d_t * 200.0 * TAU) * d_env
		
		# ── Đàn bầu (monochord) — sliding bass notes ──
		var bau_spd := beat_dur * 4.0
		var bau_t := fmod(t, bau_spd)
		var bau_idx := int(t / bau_spd) % 4
		var bau_notes: Array[float] = [130.81, 146.83, 130.81, 110.0]
		var bau_note: float = bau_notes[bau_idx]
		# Slide from previous note (characteristic đàn bầu)
		var slide_from := bau_notes[(bau_idx + 3) % 4]
		var slide_amt := maxf(0.0, 1.0 - bau_t * 5.0)
		var bau_freq := bau_note + (slide_from - bau_note) * slide_amt
		var bau_env := minf(bau_t / 0.05, 1.0) * exp(-bau_t * 1.2) * 0.1 * intensity
		# Đàn bầu has a warm, slightly nasal tone
		val += sin(t * bau_freq * TAU) * bau_env
		val += sin(t * bau_freq * 2.0 * TAU) * bau_env * 0.6  # strong 2nd
		val += sin(t * bau_freq * 3.0 * TAU) * bau_env * 0.3  # nasal quality
		val += sin(t * bau_freq * 4.0 * TAU) * bau_env * 0.15
		# Slight vibrato on sustained notes
		var bau_vib := sin(t * 4.0 * TAU) * 1.5
		val += sin(t * (bau_freq + bau_vib) * TAU) * bau_env * 0.15
		
		# ── Warm drone (atmosphere) ──
		val += sin(t * 65.41 * TAU) * 0.04 * intensity    # C2
		val += sin(t * 98.0 * TAU) * 0.025 * intensity    # G2
		
		# ── Gentle woodblock accent (on beat 1, every 4 beats) ──
		var bar_t := fmod(t, beat_dur * 4.0)
		if bar_t < 0.08:
			var wb_env := exp(-bar_t * 30.0) * 0.06
			val += sin(bar_t * 800.0 * TAU) * wb_env
			val += sin(bar_t * 1200.0 * TAU) * wb_env * 0.5
		
		_write_sample(data, i, val * g_fade * 0.85)
	
	var stream := _make_stream(data)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = int(SR * 2.0)
	stream.loop_end = count - int(SR * 2.0)
	_cache["menu_melody"] = stream
	return stream


# ═══════════════════════════════════════════════
# COMBAT SFX — Sword Swing (whoosh)
# ═══════════════════════════════════════════════
func create_sword_swing() -> AudioStreamWAV:
	if _cache.has("sword_swing"):
		return _cache["sword_swing"]
	var dur := 0.2
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)

	for i in count:
		var t := float(i) / SR
		var env := sin(t / dur * PI) * 0.55
		var noise := randf_range(-1.0, 1.0)
		# Descending frequency sweep — classic whoosh
		var sweep_freq := 1800.0 - t * 6000.0
		var sweep := sin(t * sweep_freq * TAU * 0.01)
		# Add a tonal component for body
		var tone := sin(t * (400.0 + t * 800.0) * TAU) * 0.15 * env
		_write_sample(data, i, (noise * sweep * env * 0.6 + tone) * 0.8)

	var stream := _make_stream(data)
	_cache["sword_swing"] = stream
	return stream


# ═══════════════════════════════════════════════
# COMBAT SFX — Sword Hit (metal clang impact)
# ═══════════════════════════════════════════════
func create_sword_hit() -> AudioStreamWAV:
	if _cache.has("sword_hit"):
		return _cache["sword_hit"]
	var dur := 0.25
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)

	for i in count:
		var t := float(i) / SR
		var impact := exp(-t * 25.0)
		var val := 0.0
		# Metallic harmonics — inharmonic partials for clang
		val += sin(t * 1200.0 * TAU) * 0.3 * impact
		val += sin(t * 2400.0 * TAU) * 0.2 * exp(-t * 30.0)
		val += sin(t * 3100.0 * TAU) * 0.15 * exp(-t * 35.0)
		val += sin(t * 4700.0 * TAU) * 0.08 * exp(-t * 40.0)
		# Low thud body
		val += sin(t * 120.0 * TAU) * 0.35 * exp(-t * 12.0)
		# Transient click
		val += randf_range(-1.0, 1.0) * exp(-t * 60.0) * 0.25
		# Bright spark sizzle
		val += randf_range(-0.5, 0.5) * exp(-t * 20.0) * 0.12
		_write_sample(data, i, val * 0.75)

	var stream := _make_stream(data)
	_cache["sword_hit"] = stream
	return stream


# ═══════════════════════════════════════════════
# COMBAT SFX — Skill Q Dash (wind whoosh)
# ═══════════════════════════════════════════════
func create_skill_q_dash() -> AudioStreamWAV:
	if _cache.has("skill_q_dash"):
		return _cache["skill_q_dash"]
	var dur := 0.3
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)

	for i in count:
		var t := float(i) / SR
		# Fast attack, tapered release
		var env := minf(t / 0.03, 1.0) * exp(-maxf(t - 0.05, 0.0) * 6.0) * 0.6
		var noise := randf_range(-1.0, 1.0)
		# Rising then falling sweep — movement feel
		var phase := t / dur
		var sweep_freq := 600.0 + sin(phase * PI) * 2000.0
		var sweep := sin(t * sweep_freq * TAU * 0.01)
		# Sub-bass punch for weight
		var sub := sin(t * 80.0 * TAU) * 0.25 * exp(-t * 8.0)
		# Wind layer
		var wind := randf_range(-0.5, 0.5) * sin(phase * PI) * 0.3
		_write_sample(data, i, (noise * sweep * env + sub + wind * env) * 0.85)

	var stream := _make_stream(data)
	_cache["skill_q_dash"] = stream
	return stream


# ═══════════════════════════════════════════════
# COMBAT SFX — Skill Q Slice (sharp metallic cut)
# ═══════════════════════════════════════════════
func create_skill_q_slice() -> AudioStreamWAV:
	if _cache.has("skill_q_slice"):
		return _cache["skill_q_slice"]
	var dur := 0.2
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)

	for i in count:
		var t := float(i) / SR
		var impact := exp(-t * 30.0)
		var val := 0.0
		# Sharp descending metallic sweep
		var freq := 3000.0 * exp(-t * 15.0) + 200.0
		val += sin(t * freq * TAU * 0.1) * 0.35 * impact
		# Bright sizzle
		val += randf_range(-1.0, 1.0) * exp(-t * 25.0) * 0.3
		# Sub thump
		val += sin(t * 90.0 * TAU) * 0.3 * exp(-t * 10.0)
		# High metallic ring
		val += sin(t * 2200.0 * TAU) * 0.12 * exp(-t * 18.0)
		_write_sample(data, i, val * 0.8)

	var stream := _make_stream(data)
	_cache["skill_q_slice"] = stream
	return stream


# ═══════════════════════════════════════════════
# COMBAT SFX — Skill E Spin (multi-slash whoosh)
# ═══════════════════════════════════════════════
func create_skill_e_spin() -> AudioStreamWAV:
	if _cache.has("skill_e_spin"):
		return _cache["skill_e_spin"]
	var dur := 0.5
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)

	for i in count:
		var t := float(i) / SR
		var g_env := minf(t / 0.04, 1.0) * minf((dur - t) / 0.08, 1.0)
		var val := 0.0
		# 4 rapid whooshes within the spin duration
		var spin_rate := 8.0  # 4 spins in 0.5s
		var spin_t := fmod(t * spin_rate, 1.0)
		var spin_env := sin(spin_t * PI) * 0.5
		var noise := randf_range(-1.0, 1.0)
		var sweep := sin(spin_t * (1500.0 + spin_t * 2000.0) * TAU * 0.01)
		val += noise * sweep * spin_env
		# Tonal whoosh per rotation
		val += sin(t * (500.0 + sin(t * spin_rate * TAU) * 300.0) * TAU) * 0.12
		# Increasing intensity
		var intensity := 0.6 + t / dur * 0.4
		_write_sample(data, i, val * g_env * intensity * 0.7)

	var stream := _make_stream(data)
	_cache["skill_e_spin"] = stream
	return stream


# ═══════════════════════════════════════════════
# COMBAT SFX — Skill E Impact (energy burst)
# ═══════════════════════════════════════════════
func create_skill_e_impact() -> AudioStreamWAV:
	if _cache.has("skill_e_impact"):
		return _cache["skill_e_impact"]
	var dur := 0.35
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)

	for i in count:
		var t := float(i) / SR
		var val := 0.0
		# Heavy sub-bass impact
		val += sin(t * 60.0 * TAU) * 0.4 * exp(-t * 6.0)
		val += sin(t * 90.0 * TAU) * 0.25 * exp(-t * 8.0)
		# Mid crunch
		val += randf_range(-1.0, 1.0) * exp(-t * 15.0) * 0.3
		# Bright sparkle harmonics — magical energy
		val += sin(t * 1800.0 * TAU) * 0.15 * exp(-t * 12.0)
		val += sin(t * 2600.0 * TAU) * 0.1 * exp(-t * 16.0)
		val += sin(t * 3800.0 * TAU) * 0.06 * exp(-t * 20.0)
		# Descending power sweep
		var sweep_f := 1000.0 * exp(-t * 8.0) + 50.0
		val += sin(t * sweep_f * TAU * 0.1) * 0.2 * exp(-t * 5.0)
		_write_sample(data, i, val * 0.8)

	var stream := _make_stream(data)
	_cache["skill_e_impact"] = stream
	return stream


# ═══════════════════════════════════════════════
# COMBAT SFX — Enemy Hurt (dull thud + noise)
# ═══════════════════════════════════════════════
func create_enemy_hurt() -> AudioStreamWAV:
	if _cache.has("enemy_hurt"):
		return _cache["enemy_hurt"]
	var dur := 0.18
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)

	for i in count:
		var t := float(i) / SR
		var val := 0.0
		# Dull body thud
		val += sin(t * 150.0 * TAU) * 0.4 * exp(-t * 18.0)
		val += sin(t * 220.0 * TAU) * 0.2 * exp(-t * 22.0)
		# Armor/flesh noise burst
		val += randf_range(-1.0, 1.0) * exp(-t * 30.0) * 0.3
		# Short grunt-like formant
		val += sin(t * 350.0 * TAU) * 0.15 * exp(-t * 25.0)
		val += sin(t * 700.0 * TAU) * 0.08 * exp(-t * 30.0)
		_write_sample(data, i, val * 0.75)

	var stream := _make_stream(data)
	_cache["enemy_hurt"] = stream
	return stream


# ═══════════════════════════════════════════════
# COMBAT SFX — Enemy Death (dramatic fall)
# ═══════════════════════════════════════════════
func create_enemy_death() -> AudioStreamWAV:
	if _cache.has("enemy_death"):
		return _cache["enemy_death"]
	var dur := 0.4
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)

	for i in count:
		var t := float(i) / SR
		var val := 0.0
		# Descending impact tone — dramatic fall
		var freq := 250.0 * exp(-t * 4.0) + 40.0
		val += sin(t * freq * TAU) * 0.35 * exp(-t * 4.0)
		# Sub rumble
		val += sin(t * 45.0 * TAU) * 0.3 * exp(-t * 3.5)
		# Crumble/break noise
		var crumble := randf_range(-1.0, 1.0) * 0.35
		var crumble_env := exp(-t * 6.0) * minf(t / 0.01, 1.0)
		val += crumble * crumble_env
		# Metallic clatter
		val += sin(t * 800.0 * TAU) * 0.1 * exp(-t * 10.0)
		val += sin(t * 1300.0 * TAU) * 0.06 * exp(-t * 14.0)
		# Final thud
		val += sin(t * 60.0 * TAU) * 0.2 * exp(-maxf(t - 0.15, 0.0) * 8.0)
		_write_sample(data, i, val * 0.8)

	var stream := _make_stream(data)
	_cache["enemy_death"] = stream
	return stream


# ═══════════════════════════════════════════════
# ITEM PICKUP — Bright magical chime
# ═══════════════════════════════════════════════
func create_item_pickup() -> AudioStreamWAV:
	if _cache.has("item_pickup"):
		return _cache["item_pickup"]
	var dur := 0.8
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)

	for i in count:
		var t := float(i) / SR
		var val := 0.0
		var g_env := minf(t / 0.01, 1.0) * exp(-t * 2.5)

		# Ascending chime harmonics (C5 → E5 → G5 → C6)
		var chime_notes: Array[float] = [523.25, 659.25, 783.99, 1046.5]
		for ni in chime_notes.size():
			var note_delay: float = ni * 0.06
			if t > note_delay:
				var nt := t - note_delay
				var n_env := exp(-nt * 5.0) * 0.2
				var freq: float = chime_notes[ni]
				val += sin(nt * freq * TAU) * n_env
				val += sin(nt * freq * 2.0 * TAU) * n_env * 0.3
				val += sin(nt * freq * 3.0 * TAU) * n_env * 0.1

		# Sparkle shimmer (high frequency noise burst)
		val += randf_range(-0.3, 0.3) * exp(-t * 12.0) * 0.15

		# Bell-like resonance
		val += sin(t * 1568.0 * TAU) * 0.08 * exp(-t * 4.0)
		val += sin(t * 2093.0 * TAU) * 0.05 * exp(-t * 6.0)

		# Sub warmth
		val += sin(t * 261.63 * TAU) * 0.1 * exp(-t * 3.0)

		_write_sample(data, i, val * g_env * 1.2)

	var stream := _make_stream(data)
	_cache["item_pickup"] = stream
	return stream


# ═══════════════════════════════════════════════
# COMBAT — Bamboo Forest (dark, mysterious, martial)
# Shamisen + Taiko + Bamboo Flute + Forest ambience
# ═══════════════════════════════════════════════
func create_combat_bamboo_music() -> AudioStreamWAV:
	if _cache.has("combat_bamboo"):
		return _cache["combat_bamboo"]
	var dur := 24.0
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)

	# Minor pentatonic scale (Vietnamese/Japanese feel): A B C E F
	# Octave 3-4 for dark mood
	var scale: Array[float] = [220.0, 246.94, 261.63, 329.63, 349.23]
	var scale_hi: Array[float] = [440.0, 493.88, 523.25, 659.25, 698.46]

	# Shamisen melody pattern (plucked, sparse)
	var melody: Array[int] = [0, 2, 4, 3, 1, 0, 3, 4, 2, 1, 4, 3, 0, 2, 1, 4]

	# Flute melody (slower, haunting)
	var flute_mel: Array[int] = [4, 3, 2, 0, 1, 3, 4, 2]

	var bpm := 100.0
	var beat_dur := 60.0 / bpm

	for i in count:
		var t := float(i) / SR
		var val := 0.0
		var g_fade := minf(t / 2.0, 1.0) * minf((dur - t) / 2.5, 1.0)
		var phase := t / dur
		var intensity := 0.5 + phase * 0.5

		# ── Taiko drums — irregular tense pattern ──
		var beat16 := int(t / (beat_dur * 0.5)) % 16
		var drum_t := fmod(t, beat_dur * 0.5)

		# Main hits on 1, 4, 7, 10, 13 (irregular warrior rhythm)
		var is_drum_hit := beat16 == 0 or beat16 == 3 or beat16 == 6 or beat16 == 9 or beat16 == 12
		var is_accent := beat16 == 0 or beat16 == 6
		if is_drum_hit:
			var d_env := exp(-drum_t * (6.0 if is_accent else 10.0)) * (0.3 if is_accent else 0.18) * intensity
			val += sin(drum_t * 50.0 * TAU) * d_env
			val += sin(drum_t * 75.0 * TAU) * d_env * 0.5
			# Click transient
			val += sin(drum_t * 200.0 * TAU) * d_env * exp(-drum_t * 25.0) * 0.4

		# Ghost hits (quiet taps between main beats)
		if beat16 == 2 or beat16 == 5 or beat16 == 11 or beat16 == 14:
			var gt := fmod(t, beat_dur * 0.5)
			val += sin(gt * 90.0 * TAU) * exp(-gt * 18.0) * 0.06 * intensity

		# ── Shamisen plucked strings (dark, sharp attacks) ──
		var sham_spd := beat_dur * 0.75  # slightly syncopated
		var s_idx := int(t / sham_spd) % melody.size()
		var s_t := fmod(t, sham_spd)
		var s_note: float = scale[melody[s_idx]]
		var s_env := exp(-s_t * 6.0) * 0.14 * intensity

		# Sharp pluck attack
		val += sin(t * s_note * TAU) * s_env
		val += sin(t * s_note * 2.0 * TAU) * s_env * 0.5  # bright harmonic
		val += sin(t * s_note * 3.0 * TAU) * s_env * 0.25
		val += sin(t * s_note * 4.0 * TAU) * s_env * 0.12
		# Pluck noise burst
		val += randf_range(-0.5, 0.5) * exp(-s_t * 35.0) * 0.08 * intensity

		# ── Bamboo flute (breathy, haunting melody) ──
		var flute_spd := beat_dur * 3.0  # slow and sustained
		var f_idx := int(t / flute_spd) % flute_mel.size()
		var f_t := fmod(t, flute_spd)
		var f_note: float = scale_hi[flute_mel[f_idx]]
		# Slow attack, sustained, soft release
		var f_atk := minf(f_t / 0.15, 1.0)
		var f_rel := minf((flute_spd - f_t) / 0.3, 1.0)
		var f_env := f_atk * f_rel * 0.08 * intensity
		# Main tone with vibrato
		var vib := sin(t * 5.5 * TAU) * 3.0
		val += sin(t * (f_note + vib) * TAU) * f_env
		# Breathy noise component
		val += randf_range(-0.3, 0.3) * f_env * 0.35
		# Soft overtone
		val += sin(t * (f_note * 2.0 + vib * 0.5) * TAU) * f_env * 0.15

		# ── Drone bass (deep, ominous) ──
		var drone_note: float = 110.0  # A2
		var bar := int(t / (beat_dur * 8.0)) % 4
		if bar >= 2:
			drone_note = 98.0  # G#2 — darker tension
		var drone_env := 0.08 * intensity
		val += sin(t * drone_note * TAU) * drone_env
		val += sin(t * drone_note * 1.5 * TAU) * drone_env * 0.3  # fifth

		# ── Forest ambience (wind-like noise) ──
		var wind_env := sin(t * 0.15 * TAU) * 0.3 + 0.5
		val += randf_range(-0.08, 0.08) * wind_env * 0.3

		# Bamboo rustling (intermittent high-frequency clicks)
		if randf() < 0.003 * intensity:
			val += randf_range(-0.5, 0.5) * 0.06

		# ── Tension build (subtle) ──
		if phase > 0.5:
			var tension := (phase - 0.5) * 2.0
			val += sin(t * 87.0 * TAU) * 0.03 * tension  # low rumble
			val += sin(t * 55.0 * TAU) * 0.02 * tension

		_write_sample(data, i, val * g_fade * 0.85)

	var stream := _make_stream(data)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = int(SR * 2.5)
	stream.loop_end = count - int(SR * 2.5)
	_cache["combat_bamboo"] = stream
	return stream


# ═══════════════════════════════════════════════
# VICTORY FANFARE — Kèn đồng + trống hào hùng
# ═══════════════════════════════════════════════
func create_victory_fanfare() -> AudioStreamWAV:
	if _cache.has("victory_fanfare"):
		return _cache["victory_fanfare"]
	var dur := 3.0
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)

	# Ascending major arpeggio: C-E-G-C5
	var fanfare_notes: Array[float] = [261.63, 329.63, 392.0, 523.25, 659.25, 783.99, 1046.5]

	for i in count:
		var t := float(i) / SR
		var val := 0.0
		var g_fade := minf(t / 0.2, 1.0) * minf((dur - t) / 0.8, 1.0)
		var phase := t / dur

		# ── Heroic brass fanfare — ascending triumph ──
		var note_dur := 0.35
		var n_idx := int(t / note_dur)
		if n_idx >= fanfare_notes.size():
			n_idx = fanfare_notes.size() - 1
		var n_t := fmod(t, note_dur)
		var freq: float = fanfare_notes[n_idx]
		var brass_env := minf(n_t / 0.03, 1.0) * exp(-n_t * 1.5) * 0.28
		val += sin(t * freq * TAU) * brass_env
		val += sin(t * freq * 2.0 * TAU) * brass_env * 0.4
		val += sin(t * freq * 3.0 * TAU) * brass_env * 0.15
		# Vibrato
		val += sin(t * (freq + sin(t * 5.5 * TAU) * 3.0) * TAU) * brass_env * 0.1

		# ── Celebration drums — rapid crescendo ──
		var drum_spd := 0.25 - phase * 0.1
		var drum_t := fmod(t, maxf(drum_spd, 0.12))
		var d_env := exp(-drum_t * 8.0) * 0.25 * (0.5 + phase * 0.5)
		val += sin(drum_t * 60.0 * TAU) * d_env
		val += sin(drum_t * 90.0 * TAU) * d_env * 0.4
		val += sin(drum_t * 200.0 * TAU) * d_env * exp(-drum_t * 20.0) * 0.3

		# ── Shimmering high strings ──
		var str_trem := sin(t * 12.0 * TAU) * 0.3 + 0.7
		val += sin(t * 523.25 * TAU) * 0.04 * phase * str_trem
		val += sin(t * 659.25 * TAU) * 0.03 * phase * str_trem
		val += sin(t * 783.99 * TAU) * 0.025 * phase * str_trem

		# ── Bell chimes (end celebration) ──
		if t > 1.8:
			var bell_t := t - 1.8
			var bell_env := exp(-bell_t * 3.0) * 0.12
			val += sin(bell_t * 1046.5 * TAU) * bell_env
			val += sin(bell_t * 1318.5 * TAU) * bell_env * 0.6
			val += sin(bell_t * 1568.0 * TAU) * bell_env * 0.3

		# ── Power chord sustain ──
		var ch_env := 0.08 * phase
		val += sin(t * 130.81 * TAU) * ch_env
		val += sin(t * 196.0 * TAU) * ch_env * 0.7

		_write_sample(data, i, val * g_fade * 0.85)

	var stream := _make_stream(data)
	_cache["victory_fanfare"] = stream
	return stream


# ═══════════════════════════════════════════════
# DEFEAT DIRGE — Trầm buồn, bi thương
# ═══════════════════════════════════════════════
func create_defeat_dirge() -> AudioStreamWAV:
	if _cache.has("defeat_dirge"):
		return _cache["defeat_dirge"]
	var dur := 2.5
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)

	# Descending minor: Am-F-Dm-E (somber)
	var dirge_notes: Array[float] = [220.0, 196.0, 174.61, 164.81, 146.83, 130.81]

	for i in count:
		var t := float(i) / SR
		var val := 0.0
		var g_fade := minf(t / 0.3, 1.0) * minf((dur - t) / 1.0, 1.0)

		# ── Descending low brass — sad and heavy ──
		var note_dur := 0.4
		var n_idx := mini(int(t / note_dur), dirge_notes.size() - 1)
		var n_t := fmod(t, note_dur)
		var freq: float = dirge_notes[n_idx]
		var env := minf(n_t / 0.05, 1.0) * exp(-n_t * 2.0) * 0.22
		val += sin(t * freq * TAU) * env
		val += sin(t * freq * 2.0 * TAU) * env * 0.3
		# Tremolo for sadness
		val += sin(t * (freq + sin(t * 3.0 * TAU) * 2.0) * TAU) * env * 0.15

		# ── Funeral drum — slow, heavy ──
		var drum_t := fmod(t, 0.8)
		var d_env := exp(-drum_t * 3.5) * 0.2
		val += sin(drum_t * 40.0 * TAU) * d_env
		val += sin(drum_t * 60.0 * TAU) * d_env * 0.4

		# ── Wind/moan (ambient sadness) ──
		val += randf_range(-0.06, 0.06) * (sin(t * 0.3 * TAU) * 0.4 + 0.5)

		# ── Descending drone ──
		var drone_f := 110.0 - t * 15.0
		val += sin(t * drone_f * TAU) * 0.06
		val += sin(t * drone_f * 1.5 * TAU) * 0.03

		# ── Sad string tremolo ──
		var str_env := 0.04 * maxf(1.0 - t / dur, 0.0)
		val += sin(t * 293.66 * TAU) * str_env * (sin(t * 8.0 * TAU) * 0.3 + 0.7)
		val += sin(t * 349.23 * TAU) * str_env * 0.5

		_write_sample(data, i, val * g_fade * 0.8)

	var stream := _make_stream(data)
	_cache["defeat_dirge"] = stream
	return stream


# ═══════════════════════════════════════════════
# PLAYER JUMP — Whoosh + trọng lực
# ═══════════════════════════════════════════════
func create_player_jump() -> AudioStreamWAV:
	if _cache.has("player_jump"):
		return _cache["player_jump"]
	var dur := 0.25
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)

	for i in count:
		var t := float(i) / SR
		var val := 0.0
		# Rising whoosh
		var env := sin(t / dur * PI) * 0.45
		var noise := randf_range(-1.0, 1.0)
		var sweep := sin(t * (400.0 + t * 3000.0) * TAU * 0.01)
		val += noise * sweep * env * 0.5
		# Gravity activation tone — rising pitch
		val += sin(t * (200.0 + t * 1200.0) * TAU) * 0.15 * env
		# Sub-bass push
		val += sin(t * 80.0 * TAU) * 0.2 * exp(-t * 6.0)
		# Energy sparkle
		val += sin(t * 1800.0 * TAU) * 0.06 * exp(-t * 15.0)
		_write_sample(data, i, val * 0.8)

	var stream := _make_stream(data)
	_cache["player_jump"] = stream
	return stream


# ═══════════════════════════════════════════════
# SHIELD BLOCK — Clank kim loại
# ═══════════════════════════════════════════════
func create_shield_block() -> AudioStreamWAV:
	if _cache.has("shield_block"):
		return _cache["shield_block"]
	var dur := 0.3
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)

	for i in count:
		var t := float(i) / SR
		var val := 0.0
		var impact := exp(-t * 20.0)
		# Metallic clank (inharmonic)
		val += sin(t * 900.0 * TAU) * 0.3 * impact
		val += sin(t * 1400.0 * TAU) * 0.2 * exp(-t * 25.0)
		val += sin(t * 2100.0 * TAU) * 0.12 * exp(-t * 30.0)
		# Heavy bass thud (shield body)
		val += sin(t * 85.0 * TAU) * 0.35 * exp(-t * 8.0)
		val += sin(t * 130.0 * TAU) * 0.2 * exp(-t * 10.0)
		# Wood resonance
		val += sin(t * 350.0 * TAU) * 0.15 * exp(-t * 14.0)
		# Transient crack
		val += randf_range(-0.8, 0.8) * exp(-t * 50.0) * 0.2
		_write_sample(data, i, val * 0.75)

	var stream := _make_stream(data)
	_cache["shield_block"] = stream
	return stream


# ═══════════════════════════════════════════════
# MOUNTAIN MUSIC — Peaceful Vietnamese mountain theme
# Bamboo flute + Bird calls + Running water + Light percussion
# ═══════════════════════════════════════════════
func create_mountain_music() -> AudioStreamWAV:
	if _cache.has("mountain_music"):
		return _cache["mountain_music"]
	var dur := 20.0
	var count := int(SR * dur)
	var data := PackedByteArray()
	data.resize(count * 2)

	# Vietnamese pentatonic: C D E G A
	var scale: Array[float] = [261.63, 293.66, 329.63, 392.0, 440.0]
	var scale_hi: Array[float] = [523.25, 587.33, 659.25, 783.99, 880.0]
	var flute_mel: Array[int] = [0, 2, 4, 3, 2, 0, 1, 3, 4, 2, 0, 3]
	var bpm := 72.0
	var beat_dur := 60.0 / bpm

	for i in count:
		var t := float(i) / SR
		var val := 0.0
		var g_fade := minf(t / 2.5, 1.0) * minf((dur - t) / 3.0, 1.0)
		var phase := t / dur

		# ── Bamboo flute melody (slow, peaceful, breathy) ──
		var flute_spd := beat_dur * 2.5
		var f_idx := int(t / flute_spd) % flute_mel.size()
		var f_t := fmod(t, flute_spd)
		var f_note: float = scale_hi[flute_mel[f_idx]]
		var f_atk := minf(f_t / 0.2, 1.0)
		var f_rel := minf((flute_spd - f_t) / 0.4, 1.0)
		var f_env := f_atk * f_rel * 0.1
		var vib := sin(t * 4.5 * TAU) * 2.5
		val += sin(t * (f_note + vib) * TAU) * f_env
		# Breathiness
		val += randf_range(-0.2, 0.2) * f_env * 0.3
		val += sin(t * (f_note * 2.0 + vib * 0.5) * TAU) * f_env * 0.12

		# ── Bird calls (high-pitched chirps, intermittent) ──
		var bird_period := 3.5
		var bird_t := fmod(t, bird_period)
		if bird_t < 0.15:
			var chirp_freq := 2200.0 + sin(bird_t * 40.0 * TAU) * 400.0
			var chirp_env := sin(bird_t / 0.15 * PI) * 0.04
			val += sin(bird_t * chirp_freq * TAU) * chirp_env
		elif bird_t > 1.5 and bird_t < 1.65:
			var chirp2_freq := 1800.0 + sin((bird_t - 1.5) * 35.0 * TAU) * 300.0
			var chirp2_env := sin((bird_t - 1.5) / 0.15 * PI) * 0.03
			val += sin((bird_t - 1.5) * chirp2_freq * TAU) * chirp2_env

		# ── Running water (filtered noise) ──
		var water_env := sin(t * 0.3 * TAU) * 0.15 + 0.35
		var water_noise := randf_range(-0.5, 0.5)
		# Low-pass effect via averaging
		val += water_noise * 0.025 * water_env

		# ── Gentle drone (mountain wind) ──
		var drone_note: float = 130.81  # C3
		val += sin(t * drone_note * TAU) * 0.04
		val += sin(t * drone_note * 1.5 * TAU) * 0.02  # fifth

		# ── Light taiko (very sparse) ──
		var bar := int(t / (beat_dur * 8.0)) % 4
		var drum_t2 := fmod(t, beat_dur * 8.0)
		if drum_t2 < 0.3:
			var d_env := exp(-drum_t2 * 5.0) * 0.08
			val += sin(drum_t2 * 55.0 * TAU) * d_env

		# ── Koto-like pluck (sparse, gentle) ──
		var koto_spd := beat_dur * 4.0
		var k_idx := int(t / koto_spd) % scale.size()
		var k_t := fmod(t, koto_spd)
		var k_note: float = scale[k_idx]
		var k_env := exp(-k_t * 3.0) * 0.06
		val += sin(t * k_note * TAU) * k_env
		val += sin(t * k_note * 2.0 * TAU) * k_env * 0.3

		_write_sample(data, i, val * g_fade * 0.85)

	var stream := _make_stream(data)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = int(SR * 3.0)
	stream.loop_end = count - int(SR * 3.0)
	_cache["mountain_music"] = stream
	return stream


# ═══════════════════════════════════════════════
# UTILITY
# ═══════════════════════════════════════════════
func _write_sample(data: PackedByteArray, index: int, value: float) -> void:
	var s := clampi(int(value * 30000), -32768, 32767)
	data[index * 2] = s & 0xFF
	data[index * 2 + 1] = (s >> 8) & 0xFF


func _make_stream(data: PackedByteArray) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SR
	stream.data = data
	return stream

