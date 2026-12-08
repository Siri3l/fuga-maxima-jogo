extends Node2D

const Level := preload("res://scripts/level.gd")
const Enemy := preload("res://scripts/enemy.gd")
const W := 160
const H := 144
const WHITE := Color.WHITE
const BLACK := Color.BLACK
const PRISONER := ["..####..", ".######.", "..#..#..", "..####..",
	".######.", "##....##", "..####..", ".##..##."]
const GUARD := ["########", "..####..", "..#..#..", ".######.",
	"#.####.#", "#.####.#", "..#..#..", ".##..##."]
const DOG := ["........", ".....#.#", "#...####", "########",
	"########", ".#.##.#.", ".#....#.", "........"]
const OVERHEAD_PRISONER := ["..####..", "..####..", "...##...", "###..###",
	".######.", ".#....#.", "..#..#..", "..#..#.."]
const OVERHEAD_GUARD := ["..####..", ".######.", "...##...", "##....##",
	"########", ".######.", "..#..#..", "..#..#.."]
const OVERHEAD_DOG := ["...##...", "..####..", ".#.##.#.", "...##...",
	"..####..", ".######.", "..####..", "....#..."]

enum Screen { TITLE, PLAY, CAUGHT, CLEAR, END }
var screen := Screen.TITLE
var elapsed := 0.0
var phase := 0
var level: Level
var enemies: Array[Enemy] = []
var player := Vector2.ZERO
var player_vel := Vector2.ZERO
var player_facing := Vector2.UP
var sneaking := false
var baton_available := true
var has_card := false
var scared_time := 0.0
var debug := false
var retries := 0
var pixel_font := SystemFont.new()


func _ready() -> void:
	pixel_font.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "monospace"])
	pixel_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	pixel_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	pixel_font.generate_mipmaps = false


func show_screen(next: Screen) -> void:
	screen = next
	elapsed = 0.0


func load_phase(index: int) -> void:
	phase = index
	level = Level.new(index)
	player = level.start
	player_vel = Vector2.ZERO
	player_facing = Vector2.UP
	sneaking = false
	baton_available = true
	has_card = false
	scared_time = 0.0
	enemies.clear()
	for route in level.data.guards:
		enemies.append(Enemy.new(level, route, false))
	for route in level.data.dogs:
		enemies.append(Enemy.new(level, route, true))
	show_screen(Screen.PLAY)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_ENTER:
			if screen == Screen.TITLE:
				retries = 0
				load_phase(0)
			elif screen == Screen.END and elapsed >= 3.0:
				show_screen(Screen.TITLE)
		KEY_H:
			debug = not debug
		KEY_R:
			if screen == Screen.PLAY or screen == Screen.CAUGHT:
				load_phase(phase)
		KEY_ESCAPE:
			show_screen(Screen.TITLE)


func held(first: Key, second: Key) -> bool:
	return Input.is_physical_key_pressed(first) or Input.is_physical_key_pressed(second)


func _physics_process(delta: float) -> void:
	elapsed += delta
	match screen:
		Screen.PLAY:
			var direction := Vector2(
				float(held(KEY_RIGHT, KEY_D)) - float(held(KEY_LEFT, KEY_A)),
				float(held(KEY_DOWN, KEY_S)) - float(held(KEY_UP, KEY_W))
			).normalized()
			sneaking = held(KEY_SHIFT, KEY_SPACE)
			step_play(direction, delta)
		Screen.CAUGHT:
			if elapsed > 1.1:
				load_phase(phase)
		Screen.CLEAR:
			if elapsed > 1.1:
				if phase + 1 < Level.DATA.size():
					load_phase(phase + 1)
				else:
					show_screen(Screen.END)
	queue_redraw()


func step_play(direction: Vector2, delta: float) -> void:
	if not direction.is_zero_approx():
		player_facing = direction
	var old := player
	player = level.move(player, direction * (35.0 if sneaking else 80.0), delta)
	if not has_card and level.cell_at(player + Vector2(0, -3)) == level.gate:
		player.y = old.y
	player_vel = (player - old) / delta
	scared_time = maxf(0.0, scared_time - delta)
	if not has_card and player.distance_squared_to(level.card) < 81.0:
		has_card = true
	if baton_available and player.distance_to(level.baton) < 10.0:
		baton_available = false
		scared_time = 5.0
	for enemy in enemies:
		enemy.tick(level, player, player_vel, sneaking, scared_time > 0.0, delta)
		if scared_time <= 0.0 and enemy.pos.distance_to(player) < 9.0 and level.clear_line(enemy.pos, player):
			retries += 1
			show_screen(Screen.CAUGHT)
			return
	if has_card and player.distance_to(level.exit) < 9.0:
		show_screen(Screen.CLEAR)


func ink(x: float, y: float, width: float, height: float, color: Color = WHITE) -> void:
	draw_rect(Rect2(floorf(x), floorf(y), width, height), color)


func label(value: String, x: float, y: float, size: int = 9, color: Color = WHITE) -> void:
	draw_string(pixel_font, Vector2(roundf(x), roundf(y)), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func centered(value: String, y: float, size: int, color: Color = WHITE) -> void:
	var width := pixel_font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	label(value, (W - width) / 2.0, y, size, color)


func sprite(shape: Array, point: Vector2, scale_factor: int = 1, flip: bool = false) -> void:
	for y in range(shape.size()):
		for x in range(8):
			var column := 7 - x if flip else x
			if shape[y][column] == "#":
				ink(point.x + x * scale_factor, point.y + y * scale_factor, scale_factor, scale_factor)


func overhead_sprite(shape: Array, center: Vector2, facing: Vector2) -> void:
	var angle := roundf((facing.angle() + PI / 2.0) / (PI / 2.0)) * PI / 2.0
	for y in range(8):
		for x in range(8):
			if shape[y][x] == "#":
				var offset := (Vector2(x, y) - Vector2(3.5, 3.5)).rotated(angle)
				var pixel := center.round() + (offset - Vector2(0.5, 0.5)).round()
				ink(pixel.x, pixel.y, 1, 1)


func _draw() -> void:
	ink(0, 0, W, H, BLACK)
	match screen:
		Screen.TITLE:
			draw_title()
		Screen.END:
			draw_end()
		_:
			draw_play()


func draw_title() -> void:
	ink(4, 4, 152, 136)
	ink(5, 5, 150, 134, BLACK)
	centered("PRISÃO / 3 SETORES", 19, 8)
	ink(13, 25, 134, 1)
	centered("FUGA MÁXIMA", 47, 19)
	sprite(GUARD, Vector2(26, 62), 2)
	sprite(PRISONER, Vector2(68, 57), 3)
	sprite(DOG, Vector2(118, 62), 2, true)
	centered("SETAS / WASD   MOVER", 96, 8)
	centered("SHIFT   AGACHAR", 107, 8)
	ink(29, 115, 102, 15)
	centered("ENTER  INICIAR", 126, 9, BLACK)


func camera_top() -> float:
	return roundf(clampf(player.y - H * 0.56, 0.0, Level.ORIGIN.y + Level.HEIGHT * Level.TILE - H))


func draw_play() -> void:
	var top := camera_top()
	draw_set_transform(Vector2(0, -top))
	var first := floori(top / Level.TILE)
	var last := mini(ceili((top + H - Level.ORIGIN.y) / Level.TILE), Level.HEIGHT)
	for y in range(first, last):
		for x in range(Level.WIDTH):
			var cell := Vector2i(x, y)
			var point := level.center(cell) - Vector2(8, 8)
			if level.wall(cell):
				draw_wall(point, x, y)
			else:
				ink(point.x + 8, point.y + 8, 1, 1)
	var door := level.exit
	ink(door.x - 8, door.y - 8, 2, 16)
	ink(door.x + 6, door.y - 8, 2, 16)
	if has_card:
		for step in range(-6, 7, 3):
			ink(door.x - 5, door.y + step, 10, 1)
	else:
		for bar in range(-5, 6, 3):
			ink(door.x + bar, door.y - 7, 1, 14)
		ink(door.x - 6, door.y, 12, 2)
	label("SAÍDA", door.x - 32, door.y + 3, 8)
	for cell in level.hides:
		var hide := level.center(cell)
		draw_rect(Rect2(hide - Vector2(7, 7), Vector2(14, 14)), WHITE, false, 1.0)
		for y in [-5, 3]:
			for x in [-5, 3]:
				ink(hide.x + x, hide.y + y, 2, 2)
	if not has_card:
		var card := level.card
		ink(card.x - 5, card.y - 4, 10, 8)
		ink(card.x - 3, card.y - 2, 2, 2, BLACK)
		ink(card.x + 1, card.y - 2, 3, 1, BLACK)
		ink(card.x - 3, card.y + 2, 7, 1, BLACK)
	if baton_available:
		var baton := level.baton
		ink(baton.x - 6, baton.y - 2, 12, 4)
		ink(baton.x - 2, baton.y - 1, 1, 2, BLACK)
		ink(baton.x + 2, baton.y - 1, 1, 2, BLACK)
		ink(baton.x - 6, baton.y - 3, 2, 6)
	for enemy in enemies:
		if enemy.state != Enemy.State.SCARED:
			draw_sensor(enemy)
	for enemy in enemies:
		draw_enemy(enemy)
	if screen != Screen.CAUGHT or int(elapsed * 10) % 2 == 0:
		var origin := player.round() - Vector2(5, 5)
		ink(origin.x, origin.y, 10, 10, BLACK)
		overhead_sprite(OVERHEAD_PRISONER, player, player_facing)
		if sneaking:
			ink(origin.x + 2, origin.y + 10, 6, 1)
	draw_set_transform(Vector2.ZERO)
	draw_hud()
	if screen == Screen.CAUGHT or screen == Screen.CLEAR:
		ink(9, 55, 142, 35)
		ink(10, 56, 140, 33, BLACK)
		if screen == Screen.CAUGHT:
			centered("CAPTURADO", 71, 14)
			centered("Voltando à base", 83, 8)
		else:
			centered("SETOR LIBERADO", 71, 14)
			centered("Portão aberto", 83, 8)


func draw_wall(point: Vector2, x: int, y: int) -> void:
	ink(point.x, point.y, 16, 16)
	ink(point.x, point.y + 7, 16, 1, BLACK)
	ink(point.x, point.y + 15, 16, 1, BLACK)
	ink(point.x + 4 + (y % 2) * 5, point.y, 1, 7, BLACK)
	ink(point.x + 10 - (y % 2) * 5, point.y + 8, 1, 7, BLACK)
	if x % 3 == 0:
		ink(point.x + 2, point.y + 3, 2, 1, BLACK)


func draw_sensor(enemy: Enemy) -> void:
	var half_angle := PI if enemy.dog else acos(0.64)
	var reach := (53.0 if enemy.dog else 66.0) * (0.55 if sneaking else 1.0)
	var rays := 28 if enemy.dog else 18
	for ray in range(rays + 1):
		var angle := enemy.facing.angle() + lerpf(-half_angle, half_angle, float(ray) / rays)
		var direction := Vector2.from_angle(angle)
		for distance in range(3, ceili(reach), 2):
			var point := enemy.pos + direction * distance
			if level.wall(level.cell_at(point)):
				break
			if enemy.dog:
				if distance > reach - 5.0 and ray % 2 == 0:
					ink(point.x, point.y, 1, 1)
			elif (ray + distance / 2) % 3 == 0:
				ink(point.x, point.y, 1, 1)


func draw_enemy(enemy: Enemy) -> void:
	var origin := enemy.pos.round() - Vector2(4, 4)
	ink(origin.x - 1, origin.y - 1, 10, 10, BLACK)
	overhead_sprite(OVERHEAD_DOG if enemy.dog else OVERHEAD_GUARD, enemy.pos, enemy.facing)
	var marker := ""
	match enemy.state:
		Enemy.State.ALERT, Enemy.State.CHASE:
			marker = "!"
		Enemy.State.SEARCH:
			marker = "?"
		Enemy.State.SCARED:
			marker = "~"
	if debug:
		marker = Enemy.LABELS[enemy.state]
		draw_line(enemy.pos.round(), (enemy.pos + enemy.vel * 0.25).round(), WHITE)
		if not enemy.dog and enemy.state in [Enemy.State.CHASE, Enemy.State.SCARED]:
			var speed := 57.0 if enemy.state == Enemy.State.CHASE else 61.0
			var lead := Enemy.Steering.predict(enemy.pos, speed, player, player_vel)
			ink(lead.x - 2, lead.y, 5, 1)
			ink(lead.x, lead.y - 2, 1, 5)
	if not marker.is_empty():
		var width := ceili(pixel_font.get_string_size(marker, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x)
		ink(enemy.pos.x - width / 2.0 - 1, origin.y - 10, width + 2, 9, BLACK)
		label(marker, enemy.pos.x - width / 2.0, origin.y - 3, 8)


func draw_hud() -> void:
	ink(0, 0, W, Level.ORIGIN.y, BLACK)
	ink(3, 2, 20, 10)
	label("%d/3" % (phase + 1), 5, 10, 8, BLACK)
	label(level.data.name, 27, 10, 8)
	if scared_time > 0.0:
		label("%.1fs" % scared_time, 130, 10, 8)
	elif sneaking:
		label("BAIXO", 130, 10, 8)
	elif debug:
		label("IA", 144, 10, 8)
	var objective := "CARTÃO > PORTÃO NO TOPO"
	if has_card:
		objective = "CARTÃO OK > SUBA AO PORTÃO"
	if level.hiding_at(player):
		objective = "ESCONDIDO" if sneaking else "SHIFT > ESCONDER"
	label(objective, 4, 22, 8)
	ink(3, 26, W - 6, 1)


func draw_end() -> void:
	var horizon := 101
	var sun := Vector2(116, roundf(119.0 - minf(elapsed / 3.0, 1.0) * 76.0))
	draw_circle(sun, 15, WHITE, true, -1, false)
	for index in range(12):
		var direction := Vector2.from_angle(TAU * index / 12.0)
		draw_line((sun + direction * 19).round(), (sun + direction * 25).round(), WHITE)
	ink(0, horizon, W, H - horizon, BLACK)
	ink(0, horizon, W, 1)
	for y in range(horizon + 5, H, 6):
		for x in range((y % 2) * 4, W, 8):
			ink(x, y, 2, 1)
	ink(0, 43, 11, 58)
	for y in range(49, horizon, 7):
		ink(0, y, 11, 1, BLACK)
	sprite(PRISONER, Vector2(minf(65.0, 14.0 + elapsed * 19.0),
		85 - int(elapsed * 7) % 2 * int(elapsed < 3.0)), 2)
	if elapsed >= 3.0:
		ink(0, 108, W, 36, BLACK)
		centered("VOCÊ ESTÁ LIVRE", 124, 15)
		centered("ENTER  VOLTAR", 137, 8)
