# Fly-cut aluminium, 12 cm across: bright sweeping arcs of a single cutter, every feed line of its own depth, a step between two passes
depth = 0.5        # depth of the feed lines
smear = 0.3        # finger marks and coolant film
@pixel(units=2, out="line id cut")
def form(x, y):
    x, y = x, (y + 0.43) % 2
    i = floor(y)
    b = y - i - 0.5
    t = (x + 0.86 * sqrt(1 - b * b / 0.33) * 0.6 + 0.3 * i) * 13
    k = floor(t) % 26
    f = t - floor(t)
    return f * (0.4 + 0.6 * rnd(k, i, 305)), 1 + k + 30 * i, smoothstep(abs(b), 0.485, 0.5)
m    = form()
r    = tile_random(m.id, seed=312).value
fine = fbm(freq=110, octaves=3, gain=0.9, seed=319)
film = fbm(freq=4, octaves=8, gain=0.66, seed=326).smoothstep(0.5, 0.75) * smear
material(relief=0.0035, tile_size=0.12, base=surface(albedo=mix("#a9adb0", "#e3e5e6", 0.45 * m.line + 0.4 * r + 0.15 * fine), metallic=1, roughness=0.12 + 0.16 * m.line + 0.1 * r + 0.3 * film, height=0.4 + depth * m.line - 0.4 * m.cut + 0.02 * fine))
