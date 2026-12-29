# Pumice, 12 cm across: pale stone foam: long drawn bubbles with paper-thin silky walls, so light that it floats

drawn = 0.5        # how open the bubbles are
bend = vec2(fbm(freq=3, octaves=3, seed=411) - 0.5, fbm(freq=3, octaves=3, seed=412) - 0.5)
a = worley(scale=16, stretch=3, along="x", bend=0.5, seed=413)
b = worley(scale=45, stretch=3, along="x", bend=0.5, seed=414)
c = worley(scale=110, stretch=2, along="x", bend=0.4, seed=415)
wall = 0.3 - 0.22 * drawn
ha = warp((a.border - wall * 0.7).smoothstep(0, 0.22) * (tile_random(a.id, seed=416).value > 0.42), by=bend, amount=0.12)
hb = warp((b.border - wall).smoothstep(0, 0.25) * (tile_random(b.id, seed=417).value > 0.3), by=bend, amount=0.12)
hc = warp((c.border - wall).smoothstep(0, 0.3), by=bend, amount=0.12)
silk = warp(aniso_noise(scale=(10, 220), octaves=3, gain=0.7, seed=418), by=bend, amount=0.12)
deep = max(ha, 0.6 * hb, 0.3 * hc)
d = fine_detail(size=0.03, specks=0.4, pits=0.3, seed=419)
foam = palette(colors=[(0, "#cfcac0"), (0.5, "#ded9cf"), (0.85, "#bdb5a7")], size=0.2, seed=420)
stone = foam * (1.02 - 0.6 * deep) * (0.72 + 0.28 * silk + 0.3 * d.tone)
material(relief=0.045, tile_size=0.12, base=surface(albedo=stone, roughness=0.86 + 0.1 * d.tone, height=0.8 - 0.6 * ha - 0.22 * hb - 0.1 * hc + 0.05 * silk + 0.05 * d.height))
