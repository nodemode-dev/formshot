# Kikko, tortoiseshell hexagons, 30 cm across: double-lined hexagons with six-petalled flowers inside, gold and white on pine green
sheen = 0.35   # gloss of the silk
drape = 0.5   # depth of the soft folds
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
@helper
def hexat(x, y, q):                          # nearest point of a six-sided net, step 1, rows q apart: way to it, its column and row
    px, py, ci, cj = 9, 9, 0, 0
    for J in range(2):
        j = floor(y / q) + J
        i = round(x - 0.5 * (j % 2))
        dx, dy = x - i - 0.5 * (j % 2), y - j * q
        if dx * dx + dy * dy < px * px + py * py:
            px, py, ci, cj = dx, dy, i, j
    return px, py, ci, cj
@pixel(units=7, out="color")
def drawn(x, y):
    px, py, i, j = hexat(x, y, 0.875)
    ax, ay = abs(px), abs(py)
    e = 0.5 - max(ax, ax * 0.5 + ay * 0.866)
    c = "#27463b"
    c = mix(c, "#dcbf74", ink(0.03 - e))
    c = mix(c, "#3a6350", ink(e - 0.075))
    c = mix(c, "#dcbf74", ink(0.009 - abs(e - 0.085)))
    q = 6.28318 * rnd(0, 0, 1) * 0
    c = mix(c, "#eee6d0", ink(bloom(px, py, 0.33, 6, 0.42, 0.5236)))
    c = mix(c, "#27463b", ink(bloom(px, py, 0.285, 6, 0.5, 0.5236)))
    c = mix(c, "#dcbf74", ink(bloom(px, py, 0.22, 6, 0.55, 0.5236)))
    c = mix(c, "#eee6d0", ink(0.055 - hypot(px, py)))
    c = mix(c, "#27463b", ink(0.02 - hypot(px, py)))
    return c
p    = drawn()
fold = warp(fbm(freq=2, octaves=3, gain=0.42, seed=107), amount=0.09, freq=2, octaves=2, seed=108)
rib  = waves(shape="sine", freq=(64, 64))
yarn = aniso_noise(scale=(300, 40), octaves=3, gain=0.8, seed=109)
dust = fbm(freq=100, octaves=4, gain=0.95, seed=110)
material(relief=0.015, tile_size=0.3, base=surface(albedo=p.color.blur(0.0006) * (0.78 + 0.2 * yarn + 0.14 * dust + 0.05 * rib), roughness=(0.62 - 0.4 * sheen + 0.12 * yarn + 0.1 * dust).clamp(0.12, 1), height=drape * fold + 0.008 * yarn + 0.004 * rib))
