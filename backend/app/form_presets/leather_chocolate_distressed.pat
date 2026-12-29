# Distressed brown leather, 20 cm across: scraped and scuffed down to pale fibres
worn  = 0.6       # rubbed paler on the high spots
gloss = 0.48       # shine
cr   = warp(fbm(freq=16, octaves=6, gain=0.6, mode="ridged", seed=34), amount=0.05, freq=6, octaves=3, seed=35)
w    = worley(scale=80, bend=0.5, seed=36)
gr   = 0.5 * w.border.smoothstep(0, 0.2) + 0.5 * (1 - cr.smoothstep(0.62, 0.95))
soft = fbm(freq=4, octaves=8, gain=0.64, seed=38)
fine = fbm(freq=120, octaves=4, gain=0.9, seed=39)
rub  = (1.6 * scratches(count=380, length=(0.02, 0.12), width=0.0016, angle_spread=180, curve=0.4, seed=73) * worn + soft.smoothstep(0.45, 0.7) * gr.smoothstep(0.55, 0.9) * worn).clamp()
hide = mix("#2a1a12", "#4c3222", (0.65 * gr + 0.35 * soft).clamp()) * (0.86 + 0.28 * fine)
hide = mix(hide, "#8a6446", rub)
material(relief=0.005, tile_size=0.2, base=surface(albedo=hide, roughness=(1 - gloss + 0.14 * (1 - gr) - 0.1 * rub + 0.08 * soft).clamp(), height=0.75 * gr + 0.2 * soft + 0.05 * fine))
