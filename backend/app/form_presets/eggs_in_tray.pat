# Eggs in a tray, 28 cm across: brown, cream and speckled hen eggs standing in grey pulp cups, freckles, matt shells
freckle = 0.5      # freckles on the shells
depth = 0.5        # depth of the relief
@pixel(units=1, out="height id a b t")
def eggs(x, y):
    q = 583
    ys = y * 5 + 0.37
    j = floor(ys)
    xs = x * 5 + 0.37
    i = floor(xs)
    u, v = i % 5, j % 5
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t = 0
    a, b = a + 0.03 * (rnd(u, v, q + 1) - 0.5), b + 0.03 * (rnd(u, v, q + 2) - 0.5)
    an = 0.5 * (rnd(u, v, q + 3) - 0.5)
    a, b = a * cos(an) + b * sin(an), b * cos(an) - a * sin(an)
    d = hypot(a / (0.355 - 0.05 * b), b / 0.385)
    cup = 0.12 + 0.3 * smoothstep(hypot(a, b), 0.36, 0.68) + 0.1 * smoothstep(min(0.5 - abs(a), 0.5 - abs(b)), 0.05, 0.0)
    h = cup
    if d < 1:
        t = 1
        h = 0.36 + 0.62 * sqrt(1 - d * d)
    return h, (1 + u + 5 * v) * (h > 0), a, b, t
p    = eggs()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=593)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=603)
hue  = ramp(tile_random(p.id, seed=613).value, [(0, "#b5794e"), (0.3, "#cf9c72"), (0.55, "#e8d2b4"), (0.78, "#a4653f"), (0.93, "#b9c4b2")], interpolation="constant")
dot  = scatter(count=int(3000 * freckle + 20), size=0.0032, scale=(0.1, 1), outline="natural", seed=623)
pulp = warp(fbm(freq=60, octaves=4, gain=0.85, seed=633), amount=0.008, seed=643)
fib  = scratches(count=1500, length=(0.006, 0.02), width=0.0012, angle_spread=180, curve=0.6, seed=653)
some = (tile_random(p.id, seed=663).value - 0.3).smoothstep(0, 0.3)
material(relief=0.11, tile_size=0.28, base=surface(albedo=mix(mix("#8d8f8d", "#b5b6b2", 0.6 * pulp + 0.4 * fib) * p.height.smoothstep(-0.1, 0.4), mix(hue * (0.86 + 0.18 * soft), "#6d3f26", dot.height * 0.7 * some), p.t),
    roughness=mix(0.95, 0.44 + 0.12 * fine, p.t), height=(p.height + 0.03 * pulp * (1 - p.t) + 0.002 * fine) * (0.4 + 1.2 * depth)))
