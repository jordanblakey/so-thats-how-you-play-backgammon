class_name BackgammonTutorial
extends RefCounted


static func build_lessons() -> Array[Dictionary]:
	# Lesson 1: Board & Movement
	var b1 := BackgammonRules.create_empty_board()
	b1["points"][13] = 2
	b1["points"][7] = 2
	b1["points"][1] = -2
	b1["off_player"] = 11
	b1["off_ai"] = 13

	# Lesson 2: Rolling & Doubles
	var b2 := BackgammonRules.create_empty_board()
	b2["points"][10] = 2
	b2["points"][8] = 2
	b2["points"][19] = -2
	b2["off_player"] = 11
	b2["off_ai"] = 13

	# Lesson 3A: Hitting a Blot
	var b3a := BackgammonRules.create_empty_board()
	b3a["points"][9] = 2
	b3a["points"][5] = -1
	b3a["points"][7] = -2
	b3a["points"][20] = -2
	b3a["off_player"] = 13
	b3a["off_ai"] = 10

	# Lesson 3B: Re-entering from the Bar
	var b3b := BackgammonRules.create_empty_board()
	b3b["bar_player"] = 1
	b3b["points"][6] = 2
	b3b["points"][22] = -2
	b3b["points"][19] = -2
	b3b["off_player"] = 12
	b3b["off_ai"] = 11

	# Lesson 4: Bearing Off
	var b4 := BackgammonRules.create_empty_board()
	b4["points"][4] = 1
	b4["points"][2] = 1
	b4["points"][1] = 1
	b4["points"][22] = -2
	b4["off_player"] = 12
	b4["off_ai"] = 13

	return [
		{
			"id": 1,
			"step_label": "Lesson 1 of 4",
			"title": "Board & Movement",
			"subtitle": "Move checkers toward your Home Board",
			"intro_summary": "Your **Coral checkers** travel **counter-clockwise** around the triangular points toward your **Home Board** in the bottom-right corner.",
			"instruction": "**Checker Movement:** Your **Coral checkers** move **counter-clockwise** around the **points** toward your **Home Board** (bottom-right). Click a **Coral checker**, then click a **blue highlighted point** to use both dice (**5** and **3**).",
			"needs_roll": false,
			"fixed_dice": [5, 3],
			"initial_board": b1,
			"success_message": "**Movement Complete:** You moved your **checkers** **counter-clockwise** along the **points** toward your **Home Board**.",
			"show_movement_path": true,
			"show_home_board_highlight": true,
			"illustration": "res://assets/illustrations/lesson_movement.jpg",
		},
		{
			"id": 2,
			"step_label": "Lesson 2 of 4",
			"title": "Rolling & Doubles",
			"subtitle": "Doubles grant 4 moves",
			"intro_summary": "Roll **matching numbers** like **Double 4s** and you unlock **4 full moves** instead of 2 — a huge boost around the board!",
			"instruction": "**Rolling Doubles:** Click **Roll Dice**! When both dice show the **same number** (**Doubles**), you get **4 moves** of that number instead of **2**.",
			"needs_roll": true,
			"fixed_dice": [4, 4],
			"initial_board": b2,
			"success_message": "**Doubles Mastered:** **Double 4s** gave you **4 moves** to advance your **checkers**.",
			"show_movement_path": false,
			"show_home_board_highlight": false,
			"illustration": "res://assets/illustrations/lesson_doubles.jpg",
		},
		{
			"id": 3,
			"step_label": "Lesson 3 of 4 · Part 1",
			"title": "Hitting & Blocked Points",
			"subtitle": "Hit lone checkers; 2+ checkers block",
			"intro_summary": "You can land on **your own checkers** or a **lone Navy checker** (1 checker = open to **hit**, sending it to the **Bar**!). Points with **2 or more Navy checkers** are **blocked**.",
			"instruction": "**Hitting vs. Blocking:** A **lone Navy checker** (1 checker, called a **blot**) is open to **hit** and send to the **Bar**! Points with **2 or more Navy checkers** are **blocked**. Move from **Point 9** to hit Navy's **lone checker** on **Point 5**, then use your **2**!",
			"needs_roll": false,
			"fixed_dice": [4, 2],
			"initial_board": b3a,
			"success_message": "**Direct Hit:** Navy's **lone checker** was sent to the center **Bar** — wiping out its progress! **2 or more** stacked checkers **block** a point so it's safe.",
			"show_movement_path": false,
			"show_home_board_highlight": false,
			"illustration": "res://assets/illustrations/lesson_hit.jpg",
		},
		{
			"id": 4,
			"step_label": "Lesson 3 of 4 · Part 2",
			"title": "Re-entering from the Bar",
			"subtitle": "Bar checkers must enter first",
			"intro_summary": "Any checker on the center **Bar** must **re-enter** on an open point in the **top-right** (counting **1–6** from the corner) before other checkers can move.",
			"instruction": "**Bar Re-Entry:** **Checkers** on the **Bar** must **re-enter** in the **top-right** (counting **1–6** from the far right corner). Here **3** is **blocked**, so click **4** to re-enter, then use your **3**!",
			"needs_roll": false,
			"fixed_dice": [4, 3],
			"initial_board": b3b,
			"success_message": "**Back in Play:** You re-entered your **checker** from the **Bar** and used your remaining die.",
			"show_movement_path": false,
			"show_home_board_highlight": false,
			"illustration": "res://assets/illustrations/lesson_bar.jpg",
		},
		{
			"id": 5,
			"step_label": "Lesson 4 of 4",
			"title": "Bearing Off to Win",
			"subtitle": "Clear all checkers into your tray",
			"intro_summary": "Once every checker reaches your **Home Board**, you can **bear them off** into your side tray. First player to clear all **15 checkers** wins!",
			"instruction": "**Bearing Off:** Once all your **checkers** are in your **Home Board** (bottom-right), you can **bear them off**! Even a **higher roll** (**5**) bears off your furthest **checker**. Clear **2 checkers** into the **right tray**!",
			"needs_roll": false,
			"fixed_dice": [5, 2],
			"initial_board": b4,
			"success_message": "**Tutorial Complete:** You now know every rule of classic backgammon.",
			"show_movement_path": false,
			"show_home_board_highlight": true,
			"illustration": "res://assets/illustrations/lesson_bearoff.jpg",
		},
	]
