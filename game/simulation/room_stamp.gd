class_name RoomStamp
extends RefCounted
## Habitaciones de tamaño fijo (2×2, 3×3...): en vez de dibujarlas esquina a esquina, el
## jugador elige el tamaño y toca el suelo; la habitación se encaja sola en el hueco libre
## más cercano al dedo. Es lo más rápido en el móvil, donde arrastrar con precisión cuesta.

## Tamaños que se ofrecen (lado del cuadrado, en casillas). 0 = libre (dibujarla a mano).
const SIZES: Array[int] = [2, 3, 4, 5, 6]
## Hasta cuántas casillas se aleja del dedo buscando un hueco donde quepa.
const SEARCH := 3


## La habitación libre de los Sims: sin tipo, la deciden sus muebles (RoomUsage).
const FREE := "__libre"
const OPEN := "__abierta"


## ¿Tiene sentido ese tamaño para esa habitación? (cabe en el local y llega al mínimo)
static func size_fits(layout: RestaurantLayout, tipo: String, n: int) -> bool:
	if tipo in [FREE, OPEN]:
		return n <= layout.size.x and n <= layout.size.y
	if not layout.room_types.has(tipo):
		return false
	return n * n >= int(layout.room_types[tipo]["minimo"]) and n <= layout.size.x and n <= layout.size.y


## El cuadrado de lado n centrado en la casilla tocada y metido dentro del local.
static func centered(layout: RestaurantLayout, n: int, cell: Vector2i) -> Rect2i:
	var pos := cell - Vector2i(int((n - 1) / 2), int((n - 1) / 2))
	pos.x = clampi(pos.x, 0, maxi(layout.size.x - n, 0))
	pos.y = clampi(pos.y, 0, maxi(layout.size.y - n, 0))
	return Rect2i(pos, Vector2i(n, n))


## Un rectángulo de este tamaño centrado en la casilla tocada y metido dentro del local.
static func centered_rect(layout: RestaurantLayout, rect_size: Vector2i, cell: Vector2i) -> Rect2i:
	var pos := cell - Vector2i(int((rect_size.x - 1) / 2), int((rect_size.y - 1) / 2))
	pos.x = clampi(pos.x, 0, maxi(layout.size.x - rect_size.x, 0))
	pos.y = clampi(pos.y, 0, maxi(layout.size.y - rect_size.y, 0))
	return Rect2i(pos, rect_size)


## Dónde encaja el cuadrado de lado n cerca de la casilla tocada: el sitio válido más
## cercano al centrado (si ninguno vale, el centrado, para que se vea por qué no cabe).
static func place(layout: RestaurantLayout, tipo: String, n: int, cell: Vector2i) -> Rect2i:
	var ideal := centered(layout, n, cell)
	if tipo in [FREE, OPEN]:
		return ideal  # El jugador elige qué paredes existentes quiere aprovechar.
	if layout.room_problem(tipo, ideal) == "":
		return ideal
	var best := ideal
	var best_dist := INF
	for dx in range(-SEARCH, SEARCH + 1):
		for dy in range(-SEARCH, SEARCH + 1):
			var pos := ideal.position + Vector2i(dx, dy)
			if pos.x < 0 or pos.y < 0 or pos.x + n > layout.size.x or pos.y + n > layout.size.y:
				continue
			var rect := Rect2i(pos, Vector2i(n, n))
			var dist := Vector2(dx, dy).length()
			if dist < best_dist and layout.room_problem(tipo, rect) == "":
				best = rect
				best_dist = dist
	return best
