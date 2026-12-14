class_name GameUI
extends CanvasLayer

signal start_tutorial_requested
signal start_campaign_requested(match_num: int)
signal continue_campaign_requested
signal open_history_requested
signal clear_history_requested
signal reset_progress_requested
signal back_to_menu_requested
signal roll_dice_requested
signal undo_requested
signal hint_requested
signal toggle_assist_requested
signal toggle_mute_requested
signal toggle_music_mute_requested
signal modal_primary_requested
signal modal_secondary_requested

const COL_TEXT := Color(0.06, 0.09, 0.16)
const COL_MUTED := Color(0.39, 0.45, 0.55)
const COL_CORAL := Color(0.957, 0.247, 0.369)
const COL_TEAL := Color(0.078, 0.722, 0.651)
const COL_AMBER := Color(0.984, 0.749, 0.141)
const COL_AMBER_BG := Color(1.0, 0.965, 0.855)
const COL_NAVY := Color(0.118, 0.161, 0.231)
const COL_BLUE := Color(0.145, 0.388, 0.922)
const COL_PURPLE := Color(0.545, 0.361, 0.965)
const COL_BORDER := Color(0.886, 0.910, 0.941)

var _font_ui: Font
var _font_ui_bold: FontVariation
var _font_mono: Font
var is_mobile := false

var _title_panel: Control
var _title_badge_pill: PanelContainer
var _title_learn_btn: Button
var _title_continue_btn: Button
var _title_campaign_btns: Array[Button] = []
var _title_assist_btn: Button
var _title_history_btn: Button

class DiePipIcon extends Control:
	var value := 0
	var border_color := Color(0.145, 0.388, 0.922)
	var bg_color := Color(0.93, 0.97, 1.0)
	var pip_color := Color(0.145, 0.388, 0.922)
	var is_active := false
	var pulse_amount := 0.0

	func _init(die_value: int = 0, icon_size: float = 24.0) -> void:
		value = die_value
		custom_minimum_size = Vector2(icon_size, icon_size)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw_smooth_rounded_rect(rect: Rect2, radius: float, color: Color) -> void:
		var r := clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
		var pts := PackedVector2Array()
		var segs := 10
		var corners := [
			{"c": Vector2(rect.position.x + rect.size.x - r, rect.position.y + r), "a0": -PI * 0.5, "a1": 0.0},
			{"c": Vector2(rect.position.x + rect.size.x - r, rect.position.y + rect.size.y - r), "a0": 0.0, "a1": PI * 0.5},
			{"c": Vector2(rect.position.x + r, rect.position.y + rect.size.y - r), "a0": PI * 0.5, "a1": PI},
			{"c": Vector2(rect.position.x + r, rect.position.y + r), "a0": PI, "a1": PI * 1.5},
		]
		for corner in corners:
			var center: Vector2 = corner["c"]
			var a0: float = corner["a0"]
			var a1: float = corner["a1"]
			for i in range(segs + 1):
				var a := lerpf(a0, a1, float(i) / float(segs))
				pts.append(center + Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(pts, color)
		# Crisp antialiased perimeter stroke (eliminates polygon jaggies in GL Compatibility)
		var stroke := pts.duplicate()
		stroke.append(pts[0])
		draw_polyline(stroke, color, 1.0, true)

	func _draw() -> void:
		var scale_f := minf(size.x, size.y) / 24.0
		# Sub-pixel smooth floating-point outer border expansion (zero integer stepping!)
		var base_pad := 2.0 * scale_f
		var outer_expand := pulse_amount * 2.6 * scale_f if is_active else 0.0
		var outer_rect := Rect2(
			Vector2(base_pad - outer_expand, base_pad - outer_expand),
			size - Vector2((base_pad - outer_expand) * 2.0, (base_pad - outer_expand) * 2.0)
		)
		_draw_smooth_rounded_rect(outer_rect, 6.0 * scale_f + outer_expand, border_color)

		# Fixed crisp inner die face right on top so border grows smoothly outward with zero gap
		var inner_pad := base_pad + 2.0 * scale_f
		var inner_rect := Rect2(Vector2(inner_pad, inner_pad), size - Vector2(inner_pad * 2.0, inner_pad * 2.0))
		_draw_smooth_rounded_rect(inner_rect, 4.2 * scale_f, bg_color)

		var c := size * 0.5
		if value < 1 or value > 6:
			var half_dash := 4.5 * scale_f
			draw_line(c + Vector2(-half_dash, 0.0), c + Vector2(half_dash, 0.0), pip_color, 2.0 * scale_f)
			return

		var o := 4.7 * scale_f
		var r := 1.75 * scale_f
		var pts: Array[Vector2] = []
		match value:
			1: pts = [c]
			2: pts = [c + Vector2(-o, -o), c + Vector2(o, o)]
			3: pts = [c + Vector2(-o, -o), c, c + Vector2(o, o)]
			4: pts = [c + Vector2(-o, -o), c + Vector2(o, -o), c + Vector2(-o, o), c + Vector2(o, o)]
			5: pts = [c + Vector2(-o, -o), c + Vector2(o, -o), c, c + Vector2(-o, o), c + Vector2(o, o)]
			6: pts = [c + Vector2(-o, -o), c + Vector2(o, -o), c + Vector2(-o, 0), c + Vector2(o, 0), c + Vector2(-o, o), c + Vector2(o, o)]
		for p in pts:
			draw_circle(p, r, pip_color)


var _hud_root: Control
var _hud_mode_lbl: Label
var _hud_turn_dot: Panel
var _hud_turn_lbl: Label
var _hud_dice_box: HBoxContainer
var _active_die_icon: Control = null
var _pulse_time := 0.0
var _hud_you_pip_lbl: Label
var _hud_ai_pip_lbl: Label
var _hud_banner_panel: PanelContainer
var _hud_banner_thumb_wrap: PanelContainer
var _hud_banner_thumb: TextureRect
var _hud_banner_lbl: RichTextLabel
var _btn_music: Button
var _btn_mute: Button
var _btn_roll: Button
var _btn_undo: Button
var _btn_hint: Button
var _home_board_badge: PanelContainer

var _modal_backdrop: Control
var _modal_tag_lbl: Label
var _modal_title_lbl: Label
var _modal_image: TextureRect
var _modal_body_lbl: RichTextLabel
var _modal_history_box: VBoxContainer
var _modal_primary_btn: Button
var _modal_secondary_btn: Button

var _toast_center: Control
var _toast_panel: PanelContainer
var _toast_badge_pill: PanelContainer
var _toast_badge_lbl: Label
var _toast_title_lbl: Label
var _toast_sub_lbl: Label
var _toast_timer := 0.0
var _toast_tween: Tween

var _current_banner_thumb_path := ""


func _ready() -> void:
	is_mobile = _detect_mobile()
	if ResourceLoader.exists("res://assets/fonts/VarelaRound-Regular.ttf"):
		_font_ui = load("res://assets/fonts/VarelaRound-Regular.ttf")
		_font_ui_bold = FontVariation.new()
		_font_ui_bold.base_font = _font_ui
		_font_ui_bold.variation_embolden = 0.65
	if ResourceLoader.exists("res://assets/fonts/SpaceMono-Bold.ttf"):
		_font_mono = load("res://assets/fonts/SpaceMono-Bold.ttf")

	_build_title_screen()
	_build_hud()
	_build_turn_toast()
	_build_modal()


static func _detect_mobile() -> bool:
	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"):
		return true
	if OS.has_feature("web_android") or OS.has_feature("web_ios"):
		return true
	if OS.has_feature("web"):
		var result = JavaScriptBridge.eval("(() => { try { return /Android|webOS|iPhone|iPad|iPod|BlackBerry|IEMobile|Opera Mini/i.test(navigator.userAgent) || (navigator.maxTouchPoints > 1 && window.matchMedia && window.matchMedia('(pointer: coarse)').matches); } catch (e) { return false; } })()", true)
		if result == true:
			return true
		return false
	return DisplayServer.is_touchscreen_available() and not OS.has_feature("pc")


func _s_font(desktop_size: int) -> int:
	if not is_mobile:
		return desktop_size
	if desktop_size <= 11:
		return int(round(desktop_size * 1.5))
	if desktop_size <= 14:
		return int(round(desktop_size * 1.3))
	return int(round(desktop_size * 1.15))


func _s_pad_h(desktop_pad: int) -> int:
	return int(round(desktop_pad * 1.35)) if is_mobile else desktop_pad


func _s_pad_v(desktop_pad: int) -> int:
	return int(round(desktop_pad * 1.5)) if is_mobile else desktop_pad


func _process(delta: float) -> void:
	_pulse_time += delta
	if _active_die_icon != null and is_instance_valid(_active_die_icon) and _active_die_icon is DiePipIcon:
		var d_icon := _active_die_icon as DiePipIcon
		d_icon.pulse_amount = 0.5 + 0.5 * sin(_pulse_time * 5.0)
		d_icon.queue_redraw()
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			hide_turn_toast()


func _make_style(bg: Color, radius: int, border: Color = Color.TRANSPARENT, border_w: int = 0, pad_h: int = 16, pad_v: int = 10, shadow: bool = true) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if border_w > 0:
		sb.set_border_width_all(border_w)
		sb.border_color = border
	if shadow:
		sb.shadow_color = Color(0.10, 0.20, 0.36, 0.064)
		sb.shadow_size = 4
		sb.shadow_offset = Vector2(0, 1)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


func _make_button(text: String, bg: Color, fg: Color = Color.WHITE, font_size: int = 14, radius: int = 999, border: Color = Color.TRANSPARENT, border_w: int = 0, pad_h: int = 18, pad_v: int = 9) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if _font_ui:
		b.add_theme_font_override("font", _font_ui)
	b.add_theme_font_size_override("font_size", _s_font(font_size))
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_color_override("font_disabled_color", Color(fg.r, fg.g, fg.b, 0.50))

	var normal := _make_style(bg, radius, border, border_w, _s_pad_h(pad_h), _s_pad_v(pad_v), bg.a > 0.5)
	b.add_theme_stylebox_override("normal", normal)

	if is_mobile:
		b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, 44.0)

	var hover := normal.duplicate()
	hover.bg_color = bg.lightened(0.06) if bg != Color.WHITE else Color(0.96, 0.97, 0.99)
	b.add_theme_stylebox_override("hover", hover)

	var pressed := normal.duplicate()
	pressed.bg_color = bg.darkened(0.06)
	b.add_theme_stylebox_override("pressed", pressed)

	var disabled := normal.duplicate()
	disabled.bg_color = Color(bg.r, bg.g, bg.b, 0.40)
	disabled.shadow_size = 0
	b.add_theme_stylebox_override("disabled", disabled)
	return b


func _make_label(text: String, size: int = 14, color: Color = COL_TEXT, mono: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", _s_font(size))
	l.add_theme_color_override("font_color", color)
	if mono and _font_mono:
		l.add_theme_font_override("font", _font_mono)
	elif _font_ui:
		l.add_theme_font_override("font", _font_ui)
	return l


func _make_dot(color: Color, size: float = 10.0) -> Panel:
	var scaled_size := size * (1.25 if is_mobile else 1.0)
	var p := Panel.new()
	p.custom_minimum_size = Vector2(scaled_size, scaled_size)
	p.add_theme_stylebox_override("panel", _make_style(color, 999, Color.TRANSPARENT, 0, 0, 0, false))
	return p


func _build_title_screen() -> void:
	_title_panel = Control.new()
	_title_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_title_panel)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.93, 0.945, 0.965, 0.20)
	_title_panel.add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_panel.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(390, 0)
	card.add_theme_stylebox_override("panel", _make_style(Color.WHITE, 24, Color(0.92, 0.94, 0.96), 1, 22 if is_mobile else 28, 20 if is_mobile else 26, true))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 11)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(vb)

	# 4 colored dots matching web title card
	var dots_hb := HBoxContainer.new()
	dots_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	dots_hb.add_theme_constant_override("separation", 8)
	for c in [COL_CORAL, COL_AMBER, COL_TEAL, COL_NAVY]:
		dots_hb.add_child(_make_dot(c, 10.0))
	vb.add_child(dots_hb)

	# Golden Champion Badge pill
	var badge_center := CenterContainer.new()
	_title_badge_pill = PanelContainer.new()
	_title_badge_pill.add_theme_stylebox_override("panel", _make_style(COL_AMBER_BG, 999, COL_AMBER, 1, 14, 4, false))
	var badge_lbl := _make_label("CAMPAIGN CHAMPION", 10, Color(0.62, 0.41, 0.04), true)
	_title_badge_pill.add_child(badge_lbl)
	badge_center.add_child(_title_badge_pill)
	_title_badge_pill.visible = false
	vb.add_child(badge_center)

	var title := _make_label("So That's How You\nPlay Backgammon", 27, COL_NAVY)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	var subtitle := _make_label("Learn every rule step by step, then conquer the 3-match AI campaign.", 12, COL_MUTED)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(subtitle)

	var spacer_top := Control.new()
	spacer_top.custom_minimum_size = Vector2(0, 2)
	vb.add_child(spacer_top)

	_title_learn_btn = _make_button("Learn to Play (4 Lessons)", COL_CORAL, Color.WHITE, 14, 999, Color.TRANSPARENT, 0, 20, 11)
	_title_learn_btn.pressed.connect(func(): start_tutorial_requested.emit())
	vb.add_child(_title_learn_btn)

	var play_camp_btn := _make_button("Play Campaign (3 Matches)", COL_TEAL, Color.WHITE, 14, 999, Color.TRANSPARENT, 0, 20, 11)
	play_camp_btn.pressed.connect(func(): start_campaign_requested.emit(1))
	vb.add_child(play_camp_btn)

	_title_continue_btn = _make_button("Continue Active Match", COL_BLUE, Color.WHITE, 13, 999, Color.TRANSPARENT, 0, 16, 8)
	_title_continue_btn.pressed.connect(func(): continue_campaign_requested.emit())
	_title_continue_btn.visible = false
	vb.add_child(_title_continue_btn)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	vb.add_child(hb)

	var labels := ["MATCH 1\nNovice", "MATCH 2\nIntermediate", "MATCH 3\nMaster"]
	for i in range(3):
		var match_num := i + 1
		var b := _make_button(labels[i], Color.WHITE, COL_NAVY, 11, 14, COL_TEAL, 1, 10, 8)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): start_campaign_requested.emit(match_num))
		hb.add_child(b)
		_title_campaign_btns.append(b)

	var foot_hb := HBoxContainer.new()
	foot_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	foot_hb.add_theme_constant_override("separation", 8)
	vb.add_child(foot_hb)

	_title_assist_btn = _make_button("Assist Indicators: ON", Color.WHITE, COL_BLUE, 11, 999, COL_BLUE, 1, 12, 6)
	_title_assist_btn.pressed.connect(func(): toggle_assist_requested.emit())
	foot_hb.add_child(_title_assist_btn)

	_title_history_btn = _make_button("Match History", Color.WHITE, COL_NAVY, 11, 999, COL_BORDER, 1, 12, 6)
	_title_history_btn.pressed.connect(func(): open_history_requested.emit())
	foot_hb.add_child(_title_history_btn)


func _build_hud() -> void:
	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.visible = false
	add_child(_hud_root)

	# TOP BAR: Single flex row (Menu/Mode | Turn/Dice/Pips | Music/SFX) + Instruction Banner underneath
	var top_margin := MarginContainer.new()
	top_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_theme_constant_override("margin_left", 14)
	top_margin.add_theme_constant_override("margin_right", 14)
	top_margin.add_theme_constant_override("margin_top", 10)
	_hud_root.add_child(top_margin)

	var tc_wrap := VBoxContainer.new()
	tc_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tc_wrap.add_theme_constant_override("separation", 6)
	top_margin.add_child(tc_wrap)

	var top_bar_h := 44.0 if is_mobile else 32.0

	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 8)
	tc_wrap.add_child(top_row)

	# TOP LEFT: Separate floating pills (Menu + Lesson/Match)
	var tl := HBoxContainer.new()
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tl.alignment = BoxContainer.ALIGNMENT_BEGIN
	tl.add_theme_constant_override("separation", 8)
	top_row.add_child(tl)

	var menu_btn := _make_button("< Menu", Color.WHITE, COL_NAVY, 10, 999, Color.TRANSPARENT, 0, 12, 0)
	menu_btn.custom_minimum_size.y = top_bar_h
	menu_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu_btn.pressed.connect(func(): back_to_menu_requested.emit())
	tl.add_child(menu_btn)

	var mode_pill := PanelContainer.new()
	mode_pill.custom_minimum_size.y = top_bar_h
	mode_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mode_pill.add_theme_stylebox_override("panel", _make_style(Color.WHITE, 999, Color.TRANSPARENT, 0, _s_pad_h(12), 0, true))
	_hud_mode_lbl = _make_label("Lesson 1 of 4 · Board & Movement", 10, COL_NAVY)
	_hud_mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_mode_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hud_mode_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mode_pill.add_child(_hud_mode_lbl)
	tl.add_child(mode_pill)

	# TOP CENTER: Turn/Dice/Pips pill
	var status_pill := PanelContainer.new()
	status_pill.custom_minimum_size.y = top_bar_h
	status_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	status_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status_pill.add_theme_stylebox_override("panel", _make_style(Color.WHITE, 999, Color.TRANSPARENT, 0, 14, 0, true))
	top_row.add_child(status_pill)

	var shb := HBoxContainer.new()
	shb.add_theme_constant_override("separation", 8)
	shb.alignment = BoxContainer.ALIGNMENT_CENTER
	status_pill.add_child(shb)

	_hud_turn_dot = _make_dot(COL_CORAL, 7.0)
	_hud_turn_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	shb.add_child(_hud_turn_dot)

	_hud_turn_lbl = _make_label("Your Turn", 11, COL_NAVY)
	shb.add_child(_hud_turn_lbl)

	_hud_dice_box = HBoxContainer.new()
	_hud_dice_box.add_theme_constant_override("separation", 4)
	_hud_dice_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	shb.add_child(_hud_dice_box)

	# Subtle vertical divider between dice and Spaces to Win
	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(1, 20)
	divider.color = Color(0.886, 0.910, 0.941)
	divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	shb.add_child(divider)

	var pip_vb := VBoxContainer.new()
	pip_vb.add_theme_constant_override("separation", -1)
	pip_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	pip_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pip_row := HBoxContainer.new()
	pip_row.add_theme_constant_override("separation", 4)
	pip_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	pip_row.add_child(_make_label("Spaces to Win:", 9, COL_MUTED))
	var you_dot := _make_dot(COL_CORAL, 6.0)
	you_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pip_row.add_child(you_dot)
	_hud_you_pip_lbl = _make_label("You 167", 9, COL_NAVY)
	pip_row.add_child(_hud_you_pip_lbl)
	pip_row.add_child(_make_label("·", 9, COL_MUTED))
	var ai_dot := _make_dot(COL_NAVY, 6.0)
	ai_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pip_row.add_child(ai_dot)
	_hud_ai_pip_lbl = _make_label("AI 167", 9, COL_NAVY)
	pip_row.add_child(_hud_ai_pip_lbl)
	pip_vb.add_child(pip_row)
	var pip_sub := _make_label("Lower = closer to winning", 8, COL_MUTED)
	pip_vb.add_child(pip_sub)
	shb.add_child(pip_vb)

	# TOP RIGHT: Separate Music & SFX pills
	var tr := HBoxContainer.new()
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.alignment = BoxContainer.ALIGNMENT_END
	tr.add_theme_constant_override("separation", 8 if is_mobile else 6)
	top_row.add_child(tr)

	_btn_music = _make_button("Music Off", Color.WHITE, COL_MUTED, 10, 999, Color.TRANSPARENT, 0, 12, 0)
	_btn_music.custom_minimum_size.y = top_bar_h
	_btn_music.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btn_music.pressed.connect(func(): toggle_music_mute_requested.emit())
	tr.add_child(_btn_music)

	_btn_mute = _make_button("SFX On", Color.WHITE, COL_NAVY, 10, 999, Color.TRANSPARENT, 0, 12, 0)
	_btn_mute.custom_minimum_size.y = top_bar_h
	_btn_mute.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btn_mute.pressed.connect(func(): toggle_mute_requested.emit())
	tr.add_child(_btn_mute)

	# Instruction Banner Card with teal border, framed thumbnail, and rich BBCode text
	var banner_center := CenterContainer.new()
	banner_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tc_wrap.add_child(banner_center)

	_hud_banner_panel = PanelContainer.new()
	_hud_banner_panel.custom_minimum_size = Vector2(300, 0)
	_hud_banner_panel.add_theme_stylebox_override("panel", _make_style(Color(0.955, 0.996, 0.990, 0.97), 12, COL_TEAL, 1, 10, 6, true))
	banner_center.add_child(_hud_banner_panel)

	var bhb := HBoxContainer.new()
	bhb.add_theme_constant_override("separation", 9)
	bhb.alignment = BoxContainer.ALIGNMENT_CENTER
	_hud_banner_panel.add_child(bhb)

	_hud_banner_thumb_wrap = PanelContainer.new()
	_hud_banner_thumb_wrap.add_theme_stylebox_override("panel", _make_style(Color.TRANSPARENT, 6, Color(0.80, 0.93, 0.91), 1, 2, 2, false))
	_hud_banner_thumb_wrap.visible = false
	_hud_banner_thumb = TextureRect.new()
	_hud_banner_thumb.custom_minimum_size = Vector2(54, 36) if is_mobile else Vector2(40, 27)
	_hud_banner_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hud_banner_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var mul_mat := CanvasItemMaterial.new()
	mul_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_hud_banner_thumb.material = mul_mat
	_hud_banner_thumb_wrap.add_child(_hud_banner_thumb)
	bhb.add_child(_hud_banner_thumb_wrap)

	_hud_banner_lbl = RichTextLabel.new()
	_hud_banner_lbl.bbcode_enabled = true
	_hud_banner_lbl.fit_content = true
	_hud_banner_lbl.scroll_active = false
	_hud_banner_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud_banner_lbl.custom_minimum_size = Vector2(380 if is_mobile else 280, 0)
	_hud_banner_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_banner_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if _font_ui:
		_hud_banner_lbl.add_theme_font_override("normal_font", _font_ui)
		_hud_banner_lbl.add_theme_font_override("bold_font", _font_ui_bold if _font_ui_bold else _font_ui)
	var banner_font_size := _s_font(10)
	_hud_banner_lbl.add_theme_font_size_override("normal_font_size", banner_font_size)
	_hud_banner_lbl.add_theme_font_size_override("bold_font_size", banner_font_size)
	_hud_banner_lbl.add_theme_color_override("default_color", COL_NAVY)
	bhb.add_child(_hud_banner_lbl)

	# BOTTOM CENTER: 3 compact floating pill buttons (no bar!)
	var bot_center := CenterContainer.new()
	bot_center.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_center.offset_top = -68 if is_mobile else -50
	bot_center.offset_bottom = -14
	bot_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(bot_center)

	var bot_hb := HBoxContainer.new()
	bot_hb.add_theme_constant_override("separation", 12 if is_mobile else 8)
	bot_center.add_child(bot_hb)

	_btn_roll = _make_button("Roll Dice", COL_CORAL, Color.WHITE, 11, 999, Color.TRANSPARENT, 0, 16, 7)
	_btn_roll.pressed.connect(func(): roll_dice_requested.emit())
	bot_hb.add_child(_btn_roll)

	_btn_undo = _make_button("Undo", Color.WHITE, COL_NAVY, 11, 999, Color.TRANSPARENT, 0, 14, 7)
	_btn_undo.pressed.connect(func(): undo_requested.emit())
	bot_hb.add_child(_btn_undo)

	_btn_hint = _make_button("Hint", COL_PURPLE, Color.WHITE, 11, 999, Color.TRANSPARENT, 0, 15, 7)
	_btn_hint.pressed.connect(func(): hint_requested.emit())
	bot_hb.add_child(_btn_hint)

	# Crisp floating rounded pill badge projected onto the Home Board bottom rail during tutorial lessons
	_home_board_badge = PanelContainer.new()
	_home_board_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_board_badge.add_theme_stylebox_override("panel", _make_style(COL_CORAL, 999, Color.WHITE, 2, 10, 3, true))
	var hb_row := HBoxContainer.new()
	hb_row.add_theme_constant_override("separation", 5)
	hb_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb_dot := _make_dot(Color.WHITE, 5.0)
	hb_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb_row.add_child(hb_dot)
	hb_row.add_child(_make_label("HOME BOARD", 9, Color.WHITE, true))
	_home_board_badge.add_child(hb_row)
	_home_board_badge.visible = false
	_hud_root.add_child(_home_board_badge)


func _build_turn_toast() -> void:
	_toast_center = CenterContainer.new()
	_toast_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_toast_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_center.visible = false
	_toast_center.modulate.a = 0.0
	add_child(_toast_center)

	_toast_panel = PanelContainer.new()
	_toast_panel.custom_minimum_size = Vector2(380 if is_mobile else 310, 0)
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", _make_style(Color.WHITE, 18, COL_BLUE, 2, 26, 16, true))
	_toast_center.add_child(_toast_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_child(vb)

	var badge_center := CenterContainer.new()
	badge_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_badge_pill = PanelContainer.new()
	_toast_badge_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_badge_pill.add_theme_stylebox_override("panel", _make_style(Color.WHITE, 999, COL_BLUE, 1, 12, 3, false))
	_toast_badge_lbl = _make_label("DOUBLES!", 10, COL_BLUE, true)
	_toast_badge_pill.add_child(_toast_badge_lbl)
	badge_center.add_child(_toast_badge_pill)
	vb.add_child(badge_center)

	_toast_title_lbl = _make_label("Double 4s — 4 Moves!", 20, COL_NAVY)
	if _font_ui_bold:
		_toast_title_lbl.add_theme_font_override("font", _font_ui_bold)
	_toast_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_toast_title_lbl)

	_toast_sub_lbl = _make_label("You rolled matching 4s and get 4 moves this turn", 12, COL_MUTED)
	_toast_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_toast_sub_lbl)


func show_turn_toast(badge: String, title: String, subtitle: String, kind: String = "info", duration_ms: int = 1600) -> void:
	var accent := COL_BLUE
	match kind:
		"doubles":
			accent = COL_BLUE
		"bar":
			accent = COL_CORAL
		"skip":
			accent = Color(0.85, 0.56, 0.05)
		_:
			accent = COL_TEAL

	_toast_panel.add_theme_stylebox_override("panel", _make_style(Color.WHITE, 18, accent, 2, 26, 16, true))
	_toast_badge_pill.add_theme_stylebox_override("panel", _make_style(Color.WHITE, 999, accent, 1, 12, 3, false))
	_toast_badge_lbl.add_theme_color_override("font_color", accent)
	_toast_badge_lbl.text = badge
	_toast_title_lbl.text = title
	_toast_sub_lbl.text = subtitle

	_toast_timer = float(duration_ms) / 1000.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_center.visible = true
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_center, "modulate:a", 1.0, 0.16)


func hide_turn_toast() -> void:
	_toast_timer = 0.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	if not _toast_center.visible:
		return
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_center, "modulate:a", 0.0, 0.22)
	_toast_tween.chain().tween_callback(func(): _toast_center.visible = false)


func _build_modal() -> void:
	_modal_backdrop = Control.new()
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.visible = false
	add_child(_modal_backdrop)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.06, 0.09, 0.16, 0.12)
	_modal_backdrop.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(390, 0)
	card.add_theme_stylebox_override("panel", _make_style(Color.WHITE, 24, Color(0.92, 0.94, 0.96), 1, 22 if is_mobile else 28, 18 if is_mobile else 24, true))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(vb)

	var tag_center := CenterContainer.new()
	var tag_pill := PanelContainer.new()
	tag_pill.add_theme_stylebox_override("panel", _make_style(Color.WHITE, 999, COL_TEAL, 1, 14, 4, false))
	_modal_tag_lbl = _make_label("LESSON 1 OF 4", 10, COL_TEAL, true)
	tag_pill.add_child(_modal_tag_lbl)
	tag_center.add_child(tag_pill)
	vb.add_child(tag_center)

	_modal_image = TextureRect.new()
	_modal_image.custom_minimum_size = Vector2(320, 145)
	_modal_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_modal_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var modal_mul := CanvasItemMaterial.new()
	modal_mul.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_modal_image.material = modal_mul
	_modal_image.visible = false
	vb.add_child(_modal_image)

	_modal_title_lbl = _make_label("", 22, COL_NAVY)
	_modal_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_modal_title_lbl)

	_modal_body_lbl = RichTextLabel.new()
	_modal_body_lbl.bbcode_enabled = true
	_modal_body_lbl.fit_content = true
	_modal_body_lbl.scroll_active = false
	_modal_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_modal_body_lbl.custom_minimum_size = Vector2(390 if is_mobile else 330, 0)
	if _font_ui:
		_modal_body_lbl.add_theme_font_override("normal_font", _font_ui)
		_modal_body_lbl.add_theme_font_override("bold_font", _font_ui_bold if _font_ui_bold else _font_ui)
	var modal_body_font_size := _s_font(13)
	_modal_body_lbl.add_theme_font_size_override("normal_font_size", modal_body_font_size)
	_modal_body_lbl.add_theme_font_size_override("bold_font_size", modal_body_font_size)
	_modal_body_lbl.add_theme_color_override("default_color", COL_MUTED)
	vb.add_child(_modal_body_lbl)

	_modal_history_box = VBoxContainer.new()
	_modal_history_box.add_theme_constant_override("separation", 6)
	_modal_history_box.visible = false
	vb.add_child(_modal_history_box)

	var btn_center := CenterContainer.new()
	vb.add_child(btn_center)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	btn_center.add_child(hb)

	_modal_primary_btn = _make_button("Start Lesson", COL_CORAL, Color.WHITE, 13, 999, Color.TRANSPARENT, 0, 22, 9)
	_modal_primary_btn.pressed.connect(func(): modal_primary_requested.emit())
	hb.add_child(_modal_primary_btn)

	_modal_secondary_btn = _make_button("Replay Lesson", Color.WHITE, COL_NAVY, 13, 999, COL_BORDER, 1, 18, 9)
	_modal_secondary_btn.pressed.connect(func(): modal_secondary_requested.emit())
	hb.add_child(_modal_secondary_btn)


func _rebuild_dice_pills(remaining_dice: Array, rolled_dice: Array = []) -> void:
	_active_die_icon = null
	for c in _hud_dice_box.get_children():
		c.queue_free()

	var die_icon_size := 32.0 if is_mobile else 24.0
	if rolled_dice.is_empty():
		var dash := DiePipIcon.new(0, die_icon_size)
		dash.border_color = COL_BORDER
		dash.bg_color = Color(0.95, 0.96, 0.98)
		dash.pip_color = COL_MUTED
		_hud_dice_box.add_child(dash)
		return

	# Build expanded sequence of active, remaining, and used dice matching the screenshot
	var rem_copy := remaining_dice.duplicate()
	var active_assigned := false
	for d in rolled_dice:
		var iv := int(d)
		var rem_idx := rem_copy.find(iv)
		var chip := DiePipIcon.new(iv, die_icon_size)
		if rem_idx >= 0:
			rem_copy.remove_at(rem_idx)
			if not active_assigned:
				# Next die to play: crisp die with pulsing blue outer border
				active_assigned = true
				chip.is_active = true
				chip.border_color = COL_BLUE
				chip.bg_color = Color(0.93, 0.97, 1.0)
				chip.pip_color = COL_BLUE
				_active_die_icon = chip
			else:
				# Remaining die: crisp dark navy border + navy pips
				chip.border_color = COL_NAVY
				chip.bg_color = Color.WHITE
				chip.pip_color = COL_NAVY
		else:
			# Used die: faded light grey border + pips
			chip.border_color = Color(0.84, 0.87, 0.91)
			chip.bg_color = Color(0.97, 0.98, 0.99)
			chip.pip_color = Color(0.76, 0.80, 0.85)
		_hud_dice_box.add_child(chip)


func show_title(save: Dictionary, active_match, history: Array) -> void:
	_title_panel.visible = true
	_hud_root.visible = false
	_modal_backdrop.visible = false

	_title_badge_pill.visible = bool(save.get("victory_badge", false))
	_title_continue_btn.visible = active_match != null
	_title_learn_btn.text = "Learn to Play (4 Lessons)  [Done]" if bool(save.get("tutorial_completed", false)) else "Learn to Play (4 Lessons)"
	_title_assist_btn.text = "Assist Indicators: ON" if bool(save.get("assist_indicators", true)) else "Assist Indicators: OFF"
	_title_history_btn.text = "Match History (%d)" % history.size()

	var highest := int(save.get("highest_unlocked_match", 1))
	var completed: Array = save.get("completed_matches", [])
	var base_labels := ["MATCH 1\nNovice", "MATCH 2\nIntermediate", "MATCH 3\nMaster"]
	for i in range(3):
		var m := i + 1
		var b := _title_campaign_btns[i]
		b.disabled = m > highest
		b.text = ("[Done] " if completed.has(m) else "") + base_labels[i]


func show_hud() -> void:
	_title_panel.visible = false
	_hud_root.visible = true


func _load_tight_illustration(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	if tex == null:
		return null
	var img: Image = tex.get_image()
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		var w := img.get_width()
		var h := img.get_height()
		var min_x := w
		var min_y := h
		var max_x := 0
		var max_y := 0
		var found := false
		for y in range(0, h, 2):
			for x in range(0, w, 2):
				var c := img.get_pixel(x, y)
				if c.r < 0.94 or c.g < 0.94 or c.b < 0.94:
					found = true
					if x < min_x: min_x = x
					if y < min_y: min_y = y
					if x > max_x: max_x = x
					if y > max_y: max_y = y
		if found and max_x > min_x and max_y > min_y:
			var pad := 16
			min_x = maxi(0, min_x - pad)
			min_y = maxi(0, min_y - pad)
			max_x = mini(w, max_x + pad)
			max_y = mini(h, max_y + pad)
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2(min_x, min_y, max_x - min_x, max_y - min_y)
			return atlas
	return tex


func _format_banner_bbcode(raw: String, color_lead_teal: bool = true) -> String:
	var escaped := raw.replace("[", "[lb]")
	# Convert inline **bold** markdown to BBCode [b]...[/b] with darker navy color for emphasis
	var regex := RegEx.new()
	regex.compile("\\*\\*([^*]+)\\*\\*")
	var converted := regex.sub(escaped, "[b][color=#0f172a]$1[/color][/b]", true)

	if color_lead_teal:
		# Highlight lead-in label (e.g. "Checker Movement:") in crisp dark teal
		var lead_re := RegEx.new()
		lead_re.compile("^(\\[b\\]\\[color=#0f172a\\])([^\\]]+:)(\\[/color\\]\\[/b\\])")
		if lead_re.search(converted) != null:
			converted = lead_re.sub(converted, "[b][color=#0f766e]$2[/color][/b]", false)
		else:
			var colon_idx := converted.find(":")
			if colon_idx > 0 and colon_idx <= 28 and converted.find("[b]") != 0:
				var prefix := converted.substr(0, colon_idx + 1)
				var rest := converted.substr(colon_idx + 1)
				converted = "[b][color=#0f766e]%s[/color][/b]%s" % [prefix, rest]
	return converted


func update_hud(
	mode_label: String,
	p_pip: int,
	_p_off: int,
	a_pip: int,
	_a_off: int,
	remaining_dice: Array,
	banner_text: String,
	can_roll: bool,
	can_hint: bool,
	can_undo: bool,
	_assist_on: bool,
	sfx_muted: bool,
	music_muted: bool,
	is_player_turn: bool = true,
	thumb_path: String = "",
	rolled_dice: Array = []
) -> void:
	_hud_mode_lbl.text = mode_label
	_hud_turn_dot.add_theme_stylebox_override("panel", _make_style(COL_CORAL if is_player_turn else COL_NAVY, 999, Color.TRANSPARENT, 0, 0, 0, false))
	_hud_turn_lbl.text = "Your Turn" if is_player_turn else "AI Turn"
	_rebuild_dice_pills(remaining_dice, rolled_dice)
	_hud_you_pip_lbl.text = "You %d" % p_pip
	_hud_ai_pip_lbl.text = "AI %d" % a_pip

	_hud_banner_lbl.text = _format_banner_bbcode(banner_text)
	var target_w := (520 if not thumb_path.is_empty() else 380) if is_mobile else (420 if not thumb_path.is_empty() else 300)
	_hud_banner_lbl.custom_minimum_size = Vector2(target_w, 0)
	if thumb_path != _current_banner_thumb_path:
		_current_banner_thumb_path = thumb_path
		if not thumb_path.is_empty() and ResourceLoader.exists(thumb_path):
			_hud_banner_thumb.texture = _load_tight_illustration(thumb_path)
			_hud_banner_thumb_wrap.visible = true
		else:
			_hud_banner_thumb_wrap.visible = false

	_btn_roll.disabled = not can_roll
	_btn_hint.disabled = not can_hint
	_btn_undo.disabled = not can_undo
	_btn_mute.text = "SFX Off" if sfx_muted else "SFX On"
	_btn_music.text = "Music Off" if music_muted else "Music On"


func update_home_board_badge(show_badge: bool, screen_pos: Vector2) -> void:
	if _home_board_badge == null:
		return
	_home_board_badge.visible = show_badge and screen_pos.x > -500.0
	if _home_board_badge.visible:
		_home_board_badge.position = screen_pos - _home_board_badge.size * 0.5


func show_modal(
	subtitle: String,
	title: String,
	body: String,
	primary_text: String,
	secondary_text: String = "",
	image_path: String = ""
) -> void:
	_modal_history_box.visible = false
	_modal_tag_lbl.text = subtitle.to_upper()
	_modal_title_lbl.text = title
	_modal_body_lbl.text = "[center]" + _format_banner_bbcode(body, false) + "[/center]"
	_modal_body_lbl.visible = not body.is_empty()
	_modal_primary_btn.text = primary_text
	_modal_secondary_btn.text = secondary_text
	_modal_secondary_btn.visible = not secondary_text.is_empty()

	if not image_path.is_empty() and ResourceLoader.exists(image_path):
		_modal_image.texture = _load_tight_illustration(image_path)
		_modal_image.visible = true
	else:
		_modal_image.visible = false

	_modal_backdrop.visible = true


func show_history_modal(history: Array) -> void:
	for c in _modal_history_box.get_children():
		c.queue_free()

	_modal_tag_lbl.text = "RECENT MATCHES"
	_modal_title_lbl.text = "Match History"
	_modal_image.visible = false

	if history.is_empty():
		_modal_body_lbl.text = "No completed matches yet. Finish a campaign match to record it here."
		_modal_body_lbl.visible = true
		_modal_history_box.visible = false
	else:
		_modal_body_lbl.visible = false
		_modal_history_box.visible = true
		var count := mini(history.size(), 8)
		for i in range(count):
			var h: Dictionary = history[i]
			var row := _make_label(
				"%s  |  vs %s  |  %d turns  |  Off %d-%d" % [
					String(h.get("result", "loss")).to_upper(),
					String(h.get("opponent_name", "AI")),
					int(h.get("turn_count", 0)),
					int(h.get("player_borne_off", 0)),
					int(h.get("ai_borne_off", 0)),
				],
				12,
				COL_CORAL if String(h.get("result", "")) == "win" else COL_NAVY,
				true
			)
			_modal_history_box.add_child(row)

	_modal_primary_btn.text = "Close"
	_modal_secondary_btn.text = "Clear History" if not history.is_empty() else ""
	_modal_secondary_btn.visible = not history.is_empty()
	_modal_backdrop.visible = true


func hide_modal() -> void:
	_modal_backdrop.visible = false
