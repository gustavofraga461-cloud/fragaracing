extends Node
## Acabamento leve: materiais dos carros, sombra de contato, discos de freio e som do motor.
const Fx := preload("res://scripts/fx.gd")

var game
var brakes: Array[MeshInstance3D] = []
var car_id := 0
var heat := 0.0
var engine_done := false

# sons gerados em código, em loop de 1 segundo
func _wave(id: String) -> AudioStreamWAV:
    var rng := RandomNumberGenerator.new()
    rng.seed = id.hash()
    var data := PackedByteArray()
    data.resize(44100)
    var low_pass := 0.0
    for i in 22050:
        var t := i / 22050.0
        var v := 0.0
        if id == "engine":
            for k in range(1, 10):
                var gain := 1.6 if k % 3 == 0 else 0.7
                v += sin(TAU * 110.0 * k * t) * gain / k
            v *= 0.22 * (0.85 + 0.15 * sin(TAU * 55.0 * t))
        elif id == "tyre":
            v = sin(TAU * 900.0 * t + 3.0 * sin(TAU * 37.0 * t)) * 0.25 + rng.randf_range(-0.1, 0.1)
        else:
            low_pass = lerpf(low_pass, rng.randf_range(-1.0, 1.0), 0.6 if id == "rain" else 0.08)
            v = low_pass * (0.4 if id == "rain" else 1.2 + 0.4 * sin(TAU * 3.0 * t))
        data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
    var w := AudioStreamWAV.new()
    w.format = AudioStreamWAV.FORMAT_16_BITS
    w.mix_rate = 22050
    w.data = data
    w.loop_mode = AudioStreamWAV.LOOP_FORWARD
    w.loop_end = 22050
    return w

# materiais físicos, sombra de contato e discos de freio
func _dress(car: Node3D) -> void:
    brakes.clear()
    for node in car.find_children("*", "MeshInstance3D", true, false):
        var mi := node as MeshInstance3D
        for i in mi.mesh.get_surface_count():
            var old := mi.mesh.surface_get_material(i) as BaseMaterial3D
            if old == null:
                continue
            var now := mi.get_surface_override_material(i) as BaseMaterial3D
            var m := (now if now else old).duplicate() as BaseMaterial3D
            if old.resource_name.begins_with("Wheel"):
                m.metallic = 0.0
                m.roughness = 0.92
            elif old.resource_name.begins_with("Glass"):
                m.metallic = 0.6
                m.roughness = 0.05
            elif old.resource_name.begins_with("Body") and mi.get_surface_override_material(i) == null:
                m.metallic = 0.45
                m.roughness = 0.22
            else:
                continue
            mi.set_surface_override_material(i, m)
    var grad := Gradient.new()
    grad.set_color(0, Color(0, 0, 0, 0.75))
    grad.set_color(1, Color(0, 0, 0, 0))
    var tex := GradientTexture2D.new()
    tex.gradient = grad
    tex.fill = GradientTexture2D.FILL_RADIAL
    tex.fill_from = Vector2(0.5, 0.5)
    tex.fill_to = Vector2(1.0, 0.5)
    var shade := StandardMaterial3D.new()
    shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    shade.albedo_texture = tex
    Fx.piece(car, Fx.flat(2.8, 5.2), Vector3(0, 0.03, 0), shade)
    for w in car.find_children("Wheel*", "Node3D", true, false):
        var at: Vector3 = car.to_local((w as Node3D).global_position)
        var disc := SphereMesh.new()
        disc.radius = 0.17
        disc.height = 0.34
        var d := Fx.piece(car, disc, at + Vector3(signf(at.x) * 0.12, 0, 0), Fx.glow(Color(1.0, 0.3, 0.05, 0.0), false))
        d.scale.x = 0.25
        brakes.append(d)

func tick(delta: float, braking: bool) -> void:
    var car: Node3D = game.car
    if not is_instance_valid(car):
        return
    if car.get_instance_id() != car_id:
        car_id = car.get_instance_id()
        _dress(car)
    var kmh: float = absf(game.speed)
    heat = move_toward(heat, 1.0 if braking and kmh > 60.0 else 0.0, delta * 1.5)
    for d in brakes:
        if is_instance_valid(d):
            d.visible = heat > 0.02
            (d.material_override as StandardMaterial3D).albedo_color.a = heat * 0.9
    var pos := car.global_position
    var racing: bool = game.started and not game.finished and not game.menu.visible
    var mine = game.get("my_engine")
    if not engine_done and mine != null and mine.stream != null:
        engine_done = true
        var f1 := _wave("engine")
        game.engine_sound = f1
        var was: bool = mine.playing
        mine.stream = f1
        if was:
            mine.play()
    if game.track_id == 4:
        game.env.ambient_light_energy = 1.7

# a torcida agora é só a das arquibancadas; aqui fica o ajuste do asfalto à noite
func crowd() -> void:
    if game.track_id == 4 and game.road_mat:
        game.road_mat.albedo_color = Color(1.8, 1.8, 2.0)
