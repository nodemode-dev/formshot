# Pink halite, 12 cm across: cubes of rose-tinted rock salt with stepped hollow faces and frosty edges, stacked close

pink = 0.5         # rose tint of the salt
@pixel(units=6, out="high id dish rim")
def salt(x, y):
    best, who, ds, rm = -9, 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 12) % 6, (j + 12) % 6
            me = 1 + u + 6 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 3448) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 3449) - 0.5)
            a = 0.9 * (rnd(u, v, 3441) - 0.5)
            qx, qy = px * cos(a) + py * sin(a), py * cos(a) - px * sin(a)
            hw = 0.34 + 0.34 * rnd(u, v, 3442)
            e = hw - max(abs(qx), abs(qy))
            tx, ty = 0.5 * (rnd(u, v, 3443) - 0.5), 0.5 * (rnd(u, v, 3444) - 0.5)
            if e > 0:
                k = min(floor(e / (hw * 0.17) + 0.15 * noise(x, y, 0.4, 0.4, 3445)), 4)
                some = rnd(u, v, 3446) > 0.3
                h = 0.95 * rnd(u, v, 3447) + tx * qx + ty * qy - (0.075 * k * hw * 2 if some else 0)
                if h > best:
                    best, who, ds, rm = h, me, (k / 4 if some else 0), smoothstep(e, 0.045, 0.01)
    return max(best, -0.4), who, ds, rm
s = salt()
own = tile_random(s.id, seed=3453).value
frost = fbm(freq=24, octaves=6, gain=0.7, seed=3454)
d = fine_detail(size=0.02, specks=0.3, pits=0.05, seed=3455)
clear = mix(mix("#c9c4c2", "#e9e4e0", own), mix("#dc9a94", "#efc9bf", own), pink)
stone = mix(clear, clear * 0.72, 0.6 * s.dish)
stone = mix(stone, "#f0ece6", (0.7 * s.rim + 0.8 * (frost - 0.55).clamp()).clamp())
stone = mix(stone, "#8a6a62", (s.id == 0) * 0.7) * (0.8 + 0.4 * d.tone)
material(relief=0.13, tile_size=0.12, base=surface(albedo=stone, roughness=0.14 + 0.35 * s.rim + 0.25 * frost * own, height=0.4 + 0.55 * s.high + 0.02 * frost + 0.01 * d.height))
