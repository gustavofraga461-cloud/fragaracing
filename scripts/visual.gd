extends Node
const Fx := preload("res://scripts/fx.gd")

const POST := """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float blur = 0.0;
uniform float wet = 0.0;
void fragment() {
    vec2 uv = SCREEN_UV;
    vec2 cell = floor(uv * vec2(14.0, 8.0));
    float h = fract(sin(dot(cell, vec2(12.9, 78.2))) * 43758.5);
    vec2 d = fract(uv * vec2(14.0, 8.0)) - 0.5;
    float drop = wet * step(0.82, h) * smoothstep(0.22, 0.1, length(d));
    uv -= d * drop * 0.06;
    vec2 dir = (uv - 0.5) * blur * dot(uv - 0.5, uv - 0.5) * 0.12;
    vec3 c = vec3(0.0);
    for (int i = 0; i < 5; i++) c += texture(screen, uv - dir * float(i)).rgb;
    COLOR = vec4(c / 5.0 + drop * 0.08, 1.0);
}"""

var game
var post: ColorRect
var rain: CPUParticles3D
var spray: CPUParticles3D
var brakes: Array[MeshInstance3D] = []
var car_id := 0
var raining := false
var heat := 0.0
var slow := 0.0
var low := false

func _ready() -> void:
    var layer := CanvasLayer.new()
    layer.layer = -1
    add_child(layer)
    post = ColorRect.new()
    post.set_anchors_preset(Control.PRESET_FULL_RECT)
    post.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var sh := Shader.new()
    sh.code = POST
    post.material = ShaderMaterial.new()
    post.material.shader = sh
    layer.add_child(post)
    var ui := CanvasLayer.new()
    add_child(ui)
    var b := Button.new()
    b.text = "CHUVA"
    b.position = Vector2(590, 100)
    b.size = Vector2(100, 44)
    b.focus_mode = Control.FOCUS_NONE
    b.pressed.connect(func(): raining = not raining)
    ui.add_child(b)
    rain = _particles(700, 0.8, Vector3(0.015, 0.5, 0.015), Color(0.75, 0.82, 0.95, 0.4))
    rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
    rain.emission_box_extents = Vector3(12, 0.5, 16)
    rain.direction = Vector3.DOWN
    rain.spread = 3.0
    rain.initial_velocity_min = 16.0
    rain.initial_velocity_max = 20.0
    spray = _particles(120, 0.5, Vector3(0.09, 0.09, 0.09), Color(0.8, 0.85, 0.9, 0.25))
    spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
    spray.emission_box_extents = Vector3(0.9, 0.05, 0.2)
    spray.direction = Vector3(0, 0.5, 1)
    spray.spread = 25.0
    spray.initial_velocity_min = 3.0
    spray.initial_velocity_max = 8.0
    spray.gravity = Vector3(0, -9, 0)

func _particles(n: int, life: float, size: Vector3, color: Color) -> CPUParticles3D:
    var p := CPUParticles3D.new()
    var m := BoxMesh.new()
    m.size = size
    m.material = Fx.glow(color, false)
    p.mesh = m
    p.amount = n
    p.lifetime = life
    p.local_coords = false
    p.emitting = false
    add_child(p)
    return p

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
    rain.emitting = raining
    rain.global_position = pos + Vector3(0, 9, 0)
    spray.emitting = raining and kmh > 30.0
    spray.global_position = car.to_global(Vector3(0, 0.25, 1.8))
    # se o fps cair, desliga o pós-processamento
    slow = slow + delta if Engine.get_frames_per_second() < 50 else 0.0
    if slow > 3.0:
        low = true
        rain.amount = 300
    var blur := clampf((kmh - 120.0) / 160.0, 0.0, 1.0)
    post.visible = not low and (blur > 0.01 or raining)
    post.material.set_shader_parameter("blur", blur)
    post.material.set_shader_parameter("wet", 1.0 if raining else 0.0)
    if game.road_mat:
        game.road_mat.roughness = 0.08 if raining else 0.72
        game.road_mat.metallic = 0.35 if raining else 0.0

# 20 mil torcedores: 2 lados x 10 fileiras x 1000, em blocos para o culling
func crowd() -> void:
    var quad := QuadMesh.new()
    quad.size = Vector2(0.32, 0.65)
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.vertex_color_use_as_albedo = true
    quad.material = mat
    var rng := RandomNumberGenerator.new()
    rng.seed = 11
    for side in [-1.0, 1.0]:
        for block in 10:
            var mm := MultiMesh.new()
            mm.transform_format = MultiMesh.TRANSFORM_3D
            mm.use_colors = true
            mm.mesh = quad
            mm.instance_count = 1000
            for i in 1000:
                var row := i % 10
                var s: float = block * 40.0 + (i / 10) * 0.4
                var face := Basis(Vector3.UP, game._yaw(s) - side * PI / 2.0)
                var at: Vector3 = game._point(s, side * (11.0 + row * 0.6), 0.9 + row * 0.4)
                mm.set_instance_transform(i, Transform3D(face, at))
                mm.set_instance_color(i, Color.from_hsv(rng.randf(), 0.6, rng.randf_range(0.3, 0.9)))
            var node := MultiMeshInstance3D.new()
            node.multimesh = mm
            node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            node.visibility_range_end = 220.0
            game.add_child(node)
