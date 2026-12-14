class_name DriveInput
extends RefCounted
## Single place where "what the player wants the vehicle to do" lives.
## Touch UI, keyboard (desktop testing) and - later - AI drivers all write into one of these.

var steer: float = 0.0       # -1 (left) .. +1 (right)
var throttle: float = 0.0    # 0..1 (gas pedal)
var brake: float = 0.0       # 0..1
var reverse: bool = false    # reverse gear engaged (toggle, like the original game)
var horn: bool = false
