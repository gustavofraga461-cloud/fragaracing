extends Node
## Clima por país, sons, música e a corrida guiada.
const RATE := 22050
var game: Node3D
var rain: CPUParticles3D
var headlight: SpotLight3D
var music: AudioStreamPlayer
var squeal: AudioStreamPlayer
var crowd: AudioStreamPlayer
var hint: Label
var step := -1
var step_time := 0.0
var scale_now := 0.9
var tune_wait := 3.0
var slow := 0
const Fx := preload("res://scripts/fx.gd")

func _ready() -> void:
    music = player(make_music(), -14.0)
    squeal = player(make_noise(0.5, 1150.0, 0.35), -80.0)
    crowd = player(make_noise(0.06, 0.0, 1.0), -80.0)
    var drop := BoxMesh.new()
    drop.size = Vector3(0.012, 0.55, 0.012)
    var water := StandardMaterial3D.new()
    water.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    water.albedo_color = Color(0.8, 0.85, 1.0, 0.45)
    drop.material = water
    rain = CPUParticles3D.new()
    rain.mesh = drop
    rain.amount = 100
    rain.lifetime = 0.55
    rain.local_coords = false
    rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
    rain.emission_box_extents = Vector3(14, 1, 14)
    rain.direction = Vector3.DOWN
    rain.spread = 3.0
    rain.initial_velocity_min = 18.0
    rain.initial_velocity_max = 24.0
    rain.emitting = false
    add_child(rain)
    headlight = SpotLight3D.new()
    headlight.spot_range = 55.0
    headlight.spot_angle = 34.0
    headlight.light_energy = 6.0
    headlight.visible = false
    add_child(headlight)

func player(stream: AudioStream, volume: float) -> AudioStreamPlayer:
    var p := AudioStreamPlayer.new()
    p.stream = stream
    p.volume_db = volume
    add_child(p)
    p.play()
    return p

func wav(samples: PackedByteArray) -> AudioStreamWAV:
    var w := AudioStreamWAV.new()
    w.format = AudioStreamWAV.FORMAT_16_BITS
    w.mix_rate = RATE
    w.data = samples
    w.loop_mode = AudioStreamWAV.LOOP_FORWARD
    w.loop_end = samples.size() / 2
    return w

# pneu cantando (com tom) ou torcida (só ruído abafado)
func make_noise(softness: float, tone: float, mix: float) -> AudioStreamWAV:
    var data := PackedByteArray()
    data.resize(RATE * 4)
    var rng := RandomNumberGenerator.new()
    rng.seed = 9
    var low := 0.0
    for i in RATE * 2:
        var t := float(i) / RATE
        low = lerpf(low, rng.randf_range(-1.0, 1.0), softness)
        var x := low * mix * (1.0 + 0.4 * sin(TAU * 3.0 * t))
        if tone > 0.0:
            x += 0.5 * sin(TAU * tone * t + 2.0 * sin(TAU * 11.0 * t))
        data.encode_s16(i * 2, int(clampf(x, -1.0, 1.0) * 24000.0))
    return wav(data)

# música eletrônica simples: bumbo, baixo e melodia
func make_music() -> AudioStreamWAV:
    var beat := 0.46875
    var total := int(RATE * beat * 16)
    var data := PackedByteArray()
    data.resize(total * 2)
    var bass := [55.0, 55.0, 43.65, 49.0]
    var notes := [220.0, 261.6, 329.6, 440.0, 329.6, 261.6]
    for i in total:
        var t := float(i) / RATE
        var in_beat := fmod(t, beat)
        var x := sin(TAU * (45.0 * in_beat + 4.0 * (1.0 - exp(-in_beat * 30.0)))) * exp(-in_beat * 9.0)
        var root: float = bass[int(t / (beat * 4.0)) % 4]
        x += 0.35 * signf(sin(TAU * root * t)) * (1.0 - exp(-in_beat * 14.0))
        var eighth := fmod(t, beat / 2.0)
        var note: float = notes[int(t / (beat / 2.0)) % 6]
        x += 0.25 * sin(TAU * note * t) * exp(-eighth * 12.0)
        data.encode_s16(i * 2, int(clampf(x * 0.6, -1.0, 1.0) * 22000.0))
    return wav(data)

# céu superior, horizonte, sol, força do sol, luz ambiente, névoa, cor da névoa
const CLIMATES := [
    [Color(0.16, 0.2, 0.5), Color(1.0, 0.55, 0.3), Color(1.0, 0.68, 0.45), 1.3, 1.1, 0.0016, Color(0.9, 0.6, 0.45)],
    [Color(0.1, 0.36, 0.8), Color(0.72, 0.84, 0.95), Color(1.0, 0.95, 0.86), 1.4, 1.25, 0.0014, Color(0.68, 0.79, 0.92)],
    [Color(0.25, 0.28, 0.34), Color(0.52, 0.56, 0.62), Color(0.75, 0.8, 0.9), 0.55, 1.1, 0.0065, Color(0.5, 0.54, 0.6)],
    [Color(0.03, 0.3, 0.85), Color(0.85, 0.85, 0.8), Color(1.0, 0.9, 0.7), 1.65, 1.2, 0.001, Color(0.85, 0.8, 0.7)],
    [Color(0.01, 0.02, 0.08), Color(0.11, 0.17, 0.36), Color(0.6, 0.7, 1.0), 0.75, 1.05, 0.0016, Color(0.09, 0.13, 0.26)],
    [Color(0.1, 0.36, 0.8), Color(0.72, 0.84, 0.95), Color(1.0, 0.95, 0.86), 1.4, 1.25, 0.001, Color(0.68, 0.79, 0.92)],
]

func climate(id: int) -> void:
    var c: Array = CLIMATES[id]
    var sky: ProceduralSkyMaterial = game.sky_mat
    sky.sky_top_color = c[0]
    sky.sky_horizon_color = c[1]
    sky.ground_horizon_color = c[6]
    sky.sky_cover_modulate = Color(0.08, 0.1, 0.18) if id == 4 else c[1].lerp(Color.WHITE, 0.6)
    game.sun.light_color = c[2]
    game.sun.light_energy = c[3]
    game.sun.shadow_enabled = id != 4
    game.sun.rotation_degrees = Vector3(-18 if id == 0 else -48, -30, 0)
    var env: Environment = game.env
    env.ambient_light_sky_contribution = 0.4
    env.ambient_light_color = Color(0.56, 0.54, 0.5) if id != 4 else Color(0.45, 0.48, 0.66)
    env.ambient_light_energy = c[4]
    env.fog_density = c[5]
    env.fog_light_color = c[6]

func _process(delta: float) -> void:
    var in_menu: bool = game.menu.visible or is_instance_valid(game.garage)
    var racing: bool = game.started and not in_menu and not game.finished
    music.stream_paused = not in_menu
    rain.emitting = game.track_id == 2 and not is_instance_valid(game.garage)
    rain.position = game.camera.position + Vector3(0, 7, 0) - game.camera.global_basis.z * 8.0
    headlight.visible = false
    tune(delta, racing)
    var car: Node3D = game.car
    headlight.position = car.position + Vector3(0, 1.1, 0) - car.basis.z * 2.0
    headlight.rotation = Vector3(-0.1, car.rotation.y, 0)
    var skidding: bool = racing and game.drifting
    squeal.volume_db = move_toward(squeal.volume_db, -12.0 if skidding else -80.0, 300.0 * delta)
    var near_start: float = absf(wrapf(game.distance, -game.LAP / 2.0, game.LAP / 2.0))
    var cheer := clampf(1.0 - near_start / 150.0, 0.0, 1.0) if racing else 0.0
    crowd.volume_db = linear_to_db(maxf(cheer * 0.7, 0.0001))
    teach(delta, racing)
    light_cars()

# à noite, todos os carros andam de farol aceso
func light_cars() -> void:
    var night: bool = game.track_id == 4 and not is_instance_valid(game.garage)
    var list: Array = [[game.car, NetworkManager.car_id]]
    for bot in game.bots:
        list.append([bot["node"], bot["car"]])
    for id in game.remote_cars:
        list.append([game.remote_cars[id], int(NetworkManager.players.get(id, {}).get("car", 0))])
    for item in list:
        var node: Node3D = item[0]
        var lights := node.get_node_or_null("Lights") as Node3D
        if lights == null and night:
            lights = Fx.car_lights(node, game.SIZES[item[1]][0], node == game.car)
        if lights:
            lights.visible = night

func teach(delta: float, racing: bool) -> void:
    if not racing or game.countdown > 0.0 or NetworkManager.players.size() > 1:
        if hint:
            hint.visible = false
        return
    if step < 0:
        var cfg := ConfigFile.new()
        cfg.load("user://tutorial.cfg")
        step = 9 if cfg.get_value("t", "done", false) else 0
    if step > 4:
        if hint:
            hint.visible = false
        return
    if hint == null:
        hint = Label.new()
        hint.add_theme_font_size_override("font_size", 34)
        hint.add_theme_constant_override("outline_size", 10)
        hint.add_theme_color_override("font_outline_color", Color.BLACK)
        hint.add_theme_color_override("font_color", Color(1, 0.85, 0.2))
        hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        game.hud.add_child(hint)
    var view := get_viewport().get_visible_rect().size
    hint.position = Vector2(0, view.y * 0.34)
    hint.size.x = view.x
    hint.visible = true
    hint.text = ["SEGURE ACELERA", "VIRE COM  ◀  ▶", "SEGURE FREIO E VIRE PARA FAZER DRIFT", "TOQUE NO NITRO", "BOA, PILOTO! AGORA É COM VOCÊ"][step]
    step_time += delta
    var done: bool = [game.speed > 90.0, absf(game.steer) > 0.6, game.drifting, game.boosting, step_time > 3.0][step]
    if done:
        step += 1
        step_time = 0.0
        if step > 4:
            var cfg := ConfigFile.new()
            cfg.set_value("t", "done", true)
            cfg.save("user://tutorial.cfg")

# ajusta a resolução sozinho, poucas vezes: cada troca pode dar um engasgo
func tune(delta: float, racing: bool) -> void:
    if not racing:
        tune_wait = 3.0
        slow = 0
        return
    tune_wait -= delta
    if tune_wait > 0.0:
        return
    tune_wait = 2.0
    # só baixa depois de ficar lento duas medições seguidas, e não volta a subir na corrida
    slow = slow + 1 if Engine.get_frames_per_second() < 45.0 else 0
    if slow >= 2 and scale_now > 0.7:
        slow = 0
        scale_now -= 0.1
        tune_wait = 8.0
        get_viewport().scaling_3d_scale = scale_now
