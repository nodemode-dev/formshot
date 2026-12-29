# Popcorn, 15 cm across: burst white clouds with butter-yellow hollows and brown hulls, salted
w    = worley(scale=9, bend=0.6, seed=1)
v    = worley(scale=24, bend=0.5, seed=2)
u    = worley(scale=60, bend=0.4, seed=3)
r    = tile_random(w.id, seed=4).value
butter = 0.5       # butter and hulls
puff = (1 - w.f1 * w.f1).clamp()
lobe = (1 - v.f1 * v.f1).clamp()
bub  = (1 - u.f1 * u.f1).clamp()
h    = 0.5 * puff * w.border.smoothstep(0, 0.2) + 0.32 * lobe * v.border.smoothstep(0, 0.15) + 0.1 * bub + 0.12 * r
hull = (tile_random(v.id, seed=5).value - 0.86).smoothstep(0, 0.02) * (1 - lobe).smoothstep(0.2, 0.6)
deep = h.smoothstep(0.55, 0.2)
col  = mix(mix("#ece5d2", "#e8c45f", (deep + 0.3 * fbm(freq=12, octaves=5, gain=0.6, seed=6)).smoothstep(0.3, 1) * (0.3 + butter)), "#8f5a1e", hull)
material(relief=0.06, tile_size=0.15, base=surface(albedo=mix(col, "#7a5420", h.smoothstep(0.22, 0.05) * 0.7), roughness=0.62 - 0.2 * butter * deep, height=h))
