# Glass pool mosaic, 40 cm across: mixed blues, cloudy glass with trapped streaks, some squares pearly, white joints
pearl = 0.2        # share of pearly squares
t    = tiles(count=(16, 16), gap=0.006, bevel=0.007, height_var=0.12, size_var=0.05, corner=0.004, seed=1)
r, s = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
swirl = warp(fbm(freq=20, octaves=6, gain=0.6, seed=4), amount=0.03, freq=12, seed=5)
face = t.height.smoothstep(0.03, 0.2)
glass = ramp(r, [(0, "#0f4f86"), (0.22, "#1d78ad"), (0.45, "#43a3c7"), (0.68, "#86cad8"), (0.86, "#2b5f9e")], interpolation="constant")
glass = mix(glass * 0.8, glass * 1.25 + 0.02, swirl.smoothstep(0.3, 0.7))
shine = (pearl - s).smoothstep(0, 0.01)
grout = mix("#c4c6c4", "#e2e3df", fbm(freq=128, octaves=4, gain=0.8, seed=6))
material(relief=0.006, tile_size=0.4, base=surface(albedo=mix(grout, mix(glass, glass * 0.6 + 0.3, shine * swirl), face),
    roughness=mix(0.85, 0.05 + 0.08 * swirl + 0.12 * shine, face), height=t.height + 0.05 * swirl * face))
