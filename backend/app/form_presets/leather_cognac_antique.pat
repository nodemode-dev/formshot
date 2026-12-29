# Antique cognac leather, 20 cm across: waxed crossing wrinkles and pale rubbed highs
worn  = 0.6       # rubbed paler on the high spots
gloss = 0.6       # shine
cr   = warp(fbm(freq=6, octaves=8, gain=0.62, mode="ridged", seed=33), amount=0.05, freq=6, octaves=3, seed=34)
w    = worley(scale=120, bend=0.5, seed=35)
gr   = 0.5 * w.border.smoothstep(0, 0.2) + 0.5 * (1 - cr.smoothstep(0.62, 0.95))
soft = fbm(freq=4, octaves=8, gain=0.64, seed=37)
fine = fbm(freq=120, octaves=4, gain=0.9, seed=38)
rub  = (soft.smoothstep(0.45, 0.7) * gr.smoothstep(0.55, 0.9) * worn).clamp()
hide = mix("#5a2a10", "#96521f", (0.65 * gr + 0.35 * soft).clamp()) * (0.86 + 0.28 * fine)
hide = mix(hide, "#c47c3e", rub)
material(relief=0.005, tile_size=0.2, base=surface(albedo=hide, roughness=(1 - gloss + 0.14 * (1 - gr) - 0.1 * rub + 0.08 * soft).clamp(), height=0.75 * gr + 0.2 * soft + 0.05 * fine))
