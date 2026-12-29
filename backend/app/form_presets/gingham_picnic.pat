# Gingham cotton, 24 cm across: blue and white checks, half-tones where the threads cross, washed soft with small puckers
pucker = 0.4       # washed-in unevenness
w    = weave(count=240, rows=240, width=1.0, across_width=1.0, rough=0.45, fibres=8, twist=0.4, hairs=0.1, seed=1)
cx   = waves(shape="square", freq=(8, 0), phase=0.125)
cy   = waves(shape="square", freq=(0, 8), phase=0.125)
blue = mix(cx, cy, w.across)
soft = fbm(freq=9, octaves=5, gain=0.55, seed=2)
r    = tile_random(w.id, seed=3).value
cloth = mix(mix("#cfcfca", "#f1f0ea", w.tone), mix("#25427a", "#5b7db8", w.tone), blue) * (0.82 + 0.16 * r + 0.1 * soft)
material(relief=0.006, tile_size=0.24, base=surface(albedo=cloth, roughness=0.84, height=0.18 * w.height + pucker * soft))
