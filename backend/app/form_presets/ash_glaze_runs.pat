# Natural ash glaze, 25 cm across: wood-fired jar with green glassy ash running in long drips over scorched brown clay, crusty shoulder
ash  = 0.5         # how much ash fell
depth = 0.5        # depth of the relief
src  = scatter(count=int(24 + 60 * ash), size=0.012, scale=(0.5, 1), seed=677)
run  = trickle(src, length=0.42, spacing=0.02, chance=1, width=0.014, meander=0.012, variation=0.8, seed=686)
run2 = trickle(src, length=0.3, spacing=0.014, chance=0.8, width=0.007, meander=0.008, seed=694)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=705)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=712)
crust = fbm(freq=30, octaves=5, gain=0.78, seed=721)
film = warp(fbm(freq=5, octaves=5, gain=0.62, seed=729), amount=0.08, seed=740)
gl   = max(run, 0.8 * run2)
on   = gl.smoothstep(0.03, 0.2)
speck = (film * 0.7 + crust * 0.45 - 0.68 + 0.2 * ash).smoothstep(0, 0.12)
clay = ramp(0.5 * soft + 0.35 * crust + 0.15 * fine, [(0.2, "#4d2c1f"), (0.5, "#7d4a30"), (0.85, "#a9714a")])
material(relief=0.012, tile_size=0.25, base=surface(albedo=mix(mix(clay, mix("#8b8a4c", "#b9b27a", crust), speck * 0.8), ramp(gl, [(0, "#9fa65f"), (0.4, "#6d8a56"), (1, "#3f6650")]), on),
    roughness=mix(mix(0.75, 0.4, speck), 0.06, on), height=(0.35 + 0.2 * crust + 0.12 * soft + 0.08 * speck * crust + 0.5 * gl) * (0.4 + 1.2 * depth)))
