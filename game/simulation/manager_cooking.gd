class_name ManagerCooking
extends RefCounted
## El gestor cocinando: por dónde se mueve y qué está haciendo en cada momento de la receta.
##
## Cuánto tarda cada plato y qué pasa con él lo sigue llevando Kitchen (preparar, al fuego,
## recoger): aquí solo se decide en qué paso va, con los mismos pasos que un cocinero
## (RecipeSteps). Mientras prepara, los primeros; luego, si no tiene otra cosa que hacer, se
## queda pendiente del plato que antes acaba: lo remueve, le da la vuelta, mira el horno...

const KEY := -1

var sim: RestaurantSim


func _init(restaurant: RestaurantSim) -> void:
	sim = restaurant


func update() -> void:
	var m := sim.manager
	var now := _current()
	if now.is_empty():
		m.cooking = {}
		return
	var step := sim.kitchen.step_for(now["plato"], now["receta"], now["hecho"], KEY, sim.manager_cook_cell(), m.cooking)
	if is_same(step, m.cooking):
		# Si le han apartado de su sitio (alguien pedía paso), vuelve.
		if m.mover.arrived() and m.mover.last_cell != step["celda"] and sim.cell_free_for(step["celda"], "m"):
			m.mover.go_to(sim.layout, step["celda"])
		return
	if m.mover.goal != step["celda"]:
		m.mover.go_to(sim.layout, step["celda"])
	m.cooking = step


## Lo que tiene entre manos: {plato, receta, hecho} (vacío si no está cocinando).
func _current() -> Dictionary:
	var m := sim.manager
	if m.task.get("tipo", "") == "cocinar" and m.task.get("fase", "") == "atender":
		var total := maxf(0.01, float(m.task.get("total", 1.0)))
		var prep := clampf(1.0 - float(m.task["tiempo"]) / total, 0.0, 1.0)
		return { "plato": m.task, "receta": m.task.get("receta", ""), "hecho": prep * RestaurantSim.PREP_SHARE }
	if not m.task.is_empty() or m.state != Manager.State.LIBRE or not m.covering in ["cocina", "todo"]:
		return {}
	var next := {}
	for t in m.tickets:
		if not t["listo"] and (next.is_empty() or float(t["tiempo"]) < float(next["tiempo"])):
			next = t
	if next.is_empty():
		return {}
	var total := maxf(0.01, float(next.get("total", next["tiempo"])))
	var done := clampf(1.0 - float(next["tiempo"]) / total, 0.0, 1.0)
	return { "plato": next, "receta": next["receta"], "hecho": RestaurantSim.PREP_SHARE + done * (1.0 - RestaurantSim.PREP_SHARE) }
