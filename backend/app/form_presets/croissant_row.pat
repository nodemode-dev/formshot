# Croissants, 36 cm across: buttery crescents rolled in steps, flaking glazed layers from golden to dark brown
bake = 0.5         # how dark they are
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=3, out="height id a b t")
def rolls(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 3, j % 3
            for k in range(1):
                q = 831 + 20 * k
                dx, dy = x - i - 0.5 - 0.12 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.12 * (rnd(u, v, q + 2) - 0.5)
                an = 0.5 * (rnd(u, v, q + 3) - 0.5) + 3.1416 * (v % 2)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                b2 = b + 0.7 * a * a - 0.08
                s = abs(a) / 0.45
                w = 0.24 * (1 - 0.8 * s * s) + 0.02
                if s < 1 and abs(b2) < w:
                    c = b2 / w
                    d = sqrt(1 - c * c)
                    vv = abs(a) * 11 + 0.5 - 0.7 * c * c
                    f = vv - floor(vv)
                    t = f
                    h = 0.15 + 0.25 * z + 0.42 * d * (1 - 0.6 * s) + 0.1 * (1 - f) * d - 0.03 * floor(vv) * 0.4
                if h > best:
                    best, me, pa, pb = h, 1 + u + 3 * v + 9 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = rolls()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=839)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=850)
lay  = warp(aniso_noise(scale=(60, 12), octaves=4, gain=0.7, seed=857), amount=0.02, seed=866)
flk  = fbm(freq=30, octaves=5, gain=0.7, mode="ridged", seed=874)
tone = 0.3 * soft + 0.3 * (1 - p.t) + 0.35 * p.height + 0.2 * lay + 0.5 * (bake - 0.5)
crust = ramp(tone, [(0.2, "#efcb87"), (0.42, "#dba04a"), (0.65, "#b56d25"), (0.9, "#7a3e13")])
on   = p.height.smoothstep(0.02, 0.12)
paper = mix("#d8c9ae", "#e8dcc6", fine)
material(relief=0.09, tile_size=0.36, base=surface(albedo=(mix(paper * (1 - 0.4 * on.blur(0.015)), crust * (0.8 + 0.3 * fine), on)) * (1 - 0.4 * vary * tile_random(p.id, seed=885).value),
    roughness=mix(0.8, 0.3 + 0.2 * flk, on), height=(p.height + (0.025 * lay + 0.02 * flk) * on) * (0.4 + 1.2 * depth)))
