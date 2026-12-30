extends RefCounted

# Named resources are shared by both locations. Array order defines shelf order.
const SWITCHYARD_COLA := preload("res://data/products/switchyard_cola.tres")
const LAKE_RELAY_LEMON := preload("res://data/products/lake_relay_lemon.tres")
const RATTLECAP_SALTED := preload("res://data/products/rattlecap_salted.tres")
const KILN_RYE_CHIP := preload("res://data/products/kiln_rye_chip.tres")
const PENNYDOCK_OAT := preload("res://data/products/pennydock_oat.tres")
const COALFALL_CHERRY := preload("res://data/products/coalfall_cherry.tres")
const NIGHT_FERRY_RYE := preload("res://data/products/night_ferry_rye.tres")
const HARROW_BELL_LAGER := preload("res://data/products/harrow_bell_lager.tres")
const FENWICK_VALE_SILVER := preload("res://data/products/fenwick_vale_silver.tres")
const TROLLEY_JACK_BBQ := preload("res://data/products/trolley_jack_bbq.tres")
const RATTLECAP_HONEY := preload("res://data/products/rattlecap_honey.tres")
const SWITCHYARD_DIET := preload("res://data/products/switchyard_diet.tres")
const NORTH_CINDER_CLASSIC := preload("res://data/products/north_cinder_classic.tres")
const NORTHMINT_MENTHOL := preload("res://data/products/northmint_menthol.tres")

const TOBACCO := [NORTH_CINDER_CLASSIC, FENWICK_VALE_SILVER]
const COUNTER := [NORTHMINT_MENTHOL]
const SNACKS := [RATTLECAP_SALTED, KILN_RYE_CHIP, TROLLEY_JACK_BBQ, PENNYDOCK_OAT, RATTLECAP_HONEY]
const SOFT_DRINKS := [SWITCHYARD_COLA, LAKE_RELAY_LEMON, COALFALL_CHERRY, SWITCHYARD_DIET]
const COOLER := SOFT_DRINKS + [HARROW_BELL_LAGER]
const BOTTLES := [NIGHT_FERRY_RYE, HARROW_BELL_LAGER]

# Bottom to top. Each slot is checked again when building the machine.
const RPD_ROWS := [
	[SWITCHYARD_COLA, LAKE_RELAY_LEMON, COALFALL_CHERRY, SWITCHYARD_DIET],
	[KILN_RYE_CHIP, PENNYDOCK_OAT, KILN_RYE_CHIP, PENNYDOCK_OAT],
	[RATTLECAP_SALTED, TROLLEY_JACK_BBQ, RATTLECAP_HONEY, TROLLEY_JACK_BBQ],
	[TROLLEY_JACK_BBQ, RATTLECAP_HONEY, PENNYDOCK_OAT, RATTLECAP_SALTED],
]
