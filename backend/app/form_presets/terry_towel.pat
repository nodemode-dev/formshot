# Terry towel, 12 cm across: rows of twisted cotton loops leaning every way, soft teal
p    = pile(count=48, kind="loop", lean=0.5, stray=0.6, clump=0.4, fibres=10, twist=0.8, uneven=0.7, seed=1)
r    = tile_random(p.id, seed=2).value
wash = fbm(freq=4, octaves=6, gain=0.62, seed=3)
fade = 0.35        # washed-out colour
col  = mix("#1f5a60", "#79b9ba", p.tone) * (0.75 + 0.25 * r) * (1 - 0.35 * p.gap)
material(relief=0.03, tile_size=0.12, base=surface(albedo=mix(col, "#b9d2d0", wash.smoothstep(0.45, 0.75) * fade * 0.5), roughness=0.95, height=p.height))
