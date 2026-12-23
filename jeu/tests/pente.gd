extends HeightField
# pente parfaite pour les mesures : inclinaison en degrés vers +z, ondulations facultatives (creux, longueur), sans zone de bosses
var tilt := 0.0
var amp := 0.0
var wave := 12.0
func _init() -> void:
	var f := FileAccess.open("user://plan.f32", FileAccess.WRITE); f.store_buffer(PackedFloat32Array([0, 0, 0, 0]).to_byte_array()); f.close(); super("user://plan.f32", 2, 4096.0)
func base(_x: float, z: float) -> float: return -z * tan(deg_to_rad(tilt))
func bump(_x: float, z: float) -> float: return amp * (0.5 - 0.5 * cos(z * TAU / wave))
func bumpy(_x: float, _z: float) -> float: return 0.0
func height(x: float, z: float) -> float: return base(x, z) + bump(x, z)
