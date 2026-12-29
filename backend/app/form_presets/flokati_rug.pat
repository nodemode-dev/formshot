# Flokati rug, 50 cm across: long matted locks of white wool hanging in twisted curls, greek shepherd rug, warm shadows at the root
curly = 0.8        # twist in the locks
p    = pile(count=20, kind="cut", lean=1.0, angle=262, stray=0.6, clump=0.55, splay=0.35, fibres=26, twist=curly, uneven=1.0, seed=351)
r    = tile_random(p.id, seed=352).value
fuzz = fbm(freq=150, octaves=4, gain=1.0, seed=353)
hair = scratches(count=900, length=(0.04, 0.16), width=0.0009, angle_spread=180, curve=1.0, seed=354)
col  = mix("#8a7358", mix("#d9c8a6", "#ebe2cd", r), (1.25 * p.tone - 0.1).clamp()) * (1 - 0.35 * p.gap) * (0.88 + 0.2 * fuzz)
material(relief=0.09, tile_size=0.5, base=surface(albedo=mix(col, "#ece6d8", hair * 0.35), roughness=0.93, height=p.height + 0.02 * hair))
