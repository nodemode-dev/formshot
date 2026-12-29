# Trilobite slab, 30 cm across: trilobites large and small resting on a brown sea floor slab: half-moon heads, ribbed bodies, three lobes

crowd = 0.75       # how many animals
@pixel(units=4, out="high id tone")
def bug(x, y):
    best, who, tn, top = 0, 0, 0, -1
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 8) % 4, (j + 8) % 4
            if rnd(u, v, 1025) < 0.85:
                me = 1 + u + 4 * v
                px, py = x - i - 0.5 - 0.8 * (rnd(u, v, 1022) - 0.5), y - j - 0.5 - 0.8 * (rnd(u, v, 1023) - 0.5)
                an = 6.2832 * rnd(u, v, 1024)
                qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                l = 0.24 + 0.26 * rnd(u, v, 1021)
                w = 0.62 * l
                s = qx / l
                side = abs(qy) / w
                pr = l
                if abs(s) < 1.02 and pr > top:
                    if s < -0.38:
                        r = hypot((s + 0.38) / 0.62, side)
                        if r < 1:
                            gl = 1 - hypot((s + 0.5) / 0.4, qy / (0.42 * w))
                            eye = 1 - hypot((s + 0.58) / 0.12, (side - 0.52) / 0.13)
                            best = 0.3 + 0.35 * sqrt(1 - r * r) + 0.3 * max(gl, 0) ** 0.5 + 0.35 * max(eye, 0) ** 0.5
                            who, tn, top = me, 0.6, pr
                    else:
                        lim = 1.0 if s < 0.4 else sqrt(max(1 - ((s - 0.4) / 0.6) ** 2, 0))
                        if side < lim * 0.97:
                            q = (s + 0.28 * side * side) * 13
                            seg = abs(sin(q * 3.1416 * 0.75))
                            ax = 1 - side / 0.36
                            best = 0.28 + 0.3 * sqrt(max(1 - (side / max(lim, 0.01)) ** 2, 0)) + 0.22 * max(ax, 0) ** 0.5
                            best -= 0.17 * (1 - smoothstep(seg, 0, 0.55)) + 0.08 * smoothstep(abs(side - 0.37), 0.05, 0)
                            who, tn, top = me, seg, pr
    return best, who, tn
b = bug()
on = (b.id > 0) * (crowd + 0.1 > tile_random(b.id, seed=1027).value)
own = tile_random(b.id, seed=1028).value
grain_ = fbm(freq=7, octaves=8, gain=0.65, seed=1029)
d = fine_detail(size=0.02, specks=0.5, pits=0.2, seed=1030)
mud = palette(colors=[(0, "#96866c"), (0.5, "#a8987c"), (0.85, "#84745c")], size=0.15, seed=1031)
shell = mix("#4a3a2d", "#6d543c", own) * (0.6 + 0.6 * b.tone)
stone = mix(mud, shell, on) * (0.62 + 0.76 * d.tone)
material(relief=0.04, tile_size=0.3, base=surface(albedo=stone, roughness=0.75 + 0.15 * d.tone - 0.35 * on, height=0.25 + 0.14 * grain_ + 0.07 * d.height + 0.8 * on * b.high))
