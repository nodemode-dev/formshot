# Pietersite, 12 cm across: storm stone: torn swirls of silky fibre in midnight blue, gold and rust, each tuft lying another way

gold = 0.45        # gold and rust against blue
@pixel(units=6, out="edge id a b")
def tuft(x, y):
    x, y = x + 0.5 * fbm(x, y, 1.4, 1.4, 3021, 4), y + 0.5 * fbm(x, y, 1.4, 1.4, 3022, 4)
    f1, f2, who, ba, bb = 9, 9, 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 12) % 6, (j + 12) % 6
            me = 1 + u + 6 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 3023) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 3024) - 0.5)
            an = 6.2832 * rnd(u, v, 3025)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            w = hypot(px, py)
            if w < f1:
                f2, f1, who, ba, bb = f1, w, me, qx, qy
            elif w < f2:
                f2 = w
    return f2 - f1, who, ba, bb
t = tuft()
@pixel(units=32, out="silk band")
def comb_(x, y, a, b, who):
    c = b + 0.35 * sin(a * 3 + who) * 0.6
    return noise(a * 6 + who * 3.1, c * 60, 2.5, 1, 3027) + 0.5 * noise(a * 5, c * 140 + who, 3, 1, 3028), noise(who * 2.3, c * 7, 1, 1, 3029)
c = comb_(t.a, t.b, t.id)
own = tile_random(t.id, seed=3030).value
d = fine_detail(size=0.012, specks=0.2, pits=0.03, seed=3032)
v = (0.45 + 0.38 * c.band + 0.2 * c.silk).clamp()
blue = ramp(v, ["#1f2633", "#2f4560", "#5f7f9d", "#a9c0cc"])
warm = ramp(v, ["#3a1c12", "#8a4418", "#cf8a2c", "#efcf80"])
stone = mix(blue, warm, (own + 0.25 * c.band < gold + 0.03) * 1.0) * (0.9 + 0.16 * c.silk)
stone = mix(stone, "#23202a", 0.6 * (0.09 - t.edge).smoothstep(0, 0.08)) * (0.84 + 0.32 * d.tone)
material(relief=0.0004, tile_size=0.12, base=surface(albedo=stone, roughness=0.11 + 0.05 * c.silk, height=0.5 + 0.04 * c.silk + 0.04 * d.height))
