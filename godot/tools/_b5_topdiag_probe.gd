extends SceneTree
## 组5 平衡诊断探针(临时,不进验收全集):smart/random 各 N 局走到 gaokao 结局,
## 读终局 state:单科 exp/档位/方法清单/思考逻辑/得分率/排名/burnout——§5.1 顶尖差/§5.2 burnout 旋钮选型供数。
## 用法:Godot --headless --path godot --script res://tools/_b5_topdiag_probe.gd -- [runs]

const ParityScript := preload("res://scripts/parity.gd")
const RngScript := preload("res://scripts/rng.gd")

const TRACK_SMART := ["physics", "chemistry", "biology"]
const TRACK_POOL3 := [
	["physics", "chemistry", "biology"], ["physics", "chemistry", "geography"], ["history", "politics", "geography"],
	["physics", "biology", "politics"], ["history", "geography", "chemistry"],
]


func _or0(v) -> float:
	return v if (v != null and v) else 0.0


func _initialize() -> void:
	var runs := 60
	for arg in OS.get_cmdline_user_args():
		var n := int(arg)
		if n > 0:
			runs = n
	var ConfigLoaderScript := preload("res://scripts/config_loader.gd")
	var cfg := ConfigLoaderScript.new()
	var EngineScript := preload("res://scripts/engine.gd")
	var F = EngineScript.new(cfg.files)
	var par = ParityScript.new(F)
	for pol in ["smart", "random"]:
		var smart: bool = pol == "smart"
		var lvl_math: Array = []
		var lvl_en: Array = []
		var think: Array = []
		var ratio: Array = []
		var top_n := 0
		var meth_ct := {}
		var burnout: Array = []
		var neg_n: Array = []
		var uni_ct := {}
		var end_ct := {}
		var stress_at_end: Array = []
		print("[probe] %s start runs=%d" % [pol, runs])
		for i in range(runs):
			var rng_obj := RngScript.new(5000 + i * 91)
			var rng := Callable(rng_obj, "next")
			var meta: Dictionary = F.default_meta()
			var guard := 0
			var state: Dictionary = {}
			while guard < 30:
				guard += 1
				var cr: Dictionary = F.create_run(meta, rng)
				state = cr.state
				if state.phase == "story":
					F.begin_life(state, rng)
				var g2 := 0
				while g2 < 500:
					g2 += 1
					if state.phase == "result":
						break
					if state.phase == "story":
						F.begin_life(state, rng)
						continue
					var trk: Array = state.get("track") if state.get("track") is Array else []
					if state.phase == "daily" and F.STAGE_CONFIG[state.stageId].get("trackChoose") and trk.is_empty():
						var t: Array = TRACK_SMART if smart else TRACK_POOL3[int(rng.call() * float(TRACK_POOL3.size()))]
						F.set_track(state, t)
					par.settle_step(state, rng, smart)
				var after = state.get("stageAfter")
				if after == "ending":
					break
				if after == "school":
					var opts: Array = []
					for o in F.school_options(state, 0.0):
						if o.eligible:
							opts.append(o)
					if not opts.is_empty():
						var pick_o: Dictionary = opts[0] if smart else opts[int(rng.call() * float(opts.size()))]
						var r: Dictionary = F.choose_school(state, pick_o.id, 0.0)
						if r.ok:
							meta.currentSchool = {"id": pick_o.id, "name": r.school.name, "bonus": r.school.bonus if r.school.get("bonus") is Dictionary else {}}
				var carry: Dictionary = F.end_stage(state)
				meta.statsCarry = carry.statsCarry
				meta.thinking = carry.thinking
				meta.logic = carry.logic
				meta.logics = carry.logics
				meta.prep = carry.prep
				meta.exp = carry.exp
				meta.habits = state.habits.duplicate()
				meta.habitTrack = state.habitTrack.duplicate()
				meta.genericTrack = state.genericTrack.duplicate()
				meta.negativeHabits = state.negativeHabits.duplicate()
				meta.negativeTrack = state.negativeTrack.duplicate()
				meta.counters = state.counters.duplicate()
				meta.eraFlags = (state.get("eraFlags") if state.get("eraFlags") is Array else []).duplicate()
				meta.methods = []
				for m in state.methods:
					meta.methods.append({"id": m.id, "lv": m.lv, "progress": _or0(m.get("progress"))})
				meta.equippedMethods = state.equippedMethods.duplicate()
				meta.bag = {"level": state.bag.level, "placed": []}
				for p in state.bag.placed:
					meta.bag.placed.append({"id": p.id, "x": p.x, "y": p.y, "rot": 1 if p.get("rot") else 0, "prof": _or0(p.get("prof"))})
				var trk2: Array = state.get("track") if state.get("track") is Array else []
				meta.track = trk2.duplicate() if not trk2.is_empty() else null
				var result_x: Dictionary = state.get("result") if state.get("result") is Dictionary else {}
				var tier_rank_x: float = _or0(result_x.get("tier", {}).get("rank")) if result_x.get("tier") is Dictionary else 0.0
				if tier_rank_x == 0.0:
					meta.retainedThisLife = _or0(meta.get("retainedThisLife")) + 1.0
				else:
					var nid = F.next_stage_id(meta.stageId)
					if nid == null:
						break
					meta.stageId = nid
			var e: Dictionary = F.compute_ending(state, meta)
			print("[probe] %s life %d done stage=%s id=%s" % [pol, i, str(state.get("stageId")), str(e.get("id"))])
			var eid := str(e.get("id"))
			end_ct[eid] = int(end_ct.get(eid, 0)) + 1
			uni_ct[str(e.get("uni"))] = int(uni_ct.get(str(e.get("uni")), 0)) + 1
			if str(e.get("uni")) == "u_top":
				top_n += 1
			lvl_math.append(int(F.level_of_exp(state.exp.get("math"))))
			lvl_en.append(int(F.level_of_exp(state.exp.get("english"))))
			think.append(float(e.get("academic")))
			ratio.append(float(e.get("lifeScore")))
			burnout.append(float(_or0(state.get("burnout"))))
			neg_n.append(float((state.get("negativeHabits") as Array).size()))
			stress_at_end.append(float(state.stats.get("stress", 0.0)))
			for m in state.methods:
				var key := "%s:lv%d" % [str(m.id), int(_or0(m.get("lv")))]
				meth_ct[key] = int(meth_ct.get(key, 0)) + 1
		var stat := func(a: Array) -> String:
			if a.is_empty():
				return "-"
			var s := 0.0
			var mx := 0.0
			for x in a:
				s += x
				mx = maxf(mx, x)
			return "avg=%.1f max=%.0f" % [s / a.size(), mx]
		var dist := func(a: Array) -> String:
			var d := {}
			for x in a:
				d[int(x)] = int(d.get(int(x), 0)) + 1
			var ks := d.keys()
			ks.sort()
			var out: Array = []
			for k in ks:
				out.append("%d:%d" % [k, d[k]])
			return " ".join(out)
		print("==== %s runs=%d ====" % [pol, runs])
		print("endings: %s" % str(end_ct))
		print("uni: %s | top=%d" % [str(uni_ct), top_n])
		print("math lvl dist: %s" % dist.call(lvl_math))
		print("english lvl dist: %s" % dist.call(lvl_en))
		print("academic %s | lifeScore %s | burnout %s | negN %s | endStress %s" % [stat.call(think), stat.call(ratio), stat.call(burnout), stat.call(neg_n), stat.call(stress_at_end)])
		var mkeys := meth_ct.keys()
		mkeys.sort()
		print("methods: %s" % str(mkeys))
	quit(0)
