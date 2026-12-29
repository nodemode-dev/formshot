# White nappa, 20 cm across: soft fine grain
worn  = 0.25       # rubbed paler on the high spots
gloss = 0.55       # shine
gr   = 0.6 + 0.4 * worley(scale=90, bend=0.6, seed=1).border.smoothstep(0, 0.15) - 0.25 * scatter(count=2600, size=0.0018, scale=(0.4, 1), softness=1, seed=2)
soft = fbm(freq=4, octaves=8, gain=0.64, seed=5)
fine = fbm(freq=120, octaves=4, gain=0.9, seed=6)
rub  = (soft.smoothstep(0.45, 0.7) * gr.smoothstep(0.55, 0.9) * worn).clamp()
hide = mix("#c9c5bc", "#dedad1", (0.65 * gr + 0.35 * soft).clamp()) * (0.86 + 0.28 * fine)
hide = mix(hide, "#ece9e2", rub)
material(relief=0.0022, tile_size=0.2, base=surface(albedo=hide, roughness=(1 - gloss + 0.14 * (1 - gr) - 0.1 * rub + 0.08 * soft).clamp(), height=0.6 * gr + 0.25 * soft + 0.06 * fine))
