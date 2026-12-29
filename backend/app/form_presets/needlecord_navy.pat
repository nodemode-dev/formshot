# Corduroy, 16 cm across: four fine ridges of cut pile and one broad one in turn, worn paler on the crowns
worn  = 0.35       # rubbed crowns
@pixel(units=1)
def cords(x, y):
    u = (x * 48) % 6
    a = u - floor(u) - 0.5
    h = 0.5 + 0.5 * cos(6.2832 * a)
    if u > 4:
        h = 0.5 + 0.5 * cos(3.1416 * (u - 5))
    return h
v    = cords()
rib  = v.smoothstep(0.12, 0.62)
nap  = fbm(freq=128, octaves=4, gain=1.0, seed=33)
tuft = aniso_noise(scale=(200, 120), octaves=3, gain=0.8, seed=34)
soft = fbm(freq=5, octaves=6, gain=0.62, seed=35)
rub  = (v * soft.smoothstep(0.4, 0.7)).smoothstep(0.5, 1) * worn
col  = mix("#1d2742", "#42537f", (0.45 * rib + 0.35 * tuft + 0.2 * soft).clamp()) * (0.55 + 0.35 * rib + 0.25 * nap)
material(relief=0.005, tile_size=0.16, base=surface(albedo=mix(col, "#42537f", rub), roughness=0.9, height=0.82 * rib * (0.9 + 0.1 * soft) + 0.1 * tuft + 0.05 * nap))
