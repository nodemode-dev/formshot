# Acoustic foam, 50 cm across: soft pyramids in graphite, open cells, blunt tips, dust on the upward faces
blunt = 0.35       # how rounded the tips are
a    = waves(shape="triangle", freq=(8, 0), phase=0)
b    = waves(shape="triangle", freq=(0, 8), phase=0)
pyr  = min(a, b)
h    = pyr.pow(0.8) * (1 - blunt * pyr.smoothstep(0.7, 1) * 0.25)
cell = worley(scale=150, bend=0.3, seed=1).border.smoothstep(0.25, 0.0)
soft = fbm(freq=6, octaves=7, gain=0.65, seed=2)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=3)
col  = mix("#2b2d31", "#54575c", 0.5 * cell + 0.3 * fine + 0.2 * h)
material(relief=0.09, tile_size=0.5, base=surface(albedo=mix(col, "#8c8a86", h.smoothstep(0.5, 1) * soft.smoothstep(0.45, 0.7) * 0.4), roughness=0.95, height=h + 0.012 * cell + 0.01 * fine))
