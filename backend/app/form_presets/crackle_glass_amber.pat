# Crackle glass, 16 cm across: plunged hot into water and blown on, a net of healed cracks deep inside thick amber glass
cracks_ = 0.6      # strength of the cracks
depth = 0.5        # depth of the relief
w    = worley(scale=8, bend=0.45, seed=532)
v    = worley(scale=17, bend=0.45, seed=541)
big  = w.border.smoothstep(0.07, 0.0)
sml  = v.border.smoothstep(0.06, 0.0) * (tile_random(w.id, seed=549).value - 0.35).smoothstep(0, 0.1)
r    = tile_random(w.id, seed=560).value
tilt = warp(fbm(freq=9, octaves=2, seed=567), amount=0.04, seed=576)
net  = max(big, 0.6 * sml)
bub  = scatter(count=110, size=0.005, scale=(0.2, 1), softness=1, seed=584)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=595)
lum  = 0.4 * r + 0.35 * tilt + 0.25 * soft
material(relief=0.02, tile_size=0.16, base=surface(albedo=mix(ramp(lum, [(0.1, "#a85a12"), (0.45, "#d98a22"), (0.8, "#efb95a"), (1, "#f5d592")]), "#f0e3bd", net * cracks_ * 0.9),
    roughness=0.05 + 0.1 * net, height=(0.5 + 0.35 * w.border.smoothstep(0, 0.5) + 0.1 * tilt - 0.25 * net * cracks_ + 0.05 * bub.height) * (0.4 + 1.2 * depth)))
