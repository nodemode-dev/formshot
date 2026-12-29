# Skin close up, 6 cm across: a mesh of fine lines in crossed triangles, pores, a freckle or two, warm blood below
freckles = 0.35    # freckles and spots
flow = vec2(fbm(freq=5, octaves=3, gain=0.5, seed=1) - 0.5, fbm(freq=5, octaves=3, gain=0.5, seed=2) - 0.5)
m1   = warp(worley(scale=26, bend=0.35, seed=3).border, by=flow, amount=0.04)
m2   = warp(worley(scale=60, bend=0.35, seed=4).border, by=flow, amount=0.04)
line = max((0.1 - m1).smoothstep(0, 0.1), 0.45 * (0.12 - m2).smoothstep(0, 0.12))
pore = scatter(count=420, size=0.0055, scale=(0.4, 1), evenness=0.7, softness=1, seed=5)
blood = fbm(freq=4, octaves=6, gain=0.6, seed=6)
spot = scatter(count=int(60 * freckles), size=0.024, scale=(0.2, 1), softness=1, rough=0.7, seed=7)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=8)
skin = mix("#c98d72", "#e0b196", 0.55 * (1 - blood) + 0.45 * fine)
skin = mix(mix(skin, "#b8674f", blood.smoothstep(0.55, 0.8) * 0.35), "#8f5439", spot.height.smoothstep(0.1, 0.5) * 0.6)
skin = mix(skin, "#a5634b", max(line * 0.3, pore.height * 0.5))
material(relief=0.008, tile_size=0.06, base=surface(albedo=skin, roughness=0.5 + 0.1 * line - 0.06 * fine, height=0.75 - 0.36 * line - 0.3 * pore.height + 0.08 * fine))
