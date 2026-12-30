extends RefCounted
## Ephemeral explicit opt-in. Never writes the settings or any career slot.
## A match consumes the request exactly once; a career match always declines it.
static var pending:=false
static func arm()->void:
	pending=true
static func clear()->void:
	pending=false
static func consume(career_active:bool)->bool:
	var enabled:=pending and not career_active
	pending=false
	return enabled
