# Fly agaric, 40 cm across: scarlet domes scattered with white warts, shoulder to shoulder in moss and birch litter
warts = 0.6        # how many warts
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="h id vein far dome")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_far = 0
    q_dome = 0
    for lay in range(2):
        s = 4411 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 0.75:
                    dx, dy = px - i - 0.5 - 0.6 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.6 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.42 + 0.34 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        rr = q * (1 + 0.03 * sin(3 * th + 6 * rnd(a, b, s + 6)))
                        e = 0.97 - rr
                        zz = 0.62 * sqrt(max(1 - rr * rr, 0)) * (0.6 + 0.6 * rnd(a, b, s + 8))
                        w = smoothstep(abs(sin(th * 38)), 0.4, 0.0) * smoothstep(rr, 0.82, 0.95) * 0.6
                        if e > 0:
                            z = 0.1 + 0.2 * lay + 0.7 * 0.2 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
                                q_far = rr
                                q_dome = sqrt(max(1 - rr * rr, 0))
    return best, me, ve, q_far, q_dome
wt   = scatter(count=700, shape="pebble", size=0.017, scale=(0.25, 1), evenness=0.35, rough=0.8, seed=4425)
sel  = wt.height.smoothstep(0.02, 0.08) * (warts + 0.1 - tile_random(wt.id, seed=4426).value).smoothstep(-0.01, 0.01)
mo   = plants(habit="grass", count=4500, size=0.02, leaf=0.0022, fullness=0.6, upright=0.5, dead=0.15, seed=4427)
mc   = mix("#4a6a26", "#8aa548", tile_random(mo.id, seed=4428).value) * (0.5 + 0.6 * mo.tip)
f    = foliage()
r    = tile_random(f.id, seed=4431).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=4433)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=4434)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix("#a81a12", "#d63a1c", 0.6 * r + 0.4 * f.dome), "#e0782a", f.far.smoothstep(0.8, 1.0) * 0.6)
col  = mix(col, "#7a1410", f.vein * 0.5) * (0.45 + 0.6 * f.h.smoothstep(0.1, 0.95)) * (0.72 + 0.5 * d.tone)
wart = sel * on
col  = mix(col, mix("#d9cfb4", "#efe9da", d.tone), wart)
base = surface(albedo=mix(mix("#2a2a16", mc, mo.leaf), col, on), roughness=mix(0.92, 0.24 + 0.16 * d.tone, on), height=mix(0.05 * g + 0.1 * mo.height, f.h + 0.02 * d.height + 0.07 * wt.height * wart, on))
material(relief=0.15 * (0.5 + depth), tile_size=0.4, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
