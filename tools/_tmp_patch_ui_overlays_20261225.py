# -*- coding: utf-8 -*-
# 给 main_ui.gd 追加选校/选科/结局/报告四个覆盖层（分步安全拼接）
import io

p = "godot/scripts/ui/main_ui.gd"
src = io.open(p, encoding="utf-8").read()

# ---- step 1: _build_static_ui 追加四层 ----
old = "\t_build_stage_band(stage_band)\n\t_build_prologue(prologue)"
new = """\t_build_stage_band(stage_band)
\t_build_prologue(prologue)
\tvar school_layer := _panel("SchoolLayer", Vector2(90, 60), Vector2(1100, 600))
\tschool_layer.visible = false
\tvar track_layer := _panel("TrackLayer", Vector2(90, 60), Vector2(1100, 600))
\ttrack_layer.visible = false
\tvar ending_layer := _panel("EndingLayer", Vector2(0, 0), Vector2(1280, 720))
\tending_layer.visible = false
\tvar result_layer := _panel("ResultLayer", Vector2(90, 60), Vector2(1100, 600))
\tresult_layer.visible = false
\t_build_school(school_layer)
\t_build_track(track_layer)
\t_build_ending(ending_layer)
\t_build_result(result_layer)"""
assert old in src, "step1"
src = src.replace(old, new)

# ---- step 2: 覆盖层构建函数（插在 刷新 区段前） ----
anchor = "# ============ 刷新 ============"
funcs = []
funcs.append("""# ---- 选校页（result + stageAfter=school） ----
func _build_school(layer: Control) -> void:
\tvar card := PanelContainer.new()
\tcard.set_anchors_preset(Control.PRESET_FULL_RECT)
\tvar sb := StyleBoxFlat.new()
\tsb.bg_color = Color("faf6ec")
\tsb.set_corner_radius_all(16)
\tsb.set_border_width_all(3)
\tsb.border_color = Color("25211a")
\tcard.add_theme_stylebox_override("panel", sb)
\tlayer.add_child(card)
\tvar vb := VBoxContainer.new()
\tvb.add_theme_constant_override("separation", 8)
\tcard.add_child(vb)
\t_label(vb, "🏫 升学选校", 22)
\t_label(vb, "按总分与单科门槛报考；校风加成将影响下一学段", 12, Color("857c6d"))
\tvar list := VBoxContainer.new()
\tlist.add_theme_constant_override("separation", 6)
\tvb.add_child(list)
\tlayer.set_meta("list", list)
\tvar confirm_row := HBoxContainer.new()
\tvb.add_child(confirm_row)
\tvar confirm_btn := _button(confirm_row, "确认报考 →", 15, Color("b83730"), Color("fffdf8"))
\tconfirm_btn.disabled = true
\tlayer.set_meta("confirm", confirm_btn)
\tconfirm_btn.pressed.connect(func():
\t\tvar pick = layer.get_meta("pick")
\t\tif pick != null and Game.choose_school(str(pick)):
\t\t\tlayer.visible = false
\t\t\tGame.finalize_stage()
\t\t\tGame.start_next_run()
\t\t\tGame.stage_event.emit("已选定学校，进入下一学段", "item"))

func _school_refresh(layer: Control) -> void:
\tvar list: VBoxContainer = layer.get_meta("list")
\tfor c in list.get_children():
\t\tc.queue_free()
\tvar opts: Array = Game.school_options()
\tlayer.set_meta("pick", null)
\tvar confirm_btn: Button = layer.get_meta("confirm")
\tconfirm_btn.disabled = true
\tconfirm_btn.text = "确认报考 →"
\tfor o in opts:
\t\tvar row := HBoxContainer.new()
\t\tlist.add_child(row)
\t\tvar tag := "✓ 达标" if o.eligible else "✗ 未达"
\t\tvar col := Color("2b9367") if o.eligible else Color("b83730")
\t\tvar info := _label(row, "%s %s %s（需 %s 分 / 总分 %s）· %s" % [
\t\t\tstr(o.icon), str(o.name), tag, str(int(o.need)), str(int(o.total)), str(o.feature)], 13, col)
\t\tinfo.custom_minimum_size = Vector2(880, 0)
\t\tinfo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
\t\tvar btn := _button(row, "报考", 12, Color("223b5e"), Color("f7f2e6"))
\t\tbtn.disabled = not o.eligible
\t\tbtn.pressed.connect(func():
\t\t\tlayer.set_meta("pick", o.id)
\t\t\tconfirm_btn.disabled = false
\t\t\tconfirm_btn.text = "确认报考：%s →" % str(o.name))
""")
funcs.append("""# ---- 选科页（高二 trackChoose） ----
func _build_track(layer: Control) -> void:
\tvar card := PanelContainer.new()
\tcard.set_anchors_preset(Control.PRESET_FULL_RECT)
\tvar sb := StyleBoxFlat.new()
\tsb.bg_color = Color("faf6ec")
\tsb.set_corner_radius_all(16)
\tsb.set_border_width_all(3)
\tsb.border_color = Color("25211a")
\tcard.add_theme_stylebox_override("panel", sb)
\tlayer.add_child(card)
\tvar vb := VBoxContainer.new()
\tvb.add_theme_constant_override("separation", 10)
\tcard.add_child(vb)
\t_label(vb, "🧭 高二选科 · 3+1+2", 22)
\t_label(vb, "物/史二选一（首选）+ 再选两门；影响课表与高考计分；高二内可改 1 次（20 积分）", 12, Color("857c6d"))
\tvar grid := GridContainer.new()
\tgrid.columns = 3
\tgrid.add_theme_constant_override("h_separation", 10)
\tgrid.add_theme_constant_override("v_separation", 10)
\tvb.add_child(grid)
\tvar icons := {"physics": "🧲 物理", "history": "🏛️ 历史", "chemistry": "⚗️ 化学", "politics": "⚖️ 政治", "biology": "🧬 生物", "geography": "🗺️ 地理"}
\tvar sel_store: Array = []
\tlayer.set_meta("sel", sel_store)
\tfor sid in ["physics", "history", "chemistry", "politics", "biology", "geography"]:
\t\tvar btn := _button(grid, str(icons[sid]), 15, Color("e7edf6"), Color("25211a"))
\t\tbtn.toggle_mode = true
\t\tbtn.pressed.connect(func():
\t\t\tif btn.button_pressed:
\t\t\t\tsel_store.append(sid)
\t\t\telse:
\t\t\t\tsel_store.erase(sid)
\t\t\t_refresh_track_btns(layer))
\tlayer.set_meta("grid", grid)
\tvar confirm_btn := _button(vb, "确认选科 →", 15, Color("b83730"), Color("fffdf8"))
\tconfirm_btn.pressed.connect(func():
\t\tvar r: Dictionary = Game.set_track((layer.get_meta("sel") as Array).duplicate())
\t\tif r.ok:
\t\t\tlayer.visible = false
\t\t\tGame.stage_event.emit("选科完成", "item")
\t\telse:
\t\t\tGame.stage_event.emit(str(r.get("error")), "bad"))
\tlayer.set_meta("confirm", confirm_btn)

func _refresh_track_btns(layer: Control) -> void:
\tvar sel: Array = layer.get_meta("sel")
\tvar confirm_btn: Button = layer.get_meta("confirm")
\tvar has_first := false
\tfor s in sel:
\t\tif s == "physics" or s == "history":
\t\t\thas_first = true
\tconfirm_btn.disabled = not (sel.size() == 3 and has_first)
\tconfirm_btn.text = "确认选科 →" if sel.size() == 3 else "已选 %d/3（须含物理或历史）" % sel.size()
""")
funcs.append("""# ---- 结局页 ----
func _build_ending(layer: Control) -> void:
\tvar dim := ColorRect.new()
\tdim.color = Color(0.05, 0.04, 0.03, 0.9)
\tdim.set_anchors_preset(Control.PRESET_FULL_RECT)
\tlayer.add_child(dim)
\tvar card := PanelContainer.new()
\tcard.position = Vector2(190, 50)
\tcard.size = Vector2(900, 620)
\tvar sb := StyleBoxFlat.new()
\tsb.bg_color = Color("faf6ec")
\tsb.set_corner_radius_all(16)
\tsb.set_border_width_all(3)
\tsb.border_color = Color("b9831f")
\tcard.add_theme_stylebox_override("panel", sb)
\tlayer.add_child(card)
\tvar vb := VBoxContainer.new()
\tvb.add_theme_constant_override("separation", 10)
\tcard.add_child(vb)
\tvar icon_title := _label(vb, "", 26, Color("b9831f"))
\tvar body := _label(vb, "", 15)
\tbody.custom_minimum_size = Vector2(840, 230)
\tbody.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
\tvar stats_lbl := _label(vb, "", 13, Color("4b463c"))
\tvar past_lbl := _label(vb, "", 14, Color("223b5e"))
\tpast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
\tvar sys_lbl := _label(vb, "", 13, Color("b83730"))
\tvar hist_lbl := _label(vb, "", 12, Color("857c6d"))
\tvar next_btn := _button(vb, "判官合上卷宗 · 开启下一世 →", 16, Color("b83730"), Color("fffdf8"))
\tnext_btn.pressed.connect(func():
\t\tlayer.visible = false
\t\tGame.start_next_life())
\tlayer.set_meta("icon_title", icon_title)
\tlayer.set_meta("body", body)
\tlayer.set_meta("stats", stats_lbl)
\tlayer.set_meta("past", past_lbl)
\tlayer.set_meta("sys", sys_lbl)
\tlayer.set_meta("hist", hist_lbl)

func _ending_refresh(layer: Control) -> void:
\tvar e: Dictionary = Game.last_ending()
\tif e.is_empty():
\t\treturn
\t(layer.get_meta("icon_title") as Label).text = "%s %s（lifeScore %d）" % [str(e.icon), str(e.name), int(e.lifeScore)]
\t(layer.get_meta("body") as Label).text = str(e.text)
\tvar track_arr: Array = e.track if e.track is Array else []
\t(layer.get_meta("stats") as Label).text = "学力 %d · 习惯 %d · 负面 %d · 大学 %s · 选科 %s" % [int(e.academic), int(e.habitN), int(e.negN), str(e.uniName), "、".join(track_arr)]
\t(layer.get_meta("past") as Label).text = "前世对照：%s" % str(e.past)
\t(layer.get_meta("sys") as Label).text = "督导仪：%s" % str(e.sysLine)
\tvar hist: Array = []
\tvar endings_list: Array = Game.meta.get("endings", [])
\tfor h in endings_list.slice(-6):
\t\thist.append("第%s世 %s(%s分)" % [str(int(h.life)), str(h.name), str(int(h.score))])
\t(layer.get_meta("hist") as Label).text = "历世：" + "；".join(hist)
""")
funcs.append("""# ---- 学段报告页（result 确认） ----
func _build_result(layer: Control) -> void:
\tvar card := PanelContainer.new()
\tcard.set_anchors_preset(Control.PRESET_FULL_RECT)
\tvar sb := StyleBoxFlat.new()
\tsb.bg_color = Color("faf6ec")
\tsb.set_corner_radius_all(16)
\tsb.set_border_width_all(3)
\tsb.border_color = Color("25211a")
\tcard.add_theme_stylebox_override("panel", sb)
\tlayer.add_child(card)
\tvar vb := VBoxContainer.new()
\tvb.add_theme_constant_override("separation", 8)
\tcard.add_child(vb)
\tvar title := _label(vb, "", 22)
\tvar detail := _label(vb, "", 14, Color("4b463c"))
\tdetail.custom_minimum_size = Vector2(1000, 360)
\tdetail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
\tvar after_btn := _button(vb, "继续 →", 16, Color("b83730"), Color("fffdf8"))
\tlayer.set_meta("title", title)
\tlayer.set_meta("detail", detail)
\tlayer.set_meta("after", after_btn)
\tafter_btn.pressed.connect(func():
\t\tlayer.visible = false
\t\tvar after: String = Game.finalize_stage()
\t\tif after == "ending":
\t\t\t_ending_refresh($EndingLayer)
\t\t\t$EndingLayer.visible = true
\t\telif after == "school":
\t\t\t_school_refresh($SchoolLayer)
\t\t\t$SchoolLayer.visible = true
\t\telse:
\t\t\tGame.start_next_run()
\t\tGame.state_changed.emit())

func _result_refresh(layer: Control) -> void:
\tvar s: Dictionary = Game.state
\tvar r: Dictionary = s.get("result") if s.get("result") is Dictionary else {}
\tif r.is_empty():
\t\treturn
\t(layer.get_meta("title") as Label).text = "%s · %s" % [str(r.get("examType", "学段")), str(r.tier.name)]
\tvar lines: Array = []
\tif r.get("scores") is Dictionary:
\t\tvar parts: Array = []
\t\tfor k in r.scores:
\t\t\tparts.append("%s %d" % [BoardCellScript.subject_name(str(k)).substr(0, 1), int(r.scores[k])])
\t\tlines.append("总分 %s / %s（%s）" % [str(r.get("total")), str(int(r.get("full"))), " · ".join(parts)])
\tif r.get("knowledge") is Dictionary:
\t\tvar lv_parts: Array = []
\t\tfor k in r.knowledge:
\t\t\tlv_parts.append("%s%s" % [BoardCellScript.subject_name(str(k)).substr(0, 1), str(r.knowledge[k].key)])
\t\tlines.append("知识等级：" + " ".join(lv_parts))
\tvar habits_n: int = (r.get("habits") as Array).size() if r.get("habits") is Array else 0
\tlines.append("思考 %s · 逻辑 %s · 习惯 %d 项" % [str(r.get("thinking", 0)), str(r.get("logic", 0)), habits_n])
\tvar nt = r.get("nextTier")
\tif nt is Dictionary and nt.get("tier") is Dictionary:
\t\tlines.append("距「%s」：%s" % [str(nt.tier.name), "；".join(nt.gaps)])
\t(layer.get_meta("detail") as Label).text = "\\n".join(lines)
\tvar after_btn: Button = layer.get_meta("after")
\tif str(s.get("stageAfter")) == "school":
\t\tafter_btn.text = "进入选校 →"
\telif str(s.get("stageAfter")) == "ending":
\t\tafter_btn.text = "查看人生结局 →"
\telse:
\t\tafter_btn.text = "系统重启：开启下一学段 →"
""")
addition = "\n".join(funcs) + "\n\n# ============ 刷新 ============"
assert anchor in src, "step2"
src = src.replace(anchor, addition, 1)

# ---- step 3: _refresh 的 result/track 分支路由 ----
old3 = "\telse:\n\t\tprologue.visible = false"
new3 = """\telse:
\t\tprologue.visible = false
\t# result 阶段 → 学段报告页
\tif s.get("phase") == "result":
\t\tif not $ResultLayer.visible and not $SchoolLayer.visible and not $EndingLayer.visible:
\t\t\t_result_refresh($ResultLayer)
\t\t\t$ResultLayer.visible = true
\telse:
\t\t$ResultLayer.visible = false
\t\tif not $SchoolLayer.visible:
\t\t\t$SchoolLayer.visible = false
\t# 高二选科入口
\tvar track_layer := $TrackLayer
\tvar trk_now: Array = s.get("track") if s.get("track") is Array else []
\tif s.get("phase") == "daily" and Game.F.stage_of(s).get("trackChoose") and trk_now.is_empty() and s.get("settled") == false:
\t\tif not track_layer.visible:
\t\t\ttrack_layer.visible = true
\telif trk_now.size() == 3 or not Game.F.stage_of(s).get("trackChoose"):
\t\ttrack_layer.visible = false"""
assert old3 in src, "step3"
src = src.replace(old3, new3)
io.open(p, "w", encoding="utf-8").write(src)
print("patched all")
