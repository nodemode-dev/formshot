# Sardonyx, 6 cm across: ruler-straight layers of brown sard, black and white onyx, cut clean for cameos

layers_ = 10       # layers across the piece (6 to 16)
@pixel(units=1, out="kind f who")
def strata(x, y, n):
    s = y + 0.004 * fbm(x, y, 0.5, 0.3, 2121, 3)
    t = s * n + 0.42 * sin(6.2832 * s * 2) + 0.3 * sin(6.2832 * s * 3 + 2)
    k = floor(t)
    u = (k + 4 * n) % n
    return rnd(u, 0, 2122), t - k, u + 1
s = strata(layers_)
d = fine_detail(size=0.015, specks=0.2, pits=0.03, seed=2123)
hair = aniso_noise(scale=(2, 240), octaves=3, gain=0.6, seed=2124)
cloud = fbm(freq=5, octaves=6, gain=0.55, seed=2125)
edge = min(s.f, 1 - s.f).smoothstep(0, 0.03)
lay = ramp(s.kind, [(0, "#efe9de"), (0.3, "#8a4a26"), (0.5, "#232022"), (0.68, "#c98a52"), (0.84, "#d9d2c8"), (0.93, "#5f2c1b")], interpolation="constant")
stone = lay * (0.72 + 0.36 * hair + 0.2 * cloud) * (0.85 + 0.15 * edge) * (0.82 + 0.36 * d.tone)
material(relief=0.0004, tile_size=0.06, base=surface(albedo=stone, roughness=0.05 + 0.05 * d.tone, height=0.5 + 0.05 * d.height + 0.02 * s.kind))
