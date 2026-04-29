extends Control

const EVENTS_PATH := "res://data/events.json"
const KNOWLEDGE_PATH := "res://data/knowledge.json"

@onready var state_label: Label = $Panel/Margin/VBox/StateLabel
@onready var round_label: Label = $Panel/Margin/VBox/RoundLabel
@onready var event_title_label: Label = $Panel/Margin/VBox/EventTitleLabel
@onready var event_desc_label: RichTextLabel = $Panel/Margin/VBox/EventDescLabel
@onready var result_label: RichTextLabel = $Panel/Margin/VBox/ResultLabel
@onready var start_button: Button = $Panel/Margin/VBox/ButtonRow/StartButton
@onready var next_button: Button = $Panel/Margin/VBox/ButtonRow/NextButton
@onready var restart_button: Button = $Panel/Margin/VBox/ButtonRow/RestartButton
@onready var choice_buttons: Array[Button] = [
	$Panel/Margin/VBox/ChoicesBox/ChoiceButton1,
	$Panel/Margin/VBox/ChoicesBox/ChoiceButton2,
	$Panel/Margin/VBox/ChoicesBox/ChoiceButton3
]

var rng := RandomNumberGenerator.new()

var config: Dictionary = {}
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


func _ready() -> void:
	rng.randomize()
	load_content()
	wire_signals()
	show_lobby()


func wire_signals() -> void:
	start_button.pressed.connect(start_game)
	next_button.pressed.connect(go_next_round)
	restart_button.pressed.connect(start_game)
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
	normal_events = config.get("normal_events", [])
	boss_event = config.get("boss_event", {})
	target_rounds = int(config.get("target_rounds", 8))
	knowledge_map = knowledge_data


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
	state_label.text = "准备穿越历史金融现场，做出你的第一步决策。"
	round_label.text = "目标：在 %d 回合后安全生存并尽量增值。" % target_rounds
	event_title_label.text = "欢迎来到时空金融指挥中心"
	event_desc_label.text = "[b]玩法说明[/b]\n每回合你将遇到一个市场事件，选择一个策略，系统会立即结算收益与风险。\n\n[b]提示[/b]\n活下来比短期暴赚更重要。"
	result_label.visible = false
	start_button.visible = true
	next_button.visible = false
	restart_button.visible = false
	_set_choices_interactable(false)
	for button in choice_buttons:
		button.text = "请先开始游戏"


func start_game() -> void:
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
	round_label.text = "第 %d / %d 回合" % [current_round, target_rounds]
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
	var risk_penalty := max(0.0, float(risk - 60)) * 0.004
	var practical_return := base_return * (cognition_multiplier + stability_bonus - risk_penalty)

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

	var title := "结算：挑战成功" if is_win else "结算：挑战失败"
	event_title_label.text = title
	event_desc_label.text = reason
	result_label.visible = true
	result_label.text = _build_final_report(is_win, reason)


func _build_final_report(is_win: bool, reason: String) -> String:
	var score := int(cash + float(stability) * 8.0 + float(cognition) * 5.0 - float(risk) * 7.0)
	var lines: Array[String] = []
	lines.append("[b]最终报告[/b]")
	lines.append("结果：%s" % ("胜利" if is_win else "失败"))
	lines.append("原因：%s" % reason)
	lines.append("资金：%.1f" % cash)
	lines.append("风险：%d / 100" % risk)
	lines.append("稳定度：%d / 100" % stability)
	lines.append("认知值：%d / 100" % cognition)
	lines.append("综合评分：%d" % score)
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
	state_label.text = "资金：%.1f | 风险：%d | 稳定：%d | 认知：%d" % [cash, risk, stability, cognition]
