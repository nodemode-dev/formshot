# Etched brass grains, 1 cm across: annealed brass under acid, straight-sided crystals each with its own shine, crossed by twin bands
etch_ = 0.5        # depth of the etching
@pixel(units=8, out="tone id band d")
def form(x, y):
    near, two, dx0, dy0, me = 9, 9, 0, 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            c = (i + 8) % 8 + 8 * ((j + 8) % 8)
            dx, dy = x - i - rnd(c, 1, 436), y - j - rnd(c, 2, 443)
            r = hypot(dx, dy) - 0.45 * rnd(c, 3, 450)
            if r < near:
                two = near
                near, dx0, dy0, me = r, dx, dy, c
            elif r < two:
                two = r
    a = 3.1416 * rnd(me, 4, 457)
    u = dx0 * cos(a) + dy0 * sin(a)
    b = 0
    for k in range(3):
        c, w = 1.3 * (rnd(me, 10 + k, 464) - 0.5), 0.03 + 0.16 * rnd(me, 20 + k, 471) ** 2
        if abs(u - c) < w and rnd(me, 30 + k, 478) < 0.7:
            b = 1 - b
    t = rnd(me, 5, 485)
    t2 = rnd(me, 6, 492)
    return mix(t, t2, b), 1 + me, b, two - near
m    = form()
r    = tile_random(m.id, seed=499).value
fine = fbm(freq=110, octaves=3, gain=0.9, seed=506)
line = (0.04 - m.d).smoothstep(0, 0.04)
pit  = scatter(count=260, size=0.0035, scale=(0.3, 1), softness=1, seed=513)
material(relief=0.012, tile_size=0.01, base=surface(albedo=mix(ramp(m.tone, [(0, "#a97c3a"), (0.35, "#c79a4e"), (0.65, "#dcb669"), (1, "#f1d694")]) * (0.93 + 0.12 * fine), "#7d5c30", line * 0.7), metallic=1, roughness=0.16 + 0.26 * m.tone + 0.1 * fine + 0.1 * line, height=0.6 + etch_ * (0.3 * m.tone - 0.3 * line) - 0.2 * pit.height + 0.03 * fine))
