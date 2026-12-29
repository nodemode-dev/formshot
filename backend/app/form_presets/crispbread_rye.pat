# Rye crispbread, 20 cm across: brown rye plates docked with rows of dimples, bran flecks, pale flour, snap lines between
bran = 0.5         # bran flecks
depth = 0.5        # depth of the relief
t    = tiles(count=(2, 4), gap=0.005, bevel=0.004, height_var=0.1, wear=0.4, seed=170)
@pixel(units=1, out="height id a b t")
def dock(x, y):
    q = 177
    ys = y * 24
    j = floor(ys)
    xs = x * 24 - 0.5 * (j % 2)
    i = floor(xs)
    u, v = i % 24, j % 24
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t = 0
    a, b = a + 0.12 * (rnd(u, v, q + 1) - 0.5), b + 0.12 * (rnd(u, v, q + 2) - 0.5)
    h = smoothstep(hypot(a, b * 0.8), 0.42, 0.12) * (0.55 + 0.45 * rnd(u, v, q + 3))
    return h, (1 + u + 24 * v) * (h > 0), a, b, t
p    = dock()
r    = tile_random(t.id, seed=186).value
soft = fbm(freq=6, octaves=6, gain=0.62, seed=194)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=205)
bub  = scatter(count=700, size=0.009, scale=(0.2, 1), softness=1, seed=212)
fl   = scatter(count=int(2600 * bran + 30), shape="chip", size=0.0045, scale=(0.3, 1), aspect=0.4, profile="flat", seed=221)
fk   = fl.height.smoothstep(0.2, 0.4)
face = t.height.smoothstep(0.1, 0.6)
bake = ramp(0.4 * soft + 0.3 * r + 0.25 * fine + 0.25 * (1 - p.height), [(0.2, "#7a4a24"), (0.5, "#a8713e"), (0.8, "#cb9c62"), (1, "#e0bd87")])
material(relief=0.012, tile_size=0.2, base=surface(albedo=mix("#5a3518", mix(bake, mix("#5c3214", "#e6cf9f", tile_random(fl.id, seed=229).value), fk * 0.75), face),
    roughness=0.82 + 0.1 * fine, height=(0.8 * t.height - 0.4 * p.height * face + 0.12 * bub.height + 0.08 * fine + 0.05 * fk) * (0.4 + 1.2 * depth)))
