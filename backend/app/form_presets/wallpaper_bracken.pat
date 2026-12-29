# Bracken frond wallpaper, 70 cm across: pale twice-divided fern fronds standing in rows like pressed specimens on dark forest green
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=2, out="color")
def drawn(x, y):
    c = "#22372f"
    c = mix(c, "#2c463a", 0.6 * smoothstep(fbm(x, y, 0.3, 0.3, 111, 5), 0, 0.5))
    for k in range(2):
        q = floor(x + 0.5 * k)
        px, py = x + 0.5 * k - q - 0.5, near(y - 0.78 * k - 0.4 * (q % 2), 2) 
        px -= 0.05 * sin(1.4 * py) * (1 - 2 * k)
        t = clamp((py + 0.92) / 1.84, 0, 1)
        w = 0.46 * t ** 0.75 * (1 - smoothstep(t, 0.8, 0.99))
        z = abs(px)
        p = 0.105 + 0 * t
        s = py + 0.55 * z + 0.3 * z * z
        m = near(s, p)
        g = clamp(z / max(w, 0.01), 0, 1.2)
        ww = 0.047 * (1.08 - g) * (0.45 + 0.55 * abs(cos(near(z + 0.5 * m * sign(m), 0.03) * 104.7)))
        d = min(ww - abs(m), w - z)
        a = mix("#9fb48a", "#dfe3bd", 0.3 + 0.7 * rnd(q, k, 112))
        c = mix(c, a, ink(d))
        c = mix(c, "#6f8a62", ink(min(d, 0.003 - abs(m))))
        c = mix(c, "#c9b88a", ink(min(0.012 * (0.3 + t) - z, 0.96 - abs(py))))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=258)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=259)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=260), amount=0.04, freq=4, seed=261)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=262).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0029, tile_size=0.7, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.8 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
