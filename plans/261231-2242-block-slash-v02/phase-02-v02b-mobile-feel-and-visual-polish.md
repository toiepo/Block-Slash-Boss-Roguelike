# Phase 02 (v0.2b): Mobile Feel & Visual Polish

## Context Links
- Overview: [plan.md](./plan.md)
- Previous: [phase-01-v02a-core-roguelike-run.md](./phase-01-v02a-core-roguelike-run.md)

## Overview
- **Priority:** Medium
- **Status:** pending
- **Description:** Elevate the visual craft and tactile game feel on Android/iOS without modifying core logic in `scripts/core/`.

## Planned Scope
- Custom Godot `Theme`, 9-slice `StyleBoxFlat`/`StyleBoxTexture`, crisp mobile font with outline/shadow (`LabelSettings`).
- `GPUParticles2D` bursts on line clears, slash sparks, shield blocks, heals, and Boss slams.
- 2D `.gdshader` effects (glowing slash trail, Boss white-hit flash, screen-shake pulse on Boss slam).
- Floating damage/shield/heal numbers with squash-and-stretch `Tween`s and Boss idle/attack silhouette animations.
- Mobile UX: `Input.vibrate_handheld(ms)` Haptics (toggleable) + `DisplayServer.get_display_safe_area()` notch/gesture-bar padding.
- Dedicated **Block Slash** app icon & splash screen for Android APK export.
- In-game event banner differentiating `BOSS TẤN CÔNG!`, `KẸT MẢNH 2!`, `KẸT BÀN!`, `KHÓA TRỤC CẮT!`.
