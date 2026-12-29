# Fly eye, 1 mm across: hexagon lenses packed in a dome, ruby to emerald sheen, a bristle at each corner
sheen = 0.7        # rainbow sheen
c    = hex(count=(14, 16), gap=0.004, bevel=0.032, seed=1971)
r    = tile_random(c.id, seed=1972).value
dome = (1 - (1 - c.height).pow(2)).clamp().pow(0.6)
bow  = warp(waves(shape="sine", freq=(0, 2)), amount=0.09, freq=2, octaves=2, seed=1973) + 0.07 * (r - 0.5)
hue  = ramp(bow, [(0.05, "#7a1a2a"), (0.3, "#b8323a"), (0.5, "#c98a3a"), (0.65, "#5fa84a"), (0.85, "#2a8a8a"), (1, "#4a5ab0")])
fine = fbm(freq=90, octaves=4, gain=0.8, seed=1974)
red  = mix("#5a1f22", "#8f3434", 0.6 * dome + 0.3 * r)
col  = mix(red, hue, sheen) * (0.45 + 0.6 * dome)
material(relief=0.022, tile_size=0.001, base=surface(albedo=mix("#2a1c1e", col, dome.smoothstep(0.1, 0.4)), roughness=0.16 + 0.1 * fine, height=0.75 * dome + 0.02 * fine))
