extends Node
## Mobile budgets are visual-only; overload must never interrupt a spell or capture.
var failures = 0

func expect(ok: bool, what: String):
	if not ok:
		failures += 1
		push_error("FAILED: " + what)

func _ready():
	await get_tree().process_frame
	var fx = BattleEffects.new()
	add_child(fx)
	for quality in [0, 1, 2]:
		fx.quality = quality
		for reduced in [false, true]:
			fx.reduced = reduced
			var accepted = 0
			for i in 100:
				var p = fx.burst(Vector3.ZERO, Color.WHITE, 50)
				if p:
					accepted += 1
					expect(p.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no particle shadow")
					if reduced:
						expect(p.lifetime <= 0.45 and p.initial_velocity_max <= 0.7, "reduced motion dampens particles")
			var limit = BattleEffects.PARTICLE_LIMITS[quality] / (2 if reduced else 1)
			expect(fx.active_particles() <= limit, "active budget")
			expect(fx.emitters.size() <= BattleEffects.EMITTER_LIMITS[quality], "emitter budget")
			expect(accepted > 0 and accepted < 100, "admit and cap effects")
			expect(fx.burst(Vector3.ZERO, Color.WHITE, 50) == null, "overload safely declines emission")
			await fx.bolt(Vector3.ZERO, Vector3(1, 0, 1), Color.WHITE, 0.01)
			fx.clear()
			await get_tree().process_frame
			expect(fx.active_particles() == 0 and fx.get_child_count() == 0, "clear effects and emitters")
			fx.pillar(Vector3.ZERO, Color.WHITE)
			var cue = fx.get_child(0)
			expect((cue.mesh is TorusMesh) == (reduced or quality == 0), "fallback footprint")
			expect(cue.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no cue shadow")
			if reduced:
				expect(fx.burst(Vector3.ZERO, Color.WHITE, 16, {"loop": true}) == null, "reduced motion declines loops")
			else:
				var parent = Node3D.new()
				add_child(parent)
				var loop = fx.burst(Vector3.ZERO, Color.WHITE, 16, {"loop": true})
				expect(loop != null, "ambient particles admitted within budget")
				loop.reparent(parent, false)
				expect(fx.active_particles() >= loop.amount, "reparented emitter remains tracked")
				for i in 100:
					fx.burst(Vector3.ZERO, Color.WHITE, 10, {"loop": true})
				expect(fx.active_particles() <= BattleEffects.PARTICLE_LIMITS[quality] / 2, "reserve active particle budget for impacts")
				expect(fx.emitters.size() <= BattleEffects.EMITTER_LIMITS[quality] / 2, "reserve emitter budget")
				expect(fx.burst(Vector3.ZERO, Color.WHITE, 10) != null, "impact still admitted after loop saturation")
				parent.queue_free()
			fx.clear()
			await get_tree().process_frame
			expect(fx.active_particles() == 0, "cleanup after fallback")
	var actor = PieceActor.new()
	add_child(actor)
	actor.setup(4, 1)
	for quality in [0, 1, 2]:
		fx.quality = quality
		fx.reduced = false
		for i in 4:
			fx.shatter(actor, Vector3.RIGHT)
		expect(fx.chunks.size() > 0 and fx.chunks.size() <= BattleEffects.FRACTURE_LIMITS[quality], "bounded fracture chunks")
		fx.clear()
		await get_tree().process_frame
		fx.reduced = true
		fx.shatter(actor, Vector3.RIGHT)
		expect(fx.chunks.is_empty(), "no flying geometry in reduced motion")
		fx.clear()
		await get_tree().process_frame
	actor.queue_free()
	fx.queue_free()
	print("effects failures: ", failures)
	get_tree().quit(1 if failures else 0)
