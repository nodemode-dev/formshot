# Tree-ring paint pour, 50 cm across: poured rings of paint pushed out one after another from three centres, crisp hair-thin lines, black, gold and cream
rings_ = 16        # rings from centre to edge (10 to 26)
@pixel(units=3, out="r who")
def form(x, y):
    best, me = 9, 0
    for k in range(6):
        cx, cy = 3 * rnd(k, 1, 555), 3 * rnd(k, 2, 562)
        dx, dy = x - cx, y - cy
        dx, dy = dx - 3 * round(dx / 3), dy - 3 * round(dy / 3)
        a = atan2(dy, dx)
        r = hypot(dx, dy) * (1 + 0.1 * sin(3 * a + 6 * rnd(k, 3, 569)) + 0.06 * sin(5 * a + 6 * rnd(k, 4, 576))) + 0.06 * noise(x, y, 0.45, 0.45, 583) + 0.02 * noise(x, y, 0.12, 0.12, 590)
        r = r / (0.75 + 0.5 * rnd(k, 5, 597))
        if r < best:
            best, me = r, k
    return best, me
m    = form()
f    = m.r * rings_ * 1.4 + 0.31 * m.who
lay  = f - f.fract()
who  = (lay * 0.382 + 0.21 * m.who).fract()
thin = (f * 5 + 0.6 * fbm(freq=20, octaves=3, gain=0.5, seed=604)).fract()
col  = ramp(who, [(0, "#25252a"), (0.22, "#efe7d4"), (0.4, "#c9973f"), (0.55, "#3b4f63"), (0.7, "#ece2cc"), (0.85, "#a34a34")], interpolation="constant")
line = (0.12 - abs(thin - 0.5)).smoothstep(0, 0.08) * who.smoothstep(0.1, 0.5)
wave = fbm(freq=5, octaves=2, gain=0.4, seed=611)
material(relief=0.001, tile_size=0.5, base=surface(albedo=mix(col, "#2d2a2a", line * 0.55), metallic=0, roughness=0.12 + 0.1 * wave, height=0.5 + 0.25 * wave + 0.03 * line))
