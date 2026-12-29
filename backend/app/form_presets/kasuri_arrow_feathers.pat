# Arrow feather kasuri, 40 cm across: upright rows of arrow fletchings, light and dark by turns, slightly smeared along the warp, purple and white silk
bleed = 0.5        # how far the dye has run
jit  = aniso_noise(scale=(220, 4), octaves=3, gain=0.8, seed=609) - 0.5
@pixel(units=8, out="k rim")
def fig(x, y):
    v = y + 0.5 * bleed * jit(x, y)
    i = floor(x)
    u = x - i - 0.5
    s = (v + abs(u) * 1.3 + 1 * (i % 2)) / 2
    f = s - floor(s)
    return (f < 0.5), smoothstep(abs(u), 0.045, 0.02) + smoothstep(abs(u), 0.47, 0.49)
f    = fig()
fx   = aniso_noise(scale=(400, 30), octaves=3, gain=0.8, seed=636)
rib  = waves(shape="sine", freq=(0, 64))
grain = fbm(freq=128, octaves=4, gain=1.0, seed=421)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=615)
dye  = mix(mix("#4d2d63", "#ece6de", f.k), "#8d74a0", f.rim.clamp() * 0.75)
material(relief=0.002, tile_size=0.4, base=surface(albedo=dye * (0.72 + 0.3 * fx + 0.14 * rib + 0.12 * grain), roughness=0.42 + 0.2 * fx + 0.1 * grain, height=0.35 * rib + 0.25 * fx + 0.3 * soft + 0.1 * grain))
