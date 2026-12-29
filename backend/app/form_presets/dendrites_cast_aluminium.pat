# Cast aluminium dendrites, 1.2 cm across: metal frozen in fern-like crystals, every grain with trunks and side arms set its own way, dark between
etch_ = 0.5        # depth of the etching
@pixel(units=6, out="arm id d")
def form(x, y):
    near, two, dx0, dy0, me = 9, 9, 0, 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            c = (i + 6) % 6 + 6 * ((j + 6) % 6)
            dx, dy = x - i - rnd(c, 1, 414), y - j - rnd(c, 2, 421)
            r = hypot(dx, dy)
            if r < near:
                two = near
                near, dx0, dy0, me = r, dx, dy, c
            elif r < two:
                two = r
    a = 1.5708 * rnd(me, 4, 428)
    u, v = dx0 * cos(a) + dy0 * sin(a), dy0 * cos(a) - dx0 * sin(a)
    u, v = u + 0.012 * noise(x, y, 0.15, 0.15, 435), v + 0.012 * noise(x, y, 0.15, 0.15, 442)
    if abs(v) > abs(u):
        u, v = v, u
    p = u * 11
    t = abs(v)
    trunk = smoothstep(t, 0.055, 0.02)
    f = abs(p - floor(p) - 0.5) * 2
    q = t * 22 + 0.5 * (floor(p) % 2)
    g = abs(q - floor(q) - 0.5) * 2
    side = smoothstep(f, 0.75, 0.3) * (0.75 + 0.25 * smoothstep(g, 0.1, 0.6))
    return max(trunk, side), 1 + me, two - near
m    = form()
r    = tile_random(m.id, seed=449).value
fine = fbm(freq=100, octaves=4, gain=0.85, seed=456)
line = (0.04 - m.d).smoothstep(0, 0.04)
pore = scatter(count=50, size=0.01, scale=(0.2, 1), softness=0.5, rough=0.8, outline="natural", seed=463)
low  = max((1 - m.arm) * 0.9, max(line, pore.height)).clamp()
material(relief=0.02, tile_size=0.012, base=surface(albedo=mix(mix("#9ba0a6", "#eef0f1", (0.25 + 0.75 * r) * (0.8 + 0.3 * fine)), "#6c7076", low * 0.85), metallic=1, roughness=0.18 + 0.2 * r + 0.3 * low, height=0.3 + etch_ * m.arm + 0.15 * r - 0.5 * pore.height + 0.04 * fine))
