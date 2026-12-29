# Hammertone enamel, 20 cm across: machine green pulled into round pools with bright silver lips
pools = 34         # pools across the tile (14 to 60)
w    = worley(scale=pools, bend=0.5, seed=1)
r    = tile_random(w.id, seed=2).value
bowl = w.border.smoothstep(0, 0.32)
swirl = fbm(freq=60, octaves=4, gain=0.7, seed=3)
chip = scatter(count=16, size=0.014, scale=(0.3, 1), profile="flat", rough=1, outline="auto", seed=4)
col  = mix("#8ba58f", "#33584a", bowl * (0.75 + 0.35 * swirl)) * (0.85 + 0.25 * r)
bare = chip.height.smoothstep(0.2, 0.5)
material(relief=0.0045, tile_size=0.2, base=surface(albedo=mix(col, "#5d5a55", bare), roughness=mix(0.22 + 0.14 * swirl, 0.65, bare), height=0.9 - 0.55 * bowl - 0.12 * bare + 0.05 * swirl))
