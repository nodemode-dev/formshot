# Red bark mulch, 60 cm across: flat torn chips piled loose, fibres showing on every broken side
fade = 0.35        # how far the sun has paled it
h    = debris(size=0.13, smallest=0.012, wide=0.36, amount=1, small=0.9, split=0.5, chips=1, bend=0.05, torn=1, chipped=0.6, stray=1, seed=1)
r, s = tile_random(h.id, seed=2).value, tile_random(h.id, seed=3).value
d    = fine_detail(id=h.id, size=0.02, specks=0.35, pits=0.3, seed=4)
chip = ramp(r, [(0, "#6e3522"), (0.35, "#944c30"), (0.65, "#ad643b"), (0.88, "#c48f5e"), (1, "#5c3022")])
chip = mix(chip, "#a08b78", fade * s) * (0.35 + 0.75 * h.grain + 0.35 * d.tone)
chip = mix(chip, "#c99e6b", h.end * 0.5)
soil = mix("#1c130d", "#33241a", fbm(freq=80, octaves=5, gain=0.8, seed=5))
material(relief=0.045, tile_size=0.6, base=surface(albedo=mix(soil, chip, h.cover), roughness=0.9, height=h.height + 0.02 * d.height))
