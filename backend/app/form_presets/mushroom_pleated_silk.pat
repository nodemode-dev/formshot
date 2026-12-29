# Mushroom pleated silk, 16 cm across: hundreds of thin irregular upright pleats like the gills of a mushroom, clinging liquid silk in silvery lilac
fine_ = 0.5        # share of the smallest pleats
by_  = vec2(fbm(freq=3, octaves=2, gain=0.5, seed=472) - 0.5, 0.0)
a    = warp(aniso_noise(scale=(52, 1), octaves=2, gain=0.5, seed=293), by=by_, amount=0.045)
b    = warp(aniso_noise(scale=(130, 2), octaves=2, gain=0.6, seed=271), by=by_, amount=0.045)
g    = (0.7 * a.smoothstep(0.3, 0.7) + (0.15 + 0.35 * fine_) * b.smoothstep(0.3, 0.7))
drape = warp(waves(shape="sine", freq=(1, 2)), amount=0.08, freq=2, octaves=2, seed=599)
thr  = aniso_noise(scale=(40, 500), octaves=2, gain=0.8, seed=95)
nap  = fbm(freq=128, octaves=3, gain=0.9, seed=22)
body = ramp((0.8 * g + 0.12 * thr + 0.1 * drape).clamp(), [(0, "#7d7396"), (0.4, "#a59bbd"), (0.75, "#bfb7d2"), (1, "#dcd6e6")]) * (0.94 + 0.12 * nap)
material(relief=0.011, tile_size=0.16, base=surface(albedo=body * (0.7 + 0.3 * g.smoothstep(0.1, 0.5)), roughness=0.3 + 0.14 * thr + 0.08 * nap, height=0.75 * g + 0.3 * drape))
