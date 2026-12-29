# Egg crate foam, 40 cm across: rounded peaks and hollows, charcoal
dust = 0.3         # dust and scuffs
@pixel(units=8, out="h")
def form(x, y):
    return 0.5 + 0.25 * (cos(6.2832 * x) + cos(6.2832 * y))
f    = form()
soft = fbm(freq=5, octaves=8, gain=0.66, seed=1)
fine = fbm(freq=120, octaves=4, gain=0.9, seed=2)
scuf = scratches(count=300, length=(0.01, 0.08), width=0.0009, angle_spread=180, curve=0.3, seed=3)
grey = (soft.smoothstep(0.45, 0.75) * 0.6 + 0.4 * scuf * f) * dust
col  = mix("#2f3033", "#4c4e53", (0.5 * f + 0.3 * soft + 0.2 * fine).clamp())
material(relief=0.04, tile_size=0.4, base=surface(albedo=mix(col, "#a39d92", grey * 0.6), roughness=(0.92 + 0.12 * fine + 0.2 * grey).clamp(), height=0.92 * f + 0.02 * fine))
