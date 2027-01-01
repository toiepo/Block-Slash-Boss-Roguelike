class_name TerrainDrawHelper
extends RefCounted

## Draws the 7 decoupled TerrainGrid tile indicators underneath cells on the 8x8 board.


static func draw_terrain(canvas: CanvasItem, grid: TerrainGrid, grid_rect: Rect2, cell_size: float) -> void:
	if grid == null: return
	for y in range(Bitboard64.BOARD_SIZE):
		for x in range(Bitboard64.BOARD_SIZE):
			var t: int = grid.get_tile(x, y)
			if t == TerrainGrid.Tile.NONE: continue
			var r := Rect2(grid_rect.position + Vector2(x, y) * cell_size, Vector2(cell_size, cell_size)).grow(-3.0)
			var c: Vector2 = r.get_center()
			match t:
				TerrainGrid.Tile.CRACKED_STONE:
					canvas.draw_rect(r, Color(0.72, 0.62, 0.46, 0.22), true)
					canvas.draw_line(r.position + Vector2(6, 6), r.end - Vector2(8, 8), Color(0.92, 0.80, 0.56, 0.55), 1.8)
				TerrainGrid.Tile.FROST_TILE:
					canvas.draw_rect(r, Color(0.32, 0.82, 0.98, 0.25), true)
					canvas.draw_rect(r, Color(0.62, 0.92, 1.0, 0.68), false, 2.0)
				TerrainGrid.Tile.FORGE_TILE:
					canvas.draw_rect(r, Color(0.98, 0.42, 0.14, 0.30), true)
					canvas.draw_rect(r, Color(1.0, 0.62, 0.22, 0.82), false, 2.2)
				TerrainGrid.Tile.SPORE_TILE:
					canvas.draw_arc(c, cell_size * 0.28, 0.0, TAU, 14, Color(0.56, 0.96, 0.38, 0.72), 2.2)
					if grid.spore_age[Bitboard64.bit_index(x, y)] >= 1:
						canvas.draw_circle(c, 4.5, Color(0.84, 1.0, 0.42, 0.85))
				TerrainGrid.Tile.QUICKSAND:
					canvas.draw_rect(r, Color(0.92, 0.72, 0.22, 0.20), true)
					canvas.draw_line(c + Vector2(-7, -4), c + Vector2(0, 5), Color(0.98, 0.82, 0.32, 0.7), 2.0)
					canvas.draw_line(c + Vector2(7, -4), c + Vector2(0, 5), Color(0.98, 0.82, 0.32, 0.7), 2.0)
				TerrainGrid.Tile.VOID_PORTAL:
					canvas.draw_arc(c, cell_size * 0.32, 0.0, TAU, 18, Color(0.76, 0.48, 1.0, 0.92), 3.0)
					canvas.draw_circle(c, cell_size * 0.14, Color(0.32, 0.12, 0.56, 0.8))
				TerrainGrid.Tile.GOLD_CHEST:
					canvas.draw_rect(r.grow(-2.0), Color(0.98, 0.82, 0.18, 0.45), true)
					canvas.draw_rect(r.grow(-2.0), Color(1.0, 0.94, 0.48, 0.95), false, 2.5)
					canvas.draw_circle(c, 4.0, Color(1.0, 0.98, 0.72, 0.95))
				TerrainGrid.Tile.OBSIDIAN_TILE:
					canvas.draw_rect(r, Color(0.75, 0.24, 0.92, 0.30), true)
					canvas.draw_rect(r, Color(1.0, 0.42, 0.56, 0.85), false, 2.2)
					var d: float = cell_size * 0.20
					canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)]), Color(1.0, 0.52, 0.64, 0.72))
