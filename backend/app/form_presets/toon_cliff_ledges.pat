# Toon cliff, 3 m across: blocky shelves of rock stepping in and out, sandstone tops in light, blue shade below, vertical breaks
rugged = 0.6       # depth of the vertical breaks
@pixel(units=12, out="height id top low brk")
def cliff(x, y):
    yy = y + 0.35 * noise(x, y, 5, 5, 521)
    j = floor(yy / 1.5)
    jj = j % 8
    f = yy / 1.5 - j
    w = 2.0 + floor(3 * rnd(jj, 1, 522)) * 1.0
    w = 12 / round(12 / w)
    xx = x + 12 * rnd(jj, 2, 523) + 0.25 * noise(x, y, 1.5, 0.7, 524)
    i = floor(xx / w)
    ii = i % round(12 / w)
    g = xx - i * w
    sl = 0.6 * (rnd(ii, jj, 525) - 0.5)
    e = min(g, w - g)
    out = 0.3 + 0.5 * rnd(ii, jj, 526)
    fc = sl * (g / w - 0.5)
    cut = smoothstep(e, 0.12, 0.0) * rugged
    hh = out + fc + 0.18 * f - 0.4 * cut - 0.35 * smoothstep(f, 0.92, 1.0)
    return hh, 1 + ii + 20 * jj, smoothstep(f, 0.2, 0.13), smoothstep(f, 0.8, 0.88), cut
s    = cliff()
r    = tile_random(s.id, seed=527).value
brush = warp(fbm(freq=8, octaves=3, gain=0.45, seed=528), amount=0.04, freq=6, seed=529)
stro = warp(aniso_noise(scale=(26, 5), octaves=2, seed=530), amount=0.03, freq=5, seed=531)
col  = ramp(r, [(0, "#c48e62"), (0.3, "#b57e5a"), (0.6, "#d0a070"), (0.85, "#a87258")], interpolation="constant")
col  = mix(col * 0.84, col * 1.1, stro.smoothstep(0.5, 0.55))
col  = mix(col, "#f0d3a0", s.top * brush.smoothstep(0.36, 0.44) * 0.85)
col  = mix(mix(col, "#6d5f80", s.low * 0.75), "#54496a", s.brk * 0.7)
material(relief=0.09, tile_size=3.0, base=surface(albedo=col, roughness=0.88, height=s.height + 0.05 * stro))
