extends RefCounted
## Las alternativas del panel trabajan sobre una propuesta. La comprobación
## de los toques reales de cámara está en recorrido_construccion.gd.


static func run(t) -> void:
	await t.process_frame
	var data = t.root.get_node("GameData")
	var sim := RestaurantSim.new(data.sim_data("universitario", "mediano"), 720, 71)
	var build = load("res://scenes/build/build_mode.gd").new()
	t.root.add_child(build)
	var camera := IsoCamera.new()
	build.add_child(camera)
	build.setup(sim, camera)
	build.active = true
	var panel = load("res://ui/build_panel.gd").new()
	t.root.add_child(panel)
	panel.setup(build)
	panel.show_tab("tabiques")
	var lot := sim.snapshot()
	t.check(panel._card_buttons.size() == 9, "El solar ofrece las nueve herramientas de Muros")
	build.choose_room(RoomStamp.OPEN)
	build._set_pending(Vector2i.ZERO, sim.layout.size - Vector2i.ONE)
	t.check(build.pending and build.plan_ok() and build._preview_cells.size() == sim.layout.size.x * sim.layout.size.y,
			"Se puede delimitar la sala de un extremo del solar al otro")
	build.set_partitioned(true)
	t.check(build.plan_ok() and not build._preview_edges.is_empty() and sim.snapshot() == lot,
			"Se puede comparar el edificio sin gastar ni cambiar la selección")
	build.choose_inner("pared")
	t.check(not build.pending and build._preview_edges.is_empty(), "Cambiar de herramienta retira el plano anterior")
	build._set_pending(Vector2i(3, 3), Vector2i(11, 7))
	t.check(build.plan_ok() and build._preview_edges.size() == 4, "Por defecto se proyecta el tramo más largo")
	build.wall_option("bend", 2)
	var first := Vector2i(3, 4)
	t.check(build._preview_edges.size() == 6 and first in build._preview_edges, "Trazado en L empezando en vertical")
	build.wall_option("bend", 1)
	t.check(build._preview_edges.size() == 6 and first not in build._preview_edges, "Trazado alternativo sin redibujar")
	build.wall_option("railing", true)
	t.check(build.wall_draft.rails.size() == 6 and sim.snapshot() == lot, "Cambiar a valla sigue siendo una propuesta")
	sim.finances.money = 0
	build.refresh_budget()
	t.check(not build.plan_ok() and panel._finish.disabled, "Sin dinero se desactiva Aplicar")
	build.accept_plan()
	t.check(sim.layout.walls.is_empty(), "Un plano inválido no se ejecuta")
	sim.free_build = true
	build.refresh_budget()
	t.check(build.plan_ok() and build.message.contains("0 €") and panel._walls_free, "El modo libre actualiza precios y plano")
	build.accept_plan()
	var e := Vector2i(4, 3)
	t.check(sim.layout.walls[e].get("barandilla", false), "La valla propuesta se ve al confirmar")
	build.choose_inner("puerta")
	build.wall_draft.edge = e
	build._set_pending(Vector2i(2, 1), Vector2i(2, 1))
	t.check(build.plan_ok() and sim.layout.walls[e].tipo == "pared", "La apertura se ensaya")
	build.accept_plan()
	build.wall_option("close_door", true)
	build._set_pending(Vector2i(2, 1), Vector2i(2, 1))
	t.check(build.plan_ok() and build.wall_draft.rails.has(e), "La vista previa de tapiar repone la valla")
	build.accept_plan()
	t.check(sim.layout.walls[e].get("barandilla", false), "Cerrar hueco respeta el material anterior")
	build.choose_inner("quitar")
	build.wall_draft.edge = e
	build._set_pending(Vector2i(2, 1), Vector2i(2, 1))
	build.wall_option("whole_line", true)
	t.check(build.plan_ok() and build._preview_edges.size() == 4 and panel._finish.text == "Derribar", "Aviso de derribo por línea")
	build.discard_plan()
	t.check(sim.layout.walls.size() == 6 and not build.pending, "Cancelar conserva todos los tramos")
	sim.free_build = false
	sim.restore(lot)
	_zones(t, build, sim)
	panel.free()
	build.free()


static func _zones(t, build, sim: RestaurantSim) -> void:
	var rect := Rect2i(3, 3, 4, 3)
	var start := rect.position
	var last := rect.end - Vector2i.ONE
	build.choose_room(RoomStamp.OPEN)
	build._set_pending(start, last)
	build.accept_plan()
	var open := sim.snapshot()
	build.choose_inner("rodear")
	build.wall_draft.target = start
	build._set_pending(start, last)
	t.check(build.plan_ok() and build.can_choose_door(), "Cerrar una zona permite elegir el acceso")
	var door: Vector2i = build._preview_door
	build.next_door()
	t.check(door != build._preview_door and open == sim.snapshot(), "El acceso alternativo no modifica la sala")
	build.accept_plan()
	var closed := sim.snapshot()
	t.check(not sim.layout.room_at(start).get("abierta", false), "Cerrar una zona actualiza el uso")
	build.wall_option("open_zone", true)
	build._set_pending(start, last)
	t.check(build.plan_ok() and closed == sim.snapshot(), "Abrir zona calcula la devolución antes de desmontar")
	build.accept_plan()
	t.check(sim.layout.walls.is_empty() and sim.layout.room_at(start).get("abierta", false) and sim.layout.floors == open.floors,
			"Abrir zona deja el pavimento y el registro en su sitio")
	build.undo()
	t.check(sim.snapshot() == closed, "Deshacer recupera la estancia y la misma puerta")
	build.undo()
	build.undo()
	var edges := EdgeGrid.rect_border(rect)
	t.check(sim.build_inner(edges, "pared") == "" and build.WallDraft.enclosed_room(sim.layout, start) == rect,
			"Se detecta un recinto dibujado tramo a tramo")
	sim.demolish_inner([edges[0]])
	t.check(not build.WallDraft.enclosed_room(sim.layout, start).has_area(), "Un perímetro incompleto no inventa una habitación")
	build.choose_inner("patio")
	t.check(not build.wall_draft.partial and not build.wall_draft.convert, "Los muros interiores no se convierten al terminar el patio")
	build.discard_plan()
	sim.build_inner([WallPlan.back_edge(3)], "pared")
	build.choose_inner("patio")
	t.check(build.wall_draft.partial and not build.wall_draft.convert, "El patio respeta por defecto el perímetro iniciado")
	build.wall_option("convert", true)
	t.check(build.wall_draft.rails.has(WallPlan.back_edge(3)), "Convertir también incluye los tramos compatibles que ya estaban")
	build.discard_plan()
	t.check(not sim.layout.walls[WallPlan.back_edge(3)].get("barandilla", false), "Cancelar la conversión conserva el perímetro")
