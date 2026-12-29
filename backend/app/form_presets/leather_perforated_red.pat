# Perforated red leather, 20 cm across: punched holes in slanting groups of five
worn  = 0.25       # rubbed paler on the high spots
gloss = 0.55       # shine
gr   = 0.4 + 0.6 * worley(scale=90, bend=0.6, seed=36).border.smoothstep(0, 0.15)
@pixel(units=28, out="hole")
def punch(x, y):
    u, v = x / 4, y / 4
    a, b = (u - floor(u)) * 4 - 2, (v - floor(v)) * 4 - 2
    d = min(hypot(a, b), hypot(abs(a) - 0.95, abs(b) - 0.95))
    return smoothstep(d, 0.26, 0.2)
q    = punch()
soft = fbm(freq=4, octaves=8, gain=0.64, seed=40)
fine = fbm(freq=120, octaves=4, gain=0.9, seed=41)
rub  = (soft.smoothstep(0.45, 0.7) * gr.smoothstep(0.55, 0.9) * worn).clamp()
hide = mix("#5a1014", "#8c1c20", (0.65 * gr + 0.35 * soft).clamp()) * (0.86 + 0.28 * fine)
hide = mix(hide, "#ad3e3d", rub)
hide = mix(hide, "#1e1c1c", q.hole)
material(relief=0.005, tile_size=0.2, base=surface(albedo=hide, roughness=(1 - gloss + 0.14 * (1 - gr) - 0.1 * rub + 0.08 * soft).clamp(), height=(0.6 + 0.25 * gr) * (1 - q.hole)))
