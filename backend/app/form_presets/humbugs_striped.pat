# Striped humbugs, 15 cm across: boiled mint sweets pulled into cushions, brown and cream stripes, glassy sugar shine
gloss = 0.6        # how shiny
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=6, out="height id a b t s")
def sweets(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot, os = 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 6, j % 6
            for k in range(2):
                q = 80 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t, s = 0, 0
                w = 0.36 - 0.1 * (abs(a) / 0.6) ** 2
                e = min(0.58 - abs(a) - 0.07 * (1 - (b / 0.35) ** 2) * 0 + 0.12 * abs(b), w - abs(b))
                if e > 0:
                    t = 0.5 + 0.5 * sin((b / w) * 7 + a * 1.2 + 6 * rnd(u, v, q + 5))
                    s = rnd(u, v, q + 6)
                    h = 0.1 + 0.5 * z + 0.34 * sqrt(clamp(1 - (b / w) ** 2, 0, 1)) * sqrt(clamp(e / 0.16, 0, 1)) + 0.2 * (rnd(u, v, q + 7) - 0.5) * a
                if h > best:
                    best, me, pa, pb = h, 1 + u + 6 * v + 36 * k, a, b
                    ot, os = t, s
    return best, me, pa, pb, ot, os
p    = sweets()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=87)
pullt = aniso_noise(scale=(130, 130), octaves=2, gain=0.6, seed=96)
st   = p.t.smoothstep(0.4, 0.52)
kind = (p.s - 0.62).smoothstep(0, 0.01)
col  = mix(mix("#4a2a17", "#e8d8b4", st), mix("#efe9dd", "#c02f35", st), kind) * (0.88 + 0.16 * pullt)
material(relief=0.06, tile_size=0.15, base=surface(albedo=(mix(col, "#422d23", p.height.smoothstep(0.24, 0.04))) * (1 - 0.4 * vary * tile_random(p.id, seed=104).value),
    roughness=0.34 - 0.28 * gloss + 0.1 * soft, height=(p.height + 0.006 * st + 0.004 * pullt) * (0.4 + 1.2 * depth)))
