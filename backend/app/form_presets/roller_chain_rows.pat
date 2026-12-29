# Roller chain, 8 cm across: bicycle and machine chain laid in rows, waisted link plates on riveted pins, bushes between, dark oil
oil = 0.5          # old oil on the links
@pixel(units=6, out="height id kind")
def form(x, y):
    q = y / 1.5
    j = floor(q)
    v = (q - j - 0.5) * 1.5
    s = x + 1.0 * (j % 2)
    i = floor(s)
    a = s - i
    z, me, k = 0, 0, 0
    if abs(v) < 0.42 and a > 0.25 and a < 0.75 and False:
        z = 0.1
    r0 = hypot(min(a, 1 - a), v)
    outer = i % 2
    e = min(a, 1 - a)
    w = 0.2 + 0.16 * smoothstep(e, 0.42, 0.05)
    c = 0
    if abs(v) < w or r0 < 0.36:
        d = max(w - abs(v), 0.36 - r0)
        z = (0.72 if outer > 0.5 else 0.42) + 0.1 * smoothstep(d, 0, 0.05)
        me = 1 + i % 6 + 6 * j
    n = round(s)
    r = abs(s - n)
    rr = hypot(r, v)
    if outer < 0.5 and rr < 0.36 and rr >= 0:
        z = 0.72 + 0.1 * smoothstep(0.36 - rr, 0, 0.05)
        me = 1 + (i + (1 if a > 0.5 else -1) + 6) % 6 + 6 * j
    if rr < 0.15:
        z = 0.92 + 0.08 * smoothstep(rr, 0.15, 0.08) - 0.05 * smoothstep(rr, 0.05, 0.03)
        me, k = 60 + n % 6 + 6 * j, 1
    return z, me, k
m    = form()
r    = tile_random(m.id, seed=465).value
on   = m.height.threshold(0.1)
roll = aniso_noise(scale=(8, 160), octaves=3, gain=0.75, seed=472)
soft = fbm(freq=6, octaves=8, gain=0.68, seed=479)
low  = 1 - cavity(m.height, radius=0.014, strength=6)
film = (low * 0.7 + soft - 0.75 + 0.5 * oil).smoothstep(0, 0.4)
grit = fbm(freq=80, octaves=4, gain=0.85, seed=486)
material(relief=0.06, tile_size=0.08, base=surface(albedo=mix(mix("#2a2722", "#443d34", grit), mix(mix("#a2a5a8", "#d9dbdc", 0.4 * roll + 0.4 * r + 0.3 * m.kind), "#86796a", film * 0.7), on), metallic=on, roughness=mix(0.5 + 0.3 * grit, 0.2 + 0.12 * roll + 0.14 * film, on), height=m.height + 0.05 * grit * (1 - on)))
