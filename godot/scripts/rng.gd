extends RefCounted
## FmrRng — Mulberry32 可播种随机数（与 web/tools/sim.js 逐位一致）
## 用法：
##   var rng := FmrRngScript.new(seed)
##   var rngc := Callable(rng, "next")   # 作为 Callable 注入引擎函数
## 校验基准（seed=5000）：0.02629107586108148, 0.4756804835051298, 0.9059161539189517, ...

var a := 0


func _init(seed: int) -> void:
	# seed >>> 0：截为 uint32 位模式
	a = seed & 0xFFFFFFFF


## ToInt32：低 32 位按补码解释
static func i32(x: int) -> int:
	x &= 0xFFFFFFFF
	return x - 0x100000000 if x >= 0x80000000 else x


## ToUint32：保留低 32 位（0..2^32-1）
static func u32(x: int) -> int:
	return x & 0xFFFFFFFF


## 无符号右移 x >>> n
static func ushr(x: int, n: int) -> int:
	return (x & 0xFFFFFFFF) >> n


## Math.imul：32 位乘法（结果为 int32 补码）
static func imul32(x: int, y: int) -> int:
	var x_lo := x & 0xFFFF
	var x_hi := x >> 16
	var y_lo := y & 0xFFFF
	var y_hi := y >> 16
	var mid := (x_lo * y_hi + x_hi * y_lo) & 0xFFFF
	return i32(x_lo * y_lo + (mid << 16))


func next() -> float:
	a = u32(a + 0x6D2B79F5)
	var t := imul32(i32(a ^ ushr(a, 15)), i32(1 | a))
	t = i32(i32(t + imul32(i32(t ^ ushr(t, 7)), i32(61 | t))) ^ t)
	return float(u32(t ^ ushr(t, 14))) / 4294967296.0
