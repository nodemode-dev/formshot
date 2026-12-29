# Dogtooth calcite, 15 cm across: sharp steep spikes of cream calcite crowded like teeth, three faces broad and three narrow, clear tips

rust = 0.3         # rusty roots
@pixel(units=9, out="high id face")
def tooth(x, y):
    best, who, fc = -9, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 18) % 9, (j + 18) % 9
            me = 1 + u + 9 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 3525) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 3526) - 0.5)
            an = 6.2832 * rnd(u, v, 3527)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            lx, ly = 1.1 * (rnd(u, v, 3521) - 0.5), 1.1 * (rnd(u, v, 3522) - 0.5)
            top, k = -9, 0
            for q in range(6):
                a = 1.0472 * q + (0.35 if q % 2 == 0 else 0)
                c = qx * cos(a) + qy * sin(a)
                if c > top:
                    top, k = c, q
            z = 0.6 + 0.9 * rnd(u, v, 3523) ** 1.3 - top * (2.1 + 0.9 * rnd(u, v, 3524)) + lx * qx + ly * qy
            if z > best:
                best, who, fc = z, me, k
    return best, who, fc
t = tooth()
own = tile_random(t.id, seed=3530).value
@pixel(units=9, out="v")
def facet(x, y, who, fc):
    return rnd(who, fc, 3531)
f = facet(t.id, t.face)
d = fine_detail(size=0.025, specks=0.3, pits=0.05, seed=3532)
sugar = fbm(freq=40, octaves=5, gain=0.72, seed=3533)
tip = t.high.smoothstep(0.35, 1.25)
stone = ramp(0.55 * tip + 0.3 * f + 0.15 * own, [(0.05, "#a8906c"), (0.3, "#d3bd94"), (0.55, "#e9dcc0"), (0.85, "#f0ebdf")])
stone = mix(stone, "#a5562c", rust * 1.2 * (0.42 - tip).clamp() * 2 * (0.4 + sugar)) * (0.8 + 0.4 * d.tone)
material(relief=0.13, tile_size=0.15, base=surface(albedo=stone, roughness=0.18 + 0.22 * sugar * (1 - tip) + 0.08 * d.tone, height=0.1 + 0.6 * t.high + 0.015 * sugar + 0.01 * d.height))
