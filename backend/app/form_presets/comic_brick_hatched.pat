# Comic brick wall, 1.6 m across: hand-inked bricks with wobbling outlines, parallel hatching in the shade, flat red with misprinted colour
shift = 0.4        # misregistration of the colour
@pixel(units=20, out="line_ hat fill")
def comic(x, y):
    yy = y / 2 + 0.03 * noise(x, y, 2, 2, 551)
    j = floor(yy)
    jj = j % 10
    xx = x / 4 + 0.5 * (jj % 2) + 0.02 * noise(x, y, 2, 2, 552)
    i = floor(xx)
    ii = i % 5
    a, b = (xx - i) * 4, (yy - j) * 2
    d = min(min(a, 4 - a), min(b, 2 - b)) - 0.16
    ln = smoothstep(abs(d), 0.1 + 0.05 * noise(x, y, 0.8, 0.8, 553), 0.03)
    k = rnd(ii, jj, 554)
    lim = 4 - a + (2 - b) * 0.8 - 0.7 - 1.2 * k + 0.25 * noise(x, y, 0.3, 0.3, 555)
    g = (a + b) * 2.6
    ht = smoothstep(abs(g - floor(g) - 0.5), 0.2, 0.1) * smoothstep(lim, 0.4, 0.2) * smoothstep(d, 0.04, 0.09)
    cr = 0
    if k > 0.72:
        z = 1.4 + 0.5 * (rnd(ii, jj, 556) - 0.5) + 0.28 * noise(x, y, 0.5, 0.5, 557)
        cr = smoothstep(abs(a - z - 0.3 * b), 0.06, 0.02) * (d > 0) * (b < 1.3)
    fl = smoothstep(d, -0.03, 0.03) * (0.4 + 0.6 * floor(3 * rnd(ii, jj, 558)) / 2)
    return max(ln, max(ht, cr)), ht, fl
s    = comic()
f    = s.fill.offset(shift=(0.012 * shift, 0.008 * shift))
fine = fbm(freq=90, octaves=3, gain=0.8, seed=559)
dot_ = tiles(count=(64, 64), row_offset=0.5, gap=0.004, corner=0.006, bevel=0.001, seed=560).height
col  = mix("#eadfc6", mix("#e08a5c", "#c8452f", f), f.smoothstep(0.1, 0.3))
col  = mix(col, "#b23a2c", dot_ * (f - 0.6).smoothstep(0, 0.1) * 0.35)
material(relief=0.008, tile_size=1.6, base=surface(albedo=mix(col, "#22222a", s.line_ * 0.95) * (0.9 + 0.2 * fine), roughness=0.75 + 0.1 * fine, height=0.5 + 0.35 * s.fill.smoothstep(0, 0.4) - 0.2 * s.line_ + 0.06 * fine))
