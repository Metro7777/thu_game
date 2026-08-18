extends Node
# Dieses Script speichert alle globalen Werte des Spiels,
# also Dinge, die Szenenübergreifend gleich bleiben (wie in einem RPG-Savefile)

# 🧠 PSYCHE SYSTEM
# Wie es Ari grundsätzlich geht (0–100%)
var psyche: float = 23.0

# Psyche-HP = momentaner Zustand in Psyche Battles
# Wird zu Beginn jedes Psyche-Battles auf psyche / 2 gesetzt
var psyche_hp: float = psyche / 2.0

# 💬 CONVICTION SYSTEM (Überzeugungskraft)
# Wie stark Ari in Diskussionen argumentieren kann (0–100)
var conviction_power: float = 50.0

# HP während Argument-Battles – wenn 0, hat Ari das Argument verloren
var conviction_hp: float = 100.0

# 🧍‍♂️ CONFIDENCE (Selbstsicherheit)
# Wirkt wie "Rüstung" in Argument-Battles (reduziert Damage)
# und wie Damage-Boost in Psyche-Battles
var confidence: float = 40.0

# 💰 Geld (vielleicht für Snacks, Items etc)
var money: int = 0

# 🎯 FLAGS – speichern Spielereignisse ("Hat Ari mit Rvlin geredet?")
var flags = {}

# 🧩 Methoden
# -- Flags setzen (Speichert ein Event als "true")
func set_flag(name: String, value: bool = true):
	flags[name] = value

# -- Flag auslesen
func get_flag(name: String) -> bool:
	return flags.get(name, false)

# -- Reset für New Game
func reset():
	psyche = 23.0
	psyche_hp = psyche / 2.0
	conviction_power = 50.0
	conviction_hp = 100.0
	confidence = 40.0
	money = 0
	flags.clear()
