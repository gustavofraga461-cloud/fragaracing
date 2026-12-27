extends Control
## Volante na tela: gire com o dedo; solta e ele volta ao centro.
var value := 0.0
var angle := 0.0
var finger := -1
var grab := 0.0

func _ready() -> void:
    size = Vector2(290, 290)
    mouse_filter = Control.MOUSE_FILTER_IGNORE

func _input(event: InputEvent) -> void:
    var centre := global_position + size / 2.0
    if event is InputEventScreenTouch:
        if event.pressed and visible and finger < 0 and event.position.distance_to(centre) < size.x * 0.7:
            finger = event.index
            grab = (event.position - centre).angle() - angle
        elif not event.pressed and event.index == finger:
            finger = -1
    elif event is InputEventScreenDrag and event.index == finger:
        angle = clampf(wrapf((event.position - centre).angle() - grab, -PI, PI), -2.0, 2.0)

func _process(delta: float) -> void:
    if not visible:
        finger = -1
    if finger < 0:
        angle = move_toward(angle, 0.0, 7.0 * delta)
    value = clampf(angle / 1.6, -1.0, 1.0)
    queue_redraw()

func _draw() -> void:
    var c := size / 2.0
    draw_set_transform(c, angle)
    draw_circle(Vector2.ZERO, 138.0, Color(0, 0, 0, 0.28))
    draw_arc(Vector2.ZERO, 122.0, 0, TAU, 64, Color(0.07, 0.07, 0.08, 0.95), 30.0, true)
    draw_arc(Vector2.ZERO, 138.0, 0, TAU, 64, Color(1, 1, 1, 0.55), 3.0, true)
    draw_arc(Vector2.ZERO, 122.0, -PI / 2.0 - 0.16, -PI / 2.0 + 0.16, 8, Color(0.92, 0.06, 0.03), 30.0, true)
    for spoke in [0.0, PI, PI / 2.0]:
        draw_line(Vector2.ZERO, Vector2.from_angle(spoke) * 112.0, Color(0.55, 0.57, 0.62), 18.0, true)
    draw_circle(Vector2.ZERO, 38.0, Color(0.1, 0.11, 0.14))
    draw_circle(Vector2.ZERO, 14.0, Color(0.92, 0.06, 0.03))
