# Sponged paint, 1 m across: dabs of a sea sponge in two tones of ochre and rose, open pores in every print, base coat showing
cover_ = 0.5       # how close the dabs lie
po   = worley(scale=60, bend=0.6, seed=289)
pq   = worley(scale=95, bend=0.6, seed=296)
pore = (0.6 * po.f1 + 0.4 * pq.f1).smoothstep(0.42, 0.55)
a    = scatter(count=int(60 + 170 * cover_), size=0.07, scale=(0.7, 1), profile="dome", softness=1, rough=1, outline="natural", evenness=0.5, seed=303)
b    = scatter(count=int(40 + 130 * cover_), size=0.06, scale=(0.7, 1), profile="dome", softness=1, rough=1, outline="natural", evenness=0.5, seed=310)
rag  = fbm(freq=40, octaves=5, gain=0.75, seed=317)
pa   = (a.height + 0.8 * (rag - 0.5) - 0.3).smoothstep(0, 0.08) * (1 - pore)
pb   = (b.height + 0.8 * (rag - 0.5) - 0.35).smoothstep(0, 0.08) * pore.smoothstep(0.9, 0.2) * (1 - (0.5 * po.f2).smoothstep(0.45, 0.5))
ra, rb = tile_random(a.id, seed=324).value, tile_random(b.id, seed=331).value
d    = fine_detail(size=0.02, specks=0.2, pits=0.1, seed=338)
material(relief=0.0015, tile_size=1, base=surface(albedo=mix(mix(mix("#ecdcb8", "#f0e6cc", d.tone), "#d29a4c", pa * (0.6 + 0.4 * ra)), "#bb6a58", pb * (0.55 + 0.4 * rb)), metallic=0, roughness=0.62 + 0.12 * d.tone, height=0.5 + 0.18 * pa + 0.18 * pb + 0.05 * d.height))
