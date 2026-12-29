# Barrel tile roof, 1.6 m across: clay half-pipes over and under in long runs, each course lapping the next, burnt orange to straw
@pixel(units=8, out="height id top")
def barrels(x, y):
    i = floor(x)
    a = x - i - 0.5
    v = y * 0.75 + 0.04 * rnd(i, 1, 2)
    j = floor(v)
    f = v - j
    up = 0.5 + 0.42 * sqrt(max(1 - (a / 0.36) ** 2, 0))
    if abs(a) < 0.36:
        return up + 0.12 * f - 0.05 * rnd(i, j % 6, 4), 1 + i + 8 * (j % 6), 1
    b = 0.5 - abs(a)
    j2 = floor(v + 0.45)
    side = i + (a > 0)
    return 0.1 + 0.2 * (b / 0.2) * 0.0 + 0.1 * (v + 0.45 - j2) + 0.16 * (1 - sqrt(max(1 - (b / 0.2) ** 2, 0))), 100 + side % 8 + 8 * (j2 % 6), 0
b    = barrels()
moss = 0.3         # moss in the gutters
d    = fine_detail(id=b.id, size=0.03, specks=0.5, pits=0.3, seed=1)
r    = tile_random(b.id, seed=2).value
soft = fbm(freq=6, octaves=8, gain=0.67, seed=3)
clay = ramp(r, [(0, "#a4552f"), (0.3, "#bd6c3f"), (0.55, "#cf8a58"), (0.75, "#8e4527"), (0.9, "#d6a878")]) * (0.5 + d.tone)
clay = mix(clay, "#4a3a30", soft.smoothstep(0.5, 0.8) * 0.45 * (1 - 0.4 * b.top))
grow = (1 - b.top) * (soft - 0.62 + 0.35 * moss).smoothstep(0, 0.12)
material(relief=0.075, tile_size=1.6, base=surface(albedo=mix(clay, mix("#48521f", "#7f8b3e", d.tone), grow), roughness=0.86, height=b.height + 0.02 * d.height + 0.03 * grow))
