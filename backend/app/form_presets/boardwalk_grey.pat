# Boardwalk, 1.6 m across: thick silvered decking with gaps, screw heads in pairs, sand blown into the grain
sandy = 0.4        # sand on the boards
b    = planks(count=(9, 1), direction="y", joints=False, gap=0.01, bevel=0.005, height_var=0.15, wear=0.55, seed=1)
w    = wood_grain(uv=b.uv, id=b.id, ring_scale=9, ring_warp=0.35, fiber_scale=190, fiber_strength=0.8, knots=0.25, checks=0.5, seed=2)
r    = tile_random(b.id, seed=3).value
screw = points([(0.3, 0.25), (0.7, 0.25), (0.3, 0.75), (0.7, 0.75)], repeat=(9, 1), size=0.0045, profile="flat", seed=4)
grey = ramp(w.grain, [(0, "#59534c"), (0.4, "#857d73"), (0.75, "#a69e93"), (1, "#c3bbaf")]) * (0.85 + 0.25 * r)
grey = mix(mix(grey, "#4a3d32", w.knots * 0.6), "#1f1b17", w.checks * 0.85)
drift = (fbm(freq=4, octaves=8, gain=0.66, seed=5) - 0.72 + 0.4 * sandy + 0.25 * (1 - w.height)).smoothstep(0, 0.16) * (1 - b.gap)
grain_ = fbm(freq=128, octaves=4, gain=1.0, seed=6)
col  = mix(mix(grey, "#8a8c8d", screw.height), mix("#b89b6e", "#dcc49a", grain_), drift * 0.85)
material(relief=0.014, tile_size=1.6, base=surface(albedo=mix(col, "#14110e", b.gap), roughness=0.9, height=0.7 * b.height + (0.2 * w.height - 0.06 * screw.height + 0.04 * drift) * (1 - b.gap)))
