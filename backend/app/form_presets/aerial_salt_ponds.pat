# Salt evaporation ponds, 900 m across: mosaic of pans in pink, brick red, jade and white brine, parted by thin straight dykes
dry  = 0.45        # white salt along the shores
t    = ashlar(count=(5, 6), course_var=0.7, length_var=0.8, gap=0.006, bevel=0.03, height_var=0, wear=0.15, seed=111)
s    = warp(t.height, amount=0.004, freq=5, octaves=3, seed=112)
r, k = tile_random(t.id, seed=113).value, tile_random(t.id, seed=114).value
inn  = s.smoothstep(0.1, 0.35)
shore = 1 - s.smoothstep(0.2, 0.95)
soft = fbm(freq=6, octaves=8, gain=0.66, seed=115)
wind = warp(aniso_noise(scale=(8, 34), octaves=5, gain=0.62, seed=116), amount=0.05, freq=4, octaves=3, seed=117)
crust = (shore * 0.6 + soft - 1.1 + 0.5 * dry + 0.5 * (k - 0.5)).smoothstep(0, 0.12)
fine = fbm(freq=100, octaves=5, gain=0.9, seed=118)
bri  = ramp(r, [(0, "#d98f98"), (0.13, "#b34a44"), (0.27, "#e6bcb2"), (0.4, "#6fa39a"), (0.52, "#8c3340"), (0.63, "#c97b5a"), (0.74, "#4c7f8c"), (0.84, "#dcd3a2"), (0.93, "#a9b98a")], interpolation="constant")
bri  = bri * (0.78 + 0.35 * wind + 0.12 * soft)
dyke = mix("#a08a6a", "#c2ad8a", fine)
road = (0.05 - s).smoothstep(0, 0.03)
col  = mix(mix(dyke, "#d8ccb4", road * 0.5), mix(bri, "#efece6", crust * (0.6 + 0.4 * fine)), inn)
material(relief=0.0035, tile_size=900, base=surface(albedo=col, roughness=mix(0.92, mix(0.08, 0.8, crust), inn), height=mix(0.65 + 0.1 * fine, 0.25 + 0.15 * crust + 0.02 * wind, inn)))
