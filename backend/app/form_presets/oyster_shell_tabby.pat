# Oyster shell tabby, 50 cm across: old coastal concrete of burnt lime, sand and whole oyster shells, washed out so that the shells stand clear
washed = 0.6       # how far the shells stand out
grime = 0.35       # grey weathering
@pixel(units=6, out="id dome rib nac")
def shells(x, y):
    top, me, dm, rb, nc = -1, 0, 0, 0, 0
    for k in range(25):
        i, j = floor(x) + k % 5 - 2, floor(y) + floor(k / 5) - 2
        ii, jj = (i + 6) % 6, (j + 6) % 6
        z = rnd(ii, jj, 1)
        r = 0.55 + 0.55 * rnd(ii, jj, 2)
        dx, dy = x - i - 0.5 - 0.7 * (rnd(ii, jj, 3) - 0.5), y - j - 0.5 - 0.7 * (rnd(ii, jj, 4) - 0.5)
        t = 6.2831853 * rnd(ii, jj, 5)
        l, s = (dx * cos(t) + dy * sin(t)) / r, (-dx * sin(t) + dy * cos(t)) / r
        s = s + 0.18 * l * l * (rnd(ii, jj, 6) - 0.5) * 2
        e = 1 - l * l - (s / (0.68 + 0.24 * l)) ** 2 + 0.28 * fbm(x, y, 0.5, 0.5, 30 + ii + 6 * jj, 4)
        if e > 0 and z > top:
            q = hypot(l + 0.9, 1.25 * s) + 0.07 * fbm(x, y, 0.4, 0.4, 70 + ii, 4)
            top, me = z, 1 + ii + 6 * jj
            dm, rb = sqrt(min(e, 1)), 0.5 + 0.5 * cos(q * 34)
            nc = (rnd(ii, jj, 7) > 0.55) * smoothstep(e, 0.12, 0.3)
    return me, dm, rb, nc
p    = shells()
q    = scatter(count=2600, shape="pebble", size=0.016, scale=(0.3, 1), aspect=0.5, seed=762)
d    = fine_detail(size=0.02, specks=0.6, pits=0.4, seed=763)
own  = tile_random(p.id, seed=764).value
on   = p.dome.smoothstep(0.0, 0.12)
rib  = p.rib * (1 - 0.8 * p.nac)
dish = mix(0.3 + 0.6 * p.dome + 0.10 * p.rib, 0.75 - 0.4 * p.dome, p.nac)
shell = mix(ramp(own, [(0, "#8f897d"), (0.3, "#b9b1a1"), (0.7, "#d8d1c2"), (1, "#8a8790")]) * (0.65 + 0.35 * p.rib), mix("#e2ddd6", "#b7afc0", own * p.dome), p.nac) * (0.7 + 0.6 * d.tone)
lime = mix("#a3957a", "#bfb299", d.tint) * (0.4 + d.tone)
lime = mix(lime, mix("#8d8678", "#ddd8cc", tile_random(q.id, seed=765).value), q.height.smoothstep(0.1, 0.3) * 0.8)
bury = (tile_random(p.id, seed=766).value - 0.75 + washed).smoothstep(0, 0.02)
on   = on * bury
soft = fbm(freq=4, octaves=9, gain=0.65, seed=767).levels(0.45, 0.75)
wall = mix(lime, shell, on) * mix("#ffffff", "#9b988c", soft * grime)
material(relief=0.035, tile_size=0.5, base=surface(albedo=wall, roughness=mix(0.95, 0.6 + 0.2 * rib, on), height=mix(0.25 + 0.12 * q.height + 0.10 * d.height, 0.40 + 0.5 * dish, on)))
