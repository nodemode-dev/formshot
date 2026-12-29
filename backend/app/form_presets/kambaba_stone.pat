# Kambaba stone, 10 cm across: near-black eyes with a green iris and dark lashes swimming in moss green, like the skin of a crocodile

eyes_ = 0.7        # how many eyes
@pixel(units=5, out="z id th")
def eye(x, y):
    best, who, tt = 9, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 10) % 5, (j + 10) % 5
            me = 1 + u + 5 * v
            px, py = x - i - 0.5 - 0.8 * (rnd(u, v, 2284) - 0.5), y - j - 0.5 - 0.8 * (rnd(u, v, 2285) - 0.5)
            an = 6.2832 * rnd(u, v, 2286)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            r = hypot(qx, qy * (1 + 0.25 * rnd(u, v, 2281))) + 0.05 * fbm(x, y, 0.3, 0.3, 2282, 4)
            z = r / (0.18 + 0.28 * rnd(u, v, 2283))
            if z < best:
                best, who, tt = z, me, atan2(qy, qx)
    return best, who, tt
e = eye()
own = tile_random(e.id, seed=2288).value
on = (eyes_ + 0.1 > own)
d = fine_detail(size=0.02, specks=0.4, pits=0.05, seed=2289)
hairs = fbm(freq=30, octaves=5, gain=0.7, seed=2290)
lash = (0.5 + 0.5 * sin(e.th * 46 + 8 * hairs)).smoothstep(0.3, 0.8)
blot = warp(fbm(freq=8, octaves=6, gain=0.62, seed=2291), amount=0.04, freq=8, octaves=3, seed=2292)
bed = ramp(blot, [(0.3, "#1f2b24"), (0.42, "#36523c"), (0.52, "#5f8258"), (0.64, "#8fae78"), (0.75, "#33503c")])
pupil = (0.62 - e.z).smoothstep(0, 0.05)
iris = (0.92 - e.z).smoothstep(0, 0.05) * (1 - pupil)
fringe = (1.55 - e.z).smoothstep(0, 0.6) * (1 - pupil) * (1 - iris) * lash
eye_ = mix(mix(bed, "#1f2622", 0.85 * fringe), mix("#6f9868", "#a9c490", own), iris)
eye_ = mix(eye_, mix("#1e2322", "#2f3a35", hairs), pupil)
stone = mix(bed, eye_, on * 1.0) * (0.74 + 0.52 * d.tone)
material(relief=0.0004, tile_size=0.1, base=surface(albedo=stone, roughness=0.1 + 0.08 * d.tone, height=0.5 + 0.06 * d.height))
