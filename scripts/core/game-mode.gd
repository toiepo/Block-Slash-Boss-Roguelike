class_name GameMode
extends RefCounted

## Shared scene-navigation mode state for Dual-Mode (Boss Challenge vs Endless).

enum Mode {
	BOSS_CHALLENGE = 0,
	ENDLESS = 1,
}

static var current_mode: int = Mode.BOSS_CHALLENGE
static var start_fresh_requested: bool = false
