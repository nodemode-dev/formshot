# Aquatint night hills, 40 cm across: flat bitten tones in steps from cream to sepia black, moonlit hills and pale discs, every tone broken by tiny white resin grains
bite = 0.6         # depth of the bite
@pixel(units=6, out="t e")
def hills(x, y):
    t, e = 0.05, 9
    for k in range(4):
        j = floor(y / 1.5) + k - 2
        jj = j % 4
        c = 0.62 * sin(x * 1.0472 * (1 + jj % 2) + 6.28 * rnd(jj, 1, 2001)) + 0.3 * noise(x, jj * 1.5, 1.1, 1, 2002) + 0.05 * noise(x, jj * 1.5, 0.2, 1, 2003)
        d = y - 1.5 * j - c
        mx = 6 * rnd(jj, 2, 2001)
        px = x - mx
        px -= 6 * round(px / 6)
        m = hypot(px, d + 0.62) - 0.26
        if d > 0:
            q = floor(4 * smoothstep(d + 0.25 * noise(x, y, 0.8, 0.5, 2004), 2.0, 0.0))
            t = 0.22 + 0.26 * q
            t = clamp(t - 0.18 * (jj % 2), 0.05, 1)
        elif m < 0:
            t = 0
        e = min(e, min(abs(d), abs(m)))
    return t, e
b    = hills()
w    = worley(scale=190, jitter=1, bend=0.3, seed=2005)
gr   = w.f1 * 1.2 + 0.25 * (tile_random(w.id, seed=2006).value - 0.5)
t    = b.t.clamp()
ink  = (gr - 0.66 + (0.4 + 0.5 * bite) * t).smoothstep(-0.05, 0.12) * t.smoothstep(0, 0.05)
tooth = fbm(freq=60, octaves=4, gain=0.75, seed=2007)
wash = fbm(freq=5, octaves=6, gain=0.6, seed=2008)
paper = mix("#e6dbc2", "#f0e8d5", tooth)
material(relief=0.0009, tile_size=0.4, base=surface(albedo=mix(mix(paper, "#8a7356", 0.5 * t), "#2c241f", (ink * (0.35 + 0.62 * t) * (0.85 + 0.3 * wash)).clamp()), roughness=0.86 - 0.12 * ink, height=0.5 + 0.3 * tooth + 0.2 * ink))
