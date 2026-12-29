# Fair Isle knit, wrong side, 14 cm across: back of stranded knitting, purl bumps crossed by loose level floats of the second yarn, indigo and ecru
fluffy = 0.4       # loose fibres
slack  = 0.5       # how loose the floats hang
@helper
def purl(x, y):
    i = floor(x)
    b = y - 0.13 * cos(6.2832 * x)
    j = floor(b)
    f = b - j - 0.5
    return sqrt(max(1 - (f / 0.5) ** 2, 0)) * (0.62 + 0.38 * cos(6.2832 * (x - i - 0.5))), i, j, sin(6.2832 * (2 * x + 0.9 * f))
motif = [[int(c) for c in r] for r in "001111100000 010000010000 100000001000 100111001000 100101001000 100111001000 100000001000 010000010000 001111100100 000000001110".split()]
@pixel(units=24, out="height id ply color")
def back(x, y):
    x, y = (x + 3.4) % 24, (y + 1.3) % 24
    q = y * 1.25
    h, i, j, p = purl(x, q)
    c = motif[j % 10][i % 12]
    best, me, ply, col = 0.7 * h, 1 + i % 24 + 24 * (j % 30), p, "#e2d8c1" if c > 0 else "#3a4a78"
    for n in range(2):
        r = floor(q - 0.5) + n
        a = floor(x)
        run, left = 0, 0
        for m in range(8):
            if left == m and motif[r % 10][(a - m - 1) % 12] == motif[r % 10][a % 12]:
                left += 1
        right = 0
        for m in range(8):
            if right == m and motif[r % 10][(a + m + 1) % 12] == motif[r % 10][a % 12]:
                right += 1
        w = left + right + 1
        t = (left + x - a) / w
        if w > 1:
            sag = (0.1 + 0.12 * slack * min(w, 6)) * sin(3.14159 * t) * (0.5 + 0.9 * rnd(r % 30, (a - left) % 24, 8))
            d = abs(q - r - 0.42 - sag) / 0.24
            if d < 1:
                z = 0.4 + 0.45 * sin(3.14159 * t) ** 0.5 + 0.3 * sqrt(1 - d * d) - 0.35 * (1 - min(1, 6 * min(t, 1 - t)))
                if z > best:
                    best, me, ply, col = z, 2000 + (r % 30) * 24 + (a - left) % 24, sin(7.854 * x + 5 * d), "#3a4a78" if motif[r % 10][a % 12] > 0 else "#e2d8c1"
    return best, me, ply, col
k    = back()
r    = tile_random(k.id, seed=454).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=440)
slow = fbm(freq=4, octaves=5, gain=0.6, seed=514)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=60)
yarn = k.color * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.012, tile_size=0.14, base=surface(albedo=mix(yarn, "#e0d8c8", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
