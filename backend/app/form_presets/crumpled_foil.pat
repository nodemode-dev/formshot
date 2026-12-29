# Kitchen foil, 25 cm across: crushed and smoothed again, thousands of tiny facets, dull and bright patches
crush = 0.7        # depth of the creases
a    = folded(count=(4, 4), fold=0.05, rumple=0.6, crumple=1, stiff=1, uneven=1, seed=1)
b    = worley(scale=14, bend=0.2, seed=2)
c    = worley(scale=32, bend=0.2, seed=3)
ra, rb, rc, rd = tile_random(b.id, seed=4).value, tile_random(b.id, seed=5).value, tile_random(c.id, seed=6).value, tile_random(c.id, seed=7).value
fac  = 0.55 * b.f1 * (ra - 0.5) + 0.35 * c.f1 * (rc - 0.5) + 0.3 * rb + 0.14 * rd
roll = aniso_noise(scale=(300, 6), octaves=3, gain=0.75, seed=8)
h    = crush * (0.55 * a.height + 0.6 * fac)
material(relief=0.045, tile_size=0.25, base=surface(albedo=mix("#c3c6c8", "#e2e4e5", 0.5 * roll + 0.5 * a.crease), metallic=1, roughness=0.14 + 0.12 * roll + 0.12 * rb, height=h.blur(0.0015) + 0.003 * roll))
