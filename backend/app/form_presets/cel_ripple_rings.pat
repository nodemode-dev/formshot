# Cel-shaded pond, 2 m across: crossing rings of ripples cut into flat steps of green and teal, ink-thin light lines, round lily pads
pads = 0.4         # number of lily pads
@pixel(units=4, out="w")
def pond(x, y):
    s = 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            a, b = i % 4, j % 4
            if rnd(a, b, 581) < 0.5:
                d = hypot(x - i - rnd(a, b, 582), y - j - rnd(a, b, 583))
                sz = 0.9 + 0.9 * rnd(a, b, 584)
                s += sin(d * (17 + 7 * rnd(a, b, 585))) * smoothstep(d, sz, 0.25 * sz)
    return 0.5 + 0.28 * s + 0.12 * noise(x, y, 1.2, 1.2, 586)
w    = pond().w
g    = fbm(freq=3, octaves=2, gain=0.4, seed=587)
col  = ramp(w + 0.5 * (g - 0.5), [(0, "#1c5a66"), (0.3, "#267a7c"), (0.48, "#389890"), (0.64, "#62b89c"), (0.82, "#a4dcb4")], interpolation="constant")
lin  = (0.02 - abs(w - 0.74)).smoothstep(0, 0.008)
col  = mix(col, "#e8f5e0", lin * 0.85)
p    = scatter(count=int(3 + 40 * pads), size=0.075, scale=(0.5, 1), profile="flat", evenness=0.7, softness=0.05, value=(0.7, 1), outline="clean", seed=588)
@pixel(units=1, out="cut rim vein")
def pad(x, y):
    u, v = p.uv.x - 0.5, p.uv.y - 0.5
    a = atan2(v, u)
    r = hypot(u, v) * 2
    q = a * 9 / 6.2832
    return (abs(a) > 0.28) + 0, smoothstep(r, 0.86, 0.9), smoothstep(abs(q - floor(q) - 0.5) * r, 0.05, 0.03)
q    = pad()
on   = p.height.smoothstep(0.3, 0.4) * q.cut
pc   = mix(mix("#4f9a3c", "#7cbc48", tile_random(p.id, seed=589).value.threshold(0.5)), "#2f6a34", max(q.rim, q.vein * 0.7))
material(relief=0.02, tile_size=2.0, base=surface(albedo=mix(col, pc, on), roughness=mix(0.1 + 0.1 * g, 0.55, on), height=mix(0.3 * w + 0.1 * lin, 0.6 + 0.08 * q.rim - 0.05 * q.vein, on)))
