# Coloured pencil, 25 cm across: fine parallel strokes crossed in layers, violet over blue over ochre, following soft rounded forms on cartridge paper
layers_ = 0.6      # how many layers of strokes
tooth = fbm(freq=80, octaves=4, gain=0.78, seed=1851)
z    = warp(fbm(freq=3, octaves=2, gain=0.35, seed=1852), amount=0.06, freq=3, seed=1853).levels(0.28, 0.72)
g    = warp(fbm(freq=2, octaves=2, gain=0.35, seed=1854), amount=0.06, freq=3, seed=1855).levels(0.28, 0.72)
def pen(ang, seed):
    return scratches(count=5000, length=(0.05, 0.16), width=0.0065, width_var=0.4, angle=ang, angle_spread=7, curve=0.12, profile="round", depth=(0.5, 1), rough=0.3, seed=seed)
a, b, c, e = pen(-50, 1856), pen(-38, 1857), pen(-62, 1858), pen(30, 1859)
def on(f, m):
    return (f * (0.6 + 1.0 * m) * (0.8 + 0.7 * layers_) + 0.8 * (tooth - 0.5) - 0.12).smoothstep(0, 0.4) * m.smoothstep(0.02, 0.3)
paper = mix("#e6e2d6", "#f0ece2", tooth)
col  = paper * mix("#ffffff", "#e89a20", on(a, (1.15 - 1.5 * g).clamp()) * 0.85)
col  = col * mix("#ffffff", "#4a9cc8", on(b, (1.5 * z - 0.35).clamp()) * 0.85)
col  = col * mix("#ffffff", "#8a5cc0", on(c, (z * 2 - 1.15).clamp()) * 0.85)
col  = col * mix("#ffffff", "#cc4a3c", on(e, (g * (1 - z) * 2.4 - 0.7).clamp()) * 0.8)
material(relief=0.0016, tile_size=0.25, base=surface(albedo=col, roughness=0.72 + 0.12 * tooth, height=0.8 * tooth + 0.05 * (a + b)))
