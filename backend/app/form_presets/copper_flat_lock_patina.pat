# Copper flat-lock roof, 2.4 m across: lozenge sheets of copper folded into each other, sea-green verdigris with brown metal at the seams and pale runs
patina = 0.65      # how far the copper has turned green
dent = 0.4         # oil-canning of the sheets
@pixel(units=8, out="e id fold")
def lay(x, y):
    u, v = x * 0.5 + y * 0.625, x * 0.5 - y * 0.625 + 10
    i, j = floor(u), floor(v)
    a, b = u - i, v - j
    e = min(min(a, 1 - a), min(b, 1 - b))
    f = smoothstep(max(a, 1 - b), 0.93, 0.955)
    return e, 1 + (i + j) % 8 + 8 * ((i - j + 50) % 10), f
w    = lay()
own  = tile_random(w.id, seed=1551).value
soft = fbm(freq=5, octaves=9, gain=0.68, seed=1552)
cry  = fbm(freq=40, octaves=6, gain=0.8, seed=1553)
buck = fbm(freq=7, octaves=3, gain=0.45, seed=1554)
run  = warp(aniso_noise(scale=(60, 3), octaves=5, gain=0.65, seed=1555), amount=0.012, freq=6, seed=1556)
g    = (0.6 * soft + 0.25 * own + 0.2 * run + 0.25 * cry - 0.98 + 0.75 * patina - 0.25 * w.e.smoothstep(0.07, 0.0)).smoothstep(0, 0.16)
met  = mix("#7a4a32", "#a56a48", own) * (0.6 + 0.8 * cry)
ver  = ramp((0.5 * cry + 0.3 * soft + 0.35 * run).clamp(), [(0.3, "#4f8877"), (0.5, "#74a996"), (0.7, "#9cc7b4"), (0.9, "#c2dccd")])
wall = mix(met * 0.8, ver, g)
material(relief=0.012, tile_size=2.4, base=surface(albedo=wall, roughness=mix(0.5, 0.88, g), height=0.5 + 0.35 * w.fold - 0.5 * w.e.smoothstep(0.02, 0.0) + 0.35 * dent * buck + 0.06 * cry * g))
