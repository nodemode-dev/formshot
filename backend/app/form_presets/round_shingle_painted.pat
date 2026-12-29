# Fish-scale wood shingles, 1 m across: round butts painted slate-pink, grain raised through the paint, dirt under each lip
fade = 0.4         # sun-faded patches
@pixel(units=8, out="height id lip u")
def rounds(x, y):
    best, me, lp, uu = -9, 0, 0, 0
    for k in range(3):
        j = floor(y) + k - 2
        jj = (j + 8) % 8
        off = 0.5 * (jj % 2)
        i = floor(x - off)
        a = x - off - i - 0.5
        d = y - j
        butt = 1.5 + sqrt(max(0.25 - a * a, 0)) + 0.02 * noise(x, y, 0.4, 0.4, 3)
        e = min(butt - d, 0.488 - abs(a))
        if d > 0 and e > 0:
            h = 0.1 + 0.4 * d + 0.05 * rnd((i + 8) % 8, jj, 2)
            if h > best:
                best, me, lp, uu = h, 1 + (i + 8) % 8 + 8 * jj, smoothstep(butt - d, 0.07, 0), a
    return best, me, lp, uu
s    = rounds()
r    = tile_random(s.id, seed=1).value
fib  = aniso_noise(scale=(170, 5), octaves=5, gain=0.72, seed=2)
soft = fbm(freq=5, octaves=8, gain=0.67, seed=3)
d    = fine_detail(id=s.id, size=0.03, specks=0.3, pits=0.25, cracks=0.3, seed=4)
paint = mix("#9a6a6a", "#bf8f8a", 0.4 * r + 0.3 * fib + 0.3 * d.tone)
paint = mix(mix(paint, "#d5bdb3", soft.smoothstep(0.45, 0.75) * fade), "#8c7a68", (fib - 0.72).smoothstep(0, 0.08) * 0.7)
material(relief=0.026, tile_size=1.0, base=surface(albedo=mix(paint, "#e0c9bf", s.lip * 0.35), roughness=0.66 + 0.12 * fib, height=s.height + 0.06 * fib))
