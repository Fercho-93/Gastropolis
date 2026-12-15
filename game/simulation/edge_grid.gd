class_name EdgeGrid
extends RefCounted
## Coordenadas «finas» para las paredes, como en los Sims: las paredes van en el borde entre
## dos casillas, no ocupan casilla. En la rejilla fina (el doble de resolución):
##  - una casilla (x, y) es el punto (2x, 2y): las dos coordenadas pares;
##  - un borde entre dos casillas vecinas es la suma de las dos: una coordenada impar;
##  - un vértice (donde se cruzan las líneas de la rejilla) tiene las dos impares.
## Así una pared se guarda con su borde (un Vector2i) y una línea de pared va de vértice a
## vértice.


static func is_edge(p: Vector2i) -> bool:
	return posmod(p.x, 2) != posmod(p.y, 2)


static func is_vertex(p: Vector2i) -> bool:
	return posmod(p.x, 2) == 1 and posmod(p.y, 2) == 1


## Borde entre dos casillas vecinas (en horizontal o vertical).
static func edge_between(a: Vector2i, b: Vector2i) -> Vector2i:
	return a + b


## Las dos casillas que separa un borde.
static func edge_cells(e: Vector2i) -> Array[Vector2i]:
	if posmod(e.x, 2) == 1:
		return [Vector2i((e.x - 1) / 2, e.y / 2), Vector2i((e.x + 1) / 2, e.y / 2)]
	return [Vector2i(e.x / 2, (e.y - 1) / 2), Vector2i(e.x / 2, (e.y + 1) / 2)]


## ¿La pared de este borde corre a lo largo del eje X? (separa una casilla de la de arriba)
static func runs_along_x(e: Vector2i) -> bool:
	return posmod(e.y, 2) == 1


## Centro del borde en el mundo (las casillas están en coordenadas enteras).
static func world_center(e: Vector2i) -> Vector2:
	return Vector2(e.x / 2.0, e.y / 2.0)


## Bordes del contorno de un rectángulo de casillas, en orden: arriba, abajo, izquierda, derecha.
static func rect_border(rect: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var x1 := rect.end.x - 1
	var y1 := rect.end.y - 1
	for x in range(rect.position.x, rect.end.x):
		out.append(Vector2i(2 * x, 2 * rect.position.y - 1))
		out.append(Vector2i(2 * x, 2 * y1 + 1))
	for y in range(rect.position.y, rect.end.y):
		out.append(Vector2i(2 * rect.position.x - 1, 2 * y))
		out.append(Vector2i(2 * x1 + 1, 2 * y))
	return out


## Bordes de una línea recta de pared entre dos vértices (en la dirección más larga).
static func line_edges(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if absi(b.x - a.x) >= absi(b.y - a.y):
		for fx in range(mini(a.x, b.x) + 1, maxi(a.x, b.x), 2):
			out.append(Vector2i(fx, a.y))
	else:
		for fy in range(mini(a.y, b.y) + 1, maxi(a.y, b.y), 2):
			out.append(Vector2i(a.x, fy))
	return out


## Vértice de la rejilla más cercano a un punto del suelo (x, z del mundo).
static func nearest_vertex(ground: Vector2) -> Vector2i:
	return Vector2i(2 * roundi(ground.x - 0.5) + 1, 2 * roundi(ground.y - 0.5) + 1)


## Borde más cercano a un punto del suelo (x, z del mundo).
static func nearest_edge(ground: Vector2) -> Vector2i:
	var cell := Vector2i(roundi(ground.x), roundi(ground.y))
	var best := Vector2i.ZERO
	var best_d := INF
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var e: Vector2i = cell * 2 + d
		var dist := world_center(e).distance_to(ground)
		if dist < best_d:
			best_d = dist
			best = e
	return best


## Los bordes seguidos en la misma línea que `e` que están en `edges` (una pared entera).
static func run_through(e: Vector2i, edges: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = [e]
	var step := Vector2i(2, 0) if runs_along_x(e) else Vector2i(0, 2)
	for dir in [1, -1]:
		var p: Vector2i = e + step * dir
		while edges.has(p):
			out.append(p)
			p += step * dir
	return out
