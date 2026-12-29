# Pickled steel sheet, 80 cm across: acid-cleaned, matt and pale, with drying rings where the rinse water stood, a line round every puddle
rings = 0.5        # strength of the water marks
a    = warp(fbm(freq=3, octaves=3, gain=0.45, seed=673), amount=0.05, freq=6, octaves=4, seed=680).auto_levels()
b    = warp(fbm(freq=5, octaves=2, gain=0.4, seed=687), amount=0.03, freq=9, octaves=4, seed=694).auto_levels()
def edge(f, at):
    return (f - at).smoothstep(-0.02, 0) * (at + 0.08 - f).smoothstep(0, 0.08)
tide = max(max(edge(a, 0.3), 0.8 * edge(a, 0.5)), max(edge(a, 0.72), 0.7 * edge(b, 0.62)))
in_  = 0.4 * a.smoothstep(0.29, 0.31) + 0.3 * a.smoothstep(0.71, 0.73) + 0.3 * b.smoothstep(0.61, 0.63)
grit = fbm(freq=128, octaves=4, gain=0.95, seed=701)
roll = aniso_noise(scale=(5, 120), octaves=4, gain=0.7, seed=708)
material(relief=0.0012, tile_size=0.8, base=surface(albedo=mix(mix(mix("#a9abac", "#c4c6c6", 0.5 * grit + 0.5 * roll), "#e4e4e2", in_ * 0.8 * rings * 2), "#80705c", (tide * rings * 1.8).clamp()), metallic=1, roughness=0.5 + 0.14 * grit + 0.12 * tide - 0.08 * in_, height=0.5 + 0.2 * grit + 0.12 * roll + 0.1 * tide))
