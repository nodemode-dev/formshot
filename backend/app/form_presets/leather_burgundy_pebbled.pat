# Pebbled burgundy leather, 20 cm across: full round grain
worn  = 0.25       # rubbed paler on the high spots
gloss = 0.55       # shine
w    = worley(scale=52, bend=0.5, seed=1)
v    = worley(scale=26, bend=0.5, seed=2)
gr   = 0.75 * (1 - w.f1.pow(2)).clamp() * w.border.smoothstep(0, 0.2) + 0.25 * v.border.smoothstep(0, 0.3)
soft = fbm(freq=4, octaves=8, gain=0.64, seed=5)
fine = fbm(freq=120, octaves=4, gain=0.9, seed=6)
rub  = (soft.smoothstep(0.45, 0.7) * gr.smoothstep(0.55, 0.9) * worn).clamp()
hide = mix("#350f18", "#5a1d2a", (0.65 * gr + 0.35 * soft).clamp()) * (0.86 + 0.28 * fine)
hide = mix(hide, "#7f3644", rub)
material(relief=0.004, tile_size=0.2, base=surface(albedo=hide, roughness=(1 - gloss + 0.14 * (1 - gr) - 0.1 * rub + 0.08 * soft).clamp(), height=0.8 * gr + 0.08 * fine))
