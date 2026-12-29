# Knapped flint wall, 1 m across: split black nodules with white rinds set in lime, glassy where they broke
rind = 0.5         # thickness of the white rind
w    = worley(scale=12, bend=0.4, jitter=0.85, seed=1)
r, q = tile_random(w.id, seed=2).value, tile_random(w.id, seed=3).value
e    = w.border + 0.03 * (fbm(freq=50, octaves=5, gain=0.65, seed=4) - 0.5)
on   = e.smoothstep(0.075, 0.1)
skin = 1 - ((e - 0.1 - 0.06 * rind * q) / (0.03 + 0.06 * rind * q)).smoothstep(0, 1)
conch = fbm(freq=14, octaves=4, gain=0.5, mode="ridged", seed=5)
d    = fine_detail(size=0.02, specks=0.35, pits=0.2, seed=6)
whole = (0.22 - r).smoothstep(0, 0.01)
flint = ramp(q + 0.2 * (conch - 0.5), [(0, "#26282c"), (0.4, "#3d4046"), (0.7, "#5c5a57"), (1, "#7a6a55")]) * (0.75 + 0.5 * d.tone)
white = mix("#c9c3b4", "#ebe6da", d.tone)
stone = mix(flint, white, max(skin, whole * 0.9))
lime = mix("#a89f8b", "#cbc3b0", fbm(freq=100, octaves=5, gain=0.92, seed=7))
material(relief=0.03, tile_size=1.0, base=surface(albedo=mix(lime, stone, on), roughness=mix(0.94, 0.2 + 0.5 * max(skin, whole) + 0.1 * d.tone, on), height=mix(0.3 + 0.06 * d.height, 0.5 + 0.25 * e.smoothstep(0.1, 0.4) + 0.16 * conch * (1 - whole) + 0.12 * r, on)))
