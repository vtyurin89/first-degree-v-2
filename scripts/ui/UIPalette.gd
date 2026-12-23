extends RefCounted
class_name UIPalette

const OS_FRAME := Color("252a2b")
const OS_BAR := Color("303c46")
const OS_TAB := Color("546370")
const OS_DESK := Color("aab8c1")
const OS_PAPER := Color("c9d3d8")
const OS_HOVER := Color("dee5e5")
const OS_LINE := Color("778994")
const OS_INK := Color("23313c")
const OS_MUTED := Color("435564")
const OS_LIGHT := Color("e1e6e7")
const OS_ALERT := Color("75484e")
const OS_POWER := Color("b3d4af")
const OS_FOLDER := Color("d1bf99")
const OS_EDGE := Color("756b54")

const BG_DEEP := Color(0.031, 0.031, 0.039)
const BG_PANEL := Color(0.071, 0.071, 0.078)
const BG_BAR := Color(0.102, 0.102, 0.114)
const OVERLAY := Color(0.0, 0.0, 0.0, 0.86)

const TEXT := Color(0.820, 0.808, 0.784)
const TEXT_DIM := Color(0.525, 0.514, 0.494)
const TEXT_FAINT := Color(0.337, 0.325, 0.310)
const WHITE := Color(0.929, 0.922, 0.902)
const GREY := Color(0.561, 0.549, 0.525)
const GREY_LINE := Color(0.227, 0.220, 0.208)

const SELECTED_BG := Color(0.800, 0.788, 0.765)
const SELECTED_TEXT := Color(0.047, 0.047, 0.051)

const RED := Color(0.698, 0.133, 0.122)
const RED_BRIGHT := Color(0.851, 0.224, 0.204)
const RED_DIM := Color(0.420, 0.102, 0.094)

const DISCOVERY_ACCENT := Color(0.878, 0.663, 0.267)

const PORTRAIT_TOP := Color("4B535B")
const SPEECH := Color("E0DFDC")
const THOUGHT := Color("9DAFC2")
const SPEECH_LABEL := Color("A6ABAE")
const THOUGHT_LABEL := Color("8396A9")
const DIALOGUE_BG := Color(0.05, 0.05, 0.07, 0.9)
const DIALOGUE_EDGE := Color(0.3, 0.28, 0.25, 0.8)
const DIALOGUE_HINT := Color(0.7, 0.7, 0.7, 0.85)
const DIALOGUE_UNNAMED := Color(0.3, 0.3, 0.32)
const INTERROGATION_BG := Color(0.04, 0.04, 0.055)
const STATUS_BG := Color(0.08, 0.08, 0.1, 0.95)
const CHAPTER := Color(0.85, 0.75, 0.5)
const LOG_FADED := Color(0.95, 0.85, 0.5, 0.0)
const TACTIC_BG := Color(0.06, 0.06, 0.09, 0.92)
const TACTIC_EDGE := Color(0.55, 0.45, 0.2, 0.9)
const TACTIC_TEXT := Color(0.9, 0.78, 0.45)
const CLUE_BURST := Color(0.35, 0.9, 1.0)
const CLUE_FLASH := Color(0.6, 0.95, 1.0, 0.28)
const MILESTONE_FLASH := Color(0.95, 0.78, 0.25, 0.5)
const LINK_DEFAULT_COLOR := "#e6d6bf"
const LINK_HOVER_COLOR := "#f2feff"
const LINK_DEFAULT_OUTLINE := "#3a2a1c"
const LINK_HOVER_OUTLINE := "#38bdf8"
const LINK_USED_COLOR := "#7c8087"
const PORTRAIT_BOTTOM := Color("30363C")
const PORTRAIT_BORDER := Color("626970")
const WELLER_ACCENT := Color("386568")
const WELLER_NAME := Color("8DB2B5")
const WELLER_MUTED := Color("49666A")
const CHARACTER_NAME_COLORS := {"weller": WELLER_NAME}
const CHARACTER_ACCENTS := {"weller": WELLER_ACCENT}

const MENU_BACKGROUND := BG_DEEP
const MENU_PAUSE_DIM := Color(BG_DEEP, 0.67)
const MENU_TITLE := Color("eeeef0")
const MENU_TEXT := Color("d0d4d7")
const MENU_SELECTED := Color("f4f7f5")
const MENU_DISABLED := Color("82878e")
const MENU_CURSOR := MENU_SELECTED
const VHS_RED := Color("ff5444")
const VHS_BLUE := Color("4774ff")
const VHS_NOISE := Color("dee5ff")
const MENU_SMOKE := Color("c9d5e6")
const MENU_EMBER := Color("ff6030")

const DESK_BASE := Color("393D42")
const DESK_SHADE := Color("25282D")
const DESK_LIGHT := Color("484C51")
const DESK_WEAR := Color("555960")
const DESK_STAIN := Color("251F1A")
const DESK_SHADOW := Color("0c0d10")
const DESK_HINT := Color("b4b8bc")
const CASE_INK := Color("35342F")
const CASE_SECONDARY := Color("655D50")
const CASE_STAMP := Color("913E38")
const CASE_PEN := Color("344467")
const CASE_PHOTO := Color("AAA99D")
const CASE_PRINT := Color("F5F0E4")
const DESK_TOOLTIP := Color(BG_DEEP, .88)
const TASK_PAPER := Color("D9CD89")
const TASK_INK := Color("343A43")
const TASK_PEN := Color("792E39")
const CLEAR := Color.TRANSPARENT

const NOTEBOOK_PAPER := Color(0.86, 0.82, 0.72)
const NOTEBOOK_INK := Color(0.16, 0.12, 0.09)
const NOTEBOOK_EDGE := Color(0.42, 0.35, 0.26)
const NOTEBOOK_RULE := Color(0.5, 0.42, 0.32, 0.6)
const NOTEBOOK_EMPTY := Color(0.36, 0.29, 0.22)
const NOTEBOOK_BODY := Color(0.28, 0.23, 0.18)
const NOTEBOOK_HOLE := Color(0.34, 0.33, 0.35)
const NOTEBOOK_LIE := Color(0.72, 0.18, 0.16)
const NOTEBOOK_FACT := Color(0.2, 0.48, 0.22)
const NOTEBOOK_DISCREPANCY := Color(0.72, 0.38, 0.12)
const NOTEBOOK_HYPOTHESIS := Color(0.62, 0.48, 0.1)


static func with_alpha(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, alpha)


static func html(color: Color) -> String:
	return "#" + color.to_html(false)


static func make_style(bg: Color, border_color: Color = Color(0, 0, 0, 0), border_width: int = 0, radius: int = 2, margin: int = 16) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border_color
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(margin)
	return style
