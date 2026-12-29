# Termite-eaten wood, 50 cm across: galleries gnawed along the grain down to paper-thin walls, mud packed in the hollows
eaten = 0.55  # how much is gone
mud   = 0.4  # mud left behind
wall = worley(scale=30, stretch=5, along="y", bend=0.7, seed=1317)
big  = worley(scale=12, stretch=4, along="y", bend=0.7, seed=803)
zone = fbm(freq=4, octaves=5, gain=0.55, seed=2177)
bite = (zone - 0.72 + 0.5 * eaten + 0.1 * (1 - big.edge)).smoothstep(0, 0.1)
hollow = max(wall.border.smoothstep(0.05, 0.24), 0.9 * big.border.smoothstep(0.1, 0.3)) * bite
deep = hollow * (0.55 + 0.6 * tile_random(wall.id, seed=696).value)
w    = wood_grain(ring_scale=8, ring_warp=0.4, fiber_scale=230, fiber_strength=0.7, knots=0.05, checks=0.2, direction="y", seed=3174)
d    = fine_detail(size=0.02, specks=0.5, pits=0.4, bumps=0.3, seed=8924)
face = ramp(w.grain, [(0, "#8d6439"), (0.5, "#b88d58"), (1, "#d5b27d")]) * (0.7 + 0.5 * d.tone)
rim  = (hollow * (1 - hollow) * 4).clamp()
pit  = mix("#6a4727", "#a5794a", d.tone * w.grain)
soil = ((1 - wall.f1) * 0.4 + d.tint * 0.6 - 0.75 + 0.6 * mud).smoothstep(0, 0.2) * hollow
wood = mix(mix(face, "#d8bd90", rim * 0.4), pit * (1 - 0.55 * deep), hollow)
wood = mix(wood, mix("#6b4a35", "#9a7355", d.tone), soil * 0.85)
material(relief=0.03, tile_size=0.5, base=surface(albedo=wood, roughness=0.86, height=0.85 + 0.06 * w.height * (1 - hollow) - 0.75 * deep + 0.3 * soil * d.height))
