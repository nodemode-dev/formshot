# Amethyst geode, 30 cm across: sawn hollow stone: grey rind, thin blue-white agate bands, then violet crystals crowding into the dark hollow

hollow = 0.55      # how far the hollow opens
@pixel(units=2, out="t id")
def geo(x, y):
    best, who = 9, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 4) % 2, (j + 4) % 2
            me = 1 + u + 2 * v
            px, py = x - i - 0.5 - 0.2 * (rnd(u, v, 3304) - 0.5), y - j - 0.5 - 0.2 * (rnd(u, v, 3305) - 0.5)
            an = 6.2832 * rnd(u, v, 3306)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            r = hypot(qx, qy * (1.1 + 0.4 * rnd(u, v, 3301))) + 0.12 * fbm(x, y, 0.6, 0.6, 3302, 3)
            z = r / (0.5 + 0.1 * rnd(u, v, 3303))
            if z < best:
                best, who = z, me
    return best, who
g = geo()
@pixel(units=22, out="high id face")
def tips(x, y):
    best, who, fc = -9, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 44) % 22, (j + 44) % 22
            me = 1 + u + 22 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 3310) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 3311) - 0.5)
            an = 6.2832 * rnd(u, v, 3312)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            top, k = -9, 0
            for q in range(6):
                a = 1.0472 * q
                c = qx * cos(a) + qy * sin(a)
                if c > top:
                    top, k = c, q
            z = 0.5 + 0.5 * rnd(u, v, 3309) - 1.1 * top
            if z > best:
                best, who, fc = z, me, k
    return best, who, fc
t = tips()
@pixel(units=22, out="v")
def facet(x, y, who, fc):
    return rnd(who, fc, 3315)
f = facet(t.id, t.face)
d = fine_detail(size=0.02, specks=0.4, pits=0.15, seed=3316)
cloud = fbm(freq=9, octaves=7, gain=0.63, seed=3317)
rind = palette(colors=[(0, "#6d675f"), (0.5, "#857c70"), (0.85, "#5a534d")], size=0.1, seed=3318)
line = 0.5 + 0.5 * sin(6.2832 * g.t * 24 + 2 * cloud)
band = ramp(line, ["#7f93ab", "#cfd8df", "#eeeeea"])
cut = 0.42 + 0.42 * hollow
in_ = (1 - g.t).smoothstep(0, 0.02)
bandy = (0.93 - g.t).smoothstep(0, 0.015)
crys = (cut - g.t + 0.06 * (t.high - 0.4)).smoothstep(0, 0.015)
deep = (cut - g.t).smoothstep(0, 0.6)
violet = ramp(0.45 * f + 0.5 * t.high + 0.15, [(0.1, "#38215c"), (0.4, "#6d469c"), (0.65, "#a182c8"), (0.95, "#ded2ea")]) * (1 - 0.45 * deep)
shell = mix(rind, "#5c4634", in_ * 0.7)
stone = mix(mix(shell, band, bandy), violet, crys) * (0.76 + 0.48 * d.tone)
material(relief=0.06, tile_size=0.3, base=surface(albedo=stone, roughness=mix(mix(0.8, 0.12, bandy), 0.08, crys) + 0.06 * d.tone, height=0.6 + 0.1 * d.height * (1 - bandy) + 0.05 * in_ - crys * (0.25 + 0.7 * deep - 0.16 * t.high)))
