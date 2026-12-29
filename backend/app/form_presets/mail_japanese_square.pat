# Japanese square mail, 12 cm across: flat round rings in a straight grid, joined by small oval links set on edge, dark lacquered iron and brass
@helper
def torus(dx, dy, ang, tilt, big, thin):
    u, v = dx * cos(ang) + dy * sin(ang), (dy * cos(ang) - dx * sin(ang)) / cos(tilt)
    r = max(hypot(u, v), 0.0001)
    g = hypot(u / r, v / r / cos(tilt))
    d = (r - big) / g / thin
    return v * sin(tilt) + thin * sqrt(max(1 - d * d, 0)) if abs(d) < 1 else -9

brass_ = 0.6       # brightness of the brass links
@pixel(units=6, out="height id link")
def form(x, y):
    best, me, lk = 0, 0, 0
    i, j = round(x), round(y)
    z = torus(x - i, y - j, 0.0, 0.0, 0.34, 0.075) + 0.34
    if z > best:
        best, me = z, 1 + i % 6 + 6 * (j % 6)
    a, b = floor(x) + 0.5, floor(y) + 0.5
    for k in range(3):
        s = 0.045 * (k - 1)
        z = torus(x - a, y - j - s, 0.0, 1.28, 0.21, 0.045) + 0.42
        if z > best and k != 1:
            best, me, lk = z, 50 + floor(x) + 6 * (j % 6) + 36 * k, 1
        z = torus(x - i - s, y - b, 1.5708, 1.28, 0.21, 0.045) + 0.42
        if z > best and k != 1:
            best, me, lk = z, 200 + i % 6 + 6 * floor(y) + 36 * k, 1
    return max(best, 0), me, lk
m    = form()
r    = tile_random(m.id, seed=856).value
on   = m.height.threshold(0.05)
d    = fine_detail(id=m.id, size=0.02, specks=0.3, pits=0.25, seed=863)
iron = mix("#33363c", "#565b63", 0.6 * d.tone + 0.4 * r)
gold = mix("#b28a45", "#e8c987", (0.5 * r + 0.5 * d.tone) * (0.4 + brass_))
twill = waves(shape="triangle", freq=(40, 40))
material(relief=0.055, tile_size=0.12, base=surface(albedo=mix(mix("#50222a", "#7c3440", twill), mix(iron, gold, m.link), on), metallic=on * m.link, roughness=mix(0.85, mix(0.36 + 0.14 * d.tone, 0.2 + 0.12 * d.tone, m.link), on), height=max(m.height, 0.06 * twill)))
