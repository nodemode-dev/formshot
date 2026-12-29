# Braided oval rug, 1.2 m across: plaits of wool strips coiled outward from a long middle, rings in barn red, wheat, navy and green, colonial cottage rug
nap = 0.4          # hairy wool
ring_ = ["#7c2e2c", "#7c2e2c", "#d3bd8c", "#2c3c55", "#2c3c55", "#5d6e4a", "#d3bd8c", "#7c2e2c", "#3a3331", "#b5834a", "#d3bd8c", "#5d6e4a", "#5d6e4a", "#7c2e2c"]
@pixel(units=24, out="height id color along")
def coil(x, y):
    px, py = x - 12, y - 12
    e = max(abs(px) - 4.6, 0)
    r = hypot(e, py)
    k = 0
    side = px
    if r > 12:
        qx, qy = 12 - abs(px), 12 - abs(py)
        r, k, side = hypot(qx, qy), 1, qx * 0
        px, py, e = qx, qy, qx
    s = r * (atan2(py, e * (1 if px > 0 else -1)) if e > 0 else 1.5708 * (1 if py > 0 else -1)) if k > 0 or e > 0 else px
    n = floor(r)
    b = r - n - 0.5
    lap = max(round(4.2 * (n + 0.5)), 3)
    u = atan2(py, px) / 6.2832 * lap * (1 if k > 0 else 1.0)
    if k < 1:
        half = 9.2 + 3.14159 * (n + 0.5)
        if e > 0:
            t = atan2(abs(py), e) * (n + 0.5)
            u = 4.6 + 1.5708 * (n + 0.5) - t if 0 > 1 else (3.14159 / 2 * (n + 0.5) - t)
            u = 4.6 + u
            u = (u * (1 if px > 0 else -1)) * (1 if py > 0 else -1)
        else:
            u = px * (1 if py > 0 else -1)
        lap = max(round(half * 2 / 1.5), 4)
        u = u / (half * 2) * lap
    best, me = 0, 0
    f0 = 0
    for m in range(3):
        t = u * 1.0 + m / 3.0 * 2
        mid = 0.25 * sin(3.14159 * t)
        z = 0.5 + 0.5 * cos(6.2832 * t)
        d = (b - mid) / 0.27
        if abs(d) < 1:
            h = 0.25 + 0.35 * z + 0.4 * sqrt(1 - d * d)
            if h > best:
                best, me, f0 = h, 1 + n * 50 + floor(t + 20) * 3 + m + 9000 * k, d
    c = ring_[n % 14] if me % 3 > 0 else mix(ring_[n % 14], ring_[(n + 3) % 14], 0.55)
    return best * smoothstep(0.5 - abs(b), 0, 0.12), me, c, u * 6 + f0
k    = coil()
r    = tile_random(k.id, seed=331).value
fuzz = fbm(freq=140, octaves=5, gain=1.0, seed=332)
hair = scratches(count=900, length=(0.01, 0.04), width=0.0008, angle_spread=180, curve=1.0, seed=333)
wool = k.color * (0.35 + 0.6 * k.height + 0.3 * fuzz + 0.16 * r)
material(relief=0.022, tile_size=1.2, base=surface(albedo=mix(wool, "#d9cfbc", hair * nap * 0.45), roughness=0.94, height=0.88 * k.height + 0.07 * fuzz + 0.03 * hair))
