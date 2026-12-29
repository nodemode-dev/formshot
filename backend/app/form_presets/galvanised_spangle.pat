# Hot-dip galvanised sheet, 50 cm across: zinc crystals that fan out from their seeds, each dull or bright by its angle
bloom = 0.3        # white bloom from the wet
w    = worley(scale=11, bend=0.35, seed=1)
v    = worley(scale=30, bend=0.35, seed=2)
r, s = tile_random(w.id, seed=3).value, tile_random(w.id, seed=4).value
q    = tile_random(v.id, seed=5).value
ray  = warp(fbm(freq=18, octaves=5, gain=0.65, mode="ridged", seed=6), by_slope=w.f1, amount=0.04)
tone = 0.55 * r + 0.18 * q + 0.27 * ray
wash = fbm(freq=5, octaves=8, gain=0.7, seed=7).smoothstep(0.62 - 0.3 * bloom, 0.68)
col  = ramp(tone, [(0.1, "#8b9195"), (0.45, "#adb3b7"), (0.8, "#d3d8da")])
material(relief=0.0008, tile_size=0.5, base=surface(albedo=col, metallic=1, roughness=0.3 + 0.24 * s + 0.08 * ray, height=0.5 + 0.12 * r + 0.1 * ray - 0.12 * (0.03 - w.border).smoothstep(0, 0.03)), layers=[
    layer("bloom", surface(albedo="#c9cdcc", metallic=0, roughness=0.8), mask=wash * 0.75)])
