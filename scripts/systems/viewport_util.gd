class_name ViewportUtil
## Visible playfield in world coordinates (bug fix 2026-12-08).
##
## The game runs stretch mode `canvas_items` + aspect `expand` on a
## 1280x720 base, and the GameCamera sits at the base centre (640, 360).
## So on any non-16:9 display the visible WORLD rect is centred on the
## camera, NOT anchored at (0, 0):
##   - `get_visible_rect().size` is the visible SIZE in canvas units
##     (e.g. 1440x720 on Ben's 2:1 phone) — but its origin is (0, 0).
##   - `get_viewport_rect().size` is the WINDOW size in pixels
##     (e.g. 2048x1024 on that phone) — a different unit entirely.
## Clamping or spawning against either size as if (0, 0) were the
## screen's top-left corner lets objects drift off-screen: on a 2:1
## phone the visible world x-range is [-80, 1360] while the old player
## clamp allowed x up to 1404 — the 72 px ship vanished entirely past
## the right edge. At 20:9 it was 124 px past; in portrait the bottom
## was ~740 px off. At exactly 16:9 the bug is invisible, which is why
## every VM check passed.
## Every clamp / spawn / despawn in gameplay must use this rect.

static func visible_world_rect(vp: Viewport) -> Rect2:
	var size := vp.get_visible_rect().size
	var center := Vector2(size.x * 0.5, size.y * 0.5)
	var cam := vp.get_camera_2d()
	if cam != null:
		# Screen centre in world coordinates (camera position + shake
		# offset). Falls back to the size-based centre when no camera
		# is current yet (very early boot).
		center = cam.get_screen_center_position()
	return Rect2(center - size * 0.5, size)
