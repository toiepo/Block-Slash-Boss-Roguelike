class_name DragDropController
extends Control

## Overlay handling single-finger piece dragging with 1.75-cell upward Touch Offset and return tween.

signal piece_dropped(slot_id: int, piece: BlockPiece, gx: int, gy: int)
signal drag_cancelled(slot_id: int)

const TOUCH_OFFSET_CELLS: float = 1.75

var board_view: BoardView = null
var relic_manager: RelicManager = null
var endless_skin_id: String = ""

var _is_dragging: bool = false
var _is_returning: bool = false
var _slot_id: int = -1
var _piece: BlockPiece = null
var _return_origin_global := Vector2.ZERO
var _draw_origin_global := Vector2.ZERO
var _slash_context: Dictionary = {}
var _combo_streak: int = 0
var _return_tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func is_busy() -> bool:
	return _is_dragging or _is_returning


func start_drag(
	slot_id: int,
	piece: BlockPiece,
	pointer_global: Vector2,
	return_origin_global: Vector2,
	slash_context: Dictionary,
	combo_streak: int
) -> void:
	if piece == null or board_view == null:
		return
	if _return_tween != null and _return_tween.is_valid():
		_return_tween.kill()
		_is_returning = false
		var prev_slot: int = _slot_id
		_slot_id = -1
		drag_cancelled.emit(prev_slot)

	_slot_id = slot_id
	_piece = piece
	_return_origin_global = return_origin_global
	_slash_context = slash_context
	_combo_streak = combo_streak
	_is_dragging = true
	_is_returning = false
	_update_pointer(pointer_global)


func _input(event: InputEvent) -> void:
	if not _is_dragging:
		return
	if event is InputEventMouseMotion:
		_update_pointer(event.global_position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_finish_drag()
		get_viewport().set_input_as_handled()


func _update_pointer(pointer_global: Vector2) -> void:
	if board_view == null or _piece == null:
		return
	var cell_px: float = board_view.get_cell_size()
	var lifted_center := pointer_global - Vector2(0.0, TOUCH_OFFSET_CELLS * cell_px)
	_draw_origin_global = lifted_center - Vector2(_piece.width, _piece.height) * (cell_px * 0.5)

	var grid_rect: Rect2 = board_view.get_grid_rect()
	var board_global_rect := Rect2(board_view.global_position + grid_rect.position, grid_rect.size)
	if board_global_rect.grow(cell_px * 0.85).has_point(lifted_center):
		var origin: Vector2i = board_view.screen_to_grid_origin(lifted_center, _piece)
		board_view.update_hover_preview(_piece, origin.x, origin.y, _combo_streak, _slash_context, relic_manager)
	else:
		board_view.clear_hover_preview()
	queue_redraw()


func _finish_drag() -> void:
	_is_dragging = false
	var drop_slot: int = _slot_id
	var drop_piece: BlockPiece = _piece
	if board_view != null and board_view.has_valid_preview():
		var origin: Vector2i = board_view.get_preview_origin()
		board_view.clear_hover_preview()
		_piece = null
		_slot_id = -1
		queue_redraw()
		piece_dropped.emit(drop_slot, drop_piece, origin.x, origin.y)
		return

	if board_view != null:
		board_view.clear_hover_preview()
	_is_returning = true
	_return_tween = create_tween()
	_return_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_return_tween.tween_method(func(v: Vector2) -> void: _draw_origin_global = v; queue_redraw(), _draw_origin_global, _return_origin_global, 0.16)
	_return_tween.finished.connect(func() -> void:
		_is_returning = false
		_piece = null
		_slot_id = -1
		queue_redraw()
		drag_cancelled.emit(drop_slot)
	)


func _draw() -> void:
	if _piece == null or board_view == null:
		return
	var local_origin: Vector2 = _draw_origin_global - global_position
	var cell_px: float = board_view.get_cell_size() if _is_dragging else board_view.get_cell_size() * 0.85
	if not endless_skin_id.is_empty(): BlockSkinPainter.draw_piece(self, _piece, local_origin, cell_px, endless_skin_id, 0.94)
	else: CellDrawHelper.draw_piece(self, _piece, local_origin, cell_px, 0.92)
