# Geyserite, 30 cm across: pearly white silica sinter in beaded knobs lined up along wavy splash rims
f = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=131) - 0.5, fbm(freq=3, octaves=3, gain=0.5, seed=132) - 0.5)
wet  = 0.35        # wet pools between the rims
rim  = warp(waves(shape="sine", freq=(1, 6), softness=0), by=f, amount=0.22).pow(1.6)
a    = worley(scale=30, bend=0.1, jitter=0.8, seed=133)
b    = worley(scale=74, bend=0.1, seed=134)
q    = tile_random(a.id, seed=135).value
bead = (1 - (a.f1 * 1.2).pow(2)).clamp().pow(0.6) * (0.35 + 0.75 * q)
fine = (1 - (b.f1 * 1.2).pow(2)).clamp()
d    = fine_detail(size=0.02, specks=0.3, pits=0.2, seed=136)
h    = 0.45 * rim + (0.1 + 0.42 * rim) * bead + 0.08 * fine
lev  = 0.08 + 0.3 * wet
pool = (lev - h).smoothstep(-0.02, 0.02)
sin_ = mix("#b9ada0", "#efebe4", (0.35 * rim + 0.55 * bead + 0.15 * fine).smoothstep(0.1, 0.75)) * (0.75 + 0.4 * d.tone)
sin_ = mix(sin_, "#c79a72", (0.35 - rim).smoothstep(0, 0.3) * fbm(freq=6, octaves=7, gain=0.65, seed=137).smoothstep(0.45, 0.65) * 0.7)
material(relief=0.05, tile_size=0.3, base=surface(albedo=mix(sin_, "#8fa6a2", pool * 0.7), roughness=mix(0.42 - 0.15 * bead, 0.05, pool), height=max(h, lev)))
