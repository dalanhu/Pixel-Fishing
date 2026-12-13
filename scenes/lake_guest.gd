extends Node2D

# 湖面和纪念册共用的像素图案，以水面中央为原点。
const COLORS := {
	"#": Color("#282536"), "o": Color("#dc763c"), "y": Color("#ffcc48"),
	"w": Color("#fff3cb"), "a": Color("#69cdcf"), "s": Color("#34737f"),
	"b": Color("#955236"), "t": Color("#f1b06a"), "p": Color("#f47b72"),
}
const PIXELS := [
	[
		".......####.....", ".......#oo#.....", "......######....", "......#waa#.....",
		"......#was#.....", ".....##was##....", "....#wwaaaas#...", "....#waooaas#...",
		"....#wwwwwws#...", "....#wwppwws#...", "....#wwwwwws#...", "....#aaaaass#...",
		"....#assssss#...", ".....#######....",
	],
	[
		"................", "..###......###..", ".#bbb######bbb#.", ".#btbbbbbbbbtb#.",
		"..#bbbbbbbbbb#..", ".#bbttbbbbttbb#.", ".#bt##tttt##tb#.", ".#bt##t##t##tb#.",
		".#bttww##wwttb#.", ".#btwww##wwwtb#.", "..#btwwwwwwtb#..", "...#bbttttbb#...",
		"..#bb#tttt#bb#..", "..############..",
	],
	[
		".....##.........", "....#yy#####....", "...#yyyyyyyy#...", "...#yyyyy##yy#..",
		"...#yyyyy##yy##.", "...#yyyypyyoooo#", "....#yyyyy####..", ".##.#yyyyyy#....",
		".#y#yyyyyyyy#...", ".#yywwwwyyyyy#..", "..#ywyyyywyyy#..", "..#yywwwwyyy#...",
		"...#yyyyyyy#....", "....#######.....",
	],
]

var event := -1
var clock := 0.0


## 奇遇未领取期间上下浮动，时间单位为秒。
func _process(delta: float) -> void:
	if event < 0 or not is_visible_in_tree():
		return
	clock += delta
	queue_redraw()


## 让角色、倒影和水纹以不同的幅度起伏。
func _draw() -> void:
	if event < 0:
		return
	var waves := roundi(sin(clock * 3.0) * 2.0)
	var picture: Array = PIXELS[event]
	for row in range(picture.size()):
		for column in range(picture[row].length()):
			var pixel: String = picture[row][column]
			if pixel != ".":
				draw_rect(Rect2(column - 8, row - 14 + waves, 1, 1), COLORS[pixel])
	draw_rect(Rect2(-11 - waves, 0, 22 + waves * 2, 1), Color("#c8ede0"))
	draw_rect(Rect2(-6 + waves, 3, 12, 1), Color("#6cbdb7"))
	for side in [-1, 1]:
		var star := Vector2(side * 11, -11 + side * waves)
		draw_rect(Rect2(star, Vector2(1, 3)), Color("#ffed87"))
		draw_rect(Rect2(star + Vector2(-1, 1), Vector2(3, 1)), Color("#ffed87"))
