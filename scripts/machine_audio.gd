extends Node3D
## One positional sound source per running computer. Only power transitions
## start a new boot sequence, not cable changes or switching redundant feeds.
const SERVER_BOOT := preload("res://assets/audio/server_boot.ogg")
const SERVER_IDLE := preload("res://assets/audio/server_idle.ogg")
const PC_BOOT := preload("res://assets/audio/pc_boot.ogg")
const PC_IDLE := preload("res://assets/audio/pc_idle.ogg")
const BUS := &"Machines"
const SAMPLE_RATE := 24000
const DOT_SECONDS := 0.105
static var _codes := {}
var boot: AudioStreamPlayer3D
var idle: AudioStreamPlayer3D
var post: AudioStreamPlayer3D
var _sequence: Tween
var _pc := false
var _idle_level: float
var running := false

func _ready() -> void:
	add_to_group("machine_audio")
	_pc = get_parent().case_id in get_parent().Hardware.PC.CASES
	# Let a row of machines build up naturally but soften loud group starts.
	if AudioServer.get_bus_index(BUS)<0:
		AudioServer.add_bus()
		var index := AudioServer.bus_count-1
		AudioServer.set_bus_name(index,BUS)
		var compressor := AudioEffectCompressor.new()
		compressor.threshold = -19
		compressor.ratio = 4
		compressor.gain = 0
		AudioServer.add_bus_effect(index,compressor)
	boot = _player("Boot",PC_BOOT if _pc else SERVER_BOOT,-22 if _pc else -11)
	_idle_level = -32.0 if _pc else -21.0
	idle = _player("Fans",PC_IDLE if _pc else SERVER_IDLE,_idle_level)
	post = _player("POST",null,-21 if _pc else -15)
	# De-correlate the individual rotors, including machines on the same PDU.
	var speed := randf_range(0.956,1.044)
	boot.pitch_scale = speed

func _player(label: String, clip: AudioStream, level: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.name = label
	player.bus = BUS
	player.stream = clip
	player.volume_db = level
	player.max_db = level+1.5
	player.unit_size = 1.5
	player.max_distance = 5.0 if _pc else 10.0
	player.panning_strength = 0.65
	add_child(player)
	return player

func set_running(enabled: bool, fans := 1, already_running := false) -> void:
	if enabled==running:
		return
	running = enabled
	if _sequence and _sequence.is_valid():
		_sequence.kill()
	if not enabled:
		boot.stop()
		idle.stop()
		post.stop()
		return
	idle.pitch_scale = [0.87,1.0,1.12][fans] * boot.pitch_scale
	if already_running:
		idle.volume_db = _idle_level+(fans-1)*3.0
		idle.play()
		return
	boot.play()
	idle.volume_db = -65
	idle.play(randf_range(0.0,idle.stream.get_length()))
	_sequence = create_tween().set_parallel(true)
	_sequence.tween_property(idle,"volume_db",_idle_level+(fans-1)*3.0,1.6 if _pc else 2.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func beep(code: String) -> float:
	post.stream = _signal_clip(code)
	post.play()
	return post.stream.get_length()

static func _signal_clip(code: String) -> AudioStreamWAV:
	if _codes.has(code):
		return _codes[code]
	# Sample-accurate spacing, even at low frame rates. One dash = three dots.
	var data := PackedByteArray()
	var dot := roundi(SAMPLE_RATE*DOT_SECONDS)
	for symbol in code:
		var length := dot if symbol=="." else dot*3
		var offset := data.size()
		data.resize(offset+2*(length+dot))
		for i in length:
			var phase := TAU*990.0*i/SAMPLE_RATE
			var envelope := smoothstep(0.0,0.006,float(mini(i,length-1-i))/SAMPLE_RATE)
			var tone := sin(phase)+0.21*sin(3*phase)+0.06*sin(5*phase)
			data.encode_s16(offset+2*i,roundi(tone*envelope*9800.0))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = SAMPLE_RATE
	clip.data = data
	_codes[code] = clip
	return clip
