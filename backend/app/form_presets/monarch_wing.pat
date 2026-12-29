# Monarch butterfly wing, 4 cm across: burnt orange panes between thick black veins, black margin sprinkled with white dots
orange = 0.6       # strength of the orange
@pixel(units=1, out="vein edge dots along")
def wing(x, y):
    v = y - floor(y)
    n = 5
    a = x * n + 0.45 * sin(3.14159 * v) + 0.06 * noise(x, y, 0.3, 0.3, 1911)
    f = abs(a - floor(a + 0.5))
    i = floor(a) % n
    b = 0.70 - 0.05 * cos(6.2832 * a)
    top = 0.10 + 0.05 * (i % 2)
    cell = smoothstep(v, top - 0.01, top + 0.02) * smoothstep(v, b + 0.01, b - 0.015)
    w = 0.05 + 0.07 * smoothstep(v, 0.45, 0.75)
    pane = cell * smoothstep(f, w, w + 0.05)
    m = 0
    for k in range(3):
        c = a * 2 + 0.5 * k
        g = c - floor(c) - 0.5
        q = floor(c) % (2 * n)
        cy = 0.79 + 0.075 * k + 0.012 * (rnd(q, k, 1912) - 0.5)
        r = 0.022 + 0.013 * rnd(q, k, 1913)
        m = max(m, smoothstep(hypot(g / (2 * n), v - cy), r, r - 0.008) * (rnd(q, k, 1914) > 0.08))
    return pane, cell, m, v
w    = wing()
scl  = fbm(freq=100, octaves=4, gain=0.9, seed=1921)
fan  = aniso_noise(scale=(110, 10), octaves=3, gain=0.7, seed=1922)
org  = mix("#c4541a", "#f0a044", (0.6 * w.along + 0.35 * fan).clamp())
org  = mix(grayscale(org) * "#d9a878", org, (0.3 + 1.1 * orange).clamp())
blk  = mix("#241f1e", "#453c38", 0.6 * scl + 0.2 * fan)
col  = mix(mix(blk, org, w.vein), "#efeadc", w.dots) * (0.78 + 0.35 * scl)
material(relief=0.008, tile_size=0.04, base=surface(albedo=col, roughness=0.72 - 0.15 * fan, height=0.5 * (1 - w.vein) + 0.12 * scl + 0.1 * w.dots))
