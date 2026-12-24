extends Node
## Client/server ENet manager. Server owns roster, race clock and authoritative race state.
signal connection_changed(message: String)
signal players_changed(players: Dictionary)
signal race_started(server_start_msec: int)
signal race_finished(results: Array)

const DEFAULT_PORT := 24560
const MAX_CLIENTS := 8
const TICK_RATE := 20.0
const RACE_DISTANCE := 1800.0
var peer: ENetMultiplayerPeer
var is_server := false
var player_name := "Piloto"
var players: Dictionary = {}
var race_live := false
var server_clock := 0.0
var server_mode := false
var _tick_accum := 0.0
var _inputs: Dictionary = {}

func _ready() -> void:
    multiplayer.peer_connected.connect(_on_peer_connected)
    multiplayer.peer_disconnected.connect(_on_peer_disconnected)
    multiplayer.connected_to_server.connect(_on_connected)
    multiplayer.connection_failed.connect(_on_connection_failed)
    multiplayer.server_disconnected.connect(_on_server_disconnected)
    if OS.has_feature("dedicated_server") or "--server" in OS.get_cmdline_user_args():
        start_dedicated_server()

func _process(delta: float) -> void:
    if not is_server or not race_live:
        return
    server_clock += delta
    _tick_accum += delta
    if _tick_accum >= 1.0 / TICK_RATE:
        _tick_accum = 0.0
        for id in _inputs:
            var i: Array = _inputs[id]
            _server_apply_drive(id, i[0], i[1], i[2])
        _server_broadcast_state()

func start_dedicated_server(port: int = DEFAULT_PORT) -> Error:
    var err := host(port)
    if err == OK:
        server_mode = true
        player_name = "Servidor"
        # The dedicated host is not a racer; only connected clients enter the grid.
        players.erase(1)
        players_changed.emit(players)
        connection_changed.emit("Servidor dedicado ativo na porta UDP %d." % port)
    return err

func host(port: int = DEFAULT_PORT) -> Error:
    close_session()
    peer = ENetMultiplayerPeer.new()
    var err := peer.create_server(port, MAX_CLIENTS)
    if err != OK:
        connection_changed.emit("Falha ao iniciar servidor: %s" % error_string(err))
        return err
    multiplayer.multiplayer_peer = peer
    is_server = true
    players.clear()
    if not server_mode:
        players[1] = _new_player(player_name, true)
    players_changed.emit(players)
    var ips: Array = []
    for ip in IP.get_local_addresses():
        if ip.begins_with("192.168.") or ip.begins_with("10."):
            ips.append(ip)
    connection_changed.emit("Sala ativa. Os outros digitam este IP: %s" % ", ".join(ips))
    return OK

func join(address: String, port: int = DEFAULT_PORT) -> Error:
    close_session()
    if address.strip_edges().is_empty():
        connection_changed.emit("Informe o endereço do servidor.")
        return ERR_INVALID_PARAMETER
    peer = ENetMultiplayerPeer.new()
    var err := peer.create_client(address.strip_edges(), port)
    if err != OK:
        connection_changed.emit("Falha ao iniciar conexão: %s" % error_string(err))
        return err
    multiplayer.multiplayer_peer = peer
    is_server = false
    connection_changed.emit("Conectando a %s:%d..." % [address, port])
    return OK

func close_session() -> void:
    if multiplayer.multiplayer_peer != null:
        multiplayer.multiplayer_peer.close()
    multiplayer.multiplayer_peer = null
    peer = null
    is_server = false
    server_mode = false
    race_live = false
    server_clock = 0.0
    players.clear()
    players_changed.emit(players)

func _new_player(n: String, ready_value: bool) -> Dictionary:
    return {"name": n, "ready": ready_value, "position": 0, "distance": 0.0, "lane": 0.0, "speed": 0.0, "finished": false, "finish_time": 0.0}

func _on_peer_connected(id: int) -> void:
    if not is_server:
        return
    players[id] = _new_player("Piloto %d" % id, false)
    _rpc_sync_roster.rpc(players)
    players_changed.emit(players)

func _on_peer_disconnected(id: int) -> void:
    if is_server:
        players.erase(id)
        _recalculate_positions()
        _rpc_sync_roster.rpc(players)
    players_changed.emit(players)

func _on_connected() -> void:
    connection_changed.emit("Conectado ao servidor.")
    _rpc_register_player.rpc_id(1, player_name)

func _on_connection_failed() -> void:
    connection_changed.emit("Conexão recusada. Confira endereço e servidor.")
    close_session()

func _on_server_disconnected() -> void:
    connection_changed.emit("Conexão com o servidor perdida.")
    close_session()

@rpc("any_peer", "reliable")
func _rpc_register_player(name_value: String) -> void:
    if not is_server or race_live:
        return
    var id := multiplayer.get_remote_sender_id()
    players[id] = _new_player(name_value.strip_edges().left(20), false)
    _rpc_sync_roster.rpc(players)
    players_changed.emit(players)

@rpc("authority", "call_remote", "reliable")
func _rpc_sync_roster(roster: Dictionary) -> void:
    players = roster.duplicate(true)
    players_changed.emit(players)

func request_start_race() -> void:
    if is_server:
        _server_start_race()
    elif multiplayer.multiplayer_peer != null:
        _rpc_request_start.rpc_id(1)

@rpc("any_peer", "reliable")
func _rpc_request_start() -> void:
    if is_server:
        _server_start_race()

func _server_start_race() -> void:
    if not is_server or race_live or players.is_empty():
        return
    race_live = true
    server_clock = 0.0
    _inputs.clear()
    for id in players:
        players[id]["distance"] = 0.0
        players[id]["finished"] = false
        players[id]["finish_time"] = 0.0
    _rpc_race_start.rpc(Time.get_ticks_msec())
    race_started.emit(Time.get_ticks_msec())

@rpc("authority", "call_local", "reliable")
func _rpc_race_start(start_msec: int) -> void:
    race_live = true
    race_started.emit(start_msec)

## Clients send inputs, not final positions. Server advances distance from validated throttle/speed.
func submit_drive(throttle: float, brake: float, steer: float) -> void:
    if multiplayer.multiplayer_peer == null or not race_live:
        return
    var t := clampf(throttle, 0.0, 1.0)
    var b := clampf(brake, 0.0, 1.0)
    var s := clampf(steer, -1.0, 1.0)
    if is_server:
        _inputs[1] = [t, b, s]
    else:
        _rpc_submit_drive.rpc_id(1, t, b, s)

@rpc("any_peer", "unreliable")
func _rpc_submit_drive(throttle: float, brake: float, steer: float) -> void:
    if not is_server or not race_live:
        return
    var sender := multiplayer.get_remote_sender_id()
    _inputs[sender] = [clampf(throttle,0,1), clampf(brake,0,1), clampf(steer,-1,1)]

func _server_apply_drive(id: int, throttle: float, brake: float, steer: float) -> void:
    if not players.has(id) or players[id]["finished"]:
        return
    var dt := 1.0 / TICK_RATE
    var speed := float(players[id]["speed"])
    speed = move_toward(speed, 230.0 * throttle, 85.0 * dt) if throttle > 0.05 else move_toward(speed, 0.0, (150.0 if brake > 0.05 else 22.0) * dt)
    if brake > 0.05:
        speed = move_toward(speed, 0.0, 120.0 * brake * dt)
    players[id]["speed"] = clampf(speed, 0.0, 230.0)
    players[id]["lane"] = clampf(float(players[id]["lane"]) + steer * speed / 230.0 * 5.0 * dt, -4.5, 4.5)
    players[id]["distance"] = float(players[id]["distance"]) + speed / 3.6 * dt
    if float(players[id]["distance"]) >= RACE_DISTANCE:
        players[id]["finished"] = true
        players[id]["finish_time"] = server_clock
    _recalculate_positions()

func _recalculate_positions() -> void:
    var ids: Array = players.keys()
    ids.sort_custom(func(a, b):
        if bool(players[a]["finished"]) != bool(players[b]["finished"]):
            return bool(players[a]["finished"])
        if bool(players[a]["finished"]):
            return float(players[a]["finish_time"]) < float(players[b]["finish_time"])
        return float(players[a]["distance"]) > float(players[b]["distance"])
    )
    for i in range(ids.size()):
        players[ids[i]]["position"] = i + 1

func _server_broadcast_state() -> void:
    _recalculate_positions()
    _rpc_state_snapshot.rpc(players, server_clock)
    players_changed.emit(players)
    var all_finished := true
    for p in players.values():
        if not bool(p["finished"]):
            all_finished = false
            break
    if all_finished:
        race_live = false
        var results: Array = []
        for id in players:
            results.append({"id": id, "name": players[id]["name"], "position": players[id]["position"], "time": players[id]["finish_time"]})
        results.sort_custom(func(a,b): return int(a["position"]) < int(b["position"]))
        _rpc_race_results.rpc(results)
        race_finished.emit(results)

@rpc("authority", "call_remote", "unreliable")
func _rpc_state_snapshot(snapshot: Dictionary, clock: float) -> void:
    players = snapshot.duplicate(true)
    server_clock = clock
    players_changed.emit(players)

@rpc("authority", "call_local", "reliable")
func _rpc_race_results(results: Array) -> void:
    race_live = false
    race_finished.emit(results)
