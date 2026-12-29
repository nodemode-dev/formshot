# Slate roof, 1.6 m across: thin blue-purple slates with dressed edges, one slipped here and there, lichen dots
slip = 0.12        # share of slipped slates
@pixel(units=10, out="height id edge")
def slates(x, y):
    best, me, ed = -9, 0, 0
    for k in range(3):
        j = floor(y) + k - 2
        jj = (j + 10) % 10
        off = 0.5 * (jj % 2)
        u = x / 1.25 - off
        i = floor(u)
        ii = (i + 8) % 8
        a = u - i
        q = rnd(ii, jj, 1)
        drop = 0
        if q < slip:
            drop = 0.22 * rnd(ii, jj, 2)
        rot = 0.05 * (rnd(ii, jj, 3) - 0.5)
        d = y - j - drop - rot * (a - 0.5) - 0.03 * fbm(x, y, 0.25, 0.25, 4)
        e = min(min(a, 1 - a) * 1.25 - 0.012, 2.02 - d)
        if d > 0 and e > 0:
            h = 0.12 + 0.36 * d + 0.05 * rnd(ii, jj, 5) + 0.04 * smoothstep(e, 0, 0.05)
            if h > best:
                best, me, ed = h, 1 + ii + 8 * jj, smoothstep(e, 0.06, 0)
    return max(best, 0), me, ed
s    = slates()
r, q = tile_random(s.id, seed=6).value, tile_random(s.id, seed=7).value
lam  = fbm(freq=16, octaves=7, gain=0.68, seed=8)
d    = fine_detail(id=s.id, size=0.03, specks=0.3, pits=0.2, seed=9)
lich = colonies(size=0.025, amount=0.05, form="rosette", lobes=0.6, porosity=0.3, seed=10)
col  = ramp(r, [(0, "#3f4a57"), (0.35, "#525d6b"), (0.6, "#5a5266"), (0.85, "#6a737c"), (1, "#4c5a55")]) * (0.6 + 0.8 * d.tone)
material(relief=0.02, tile_size=1.6, base=surface(albedo=mix(mix(col, "#8c949c", s.edge * 0.35), "#b3b48f", lich.mask * 0.7), roughness=0.5 + 0.2 * lam + 0.08 * q, height=s.height + 0.05 * lam + 0.02 * d.height))
