class_name NavGrid
extends RefCounted
## Rejilla de paso que respeta las paredes finas (en el borde entre casillas, como en los
## Sims). Por dentro usa un AStarGrid2D al doble de resolución (ver EdgeGrid): las casillas son
## los puntos pares, los bordes y los vértices los de en medio. Un borde se puede cruzar si no
## hay pared (las puertas sí se cruzan) y las dos casillas están libres; un vértice, si no lo
## toca ninguna pared ni puerta y sus cuatro casillas están libres (así nadie corta una
## esquina en diagonal). Por fuera se usa como el AStarGrid2D de antes, en casillas.

## Coste de pasar por un borde o un vértice: más que por una casilla, para que los caminos
## vayan de casilla en casilla y no se deslicen por las líneas de la rejilla.
const LINE_WEIGHT := 2.0

var region := Rect2i()
var _astar := AStarGrid2D.new()
## Casillas que no se pueden pisar: casilla -> true
var _solid := {}
## Bordes con pared (no se cruzan) y con pared o puerta (tocan sus vértices).
var _blocking := {}
var _wallish := {}


## Prepara la rejilla para esta región de casillas y estas paredes (borde -> "pared"/"puerta").
func setup(cells: Rect2i, walls: Dictionary) -> void:
	region = cells
	_solid.clear()
	_blocking.clear()
	_wallish.clear()
	for e in walls:
		_wallish[e] = true
		if walls[e].get("tipo", "pared") != "puerta":
			_blocking[e] = true
	_astar = AStarGrid2D.new()
	_astar.region = Rect2i(cells.position * 2 - Vector2i.ONE, cells.size * 2 + Vector2i.ONE)
	_astar.cell_size = Vector2.ONE
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.update()
	var r := _astar.region
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			var p := Vector2i(x, y)
			if posmod(x, 2) == 0 and posmod(y, 2) == 0:
				continue
			_astar.set_point_weight_scale(p, LINE_WEIGHT)
			_refresh(p)


func has_point(cell: Vector2i) -> bool:
	return region.has_point(cell)


func is_point_solid(cell: Vector2i) -> bool:
	return not region.has_point(cell) or _solid.has(cell)


## Marca o desmarca una casilla como ocupada (y rehace sus bordes y vértices).
func set_point_solid(cell: Vector2i, solid: bool = true) -> void:
	if not region.has_point(cell):
		return
	if solid == _solid.has(cell):
		return
	if solid:
		_solid[cell] = true
	else:
		_solid.erase(cell)
	var p := cell * 2
	_astar.set_point_solid(p, solid)
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			if dx != 0 or dy != 0:
				_refresh(p + Vector2i(dx, dy))


func fill_solid_region(rect: Rect2i) -> void:
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			set_point_solid(Vector2i(x, y))


func set_point_weight_scale(cell: Vector2i, weight: float) -> void:
	if region.has_point(cell):
		_astar.set_point_weight_scale(cell * 2, weight)


## ¿Se puede ir directamente de una casilla a otra de al lado (también en diagonal) sin
## atravesar una pared?
func step_clear(a: Vector2i, b: Vector2i) -> bool:
	var d := b - a
	if absi(d.x) > 1 or absi(d.y) > 1:
		return false
	if is_point_solid(b):
		return false
	# El borde (recto) o el vértice (en diagonal) que hay entre las dos.
	return not _astar.is_point_solid(a + b)


## ¿Hay pared (no puerta) entre estas dos casillas vecinas? En diagonal, cualquier pared que
## llegue a la esquina que comparten las separa.
func wall_near(a: Vector2i, b: Vector2i) -> bool:
	var mid := a + b
	if posmod(mid.x, 2) == 1 and posmod(mid.y, 2) == 1:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if _blocking.has(mid + d):
				return true
		return false
	return _blocking.has(mid)


## Camino de casillas de `from` a `to` (incluidos), o vacío si no hay.
func get_id_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not region.has_point(from) or not region.has_point(to):
		return out
	# Como en el AStarGrid2D de antes, se puede salir de una casilla ocupada (quien está
	# dentro de un mueble al recargar la partida, por ejemplo).
	var stuck := _solid.has(from)
	if stuck:
		set_point_solid(from, false)
	var fine := _astar.get_id_path(from * 2, to * 2)
	if stuck:
		set_point_solid(from, true)
	for p in fine:
		if posmod(p.x, 2) == 0 and posmod(p.y, 2) == 0:
			var c := p / 2
			# Si el camino se ha deslizado por una línea de la rejilla, se rellena con las
			# casillas por las que pasa (libres, porque si no esa línea no se podría pisar).
			while not out.is_empty() and maxi(absi(c.x - out[-1].x), absi(c.y - out[-1].y)) > 1:
				var last: Vector2i = out[-1]
				var next := last + Vector2i(signi(c.x - last.x), signi(c.y - last.y))
				if is_point_solid(next) or not step_clear(last, next):
					next = last + Vector2i(signi(c.x - last.x), 0) if c.x != last.x else last + Vector2i(0, signi(c.y - last.y))
				out.append(next)
			out.append(c)
	return out


## Rehace si se puede pisar un punto intermedio (borde o vértice).
func _refresh(p: Vector2i) -> void:
	if not _astar.region.has_point(p):
		return
	var ox := posmod(p.x, 2) == 1
	var oy := posmod(p.y, 2) == 1
	if not ox and not oy:
		return
	var solid := false
	if ox and oy:
		# Vértice: lo bloquea cualquier pared o puerta que llegue a él, o una casilla ocupada.
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if _wallish.has(p + d):
				solid = true
		for d in [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			if is_point_solid((p + d) / 2):
				solid = true
	else:
		solid = _blocking.has(p)
		for c in EdgeGrid.edge_cells(p):
			if is_point_solid(c):
				solid = true
	_astar.set_point_solid(p, solid)
