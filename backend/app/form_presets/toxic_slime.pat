# Toxic slime, 60 cm across: thick green ooze with domed bubbles, burst rings, stringy folds and a sickly inner glow
bubbles = 0.5      # how much it bubbles
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=1) - 0.5, fbm(freq=3, octaves=3, gain=0.5, seed=2) - 0.5)
fold = warp(waves(shape="sine", freq=(3, 5)), by=flow, amount=0.45)
b1   = scatter(count=int(20 + 60 * bubbles), size=0.05, scale=(0.25, 1), evenness=0.6, softness=1, value=(0.6, 1), seed=3)
b2   = scatter(count=int(100 + 400 * bubbles), size=0.014, scale=(0.3, 1), evenness=0.4, softness=1, value=(0.6, 1), seed=4)
rim  = (0.12 - abs(b1.height - 0.14)).smoothstep(0, 0.12) * b1.height.smoothstep(0.01, 0.05)
dome = b1.height.pow(0.6)
soft = fbm(freq=6, octaves=5, gain=0.55, seed=5)
h    = 0.42 * fold + 0.45 * dome + 0.12 * b2.height + 0.12 * soft
col  = ramp(0.5 * h + 0.4 * soft + 0.2 * dome, [(0.1, "#27450c"), (0.4, "#57891a"), (0.7, "#93c62c"), (1, "#d9f27a")])
material(relief=0.055, tile_size=0.6, base=surface(albedo=mix(col, "#2f4d10", rim * 0.5), roughness=0.05 + 0.05 * soft, height=h - 0.05 * rim, emissive="#7dff1a" * (dome * 0.5 + 0.35 * soft).clamp() * 0.35))
