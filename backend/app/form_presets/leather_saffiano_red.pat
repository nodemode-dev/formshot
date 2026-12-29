# Cross-hatched red leather, 20 cm across: small pressed pyramids in straight rows, blind lines ruled between them
worn  = 0.25       # rubbed paler on the high spots
gloss = 0.65       # shine
@pixel(units=30)
def studs(x, y):
    a, b = x - floor(x) - 0.5, y - floor(y) - 0.5
    h = 1 - 2 * max(abs(a), abs(b))
    if floor(x) % 6 < 1 or floor(y) % 6 < 1:
        h = 0.15
    return h
a    = studs()
gr   = (0.85 * a + 0.15 * fbm(freq=60, octaves=4, gain=0.8, seed=1)).clamp()
soft = fbm(freq=4, octaves=8, gain=0.64, seed=5)
fine = fbm(freq=120, octaves=4, gain=0.9, seed=6)
rub  = (soft.smoothstep(0.45, 0.7) * gr.smoothstep(0.55, 0.9) * worn).clamp()
hide = mix("#5e1013", "#931e22", (0.65 * gr + 0.35 * soft).clamp()) * (0.86 + 0.28 * fine)
hide = mix(hide, "#b84342", rub)
material(relief=0.002, tile_size=0.2, base=surface(albedo=hide, roughness=(1 - gloss + 0.14 * (1 - gr) - 0.1 * rub + 0.08 * soft).clamp(), height=0.8 * gr + 0.08 * fine))
