# Rag-rolled paint, 1 m across: a twisted cloth rolled through wet glaze, crushed creases like silk paper, blue over cream
soft_ = 0.5        # softness of the print
a    = warp(worley(scale=9, bend=0.3, seed=414).edge, amount=0.05, freq=7, octaves=3, seed=421)
b    = warp(worley(scale=17, bend=0.3, seed=428).edge, amount=0.03, freq=12, octaves=3, seed=435)
c    = fbm(freq=16, octaves=5, gain=0.62, mode="ridged", seed=442)
cloud = fbm(freq=3, octaves=6, gain=0.6, seed=449)
print_ = (0.5 * (1 - a.smoothstep(0, 0.35)) + 0.4 * (1 - b.smoothstep(0, 0.3)) + 0.5 * c - 0.25).smoothstep(0.1, 0.45 + 0.4 * soft_)
d    = fine_detail(size=0.02, specks=0.2, pits=0.1, seed=456)
v    = (print_ * (0.6 + 0.6 * cloud)).clamp()
material(relief=0.0012, tile_size=1, base=surface(albedo=mix(mix("#e3dcc6", "#efe9d8", d.tone), "#5f88a8", v * 0.85), metallic=0, roughness=0.42 + 0.12 * d.tone - 0.1 * v, height=0.5 + 0.25 * v + 0.06 * d.height))
