# Climbing rope, 9 cm across: smooth woven sheath with zigzag tracer threads in orange, black and lime, kernmantle ropes side by side
sheen = 0.5        # shine of the nylon
tone = ["#e0702a", "#2f3034", "#f0d9b0", "#3b7fb5", "#e9e4d6", "#d9c23f", "#8fb23a", "#2f3034", "#e9e4d6", "#5b5e66", "#d8493f", "#e9e4d6"]
@pixel(units=48, out="height id color under")
def sheath(x, y):
    i = floor(x / 12)
    d = (x - 12 * i - 6) / 5.7
    if abs(d) > 1:
        return 0, 0, "#232326", 1
    w = asin(clamp(d, -1, 1)) / 1.5708 * 8
    p, q = (y + w) / 2, (y - w) / 2
    a, b = floor(p), floor(q)
    f, g = p - a - 0.5, q - b - 0.5
    up = floor((a - b + 48) / 1) % 2
    c, h = 0, 0
    m = a % 24 if up > 0 else b % 24
    along, side = (g, f) if up > 0 else (f, g)
    h = sqrt(max(1 - (side / 0.5) ** 2, 0)) * (0.62 + 0.38 * cos(3.14159 * along))
    col = tone[i * 3]
    if up > 0 and (m % 8 == 1 or m % 8 == 2):
        col = tone[i * 3 + 1]
    if up < 1 and (m % 8 == 5 or m % 8 == 1):
        col = tone[i * 3 + 2]
    return sqrt(1 - d * d) * 0.85 + 0.12 * h, 1 + m + 30 * up + 60 * i, mix(col, col * 0.62, 1 - h), 0
k    = sheath()
r    = tile_random(k.id, seed=1121).value
yarn = aniso_noise(scale=(200, 200), octaves=3, gain=0.8, seed=1122)
fuzz = fbm(freq=180, octaves=4, gain=1.0, seed=1123)
hair = scratches(count=260, length=(0.01, 0.04), width=0.0008, angle_spread=180, curve=1.0, seed=1124)
col  = k.color * (0.62 + 0.3 * yarn + 0.15 * fuzz + 0.1 * r) * (0.45 + 0.6 * k.height)
material(relief=0.1, tile_size=0.09, base=surface(albedo=mix(col, "#d8d8d4", hair * 0.3), roughness=0.72 - 0.35 * sheen + 0.15 * fuzz + 0.3 * k.under, height=k.height + 0.012 * yarn))
