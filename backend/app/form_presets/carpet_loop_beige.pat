# Loop pile carpet, 30 cm across: beige loops, squares and diamonds shorn into the pile in turn
uneven = 0.4       # uneven rows
@pixel(units=44, out="height id ply")
def loops(x, y):
    j = floor(y)
    u = x * 0.5 + 0.5 * (j % 2) + 0.06 * noise(x, y, 0.4, 0.4, 3)
    i = floor(u)
    a, b = u - i - 0.5, y - j - 0.5
    h = sqrt(max(1 - (a / 0.52) ** 2, 0)) * sqrt(max(1 - (b / 0.53) ** 2, 0))
    return h, 1 + (i + 44) % 22 + 44 * j, sin(12 * (a * 2 + b) + 6 * rnd((i + 44) % 22, j, 4))
l    = loops()
r    = tile_random(l.id, seed=1).value
@pixel(units=1)
def shorn(x, y):
    u, v = x * 4, y * 4
    i, j = floor(u), floor(v)
    a, b = u - i - 0.5, v - j - 0.5
    d = max(abs(a), abs(b))
    if (i + j) % 2 > 0.5:
        d = abs(a) + abs(b)
    return 0.5 + 0.5 * cos(6.2832 * 3 * d)
wav  = shorn()
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=2)
soft = fbm(freq=5, octaves=6, gain=0.62, seed=3)
yarn = mix("#a08a6a", "#d3c0a0", (0.3 * r + 0.35 * fuzz + 0.2 * l.ply + 0.25 * soft).clamp()) * (0.35 + 0.55 * l.height + 0.25 * wav)
material(relief=0.018, tile_size=0.3, base=surface(albedo=yarn, roughness=0.94, height=l.height * (1 - uneven * 0.5 * r) + 0.08 * l.ply * l.height + 0.7 * wav + 0.06 * fuzz))
