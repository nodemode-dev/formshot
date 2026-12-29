# Citrine crystals, 15 cm across: long clear honey-yellow quartz prisms with pointed ends, thrown across each other in a dense cluster

smoke = 0.35       # smoky roots
@pixel(units=7, out="high id face along")
def rod(x, y):
    best, who, fc, al = 0, 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 14) % 7, (j + 14) % 7
            me = 1 + u + 7 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 3284) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 3285) - 0.5)
            an = 6.2832 * rnd(u, v, 3286)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            l, w = 0.62 + 0.38 * rnd(u, v, 3281), 0.14 + 0.2 * rnd(u, v, 3282) ** 1.4
            s = qy / w
            sd = abs(s)
            prism = min(1.0, 1.75 - 1.5 * sd)
            tip = (l - qx) / (1.6 * w) - 0.45 * sd
            base_ = (qx + l) * 5
            z = min(min(prism, tip), base_)
            if sd < 1 and z > 0:
                lift = rnd(u, v, 3283)
                h = 0.55 * lift + w * 1.9 * z + 0.22 * (qx / l) * (lift - 0.2)
                if h > best:
                    best, who, al = h, me, qx / l
                    fc = 4 if tip < prism else (2 if sd < 0.5 else (1 if s > 0 else 3))
                    if fc == 4 and s > 0:
                        fc = 5
    return best, who, fc, al
r = rod()
own = tile_random(r.id, seed=3288).value
@pixel(units=7, out="v")
def facet(x, y, who, fc):
    return rnd(who, fc, 3289)
f = facet(r.id, r.face)
d = fine_detail(size=0.03, specks=0.15, pits=0.02, seed=3290)
flaw = fbm(freq=8, octaves=7, gain=0.62, mode="ridged", seed=3291).smoothstep(0.7, 1)
stripe = fbm(freq=40, octaves=4, seed=3292)
tone = 0.45 * f + 0.35 * own + 0.25 * r.high + 0.1 * (stripe - 0.5)
stone = ramp(tone, [(0.1, "#8f5a14"), (0.32, "#c98a22"), (0.52, "#e6b548"), (0.75, "#f0dc98"), (0.95, "#f0ead0")])
stone = mix(stone, "#4f3a26", smoke * (0.1 - r.along).smoothstep(0, 1) * 1.3)
base_ = worley(scale=24, seed=3293)
stone = mix(mix(stone, "#f0ebd8", 0.4 * flaw), mix("#5a4020", "#c9954a", (1 - base_.f1 * 1.3).clamp()), (r.id == 0) * 1.0) * (0.86 + 0.28 * d.tone)
material(relief=0.1, tile_size=0.15, base=surface(albedo=stone, roughness=0.06 + 0.06 * stripe, height=0.1 + max(0.8 * r.high, 0.22 * (1 - base_.f1)) + 0.01 * d.height))
