class_name StaffMember
extends RefCounted
## Un empleado del restaurante. Atributos de 0 a 100. Tiene vida propia (docs/IA_PERSONAJES.md,
## fases 4 y 5): necesidades que bajan con el turno, momentos que le alegran o le fastidian,
## rasgos de carácter y, entre todos ellos, la moral. La lógica que lo mueve está en StaffAI
## (tareas), StaffLife (necesidades, descansos, rato libre, relaciones) y Kitchen (cocina).

const ROLE_WAITER := "camarero"
const ROLE_COOK := "cocinero"
## Lo que puede hacer cada empleado, a elección del gestor: id -> [nombre, qué hace].
const ROLES := {
	"cocina": ["Cocina", "Prepara los platos."],
	"sala": ["Sala", "Toma nota, sirve y cobra en las mesas."],
	"barra": ["Barra", "Sirve las copas de la barra y la mantiene limpia."],
	"acomodador": ["Acompañar", "Recibe a los clientes y los lleva a su mesa."],
	"limpieza": ["Limpieza", "Recoge las mesas, friega el suelo, limpia la barra y guarda el pedido."],
	"compras": ["Compras", "Hace el pedido a los proveedores cada día, negocia mejores precios y lo guarda en su sitio."],
}
## Tareas de sala que hace cada rol (los demás roles no las hacen).
const ROLE_TASKS := {
	"cocina": [],
	"sala": ["servir", "cobrar", "pedido", "guardar"],
	"barra": ["barra", "limpiar_barra"],
	"acomodador": ["acomodar"],
	"limpieza": ["recoger_mesa", "fregar", "limpiar_barra", "limpiar_bano", "guardar"],
	"compras": ["guardar"],
}

var id: int
var nombre: String
## "camarero" para todos los de sala, barra, limpieza y acompañamiento; "cocinero" en cocina.
var puesto: String
## Lo que hace: una de las claves de ROLES.
var rol: String
var velocidad: float
var trato: float
var habilidad: float
var salario_dia: float
var mover: Mover
## Dónde espera cuando no tiene nada que hacer.
var home: Vector2i
## Camareros: tarea actual {tipo, grupo, fase, tiempo} o vacía si está libre.
var task: Dictionary = {}
## Cocineros: platos que está preparando [{grupo, receta, tiempo}].
var tickets: Array[Dictionary] = []
## Está hablando con el gestor (los camareros se paran mientras tanto).
var talking := false
## Ánimo de 0 a 100: influye en su rapidez, su trato y la calidad de la cocina. Tiende al
## resultado de sus necesidades y sus momentos (StaffLife), así que lo que le pasa se nota poco
## a poco; lo que hace el gestor (felicitar, meter prisa) se nota también al momento.
var moral := 70.0
## Hasta qué minuto de juego va "apretado" porque el gestor le ha metido prisa.
var rushed_until := -1.0
## Último minuto en que el gestor le felicitó (las felicitaciones seguidas cuentan menos).
var last_praise := -1000.0
## Minuto de juego actual (lo actualiza la simulación) para los efectos con duración.
var now := 0.0
## Necesidades que no cubre el que no tiene vida propia (un StaffMember suelto, en pruebas o
## en la pantalla de contratar): por defecto, bien cubiertas. StaffLife pone las del JSON.
const DEFAULT_NEEDS := { "energia": 95.0, "hambre": 85.0, "sed": 85.0, "vejiga": 90.0, "social": 75.0 }
## Necesidades (energía, hambre, sed, vejiga, social) y momentos que le han pasado.
var needs := Needs.new(DEFAULT_NEEDS)
var moments := Moodlets.new()
## Rasgos de carácter (de rasgos_personal.json): perezoso, perfeccionista...
var traits: Array[Dictionary] = []
## Lo que hace por su cuenta cuando no tiene tarea: cuidarse (descanso, comer, beber, baño)
## o rato libre (servilletas, charlar, móvil...). {tipo, fase, tiempo, celda, ...} o vacío.
var personal: Dictionary = {}
## Próximo minuto en que "piensa" qué hacer (cada 0,5-1 min, escalonado entre todos).
var next_think := 0.0
## Las mejores opciones de su última decisión (para el menú de pruebas): [{id, puntos}].
var last_options: Array = []
## Minutos que lleva de turno hoy (para el "turno muy largo").
var shift_minutes := 0.0
## Gesto que hace ahora (lo dibuja bot.gd) y bocadillo que enseña ("" = ninguno).
var activity := ""
var bubble := ""
## Cocineros: sitio de la cocina donde está trabajando ahora {sitio, celda, actividad}.
var kitchen_step: Dictionary = {}
## Minutos trabajando y andando desde la última vez que se le gastaron las necesidades.
var worked := 0.0
var walked := 0.0
## Lo que su carácter y su cansancio cambian su rapidez (ver refresh_speed).
var _speed_mods := 1.0


func _init(d: Dictionary, staff_id: int, start_cell: Vector2i) -> void:
	id = staff_id
	nombre = d["nombre"]
	rol = d.get("rol", "cocina" if d["puesto"] == ROLE_COOK else "sala")
	puesto = ROLE_COOK if rol == "cocina" else ROLE_WAITER
	velocidad = float(d.get("velocidad", 50))
	trato = float(d.get("trato", 50))
	habilidad = float(d.get("habilidad", 50))
	salario_dia = float(d["salario_dia"])
	home = start_cell
	mover = Mover.new(start_cell, Mover.BASE_SPEED * speed_factor())


func set_rol(new_rol: String) -> void:
	rol = new_rol
	puesto = ROLE_COOK if rol == "cocina" else ROLE_WAITER


func rol_name() -> String:
	return ROLES[rol][0]


## Lo bien que le iría un rol según sus características (0-100).
func aptitude(for_rol: String) -> float:
	match for_rol:
		"cocina":
			return habilidad * 0.6 + velocidad * 0.4
		"sala":
			return trato * 0.6 + velocidad * 0.4
		"barra":
			return trato * 0.5 + velocidad * 0.3 + habilidad * 0.2
		"acomodador":
			return trato * 0.8 + velocidad * 0.2
		"compras":
			return habilidad * 0.5 + trato * 0.4 + velocidad * 0.1
		_:
			return velocidad * 0.8 + habilidad * 0.2


## Multiplicador de rapidez: según su velocidad (0.75 a 1.25), su ánimo, si va con prisa, su
## carácter (y la hora, para madrugadores y trasnochadores) y lo cansado que esté. Lo de su
## carácter y su cansancio cambia despacio: se recalcula una vez por minuto (refresh_speed).
func speed_factor() -> float:
	var rush := 1.15 if now < rushed_until else 1.0
	return lerpf(0.75, 1.25, velocidad / 100.0) * lerpf(0.85, 1.1, moral / 100.0) * rush * _speed_mods


## Recalcula lo que su carácter y su cansancio cambian su rapidez.
func refresh_speed() -> void:
	_speed_mods = trait_speed() * lerpf(0.88, 1.0, clampf(needs.value("energia") / 40.0, 0.0, 1.0))


## Lo que su carácter cambia su rapidez a esta hora.
func trait_speed() -> float:
	var f := 1.0
	var hour := fposmod(now, 1440.0) / 60.0
	for t in traits:
		f *= float(t.get("rapidez", 1.0))
		if t.has("horas"):
			var from := float(t["horas"][0])
			var to := float(t["horas"][1])
			# Las horas pueden pasar de medianoche (19-26 = de 19:00 a 02:00).
			var in_hours := (hour >= from and hour < to) or (hour + 24.0 >= from and hour + 24.0 < to)
			f *= float(t["rapidez_horas"]) if in_hours else float(t["rapidez_resto"])
	return f


## Trato al cliente según su ánimo y su carácter: alguien desanimado atiende peor.
func effective_trato() -> float:
	return clampf((trato + trait_sum("trato")) * lerpf(0.75, 1.1, moral / 100.0), 0.0, 100.0)


## Habilidad en cocina según su ánimo y su carácter.
func effective_skill() -> float:
	return clampf(habilidad + trait_sum("cocina") + (moral - 60.0) * 0.15, 0.0, 100.0)


func has_trait(trait_id: String) -> bool:
	for t in traits:
		if t["id"] == trait_id:
			return true
	return false


## Suma de un efecto aditivo de sus rasgos (trato, cocina...).
func trait_sum(key: String) -> float:
	var total := 0.0
	for t in traits:
		total += float(t.get(key, 0.0))
	return total


## Producto de un efecto multiplicativo de sus rasgos (caidas, social, discusiones...).
func trait_factor(key: String) -> float:
	var f := 1.0
	for t in traits:
		f *= float(t.get(key, 1.0))
	return f


## Lo que le gusta (o no) hacer algo según su carácter: tarea o rato libre (1 = normal).
func liking(kind: String) -> float:
	var f := 1.0
	for t in traits:
		f *= float(t.get("gustos", {}).get(kind, 1.0))
	return f


func trait_ids() -> Array[String]:
	var ids: Array[String] = []
	for t in traits:
		ids.append(t["id"])
	return ids


## Pone sus rasgos a partir de sus ids y del catálogo (los desconocidos se ignoran).
func set_traits(ids: Array, catalog: Dictionary) -> void:
	traits.clear()
	for trait_id in ids:
		if catalog.has(trait_id):
			traits.append(catalog[trait_id])
	refresh_speed()


## Está descansando, comiendo, bebiendo o en el baño (no se le interrumpe por cualquier cosa).
func is_resting() -> bool:
	return personal.get("cuidarse", false)


## ¿Está trabajando de verdad? (tarea de sala o platos al fuego)
func is_working() -> bool:
	return not task.is_empty() or not tickets.is_empty()


func moral_word() -> String:
	if moral >= 80.0:
		return "muy contento"
	if moral >= 60.0:
		return "contento"
	if moral >= 40.0:
		return "regular"
	return "quemado"


## Cuántos platos puede llevar a la vez un cocinero.
func cooking_capacity() -> int:
	return 2 + int(habilidad / 40.0)


func is_busy() -> bool:
	return not task.is_empty() or not tickets.is_empty()


func is_carrying_food() -> bool:
	return (task.get("tipo", "") == "servir" and task.get("fase", "") == "ir_mesa") or task.get("fase", "") == "llevar"


## ¿Lleva en brazos una caja del pedido?
func is_carrying_box() -> bool:
	return task.get("fase", "") == "llevar_caja"


## Qué hace el cocinero según el paso de la receta en que va (Kitchen).
const KITCHEN_STEP_TEXT := {
	"nevera": "cogiendo género de la nevera", "encimera": "cortando en la encimera",
	"fuego": "al fuego", "horno": "con el horno", "plancha": "en la plancha", "pase": "emplatando en el pase",
}


func describe_task() -> String:
	if not personal.is_empty() and task.is_empty() and tickets.is_empty():
		return String(personal.get("texto", "Libre"))
	if puesto == ROLE_COOK:
		if tickets.is_empty():
			return "Libre"
		var where: String = KITCHEN_STEP_TEXT.get(kitchen_step.get("sitio", ""), "")
		return "Cocinando %d plato(s)%s" % [tickets.size(), " · " + where if where != "" else ""]
	match task.get("tipo", ""):
		"pedido": return "Tomando nota"
		"servir": return "Sirviendo platos"
		"cobrar": return "Cobrando"
		"acomodar": return "Acompañando a unos clientes"
		"recoger_mesa": return "Recogiendo una mesa"
		"fregar": return "Fregando el suelo"
		"barra": return "Sirviendo en la barra"
		"limpiar_barra": return "Limpiando la barra"
		"limpiar_bano": return "Limpiando los baños"
		"guardar": return "Guardando el pedido"
	return "Libre"
