# Stacked coin edges, 9 cm across: columns of coins seen from the side, milled reeding on every rim, thick and thin, silver, copper and gold
gold_ = 0.35       # share of gold coins
@pixel(units=4, out="height id reed")
def form(x, y):
    x, y = (x + 0.35) % 4, y
    i = floor(x)
    c = i % 4
    yy = (y + rnd(c, 1, 866)) * 5
    j = floor(yy)
    e = rnd(j % 20, c, 873)
    u = (x - i - 0.5 + 0.05 * (rnd(j % 20, c, 880) - 0.5)) * 2.12
    t = yy - j
    if abs(u) >= 1:
        return 0, 0, 0
    a = asin(u) / 6.2832
    n = 90 + 40 * floor(e * 3)
    rd = abs(2 * fract(a * n + e) - 1)
    k = 1 if rnd(j % 20, c, 887) < 0.8 else 0
    ed = min(t, 1 - t)
    z = sqrt(1 - u * u) * (0.9 + 0.1 * smoothstep(ed, 0.02, 0.16)) - 0.02 * (1 - rd) * k * smoothstep(ed, 0.1, 0.2)
    return z, 1 + j % 20 + 20 * c, rd * k * smoothstep(ed, 0.1, 0.2)
m    = form()
r, s = tile_random(m.id, seed=894).value, tile_random(m.id, seed=901).value
on   = m.height.threshold(0.03)
fine = fbm(freq=100, octaves=3, gain=0.9, seed=908)
low  = 1 - cavity(m.height, radius=0.008, strength=14)
met  = mix(mix("#c4c3be", "#e6e5e0", 0.5 * s + 0.5 * fine), mix("#b97a55", "#dca07a", s), (r - 0.72).threshold(0))
met  = mix(met, mix("#d3a347", "#f2d488", 0.5 * s + 0.5 * fine), (gold_ - r).threshold(0))
material(relief=0.1, tile_size=0.09, base=surface(albedo=mix("#241f1b", mix(met, met * 0.62, (low + 0.35 * (1 - m.reed) * 0.6).clamp()), on), metallic=on, roughness=mix(0.8, 0.2 + 0.14 * fine + 0.2 * low + 0.1 * s, on), height=m.height))
