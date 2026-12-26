extends RefCounted
class_name WorldPalette

# Residential block, permanent night.
const NIGHT_SKY := Color("101621")
const NIGHT_FILL := Color("889bb8")
const NIGHT_HAZE := Color("44536a")
const OLD_BRICK := Color("724d45")
const DARK_BRICK := Color("583e3a")
const ASPHALT := Color("383d43")
const WINDOW_NIGHT := Color("19232d")
const SODIUM := Color("ffc078")
const STAIR_BULB := Color("e1c791")
const STORE_LIGHT := Color("d0eae8")

# Core art-direction palette from the First Degree style guide.
const COAL := Color("#202225")
const COLD_GREY := Color("#999B90")
const GRIME_GREEN := Color("#505B53")
const STEEL := Color("#353B40")
const FADED_BEIGE := Color("#A49A7E")
const DARK_BROWN := Color("#50443A")
const COLD_WHITE := Color("#C5CECA")
const BURGUNDY := Color("#773538")
const FLAG_NAVY := Color("#35455C")

# Neutral helpers.
const WHITE := Color("#FFFFFF")
const BLACK := Color("#151719")
const CLEAR := Color(0.0, 0.0, 0.0, 0.0)
const EMISSION_NONE := Color(0.0, 0.0, 0.0)

# Surfaces.
const WALL_MAIN := Color("#7E8578")
const WALL_DARK := Color("#616B64")
const WALL_LOWER := Color("#5F6962")
const WALL_TRIM := Color("#2A2F32")
const CEILING_TILE := Color("#34393C")
const FLOOR_TILE := Color("#6B7067")
const FLOOR_TILE_ALT := Color("#626760")
const CARPET_OFFICE := Color("#5A3B3D")
const CARPET_DARK := Color("#444B45")
const CONCRETE := Color("#666B68")
const WOOD := Color("#5A4C40")
const WOOD_LIGHT := Color("#756451")
const WOOD_DARK := Color("#3F352D")
const DOOR_WOOD := Color("#4B3F35")
const DOOR_GLASS := Color("#5E6B68")
const METAL := Color("#4B5256")
const METAL_DARK := Color("#2B3135")
const METAL_LIGHT := Color("#7B8283")
const CHROME := Color("#9AA09E")
const PLASTIC_DARK := Color("#24282A")
const PLASTIC_BEIGE := Color("#8F8A78")
const PLASTIC_BEIGE_DARK := Color("#6F6B5D")
const CERAMIC := Color("#B8BDB4")
const PAPER := Color("#C5CECA")
const PAPER_AGED := Color("#A49A7E")
const PAPER_SHADE := Color("#8E8977")
const INK := Color("#1E2222")
const CORK := Color("#6A5239")
const CARDBOARD := Color("#8B7B5F")
const CASE_FILE_TAN := Color("#B09760")
const GUM_WRAPPER := Color("#6E9A87")
const BRANDY := Color("#AD5920")
const FABRIC_SOFA := Color("#454D44")
const FABRIC_CUSHION := Color("#555E53")
const CURTAIN_BLIND := Color("#8D9288")
const VENDING_BODY := Color("#3B4245")
const VENDING_GLOW := Color("#9CB9B4")
const WATER_BOTTLE := Color(0.55, 0.68, 0.72, 0.45)
const GLASS_TINT := Color(0.66, 0.74, 0.72, 0.22)
const SCREEN_ON := Color("#7FA39E")
const SCREEN_OFF := Color("#262B2B")
const RUBBER_MAT := Color("#2C3031")
const OVERCAST_SKY := Color("#7C8A8E")
const PLANT_POT := Color("#5A4A3E")
const PLANT_LEAF := Color("#556149")
const PLANT_LEAF_DRY := Color("#6B6745")

# Accents and signage.
const ACCENT_RED := Color("#773538")
const ACCENT_RED_BRIGHT := Color("#A34E4E")
const WARNING_RED := Color("#8C3B3B")
const EXTINGUISHER_RED := Color("#7C3438")
const PLATE_BG := Color("#202225")
const PLATE_BORDER := Color("#999B90")
const SIGN_TEXT := Color("#C5CECA")
const SIGN_MUTED := Color("#999B90")
const SIGN_WARM := Color("#A49A7E")

# Emissives and light sources.
const EMISSION_FLUORESCENT := Color("#D3E0DA")
const EMISSION_TUBE_OFF := Color("#3A4140")
const EMISSION_WARM := Color("#F0C58F")
const EMISSION_DESK_LAMP := Color("#F2CFA0")
const EMISSION_CRT := Color("#7FA8A2")
const EMISSION_CRT_DIM := Color("#40595A")
const EMISSION_EXIT := Color("#8E3F40")
const EMISSION_LED_RED := Color("#B24A47")
const EMISSION_LED_GREEN := Color("#7D9A78")
const LIGHT_FLUORESCENT := Color("#C3D3CE")
const LIGHT_FLUORESCENT_DIM := Color("#9FB0AD")
const LIGHT_WARM := Color("#F0BE85")
const LIGHT_DESK := Color("#FFD7A0")
const LIGHT_CRT := Color("#8BB4AE")
const LIGHT_INTERROGATION := Color("#EAD6B2")
const LIGHT_DAYLIGHT := Color("#AFC0C8")
const LIGHT_EXIT := Color("#C0605C")

# Environment.
const ENV_BACKGROUND := Color("#090B0C")
const ENV_AMBIENT := Color("#8E9E9C")
const ENV_FOG := Color("#111617")
const FOG_VOLUME := Color("#1A2022")

# Grayscale texture multipliers.
const TEX_HI := Color(0.96, 0.96, 0.96)
const TEX_MID := Color(0.84, 0.84, 0.84)
const TEX_LOW := Color(0.66, 0.66, 0.66)
const TEX_DEEP := Color(0.5, 0.5, 0.5)

# Muted prop colors.
const VENDING_PRODUCTS := [
	Color("#6E4B3E"), Color("#8A7A4A"), Color("#4F6350"),
	Color("#46586A"), Color("#6A5568"), Color("#7D7460"),
]
const BINDER_COLORS := [
	Color("#6B3D3E"), Color("#8F8770"), Color("#4E5B52"),
	Color("#3F494E"), Color("#756451"), Color("#5A6C72"),
]
const NOTE_COLORS := [
	Color("#C5CECA"), Color("#A49A7E"), Color("#8E8977"),
	Color("#9BA39A"), Color("#B5AE98"),
]


static func with_alpha(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, alpha)
