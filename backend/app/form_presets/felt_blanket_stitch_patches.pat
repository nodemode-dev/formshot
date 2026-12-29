# Felt patchwork with blanket stitch, 30 cm across: squares of thick coloured felt sewn edge to edge with bold white yarn stitches, childhood blanket
puffy = 0.5        # how far the patches bulge
tone = ["#c8553f", "#e0a53e", "#5d8f86", "#8a5a84", "#d98f94", "#4f6f9a", "#93a457"]
@pixel(units=4, out="height id color thread")
def patch(x, y):
    x, y = (x + 0.45) % 4, (y + 0.45) % 4
    u, v = floor(x), floor(y)
    a, b = x - u, y - v
    e = min(min(a, 1 - a), min(b, 1 - b))
    who = u + 4 * v
    c = tone[(u * 3 + v * 2 + floor(2 * rnd(u, v, 421))) % 7]
    z = 0.62 * smoothstep(e, 0.0, 0.05) + 0.3 * smoothstep(e, 0, 0.4)
    st = 0
    s = b if min(a, 1 - a) < min(b, 1 - b) else a
    k = u + 10 * v if min(a, 1 - a) < min(b, 1 - b) else 100 + u + 10 * v
    f = s * 7
    n = floor(f)
    w = (f - n - 0.5 + 0.12 * (rnd(n, k, 422) - 0.5)) / 7
    deep = 0.15 + 0.03 * rnd(n, k, 423)
    if e < deep and abs(w) < 0.02:
        st, z = 1, 0.55 + 0.4 * sqrt(1 - (w / 0.02) ** 2) * smoothstep(deep - e, 0, 0.02) + 0.12 * smoothstep(e, 0, 0.06)
    if e < 0.02:
        q = sqrt(1 - (e / 0.02) ** 2)
        if 0.45 + 0.35 * q > z:
            st, z = 1, 0.45 + 0.35 * q
    return z, 1 + who, c, st
k    = patch()
mat_ = fbm(freq=30, octaves=6, gain=0.8, seed=424)
fuzz = fbm(freq=170, octaves=4, gain=1.0, seed=425)
h1   = scratches(count=2200, length=(0.02, 0.09), width=0.0008, angle_spread=180, curve=1.0, seed=426)
h2   = scratches(count=1800, length=(0.02, 0.1), width=0.0008, angle_spread=180, curve=1.0, seed=427)
ply  = 0.5 + 0.5 * aniso_noise(scale=(150, 150), octaves=2, gain=0.6, seed=428)
wool = k.color * (0.6 + 0.28 * mat_ + 0.35 * fuzz)
wool = mix(mix(wool, "#ded8cc", h1 * 0.25), k.color * 0.55, h2 * 0.25)
material(relief=0.018, tile_size=0.3, base=surface(albedo=mix(wool, "#e9e2d3" * (0.55 + 0.45 * ply), k.thread), roughness=0.95 - 0.08 * k.thread, height=(0.5 + 0.5 * puffy) * k.height + 0.07 * mat_ * (1 - k.thread) + 0.05 * fuzz + 0.03 * h1))
