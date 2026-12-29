# Focaccia with rosemary, 25 cm across: golden dimpled flatbread shining with olive oil, needles of rosemary and flakes of salt
oil  = 0.6         # olive oil in the dimples
depth = 0.5        # depth of the relief
dim  = scatter(count=42, size=0.062, scale=(0.45, 1), softness=1, evenness=0.55, value=(0.6, 1), outline="natural", rough=0.3, seed=301)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=309)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=320)
lump = fbm(freq=9, octaves=4, gain=0.55, seed=327)
bub  = scatter(count=260, size=0.014, scale=(0.2, 1), softness=1, seed=336)
ros  = scatter(count=210, shape="leaf", size=0.036, scale=(0.5, 1), aspect=0.13, value=(0.7, 1), seed=344)
salt = scatter(count=170, shape="chip", size=0.0085, scale=(0.4, 1), profile="flat", seed=355)
nd   = ros.height.smoothstep(0.1, 0.3)
st   = salt.height.smoothstep(0.2, 0.4)
low  = dim.height.smoothstep(0.1, 0.8)
bake = 0.45 * lump + 0.35 * soft + 0.3 * (1 - low) + 0.12 * fine
crust = ramp(bake, [(0.25, "#f2dba4"), (0.5, "#ecc174"), (0.75, "#d7983f"), (1, "#a9661f")])
wet  = (low * 0.8 + 0.5 * soft - 0.75 + 0.5 * oil).smoothstep(0, 0.3)
green = mix("#4c5c2c", "#7d8a4a", ros.uv.y.smoothstep(-0.5, 0.5))
material(relief=0.045, tile_size=0.25, base=surface(albedo=mix(mix(crust * (1 - 0.12 * wet), green, nd), "#f0eee8", st * 0.9),
    roughness=mix(0.65 - 0.52 * wet, 0.5, max(nd, st)), height=(0.45 + 0.35 * lump - 0.5 * dim.height + 0.05 * bub.height + 0.12 * ros.height + 0.08 * salt.height + 0.02 * fine) * (0.4 + 1.2 * depth)))
