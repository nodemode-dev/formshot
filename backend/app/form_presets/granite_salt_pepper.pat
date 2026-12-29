# Salt and pepper granite, 40 cm across: grains of white feldspar, grey quartz and black mica, polished
mica = 0.28        # share of black grains
a    = worley(scale=70, bend=0.6, seed=1)
b    = worley(scale=130, bend=0.6, seed=2)
ra, rb = tile_random(a.id, seed=3).value, tile_random(b.id, seed=4).value
drift = fbm(freq=6, octaves=5, gain=0.6, seed=5) - 0.5
pale = ramp(ra, [(0, "#b9b7b3"), (0.35, "#dcd9d3"), (0.7, "#9b9a99"), (0.88, "#cfc4b6")], interpolation="constant")
dark = (mica + 0.5 * drift - rb).smoothstep(0, 0.02)
d    = fine_detail(size=0.006, specks=0.4, pits=0.06, seed=6)
stone = mix(pale * (0.6 + 0.8 * d.tone), "#232325", dark * 0.93)
glint = (rb - 0.985).smoothstep(0, 0.002)
material(relief=0.0004, tile_size=0.4, base=surface(albedo=mix(stone, "#8c8c8c", glint * dark), roughness=0.1 + 0.12 * dark + 0.06 * d.tone, height=0.5 + 0.1 * d.height + 0.05 * ra))
