# Galena, 8 cm across: lead-grey ore split into right-angled steps and little cubes, mirror bright on every fresh face

steps = 0.6        # height of the steps
@pixel(units=16, out="h2 id cut")
def stair(x, y):
    h, who, e = 0, 0, 9
    for q in range(3):
        s = 8 / 2 ** q
        n = 2 * 2 ** q
        sx, sy = x + 1.7 * q, y + 2.3 * q
        r = floor(sy / s)
        off = s * rnd((r + 64) % n, q, 3364)
        i = floor((sx + off) / s)
        u, v = (i + 64) % n, (r + 64) % n
        f, g = (sx + off) / s - i, sy / s - r
        t = rnd(u, v, 3365 + q)
        h += (t - 0.5) * (0.55 ** q)
        if t > 0.35:
            e = min(e, min(min(f, 1 - f), min(g, 1 - g)) * s)
        who = (who * 7 + u + n * v) % 4093
    return h, who + 1, e
s = stair()
own = tile_random(s.id, seed=3371).value
d = fine_detail(size=0.02, specks=0.2, pits=0.04, seed=3372)
tilt = tile_random(s.id, seed=3373).value * gradient(freq=(3, 2)) * 0.1
scuff = fbm(freq=12, octaves=6, gain=0.62, seed=3374)
stone = mix("#8b8f97", "#cfd2d8", own) * (0.86 + 0.28 * d.tone)
stone = mix(stone, "#6f7074", 0.4 * scuff.smoothstep(0.55, 0.7))
line = (0.09 - s.cut).smoothstep(0, 0.07)
stone = mix(stone, "#e4e6ea", 0.5 * line)
material(relief=0.11, tile_size=0.08, base=surface(albedo=stone, roughness=0.16 + 0.16 * own + 0.2 * scuff.smoothstep(0.5, 0.7), height=0.5 + steps * 0.55 * s.h2 + 0.012 * d.height + tilt, metallic=1))
