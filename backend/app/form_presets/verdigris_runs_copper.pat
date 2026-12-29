# Verdigris runs on copper, 1.2 m across: brown weathered copper sheet with pale green streaks washing down from the seams, wet lines and drips
green = 0.55       # how much verdigris
t    = tiles(count=(4, 2), column_offset=0.5, gap=0.0, bevel=0, seed=865)
seam = max((0.02 - t.uv.y).smoothstep(0, 0.006), (0.98 - t.uv.y).smoothstep(0.02, 0.0) * 0)
fold_ = max((t.uv.x - 0.97).smoothstep(0, 0.01), (0.03 - t.uv.x).smoothstep(0, 0.01))
soft = fbm(freq=4, octaves=9, gain=0.68, seed=872)
w    = water_stains(source=max(seam, 0.4 * fold_).threshold(0.35), length=0.34, strength=0.9, width=0.05, streaky=0.75, uneven=0.7, grain=0.5, seed=879)
thin = trickle(seam.threshold(0.5), length=0.5, spacing=0.006, chance=0.5, width=0.005, seed=886)
v    = (w.out * 1.1 + 0.6 * thin.out + 0.5 * soft - 0.75 + 0.7 * green).smoothstep(0.1, 0.6)
d    = fine_detail(size=0.02, specks=0.35, pits=0.2, seed=893)
r    = tile_random(t.id, seed=900).value
brown = mix(mix("#5b3c2b", "#7d543a", 0.6 * soft + 0.4 * d.tone), "#8f6243", r * 0.5)
grn  = palette(colors=["#86b5a2", "#a5cbb9", "#6fa294", "#bcd6c6"], size=0.08, seed=907) * (0.65 + 0.6 * d.tone)
material(relief=0.012, tile_size=1.2, base=surface(albedo=mix(brown, grn, v), metallic=0, roughness=0.42 + 0.14 * d.tone + 0.35 * v, height=0.4 + 0.45 * max(seam, fold_) + 0.12 * r + 0.06 * v + 0.05 * d.height))
