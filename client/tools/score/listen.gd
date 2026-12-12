extends SceneTree
## Real-time master-bus listening test. Let the director choose every cue. Never load or write a journey.
var g
var a
var p
var world
var sky
var wx
var epoch: int
var heard := {}


func _initialize() -> void:
	_take.call_deferred()


func _at(x: float, z: float, speed := 0.0, rise := 0.0, boost := false) -> void:
	p.body.global_position = Vector3(x, world.height_at(x,z) + rise,z)
	p.speed = speed
	p.vel = Vector3(-speed,0,0)
	p.on_broom = rise > 0.0
	p.boosting = boost


func _until(at: float) -> void:
	while Time.get_ticks_msec() < epoch + int(at * 1000):
		await create_timer(0.5).timeout
		var m = a.debug().music
		var t := (Time.get_ticks_msec() - epoch) / 1000.0
		heard[m.current] = 1
		print("take %.1f %s %s" % [t,m.current,JSON.stringify(m.decks)])


func _take() -> void:
	g = root.get_node("G")
	g.params.save = "0"
	g.params.mute = "0"
	change_scene_to_file("res://scenes/boot.tscn")
	await process_frame
	if not g.booted_ok:
		await g.booted
	# Pin the simulation inputs. Only the audio manager and the dummy audio driver advance.
	for id in g._systems:
		if id != "audio":
			g.sys(id).process_mode = Node.PROCESS_MODE_DISABLED
	g.sys("save").started = false
	a = g.sys("audio")
	p = g.sys("player")
	world = g.sys("world")
	wx = g.sys("weather")
	sky = g.sys("sky")
	wx.state.rain_here = 0.0
	wx.state.sheltered = false
	sky.weather.night = 0.0
	g.mode = "play"
	_at(1312,-96)
	a.set_volumes({"master":0.8,"music":0.6,"sfx":0.85})
	var bus := AudioServer.get_bus_index("Master")
	var rec := AudioEffectRecord.new()
	rec.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(bus,rec)
	rec.set_recording_active(true)
	epoch = Time.get_ticks_msec()
	await _until(6)
	_at(1312,-96,5.9)
	await _until(15)
	_at(1250,-105,15,18)
	await _until(24)
	_at(880,-207,26,90,true)
	await _until(36)
	_at(-2164,-515)
	await _until(49)
	sky.weather.night = 0.94
	await _until(56)
	_at(1312,-96)
	wx.state.rain_here = 0.88
	await _until(69)
	g.sys("combat").in_combat = true
	await _until(75)
	p.hp = 19
	await _until(86)
	g.sys("combat").in_combat = false
	p.hp = p.max_hp
	await _until(94)
	rec.set_recording_active(false)
	var wav = rec.get_recording()
	var folder := OS.get_environment("SCORE_WORK")
	if folder.is_empty():
		folder = ".tmp/score"
	var out := ProjectSettings.globalize_path("res://" + folder)
	DirAccess.make_dir_recursive_absolute(out)
	var err = wav.save_to_wav(out.path_join("bus.wav"))
	print("take saved ",err, " length ",wav.get_length()," heard ",heard," errors ",a.debug().errors)
	AudioServer.remove_bus_effect(bus,AudioServer.get_bus_effect_count(bus)-1)
	quit(err)
