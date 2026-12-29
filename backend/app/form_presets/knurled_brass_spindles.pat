# Knurled brass spindles, 6 cm across: turned brass rods side by side, bands of straight knurling between smooth collars and cut grooves
tarnish = 0.3      # brown in the grooves
@pixel(units=4, out="height id kind u")
def form(x, y):
    x, y = (x + 0.35) % 4, y
    i = floor(x)
    u = (x - i - 0.5) * 2.08
    c = i % 4
    round_ = sqrt(max(1 - u * u, 0))
    v = (y + 4 * rnd(c, 1, 857)) % 2
    t = asin(u) / 6.2832 * 44
    f = abs(2 * (t - floor(t)) - 1)
    k, z = 0, round_
    if v < 1.1:
        k = 1
        e = min(v, 1.1 - v)
        z = round_ * (0.9 + 0.1 * smoothstep(e, 0, 0.06)) - 0.12 * (1 - f) * smoothstep(e, 0.02, 0.08)
    elif v > 1.2 and v < 1.3:
        z = round_ * 0.72
    elif v > 1.75 and v < 1.82:
        z = round_ * 0.8
    if abs(u) > 1:
        z = 0
    return z, 1 + c, k, u
m    = form()
r    = tile_random(m.id, seed=864).value
turn = aniso_noise(scale=(16, 300), octaves=3, gain=0.8, seed=871)
soft = fbm(freq=6, octaves=8, gain=0.67, seed=878)
on   = m.height.threshold(0.05)
low  = 1 - cavity(m.height, radius=0.012, strength=12)
dull = (low * 0.8 + soft - 0.75 + 0.5 * tarnish).smoothstep(0, 0.4)
material(relief=0.1, tile_size=0.06, base=surface(albedo=mix("#33291c", mix(mix("#cda551", "#f0d894", 0.5 * turn * (1 - m.kind) + 0.3 * r + 0.3 * m.kind), "#8f6c3c", dull * 0.75), on), metallic=on, roughness=0.16 + 0.14 * turn + 0.25 * dull, height=m.height + 0.004 * turn))
