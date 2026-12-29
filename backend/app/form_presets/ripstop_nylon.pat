# Ripstop nylon, 12 cm across: thin orange cloth ruled into small squares by doubled threads, crinkled, a dull coating behind
crinkle = 0.5      # fold marks from the pack
w    = weave(count=300, rows=300, width=1.15, rough=0.1, fibres=6, hairs=0, seed=1)
gx   = waves(shape="sine", freq=(20, 0)).smoothstep(0.94, 0.99)
gy   = waves(shape="sine", freq=(0, 20)).smoothstep(0.94, 0.99)
grid = max(gx, gy)
f    = folded(count=(3, 3), fold=0.35, rumple=0.6, crumple=0.8, stiff=0.7, uneven=0.7, seed=2)
soft = fbm(freq=4, octaves=5, gain=0.6, seed=3)
cloth = mix("#b8501a", "#e8813a", 0.4 * w.tone + 0.3 * soft + 0.35 * grid)
material(relief=0.045, tile_size=0.12, base=surface(albedo=mix(cloth, "#f0a873", f.crease * 0.3), roughness=0.38 + 0.12 * f.crease + 0.1 * w.tone, height=crinkle * f.height + 0.018 * grid + 0.008 * w.height))
