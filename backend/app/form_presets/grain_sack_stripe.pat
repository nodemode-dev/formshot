# Grain sack linen, 40 cm across: heavy homespun hemp with three faded blue stripes down the middle, slubs and small knots
fluff = 0.45       # soft fibres over the threads
worn = 0.35       # paler, washed patches
wcol = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
pal = ["#d6c9ab", "#4c6a8c", "#cbbd9c"]
@helper
def lifted(i, j):
    return (i + j) % 2
@pixel(units=96, out="color height id side twist open")
def cloth(x, y):
    u, v = x, y * 1
    i, j = floor(u), floor(v)
    a, b = u - i - 0.5, v - j - 0.5
    ra, rb = 0.52 * (1 + 0.5 * noise(i * 7.3 % 96, y, 1, 9, 444)), 0.52 * (1 + 0.5 * noise(x, j * 5.7 % 96, 9, 1, 180))
    up = lifted(i, j)
    warp_ = (up > 0.5 and abs(a) < ra) or abs(b) >= rb
    c, l, r0, n0, n1, e = a, b, ra, lifted(i, j - 1), lifted(i, j + 1), up
    if not warp_:
        c, l, r0, n0, n1, e = b, a, rb, 1 - lifted(i - 1, j), 1 - lifted(i + 1, j), 1 - up
    low = n0
    if l > 0:
        low = n1
    dip = 0.5 * (1 - low) * 4 * l * l
    t = sqrt(max(1 - (c / r0) ** 2, 0)) * (1 - dip) * (0.55 + 0.45 * e)
    on = abs(c) < r0
    col = pal[2]
    me, tw = 1 + 96 + j % 96, x
    if warp_:
        col, me, tw = pal[wcol[i % 96]], 1 + i % 96, y
    return col, t * on, me * on, 1 - warp_, 0.5 + 0.5 * sin(6.2832 * (2 * tw + 1 * c)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(480, 30), octaves=3, gain=0.8, seed=671), aniso_noise(scale=(30, 480), octaves=3, gain=0.8, seed=424), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=284)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=157)
r    = tile_random(w.id, seed=802).value
body = w.color * (0.5 + 0.3 * w.height + 0.25 * fib + 0.12 * w.twist + 0.15 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
body = mix(body, body * 0.55 + "#d9d5cc" * 0.45, soft.smoothstep(0.5, 0.75) * worn)
material(relief=0.005, tile_size=0.4, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
