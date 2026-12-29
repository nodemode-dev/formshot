# Perforated black leather, 20 cm across: small punched holes in even rows
worn  = 0.25       # rubbed paler on the high spots
gloss = 0.55       # shine
gr   = 0.4 + 0.6 * worley(scale=90, bend=0.6, seed=1).border.smoothstep(0, 0.15)
@pixel(units=28, out="hole")
def punch(x, y):
    j = floor(y)
    u = x + 0.5 * (j % 2)
    return smoothstep(hypot(u - floor(u) - 0.5, y - j - 0.5), 0.2, 0.15)
q    = punch()
soft = fbm(freq=4, octaves=8, gain=0.64, seed=5)
fine = fbm(freq=120, octaves=4, gain=0.9, seed=6)
rub  = (soft.smoothstep(0.45, 0.7) * gr.smoothstep(0.55, 0.9) * worn).clamp()
hide = mix("#1c1c1d", "#2b2b2c", (0.65 * gr + 0.35 * soft).clamp()) * (0.86 + 0.28 * fine)
hide = mix(hide, "#454446", rub)
hide = mix(hide, "#1e1c1c", q.hole)
material(relief=0.005, tile_size=0.2, base=surface(albedo=hide, roughness=(1 - gloss + 0.14 * (1 - gr) - 0.1 * rub + 0.08 * soft).clamp(), height=(0.6 + 0.25 * gr) * (1 - q.hole)))
