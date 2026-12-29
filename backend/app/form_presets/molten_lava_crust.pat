# Molten lava, 2 m across: plates of black crust drifting on glowing rock, yellow-white in the widest cracks, red at the rims
heat = 0.6         # how much glow shows
w    = worley(scale=6, bend=0.6, seed=1)
v    = worley(scale=17, bend=0.6, seed=2)
flow = vec2(fbm(freq=4, octaves=5, gain=0.55, seed=3) - 0.5, fbm(freq=4, octaves=5, gain=0.55, seed=4) - 0.5)
c1   = warp(w.border, by=flow, amount=0.07)
c2   = warp(v.border, by=flow, amount=0.05)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=5)
open_ = max((0.05 + 0.14 * heat * soft - c1).smoothstep(0, 0.1), 0.7 * (0.02 + 0.12 * heat * (soft - 0.35) - c2).smoothstep(0, 0.07))
d    = fine_detail(size=0.03, specks=0.3, pits=0.4, cracks=0.4, seed=6)
r    = tile_random(w.id, seed=7).value
crust = mix("#262222", "#4b4442", 0.6 * d.tone + 0.4 * r)
hot  = ramp(open_, [(0, "#000000"), (0.15, "#5a0a02"), (0.45, "#e0390a"), (0.75, "#ff9420"), (1, "#ffe27a")])
rock = 0.55 + 0.12 * r + 0.2 * d.height + 0.18 * c1.smoothstep(0, 0.4)
material(relief=0.05, tile_size=2.0, base=surface(albedo=mix(crust, "#7a2a12", open_.smoothstep(0.1, 0.5)), roughness=0.85 - 0.4 * open_, height=mix(rock, 0.12 + 0.06 * soft, open_.smoothstep(0.05, 0.5)), emissive=hot * 5))
