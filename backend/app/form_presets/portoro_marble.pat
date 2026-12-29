# Portoro marble, 1.2 m across: deep black marble with golden chains of veins that split into loops, a white thread here and there

gold = 0.6         # strength of the gold
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=1081) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=1082) - 0.5)
a = worley(scale=12, stretch=3, along="x", bend=0.5, seed=1083)
b = worley(scale=32, stretch=2, along="x", bend=0.5, seed=1084)
ea = warp(a.border, by=flow, amount=0.14)
eb = warp(b.border, by=flow, amount=0.14)
row = warp(waves(shape="sine", freq=(1, 3)), by=flow, amount=0.3)
grain_ = fbm(freq=20, octaves=6, gain=0.65, seed=1085)
near = row.smoothstep(0.42, 0.85)
chain = (0.11 * (0.3 + near) * grain_ * 1.4 - ea).smoothstep(0, 0.02) * near.smoothstep(0, 0.4)
knots = (0.2 * near * grain_ - eb).smoothstep(0, 0.03) * near.smoothstep(0.5, 0.9)
thread = warp(fbm(freq=4, octaves=8, gain=0.55, mode="ridged", seed=1086), by=flow, amount=0.2).smoothstep(0.86, 0.97)
d = fine_detail(size=0.015, specks=0.25, pits=0.04, seed=1087)
black = mix("#1f1f21", "#303033", grain_)
vein = mix("#8d6427", "#d7b15c", (0.3 * d.tint + 1.2 * grain_ - 0.2).clamp())
stone = mix(mix(black, "#cfcabd", 0.8 * thread), vein, (gold * 1.5 * max(chain, knots)).clamp()) * (0.68 + 0.64 * d.tone)
material(relief=0.0005, tile_size=1.2, base=surface(albedo=stone, roughness=0.08 + 0.08 * d.tone, height=0.5 + 0.08 * d.height))
