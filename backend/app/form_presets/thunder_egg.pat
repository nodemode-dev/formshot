# Thunder egg, 20 cm across: brown stone balls sawn in half: a many-pointed star of blue-grey agate inside a rough rusty shell

points_ = 6        # points of the star (4 to 9)
@pixel(units=3, out="star shell id t")
def egg(x, y):
    st, sh, who, tt = -9, 9, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 6) % 3, (j + 6) % 3
            me = 1 + u + 3 * v
            px, py = x - i - 0.5 - 0.75 * (rnd(u, v, 2135) - 0.5), y - j - 0.5 - 0.75 * (rnd(u, v, 2136) - 0.5)
            an = 6.2832 * rnd(u, v, 2137)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            r0 = 0.27 + 0.22 * rnd(u, v, 2131)
            r, th = hypot(px, py), atan2(py, px) + 6 * rnd(u, v, 2132)
            a = th * floor(points_ + 0.5) / 6.2832
            k = floor(a)
            f = abs(a - k - 0.5) * 2
            lump = 0.05 * fbm(x, y, 0.4, 0.4, 2133, 4)
            lim = r0 * (0.34 + 0.12 * rnd(me, 3, 2134) + (0.12 + 0.44 * rnd((k + 40) % floor(points_ + 0.5), me, 2134)) * f ** (1.5 + rnd(me, 4, 2134)))
            z = (r + lump) / r0
            if z < sh:
                sh, who = z, me
                st = (lim - r + 0.4 * lump) / r0
                tt = st
    return st, sh, who, tt
e = egg()
@pixel(units=32, out="wide thin")
def band_(x, y, t, who):
    return noise(t * 22, who * 1.7, 0.9, 1, 2141), noise(t * 22, who * 2.9, 0.25, 1, 2142)
b = band_(e.t, e.id)
own = tile_random(e.id, seed=2143).value
d = fine_detail(size=0.02, specks=0.5, pits=0.15, seed=2144)
cloud = fbm(freq=9, octaves=7, gain=0.62, seed=2145)
ash = palette(colors=[(0, "#8b7a66"), (0.5, "#9d8b74"), (0.85, "#75665a")], size=0.12, seed=2146)
shell = mix("#6d3c25", "#a8683c", cloud)
agate = ramp(0.5 + 0.45 * b.wide + 0.2 * b.thin, [(0.1, "#4f6076"), (0.35, "#8c9db0"), (0.55, "#dcdfe0"), (0.75, "#b9a08c"), (0.95, "#efe9df")])
agate = mix(agate, mix("#c9c4d6", "#f0eef2", tile_random(worley(scale=90, seed=2147).id, seed=2148).value), (e.t - 0.36 - 0.08 * own).smoothstep(0, 0.02))
in_ = (1 - e.shell).smoothstep(0, 0.02)
core = e.star.smoothstep(0, 0.012)
hem = (0.03 - abs(e.star)).smoothstep(0, 0.02) * in_
stone = mix(ash, shell * (0.8 + 0.5 * tile_random(worley(scale=60, bend=0.4, seed=2149).id, seed=2150).value), in_)
stone = mix(mix(stone, agate, core * in_), "#3c2118", 0.7 * hem) * (0.72 + 0.56 * d.tone)
gloss = core * in_
material(relief=0.003, tile_size=0.2, base=surface(albedo=stone, roughness=mix(0.7 - 0.25 * in_, 0.07, gloss) + 0.08 * d.tone, height=0.5 + 0.12 * d.height * (1 - gloss) + 0.06 * in_))
