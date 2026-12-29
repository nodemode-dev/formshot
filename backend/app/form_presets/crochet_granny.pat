# Crochet lace, 24 cm across: cotton shells worked in rounds, open holes, every thread twisted
washed = 0.4       # yellowed with age
@pixel(units=6, out="height id tw")
def shells(x, y):
    best, me, tw = 0, 0, 0
    for k in range(2):
        j = floor(y) + k
        off = 0.5 * (abs(j) % 2)
        i = floor(x - off)
        px, py = x - i - off - 0.5, y - j - 0.0
        r, a = hypot(px, py + 0.0), atan2(-py, px)
        if py < 0.12:
            fan = a / 3.1416 * 7
            n = floor(fan)
            f = fan - n - 0.5
            if r > 0.08 and r < 0.92 and a > -0.05:
                wide = 0.24 + 0.24 * smoothstep(r, 0.1, 0.55)
                h = sqrt(max(1 - (f / wide / 1.05) ** 2, 0)) * smoothstep(r, 0.08, 0.2) * smoothstep(r, 0.92, 0.8)
                h = h * (0.72 + 0.2 * smoothstep(r, 0.2, 0.7))
                if h > best:
                    best, me, tw = h, 1 + (i + 6) % 6 + 6 * ((j + 6) % 6), sin(r * 60 + f * 5)
        rim = abs(r - 0.93)
        if rim < 0.075 and py < 0.05:
            h = 0.95 * sqrt(1 - (rim / 0.075) ** 2)
            if h > best:
                best, me, tw = h, 50 + (i + 6) % 6 + 6 * ((j + 6) % 6), sin(a * 40 + rim * 60)
    return best, me, tw
s    = shells()
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=2)
r    = tile_random(s.id, seed=3).value
on   = s.height.smoothstep(0.1, 0.3)
yarn = mix(mix("#b3a68e", "#a08655", washed), mix("#f7f3ea", "#efdcae", washed), 0.5 * s.height + 0.2 * (0.5 + 0.5 * s.tw) + 0.25 * fuzz + 0.05 * r)
material(relief=0.022, tile_size=0.24, base=surface(albedo=mix("#4a4137", yarn, on), roughness=0.88, height=0.85 * s.height + 0.05 * s.tw * on + 0.04 * fuzz, opacity=on))
