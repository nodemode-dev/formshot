# Russian malachite mosaic, 50 cm across: palace tabletop pieced from thin malachite: rings and ribbons cut and joined along wandering seams so the pattern flows on

bands = 9          # bands in each piece (5 to 14)
@pixel(units=5, out="edge id t")
def piece(x, y):
    f1, f2, who, ba, bb = 9, 9, 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 10) % 5, (j + 10) % 5
            me = 1 + u + 5 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 1615) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 1616) - 0.5)
            an = 6.2832 * rnd(u, v, 1617)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            qx += 0.1 * fbm(x, y, 0.8, 0.8, 1611, 3)
            w = hypot(qx, qy) + 0.02 * fbm(x, y, 0.3, 0.3, 1612, 3)
            if w < f1:
                f2, f1, who, ba, bb = f1, w, me, qx, qy
            elif w < f2:
                f2 = w
    cx, cy = 0.9 * rnd(who, 1, 1613), 0.8 * (rnd(who, 2, 1613) - 0.5)
    far = hypot(ba - cx, bb - cy)
    t = far + 0.07 * sin(atan2(bb - cy, ba - cx) * 5) * rnd(who, 3, 1613) + 0.05 * fbm(x, y, 0.6, 0.6, 1614, 3)
    return f2 - f1, who, t
p = piece()
@pixel(units=32, out="wide thin")
def ribbon(x, y, t, who):
    q = t * bands * 1.0
    return noise(q, who * 1.37, 0.9, 1, 1616), noise(q, who * 2.11, 0.24, 1, 1617)
r = ribbon(p.t, p.id)
own = tile_random(p.id, seed=1618).value
d = fine_detail(size=0.012, specks=0.2, pits=0.03, seed=1619)
green = ramp(0.5 + 0.42 * r.wide + 0.17 * r.thin + 0.1 * (own - 0.5), [(0.08, "#0f3d2f"), (0.3, "#1f6a4e"), (0.52, "#3c9c75"), (0.75, "#7cc7a0"), (0.95, "#b5e0c4")])
seam = (0.018 - p.edge).smoothstep(0, 0.012)
stone = mix(green, "#123327", 0.7 * seam) * (0.75 + 0.5 * d.tone)
material(relief=0.0004, tile_size=0.5, base=surface(albedo=stone, roughness=0.1 + 0.08 * d.tone, height=0.5 + 0.06 * d.height - 0.12 * seam))
