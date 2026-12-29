# Pitched stone face, 60 cm across: one rock-faced block with a smooth chiselled border: broad split hollows and proud lumps in the middle

proud = 0.6        # how far the rough middle stands out
@pixel(units=20, out="in_ mark")
def border(x, y):
    x, y = (x + 6) % 20, (y + 7) % 20
    e = min(min(x, 20 - x), min(y, 20 - y)) - 0.15
    side = min(x, 20 - x) < min(y, 20 - y)
    a = (y if side else x) * 3
    f = a + 0.3 * noise(x, y, 1, 1, 1361)
    return e + 0.35 * fbm(x, y, 2, 2, 1362, 4), f - floor(f)
b = border()
f = broken_plates(size=0.3, stretch=1.2, angle=300, stray=0.8, tilt=1, amount=0.8, small=0.35, seed=1363)
bulge = fbm(freq=2, octaves=5, gain=0.5, seed=1364)
mid = b.in_.smoothstep(2.2, 2.5)
joint = 1 - b.in_.smoothstep(-0.1, 0.25)
d = fine_detail(size=0.02, specks=0.7, pits=0.15, seed=1365)
rock_ = palette(colors=[(0, "#8f8e8a"), (0.45, "#a09f9a"), (0.75, "#7d7d7b"), (0.93, "#9a8f7c")], size=0.2, seed=1366) * (0.58 + 0.84 * d.tone)
stone = mix(rock_, "#c9c7c0", 0.4 * f.lip * mid)
stone = mix(stone * (0.9 + 0.2 * b.mark * (1 - mid)), "#4b4843", 0.75 * joint)
high = mix(0.3 + 0.03 * b.mark, 0.4 + proud * (0.5 * f.height + 0.35 * bulge), mid) - 0.25 * joint
material(relief=0.07, tile_size=0.6, base=surface(albedo=stone, roughness=0.82 + 0.12 * d.tone, height=high + 0.03 * d.height))
