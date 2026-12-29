# Wet kelp, 40 cm across: long ruffled straps lying over each other, olive to amber, slick, with little air bladders
@pixel(units=6, out="height id u")
def straps(x, y):
    best, me, uu = 0, 0, 0
    for k in range(9):
        c = 6 * (k + 0.4 * rnd(k, 1, 2)) / 9
        q = floor(1 + 1.99 * rnd(k, 2, 2))
        px = x - c - 0.35 * sin(6.2832 * q * y / 6 + 6 * rnd(k, 3, 2)) - 0.12 * noise(x * 0 + k, y, 1, 1.5, 4)
        px -= 6 * round(px / 6)
        w = 0.55 + 0.22 * rnd(k, 4, 2) + 0.08 * noise(k, y, 1, 0.4, 5)
        a = px / w
        if abs(a) < 1:
            ruf = 0.13 * abs(a) ** 2 * sin(y * 6.2832 * 5 / 3 + 9 * rnd(k, 5, 2) + 2 * a)
            h = 0.15 + 0.6 * rnd(k, 6, 2) + 0.1 * (1 - a * a) + ruf
            if h > best:
                best, me, uu = h, k + 1, a
    return best, me, uu
s    = straps()
wet  = 0.7         # slick with water
r    = tile_random(s.id, seed=6).value
wr   = aniso_noise(scale=(40, 14), octaves=4, gain=0.6, seed=7)
bl   = scatter(count=40, size=0.017, scale=(0.5, 1), evenness=0.6, softness=1, seed=8)
soft = fbm(freq=6, octaves=6, gain=0.6, seed=9)
col  = ramp(0.5 * r + 0.3 * soft + 0.2 * wr, [(0.1, "#33330f"), (0.4, "#5a4f18"), (0.7, "#8a6a20"), (1, "#b38a3a")])
on   = s.height.smoothstep(0.05, 0.12)
material(relief=0.045, tile_size=0.4, base=surface(albedo=mix("#26271a", mix(col, "#a98a3e", bl.height.smoothstep(0.1, 0.4) * 0.6), on), roughness=0.36 - 0.28 * wet + 0.1 * wr, height=s.height + 0.05 * wr * on + 0.14 * bl.height * on))
