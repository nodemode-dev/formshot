# Butter biscuits with toothed edges, 26 cm across: oblong tea biscuits docked with small holes, golden edges, sugar sparkle, laid in rows
bake = 0.5         # how brown the edges are
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=1, out="height id a b t s")
def teas(x, y):
    q = 572
    ys = y * 4
    j = floor(ys)
    xs = x * 3 - 0.5 * (j % 2)
    i = floor(xs)
    u, v = i % 3, j % 4
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t, s = 0, 0
    a, b = a * 1.0 + 0.02 * (rnd(u, v, q + 1) - 0.5), (b + 0.03 * (rnd(u, v, q + 2) - 0.5)) * 0.75
    an = 0.1 * (rnd(u, v, q + 3) - 0.5)
    a, b = a * cos(an) + b * sin(an), b * cos(an) - a * sin(an)
    sx, sy = 0.44, 0.31
    al = a if abs(b) / sy > abs(a) / sx else b
    tooth = 0.02 * abs(cos(al * 50)) ** 0.6
    e = 0.02 + tooth - box(a, b, sx, sy, 0.05)
    if e > 0:
        ho = hypot(fract(a * 7.5 + 0.5) - 0.5, fract(b * 9 ) - 0.5)
        ins = min(0.35 - abs(a), 0.24 - abs(b))
        t = e
        s = smoothstep(ho, 0.17, 0.09) * (ins > 0)
        rim = smoothstep(abs(min(sx - abs(a), sy - abs(b)) - 0.045), 0.014, 0)
        h = 0.6 + 0.12 * rnd(u, v, q + 4) + 0.1 * a * (rnd(u, v, q + 5) - 0.5) - 0.3 * s - 0.12 * rim - 0.12 * smoothstep(e, 0.05, 0)
    return h, (1 + u + 3 * v) * (h > 0), a, b, t, s
p    = teas()
r    = tile_random(p.id, seed=581).value
soft = fbm(freq=6, octaves=6, gain=0.62, seed=589)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=600)
crumb = fbm(freq=45, octaves=5, gain=0.8, seed=607)
edge = p.t.smoothstep(0.1, 0.0)
on   = p.height.smoothstep(0.02, 0.2)
face = ramp(0.35 * soft + 0.2 * crumb + 0.2 * r + 0.7 * bake * edge, [(0.1, "#eccb8d"), (0.35, "#e0b069"), (0.6, "#c4853c"), (0.9, "#8d5020")])
cloth = mix("#6e8790", "#8ba3aa", aniso_noise(scale=(90, 90), octaves=2, gain=0.6, seed=616))
material(relief=0.016, tile_size=0.26, base=surface(albedo=(mix(cloth * (1 - 0.4 * on.blur(0.01)), mix(face, "#7a4a1c", p.s * 0.6), on)) * (1 - 0.4 * vary * tile_random(p.id, seed=624).value),
    roughness=0.72 + 0.1 * fine, height=(p.height + 0.05 * crumb * on) * (0.4 + 1.2 * depth)))
