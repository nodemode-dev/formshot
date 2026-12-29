# Wet beach, 1.2 m across: smooth dark sand with thin runnels, a film of water in the hollows, shell crumbs and foam lines
tide = 0.5         # how much water still stands
flow = vec2(fbm(freq=3, octaves=4, gain=0.5, seed=1) - 0.5, fbm(freq=3, octaves=4, gain=0.5, seed=2) - 0.5)
run  = warp(aniso_noise(scale=(20, 3), octaves=4, gain=0.55, seed=3), by=flow, amount=0.16)
low  = fbm(freq=4, octaves=4, gain=0.5, seed=4)
h    = 0.55 * low + 0.35 * run
wet  = (0.36 + 0.2 * tide - h).smoothstep(0, 0.06)
sand = fbm(freq=128, octaves=5, gain=1.0, seed=5)
foam = warp(fbm(freq=2, octaves=6, gain=0.55, mode="ridged", seed=6), by=flow, amount=0.1).smoothstep(0.88, 0.96) * sand.smoothstep(0.35, 0.6)
sh   = scatter(count=160, shape="chip", size=0.008, scale=(0.2, 1), seed=7)
damp = mix("#8f7c61", "#6b5b46", low.smoothstep(0.7, 0.3)) * (0.7 + 0.6 * sand)
col  = mix(mix(damp, "#4f4436", wet * 0.6), "#e6dfd0", max(foam * 0.6, sh.height.smoothstep(0.2, 0.5) * 0.9))
material(relief=0.014, tile_size=1.2, base=surface(albedo=col, roughness=mix(0.48 + 0.14 * sand, 0.05, wet), height=max(h, 0.36 + 0.2 * tide - 0.02) + 0.02 * sand * (1 - wet) + 0.08 * sh.height))
