# Interlocking tiles, 1.6 m across: ribbed tiles with a water channel, charcoal and old red ones mixed, lichen and rain marks
lichen = 0.3       # lichen cover
vary  = 0.6        # how much one tile differs from the next
@pixel(units=6, out="height id lip u")
def lay(x, y):
    best, me, lip, uu = -9, 0, 0, 0
    for k in range(3):
        j = floor(y) + k - 2
        jj = (j + 6) % 6
        off = 0.5 * (jj % 2)
        i = floor(x / 1.0 * 1.0 - off)
        n = round(6 / 1.0)
        a, d = x / 1.0 - off - i - 0.5, y - j - 0.06 * (rnd((i + n) % n, jj, 1) - 0.5)
        butt = 1.6 + 0 * sqrt(max(1 - 4 * a * a, 0)) + 0.02 * noise(x, y, 0.3, 0.3, 3)
        e = min(butt - d, 0.488 - abs(a))
        if d > 0 and e > 0:
            h = 0.12 + 0.38 * d + 0.05 * rnd((i + n) % n, jj, 2) + 0.16 * smoothstep(abs(abs(a) - 0.22), 0.13, 0.03)
            if h > best:
                best, me, lip, uu = h, 1 + (i + n) % n + n * jj, smoothstep(butt - d, 0.08, 0), a
    return max(best, 0), me, lip, uu
s    = lay()
r, q = tile_random(s.id, seed=2).value, tile_random(s.id, seed=3).value
d    = fine_detail(id=s.id, size=0.03, specks=0.4, pits=0.3, seed=4)
soft = fbm(freq=6, octaves=8, gain=0.67, seed=5)
grow = colonies(size=0.03, amount=0.02 + 0.25 * lichen, form="rosette", lobes=0.7, porosity=0.3, seed=6)
body = ramp(r, [(0.0, "#2f3134"), (0.33, "#3c3f43"), (0.67, "#26282b"), (1.0, "#4a4d51")]) * (0.55 + 0.9 * d.tone) * (1 + vary * 0.35 * (q - 0.5))
body = mix(mix(body, "#2b2723", soft.smoothstep(0.5, 0.8) * 0.4), "#a9ab86", grow.mask * 0.7)
body = mix(body, mix("#6e3327", "#9a5140", d.tone), tile_random(s.id, seed=31).value.smoothstep(0.62, 0.66))
material(relief=0.03, tile_size=1.6, base=surface(albedo=mix("#1f1b18", mix(body, "#4a4d51", s.lip * 0.35), s.height.smoothstep(0, 0.1)), roughness=0.8 + 0.12 * d.tone, height=s.height + 0.03 * d.height))
