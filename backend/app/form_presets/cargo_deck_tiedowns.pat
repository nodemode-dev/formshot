# Cargo deck, 3 m across: dark deck plates with raised pads, recessed cross-shaped lashing pots, worn yellow lane lines and black tyre scuffs
worn = 0.5         # wear of deck and paint
@pixel(units=8, out="z pot bar line_ pad")
def deck(x, y):
    i, j = floor(x / 4), floor(y / 4)
    px, py = x - 4 * i - 2, y - 4 * j - 2
    z = 0.55
    sm = min(2 - abs(px), 2 - abs(py))
    z -= 0.2 * smoothstep(sm, 0.05, 0.025)
    r = hypot(px, py)
    pot = smoothstep(r, 0.52, 0.48)
    a, b = (px + py) * 0.7071, (px - py) * 0.7071
    br = max(smoothstep(abs(a), 0.1, 0.07), smoothstep(abs(b), 0.1, 0.07)) * (r < 0.5)
    rim = smoothstep(abs(r - 0.6), 0.09, 0.07)
    u, v = x * 2, y * 2
    p, q = floor(u), floor(v)
    f, g = u - p - 0.5, v - q - 0.5
    if (p + q) % 2 == 0:
        f, g = g, f
    pd = smoothstep(max(abs(f) * 0.42, abs(g) * 1.6), 0.17, 0.12) * (r > 0.8) * (sm > 0.2)

    ll = abs(y - 6)
    ln = smoothstep(abs(ll - 1.55), 0.13, 0.11)
    z = z + 0.14 * pd + 0.1 * rim
    if pot > 0:
        z = mix(z, 0.12 + 0.36 * sqrt(max(br, 0)), pot)
    return z, pot, br * pot, ln * (1 - pot) * (r > 0.7), max(pd, rim)
s    = deck()
soft = fbm(freq=4, octaves=8, gain=0.65, seed=1221)
fine = fbm(freq=60, octaves=4, gain=0.8, seed=1222)
tyre = warp(aniso_noise(scale=(3, 26), octaves=4, gain=0.6, seed=1223), amount=0.04, freq=2, seed=1224).smoothstep(0.58, 0.72)
sc   = scratches(count=300, length=(0.02, 0.2), width=0.0012, angle_spread=60, breakup=0.4, seed=1225)
bare = ((s.pad * (soft - 0.62 + 0.3 * worn).smoothstep(0, 0.06)) + s.bar).clamp().threshold(0.5)
pt   = s.line_ * (soft + 0.3 * (fine - 0.5) + 0.35 * sc - 0.4 - 0.25 * worn).smoothstep(0.02, -0.03)
dk   = mix("#474a4c", "#66696a", 0.6 * soft + 0.4 * fine)
dk   = mix(mix(dk, "#c79a2c", pt), "#2b2b2c", tyre * 0.6 + 0.3 * s.pot * (1 - s.bar))
material(relief=0.022, tile_size=3.0, base=surface(albedo=mix(dk, mix("#a4a6a6", "#c6c8c6", fine), bare), roughness=mix(0.6 + 0.14 * fine, 0.34 + 0.16 * fine, bare), height=s.z + 0.012 * fine - 0.01 * sc, metallic=bare))
