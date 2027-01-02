extends SceneTree
func _initialize() -> void:
	var E := load("res://scripts/engine_v2.gd")
	var obj = load("res://scripts/rng.gd").new(100000)
	var rng := Callable(obj, "next")
	var s: Dictionary = E.new_state()
	var turns := 0
	while not bool(s.get("game_over", false)) and turns < 400:
		turns += 1
		var phase := str(s.get("phase", "week"))
		match phase:
			"week":
				E.spin_week(s, rng)
				if rng.call() < 0.30:
					var ev: Dictionary = E.roll_event(s, rng)
					if not ev.is_empty():
						E.resolve_event(s, ev, int(float(rng.call()) * 2.0))
			"weekend":
				var gates: Array = E.gate_options(s)
				var avail: Array = []
				for g in gates:
					if bool(g.get("available", false)):
						avail.append(g)
				if avail.is_empty():
					E.apply_gate_general(s)
				else:
					var pk: Dictionary = avail[int(float(rng.call()) * float(avail.size())) % avail.size()]
					var gate := str(pk.get("gate", "general"))
					if gate == "habit":
						var hl: Array = pk.get("habits", [])
						var h: Dictionary = hl[int(float(rng.call()) * float(hl.size())) % maxi(1, hl.size())]
						E.apply_gate_habit(s, str(h.get("sid", "")), "quit" if str(h.get("kind", "")) == "solidify" else "push")
					elif gate == "event":
						s.event_gate_used = true
						var ev2: Dictionary = E.roll_event(s, rng)
						if not ev2.is_empty():
							E.resolve_event(s, ev2, int(float(rng.call()) * 2.0))
					elif gate == "exam_prep":
						E.apply_gate_exam_prep(s)
					else:
						E.apply_gate_general(s)
				E.shop_offer(s, rng)
				E.shop_skip(s)
				if bool(s.get("examWeekend", false)):
					E.exam_weekend_done(s)
				else:
					E.finish_weekend(s)
			"exam":
				if (s.get("exam", {}) as Dictionary).is_empty():
					var ex: Dictionary = E.start_exam(s, rng)
					print("EXAM ", ex.type, " targets=", ex.targets, " boss=", ex.bossId, " snap=", s.get("examTargetBase"))
				var exam: Dictionary = s.get("exam", {})
				if not bool(exam.get("finished", false)):
					for cid0 in (exam.get("hand", []) as Array).duplicate():
						var b: Array = s.get("board", [])
						for i in b.size():
							if str(b[i]) == "":
								E.exam_place_card(s, str(cid0), i)
								break
					var rr: Dictionary = E.exam_spin(s, rng)
					print("  round=", int(exam.round), " acc=", exam.examAcc, " exp=", rr.expBySub)
			"exam_result":
				var okp: bool = bool(s.get("exam", {}).get("passed", false))
				E.exam_next(s)
				print("RESULT passed=", okp, " week=", s.week, " sem=", s.semester_idx)
			_:
				break
	print("end: weeks=", s.counters.weeksPlayed, " retakes=", s.counters.retakes, " gmc=", s.game_over_reason)
	quit(0)
