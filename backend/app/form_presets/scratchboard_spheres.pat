# Scratchboard, 30 cm across: white lines scratched out of black ink, curving round balls of light, fine flicks fading into the dark
@pixel(units=4, out="height id sk lt")
def ball(x, y):
    best, me, o_sk, o_lt = 0, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 4, j % 4
            for k in range(2):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 1891 + q)), y - j - (0 + 1 * rnd(a0, b0, 1892 + q))
                an = 6.2832 * rnd(a0, b0, 1893 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 1894 + q)
                sz = 0.4 + 0.26 * lf
                rr = hypot(px, py) / sz
                e = 1 - rr
                z_ = sqrt(max(1 - rr * rr, 0))
                hh = 0.2 + 0.4 * rnd(a0, b0, 1894 + q) + 0.4 * sz * z_
                lt = max(0, -0.55 * px / sz - 0.6 * py / sz + 0.58 * z_)
                la = asin(clamp(v / sz, -1, 1)) * 9 * sz / 0.5
                lo = atan2(u, z_ * sz) * 7
                wd = 0.03 + 0.42 * lt
                g = abs(la - floor(la) - 0.5)
                sk = smoothstep(g, wd, wd - 0.09) * smoothstep(lt, 0.06, 0.16)
                g2 = abs(lo - floor(lo) - 0.5)
                sk = max(sk, smoothstep(g2, wd * 0.8 - 0.1, wd * 0.8 - 0.2) * smoothstep(lt, 0.4, 0.55))
                if e > 0 and hh > best:
                    best, me, o_sk, o_lt = hh, 1 + a0 + 4 * b0 + 16 * k, sk, lt
    return best, me, o_sk, o_lt
fine_ = 0.5        # strokes in the background
s    = ball()
z    = fbm(freq=3, octaves=3, seed=1895)
fl   = scratches(count=int(300 + 2600 * fine_), length=(0.015, 0.06), width=0.0014, angle=35, angle_spread=14, taper=1, seed=1896) * z.smoothstep(0.42, 0.62)
on   = s.height.smoothstep(0.02, 0.05)
nick = (fbm(freq=60, octaves=3, gain=0.8, seed=1897) - 0.3).smoothstep(0, 0.1)
w    = mix(fl.smoothstep(0.15, 0.4) * 0.8, s.sk, on) * nick
soft = fbm(freq=5, octaves=6, seed=1898)
material(relief=0.0015, tile_size=0.3, base=surface(albedo=mix(mix("#212124", "#2e2e31", soft), "#efeae0", w), roughness=0.45 + 0.35 * w + 0.12 * soft, height=0.7 - 0.4 * w + 0.05 * soft))
