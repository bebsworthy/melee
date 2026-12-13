## Rules
- Free camera only (no lock, no lock-press recentre running, no panel open). After `auto_delay` s without look input (stick or mouse), while the stick moves the body on foot or in the air, the yaw drifts toward the travel direction. Any look input stops it at once and restarts the delay; so does a lock.
- Rate: `auto_yaw_speed` × sin(angle to the travel) × pace (speed / run speed). Nothing within `auto_deadzone` of straight ahead; past sideways it fades to 0 at `auto_back`, so running at the camera never whips it round. Eased with `auto_ease`.
- The stick is camera-relative, so holding it sideways runs a wide circle (radius = speed / rate, about 4.8 m); with the stick back up, the camera is already behind.
- Travel is the achieved velocity: pushing into a wall doesn't turn the camera. Actions (rolls, swings) don't either. Pitch is left alone.

## Values (`data/tuning/camera_tuning.tres`, F4)
`auto_recentre` on, `auto_delay` 0.8 s, `auto_yaw_speed` 50°/s, `auto_ease` 0.25 s, `auto_deadzone` 4°, `auto_back` 150°.

## Code
`CameraFollow` (pure: `offset`, `rate`), `CameraRig._auto_recentre` / `auto_enabled` (off in scripted runs, which steer by the camera), `Player.camera_travel()`. F1: `auto ±N°/s` after the camera's angles.

## Tests
`tests/camera/camera_follow_test.gd`; smoke `_smoke_camera`: still during the delay, then the rate within 20%, stopped by look input, behind the run after the curve, still running at the camera and standing.
