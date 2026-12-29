# Ikat, 50 cm across: indigo and rust diamonds whose edges bleed along the warp, slubby cotton
bleed = 0.6        # how far the dye has run
jit  = aniso_noise(scale=(220, 2), octaves=3, gain=0.8, seed=1) - 0.5
@pixel(units=2, out="d")
def base_(x, y):
    yy = y + 0.16 * bleed * jit(x, y) * 2
    px, py = abs(x - floor(x) - 0.5) * 2, abs(yy - floor(yy) - 0.5) * 2
    return px + py
m    = repeat(base_().d, count=2)
band = ramp(m / 2, [(0, "#efe6d2"), (0.14, "#a8452e"), (0.275, "#efe6d2"), (0.34, "#20355e"), (0.625, "#efe6d2"), (0.7, "#20355e"), (0.85, "#a8452e")], interpolation="constant")
w    = weave(count=300, rows=230, width=1.0, rough=0.6, fibres=7, hairs=0.2, seed=2)
slub = aniso_noise(scale=(6, 200), octaves=3, gain=0.65, seed=3).smoothstep(0.6, 0.85)
r    = tile_random(w.id, seed=4).value
soft = fbm(freq=5, octaves=6, gain=0.62, seed=5)
cloth = mix(band, band * 0.8 + "#efe6d2" * 0.2, w.across) * (0.6 + 0.45 * w.tone + 0.12 * r + 0.15 * soft)
material(relief=0.0045, tile_size=0.5, base=surface(albedo=cloth, roughness=0.88, height=0.4 * w.height + 0.4 * slub + 0.2 * soft))
