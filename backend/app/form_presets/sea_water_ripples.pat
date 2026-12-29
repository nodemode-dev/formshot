# Sea surface, 6 m across: crossing wind ripples on a longer swell, deep blue-green, foam threads where crests break
wind = 0.5         # height of the chop
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=1) - 0.5, fbm(freq=3, octaves=3, gain=0.5, seed=2) - 0.5)
s1   = warp(waves(shape="sine", freq=(3, 4)), by=flow, amount=0.16)
s2   = warp(waves(shape="sine", freq=(-5, 7)), by=flow, amount=0.13)
s3   = warp(fbm(freq=10, octaves=2, gain=0.4, seed=3), by=flow, amount=0.05)
s4   = fbm(freq=30, octaves=2, gain=0.4, seed=4)
h    = 0.4 * s1.pow(1.6) + 0.28 * s2.pow(1.5) + 0.24 * s3 * wind * 1.6 + 0.06 * s4
foam = (h + 0.25 * fbm(freq=30, octaves=6, gain=0.75, seed=5) - 0.78).smoothstep(0, 0.12)
lace = fbm(freq=22, octaves=5, gain=0.6, mode="ridged", seed=6).smoothstep(0.62, 0.85)
deep = ramp(h, [(0.1, "#1a3f4c"), (0.45, "#24606b"), (0.8, "#4f9a97")])
material(relief=0.035, tile_size=6.0, base=surface(albedo=mix(deep, "#e3eeee", foam * lace), roughness=0.05 + 0.5 * foam * lace, height=h))
