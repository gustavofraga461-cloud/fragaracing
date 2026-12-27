extends Object
## Arquibancadas em vários pontos, com torcida animada, bandeiras e torcedores 3D.
const CROWD := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
void fragment() {
    float person = floor(UV.x * 74.0);
    float jump = max(0.0, sin(TIME * 7.0 + person * 2.4)) * step(0.35, fract(sin(person * 91.7) * 437.5)) * 0.11;
    float ola = pow(max(0.0, sin(TIME * 2.2 - UV.x * 2.0)), 10.0) * 0.18;
    vec4 c = texture(tex, vec2(UV.x * 2.6, clamp(UV.y + jump + ola, 0.02, 0.98)));
    ALBEDO = c.rgb * 0.85;
    ALPHA = c.a;
    ALPHA_SCISSOR_THRESHOLD = 0.5;
    ROUGHNESS = 1.0;
}
"""
const FLAG := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 tint : source_color;
void vertex() { VERTEX.z += sin(TIME * 8.0 + VERTEX.x * 5.0) * 0.18 * (VERTEX.x + 0.8); }
void fragment() { ALBEDO = tint * (UV.y > 0.66 ? 0.6 : 1.0); ROUGHNESS = 0.8; }
"""
const FAN := """
shader_type spatial;
void vertex() { VERTEX.y += max(0.0, sin(TIME * 6.0 + float(INSTANCE_ID) * 1.7)) * 0.22; }
void fragment() { ALBEDO = COLOR.rgb; ROUGHNESS = 0.9; }
"""

# posições ao longo da pista: [distância, lado]
static func spots(game: Node3D) -> Array:
    var list: Array = []
    for k in 5:
        for side in [-1.0, 1.0]:
            list.append([-40.0 + k * 21.0, side])
    for part in [0.2, 0.38, 0.56, 0.74, 0.88]:
        var s: float = game.LAP * part
        var bend: float = game._bend(s)
        var side := -signf(bend) if absf(bend) > 0.002 else 1.0
        for k in 2:
            var at := s + k * 21.0
            if not game._near_road(game._point(at, side * 19.0, 0.0), 13.0):
                list.append([at, side])
    return list

static func shader_mat(code: String) -> ShaderMaterial:
    var shader := Shader.new()
    shader.code = code
    var mat := ShaderMaterial.new()
    mat.shader = shader
    return mat

static func add_surface(mesh: ArrayMesh, parts: Array, mat: Material) -> void:
    var st := SurfaceTool.new()
    for p in parts:
        st.append_from(p[0], 0, p[1])
    st.commit(mesh)
    mesh.surface_set_material(mesh.get_surface_count() - 1, mat)

static func box(pos: Vector3, size: Vector3) -> Array:
    var b := BoxMesh.new()
    b.size = size
    return [b, Transform3D(Basis.IDENTITY, pos)]

# um módulo com poucas chamadas de desenho; x positivo é para longe da pista
static func module(game: Node3D) -> ArrayMesh:
    var concrete: Array = []
    var red: Array = []
    var blue: Array = []
    var people: Array = []
    var steel: Array = []
    for step in 7:
        var x := step * 1.05
        concrete.append(box(Vector3(x, 0.3 + step * 0.3, 0), Vector3(1.05, 0.6 + step * 0.6, 20.4)))
        (red if step < 4 else blue).append(box(Vector3(x + 0.2, 0.75 + step * 0.6, 0), Vector3(0.35, 0.3, 19.6)))
        var quad := QuadMesh.new()
        quad.size = Vector2(20.0, 1.0)
        var turn := Basis(Vector3.UP, -PI / 2.0)
        people.append([quad, Transform3D(turn, Vector3(x - 0.12, 1.08 + step * 0.6, (step % 3) * 0.23 - 0.23))])
    for z in [-10.0, 0.0, 10.0]:
        steel.append(box(Vector3(7.8, 4.2, z), Vector3(0.28, 8.4, 0.28)))
        steel.append(box(Vector3(3.8, 8.1, z), Vector3(8.2, 0.14, 0.14)))
    var roof: Array = [box(Vector3(3.6, 8.35, 0), Vector3(8.8, 0.14, 20.6))]
    var front: Array = [box(Vector3(-0.75, 0.55, 0), Vector3(0.12, 1.1, 20.4)), box(Vector3(-0.8, 8.25, 0), Vector3(0.2, 0.45, 20.6))]
    var mesh := ArrayMesh.new()
    var crowd := shader_mat(CROWD)
    crowd.set_shader_parameter("tex", game._foliage("crowd").get_shader_parameter("tex"))
    add_surface(mesh, concrete, game._mat(Color(0.34, 0.34, 0.35), 0.0, 0.95))
    add_surface(mesh, red, game._mat(Color(0.4, 0.02, 0.02), 0.1, 0.6))
    add_surface(mesh, blue, game._mat(Color(0.02, 0.07, 0.28), 0.1, 0.6))
    add_surface(mesh, people, crowd)
    add_surface(mesh, steel, game._mat(Color(0.09, 0.1, 0.12), 0.85, 0.4))
    add_surface(mesh, roof, game._mat(Color(0.45, 0.47, 0.5), 0.6, 0.4))
    add_surface(mesh, front, game._mat(Color(0.35, 0.02, 0.02), 0.2, 0.5))
    return mesh

static func build(game: Node3D) -> void:
    var mesh := module(game)
    var cloth := PlaneMesh.new()
    cloth.size = Vector2(1.6, 1.0)
    cloth.subdivide_width = 10
    cloth.orientation = PlaneMesh.FACE_Z
    var flags: Array = []
    for color in [Color(0.02, 0.4, 0.1), Color(0.9, 0.65, 0.02), Color(0.6, 0.02, 0.02)]:
        var mat := shader_mat(FLAG)
        mat.set_shader_parameter("tint", color)
        flags.append(mat)
    var fans: Array = []
    var rng := RandomNumberGenerator.new()
    rng.seed = 5
    var n := 0
    for spot in spots(game):
        var at: float = spot[0]
        var side: float = spot[1]
        var stand := MeshInstance3D.new()
        stand.mesh = mesh
        stand.position = game._point(at, side * 15.0, 0.0)
        stand.rotation.y = game._yaw(at) + (0.0 if side > 0.0 else PI)
        stand.visibility_range_end = 230.0
        stand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        game.add_child(stand)
        for i in 2:
            var flag := MeshInstance3D.new()
            flag.mesh = cloth
            flag.material_override = flags[(n + i) % 3]
            flag.position = Vector3(1.0 + rng.randf() * 4.0, 3.0 + rng.randf() * 2.5, rng.randf_range(-8.0, 8.0))
            flag.rotation.y = PI / 2.0
            flag.visibility_range_end = 160.0
            stand.add_child(flag)
        if n < 10:
            for i in 16:
                fans.append(stand.transform * Vector3(-0.35, 1.25, -9.4 + i * 1.25 + rng.randf() * 0.3))
        n += 1
    var shirts := [Color(0.6, 0.03, 0.02), Color(0.02, 0.15, 0.55), Color(0.85, 0.6, 0.02), Color(0.75, 0.75, 0.78), Color(0.02, 0.3, 0.1)]
    var skins := [Color(0.75, 0.5, 0.36), Color(0.45, 0.27, 0.17), Color(0.2, 0.11, 0.07)]
    var torso := CapsuleMesh.new()
    torso.radius = 0.24
    torso.height = 0.85
    torso.radial_segments = 8
    torso.rings = 3
    var head := SphereMesh.new()
    head.radius = 0.17
    head.height = 0.36
    head.radial_segments = 8
    head.rings = 4
    var fan := shader_mat(FAN)
    for info in [[torso, 0.0, shirts], [head, 0.56, skins]]:
        var mm := MultiMesh.new()
        mm.transform_format = MultiMesh.TRANSFORM_3D
        mm.use_colors = true
        mm.mesh = info[0]
        mm.instance_count = fans.size()
        for i in fans.size():
            mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, fans[i] + Vector3(0, info[1], 0)))
            mm.set_instance_color(i, info[2][(i * 7) % info[2].size()])
        var node := MultiMeshInstance3D.new()
        node.multimesh = mm
        node.material_override = fan
        node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        game.add_child(node)
