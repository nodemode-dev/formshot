# Camel winter coat, 50 cm across: matted sandy wool shedding in thick clumps, darker coat showing between
shed = 0.5         # how much wool has come away
p    = pile(count=34, kind="cut", lean=0.7, angle=260, stray=0.7, clump=1, splay=1, fibres=30, twist=0.7, uneven=1, seed=471)
flake = fbm(freq=5, octaves=7, gain=0.6, seed=472)
mat  = fbm(freq=7, octaves=6, gain=0.62, seed=473)
fuzz = fbm(freq=110, octaves=4, gain=0.95, seed=474)
wool = ramp(0.5 * p.tone + 0.3 * mat + 0.25 * fuzz, [(0.1, "#7c5a36"), (0.4, "#b48a58"), (0.7, "#d8b483"), (1, "#ecd7b2")])
hide = mix("#6e543c", "#94765a", fuzz)
hair = scratches(count=900, length=(0.02, 0.07), width=0.0011, angle_spread=140, curve=1.0, seed=475)
on   = (flake - 0.24 - 0.32 * shed).smoothstep(0, 0.05)
col  = mix(mix(hide, wool, on), "#ecdcbf", hair * 0.35)
material(relief=0.036, tile_size=0.5, base=surface(albedo=col, roughness=0.93, height=0.12 * p.height + on * (0.35 + 0.35 * p.height + 0.3 * mat) + 0.04 * hair))
