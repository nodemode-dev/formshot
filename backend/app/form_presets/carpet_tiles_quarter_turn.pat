# Office carpet tiles, 1 m across: square loop-pile carpet tiles laid with every second one turned a quarter, ribbed grey with thin blue threads, seams visible
accent = 0.35      # share of blue threads
soiled = 0.25      # grey traffic marks
@pixel(units=192, out="height id seam lane")
def loops(x, y):
    x, y = (x + 40.4) % 192, (y + 56.4) % 192
    u, v = floor(x / 96), floor(y / 96)
    t = (u + v) % 2
    a, b = (x, y) if t < 1 else (y, x)
    i, j = floor(a), floor(b / 1.5)
    f, g = a - i - 0.5, b / 1.5 - j - 0.5
    z = sqrt(max(1 - (f / 0.55) ** 2, 0)) * (0.6 + 0.4 * cos(6.2832 * g * 0.5)) * (0.7 + 0.3 * rnd(i % 192, 7 * u + 2 * v, 261))
    p, q = x % 96, y % 96
    e = min(min(p, 96 - p), min(q, 96 - q))
    return z * smoothstep(e, 0.1, 0.9), 1 + i % 192 + 192 * (j % 128), smoothstep(e, 0.9, 0.2), 1 + i % 192 + 200 * (u + 2 * v)
l    = loops()
r    = tile_random(l.id, seed=262).value
fuzz = fbm(freq=200, octaves=4, gain=1.0, seed=264)
soil = warp(fbm(freq=3, octaves=7, gain=0.65, seed=265), amount=0.05, freq=5, octaves=3, seed=266).smoothstep(0.48, 0.7)
@pixel(units=192, out="tone blue")
def thread(x, y):
    n = l.lane(x, y)
    return rnd(n, 1, 267), 1 if rnd(floor(n / 1), 2, 268) < 0.3 * accent and n % 3 > 0 else 0
w    = thread()
yarn = mix(mix("#5e6268", "#8f9397", 0.65 * w.tone + 0.35 * r), "#3f6f9c", w.blue) * (0.42 + 0.35 * l.height + 0.45 * fuzz)
material(relief=0.004, tile_size=1.0, base=surface(albedo=mix(mix(yarn, "#6b665f", soil * soiled), "#2c2d30", 0.8 * l.seam), roughness=0.94, height=0.8 * l.height * (1 - 0.3 * soil * soiled) + 0.12 * fuzz))
