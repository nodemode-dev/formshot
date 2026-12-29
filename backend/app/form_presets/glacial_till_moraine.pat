# Glacial till, 2.5 m across: boulder clay, scratched stones of every size from grit to boulder jumbled in stiff grey flour
@pixel(units=4, out="h id scr")
def big(x, y):
    h, id, scr = 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 4, gy % 4
            dx = x - gx - 0.5 - 0.8 * (rnd(a, b, 93) - 0.5)
            dy = y - gy - 0.5 - 0.8 * (rnd(a, b, 94) - 0.5)
            q, w = rnd(a, b, 95), rnd(a, b, 96)
            t = 0.0 + 6.283 * (rnd(a, b, 97) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 4
            if w > 0.4:
                A = 0.14 + 0.3 * q * q
                e = max(abs(u) + 0.35 * abs(v), abs(v) * 1.25 + 0.2 * abs(u)) / A + 0.12 * fbm(x, y, 0.5, 0.5, 91)
                if e < 1:
                    z = 0.35 + sqrt(1 - e ** 3) * (0.25 + A)
                    if z > h:
                        h, id = z, me
                        scr = noise(u + 0.2 * v, v, 0.012, 0.7, 92)
    return h, id, scr
b_   = big()
washed = 0.4       # how much clay the rain has taken
g    = rocks(density=0.55 + 0.4 * washed, size=0.05, smallest=0.004, large=0.05, amount=0.9, patchy=0.3, chunky=0.55, rough=0.4, rounding=0.35, seed=101)
r, q = tile_random(b_.id, seed=102).value, tile_random(g.id, seed=103).value
soft = fbm(freq=6, octaves=7, gain=0.62, seed=104)
d    = fine_detail(size=0.02, specks=0.4, pits=0.4, cracks=0.3, seed=105)
crk  = fractures(mode="network", scale=14, width=0.003, wiggle=0.5, seed=106).depth
clay = palette(colors=[(0, "#8d8577"), (0.5, "#a09788"), (1, "#7a7265")], size=0.14, seed=107) * (0.55 + 0.9 * d.tone)
clay = mix(clay, "#5b5449", crk * 0.6)
sm   = ramp(q, ["#6f6b66", "#a49a8b", "#8c5f4c", "#55585c", "#b8b0a2"]) * (0.6 + 0.7 * d.tone)
bg   = ramp(r, ["#7e7f80", "#9d8f80", "#66605c", "#a7a49c"]) * (0.55 + 0.7 * d.tone + 0.22 * b_.scr)
bed  = 0.3 + 0.2 * soft - 0.05 * crk
gh   = bed - 0.05 - 0.12 * (1 - washed) + 0.4 * g.height
o1   = (gh - bed).smoothstep(0, 0.02) * (1 - g.ground)
bh   = b_.h + 0.02 * b_.scr
o2   = (bh - max(bed, gh)).smoothstep(0, 0.02)
material(relief=0.075, tile_size=2.5, base=surface(albedo=mix(mix(clay, sm, o1), bg, o2), roughness=0.9 - 0.12 * o2, height=max(max(bed, gh * o1), bh) + 0.02 * d.height))
