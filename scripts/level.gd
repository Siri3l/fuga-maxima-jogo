extends RefCounted
## Coordenadas em tiles, com a origem no canto superior esquerdo da área jogável.

const TILE := 16
const WIDTH := 10
const HEIGHT := 18
const ORIGIN := Vector2(0, 28)
const DATA := [
	{
		"name": "PÁTIO DE TRIAGEM",
		"map": [
			"#####E####",
			"####..####",
			"###....###",
			"##H.....##",
			"####..####",
			"##......##",
			"##..#..H##",
			"##.C...###",
			"####.#####",
			"##.....###",
			"##H.....##",
			"####B...##",
			"#####..###",
			"####...###",
			"###...####",
			"###..#####",
			"####P#####",
			"##########",
		],
		"guards": [
			[Vector2i(6, 10), Vector2i(3, 10)],
			[Vector2i(7, 5), Vector2i(4, 5), Vector2i(5, 6)]
		],
		"dogs": []
	},
	{
		"name": "CANIL DE SEGURANÇA",
		"map": [
			"####E#####",
			"####..####",
			"###...H###",
			"###.#..###",
			"##.....###",
			"##.##.####",
			"##....####",
			"##.C#..###",
			"###....H##",
			"#####..###",
			"###B...###",
			"###.######",
			"##....H###",
			"##..#..###",
			"##.....###",
			"#####..###",
			"#####P####",
			"##########",
		],
		"guards": [
			[Vector2i(2, 14), Vector2i(5, 14)],
			[Vector2i(3, 4), Vector2i(6, 4)]
		],
		"dogs": [[Vector2i(6, 8), Vector2i(4, 8), Vector2i(3, 8)]]
	},
	{
		"name": "MURALHA EXTERNA",
		"map": [
			"#####E####",
			"####..####",
			"##H....###",
			"##.#...###",
			"##...C.###",
			"##.###.###",
			"##.....###",
			"##.B.H####",
			"###.######",
			"##....####",
			"##.##.####",
			"##H....###",
			"###..#####",
			"###.#..###",
			"###....###",
			"####..####",
			"####P#####",
			"##########",
		],
		"guards": [
			[Vector2i(6, 14), Vector2i(3, 14)],
			[Vector2i(2, 9), Vector2i(5, 9)],
			[Vector2i(2, 4), Vector2i(5, 4), Vector2i(6, 3)]
		],
		"dogs": [[Vector2i(5, 6), Vector2i(2, 6)]]
	}
]

var data: Dictionary
var grid := AStarGrid2D.new()
var start: Vector2
var exit: Vector2
var gate: Vector2i
var baton: Vector2
var card: Vector2
var hides: Array[Vector2i] = []


func _init(index: int) -> void:
	data = DATA[index]
	grid.region = Rect2i(0, 0, WIDTH, HEIGHT)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.update()
	for y in range(HEIGHT):
		for x in range(WIDTH):
			var cell := Vector2i(x, y)
			match data.map[y][x]:
				"#":
					grid.set_point_solid(cell)
				"P":
					start = center(cell)
				"E":
					gate = cell
					exit = center(cell)
				"B":
					baton = center(cell)
				"C":
					card = center(cell)
				"H":
					hides.append(cell)


func center(cell: Vector2i) -> Vector2:
	return ORIGIN + Vector2(cell) * TILE + Vector2.ONE * (TILE / 2.0)


func cell_at(point: Vector2) -> Vector2i:
	return Vector2i(((point - ORIGIN) / TILE).floor())


func wall(cell: Vector2i) -> bool:
	return not grid.region.has_point(cell) or grid.is_point_solid(cell)


func hiding_at(point: Vector2) -> bool:
	var cell := cell_at(point)
	return cell in hides and point.distance_squared_to(center(cell)) <= 16.0


func solid(point: Vector2, radius: float = 3.0) -> bool:
	for offset in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		if wall(cell_at(point + offset * radius)):
			return true
	return false


func clear_line(from: Vector2, to: Vector2, radius: float = 0.0) -> bool:
	var steps := maxi(1, ceili(from.distance_to(to) / 2.0))
	for i in range(1, steps + 1):
		if solid(from.lerp(to, float(i) / steps), radius):
			return false
	return true


func move(pos: Vector2, vel: Vector2, delta: float) -> Vector2:
	var next := pos + Vector2(vel.x * delta, 0)
	if not solid(next):
		pos.x = next.x
	next = pos + Vector2(0, vel.y * delta)
	if not solid(next):
		pos.y = next.y
	return pos


func next_target(from: Vector2, to: Vector2) -> Vector2:
	if clear_line(from, to, 3.0):
		return to
	var path := grid.get_id_path(cell_at(from), cell_at(to))
	# Passe pelo centro do tile atual se a próxima curva estiver encostada na parede.
	if path.size() > 1:
		var next := center(path[1])
		if clear_line(from, next, 3.0):
			return next
		return center(path[0])
	return to
