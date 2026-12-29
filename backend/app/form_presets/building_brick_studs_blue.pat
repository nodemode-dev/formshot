# Toy brick plate, 8 cm across: round studs in fours on glossy blue bricks, joints between, glossy blue
dust = 0.3         # dust and scuffs
@pixel(units=8, out="h")
def form(x, y):
    a, b = x - floor(x) - 0.5, y - floor(y) - 0.5
    r = hypot(a, b)
    e = min(min(x % 4, 4 - x % 4), min(y % 2, 2 - y % 2))
    return (0.25 + 0.75 * smoothstep(0.31 - r, 0, 0.03)) * smoothstep(e, 0.01, 0.05)
f    = form()
soft = fbm(freq=5, octaves=8, gain=0.66, seed=1)
fine = fbm(freq=120, octaves=4, gain=0.9, seed=2)
scuf = scratches(count=300, length=(0.01, 0.08), width=0.0009, angle_spread=180, curve=0.3, seed=3)
grey = (soft.smoothstep(0.45, 0.75) * 0.6 + 0.4 * scuf * f) * dust
col  = mix("#1c4a8a", "#2b62a8", (0.5 * f + 0.3 * soft + 0.2 * fine).clamp())
material(relief=0.007, tile_size=0.08, base=surface(albedo=mix(col, "#a39d92", grey * 0.6), roughness=(0.16 + 0.12 * fine + 0.2 * grey).clamp(), height=0.92 * f + 0.02 * fine))
