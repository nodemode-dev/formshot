# Ocelot fur, 35 cm across: long chained blotches, dark outlines round tawny hearts, running in rows along the flank
edge = 0.9         # strength of the outlines
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=81) - 0.5, 0.35 * (fbm(freq=4, octaves=3, gain=0.5, seed=82) - 0.5))
hair = warp(aniso_noise(scale=(230, 16), octaves=3, gain=0.75, seed=83), by=flow, amount=0.05)
tuft = warp(aniso_noise(scale=(46, 10), octaves=3, gain=0.6, seed=84), by=flow, amount=0.05)

w    = worley(scale=12, jitter=0.85, stretch=3, along="x", bend=0.55, seed=85)
d    = w.border
gaps = fbm(freq=11, octaves=3, gain=0.5, seed=86)
line = (0.1 - abs(d - 0.17)).smoothstep(0, 0.05) * gaps.smoothstep(0.3, 0.4)
core = d.smoothstep(0.16, 0.26)
speck = scatter(count=260, size=0.011, scale=(0.5, 1), outline="natural", softness=0.3, seed=87).height * d.smoothstep(0.3, 0.36)
line = warp(max(line, speck), by=vec2(0.15 * (tuft - 0.5), hair - 0.5), amount=0.022)
core = warp(core, by=vec2(0.15 * (tuft - 0.5), hair - 0.5), amount=0.022)
ground = mix("#efe0c0", "#dcbf8c", tuft)
col  = mix(ground, "#b57e45", core * 0.85) * (0.6 + 0.75 * hair)
col  = mix(col, mix("#2d2622", "#55473c", hair), line.clamp() * edge)
material(relief=0.011, tile_size=0.35, base=surface(albedo=col, roughness=0.68 + 0.12 * tuft, height=0.55 * hair + 0.4 * tuft))
