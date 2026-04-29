extends Control

const EVENTS_PATH := "res://data/events.json"
const KNOWLEDGE_PATH := "res://data/knowledge.json"
const SAVE_PATH := "user://save_data.json"

@onready var chapter_option: OptionButton = $Panel/Margin/Scroll/VBox/ChapterRow/ChapterOption
@onready var state_label: Label = $Panel/Margin/Scroll/VBox/StateLabel
@onready var round_label: Label = $Panel/Margin/Scroll/VBox/RoundLabel
@onready var best_score_label: Label = $Panel/Margin/Scroll/VBox/BestScoreLabel
@onready var event_title_label: Label = $Panel/Margin/Scroll/VBox/EventTitleLabel
@onready var event_desc_label: RichTextLabel = $Panel/Margin/Scroll/VBox/EventDescLabel
@onready var result_label: RichTextLabel = $Panel/Margin/Scroll/VBox/ResultLabel
@onready var start_button: Button = $Panel/Margin/Scroll/VBox/ButtonRow/StartButton
@onready var next_button: Button = $Panel/Margin/Scroll/VBox/ButtonRow/NextButton
@onready var restart_button: Button = $Panel/Margin/Scroll/VBox/ButtonRow/RestartButton
@onready var choice_buttons: Array[Button] = [
	$Panel/Margin/Scroll/VBox/ChoicesBox/ChoiceButton1,
	$Panel/Margin/Scroll/VBox/ChoicesBox/ChoiceButton2,
	$Panel/Margin/Scroll/VBox/ChoicesBox/ChoiceButton3
]

var rng := RandomNumberGenerator.new()

var config: Dictionary = {}
var chapter_order: Array = []
var chapter_map: Dictionary = {}
var selected_chapter_id := ""
var selected_chapter: Dictionary = {}
var normal_events: Array = []
var boss_event: Dictionary = {}
var knowledge_map: Dictionary = {}

var target_rounds := 8
var current_round := 1
var current_event: Dictionary = {}
var last_event_id := ""

var cash := 1000.0
var risk := 20
var stability := 50
var cognition := 0
var game_over := false
var unlocked_knowledge: Dictionary = {}
var save_data: Dictionary = {
	"tutorial_seen": false,
	"best_scores": {},
	"unlocked_chapters": []
}


func _ready() -> void:
	rng.randomize()
	load_content()
	load_save_data()
	apply_visual_theme()
	wire_signals()
	show_lobby()


func wire_signals() -> void:
	start_button.pressed.connect(start_game)
	next_button.pressed.connect(go_next_round)
	restart_button.pressed.connect(start_game)
	chapter_option.item_selected.connect(_on_chapter_selected)
	for i in choice_buttons.size():
		choice_buttons[i].pressed.connect(_on_choice_pressed.bind(i))


func load_content() -> void:
	var event_data := _load_json_dictionary(EVENTS_PATH)
	if event_data.is_empty():
		push_error("事件数据加载失败，无法启动游戏。")
		return

	var knowledge_data := _load_json_dictionary(KNOWLEDGE_PATH)
	if knowledge_data.is_empty():
		push_error("知识数据加载失败，无法启动游戏。")
		return

	config = event_data
	knowledge_map = knowledge_data
	_prepare_chapter_data()


func _prepare_chapter_data() -> void:
	chapter_order.clear()
	chapter_map.clear()

	var chapters: Array = config.get("chapters", [])
	for chapter in chapters:
		if typeof(chapter) != TYPE_DICTIONARY:
			continue
		var chapter_id := str(chapter.get("id", ""))
		if chapter_id.is_empty():
			continue
		chapter_order.append(chapter_id)
		chapter_map[chapter_id] = chapter

	if chapter_order.is_empty():
		push_error("未找到章节数据，游戏无法启动。")
		return

	chapter_option.clear()
	_rebuild_chapter_options()
	selected_chapter_id = str(chapter_order[0])
	chapter_option.select(0)
	_refresh_chapter_option_lock_state()
	_apply_chapter(selected_chapter_id)


func _rebuild_chapter_options() -> void:
	chapter_option.clear()
	for chapter_id in chapter_order:
		var chapter: Dictionary = chapter_map.get(chapter_id, {})
		var chapter_name := str(chapter.get("title", chapter_id))
		if not _is_chapter_unlocked(chapter_id):
			chapter_name += "（未解锁）"
		chapter_option.add_item(chapter_name)


func _apply_chapter(chapter_id: String) -> void:
	var chapter: Dictionary = chapter_map.get(chapter_id, {})
	if chapter.is_empty():
		return
	selected_chapter = chapter
	selected_chapter_id = chapter_id
	normal_events = chapter.get("normal_events", [])
	boss_event = chapter.get("boss_event", {})
	target_rounds = int(chapter.get("target_rounds", 8))


func _load_json_dictionary(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("文件不存在: " + path)
		return {}

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("无法打开文件: " + path)
		return {}

	var content := file.get_as_text()
	var parsed = JSON.parse_string(content)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("JSON 格式错误: " + path)
		return {}
	return parsed


func show_lobby() -> void:
	current_round = 1
	game_over = false
	chapter_option.disabled = false
	_refresh_chapter_option_lock_state()
	var chapter_title := str(selected_chapter.get("title", "未知章节"))
	var chapter_intro := str(selected_chapter.get("intro", ""))
	state_label.text = "章节：%s | 准备穿越历史金融现场，做出你的第一步决策。" % chapter_title
	round_label.text = "目标：在 %d 回合后安全生存并尽量增值。" % target_rounds
	_update_best_score_label()
	event_title_label.text = "欢迎来到时空金融指挥中心"
	var guide_text := _build_lobby_guide_text(chapter_intro)
	event_desc_label.text = guide_text
	result_label.visible = false
	start_button.visible = true
	next_button.visible = false
	restart_button.visible = false
	_set_choices_interactable(false)
	for button in choice_buttons:
		button.visible = false
		button.text = "请先开始游戏"


func start_game() -> void:
	_apply_chapter(selected_chapter_id)
	cash = 1000.0
	risk = 20
	stability = 50
	cognition = 0
	current_round = 1
	last_event_id = ""
	game_over = false
	unlocked_knowledge.clear()
	result_label.visible = false
	start_button.visible = false
	restart_button.visible = false
	next_button.visible = false
	chapter_option.disabled = true
	if not bool(save_data.get("tutorial_seen", false)):
		save_data["tutorial_seen"] = true
		save_data_to_disk()
	_show_current_event()


func go_next_round() -> void:
	if game_over:
		return
	current_round += 1
	next_button.visible = false
	result_label.visible = false
	_show_current_event()


func _show_current_event() -> void:
	if current_round > target_rounds:
		_finish_game(true, "恭喜通关！你成功穿越了这轮金融风暴。")
		return

	current_event = _pick_event_for_round(current_round)
	_update_state_label()
	round_label.text = "%s | 第 %d / %d 回合" % [selected_chapter.get("title", "未知章节"), current_round, target_rounds]
	event_title_label.text = current_event.get("title", "未知事件")
	event_desc_label.text = current_event.get("description", "暂无描述。")

	var choices: Array = current_event.get("choices", [])
	for i in choice_buttons.size():
		if i < choices.size():
			var choice: Dictionary = choices[i]
			choice_buttons[i].text = "%d) %s" % [i + 1, choice.get("label", "未知选项")]
			choice_buttons[i].visible = true
			choice_buttons[i].disabled = false
		else:
			choice_buttons[i].visible = false

	_set_choices_interactable(true)


func _pick_event_for_round(round_no: int) -> Dictionary:
	if round_no == target_rounds:
		return boss_event
	if normal_events.is_empty():
		return boss_event

	var selected: Dictionary = normal_events[rng.randi_range(0, normal_events.size() - 1)]
	var safety := 0
	while selected.get("id", "") == last_event_id and safety < 5:
		selected = normal_events[rng.randi_range(0, normal_events.size() - 1)]
		safety += 1
	last_event_id = selected.get("id", "")
	return selected


func _on_choice_pressed(choice_index: int) -> void:
	if game_over:
		return
	var choices: Array = current_event.get("choices", [])
	if choice_index >= choices.size():
		return
	var choice: Dictionary = choices[choice_index]
	apply_choice(choice)


func apply_choice(choice: Dictionary) -> void:
	_set_choices_interactable(false)

	var delta_cash := float(choice.get("delta_cash", 0))
	var delta_risk := int(choice.get("delta_risk", 0))
	var delta_stability := int(choice.get("delta_stability", 0))
	var delta_cognition := int(choice.get("delta_cognition", 0))
	var return_rate := float(choice.get("return_rate", 0))

	var base_return := cash * return_rate
	var cognition_multiplier := 1.0 + float(cognition) * 0.0025
	var stability_bonus := (float(stability) - 50.0) * 0.002
	var risk_penalty: float = maxf(0.0, float(risk - 60)) * 0.004
	var practical_return: float = base_return * (cognition_multiplier + stability_bonus - risk_penalty)

	cash += practical_return + delta_cash
	risk = clamp(risk + delta_risk, 0, 100)
	stability = clamp(stability + delta_stability, 0, 100)
	cognition = clamp(cognition + delta_cognition, 0, 100)

	var reason := str(choice.get("reason", "你做出了一个重要决策。"))
	var event_knowledge_id := str(current_event.get("knowledge_id", ""))
	var knowledge_text := _build_knowledge_text(event_knowledge_id)

	var report := "[b]本回合结算[/b]\n"
	report += "现金变动：%.1f（策略收益 %.1f + 操作影响 %.1f）\n" % [practical_return + delta_cash, practical_return, delta_cash]
	report += "风险变动：%+d，稳定度：%+d，认知值：%+d\n" % [delta_risk, delta_stability, delta_cognition]
	report += "解释：%s\n\n" % reason
	report += knowledge_text

	result_label.text = report
	result_label.visible = true
	_update_state_label()

	if cash <= 0.0:
		_finish_game(false, "资金归零，任务失败。先活下来，再谈收益。")
		return
	if risk >= 100:
		_finish_game(false, "风险爆表，触发连锁崩盘。风控比冲动更重要。")
		return
	if current_round >= target_rounds:
		_finish_game(true, "你扛过了最终危机，成功完成本轮穿越。")
		return

	next_button.visible = true


func _build_knowledge_text(knowledge_id: String) -> String:
	if knowledge_id.is_empty() or not knowledge_map.has(knowledge_id):
		return "[b]知识卡[/b]\n本回合暂无知识卡。"

	var item: Dictionary = knowledge_map[knowledge_id]
	unlocked_knowledge[knowledge_id] = true
	return "[b]知识卡已解锁：%s[/b]\n这是什么：%s\n为什么重要：%s\n历史事件：%s" % [
		item.get("title", "未知知识"),
		item.get("what", ""),
		item.get("why", ""),
		item.get("history", "")
	]


func _finish_game(is_win: bool, reason: String) -> void:
	game_over = true
	_set_choices_interactable(false)
	next_button.visible = false
	restart_button.visible = true
	start_button.visible = false
	chapter_option.disabled = false

	var title := "结算：挑战成功" if is_win else "结算：挑战失败"
	event_title_label.text = title
	event_desc_label.text = reason
	result_label.visible = true
	var score := _compute_score()
	var record_result := _record_best_score(score)
	var unlock_result := _unlock_next_chapter_if_needed(is_win)
	if bool(unlock_result.get("unlocked", false)):
		_rebuild_chapter_options()
		_refresh_chapter_option_lock_state()
	result_label.text = _build_final_report(is_win, reason, score, record_result, unlock_result)
	_update_best_score_label()


func _build_final_report(is_win: bool, reason: String, score: int, record_result: Dictionary, unlock_result: Dictionary) -> String:
	var lines: Array[String] = []
	lines.append("[b]最终报告[/b]")
	lines.append("章节：%s" % selected_chapter.get("title", "未知章节"))
	lines.append("结果：%s" % ("胜利" if is_win else "失败"))
	lines.append("原因：%s" % reason)
	lines.append("资金：%.1f" % cash)
	lines.append("风险：%d / 100" % risk)
	lines.append("稳定度：%d / 100" % stability)
	lines.append("认知值：%d / 100" % cognition)
	lines.append("综合评分：%d" % score)
	if bool(record_result.get("is_new_record", false)):
		lines.append("[color=green]新纪录！你刷新了该章节历史最高分。[/color]")
	else:
		lines.append("章节历史最高分：%d" % int(record_result.get("best_score", score)))
	if bool(unlock_result.get("unlocked", false)):
		lines.append("[color=green]新章节已解锁：%s[/color]" % str(unlock_result.get("chapter_title", "")))
	lines.append("")
	lines.append("[b]你解锁的知识卡[/b]")
	if unlocked_knowledge.is_empty():
		lines.append("- 暂无")
	else:
		for id in unlocked_knowledge.keys():
			var entry: Dictionary = knowledge_map.get(id, {})
			lines.append("- %s：%s" % [entry.get("title", id), entry.get("history", "无历史说明")])
	return "\n".join(lines)


func _set_choices_interactable(enabled: bool) -> void:
	for button in choice_buttons:
		button.disabled = not enabled


func _update_state_label() -> void:
	state_label.text = "章节：%s | 资金：%.1f | 风险：%d | 稳定：%d | 认知：%d" % [selected_chapter.get("title", "未知章节"), cash, risk, stability, cognition]


func _on_chapter_selected(index: int) -> void:
	if index < 0 or index >= chapter_order.size():
		return
	var chapter_id := str(chapter_order[index])
	if not _is_chapter_unlocked(chapter_id):
		event_title_label.text = "章节尚未解锁"
		event_desc_label.text = "先在已解锁章节中取得胜利，即可解锁新章节。"
		chapter_option.select(chapter_order.find(selected_chapter_id))
		return
	selected_chapter_id = chapter_id
	if not chapter_option.disabled:
		_apply_chapter(selected_chapter_id)
		show_lobby()


func _build_lobby_guide_text(chapter_intro: String) -> String:
	var base := "[b]章节背景[/b]\n%s\n\n[b]玩法说明[/b]\n每回合你将遇到一个市场事件，选择一个策略，系统会立即结算收益与风险。\n\n[b]提示[/b]\n活下来比短期暴赚更重要。" % chapter_intro
	if not bool(save_data.get("tutorial_seen", false)):
		base += "\n\n[color=yellow][b]新手三步[/b][/color]\n1) 先选看得懂的稳健选项。\n2) 风险值超过 70 时优先降风险。\n3) 认知值越高，后续决策收益会更稳。"
	return base


func _compute_score() -> int:
	return int(cash + float(stability) * 8.0 + float(cognition) * 5.0 - float(risk) * 7.0)


func _update_best_score_label() -> void:
	var best_scores: Dictionary = save_data.get("best_scores", {})
	var score := int(best_scores.get(selected_chapter_id, -1))
	if score < 0:
		best_score_label.text = "章节最佳成绩：尚未记录"
	else:
		best_score_label.text = "章节最佳成绩：%d" % score


func _record_best_score(score: int) -> Dictionary:
	var best_scores: Dictionary = save_data.get("best_scores", {})
	var previous_best := int(best_scores.get(selected_chapter_id, -1))
	var is_new_record := score > previous_best
	if is_new_record:
		best_scores[selected_chapter_id] = score
		save_data["best_scores"] = best_scores
		save_data_to_disk()
		return {"is_new_record": true, "best_score": score}
	return {"is_new_record": false, "best_score": previous_best}


func load_save_data() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
		if file != null:
			var parsed = JSON.parse_string(file.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY:
				save_data = parsed
				if not save_data.has("best_scores"):
					save_data["best_scores"] = {}
				if not save_data.has("tutorial_seen"):
					save_data["tutorial_seen"] = false
				if not save_data.has("unlocked_chapters"):
					save_data["unlocked_chapters"] = []
	_ensure_initial_unlocks()
	_rebuild_chapter_options()
	_refresh_chapter_option_lock_state()
	_select_first_unlocked_chapter()


func save_data_to_disk() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(save_data))


func apply_visual_theme() -> void:
	# Main card
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("141a2a")
	panel_style.corner_radius_top_left = 14
	panel_style.corner_radius_top_right = 14
	panel_style.corner_radius_bottom_left = 14
	panel_style.corner_radius_bottom_right = 14
	panel_style.border_width_left = 2
	panel_style.border_width_top = 2
	panel_style.border_width_right = 2
	panel_style.border_width_bottom = 2
	panel_style.border_color = Color("3a4c7a")
	$Panel.add_theme_stylebox_override("panel", panel_style)

	# Text colors
	$Panel/Margin/Scroll/VBox/TitleLabel.add_theme_color_override("font_color", Color("f7fbff"))
	$Panel/Margin/Scroll/VBox/SubtitleLabel.add_theme_color_override("font_color", Color("8ad0ff"))
	state_label.add_theme_color_override("font_color", Color("d4dcf5"))
	round_label.add_theme_color_override("font_color", Color("d4dcf5"))
	best_score_label.add_theme_color_override("font_color", Color("ffd166"))
	event_title_label.add_theme_color_override("font_color", Color("ffffff"))

	# Rich text blocks
	var info_style := StyleBoxFlat.new()
	info_style.bg_color = Color("1b2238")
	info_style.corner_radius_top_left = 8
	info_style.corner_radius_top_right = 8
	info_style.corner_radius_bottom_left = 8
	info_style.corner_radius_bottom_right = 8
	info_style.content_margin_left = 10
	info_style.content_margin_top = 8
	info_style.content_margin_right = 10
	info_style.content_margin_bottom = 8
	event_desc_label.add_theme_stylebox_override("normal", info_style)
	result_label.add_theme_stylebox_override("normal", info_style)

	# Buttons
	var normal_btn := StyleBoxFlat.new()
	normal_btn.bg_color = Color("3554d1")
	normal_btn.corner_radius_top_left = 10
	normal_btn.corner_radius_top_right = 10
	normal_btn.corner_radius_bottom_left = 10
	normal_btn.corner_radius_bottom_right = 10

	var hover_btn := StyleBoxFlat.new()
	hover_btn.bg_color = Color("4c6ef5")
	hover_btn.corner_radius_top_left = 10
	hover_btn.corner_radius_top_right = 10
	hover_btn.corner_radius_bottom_left = 10
	hover_btn.corner_radius_bottom_right = 10

	var disabled_btn := StyleBoxFlat.new()
	disabled_btn.bg_color = Color("3a4056")
	disabled_btn.corner_radius_top_left = 10
	disabled_btn.corner_radius_top_right = 10
	disabled_btn.corner_radius_bottom_left = 10
	disabled_btn.corner_radius_bottom_right = 10

	var action_buttons: Array[Button] = choice_buttons.duplicate()
	action_buttons.append(start_button)
	action_buttons.append(next_button)
	action_buttons.append(restart_button)

	for btn in action_buttons:
		btn.custom_minimum_size = Vector2(260, 44)
		btn.add_theme_stylebox_override("normal", normal_btn)
		btn.add_theme_stylebox_override("hover", hover_btn)
		btn.add_theme_stylebox_override("pressed", hover_btn)
		btn.add_theme_stylebox_override("disabled", disabled_btn)
		btn.add_theme_color_override("font_color", Color("ffffff"))
		btn.add_theme_font_size_override("font_size", 18)

	# Option button
	chapter_option.custom_minimum_size = Vector2(0, 42)
	chapter_option.add_theme_stylebox_override("normal", info_style)
	chapter_option.add_theme_stylebox_override("hover", info_style)
	chapter_option.add_theme_stylebox_override("pressed", info_style)
	chapter_option.add_theme_color_override("font_color", Color("f3f7ff"))


func _ensure_initial_unlocks() -> void:
	if chapter_order.is_empty():
		return
	var unlocked: Array = save_data.get("unlocked_chapters", [])
	var first_chapter_id := str(chapter_order[0])
	if unlocked.is_empty() or not unlocked.has(first_chapter_id):
		unlocked.append(first_chapter_id)
		save_data["unlocked_chapters"] = unlocked
		save_data_to_disk()


func _is_chapter_unlocked(chapter_id: String) -> bool:
	var unlocked: Array = save_data.get("unlocked_chapters", [])
	return unlocked.has(chapter_id)


func _refresh_chapter_option_lock_state() -> void:
	for i in chapter_order.size():
		var chapter_id := str(chapter_order[i])
		chapter_option.set_item_disabled(i, not _is_chapter_unlocked(chapter_id))


func _unlock_next_chapter_if_needed(is_win: bool) -> Dictionary:
	if not is_win:
		return {"unlocked": false}
	var current_index := chapter_order.find(selected_chapter_id)
	if current_index < 0:
		return {"unlocked": false}
	var next_index := current_index + 1
	if next_index >= chapter_order.size():
		return {"unlocked": false}
	var next_chapter_id := str(chapter_order[next_index])
	if _is_chapter_unlocked(next_chapter_id):
		return {"unlocked": false}
	var unlocked: Array = save_data.get("unlocked_chapters", [])
	unlocked.append(next_chapter_id)
	save_data["unlocked_chapters"] = unlocked
	save_data_to_disk()
	var chapter_info: Dictionary = chapter_map.get(next_chapter_id, {})
	return {
		"unlocked": true,
		"chapter_title": str(chapter_info.get("title", next_chapter_id))
	}


func _select_first_unlocked_chapter() -> void:
	for i in chapter_order.size():
		var chapter_id := str(chapter_order[i])
		if _is_chapter_unlocked(chapter_id):
			selected_chapter_id = chapter_id
			chapter_option.select(i)
			_apply_chapter(chapter_id)
			return
