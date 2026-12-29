# Wattle hurdle, 1.2 m across: rough hazel rods with bark, knots and pale cut ends woven round upright poles, medieval garden fence
weathered = 0.5    # silver grey from rain
@pixel(units=24, out="height id along pole cut_")
def hurdle(x, y):
    best, me, al, po, cu = 0, 0, 0, 0, 0
    i = floor(x / 6)
    a = (x - 6 * i - 3 + 0.25 * noise(x, y, 6, 9, 951)) / 0.85
    if abs(a) < 1:
        best, me, al, po = 0.25 + 0.42 * sqrt(1 - a * a), 1 + i, y, 1
    for n in range(4):
        j = floor(y) + n - 1
        v = j % 24
        c = j + 0.5 + 0.35 * noise(x, y * 0 + v, 9, 5, 952 + v) + 0.25 * (rnd(v, 1, 953) - 0.5)
        thick = 0.45 + 0.22 * rnd(v, 2, 954) + 0.06 * noise(x, y, 2.5, 2.5, 955)
        d = (y - c) / thick
        if abs(d) < 1:
            ph = cos(3.14159 * ((x - 3) / 6 + v))
            st = 24 * rnd(v, 3, 956)
            gone = abs((x - st + 36) % 24 - 12)
            z = 0.42 + 0.36 * ph + 0.32 * sqrt(1 - d * d) + 0.05 * rnd(v, 4, 957)
            if gone > 0.3 and z > best:
                best, me, al, po, cu = z, 10 + v + 30 * ((x - st + 24) % 24 > 12), x, 0, smoothstep(gone, 0.75, 0.6)
    return best, me, al, po, cu
k    = hurdle()
r    = tile_random(k.id, seed=958).value
d    = fine_detail(id=k.id, size=0.03, specks=0.35, pits=0.2, cracks=0.2, seed=960)
mark = fbm(freq=40, octaves=6, gain=0.8, seed=961)
bark = ramp((0.5 * r + 0.55 * mark).clamp(), [(0, "#4a3827"), (0.4, "#6f553b"), (0.7, "#8b7355"), (1, "#a8967a")]) * (0.5 + 0.9 * d.tone)
grey = "#928c80" * (0.5 + 0.9 * d.tone)
gap  = (0.22 - k.height).smoothstep(0, 0.1)
rod  = mix(mix(bark, grey, weathered * mark.smoothstep(0.35, 0.65)), "#c9a878", k.cut_) * (0.35 + 0.65 * k.height.smoothstep(0.1, 0.9))
material(relief=0.07, tile_size=1.2, base=surface(albedo=mix(rod, "#211b15", gap), roughness=0.82 + 0.12 * d.tone, height=k.height + 0.03 * d.height + 0.02 * mark))
