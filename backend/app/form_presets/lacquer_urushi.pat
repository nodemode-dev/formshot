# Black and vermilion lacquer, 40 cm across: red rubbed through at the crests of a lightly hollowed surface, mirror depth
through = 0.4      # how far the red has rubbed through
hill = fbm(freq=6, octaves=3, gain=0.45, seed=1)
edge = hill + 0.06 * fbm(freq=30, octaves=6, gain=0.75, seed=2)
brush = aniso_noise(scale=(8, 180), octaves=3, gain=0.7, seed=3)
red  = (edge - 0.78 + 0.45 * through).smoothstep(0, 0.12)
hair = scratches(count=300, length=(0.02, 0.1), width=0.0005, angle_spread=180, curve=0.4, seed=4)
black = mix("#201d1c", "#2e2826", brush)
verm = mix("#8c1f14", "#c23a22", 0.6 * brush + 0.4 * hill)
material(relief=0.006, tile_size=0.4, base=surface(albedo=mix(black, verm, red), roughness=0.06 + 0.08 * red + 0.08 * hair, height=0.75 * hill + 0.02 * brush))
