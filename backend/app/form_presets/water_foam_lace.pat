# Sea foam lace, 2.2 m across: net of white foam stretched over green water after a wave, round holes of every size
f = vec2(fbm(freq=3, octaves=4, gain=0.5, seed=41) - 0.5, fbm(freq=3, octaves=4, gain=0.5, seed=42) - 0.5)
foam = 0.55        # how thick the foam lies
a    = warp(worley(scale=6, bend=0.25, seed=43).border, by=f, amount=0.16)
b    = warp(worley(scale=15, bend=0.2, seed=44).border, by=f, amount=0.13)
c    = warp(worley(scale=38, bend=0.1, seed=45).border, by=f, amount=0.1)
den  = warp(fbm(freq=3, octaves=5, gain=0.55, seed=46), by=f, amount=0.1)
w    = 0.02 + 0.2 * (den - 0.35 + 0.3 * foam).clamp()
net  = max((w * 1.1 - a).smoothstep(-0.015, 0.03), max((w * 1.2 - b).smoothstep(-0.02, 0.04) * den.smoothstep(0.35, 0.5), (w * 1.5 - c).smoothstep(-0.03, 0.05) * den.smoothstep(0.45, 0.6)))
bub  = worley(scale=130, seed=47)
q    = tile_random(bub.id, seed=48).value
rip  = fbm(freq=12, octaves=3, gain=0.5, seed=49)
col  = ramp(den, [(0.3, "#2c6466"), (0.5, "#43868a"), (0.7, "#6fa9a4")])
wh   = mix("#cfdcdb", "#f0eee8", 0.4 * q + 0.6 * net) * (0.85 + 0.2 * bub.f1)
material(relief=0.02, tile_size=2.2, base=surface(albedo=mix(col, wh, net), roughness=0.05 + 0.5 * net, height=0.5 * rip + 0.35 * net * (0.6 + 0.4 * bub.f1)))
