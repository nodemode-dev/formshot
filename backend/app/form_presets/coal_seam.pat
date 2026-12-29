# Broken coal, 60 cm across: jet cubes with mirror faces, dull bands, rust stains and glittering dust
p    = rocks(size=0.14, smallest=0.01, large=0.25, amount=1, chunky=0.75, rough=0.35, rounding=0, seed=1)
r, f = tile_random(p.id, seed=2).value, tile_random(p.face, seed=3).value
shiny = 0.6        # share of bright faces
d    = fine_detail(id=p.id, size=0.02, specks=0.3, pits=0.25, seed=4)
band = 0.5 + 0.5 * sin((p.uv.y * 5 + r * 6) * 3.1416 + 2 * d.tint)
bright = (shiny - f + 0.25 * (band - 0.5)).smoothstep(0, 0.15)
col  = mix("#353335", "#201f22", bright) * (0.75 + 0.6 * d.tone)
col  = mix(col, "#7a5236", (fbm(freq=6, octaves=8, gain=0.7, seed=5) - 0.66).smoothstep(0, 0.15) * 0.5)
dust = mix("#1f1e1f", "#3d3b3c", fbm(freq=128, octaves=4, gain=1.0, seed=6))
material(relief=0.09, tile_size=0.6, base=surface(albedo=mix(col, dust, p.ground), roughness=mix(0.72, 0.14 + 0.1 * d.tone, bright * (1 - p.ground)), height=p.height + 0.008 * d.height))
