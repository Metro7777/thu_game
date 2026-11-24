extends Node

# Physical Stats
var hp: int = 20
var max_hp: int = 20

# Mental Stats
var apathy: float = 0.0
var fatalism: float = 0.0
var social: float = 0.0
var stoicism: float = 0.0
var conformism: float = 0.0

# Argument Battle Stats
var conviction: float = 100.0
var ego: float = 0.0
var battle_spark: float = 0.0

# True: Mutter erhaelt spaeter zusaetzliche
# Argumente; Supermarkt-Items sind schwieriger versteckt.
var mother_signal_b := false
var mother_waited := false
var mother_help_refused := false
