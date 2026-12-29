# White rust on zinc, 60 cm across: galvanised sheet that lay wet in the stack, chalky white blooms with grey rims, tide lines where water crept in
bloom = 0.5        # how much has gone white
w    = worley(scale=16, bend=0.35, seed=813)
sp   = tile_random(w.id, seed=820).value
wet  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=827), amount=0.06, freq=5, octaves=4, seed=834)
rag  = fbm(freq=22, octaves=7, gain=0.74, seed=841)
f    = wet + 0.35 * (rag - 0.5)
at   = 0.68 - 0.3 * bloom
rim  = (0.02 - abs(f - at + 0.03)).smoothstep(0, 0.02)
d    = fine_detail(size=0.02, specks=0.5, pits=0.3, seed=848)
on   = (f - at + 0.12 * (d.tone - 0.5)).threshold(0)
zinc = mix(mix("#8d9498", "#b9bfc3", sp), "#8b8e90", rim)
halo = on.blur(0.01) * (1 - on)
body = (f - at).smoothstep(0, 0.12)
material(relief=0.005, tile_size=0.6, base=surface(albedo=mix(mix(zinc, "#cfd1cf", halo * 0.4), mix("#c3c5c1", "#eeede6", 0.4 * d.tone + 0.6 * body), on), metallic=1 - on, roughness=mix(0.36 + 0.16 * sp + 0.2 * rim, 0.92, on), height=0.4 + 0.08 * sp + 0.16 * body + 0.12 * on * d.height))
