# Steel wool, 8 cm across: countless fine curled strands, bright on top, black between, specks of rust
def fluff(n, w, seed):
    return scratches(count=n, length=(0.1, 0.4), width=w, angle=20, angle_spread=130, curve=0.9, depth=(0.4, 1), profile="round", seed=seed)
a, b, c = fluff(900, 0.003, 1), fluff(1100, 0.0026, 2), fluff(1200, 0.0022, 3)
rust = 0.2         # rust specks
h    = max(max(0.55 * a.smoothstep(0, 0.2) + 0.45 * a, 0.5 * b.smoothstep(0, 0.2) + 0.25 * b), 0.4 * c)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=4)
red  = (soft - 0.78 + 0.35 * rust).smoothstep(0, 0.1).threshold(0.5)
on   = h.smoothstep(0.12, 0.3).threshold(0.5) * (1 - red)
col  = mix(mix("#3a3b3d", "#c3c5c7", h.smoothstep(0.1, 0.7)), "#7d4a2c", red * h.smoothstep(0.1, 0.4))
material(relief=0.028, tile_size=0.08, base=surface(albedo=mix(col, "#a9abad", on * 0.45), metallic=on, roughness=0.38 + 0.2 * (1 - h), height=h))
