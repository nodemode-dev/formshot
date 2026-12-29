# Sun-peeled paint, 50 cm across: pale green paint let go by the sun in long upright strips that curl outwards, silver-grey boards behind
peeled = 0.45      # how much has let go
g    = wood_grain(uv=tiles(count=(1, 1), gap=0, bevel=0, align="edge").uv, ring_scale=9, fiber_scale=120, splinters=0.6, knots=0, checks=0.3, seed=584)
grain = aniso_noise(scale=(110, 4), octaves=5, gain=0.7, seed=591)
soft = fbm(freq=4, octaves=8, gain=0.67, seed=598)
w    = worley(scale=24, stretch=6, along="y", bend=0.35, seed=605)
r, s = tile_random(w.id, seed=612).value, tile_random(w.id, seed=619).value
off  = (0.55 * r + 0.75 * soft - 0.98 + 0.75 * peeled).smoothstep(0, 0.02)
rag  = fbm(freq=30, octaves=5, gain=0.7, seed=626)
on   = ((1 - off) * (w.border + 0.02 * rag).smoothstep(0.018, 0.03)).threshold(0.5)
lift = (0.3 - w.border).smoothstep(0, 0.28) * (0.35 + 0.65 * s) * (soft + 0.3 * r).smoothstep(0.4, 0.8)
d    = fine_detail(size=0.02, specks=0.35, pits=0.2, seed=633)
paint = mix(mix("#9db8a2", "#c0d2bd", 0.5 * r + 0.5 * d.tone), "#dfe5d6", lift * 0.6)
wood = mix(mix("#7f7a72", "#b5afa4", grain), "#5b5047", max(g.checks, (0.4 - grain).clamp()) * 0.6)
shade = on.blur(0.006) * (1 - on)
material(relief=0.035, tile_size=0.5, base=surface(albedo=mix(mix(wood, "#4d463e", shade * 0.8), paint, on), metallic=0, roughness=mix(0.88, 0.5 + 0.14 * d.tone, on), height=0.25 + 0.1 * grain + on * (0.18 + 0.6 * lift) + 0.03 * d.height))
