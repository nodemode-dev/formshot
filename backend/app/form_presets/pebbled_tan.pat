# Pebbled saddle leather, 20 cm across: full round grain in warm tan, darker in the creases, a burnished high spot
burnish = 0.4      # polish on the high spots
w    = worley(scale=56, bend=0.5, seed=1)
v    = worley(scale=30, bend=0.5, seed=2)
peb  = (1 - w.f1.pow(2)).clamp() * w.border.smoothstep(0, 0.2)
big  = v.border.smoothstep(0, 0.3)
soft = fbm(freq=4, octaves=7, gain=0.62, seed=3)
fine = fbm(freq=120, octaves=4, gain=0.9, seed=4)
h    = 0.62 * peb + 0.22 * big + 0.08 * fine
rub  = soft.smoothstep(0.52, 0.72) * h.smoothstep(0.5, 0.8) * burnish
col  = ramp(h, [(0.1, "#4b2712"), (0.4, "#8a4f27"), (0.75, "#a96638")]) * (0.82 + 0.34 * soft)
material(relief=0.008, tile_size=0.2, base=surface(albedo=mix(col, "#c78a57", rub), roughness=0.52 - 0.12 * peb - 0.12 * rub, height=h))
