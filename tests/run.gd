extends SceneTree

const Game := preload("res://scripts/game.gd")
const Level := preload("res://scripts/level.gd")
const Enemy := preload("res://scripts/enemy.gd")
const Steering := preload("res://scripts/steering.gd")
const DT := 1.0 / 60.0

var failures := 0
var checks := 0


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FALHA: ", description)


func run() -> void:
	var origin := Vector2.ZERO
	var target := Vector2(20, 0)
	var target_vel := Vector2(0, 12)
	check(Steering.seek(origin, origin, 40, target).x > 0, "Seek aproxima")
	check(Steering.flee(origin, origin, 40, target).x < 0, "Flee afasta")
	check(Steering.arrive(origin, origin, 40, target, 40).length() < 40, "Arrive freia")
	check(Steering.arrive(target, target_vel, 40, target, 40) == -target_vel, "Arrive para")
	check(Steering.pursuit(origin, origin, 40, target, target_vel).y > 0, "Pursuit antecipa")
	check(Steering.evade(origin, origin, 40, target, target_vel).y < 0, "Evade antecipa")

	var game := Game.new()
	root.add_child(game)
	game.set_physics_process(false)
	var map := Level.new(0)
	var lower := map.center(Vector2i(3, 9))
	check(not map.clear_line(lower, map.center(Vector2i(3, 7))), "Parede bloqueia visão")
	check(map.move(lower, Vector2(0, -100), 0.1) == lower, "Parede bloqueia movimento")
	var guard := Enemy.new(map, map.data.guards[0], false)
	var front := guard.pos + guard.facing * 52
	check(guard.sees(map, front, false) and not guard.sees(map, front, true), "Agachamento reduz detecção")
	check(not guard.sees(map, guard.pos - guard.facing * 12, false), "Guarda não vê atrás")
	guard.tick(map, front, origin, false, false, DT)
	check(guard.state == Enemy.State.ALERT, "Ronda para alerta")
	for frame in range(27):
		guard.tick(map, front, origin, false, false, DT)
	check(guard.state == Enemy.State.CHASE, "Alerta para caça")
	for frame in range(40):
		guard.tick(map, map.start, origin, false, false, DT)
	check(guard.state == Enemy.State.SEARCH, "Caça para busca")
	guard.tick(map, front, target_vel, false, true, DT)
	check(guard.state == Enemy.State.SCARED, "Cassetete interrompe busca")
	guard.tick(map, map.start, origin, false, false, DT)
	check(guard.state == Enemy.State.PATROL, "Fim do efeito retoma ronda")
	var cover := map.center(map.hides[2])
	guard.pos = cover + Vector2(16, 0)
	guard.facing = Vector2.LEFT
	check(guard.sees(map, cover, false) and not guard.sees(map, cover, true), "Esconderijo protege ao agachar")

	game.load_phase(1)
	game.player = game.level.baton
	game.step_play(origin, DT)
	check(not game.baton_available and game.scared_time == 5.0, "Coleta do cassetete")
	for enemy in game.enemies:
		check(enemy.state == Enemy.State.SCARED, "Guarda e cão fogem")
	game.load_phase(0)
	game.player = game.enemies[0].pos
	game.step_play(origin, DT)
	check(game.screen == Game.Screen.CAUGHT and game.retries == 1, "Captura")
	game._physics_process(1.2)
	check(game.screen == Game.Screen.PLAY and game.player == game.level.start, "Retorno à base")
	var gate_approach := game.level.exit + Vector2(0, 11)
	game.player = gate_approach
	game.step_play(Vector2.UP, DT)
	check(game.screen == Game.Screen.PLAY and game.player == gate_approach, "Portão bloqueia passagem sem cartão")
	game.load_phase(0)

	for index in range(Level.DATA.size()):
		check(game.phase == index, "Ordem dos setores")
		check(game.level.cell_at(game.level.exit).y == 0, "Portão no topo")
		check(game.camera_top() == Level.ORIGIN.y + Level.HEIGHT * Level.TILE - Game.H, "Câmera na base")
		check(Level.WIDTH * Level.TILE == Game.W, "Toda a largura cabe na tela")
		check(Level.HEIGHT * Level.TILE >= Game.H * 2, "Setor tem extensão vertical")
		check(absf(game.level.start.x - game.level.exit.x) <= Level.TILE, "Portão alinhado com a entrada")
		game.player = game.level.exit
		check(game.camera_top() == 0.0, "Câmera acompanha a subida até o topo")
		game.player = game.level.start
		for enemy in game.enemies:
			for point in enemy.route:
				check(not game.level.solid(point), "Ronda em piso livre")
		check(traverse(game), "Travessia do setor %d com inimigos ativos" % (index + 1))
		if game.screen == Game.Screen.CLEAR:
			game._physics_process(1.2)
		elif index + 1 < Level.DATA.size():
			game.load_phase(index + 1)
	check(game.screen == Game.Screen.END, "Final após setor 3")
	print("%d/%d verificações passaram." % [checks - failures, checks])
	quit(int(failures > 0))


func traverse(game: Game) -> bool:
	# O primeiro setor começa com uma breve espera pela ronda.
	var waits := [45, 0, 0]
	for frame in range(waits[game.phase]):
		game.step_play(Vector2.ZERO, DT)
	var map := game.level
	var start := map.cell_at(map.start)
	var exit := map.cell_at(map.exit)
	var card := map.cell_at(map.card)
	var path := map.grid.get_id_path(start, card)
	if game.phase >= 1:
		var baton := map.cell_at(map.baton)
		path = map.grid.get_id_path(start, baton)
		path.append_array(map.grid.get_id_path(baton, card))
	path.append_array(map.grid.get_id_path(card, exit))
	for cell in path:
		var target := map.center(cell)
		for frame in range(32):
			if game.screen != Game.Screen.PLAY or game.player.distance_to(target) < 0.7:
				break
			game.step_play((target - game.player).limit_length(80.0 * DT) / (80.0 * DT), DT)
		if game.screen == Game.Screen.CAUGHT:
			return false
	return game.screen == Game.Screen.CLEAR
