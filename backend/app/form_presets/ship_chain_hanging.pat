# Hanging link chains, 40 cm across: forged chains side by side, one link seen flat, the next on edge, galvanised with rust where they rub
rust = 0.4         # rust at the contact points
@pixel(units=4, out="height id touch")
def form(x, y):
    i = floor(x)
    u = x - i - 0.5
    yy = y + 2 * rnd(i, 1, 514)
    best, me, tc = 0, 0, 0
    j = floor(yy / 1.0)
    for k in range(3):
        n = j + k - 1
        v = yy - n - 0.5
        c = (n + 4) % 4
        w = 0.12
        if True:
            vv = max(abs(v) - 0.2, 0)
            d = hypot(u, vv)
            r = (d - 0.27) / w
            if abs(r) < 1:
                z = 0.5 + 0.12 * 2.4 * sqrt(1 - r * r) - 0.12
                if z > best:
                    best, me = z, 1 + c + 4 * i
        v2 = yy - n
        e = abs(u) / w
        if abs(v2) < 0.42 and e < 1:
            cap = sqrt(max(1 - e * e, 0))
            z = 0.5 + 0.55 * sqrt(max(1 - (v2 / 0.44) ** 2, 0)) * cap ** 0.5 - 0.06
            if z > best:
                best, me = z, 30 + c + 4 * i
        tc = max(tc, smoothstep(abs(abs(v2) - 0.33), 0.16, 0.0) * smoothstep(abs(u), 0.3, 0.1))
    return best, me, tc
m    = form()
r    = tile_random(m.id, seed=521).value
on   = m.height.threshold(0.05)
d    = fine_detail(size=0.03, specks=0.4, pits=0.4, seed=528)
soft = fbm(freq=6, octaves=8, gain=0.69, seed=535)
red  = (soft + 0.3 * m.touch + 0.15 * r - 0.95 + 0.6 * rust).smoothstep(0, 0.05).threshold(0.5) * on
zinc = mix("#8c9295", "#c3c8ca", 0.6 * d.tone + 0.4 * r)
material(relief=0.15, tile_size=0.4, base=surface(albedo=mix("#25272a", mix(zinc, mix("#5e3723", "#9c6239", d.tone), red), on), metallic=on * (1 - red), roughness=mix(0.9, 0.4 + 0.16 * d.tone + 0.35 * red, on), height=m.height + 0.02 * d.height * on))
