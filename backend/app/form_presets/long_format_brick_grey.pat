# Long thin bricks, 1.5 m across: water-struck grey-white, quarter bond at random, raked joints with long shadows
t    = ashlar(count=(3, 24), course_var=0, length_var=0.35, gap=0.006, bevel=0.003, height_var=0.35, wear=0.75, seed=1)
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
lime = 0.4         # lime left on the faces
d    = fine_detail(id=t.id, size=0.04, specks=0.45, pits=0.5, cracks=0.2, seed=4)
fold = warp(aniso_noise(scale=(16, 60), octaves=5, gain=0.65, seed=5), amount=0.02, freq=9, octaves=3, seed=6)
face = t.height.smoothstep(0.06, 0.3)
clay = ramp(r, [(0, "#8f8a82"), (0.3, "#aaa49a"), (0.6, "#c2bbb0"), (0.85, "#7a746d"), (1, "#a08c7a")]) * (0.5 + 0.2 * fold + 0.8 * d.tone)
clay = mix(clay, "#dcd7cc", fbm(freq=7, octaves=8, gain=0.7, seed=7).smoothstep(0.5, 0.7) * lime)
mort = mix("#6d6962", "#8f8a81", fbm(freq=110, octaves=4, gain=0.9, seed=8))
material(relief=0.016, tile_size=1.5, base=surface(albedo=mix(mort, clay, face), roughness=0.92, height=face * (0.55 + 0.2 * q) + 0.14 * fold * face + 0.08 * d.height))
