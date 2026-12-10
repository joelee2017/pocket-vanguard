class_name InterceptMath
extends RefCounted
## 二次方程式提前量預判工具（Quadratic Intercept）
## 求解 |(P_t - P_s) + V_t * t| = s * t  =>  a*t^2 + b*t + c = 0


## 回傳從 shooter_pos 射向攔截點的單位向量；若無解則直接瞄準 target_pos。
static func solve_direction(
	shooter_pos: Vector2,
	bullet_speed: float,
	target_pos: Vector2,
	target_vel: Vector2
) -> Vector2:
	var d := target_pos - shooter_pos
	if d.length_squared() < 0.0001:
		return Vector2.RIGHT

	var a := target_vel.dot(target_vel) - bullet_speed * bullet_speed
	var b := 2.0 * d.dot(target_vel)
	var c := d.dot(d)

	var t := -1.0
	if absf(a) < 0.0001:
		# 彈速與目標速相等：退化為線性 b*t + c = 0
		if absf(b) > 0.0001:
			var t_lin := -c / b
			if t_lin > 0.0:
				t = t_lin
	else:
		var disc := b * b - 4.0 * a * c
		if disc >= 0.0:
			var sqrt_d := sqrt(disc)
			var t1 := (-b - sqrt_d) / (2.0 * a)
			var t2 := (-b + sqrt_d) / (2.0 * a)
			if t1 > 0.0 and t2 > 0.0:
				t = minf(t1, t2)
			elif t1 > 0.0:
				t = t1
			elif t2 > 0.0:
				t = t2

	var aim_pos := target_pos + target_vel * t if t > 0.0 else target_pos
	var dir := aim_pos - shooter_pos
	return dir.normalized() if dir.length_squared() > 0.0001 else d.normalized()
