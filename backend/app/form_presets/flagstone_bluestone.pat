# Sawn bluestone flags, 2.4 m across: mixed rectangles in blue, grey and lilac, thermal finish, polymer sand joints
t    = ashlar(count=(3, 5), course_var=0.6, length_var=0.6, gap=0.004, bevel=0.002, height_var=0.12, wear=0.35, seed=1)
r, s = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
fired = 0.5        # how rough the thermal finish is
d    = fine_detail(id=t.id, size=0.06, specks=0.45, pits=0.35, seed=4)
scal = worley(scale=60, bend=0.6, seed=5)
flake = tile_random(scal.id, seed=6).value
cloud = fbm(freq=5, octaves=8, gain=0.65, seed=7)
face = t.height.smoothstep(0.1, 0.5)
stone = ramp(0.75 * r + 0.25 * cloud, [(0.1, "#4f5b66"), (0.35, "#67727b"), (0.6, "#7c8184"), (0.8, "#736c78"), (1, "#5f6a63")]) * (0.55 + 0.75 * d.tone + 0.14 * flake)
sand = mix("#8a7f6e", "#b0a490", fbm(freq=128, octaves=4, gain=1.0, seed=8))
material(relief=0.004, tile_size=2.4, base=surface(albedo=mix(sand, stone, face), roughness=0.84 + 0.05 * s, height=0.6 * t.height + fired * 0.25 * flake * face + 0.14 * d.height))
