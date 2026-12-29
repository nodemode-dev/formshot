# Picasso marble, 30 cm across: grey and tan stone ruled by black and brown straight strokes at sharp angles, like an ink sketch of streets

ink = 0.6          # how much black
a = worley(scale=5, stretch=1, seed=1111)
b = worley(scale=9, stretch=3, along="y", seed=1112)
c = worley(scale=20, stretch=2, along="x", seed=1113)
some = fbm(freq=3, octaves=5, gain=0.55, seed=1114)
soft = fbm(freq=12, octaves=6, gain=0.62, seed=1115)
da, db, dc = a.border + 0.03 * (soft - 0.5), b.border + 0.05 * (soft - 0.5), c.border
black = max((0.04 * (0.4 + some) - da).smoothstep(0, 0.012), (0.09 * some - db).smoothstep(0, 0.02) * (some > 0.45), 0.7 * (0.08 * some - dc).smoothstep(0, 0.03) * (some > 0.5))
fade = max((0.3 - da).smoothstep(0, 0.3) * tile_random(a.id, seed=1116).value, 0.7 * (0.3 - db).smoothstep(0, 0.3) * tile_random(b.id, seed=1117).value)
oa, ob = tile_random(a.id, seed=1118).value, tile_random(b.id, seed=1119).value
field = ramp(0.5 * oa + 0.5 * ob, [(0.1, "#a9a6a0"), (0.35, "#cfc7b8"), (0.55, "#8c8f90"), (0.7, "#d9cdb4"), (0.9, "#b08e64")])
d = fine_detail(size=0.015, specks=0.35, pits=0.05, seed=1120)
stone = mix(field, "#5a4a3c", 0.75 * fade)
stone = mix(stone, "#222224", (black * (0.5 + ink)).clamp()) * (0.7 + 0.6 * d.tone)
material(relief=0.0005, tile_size=0.3, base=surface(albedo=stone, roughness=0.14 + 0.1 * d.tone, height=0.5 + 0.1 * d.height))
