# Flaking verdigris, 15 cm across: thick turquoise copper salts cracked into plates and falling away from dark brown metal, pale powder in the breaks
lost = 0.4         # crust fallen away
f    = fractures(mode="network", scale=11, width=0.006, wiggle=0.6, branches=0.6, detail=34, seed=73)
r    = tile_random(f.id, seed=80).value
soft = fbm(freq=5, octaves=9, gain=0.69, seed=87)
k    = peel_off(density=0.55 * soft + 0.45 * r, id=f.id, amount=0.08 + 0.7 * lost, size=0.06, rough=0.7, curl=0.7, seed=94)
d    = fine_detail(size=0.02, specks=0.5, pits=0.4, bumps=0.3, seed=101)
crust = palette(id=f.id, colors=["#4fa39a", "#76bdb0", "#3d8a86", "#9fd0c0", "#5aa7b4"], size=0.05, pieces=0.4, seed=108) * (0.5 + d.tone)
under = mix(mix("#46302a", "#6d4a3a", d.tone), "#a8c4a8", (soft - 0.5).smoothstep(0, 0.2) * 0.6)
powder = k.gone.blur(0.006) * (1 - k.gone)
material(relief=0.035, tile_size=0.15, base=surface(albedo=mix(mix(mix(crust, "#c3ddd0", powder * 0.7), "#2f4a48", f.depth * 0.7), under, k.gone), metallic=0, roughness=0.82 + 0.12 * d.tone - 0.25 * k.gone, height=0.3 + (1 - k.gone) * (0.45 + 0.12 * r + 0.12 * soft - 0.4 * f.depth) + 0.12 * k.edge + 0.12 * d.height))
