# Hailstones on the ground, 50 cm across: white and clear balls of ice, some knobbly, melting on dark wet soil, dents where they hit
storm = 0.5        # how many lie there
a    = scatter(count=int(60 + 360 * storm), size=0.032, scale=(0.35, 1), evenness=0.25, profile="dome", softness=1, rough=0.25, outline="natural", value=(0.6, 1), seed=181)
b    = scatter(count=int(100 + 600 * storm), size=0.011, scale=(0.4, 1), profile="dome", softness=1, rough=0.2, seed=182)
r, q = tile_random(a.id, seed=183).value, tile_random(b.id, seed=184).value
g    = rocks(size=0.035, smallest=0.005, large=0.12, amount=0.95, chunky=0.6, rough=0.8, rounding=0.5, seed=185)
d    = fine_detail(id=g.id, size=0.02, specks=0.4, pits=0.4, seed=186)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=187)
lay  = 0.5 + 0.5 * sin(a.height * 26 + 6 * r)
in_  = fbm(freq=60, octaves=4, gain=0.8, seed=188)
o1, o2 = a.height.smoothstep(0.03, 0.16), b.height.smoothstep(0.03, 0.16) * 0.95
soil = palette(id=g.id, colors=[(0, "#473727"), (0.5, "#594634"), (1, "#36291e")], size=0.09, seed=189) * (0.55 + 0.9 * d.tone)
wet  = (soft - 0.45).smoothstep(0, 0.1)
ia   = mix(mix("#a5bfcb", "#eceeed", (0.45 * lay + 0.7 * in_).clamp()), "#8fa9b6", (r - 0.7).smoothstep(0, 0.1) * 0.6)
ib   = mix("#c3d3da", "#efefed", q)
h    = 0.32 * g.height + 0.12 * soft
h    = max(h, max(o2 * (0.16 + 0.3 * b.height), o1 * (0.2 + 0.72 * a.height)))
material(relief=0.055, tile_size=0.5, base=surface(albedo=mix(mix(soil, ib, o2), ia, o1), roughness=mix(0.92 - 0.5 * wet, 0.12 + 0.2 * in_, max(o1, o2)), height=h))
