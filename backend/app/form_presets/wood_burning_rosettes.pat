# Wood burning, 30 cm across: scorched line pattern on lime wood, rosettes with shaded petals and dotted rows, brown halos round every burnt stroke
heat = 0.5         # darkness of the burn
@pixel(units=2, out="ln sh")
def burn(x, y):
    d, sh = 9, 0
    for k in range(2):
        o = 0.5 * k
        i, j = floor(x + o), floor(y + o)
        px, py = x + o - i - 0.5, y + o - j - 0.5
        r, a = hypot(px, py), atan2(py, px)
        if k == 0:
            d = min(d, min(abs(r - 0.4), abs(r - 0.365)))
            n = 12
            f = (a / 6.2832 * n - round(a / 6.2832 * n)) * 6.2832 / n
            u, v = r * cos(f), abs(r * sin(f))
            t = (u - 0.1) / 0.255
            if t > 0 and t < 1:
                w = 0.062 * sin(3.1416 * t ** 1.4) ** 0.8
                d = min(d, abs(v - w))
                sh = max(sh, (v < w) * smoothstep(t, 0.6, 0.0) * 0.8)
                d = min(d, max(v, abs(t - 0.45) * 0.255 - 0.06))
            d = min(d, min(abs(r - 0.1), abs(r - 0.045)))
            f = (a / 6.2832 * 36 - round(a / 6.2832 * 36)) * 6.2832 / 36 * r
            d = min(d, hypot(f, r - 0.383) - 0.004)
        else:
            q = hypot(px, py)
            n = 8
            f = (a / 6.2832 * n - round(a / 6.2832 * n)) * 6.2832 / n
            u, v = r * cos(f), abs(r * sin(f))
            t = u / 0.24
            if t < 1:
                w = 0.045 * sin(3.1416 * clamp(t, 0, 1))
                d = min(d, abs(v - w))
                sh = max(sh, (v < w) * smoothstep(t, 0.3, 0.9) * 0.7)
            f = (a / 6.2832 * n + 0.5 - round(a / 6.2832 * n + 0.5)) * 6.2832 / n
            d = min(d, hypot(r * cos(f) - 0.2, r * sin(f)) - 0.012)
    d += 0.0016 * noise(x, y, 0.03, 0.03, 2261)
    return d, sh
b    = burn()
w    = wood_grain(ring_scale=5, fiber_scale=160, knots=0, checks=0.05, splinters=0.15, seed=2262)
fine = fbm(freq=60, octaves=4, gain=0.8, seed=2263)
ln   = (0.0075 - b.ln).smoothstep(0, 0.004)
halo = (0.03 - b.ln).smoothstep(0, 0.026)
st   = waves(shape="triangle", freq=(50, 50)) * 0.3
sh   = (b.sh * (0.6 + 0.6 * fine + st)).clamp()
wood = ramp(w.grain, [(0, "#c49a68"), (0.5, "#dcb988"), (1, "#ecd2a8")])
wood = mix(wood, "#8a5630", ((0.45 * halo + 0.65 * sh) * (0.5 + heat)).clamp())
material(relief=.0035, tile_size=0.3, base=surface(albedo=mix(wood, "#33211a", ln * (0.6 + 0.4 * heat) * (0.8 + 0.3 * fine)), roughness=0.56 + 0.12 * fine + 0.15 * ln, height=0.7 + 0.12 * w.height - 0.4 * ln - 0.06 * sh))
