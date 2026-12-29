# Toon water, 2 m across: flat turquoise with white caustic loops in two sizes and soft darker pools
loops_ = 0.5       # thickness of the white loops
flow = vec2(fbm(freq=3, octaves=2, gain=0.4, seed=1) - 0.5, fbm(freq=3, octaves=2, gain=0.4, seed=2) - 0.5)
a    = warp(worley(scale=6, bend=0.7, seed=3).border, by=flow, amount=0.08)
b    = warp(worley(scale=11, bend=0.7, seed=4).border, by=flow, amount=0.06)
zone = fbm(freq=2, octaves=2, gain=0.4, seed=5)
big  = (0.035 + 0.05 * loops_ * zone - a).smoothstep(0, 0.012)
small = (0.02 + 0.05 * loops_ * (1 - zone) - b).smoothstep(0, 0.015) * 0.45
base_ = mix(mix("#1f8fb5", "#2fb3c8", zone.smoothstep(0.42, 0.46)), "#56cfd6", zone.smoothstep(0.58, 0.62))
wave = 0.5 * zone + 0.5 * a.smoothstep(0, 0.4)
material(relief=0.02, tile_size=2.0, base=surface(albedo=mix(mix(base_, "#a9ecec", small), "#ebf7f3", big), roughness=0.14 + 0.3 * big, height=0.7 * (1 - wave) + 0.12 * big))
