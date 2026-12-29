# White road marking, 60 cm across: thick melted paint over dark chippings, glass beads, tyre-black, crazed and lifting
black = 0.4        # rubber from tyres
g    = aggregate(size=0.02, smallest=0.005, amount=0.9, seed=1)
soft = fbm(freq=4, octaves=8, gain=0.67, seed=2)
craze = fractures(mode="network", scale=9, width=0.003, wiggle=0.4, branches=0.6, seed=3).depth
bead = scatter(count=4500, size=0.0022, scale=(0.6, 1), softness=1, evenness=0.2, seed=4)
gap  = max((g.height + 0.5 * soft - 1.08).smoothstep(0, 0.05), craze.smoothstep(0.25, 0.5))
d    = fine_detail(size=0.02, specks=0.35, pits=0.4, seed=5)
drag = aniso_noise(scale=(60, 4), octaves=4, gain=0.7, seed=6)
white = mix("#c9c7bd", "#eceae0", 0.7 * d.tone + 0.3 * bead)
white = mix(white, "#55534f", (0.5 * drag + 0.5 * soft).smoothstep(0.42, 0.72) * black)
road = mix("#3d3b39", "#6b6762", g.height * d.tone * 1.4)
material(relief=0.007, tile_size=0.6, base=surface(albedo=mix(white, road, gap), roughness=mix(0.62 - 0.2 * bead, 0.9, gap), height=mix(0.62 + 0.22 * g.height + 0.05 * bead, 0.55 * g.height, gap) + 0.04 * d.height))
