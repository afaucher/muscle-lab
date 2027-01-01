extends TestCase
## Heads are not all at one height, and do not hold still: demons come in different sizes that still fit every doorway, and the neck wanders
## within its limits but holds still for a blow.

const STAGE := preload("res://scripts/stage.gd")
const CROWN := 1.78      # the top of the head of one at 100%, standing straight (m)
const DOORWAY := 2.19    # the lowest opening they come through (world/dockyard.gd)


func setup() -> void:
	check(STAGE.SIZES.y - STAGE.SIZES.x >= 0.25, "sizes differ enough to see")
	check(STAGE.SIZES.y * CROWN < DOORWAY, "the tallest fits through a doorway")
	check(STAGE.USUAL.x >= STAGE.SIZES.x and STAGE.USUAL.y <= STAGE.SIZES.y, "the usual sizes are among them")
	var gait := Menace.Gait.new()
	var low := Vector3.INF
	var high := -Vector3.INF
	var t := 0.0
	while t < 60.0:
		gait._neck(t, 0.02, false)
		low = low.min(gait.neck)
		high = high.max(gait.neck)
		t += 0.02
	for i in 3:
		check(low[i] >= Menace.Gait.NECK[0][i] and high[i] <= Menace.Gait.NECK[1][i], "the neck stays within its limits (%d)" % i)
		check(high[i] - low[i] > 0.4, "the neck moves (%d)" % i)
	for i in 100:
		gait._neck(t, 0.02, true)
	check(gait.neck.length() < 0.01, "the neck holds still for a blow")
	finish()
