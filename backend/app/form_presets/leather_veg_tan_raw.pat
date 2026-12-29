# Undyed leather, 20 cm across: pale vegetable tan, wrinkled at the belly and scarred
worn  = 0.25       # rubbed paler on the high spots
gloss = 0.45       # shine
gr   = 0.6 + 0.4 * worley(scale=70, bend=0.6, seed=1).border.smoothstep(0, 0.15) - 0.25 * scatter(count=2600, size=0.0018, scale=(0.4, 1), softness=1, seed=2)
soft = fbm(freq=4, octaves=8, gain=0.64, seed=5)
fold = warp(waves(shape="sine", freq=(14, 5)), amount=0.12, freq=2, octaves=5, seed=14) * fbm(freq=3, octaves=3, gain=0.5, seed=15).smoothstep(0.35, 0.65)
fine = fbm(freq=120, octaves=4, gain=0.9, seed=6)
rub  = (soft.smoothstep(0.45, 0.7) * gr.smoothstep(0.55, 0.9) * worn).clamp()
hide = mix("#b98d62", "#d2ab80", (0.65 * gr + 0.35 * soft).clamp()) * (0.86 + 0.28 * fine)
hide = mix(hide, "#e0c19b", rub)
scar = scratches(count=26, length=(0.02, 0.12), width=0.0014, angle_spread=180, curve=0.4, seed=7)
hide = mix(hide, "#a87c54", scar * 0.5)
hide = mix(hide, "#8d6440", fold.smoothstep(0.55, 0.95) * 0.45)
material(relief=0.006, tile_size=0.2, base=surface(albedo=hide, roughness=(1 - gloss + 0.14 * (1 - gr) - 0.1 * rub + 0.08 * soft).clamp(), height=0.2 * gr + 0.15 * soft + 0.5 - 0.5 * fold + 0.06 * fine))
