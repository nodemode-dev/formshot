# Ring mat, 40 cm across: open rubber rings joined edge to edge
dust = 0.3         # dust and scuffs
@pixel(units=8, out="h")
def form(x, y):
    a, b = x - floor(x) - 0.5, y - floor(y) - 0.5
    r = hypot(a, b)
    return max(smoothstep(0.09 - abs(r - 0.38), 0, 0.05), smoothstep(0.07 - min(abs(a), abs(b)), 0, 0.04) * (max(abs(a), abs(b)) > 0.42))
f    = form()
soft = fbm(freq=5, octaves=8, gain=0.66, seed=1)
fine = fbm(freq=120, octaves=4, gain=0.9, seed=2)
scuf = scratches(count=300, length=(0.01, 0.08), width=0.0009, angle_spread=180, curve=0.3, seed=3)
grey = (soft.smoothstep(0.45, 0.75) * 0.6 + 0.4 * scuf * f) * dust
col  = mix("#232325", "#38383a", (0.5 * f + 0.3 * soft + 0.2 * fine).clamp())
material(relief=0.014, tile_size=0.4, base=surface(albedo=mix(col, "#a39d92", grey * 0.6), roughness=(0.66 + 0.12 * fine + 0.2 * grey).clamp(), height=0.92 * f + 0.02 * fine))
