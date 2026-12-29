# Polished concrete, 2 m across: ground to show fine sand and odd pebbles, cloudy, sealed, with a saw-cut joint
shine = 0.6        # sealer gloss
a    = worley(scale=120, bend=0.4, seed=1)
b    = worley(scale=34, bend=0.4, seed=2)
ra, rb = tile_random(a.id, seed=3).value, tile_random(b.id, seed=4).value
cloud = fbm(freq=3, octaves=10, gain=0.68, seed=5)
grit = a.border.smoothstep(0.1, 0.16) * (0.5 - ra).smoothstep(0, 0.01)
peb  = (b.border - 0.12).smoothstep(0, 0.02) * (0.14 - rb).smoothstep(0, 0.01) * cloud.smoothstep(0.4, 0.55)
crk  = fractures(mode="lines", count=2, angle=60, angle_spread=60, width=0.0012, wiggle=0.6, branches=0.5, seed=6).depth
cut  = max((0.0012 - abs(tiles(count=(1, 1), gap=0, bevel=0, align="edge").uv.x - 0.5)).smoothstep(0, 0.0006), 0)
d    = fine_detail(size=0.02, specks=0.35, pits=0.15, seed=7)
grey = ramp(cloud, [(0.25, "#7f7e7b"), (0.5, "#99978f"), (0.75, "#b3b1a8")]) * (0.7 + 0.6 * d.tone)
col  = mix(mix(grey, mix("#6b665e", "#c4bcab", (ra * 2).clamp()), grit * 0.4), mix("#5a5652", "#a49a8a", (rb * 7).clamp()), peb * 0.75)
material(relief=0.0015, tile_size=2.0, base=surface(albedo=mix(col, "#3b3936", max(cut, crk.smoothstep(0.3, 0.7) * 0.7)), roughness=0.5 - 0.36 * shine + 0.14 * cloud + 0.05 * d.tone + 0.4 * cut, height=0.7 + 0.1 * cloud + 0.05 * d.height - 0.6 * cut - 0.2 * crk))
