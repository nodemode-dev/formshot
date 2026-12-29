# Rainforest canopy, 120 m across: cauliflower crowns of every green packed edge to edge, a few in yellow and red flower, bare giants
bloom = 0.35       # crowns in flower
a    = scatter(count=260, size=0.075, scale=(0.35, 1), evenness=0.45, profile="dome", softness=1, rough=0.45, outline="natural", value=(0.45, 1), seed=61)
b    = scatter(count=900, size=0.032, scale=(0.4, 1), evenness=0.2, profile="dome", softness=1, rough=0.5, outline="natural", value=(0.3, 0.65), seed=62)
w    = worley(scale=64, bend=0.5, seed=63)
w2   = worley(scale=150, bend=0.4, seed=64)
q2   = tile_random(w.id, seed=65).value
bg   = (a.height - b.height).smoothstep(-0.02, 0.02)
r    = mix(tile_random(b.id, seed=66).value, tile_random(a.id, seed=67).value, bg)
k    = mix(tile_random(b.id, seed=68).value, tile_random(a.id, seed=69).value, bg)
top  = max(a.height, b.height)
puff = (1 - w.f1 * w.f1).clamp() * (0.6 + 0.5 * q2) + 0.4 * (1 - w2.f1).clamp()
h    = 0.8 * top + 0.22 * puff
low  = top.smoothstep(0.35, 0.05)
gr   = ramp(r, ["#3a5a2a", "#557a35", "#2f4f33", "#6f8f42", "#46693a", "#83964e"]) * (0.45 + 0.6 * puff)
flo  = ramp(r, [(0, "#d8b63c"), (0.5, "#c0563a"), (1, "#c99ab0")], interpolation="constant") * (0.5 + 0.55 * puff)
gr   = mix(gr, flo, (k - 1 + 0.35 * bloom).smoothstep(0, 0.01) * puff.smoothstep(0.35, 0.6))
gr   = mix(gr, "#a39c8a", (0.05 - k).smoothstep(0, 0.01) * w.border.smoothstep(0.12, 0.02))
material(relief=0.085, tile_size=120, base=surface(albedo=mix(gr, "#26301f", low * 0.8), roughness=0.85, height=h))
