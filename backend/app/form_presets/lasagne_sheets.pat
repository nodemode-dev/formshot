# Lasagne, frilled pasta sheets, 30 cm across: long flat sheets with ruffled edges laid across each other, dry yellow pasta
frill = 0.6        # height of the ruffles
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=8, out="height id ruf")
def sheets(x, y):
    best, me, rf = -0.2, 0, 0
    for k in range(14):
        an = 0.12 * (rnd(k, 1, 637) - 0.5)
        cx, cy = 8 * rnd(k, 2, 646), 8 * rnd(k, 3, 654)
        dx, dy = x - cx, y - cy
        dx -= 8 * round(dx / 8)
        dy -= 8 * round(dy / 8)
        if k % 2 > 0.5:
            dx, dy = dy, -dx
        a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
        side = 0.84 + 0.03 * sin(a * 9 + 4 * rnd(k, 5, 3))
        e = min(side - abs(b), 2.9 - abs(a))
        if e > 0:
            ed = smoothstep(abs(b), 0.5, 0.82)
            wv = ed * (0.5 + 0.5 * sin(a * 9 + sign(b) * 1.3 + 5 * rnd(k, 6, 3)))
            h = 0.07 * k + 0.22 * wv + 0.02 * sin(a * 2 + k)
            if h > best:
                best, me, rf = h, k + 1, wv
    return best, me, rf
p    = sheets()
r    = tile_random(p.id, seed=665).value
soft = fbm(freq=6, octaves=6, gain=0.62, seed=672)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=681)
grain = warp(aniso_noise(scale=(9, 120), octaves=4, gain=0.7, seed=689), amount=0.01, seed=700)
spk  = scatter(count=900, size=0.0025, scale=(0.3, 1), outline="natural", seed=707)
col  = mix("#d2a04a", "#f1d28a", 0.35 * r + 0.25 * soft + 0.2 * grain + 0.25 * p.ruf)
on   = (p.height + 0.19).smoothstep(0, 0.02)
material(relief=0.03, tile_size=0.3, base=surface(albedo=(mix("#6d4a1e", mix(col, "#b2792f", spk.height * 0.5) * (0.8 + 0.25 * p.height), on)) * (1 - 0.4 * vary * tile_random(p.id, seed=716).value),
    roughness=0.5 + 0.15 * fine, height=((p.height + 0.2) * (0.55 + 0.1 * frill) + 0.12 * frill * p.ruf + 0.012 * grain) * (0.4 + 1.2 * depth)))
