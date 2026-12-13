extends Node3D

const MATCH_NAMES := {
	1: {"label": "Match 1 of 3 · Novice", "opponent": "Novice", "difficulty": "novice"},
	2: {"label": "Match 2 of 3 · Intermediate", "opponent": "Intermediate", "difficulty": "intermediate"},
	3: {"label": "Match 3 of 3 · Master", "opponent": "Master", "difficulty": "master"},
}

var board_3d: Board3D
var ui: GameUI
var audio: AudioManager

var save_data: Dictionary = {}
var active_match = null
var match_history: Array = []

var screen := "title" # "title" | "playing" | "gameover"
var mode := "campaign" # "tutorial" | "campaign"
var board: Dictionary = {}
var turn: int = BackgammonRules.PLAYER_HUMAN
var phase := "await_roll" # "await_roll" | "rolling" | "await_move" | "ai_thinking" | "lesson_done" | "match_over"
var dice: Array[int] = []
var remaining_dice: Array[int] = []
var selected_point: int = -999
var legal_moves: Array[Dictionary] = []
var active_hint: Dictionary = {}
var undo_stack: Array[Dictionary] = []

var campaign_match := 1
var turn_count := 1
var lessons: Array[Dictionary] = []
var tutorial_index := 0
var banner_text := ""

var _modal_primary_cb: Callable = Callable()
var _modal_secondary_cb: Callable = Callable()
var _ai_queue: Array = []
var _ai_timer := 0.0
var _phase_timer := 0.0
var _pending_cb: Callable = Callable()


func _ready() -> void:
	randomize()

	audio = AudioManager.new()
	add_child(audio)

	board_3d = Board3D.new()
	add_child(board_3d)
	board_3d.board_clicked.connect(_handle_board_click)

	ui = GameUI.new()
	add_child(ui)
	_connect_ui_signals()

	lessons = BackgammonTutorial.build_lessons()
	save_data = SaveManager.load_save()
	active_match = SaveManager.load_active_match()
	match_history = SaveManager.load_history()

	audio.set_muted(bool(save_data.get("muted", false)))
	audio.set_music_muted(bool(save_data.get("music_muted", false)))
	board_3d.set_assist_indicators(bool(save_data.get("assist_indicators", true)))

	board = BackgammonRules.create_standard_board()
	board_3d.sync_board(board, false)
	board_3d.set_title_mode(true)
	ui.show_title(save_data, active_match, match_history)


func _connect_ui_signals() -> void:
	ui.start_tutorial_requested.connect(start_tutorial)
	ui.start_campaign_requested.connect(start_campaign)
	ui.continue_campaign_requested.connect(continue_campaign)
	ui.open_history_requested.connect(_open_match_history)
	ui.clear_history_requested.connect(_clear_match_history)
	ui.reset_progress_requested.connect(_reset_all_progress)
	ui.back_to_menu_requested.connect(return_to_title)
	ui.roll_dice_requested.connect(trigger_player_roll)
	ui.undo_requested.connect(undo_move)
	ui.hint_requested.connect(show_hint)
	ui.toggle_assist_requested.connect(_toggle_assist_indicators)
	ui.toggle_mute_requested.connect(_toggle_mute)
	ui.toggle_music_mute_requested.connect(_toggle_music_mute)
	ui.modal_primary_requested.connect(func():
		if _modal_primary_cb.is_valid():
			_modal_primary_cb.call()
	)
	ui.modal_secondary_requested.connect(func():
		if _modal_secondary_cb.is_valid():
			_modal_secondary_cb.call()
	)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if screen == "playing" or screen == "gameover":
			return_to_title()
		else:
			ui.hide_modal()
		return
	if screen != "playing":
		return
	if event.is_action_pressed("roll_dice") and phase == "await_roll" and turn == BackgammonRules.PLAYER_HUMAN:
		trigger_player_roll()
	elif event.is_action_pressed("hint"):
		show_hint()
	elif event.is_action_pressed("undo"):
		undo_move()


func _process(delta: float) -> void:
	if _phase_timer > 0.0:
		_phase_timer -= delta
		if _phase_timer <= 0.0 and _pending_cb.is_valid():
			var cb := _pending_cb
			_pending_cb = Callable()
			cb.call()

	if phase == "ai_thinking" and not _ai_queue.is_empty():
		_ai_timer -= delta
		if _ai_timer <= 0.0:
			var move: Dictionary = _ai_queue.pop_front()
			_execute_ai_move(move)
			_ai_timer = 0.65

	if screen == "playing" and board_3d.is_home_board_highlight_visible():
		ui.update_home_board_badge(true, board_3d.get_home_board_badge_screen_pos())
	else:
		ui.update_home_board_badge(false, Vector2(-9999, -9999))


func _schedule(delay: float, cb: Callable) -> void:
	_phase_timer = delay
	_pending_cb = cb


func return_to_title() -> void:
	audio.play_sfx("click")
	_pending_cb = Callable()
	_phase_timer = 0.0
	_ai_queue.clear()
	screen = "title"
	board_3d.set_title_mode(true)
	board_3d.set_home_board_highlight(false)
	board_3d.set_movement_path_visible(false)
	board_3d.set_dice_roll_ready(false)
	board_3d.update_highlights(-999, [])
	ui.hide_turn_toast()
	ui.hide_modal()
	ui.show_title(save_data, active_match, match_history)


func start_tutorial() -> void:
	audio.play_sfx("click")
	mode = "tutorial"
	screen = "playing"
	tutorial_index = 0
	board_3d.set_title_mode(false)
	ui.hide_turn_toast()
	ui.show_hud()
	_load_tutorial_lesson(0)


func _load_tutorial_lesson(idx: int) -> void:
	tutorial_index = clampi(idx, 0, lessons.size() - 1)
	var lesson: Dictionary = lessons[tutorial_index]
	board = BackgammonRules.clone_board(lesson["initial_board"])
	turn = BackgammonRules.PLAYER_HUMAN
	selected_point = -999
	active_hint = {}
	undo_stack.clear()
	board_3d.set_home_board_highlight(bool(lesson.get("show_home_board_highlight", false)))
	board_3d.set_movement_path_visible(bool(lesson.get("show_movement_path", false)))
	board_3d.sync_board(board, false)

	var fd: Array = lesson["fixed_dice"]
	dice = [int(fd[0]), int(fd[1])]

	if bool(lesson["needs_roll"]):
		phase = "await_roll"
		remaining_dice = []
		legal_moves = []
		board_3d.set_dice_roll_ready(true)
		banner_text = String(lesson["instruction"])
	else:
		phase = "await_move"
		remaining_dice = BackgammonRules.expand_dice(dice[0], dice[1])
		board_3d.set_dice_values(dice[0], dice[1], false)
		board_3d.set_dice_roll_ready(false)
		legal_moves = BackgammonRules.get_legal_first_moves(board, turn, remaining_dice)
		banner_text = String(lesson["instruction"])
		if int(board["bar_player"]) > 0:
			selected_point = BackgammonRules.PLAYER_BAR

	_refresh_all()

	_modal_primary_cb = func():
		audio.play_sfx("click")
		ui.hide_modal()
	_modal_secondary_cb = Callable()
	ui.show_modal(
		String(lesson["step_label"]),
		String(lesson["title"]),
		String(lesson["intro_summary"]),
		"Start Lesson",
		"",
		String(lesson.get("illustration", ""))
	)


func start_campaign(match_num: int) -> void:
	audio.play_sfx("click")
	mode = "campaign"
	screen = "playing"
	campaign_match = clampi(match_num, 1, 3)
	board = BackgammonRules.create_standard_board()
	turn = BackgammonRules.PLAYER_HUMAN
	phase = "await_roll"
	dice = []
	remaining_dice = []
	selected_point = -999
	legal_moves = []
	active_hint = {}
	undo_stack.clear()
	turn_count = 1
	_ai_queue.clear()

	board_3d.set_title_mode(false)
	board_3d.set_home_board_highlight(false)
	board_3d.set_movement_path_visible(false)
	board_3d.sync_board(board, false)
	board_3d.set_dice_roll_ready(true)
	banner_text = "Your turn — click Roll Dice (or Space) to start!"
	ui.hide_turn_toast()
	ui.hide_modal()
	ui.show_hud()
	_persist_active_match()
	_refresh_all()
	ui.show_turn_toast("YOUR TURN", "Your Turn", "Click Roll Dice to begin the match", "info", 1250)


func continue_campaign() -> void:
	if active_match == null:
		start_campaign(1)
		return
	audio.play_sfx("click")
	mode = "campaign"
	screen = "playing"
	campaign_match = int(active_match.get("campaign_match", 1))
	board = BackgammonRules.clone_board(active_match["board"])
	turn = int(active_match.get("turn", BackgammonRules.PLAYER_HUMAN))
	phase = String(active_match.get("phase", "await_roll"))
	dice.clear()
	for d in active_match.get("dice", []):
		dice.append(int(d))
	remaining_dice.clear()
	for d in active_match.get("remaining_dice", []):
		remaining_dice.append(int(d))
	turn_count = int(active_match.get("turn_count", 1))
	selected_point = -999
	active_hint = {}
	undo_stack.clear()

	board_3d.set_title_mode(false)
	board_3d.set_home_board_highlight(false)
	board_3d.set_movement_path_visible(false)
	board_3d.sync_board(board, false)
	if dice.size() >= 2:
		board_3d.set_dice_values(dice[0], dice[1], false)
	ui.hide_modal()
	ui.show_hud()

	if turn == BackgammonRules.PLAYER_HUMAN and phase == "await_move":
		if remaining_dice.is_empty():
			phase = "ai_thinking"
			legal_moves = []
			banner_text = "Welcome back! Turn passes to Navy."
			board_3d.set_dice_roll_ready(false)
			ui.show_turn_toast("MATCH RESUMED", String(MATCH_NAMES[campaign_match]["label"]), "Turn passes to Navy", "info", 1300)
			_schedule(0.65, _start_ai_turn)
		else:
			legal_moves = BackgammonRules.get_legal_first_moves(board, turn, remaining_dice)
			if legal_moves.is_empty():
				phase = "ai_thinking"
				banner_text = "Welcome back! No legal moves left — passing turn to Navy."
				board_3d.set_dice_roll_ready(false)
				ui.show_turn_toast("MATCH RESUMED", String(MATCH_NAMES[campaign_match]["label"]), "Turn passes to Navy", "info", 1300)
				_schedule(0.75, _start_ai_turn)
			else:
				banner_text = "Welcome back! Finish your remaining moves."
				board_3d.set_dice_roll_ready(false)
				ui.show_turn_toast("MATCH RESUMED", String(MATCH_NAMES[campaign_match]["label"]), "Turn %d · Your move" % turn_count, "info", 1350)
	elif turn == BackgammonRules.PLAYER_HUMAN:
		phase = "await_roll"
		legal_moves = []
		banner_text = "Welcome back! Click Roll Dice to take your turn."
		board_3d.set_dice_roll_ready(true)
		ui.show_turn_toast("MATCH RESUMED", String(MATCH_NAMES[campaign_match]["label"]), "Turn %d · Your turn to roll" % turn_count, "info", 1350)
	else:
		ui.show_turn_toast("MATCH RESUMED", String(MATCH_NAMES[campaign_match]["label"]), "Navy is taking its turn...", "info", 1200)
		_start_ai_turn()
	_refresh_all()


func trigger_player_roll() -> void:
	if screen != "playing" or phase != "await_roll" or turn != BackgammonRules.PLAYER_HUMAN:
		return
	audio.play_sfx("dice")
	phase = "rolling"
	board_3d.set_dice_roll_ready(false)
	active_hint = {}

	if mode == "tutorial":
		var fd: Array = lessons[tutorial_index]["fixed_dice"]
		dice = [int(fd[0]), int(fd[1])]
	else:
		dice = BackgammonRules.roll_two_dice()

	remaining_dice = BackgammonRules.expand_dice(dice[0], dice[1])
	board_3d.set_dice_values(dice[0], dice[1], true)
	banner_text = "Rolling %d and %d%s..." % [dice[0], dice[1], " (DOUBLES — 4 moves!)" if dice[0] == dice[1] else ""]
	_refresh_all()

	_schedule(0.62, func():
		legal_moves = BackgammonRules.get_legal_first_moves(board, turn, remaining_dice)
		if legal_moves.is_empty():
			var from_bar := int(board["bar_player"]) > 0
			banner_text = "No legal moves with [%d, %d] — passing turn to Navy." % [dice[0], dice[1]]
			ui.show_turn_toast(
				"TURN SKIPPED",
				"Bar Re-Entry Blocked" if from_bar else "No Legal Moves",
				("Navy blocks your roll (%d & %d) — Turn passes to Navy" if from_bar else "No open points match %d & %d — Turn passes to Navy") % [dice[0], dice[1]],
				"skip",
				2000
			)
			phase = "rolling"
			_refresh_all()
			_schedule(1.1, _start_ai_turn)
			return
		phase = "await_move"
		if dice[0] == dice[1]:
			ui.show_turn_toast(
				"DOUBLES!",
				"Double %ds — 4 Moves!" % dice[0],
				"You rolled matching %ds and get 4 moves this turn" % dice[0],
				"doubles",
				1700
			)
		if int(board["bar_player"]) > 0:
			selected_point = BackgammonRules.PLAYER_BAR
			banner_text = "You have a checker on the **Bar** — click a **blue highlighted point** in top-right to re-enter."
		else:
			banner_text = "Select a **Coral checker**, then click a **highlighted point**."
		_persist_active_match()
		_refresh_all()
	)


func _handle_board_click(hit_type: String, point: int) -> void:
	if screen != "playing":
		return
	if hit_type == "dice" and phase == "await_roll" and turn == BackgammonRules.PLAYER_HUMAN:
		trigger_player_roll()
		return
	if phase != "await_move" or turn != BackgammonRules.PLAYER_HUMAN:
		return

	if hit_type == "bearoff" and selected_point >= 0:
		for m in legal_moves:
			if int(m["from"]) == selected_point and bool(m["is_bear_off"]):
				_execute_player_move(m)
				return

	if hit_type == "bar":
		for m in legal_moves:
			if int(m["from"]) == BackgammonRules.PLAYER_BAR:
				selected_point = BackgammonRules.PLAYER_BAR
				audio.play_sfx("click")
				_refresh_all()
				return

	if hit_type == "point":
		# Destination move for currently selected checker
		if selected_point >= 0:
			for m in legal_moves:
				if int(m["from"]) == selected_point and int(m["to"]) == point and not bool(m["is_bear_off"]):
					_execute_player_move(m)
					return

		# Select a new source point
		for m in legal_moves:
			if int(m["from"]) == point:
				selected_point = point
				audio.play_sfx("click")
				_refresh_all()
				return


func _execute_player_move(move: Dictionary) -> void:
	undo_stack.append({
		"board": BackgammonRules.clone_board(board),
		"remaining_dice": remaining_dice.duplicate(),
	})

	board = BackgammonRules.apply_move(board, BackgammonRules.PLAYER_HUMAN, move)
	var die_used := int(move["die"])
	var idx := remaining_dice.find(die_used)
	if idx >= 0:
		remaining_dice.remove_at(idx)

	selected_point = -999
	active_hint = {}
	board_3d.sync_board(board, true)

	if bool(move["is_bear_off"]):
		audio.play_sfx("bearoff")
	elif bool(move["is_hit"]):
		audio.play_sfx("hit")
		ui.show_turn_toast(
			"CHECKER HIT",
			"Sent to the Bar!",
			"Navy hit your lone checker — re-enter from the top-right on your turn",
			"bar",
			1800
		)
	else:
		audio.play_sfx("move")

	if mode == "tutorial":
		_check_tutorial_progress()
		return

	var winner := BackgammonRules.get_winner(board)
	if winner != 0:
		_finish_match(winner)
		return

	if remaining_dice.is_empty():
		turn = BackgammonRules.PLAYER_AI
		phase = "ai_thinking"
		_persist_active_match()
		_schedule(0.45, _start_ai_turn)
	else:
		legal_moves = BackgammonRules.get_legal_first_moves(board, turn, remaining_dice)
		if legal_moves.is_empty():
			banner_text = "No remaining legal moves — passing turn to Navy."
			ui.show_turn_toast(
				"TURN ENDED",
				"No More Legal Moves",
				"Remaining roll is blocked — Turn passes to Navy",
				"skip",
				1900
			)
			turn = BackgammonRules.PLAYER_AI
			phase = "ai_thinking"
			_persist_active_match()
			_refresh_all()
			_schedule(1.0, _start_ai_turn)
			return
		if int(board["bar_player"]) > 0:
			selected_point = BackgammonRules.PLAYER_BAR
		_persist_active_match()
	_refresh_all()


func _check_tutorial_progress() -> void:
	if remaining_dice.is_empty():
		phase = "lesson_done"
		legal_moves = []
		_refresh_all()
		var lesson: Dictionary = lessons[tutorial_index]
		var is_last := tutorial_index >= lessons.size() - 1
		if is_last:
			save_data["tutorial_completed"] = true
			SaveManager.persist_save(save_data)
			audio.play_sfx("win")
			_modal_primary_cb = func(): start_campaign(1)
			_modal_secondary_cb = func():
				audio.play_sfx("click")
				ui.hide_modal()
				_load_tutorial_lesson(tutorial_index)
			ui.show_modal(String(lesson["step_label"]) + " COMPLETE", lesson["title"], lesson["success_message"], "Start Campaign Match 1", "Replay Lesson", String(lesson.get("illustration", "")))
		else:
			_modal_primary_cb = func():
				audio.play_sfx("click")
				ui.hide_modal()
				_load_tutorial_lesson(tutorial_index + 1)
			_modal_secondary_cb = func():
				audio.play_sfx("click")
				ui.hide_modal()
				_load_tutorial_lesson(tutorial_index)
			ui.show_modal(String(lesson["step_label"]) + " COMPLETE", lesson["title"], lesson["success_message"], "Next Lesson", "Replay Lesson", String(lesson.get("illustration", "")))
	else:
		legal_moves = BackgammonRules.get_legal_first_moves(board, turn, remaining_dice)
		if int(board["bar_player"]) > 0:
			selected_point = BackgammonRules.PLAYER_BAR
		_refresh_all()


func _start_ai_turn() -> void:
	if screen != "playing" or mode == "tutorial":
		return
	turn = BackgammonRules.PLAYER_AI
	phase = "ai_thinking"
	legal_moves = []
	selected_point = -999
	undo_stack.clear()
	active_hint = {}
	board_3d.set_dice_roll_ready(false)

	dice = BackgammonRules.roll_two_dice()
	remaining_dice = BackgammonRules.expand_dice(dice[0], dice[1])
	audio.play_sfx("dice")
	board_3d.set_dice_values(dice[0], dice[1], true)

	var diff := String(MATCH_NAMES[campaign_match]["difficulty"])
	_ai_queue = BackgammonAI.choose_ai_turn(board, remaining_dice, diff)
	banner_text = "Navy rolled %d and %d — thinking..." % [dice[0], dice[1]]
	_refresh_all()

	if _ai_queue.is_empty():
		banner_text = "Navy rolled %d and %d — blocked! Your turn." % [dice[0], dice[1]]
		ui.show_turn_toast(
			"TURN SKIPPED",
			"Navy Has No Legal Moves",
			"Navy's roll (%d & %d) is blocked — Your Turn!" % [dice[0], dice[1]],
			"skip",
			2100
		)
		_schedule(1.1, _begin_player_turn)
	else:
		if dice[0] == dice[1]:
			ui.show_turn_toast(
				"AI DOUBLES",
				"Navy Rolled Double %ds!" % dice[0],
				"Navy gets 4 moves of %d this turn" % dice[0],
				"doubles",
				1500
			)
		else:
			ui.show_turn_toast("OPPONENT TURN", "Opponent Turn", "Navy is rolling the dice...", "info", 1150)
		_ai_timer = 0.85


func _execute_ai_move(move: Dictionary) -> void:
	board = BackgammonRules.apply_move(board, BackgammonRules.PLAYER_AI, move)
	var die_used := int(move["die"])
	var idx := remaining_dice.find(die_used)
	if idx >= 0:
		remaining_dice.remove_at(idx)
	board_3d.sync_board(board, true)

	if bool(move["is_bear_off"]):
		audio.play_sfx("bearoff")
	elif bool(move["is_hit"]):
		audio.play_sfx("hit")
		ui.show_turn_toast(
			"CHECKER HIT",
			"Sent to the Bar!",
			"Navy hit your lone checker — re-enter from the top-right on your turn",
			"bar",
			1800
		)
	else:
		audio.play_sfx("move")

	var winner := BackgammonRules.get_winner(board)
	if winner != 0:
		_finish_match(winner)
		return

	if _ai_queue.is_empty():
		_schedule(0.65, _begin_player_turn)
	else:
		_refresh_all()


func _begin_player_turn() -> void:
	turn = BackgammonRules.PLAYER_HUMAN
	phase = "await_roll"
	turn_count += 1
	remaining_dice = []
	legal_moves = []
	selected_point = -999
	undo_stack.clear()
	board_3d.set_dice_roll_ready(true)
	banner_text = "Your turn — click **Roll Dice** (or **Space**)."
	if int(board["bar_player"]) > 0:
		ui.show_turn_toast(
			"YOUR TURN · BAR",
			"Your Turn — Re-Enter from Bar",
			"Roll to enter an open top-right point before moving other checkers",
			"bar",
			1800
		)
	else:
		ui.show_turn_toast("YOUR TURN", "Your Turn", "Roll the dice to make your move", "info", 1200)
	_persist_active_match()
	_refresh_all()


func _finish_match(winner: int) -> void:
	phase = "match_over"
	screen = "gameover"
	_ai_queue.clear()
	board_3d.set_dice_roll_ready(false)
	board_3d.update_highlights(-999, [])
	active_match = null
	SaveManager.persist_active_match(null)

	var won := winner == BackgammonRules.PLAYER_HUMAN
	var info: Dictionary = MATCH_NAMES[campaign_match]

	var entry := {
		"id": str(Time.get_unix_time_from_system()),
		"campaign_match": campaign_match,
		"opponent_name": info["opponent"],
		"result": "win" if won else "loss",
		"turn_count": turn_count,
		"player_borne_off": int(board["off_player"]),
		"ai_borne_off": int(board["off_ai"]),
		"completed_at": int(Time.get_unix_time_from_system()),
	}
	match_history.push_front(entry)
	SaveManager.persist_history(match_history)

	if won:
		audio.play_sfx("win")
		var completed: Array = save_data.get("completed_matches", [])
		if not completed.has(campaign_match):
			completed.append(campaign_match)
		save_data["completed_matches"] = completed
		if campaign_match >= int(save_data.get("highest_unlocked_match", 1)) and campaign_match < 3:
			save_data["highest_unlocked_match"] = campaign_match + 1
		if campaign_match == 3:
			save_data["victory_badge"] = true
		SaveManager.persist_save(save_data)

		var next_match := campaign_match + 1 if campaign_match < 3 else 1
		var primary_label := "Play Match %d →" % next_match if campaign_match < 3 else "Play Again"
		_modal_primary_cb = func(): start_campaign(next_match)
		_modal_secondary_cb = return_to_title
		ui.show_modal(
			"VICTORY",
			"You defeated %s!" % info["opponent"],
			"Finished in %d turns. Score: %d–%d borne off." % [turn_count, int(board["off_player"]), int(board["off_ai"])],
			primary_label,
			"Menu"
		)
	else:
		_modal_primary_cb = func(): start_campaign(campaign_match)
		_modal_secondary_cb = return_to_title
		ui.show_modal(
			"DEFEAT",
			"%s won this match" % info["opponent"],
			"Finished in %d turns. Score: %d–%d borne off." % [turn_count, int(board["off_player"]), int(board["off_ai"])],
			"Rematch",
			"Menu"
		)


func undo_move() -> void:
	if phase != "await_move" or undo_stack.is_empty():
		return
	audio.play_sfx("click")
	var prev: Dictionary = undo_stack.pop_back()
	board = prev["board"]
	remaining_dice.clear()
	for d in prev["remaining_dice"]:
		remaining_dice.append(int(d))
	selected_point = -999
	active_hint = {}
	legal_moves = BackgammonRules.get_legal_first_moves(board, turn, remaining_dice)
	board_3d.sync_board(board, true)
	_persist_active_match()
	_refresh_all()


func show_hint() -> void:
	if phase != "await_move" or turn != BackgammonRules.PLAYER_HUMAN:
		return
	var hint := BackgammonAI.get_best_hint(board, remaining_dice)
	if hint.is_empty():
		return
	audio.play_sfx("hint")
	active_hint = hint["move"]
	selected_point = int(active_hint["from"])
	banner_text = String(hint["reason"])
	_refresh_all()


func _toggle_assist_indicators() -> void:
	audio.play_sfx("click")
	var next := not bool(save_data.get("assist_indicators", true))
	save_data["assist_indicators"] = next
	board_3d.set_assist_indicators(next)
	SaveManager.persist_save(save_data)
	if screen == "title":
		ui.show_title(save_data, active_match, match_history)
	else:
		_refresh_all()


func _toggle_mute() -> void:
	var next := not bool(save_data.get("muted", false))
	save_data["muted"] = next
	audio.set_muted(next)
	SaveManager.persist_save(save_data)
	_refresh_all()


func _toggle_music_mute() -> void:
	var next := not bool(save_data.get("music_muted", false))
	save_data["music_muted"] = next
	audio.set_music_muted(next)
	SaveManager.persist_save(save_data)
	_refresh_all()


func _open_match_history() -> void:
	audio.play_sfx("click")
	_modal_primary_cb = func(): ui.hide_modal()
	_modal_secondary_cb = _clear_match_history
	ui.show_history_modal(match_history)


func _clear_match_history() -> void:
	audio.play_sfx("click")
	match_history.clear()
	SaveManager.persist_history(match_history)
	ui.hide_turn_toast()
	ui.hide_modal()
	ui.show_title(save_data, active_match, match_history)


func _reset_all_progress() -> void:
	audio.play_sfx("click")
	save_data = SaveManager.create_default_save()
	active_match = null
	match_history.clear()
	SaveManager.persist_save(save_data)
	SaveManager.persist_active_match(null)
	SaveManager.persist_history(match_history)
	audio.set_muted(false)
	audio.set_music_muted(false)
	board_3d.set_assist_indicators(true)
	ui.show_title(save_data, active_match, match_history)


func _persist_active_match() -> void:
	if mode != "campaign" or screen != "playing":
		return
	active_match = {
		"schema_version": 1,
		"campaign_match": campaign_match,
		"board": BackgammonRules.clone_board(board),
		"turn": turn,
		"phase": "await_move" if phase == "await_move" else "await_roll",
		"dice": dice.duplicate(),
		"remaining_dice": remaining_dice.duplicate(),
		"turn_count": turn_count,
		"updated_at": int(Time.get_unix_time_from_system()),
	}
	SaveManager.persist_active_match(active_match)


func _refresh_all() -> void:
	var mode_label := String(lessons[tutorial_index]["step_label"]) + " · " + String(lessons[tutorial_index]["title"]) if mode == "tutorial" else String(MATCH_NAMES[campaign_match]["label"])
	board_3d.update_highlights(selected_point, legal_moves if phase == "await_move" else [], active_hint)
	var thumb_path := String(lessons[tutorial_index].get("illustration", "")) if mode == "tutorial" else ""
	var rolled_expanded: Array = []
	if dice.size() >= 2:
		rolled_expanded = BackgammonRules.expand_dice(dice[0], dice[1])
	if phase == "await_roll":
		board_3d.set_dice_used_state(0, 0)
	else:
		var used_count := maxi(0, rolled_expanded.size() - remaining_dice.size())
		board_3d.set_dice_used_state(used_count, rolled_expanded.size())
	ui.update_hud(
		mode_label,
		BackgammonRules.get_pip_count(board, BackgammonRules.PLAYER_HUMAN),
		int(board["off_player"]),
		BackgammonRules.get_pip_count(board, BackgammonRules.PLAYER_AI),
		int(board["off_ai"]),
		remaining_dice,
		banner_text,
		phase == "await_roll" and turn == BackgammonRules.PLAYER_HUMAN,
		phase == "await_move" and turn == BackgammonRules.PLAYER_HUMAN,
		phase == "await_move" and not undo_stack.is_empty(),
		bool(save_data.get("assist_indicators", true)),
		bool(save_data.get("muted", false)),
		bool(save_data.get("music_muted", false)),
		turn == BackgammonRules.PLAYER_HUMAN,
		thumb_path,
		rolled_expanded if phase != "await_roll" else []
	)
