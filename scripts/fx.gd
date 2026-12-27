extends Object
## Luzes "baratas": brilhos somados à cena, sem pesar como luzes de verdade.

static func glow(color: Color, soft: bool = true) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    mat.albedo_color = color
    if soft:
        var fade := Gradient.new()
        fade.set_color(0, Color(1, 1, 1, 1))
        fade.set_color(1, Color(1, 1, 1, 0))
        var tex := GradientTexture2D.new()
        tex.gradient = fade
        tex.fill = GradientTexture2D.FILL_RADIAL
        tex.fill_from = Vector2(0.5, 0.5)
        tex.fill_to = Vector2(0.5, 0.0)
        mat.albedo_texture = tex
    return mat

static func piece(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    mi.mesh = mesh
    mi.position = pos
    mi.material_override = mat
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(mi)
    return mi

static func flat(width: float, length: float) -> PlaneMesh:
    var p := PlaneMesh.new()
    p.size = Vector2(width, length)
    return p

## Faróis, lanternas e o clarão no asfalto.
static func car_lights(car: Node3D, length: float, road: bool) -> Node3D:
    var root := Node3D.new()
    root.name = "Lights"
    car.add_child(root)
    # o clarão no asfalto é só o do seu carro
    if road:
        piece(root, flat(5.0, 11.0), Vector3(0, 0.07, -length / 2.0 - 4.5), glow(Color(1.0, 0.95, 0.75, 0.6)))
    var bulb := QuadMesh.new()
    bulb.size = Vector2(0.55, 0.4)
    var white := glow(Color(1.0, 0.97, 0.85, 1.0))
    var red := glow(Color(1.0, 0.05, 0.03, 1.0))
    for x in [-0.6, 0.6]:
        piece(root, bulb, Vector3(x, 0.62, -length / 2.0 - 0.03), white)
        piece(root, bulb, Vector3(x, 0.7, length / 2.0 + 0.03), red)
    return root

## Holofote descendo sobre um ponto (pódio e campeão).
static func beam(parent: Node3D, at: Vector3, color: Color, width: float) -> void:
    var cone := CylinderMesh.new()
    cone.top_radius = 0.25
    cone.bottom_radius = width
    cone.height = 9.0
    cone.cap_top = false
    cone.cap_bottom = false
    cone.radial_segments = 24
    piece(parent, cone, at + Vector3(0, 4.5, 0), glow(Color(color.r, color.g, color.b, 0.09), false))
    piece(parent, flat(width * 2.4, width * 2.4), at + Vector3(0, 0.06, 0), glow(Color(color.r, color.g, color.b, 0.6)))
    var lamp := SpotLight3D.new()
    lamp.position = at + Vector3(0, 8.0, 0)
    lamp.rotation.x = -PI / 2.0
    lamp.spot_range = 12.0
    lamp.spot_angle = 24.0
    lamp.light_color = color
    lamp.light_energy = 5.0
    parent.add_child(lamp)

## Corrida noturna: só um filete de luz em cima das placas.
static func night_track(game: Node3D) -> void:
    var tube := QuadMesh.new()
    tube.size = Vector2(10.0, 0.14)
    tube.material = glow(Color(1.0, 0.95, 0.85, 0.9), false)
    tube.set_meta("fixed", true)
    var tubes: Array = []
    var s := 6.0
    while s < game.LAP:
        for side in [-1.0, 1.0]:
            var turn := Basis(Vector3.UP, game._yaw(s) - side * PI / 2.0)
            tubes.append([Transform3D(turn, game._point(s, side * 9.3, 1.32)), Color.WHITE])
        s += 14.0
    game._plant(tube, tubes, 180.0, false)
