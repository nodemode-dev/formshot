# Skip-trowel ceiling, 1 m across: islands of plaster knocked flat with a smooth skin, left ragged between
cover_ = 0.5       # how much is troweled over
base_ = fbm(freq=9, octaves=6, gain=0.6, seed=1)
c    = colonies(size=0.1, levels=3, amount=0.2 + 0.5 * cover_, lobes=0.8, edge=0.5, rim_width=0.006, stretch=2, direction="x", form="patch", seed=2)
drag = aniso_noise(scale=(10, 90), octaves=4, gain=0.65, seed=3)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=4)
flat_ = c.height.smoothstep(0, 0.6)
col  = mix("#d3cfc6", "#ebe8e0", 0.4 * base_ + 0.3 * flat_ + 0.3 * fine)
material(relief=0.006, tile_size=1.0, base=surface(albedo=col, roughness=0.85 - 0.12 * flat_, height=0.3 * base_ + 0.08 * fine * (1 - flat_) + 0.5 * flat_ + 0.05 * drag * flat_))
