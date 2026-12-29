# Burnt ground, 1.4 m across: scorched earth after a fire, white ash ghosts of sticks, charcoal lumps, baked orange patches
ash  = 0.5         # how much white ash lies
soft = fbm(freq=4, octaves=8, gain=0.66, seed=221)
hot  = fbm(freq=3, octaves=7, gain=0.62, seed=222)
tw   = debris(size=0.17, smallest=0.012, wide=0.07, amount=0.45, small=0.5, split=0.25, chips=0.4, bend=0.5, torn=0.5, chipped=0.8, seed=223)
r    = tile_random(tw.id, seed=224).value
d    = fine_detail(size=0.025, specks=0.5, pits=0.5, seed=225)
pow_ = fbm(freq=90, octaves=5, gain=0.9, seed=226)
chk  = worley(scale=60, bend=0.4, seed=227).border
halo = tw.cover.blur(0.012)
drift = (soft + 0.5 * halo - 0.95 + 0.55 * ash).smoothstep(0, 0.2)
bake = (hot - 0.56).smoothstep(0, 0.1)
soil = mix(mix("#2e2925", "#463c34", d.tone), mix("#8a4a2c", "#b0683d", d.tone), bake * 0.8)
gash = mix("#a9a6a0", "#e3e0da", pow_)
char = mix("#26262a", "#4b4a4c", 0.6 * tw.grain + 0.4 * d.tone) * (0.85 + 0.3 * r)
char = mix(char, "#c9c6c0", (0.3 - r).smoothstep(0, 0.05) * 0.85)
on   = tw.cover
h    = 0.35 * soft + 0.16 * drift + 0.05 * pow_ + 0.05 * d.height
h    = mix(h, h + 0.12 + 0.5 * tw.height - 0.1 * (0.08 - chk).smoothstep(0, 0.08), on)
material(relief=0.045, tile_size=1.4, base=surface(albedo=mix(mix(soil, gash, drift * (0.5 + 0.5 * pow_)), char, on), roughness=mix(0.96, 0.6 + 0.3 * r, on), height=h))
