# Toon clouds, 4 m across: heaped round clouds seen from above, cream crowns, peach middles and lilac undersides, blue sky in the gaps
@pixel(units=5, out="height id up")
def clouds(x, y):
    best, me, o_up = 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 5, j % 5
            for k in range(3):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 471 + q)), y - j - (0 + 1 * rnd(a0, b0, 472 + q))
                an = 6.2832 * rnd(a0, b0, 473 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 474 + q)
                sz = 0.4 + 0.42 * lf * lf
                dd = hypot(px, py)
                cl = noise(i + 0.5, j + 0.5, 2.4, 2.4, 474)
                e = sz - dd - 0.5 * (cl < -0.28)
                hh = 0.25 + 0.3 * cl + 0.2 * rnd(a0, b0, 475 + q) + 0.75 * sqrt(max(sz * sz - dd * dd, 0))
                up = (px * 0.6 + py) / sz
                if e > 0 and hh > best:
                    best, me, o_up = hh, 1 + a0 + 5 * b0 + 25 * k, up
    return best, me, o_up
dusk = 0.4         # warmth of the evening light
s    = clouds()
brush = warp(fbm(freq=7, octaves=3, gain=0.45, seed=476), amount=0.03, freq=5, seed=477)
on   = s.height.smoothstep(0.0, 0.02)
v    = s.up + 0.7 * (brush - 0.5)
warm = mix("#e8dcd8", "#f0c4a4", dusk)
cl   = mix(mix("#efebe4", warm, v.smoothstep(-0.12, -0.06)), mix("#c8bcdc", "#b898c4", dusk), v.smoothstep(0.38, 0.44))
sky  = mix("#4f94d0", "#74b2e0", brush.smoothstep(0.45, 0.55))
material(relief=0.1, tile_size=4.0, base=surface(albedo=mix(sky, cl, on), roughness=0.92 - 0.2 * (1 - on), height=s.height))
