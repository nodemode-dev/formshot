# Chocolate-chip cookie, 10 cm across: cracked sugar top, sandy crumb in the cracks, half-melted chips
chips_ = 0.5       # number of chips
soft = fbm(freq=5, octaves=6, gain=0.6, seed=1)
w    = worley(scale=7, bend=0.8, seed=2)
gap  = warp(w.border, amount=0.04, freq=12, octaves=5, seed=3)
crk  = (0.06 * soft + 0.02 - gap).smoothstep(0, 0.04)
s    = scatter(count=int(10 + 40 * chips_), size=0.045, scale=(0.5, 1), evenness=0.8, softness=1, rough=0.6, shape="chip", profile="dome", seed=4)
on   = s.height.smoothstep(0.1, 0.18)
crumb = fbm(freq=50, octaves=6, gain=0.8, seed=5)
bake = 0.5 * soft + 0.3 * crumb + 0.25 * gap
dough = ramp(bake, [(0.15, "#a86a30"), (0.4, "#c98d4c"), (0.65, "#deb074"), (0.9, "#ecc98f")])
choc = mix("#331b10", "#5c3420", fbm(freq=20, octaves=4, gain=0.6, seed=6))
col  = mix(mix(dough, "#e6c08a", crk * crumb), choc, on)
material(relief=0.045, tile_size=0.1, base=surface(albedo=col, roughness=mix(0.82, 0.3, on), height=0.4 * gap.smoothstep(0, 0.4) + 0.25 * soft + 0.12 * crumb * (1 - on) - 0.2 * crk + 0.3 * s.height.pow(0.6)))
