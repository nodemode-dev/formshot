# Pool caustics, 3 m across: net of bright dancing light lines on the floor of a sunlit pale blue pool
f = vec2(fbm(freq=4, octaves=3, gain=0.5, seed=71) - 0.5, fbm(freq=4, octaves=3, gain=0.5, seed=72) - 0.5)
sun  = 0.6         # strength of the light lines
a    = warp(worley(scale=6, bend=0, jitter=0.9, seed=73).edge, by=f, amount=0.11)
b    = warp(worley(scale=9, bend=0, jitter=0.9, seed=74).edge, by=f, amount=0.12)
c    = warp(worley(scale=16, bend=0, jitter=0.9, seed=75).edge, by=f, amount=0.09)
la   = (1 - a).clamp().pow(7)
lb   = (1 - b).clamp().pow(7)
lc   = (1 - c).clamp().pow(6)
var  = fbm(freq=5, octaves=3, gain=0.5, seed=76)
li   = (la * 0.75 + lb * 0.6 * var.smoothstep(0.3, 0.6) + lc * 0.3 + 0.9 * la * lb).clamp()
wav  = fbm(freq=6, octaves=2, gain=0.35, seed=77)
col  = mix(ramp(var, [(0.3, "#3f9fb8"), (0.6, "#62b7c8")]), "#e8efe6", li * (0.25 + 0.75 * sun))
material(relief=0.012, tile_size=3, base=surface(albedo=col, roughness=0.04, height=wav + 0.2 * fbm(freq=15, octaves=2, gain=0.4, seed=78), emissive=mix("#000000", "#bfe6e0", li * li * 0.35 * sun)))
