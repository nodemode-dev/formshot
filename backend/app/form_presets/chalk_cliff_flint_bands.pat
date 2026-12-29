# Chalk cliff with flints, 3 m across: soft white chalk broken in blocks, level rows of knobbly black flints with white skins
flints = 0.6       # how many flints are left in the rows
@pixel(units=12, out="h id skin row")
def nod(x, y):
    h, me, sk = 0, 0, 0
    Y = y + 0.25 * noise(x, y, 6, 6, 231)
    n = floor(Y / 3)
    f = Y / 3 - n - 0.5
    for i in range(-1, 2):
        g = floor(x) + i
        for k in range(2):
            a, m = g % 12, n % 4
            if rnd(a + 20 * k, m, 232) < flints * (1 if k == 0 else 0.7):
                dx = x - g - 0.5 - 0.6 * (rnd(a + 20 * k, m, 233) - 0.5)
                dy = f * 3 - 0.35 * (rnd(a + 20 * k, m, 234) - 0.5) - 0.3 * k
                A = 0.2 + 0.42 * rnd(a + 20 * k, m, 235)
                e = hypot(dx / A, dy / (A * 0.55 + 0.04)) + 0.42 * noise(x, y, 0.35, 0.3, 236) + 0.1 * noise(x, y, 0.1, 0.1, 237)
                if e < 1:
                    z = sqrt(1 - e * e)
                    if z > h:
                        h, me, sk = z, 1 + a + 12 * m + 50 * k, smoothstep(e, 0.72, 0.85)
    return h, me, sk, smoothstep(abs(f), 0.16, 0.02)
s    = nod()
r    = tile_random(s.id, seed=238).value
b_   = broken_plates(size=0.13, smallest=0.008, stretch=1.4, stray=0.7, amount=0.8, small=0.6, worn=0.4, seed=239)
q    = tile_random(b_.id, seed=240).value
j    = fractures(mode="network", scale=9, width=0.005, wiggle=0.35, branches=0.6, seed=241).depth
d    = fine_detail(size=0.02, specks=0.2, pits=0.4, cracks=0.4, seed=242)
run  = trickle(s.row * fbm(freq=12, octaves=4, gain=0.6, seed=243).smoothstep(0.55, 0.62), length=0.12, seed=244)
ch   = mix("#d3cebf", "#eeebe2", 0.5 * q + 0.5 * d.tone) * (0.85 + 0.2 * d.tone)
ch   = mix(mix(ch, "#a9987a", run * 0.5), "#97907f", j * 0.6)
fl   = mix(mix("#2c2d31", "#55565a", d.tone), "#dcd6c8", (s.skin * (0.4 + r)).clamp())
on   = s.h.smoothstep(0.03, 0.15)
material(relief=0.055, tile_size=3, base=surface(albedo=mix(ch, fl, on), roughness=mix(0.94, 0.3 + 0.5 * s.skin, on), height=0.3 + 0.32 * b_.height - 0.2 * j - 0.12 * s.row * (1 - on) + 0.5 * s.h + 0.04 * d.height))
