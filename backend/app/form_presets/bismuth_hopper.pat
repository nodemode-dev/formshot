# Bismuth crystals, 8 cm across: square stairways of metal that sink in spiral steps, run through pink, gold, green and blue tarnish

stairs = 5         # steps in a crystal (3 to 8)
tarnish = 0.7      # strength of the colours
@pixel(units=4, out="high id step rim")
def hop(x, y):
    best, who, st, rm = -9, 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 8) % 4, (j + 8) % 4
            me = 1 + u + 4 * v
            px, py = x - i - 0.5 - 0.8 * (rnd(u, v, 3386) - 0.5), y - j - 0.5 - 0.8 * (rnd(u, v, 3387) - 0.5)
            an = 6.2832 * rnd(u, v, 3388)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            a = 0.35 * (rnd(u, v, 3381) - 0.5) + 0.5 * floor(2.99 * rnd(u, v, 3382))
            qx, qy = px * cos(a) + py * sin(a), py * cos(a) - px * sin(a)
            hw, hh = 0.5 + 0.36 * rnd(u, v, 3383), 0.5 + 0.36 * rnd(u, v, 3384)
            e = min(hw - abs(qx), hh - abs(qy))
            if e > 0:
                th = 0.25 * floor((atan2(qy, qx) / 6.2832 + 0.5) * 4)
                k = floor(e / 0.42 * stairs + th)
                lift = 0.62 * rnd(u, v, 3385)
                h = 0.4 + lift - 0.42 * k / stairs
                if h > best:
                    f = e / 0.42 * stairs + th
                    best, who, st, rm = h, me, k, f - floor(f)
    return max(best, 0), who, st, rm
h = hop()
own = tile_random(h.id, seed=3391).value
film = fbm(freq=4, octaves=5, gain=0.5, seed=3392)
d = fine_detail(size=0.02, specks=0.15, pits=0.02, seed=3393)
t = fract(0.09 * h.step + 0.9 * own + 1.1 * film + 0.12 * h.rim)
hue = ramp(t, [(0, "#e6b84f"), (0.16, "#e58a62"), (0.3, "#d9649a"), (0.46, "#8f6ad0"), (0.6, "#4f8fdc"), (0.74, "#45bfb4"), (0.88, "#9fcf6a"), (1, "#e6b84f")])
metal_ = mix("#c9c4c4", "#ece6e2", d.tint)
lip = (h.rim - 0.86).smoothstep(0, 0.05) + (0.1 - h.rim).smoothstep(0, 0.05)
stone = mix(mix(metal_, hue, tarnish), "#efe9e6", 0.4 * lip) * (0.88 + 0.24 * d.tone)
material(relief=0.07, tile_size=0.08, base=surface(albedo=stone, roughness=0.3 + 0.08 * d.tone, height=0.05 + 0.8 * h.high + 0.015 * lip + 0.006 * d.height, metallic=1))
