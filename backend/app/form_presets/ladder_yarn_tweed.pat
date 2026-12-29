# Fancy jacket tweed, 12 cm across: ribbon, loop and glitter yarns in open plain weave, pink, cream, black and gold with fuzzy ends
fluff = 0.7       # soft fibres over the threads
thr = [0, 1]
tre = [0, 1]
tie = [1, 0, 0, 1]
wcol = [0, 1, 2, 0, 3, 1, 0, 4, 2, 1]
fcol = [1, 0, 3, 0, 2, 4, 1, 0, 1, 2]
pal = ["#e6a7b0", "#efe6d8", "#2c2a2e", "#d58a98", "#d9b566"]
@helper
def lifted(i, j):
    return tie[tre[j % 2] * 2 + thr[i % 2]]
@pixel(units=30, out="color height id side twist open")
def cloth(x, y):
    u, v = x, y * 1
    i, j = floor(u), floor(v)
    a, b = u - i - 0.5, v - j - 0.5
    ra, rb = 0.5 * (1 + 0.5 * noise(i * 7.3 % 30, y, 1, 9, 432)), 0.5 * (1 + 0.5 * noise(x, j * 5.7 % 30, 9, 1, 509))
    up = lifted(i, j)
    warp_ = (up > 0.5 and abs(a) < ra) or abs(b) >= rb
    c, l, r0, n0, n1, e = a, b, ra, lifted(i, j - 1), lifted(i, j + 1), up
    if not warp_:
        c, l, r0, n0, n1, e = b, a, rb, 1 - lifted(i - 1, j), 1 - lifted(i + 1, j), 1 - up
    low = n0
    if l > 0:
        low = n1
    dip = 0.6 * (1 - low) * 4 * l * l
    t = sqrt(max(1 - (c / r0) ** 2, 0)) * (1 - dip) * (0.55 + 0.45 * e)
    on = abs(c) < r0
    col = pal[fcol[j % 10]]
    me, tw = 1 + 30 + j % 30, x
    if warp_:
        col, me, tw = pal[wcol[i % 10]], 1 + i % 30, y
    return col, t * on, me * on, 1 - warp_, 0.5 + 0.5 * sin(6.2832 * (2 * tw + 1 * c)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(150, 30), octaves=3, gain=0.8, seed=237), aniso_noise(scale=(30, 150), octaves=3, gain=0.8, seed=700), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=429)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=286)
r    = tile_random(w.id, seed=709).value
loop_ = scratches(count=1300, length=(0.012, 0.045), width=0.0035, width_var=0.6, angle_spread=360, curve=1.0, profile="round", seed=621)
lc   = ramp(fbm(freq=22, octaves=2, seed=622), [(0, "#e6a7b0"), (0.45, "#f0e8dc"), (0.55, "#c9707f")], interpolation="constant")
body = w.color * (0.45 + 0.4 * w.height + 0.25 * fib + 0.14 * w.twist + 0.16 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
body = mix(body, lc * (0.6 + 0.6 * loop_), loop_.smoothstep(0.25, 0.6) * 0.85)
material(relief=0.012, tile_size=0.12, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=0.6 * w.height + 0.2 * fluff * fuzz + 0.45 * loop_))
