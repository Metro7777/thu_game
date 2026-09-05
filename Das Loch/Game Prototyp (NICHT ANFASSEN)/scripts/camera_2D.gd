extends Camera2D

func _ready():
	make_current()
	position_smoothing_enabled = false
	
	# Bildschirmgröße holen
	var screen_size = get_viewport_rect().size
	
	# 💫 Der legendäre /8 Trick – perfekt mittig
	offset = -screen_size / 8

func _process(_delta):
	# Runde Position → kein Jitter
	global_position = global_position.round()
