# Cutting mat, 30 cm across: green self-healing mat with a white grid and knife marks
cuts  = 0.5        # knife marks
g    = tiles(count=(12, 12), gap=0.0012, bevel=0.0001, seed=1).height
s    = tiles(count=(60, 60), gap=0.0006, bevel=0.0001, seed=1).height
fine = fbm(freq=128, octaves=3, gain=0.8, seed=2)
k    = scratches(count=int(260 * cuts) + 10, length=(0.02, 0.35), width=0.0008, angle_spread=180, seed=3)
line = max(1 - g, 0.35 * (1 - s))
col  = mix(mix("#1f4d42", "#2b6154", fine), "#cfd8d0", line * 0.75)
material(relief=0.0008, tile_size=0.3, base=surface(albedo=mix(col, "#7fa598", k * 0.4), roughness=0.62 + 0.1 * fine, height=0.6 + 0.12 * fine - 0.4 * k))
