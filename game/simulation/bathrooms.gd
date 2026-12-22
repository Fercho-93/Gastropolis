class_name Bathrooms
extends RefCounted
## Los baños de mujeres y de hombres, como en un restaurante de verdad.
##
## - Para quién son lo dicen sus muebles, igual que el uso de una habitación libre (RoomUsage):
##   el cartel de la puerta; sin cartel, si hay urinarios son de hombres; y si no, son mixtos.
## - Cada puesto es individual: una cabina cerrada con su inodoro. Los urinarios de pared van
##   solo en los de hombres. Un inodoro suelto no tiene intimidad: mientras alguien lo usa no
##   entra nadie más (como en un baño pequeño con pestillo).
##
## Aquí solo hay reglas sobre el plano; el viaje al baño de un cliente está en Customers.

const WOMEN := "mujeres"
const MEN := "hombres"
const EVERYONE := "todos"
const SIGNS := { "cartel_mujeres": WOMEN, "cartel_hombres": MEN }
## Muebles que son un puesto, y si son privados (los demás, solo de uno en uno).
const STALLS := { "cabina": true, "urinario": true, "inodoro": false }
## Nombres de mujer que no acaban en «a» (los demás se deducen por la terminación).
const WOMEN_NAMES := ["Carmen", "Isabel", "Pilar", "Inés", "Irene", "Beatriz", "Rocío", "Doña Encarna"]


## Para quién es esta habitación: WOMEN, MEN o EVERYONE.
static func public_of(layout: RestaurantLayout, room: Dictionary) -> String:
	var out := EVERYONE
	for f in layout.furniture_in(room):
		if SIGNS.has(f["tipo"]):
			return SIGNS[f["tipo"]]
		if f["tipo"] == "urinario":
			out = MEN
	return out


static func admits(public: String, who: String) -> bool:
	return public == EVERYONE or public == who


## A qué baño va esta persona, por su nombre.
static func public_for_name(full_name: String) -> String:
	var first := full_name.get_slice(" ", 0)
	if WOMEN_NAMES.has(first) or WOMEN_NAMES.has(full_name) or first.ends_with("a"):
		return WOMEN
	return MEN


static func public_for(g: CustomerGroup, member: int) -> String:
	if member < g.people.size() and g.people[member] != null:
		return public_for_name(g.people[member].nombre)
	return public_for_name(Conversation.customer_name(g, member))


## Los puestos de unos baños: [{celda (donde se está), tipo, uid}]. En la cabina se entra; el
## urinario y el inodoro suelto se usan desde delante.
static func stalls(layout: RestaurantLayout, room: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f in layout.furniture_in(room):
		if STALLS.has(f["tipo"]):
			out.append({ "celda": f["celda"] if f["tipo"] == "cabina" else front_of(layout, f), "tipo": f["tipo"], "uid": f["uid"] })
	return out


## Casilla de delante de un mueble de los baños.
static func front_of(layout: RestaurantLayout, f: Dictionary) -> Vector2i:
	return f["celda"] + RestaurantLayout.rotate_cell(RestaurantLayout.v2i(layout.catalog[f["tipo"]]["uso"]), f["rot"])


## Cuántos pueden estar a la vez: los puestos privados; con inodoros sueltos, de uno en uno.
static func capacity(layout: RestaurantLayout, room: Dictionary) -> int:
	var list := stalls(layout, room)
	var closed := list.filter(func(s): return STALLS[s["tipo"]]).size()
	return maxi(closed, 1 if not list.is_empty() else 0)


## Puestos que puede usar ahora `who` en esta habitación, sabiendo qué puestos usan los que
## están dentro (`inside`: casilla de cada uno).
static func free_stalls(layout: RestaurantLayout, room: Dictionary, who: String, inside: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not admits(public_of(layout, room), who):
		return out
	var list := stalls(layout, room)
	var open_in_use := list.any(func(s): return not STALLS[s["tipo"]] and inside.has(s["celda"]))
	if open_in_use:
		return out
	for s in list:
		if s["tipo"] == "urinario" and who != MEN:
			continue
		if not STALLS[s["tipo"]] and not inside.is_empty():
			continue
		if not inside.has(s["celda"]):
			out.append(s)
	return out


## Lavabos de la habitación: [casilla desde la que se usan].
static func basins(layout: RestaurantLayout, room: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for f in layout.furniture_in(room, "lavabo"):
		out.append(front_of(layout, f))
	return out


## Para quién faltan baños entre las habitaciones dadas ("" si hay para todos).
static func missing_public(layout: RestaurantLayout, rooms: Array) -> String:
	for who in [WOMEN, MEN]:
		if not rooms.any(func(r): return admits(public_of(layout, r), who)):
			return who
	return ""


## Tabiques y puertas de las cabinas, para la rejilla de paso: solo se entra por delante.
static func partitions(layout: RestaurantLayout) -> Dictionary:
	var out := {}
	for f in layout.furniture:
		if f["tipo"] != "cabina":
			continue
		var front := front_of(layout, f) - f["celda"] as Vector2i
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var edge: Vector2i = f["celda"] * 2 + d
			if d != front:
				out[edge] = { "tipo": "pared" }
			elif not out.has(edge):
				out[edge] = { "tipo": "puerta" }
	return out


## Por qué no se puede poner esto en unos baños ("" si se puede): los urinarios no van en los
## de mujeres, y una puerta solo lleva un cartel.
static func placement_problem(layout: RestaurantLayout, tipo: String, cell: Vector2i, ignore_uid: int) -> String:
	if tipo != "urinario" and not SIGNS.has(tipo):
		return ""
	var room := layout.room_at(cell)
	if room.is_empty():
		return ""
	for f in layout.furniture_in(room):
		if f["uid"] == ignore_uid:
			continue
		if SIGNS.has(tipo) and SIGNS.has(f["tipo"]):
			return "Estos baños ya tienen cartel: quítalo antes"
		if tipo == "cartel_mujeres" and f["tipo"] == "urinario":
			return "En los baños de mujeres no van urinarios: quítalos antes"
		if tipo == "urinario" and f["tipo"] == "cartel_mujeres":
			return "En los baños de mujeres solo van cabinas individuales"
	return ""


## Equipo básico de unos baños: en fila contra la pared del fondo (o la de la izquierda, si son
## más altos que anchos), los puestos y luego los lavabos. Los pequeños son individuales; los
## grandes llevan cabinas y, los de hombres, también urinarios. Sin decir para quién son, si ya
## hay unos de un público y faltan los del otro, son para el otro.
static func plan(layout: RestaurantLayout, rect: Rect2i, public: String = "") -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var x0 := rect.position.x
	var y0 := rect.position.y
	var w := rect.size.x
	var h := rect.size.y
	if w == 1:
		# Pasillo estrecho: el inodoro y el lavabo uno tras otro.
		items.append({ "tipo": "inodoro", "celda": Vector2i(x0, y0), "rot": 0 })
		items.append({ "tipo": "lavabo", "celda": Vector2i(x0, y0 + 2), "rot": 0 })
		return items
	var column := h > w
	var length := h if column else w
	var stall_count := clampi(length - 1, 1, 3)
	if public == "":
		var others := layout.rooms_of("aseos").filter(func(r): return r["rect"] != rect and layout.room_ready(r))
		public = missing_public(layout, others) if not others.is_empty() else ""
		public = EVERYONE if public == "" else public
	for i in mini(length, stall_count + 2):
		var tipo := "lavabo"
		if i < stall_count:
			tipo = "inodoro" if stall_count == 1 else "cabina"
			if public == MEN and stall_count > 1 and i > 0:
				tipo = "urinario"
		items.append({ "tipo": tipo, "celda": Vector2i(x0, y0 + i) if column else Vector2i(x0 + i, y0), "rot": 3 if column else 0 })
	for sign in SIGNS:
		if SIGNS[sign] == public:
			# Cuelga en el lado contrario a los puestos, donde suele quedar la puerta.
			items.append({ "tipo": sign, "celda": rect.end - Vector2i.ONE, "rot": 0 })
	return items


## Partidas de antes de las cabinas: donde había varios inodoros sueltos a la vista, cada uno
## pasa a ser una cabina (mismo sitio, misma casilla de delante).
static func enclose_old_toilets(layout: RestaurantLayout) -> void:
	for room in layout.rooms_of("aseos"):
		var toilets := layout.furniture_in(room, "inodoro")
		if toilets.size() >= 2:
			for f in toilets:
				f["tipo"] = "cabina"
