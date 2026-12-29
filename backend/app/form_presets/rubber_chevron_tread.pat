# Chevron tread rubber, 40 cm across: deep arrow-shaped lugs
dust = 0.3         # dust and scuffs
@pixel(units=6, out="h")
def form(x, y):
    v = y - 0.8 * abs(x - floor(x) - 0.5) * 2
    a = x - floor(x)
    f = abs(v - floor(v) - 0.5)
    return smoothstep(0.3 - f, 0, 0.06) * smoothstep(min(a, 1 - a), 0.03, 0.09)
f    = form()
soft = fbm(freq=5, octaves=8, gain=0.66, seed=1)
fine = fbm(freq=120, octaves=4, gain=0.9, seed=2)
scuf = scratches(count=300, length=(0.01, 0.08), width=0.0009, angle_spread=180, curve=0.3, seed=3)
grey = (soft.smoothstep(0.45, 0.75) * 0.6 + 0.4 * scuf * f) * dust
col  = mix("#262628", "#39393c", (0.5 * f + 0.3 * soft + 0.2 * fine).clamp())
material(relief=0.016, tile_size=0.4, base=surface(albedo=mix(col, "#a39d92", grey * 0.6), roughness=(0.68 + 0.12 * fine + 0.2 * grey).clamp(), height=0.92 * f + 0.02 * fine))
