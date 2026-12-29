# Naan from the tandoor, 28 cm across: puffed blistered flatbread, black char on the bubbles, melted butter, chopped coriander
char = 0.5         # charred blisters
depth = 0.5        # depth of the relief
a    = scatter(count=60, size=0.075, scale=(0.25, 1), softness=1, evenness=0.4, value=(0.4, 1), outline="natural", rough=0.35, seed=311)
b    = scatter(count=400, size=0.02, scale=(0.2, 1), softness=1, outline="natural", rough=0.4, seed=319)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=330)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=337)
puff = max(a.height, 0.55 * b.height)
burn = (puff * (0.55 + 0.75 * tile_random(a.id, seed=346).value) + 0.4 * soft + 0.25 * fine - 1.0 + 0.45 * char).smoothstep(0, 0.25)
base_ = ramp(0.55 * soft + 0.35 * puff + 0.2 * fine, [(0.2, "#efdcb4"), (0.5, "#e6c68c"), (0.8, "#cf9a51"), (1, "#a96a2c")])
herb = scatter(count=150, shape="chip", size=0.011, scale=(0.3, 1), profile="flat", seed=354)
lf   = herb.height.smoothstep(0.2, 0.4) * (1 - 0.6 * burn)
but  = (soft - 0.45).smoothstep(0, 0.15)
material(relief=0.03, tile_size=0.28, base=surface(albedo=mix(mix(base_, "#2c1a10", burn * 0.92), mix("#46682c", "#7d9c48", fine), lf),
    roughness=0.62 - 0.35 * but * (1 - burn) + 0.15 * burn, height=(0.35 * soft + 0.55 * puff + 0.04 * fine + 0.05 * herb.height - 0.05 * burn) * (0.4 + 1.2 * depth)))
