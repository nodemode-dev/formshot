# Chrysocolla, 12 cm across: peacock blue and green crusts in rounded pools, each with paler shore lines, over rusty copper earth

earth = 0.35       # rusty ground showing
hill = warp(fbm(freq=4, octaves=6, gain=0.52, seed=3161), amount=0.05, freq=6, octaves=3, seed=3162).auto_levels()
w = worley(scale=8, bend=0.5, seed=3163)
own = tile_random(w.id, seed=3164).value
d = fine_detail(size=0.02, specks=0.3, pits=0.08, seed=3165)
mottle = fbm(freq=16, octaves=7, gain=0.66, seed=3166)
v = 0.7 * hill + 0.3 * (1 - w.f1) + 0.12 * (mottle - 0.5)
shore = 0.5 + 0.5 * sin(6.2832 * v * 13)
pool = ramp(v + 0.22 * (own - 0.5), [(0.3, "#2f7f6a"), (0.45, "#3fa995"), (0.6, "#3fb0bd"), (0.75, "#2a86b0"), (0.92, "#2f5f9d")])
pool = mix(pool, "#bfe6dc", 0.5 * shore.smoothstep(0.7, 0.98))
cut = 0.18 + 0.5 * earth
ground_ = (cut - v + 0.1 * (mottle - 0.5)).smoothstep(0, 0.02)
hem = (cut + 0.05 - v).smoothstep(0, 0.04) * (1 - ground_)
rust = ramp(mottle, [(0.3, "#4a2a1c"), (0.5, "#8a4f2c"), (0.7, "#b57a45")])
stone = mix(mix(pool, "#2f6b43", 0.75 * hem), rust, ground_) * (0.76 + 0.48 * d.tone)
material(relief=0.005, tile_size=0.12, base=surface(albedo=stone, roughness=mix(0.16, 0.5, ground_) + 0.1 * d.tone, height=0.5 + 0.25 * v - 0.12 * ground_ + 0.08 * d.height))
