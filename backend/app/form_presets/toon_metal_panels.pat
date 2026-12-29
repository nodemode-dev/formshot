# Cartoon metal panels, 2.4 m across: fat rounded panels with big bolts
chips = 0.4        # chipped corners
t    = tiles(count=(3, 3), gap=0.012, bevel=0.02, height_var=0.1, corner=0.014, seed=1)
r    = tile_random(t.id, seed=2).value
n1   = fbm(freq=7, octaves=3, gain=0.42, seed=3)
face = t.height.smoothstep(0.1, 0.4)
rim  = face * (1 - t.height.smoothstep(0.55, 0.95))
nick = (n1 - 0.75 + 0.3 * chips).smoothstep(0, 0.03) * rim
bolt = points([(0.14, 0.14), (0.86, 0.14), (0.14, 0.86), (0.86, 0.86)], repeat=(3, 3), size=0.017, profile="dome", seed=4).height
col  = mix("#6f8494", "#8aa0b0", (0.6 * r + 0.8 * (n1 - 0.4)).smoothstep(0.3, 0.42))
col  = mix(mix(col, "#a9bdca", max(rim * 0.8, bolt.smoothstep(0.1, 0.3))), "#6f8494" * 0.45, 1 - face)
material(relief=0.045, tile_size=2.4, base=surface(albedo=col, roughness=0.4, height=0.75 * t.height + 0.05 * r - 0.2 * nick + 0.2 * bolt))
