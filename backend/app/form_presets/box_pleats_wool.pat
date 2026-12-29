# Box pleats, 60 cm across: flat panels with folds turned under on both sides, dark gaps between, a thin contrast stripe hidden inside, navy wool
gape = 0.35        # how far the pleats stand open
@pixel(units=6, out="h_ id e under")
def pleat(x, y):
    s = x + 0.03 * noise(x, y, 2, 4, 921)
    j = floor(s)
    f = abs(s - j - 0.5)
    lim = 0.47 - 0.16 * gape * (0.6 + 0.4 * sin(6.2832 * y / 6 + 2 * j))
    if f < lim:
        return 0.75 + 0.2 * smoothstep(f, lim, lim - 0.05) + 0.05 * f, 1 + j % 6, smoothstep(f, lim - 0.035, lim), 0
    return 0.05, 0, 0, 1
p    = pleat()
gx, gy = aniso_noise(scale=(420, 50), octaves=3, gain=0.8, seed=654), aniso_noise(scale=(50, 420), octaves=3, gain=0.8, seed=202)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=146)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=690)
yarn = 0.45 * gx + 0.45 * gy + 0.1 * fine
tw_  = waves(shape="sine", freq=(64, -64))
body = mix("#1f2a48", "#43537c", (0.75 * yarn + 0.2 * tw_).clamp())
line_ = waves(shape="sine", freq=(48, 0)).smoothstep(0.93, 0.99)
inner = mix("#a5303a", "#d3b67a", line_) * (0.5 + 0.3 * yarn)
body = mix(mix(body, "#66769c", p.e * 0.6), inner, p.under)
material(relief=0.022, tile_size=0.6, base=surface(albedo=body, roughness=0.86, height=p.h_ + 0.03 * yarn + 0.05 * soft + 0.015 * tw_))
