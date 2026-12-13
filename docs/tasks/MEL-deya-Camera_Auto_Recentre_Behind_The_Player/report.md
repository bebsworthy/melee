## Result
With the look stick or mouse at rest for 0.8 s, the free camera drifts behind the run at up to 50°/s. In a curve it follows, and with the stick back up it is already behind the player. Look input or a lock stops it at once. Values are in F4 under Auto-recentre, with an on / off switch; F1 shows the drift rate.

## Decisions
### A turn rate, not a spring to "behind"
Movement is camera-relative, so holding the stick sideways keeps the run 90° off the view however fast the camera turns: the result is a wide circle (about 4.8 m radius at run speed), not a camera that snaps behind. A faster rate tightens the circle. Undo cost: low (`auto_yaw_speed`). Source: my call.

### No drift running at the camera
Past sideways the rate fades to 0 at 150°, so backing off from an enemy doesn't whip the view round. Undo cost: low (`auto_back`). Source: my call.

### Same delay for mouse and stick
Undo cost: low. Source: my call.

## Left out
- Pitch is never recentred.
- Rolls and swings don't turn the camera.

## Checked
- Unit tests `camera_follow_test.gd`; smoke `_smoke_camera` (still in the delay, 50°/s running sideways, stopped by look input, 0° from behind after the curve, still running at the camera and standing).
- Not checked: feel. That needs your playtest.
