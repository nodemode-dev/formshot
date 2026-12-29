# Crumpled kraft paper, 30 cm across: flattened out again, sharp facets, whitened creases
crush = 0.7        # depth of the creases
f    = folded(count=(2, 2), fold=0.05, rumple=0.7, crumple=1, stiff=0.9, uneven=0.9, seed=1)
g    = folded(count=(5, 5), fold=0, rumple=0.5, crumple=1, stiff=1, uneven=1, seed=2)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=3)
strp = waves(shape="sine", freq=(0, 60))
fib  = scratches(count=3500, length=(0.004, 0.016), width=0.0009, angle_spread=180, curve=0.5, seed=4)
crease = max(f.crease, 0.6 * g.crease)
col  = mix("#9c7446", "#c19a69", 0.55 * fine + 0.25 * strp + 0.2 * fib)
material(relief=0.045, tile_size=0.3, base=surface(albedo=mix(col, "#dcc09a", crease * 0.35), roughness=0.78 + 0.08 * fine, height=crush * (0.65 * f.height + 0.35 * g.height) + 0.006 * fine))
