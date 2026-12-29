# Scroll engraving, 8 cm across: steel cut by hand with tight leafy scrolls, each coil shaded with fine lines, ground darkened with ink
ink = 0.6          # black left in the cuts
s1   = scatter(count=24, shape="disc", size=0.2, scale=(0.5, 1), value=(0.1, 1), profile="flat", softness=0, evenness=0.75, outline="clean", seed=82)
who  = tile_random(s1.id, seed=89).value
@pixel(units=1, out="cut leaf")
def form(x, y, u, v, w, on):
    if on < 0.05:
        return 1, 0
    s = 1 if w > 0.5 else -1
    r, a = hypot(u, v), atan2(v * s, u) / 6.2832
    g = 0.36
    q = r / g - a
    n = round(q)
    t = n + a
    d = abs(q - n) * g
    bite = abs(sin(t * t * 9.0 + 0.6))
    wid = 0.1 * (0.35 + 0.65 * bite) * smoothstep(t, 0.0, 0.8) + 0.03
    body = smoothstep(d, wid + 0.03, wid - 0.02)
    shade = smoothstep(abs(2 * fract(t * t * 7) - 1), 0.75, 0.4) * smoothstep(q - n, 0.0, 0.2 * wid / g) * body
    eye = smoothstep(r, 0.12, 0.09)
    rim = smoothstep(r, 0.96, 1.0)
    leaf = max(body, eye) * (1 - rim)
    return 1 - leaf + 0.75 * leaf * shade, leaf
m    = form(u=s1.uv.x, v=s1.uv.y, w=who, on=s1.height)
cut  = m.cut.clamp()
hatch = waves(shape="triangle", freq=(64, 48)).smoothstep(0.3, 0.7)
fine = fbm(freq=100, octaves=3, gain=0.9, seed=96)
soft = fbm(freq=5, octaves=8, gain=0.67, seed=103)
blk  = cut * (0.55 + 0.45 * hatch) * ink
material(relief=0.005, tile_size=0.08, base=surface(albedo=mix(mix("#c8cacb", "#e9eaea", 0.5 * fine + 0.5 * soft), "#7a7876", (blk * 1.8).clamp()), metallic=1, roughness=0.14 + 0.08 * fine + 0.4 * blk + 0.1 * soft, height=0.8 - 0.55 * cut * (0.6 + 0.4 * hatch)))
