# Tar-sealed cracks, 4 m across: grey highway with wandering black ribbons of bitumen poured over every crack, tar snakes, shiny and flat
seal = 0.6         # width of the tar bands
worn = 0.5         # bleaching
ln   = fractures(mode="lines", count=3, angle=80, angle_spread=70, width=0.006, wiggle=0.8, branches=0.2, branch_width=0.8, reach=0.12, seed=1921)
wob  = fbm(freq=24, octaves=6, gain=0.6, seed=1922)
gap  = (wob + fbm(freq=5, octaves=2, seed=1923) - 0.72).smoothstep(0, 0.02)
band = (0.0045 + 0.0055 * seal + 0.004 * (wob - 0.5) - ln.dist).smoothstep(-0.0006, 0.0012) * gap
slit = (0.0014 - ln.dist).smoothstep(0, 0.0008) * (1 - band)
cloud = fbm(freq=18, octaves=6, gain=0.65, seed=1925)
soft = fbm(freq=3, octaves=9, gain=0.66, seed=1926)
raw  = (0.5 * soft + 0.8 * cloud - 0.15).clamp()
a    = aggregate(size=0.003, smallest=0.00075, amount=1, large=0.4, proud=1, rough=0.8, expose=0.35 + 0.65 * raw, seed=1927)
fine = fine_detail(size=0.04, specks=0.35, pits=0.15, seed=1928)
rock = ramp(tile_random(a.id, seed=1929).value, [(0, "#716e68"), (0.333, "#97928a"), (0.667, "#b3ada1"), (1, "#84807a")])
wall = mix("#4e4b47", rock, a.stone * (0.45 + 0.55 * raw)) * (0.55 + 0.9 * fine.tone) * (0.8 + 0.4 * soft) * (1 - 0.6 * a.hole)
wall = wall * (1 + 0.35 * worn * soft)
wall = mix(wall, "#242322" * (0.7 + 0.6 * wob), band * 0.96)
wall = mix(wall, "#2d2a27", 0.8 * slit)
material(relief=0.006, tile_size=4, base=surface(albedo=wall, roughness=mix(0.92, 0.22 + 0.25 * wob, band), height=a.height * (1 - 0.8 * band) + band * (0.95 + 0.2 * wob) - 0.7 * slit))
