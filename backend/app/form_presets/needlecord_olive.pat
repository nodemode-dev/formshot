# Corduroy, 16 cm across: fine ridges of cut pile that break off and shift by half in rows, worn paler on the crowns
worn  = 0.35       # rubbed crowns
@pixel(units=1)
def cords(x, y):
    j = floor(y * 8)
    f = y * 8 - j
    u = x * 30 + 0.5 * (j % 2)
    return (0.5 + 0.5 * cos(6.2832 * u)) * smoothstep(min(f, 1 - f), 0.01, 0.06)
v    = cords()
rib  = v.smoothstep(0.12, 0.62)
nap  = fbm(freq=128, octaves=4, gain=1.0, seed=1)
tuft = aniso_noise(scale=(200, 120), octaves=3, gain=0.8, seed=2)
soft = fbm(freq=5, octaves=6, gain=0.62, seed=3)
rub  = (v * soft.smoothstep(0.4, 0.7)).smoothstep(0.5, 1) * worn
col  = mix("#474a28", "#7b7f4c", (0.45 * rib + 0.35 * tuft + 0.2 * soft).clamp()) * (0.55 + 0.35 * rib + 0.25 * nap)
material(relief=0.005, tile_size=0.16, base=surface(albedo=mix(col, "#7b7f4c", rub), roughness=0.9, height=0.82 * rib * (0.9 + 0.1 * soft) + 0.1 * tuft + 0.05 * nap))
