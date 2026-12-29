# Old oak bark, 60 cm across: deep upright furrows between corky ridges, grey-green algae on the crowns
moss = 0.4         # green on the crowns
a    = worley(scale=12, stretch=4, along="y", bend=0.8, seed=1)
b    = worley(scale=22, stretch=3, along="y", bend=0.8, seed=2)
flow = vec2(fbm(freq=5, octaves=5, gain=0.6, seed=3) - 0.5, fbm(freq=5, octaves=5, gain=0.6, seed=4) - 0.5)
big  = warp(a.border, by=flow, amount=0.06).smoothstep(0.0, 0.3)
mid  = warp(b.border, by=flow, amount=0.05).smoothstep(0.0, 0.25)
d    = fine_detail(size=0.03, specks=0.4, pits=0.4, cracks=0.5, seed=5)
h    = big.pow(0.8) * (0.65 + 0.35 * mid)
bark = palette(colors=[(0, "#5a4a3c"), (0.4, "#75624f"), (0.7, "#8d7a65"), (1, "#463a30")], size=0.08, speckle=0.4, seed=6) * (0.4 + 0.35 * h + 0.75 * d.tone)
algae = fbm(freq=6, octaves=8, gain=0.7, seed=7).smoothstep(0.62 - 0.25 * moss, 0.75) * h.smoothstep(0.45, 0.8)
material(relief=0.05, tile_size=0.6, base=surface(albedo=mix(bark, mix("#6d7a4a", "#98a27a", d.tint), algae * 0.7), roughness=0.92, height=0.85 * h + 0.14 * d.height))
