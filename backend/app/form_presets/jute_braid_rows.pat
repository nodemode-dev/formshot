# Braided jute rug, 40 cm across: thick three-strand jute plaits sewn side by side, golden brown and hairy, farmhouse floor
hairy = 0.6        # loose jute fibres
@pixel(units=8, out="height id along")
def plait(x, y):
    x, y = (x + 0.3) % 8, (y + 0.5) % 8
    j = floor(y)
    b = y - j - 0.5
    best, me, al = 0, 0, 0
    for n in range(3):
        t = x * 1.0 + n / 3.0 * 2
        cx = 0.27 * sin(3.14159 * t)
        z = 0.5 + 0.5 * cos(6.2832 * t)
        slope = 0.27 * 3.14159 * cos(3.14159 * t)
        d = (b - cx) / 0.25 / sqrt(1 + 0.6 * slope * slope)
        if abs(d) < 1:
            h = 0.25 + 0.4 * z + 0.4 * sqrt(1 - d * d)
            if h > best:
                best, me, al = h, 1 + n + 3 * j + 40 * (floor(t) % 8), x * 3 * 2 + d * 1.6 * (1 if slope > 0 else -1)
    if j % 2 > 0:
        al = 0 - al
    return best, me, al
k    = plait()
ply  = 0.5 + 0.5 * sin(k.along * 9)
r    = tile_random(k.id, seed=291).value
fuzz = fbm(freq=130, octaves=5, gain=1.0, seed=292)
fib  = aniso_noise(scale=(60, 200), octaves=4, gain=0.8, seed=293)
hair = scratches(count=1500, length=(0.02, 0.08), width=0.0009, angle_spread=180, curve=0.9, seed=294)
jute = mix("#7a5a33", "#cda86c", (0.3 * r + 0.25 * fib + 0.25 * fuzz + 0.25 * ply).clamp()) * (0.4 + 0.65 * k.height)
material(relief=0.03, tile_size=0.4, base=surface(albedo=mix(jute, "#dcc08a", hair * hairy * 0.6), roughness=0.9 + 0.05 * fuzz, height=0.88 * k.height + 0.05 * ply + 0.05 * fuzz + 0.03 * hair * hairy))
