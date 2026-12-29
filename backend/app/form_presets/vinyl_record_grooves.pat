# Vinyl record, long player, 31 cm across: black grooves in long arcs with loud and quiet bands, a shiny gap between the tracks, dust
dust = 0.4         # dust and hairs
gloss = 0.5        # how glossy it is
@pixel(units=1, out="height id a b t s")
def disc(x, y):
    q = 50
    ys = y * 1
    j = floor(ys)
    xs = x * 1
    i = floor(xs)
    u, v = i % 1, j % 1
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t, s = 0, 0
    d, an = hypot(a, b - 0.0), atan2(b, a)
    sq = 0.5 - max(abs(a), abs(b))
    r = d
    l = r * 74 + 0.3 * sin(an * 60 + 9 * r) * smoothstep(noise(x, y, 0.05, 0.25, q), 0, 0.5) * 0.4
    f = l - floor(l) - 0.5
    trk = 0
    for k in range(5):
        trk = max(trk, smoothstep(abs(r - 0.17 - 0.082 * k - 0.02 * rnd(k, 3, q)), 0.0065, 0.004))
    lab = smoothstep(r, 0.118, 0.115)
    hole = smoothstep(r, 0.014, 0.012)
    t = lab
    s = max(trk, smoothstep(r, 0.13, 0.126))
    amp = 0.45 + 0.4 * rnd(floor(r * 74), 5, q)
    h = 0.5 + 0.35 * abs(f) * 2 * amp * (1 - s) * (1 - lab) + 0.12 * lab - 0.5 * hole
    if r > 0.492:
        h = 0.2
        t = -1
    return h, (1 + u + 1 * v) * (h > 0), a, b, t, s
p    = disc()
hue  = "#c9562f"
@pixel(units=1, out="shine")
def gleam(x, y):
    an = atan2(y - 0.5, x - 0.5)
    return 0.5 + 0.35 * cos(2 * an + 0.8) + 0.15 * cos(4 * an)
gl   = gleam()
fine = fbm(freq=100, octaves=4, gain=0.85, seed=57)
grit = scatter(count=int(500 * dust + 5), size=0.0024, scale=(0.2, 1), outline="natural", seed=66)
hair = scratches(count=int(30 * dust), length=(0.02, 0.07), width=0.0008, angle_spread=180, curve=0.8, seed=74)
lab  = p.t.clamp()
felt = mix("#5f6b62", "#7f8b80", fine)
material(relief=0.0012, tile_size=0.31, base=surface(albedo=mix(mix(mix(mix("#222326", "#3c3e42", 0.5 * gl.shine + 0.4 * p.height), hue, lab), "#b5b0a6", max(grit.height.smoothstep(0.2, 0.5), hair) * 0.8), felt, (-1 * p.t).clamp()),
    roughness=((mix(mix(0.3 - 0.16 * p.s + 0.12 * gl.shine, 0.6, lab), 0.95, (-1 * p.t).clamp())) * (1.5 - gloss)).clamp(0.02, 1), height=p.height + 0.1 * grit.height))
