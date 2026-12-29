# Mint chocolate ice cream, 15 cm across: scoop drags torn into ridges, icy crystals, dark shards
melt = 0.3         # softened, shiny spots
drag = warp(aniso_noise(scale=(5, 34), octaves=5, gain=0.62, seed=1), amount=0.08, freq=3, octaves=4, seed=2)
tear = warp(1 - abs(2 * aniso_noise(scale=(12, 30), octaves=4, gain=0.6, seed=3) - 1), amount=0.05, freq=6, octaves=3, seed=4)
crys = fbm(freq=90, octaves=5, gain=0.9, seed=5)
s    = scatter(count=46, shape="chip", size=0.03, scale=(0.25, 1), aspect=0.5, evenness=0.4, value=(0.7, 1), seed=6)
on   = s.height.smoothstep(0.1, 0.2)
soft = fbm(freq=5, octaves=4, gain=0.5, seed=7)
wet  = soft.smoothstep(0.6 - 0.1 * melt, 0.75) * melt
col  = mix("#8fcfae", "#d5f0e0", 0.4 * drag + 0.35 * tear + 0.25 * crys)
material(relief=0.045, tile_size=0.15, base=surface(albedo=mix(col, mix("#2b1710", "#4f2e1f", crys), on), roughness=0.62 - 0.5 * wet + 0.08 * crys - 0.15 * on, height=0.45 * drag + 0.25 * tear.pow(2) + 0.1 * crys * (1 - wet) + 0.16 * s.height + 0.1 * soft))
