# Toon lava, 2 m across: glowing pools with flat bands from white yellow to red, dark violet rock shores, round bubbles
heat = 0.6         # brightness of the glow
f    = warp(fbm(freq=3, octaves=2, gain=0.35, seed=391), amount=0.08, freq=4, octaves=1, seed=392)
g    = f + 0.02 * waves(shape="sine", freq=(5, 7))
brush = warp(fbm(freq=9, octaves=3, gain=0.45, seed=393), amount=0.03, freq=7, seed=394)
rock = g.smoothstep(0.535, 0.55)
rk   = worley(scale=9, bend=0.15, seed=395)
stp  = ((0.545 - g) * 26).clamp(0, 5)
band = ramp(stp / 5, [(0, "#b52a1c"), (0.1, "#d9401c"), (0.28, "#f0701e"), (0.5, "#f7a02a"), (0.72, "#f9cc48"), (0.9, "#f0e89a")], interpolation="constant")
bub  = scatter(density=1 - rock, count=70, size=0.03, scale=(0.3, 1), profile="dome", softness=1, evenness=0.6, outline="clean", seed=396)
bm   = bub.height.smoothstep(0.02, 0.05) * (1 - rock)
br   = (0.1 - abs(bub.height - 0.14)).smoothstep(0, 0.05) * bm
hot  = mix(band, "#f5e08a", bub.height.smoothstep(0.55, 0.6) * bm)
hot  = mix(hot, "#c8381c", br * 0.7)
r    = tile_random(rk.id, seed=397).value
st   = mix("#4a3a50", "#6c5468", r) * (0.8 + 0.4 * brush.smoothstep(0.46, 0.54))
st   = mix(mix(st, "#2f2434", (0.06 - rk.border).smoothstep(0, 0.03)), "#9a5a58", (0.58 - g).smoothstep(0, 0.01) * rock * 0.8)
material(relief=0.05, tile_size=2.0, base=surface(albedo=mix(hot, st, rock), roughness=mix(0.4, 0.86, rock), height=mix(0.16 + 0.12 * bub.height, 0.5 + 0.3 * r * rk.border.smoothstep(0, 0.12) + 1.2 * (g - 0.55), rock), emissive=hot * (1 - rock) * (0.5 + 3 * heat)))
