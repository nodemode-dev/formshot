# Gold foiled leather, 20 cm across: metal foil cracked along the creases
worn  = 0.6       # rubbed paler on the high spots
gloss = 0.68       # shine
cr   = warp(fbm(freq=11, octaves=7, gain=0.6, mode="ridged", seed=1), amount=0.05, freq=6, octaves=3, seed=2)
w    = worley(scale=90, bend=0.5, seed=3)
gr   = 0.5 * w.border.smoothstep(0, 0.2) + 0.5 * (1 - cr.smoothstep(0.62, 0.95))
soft = fbm(freq=4, octaves=8, gain=0.64, seed=5)
fine = fbm(freq=120, octaves=4, gain=0.9, seed=6)
rub  = (soft.smoothstep(0.45, 0.7) * gr.smoothstep(0.55, 0.9) * worn).clamp()
hide = mix("#8c6a34", "#b8924f", (0.65 * gr + 0.35 * soft).clamp()) * (0.86 + 0.28 * fine)
hide = mix(hide, "#d8b878", rub)
foil = (gr - 0.42).smoothstep(0, 0.02).threshold(0.5)
hide = mix("#7a5a34", mix("#b8924f", "#e3c78c", soft), foil)
material(relief=0.005, tile_size=0.2, base=surface(albedo=hide, metallic=foil, roughness=(1 - gloss + 0.14 * (1 - gr) - 0.1 * rub + 0.08 * soft).clamp(), height=0.75 * gr + 0.2 * soft + 0.05 * fine))
