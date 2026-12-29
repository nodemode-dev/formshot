# Dragon-scale mail, 12 cm across: large bronze rings with small steel ones caught inside, overlapped in rows like scales on a back
@helper
def torus(dx, dy, ang, tilt, big, thin):
    u, v = dx * cos(ang) + dy * sin(ang), (dy * cos(ang) - dx * sin(ang)) / cos(tilt)
    r = max(hypot(u, v), 0.0001)
    g = hypot(u / r, v / r / cos(tilt))
    d = (r - big) / g / thin
    return v * sin(tilt) + thin * sqrt(max(1 - d * d, 0)) if abs(d) < 1 else -9

age = 0.4          # brown on the bronze
@pixel(units=6, out="height id small")
def form(x, y):
    best, me, sm = 0, 0, 0
    q = 0.5
    for k in range(5):
        j = floor(y / q) + k - 2
        o = 0.5 * (abs(j) % 2)
        for n in range(3):
            i = floor(x - o) + n - 1
            c = (i + 6) % 6 + 6 * ((j + 12) % 12)
            dx, dy = x - i - o - 0.5, y - (j + 0.5) * q
            z = torus(dx, dy, 0.0, 0.62, 0.47, 0.085) + 0.5
            if z > best:
                best, me, sm = z, 1 + c, 0
            z = torus(dx, dy - 0.03, 0.0, 0.62, 0.29, 0.07) + 0.52
            if z > best:
                best, me, sm = z, 100 + c, 1
    return max(best, 0), me, sm
m    = form()
r    = tile_random(m.id, seed=377).value
on   = m.height.threshold(0.05)
fine = fbm(freq=90, octaves=3, gain=0.85, seed=384)
soft = fbm(freq=6, octaves=8, gain=0.68, seed=391)
old  = (soft + 0.3 * r - 0.75 + 0.5 * age).smoothstep(0, 0.35)
bro  = mix(mix("#c08a54", "#e8bd88", 0.5 * r + 0.5 * fine), "#8d6546", old)
ste  = mix("#abaeb1", "#e2e3e4", 0.5 * r + 0.5 * fine)
material(relief=0.13, tile_size=0.12, base=surface(albedo=mix("#241f1c", mix(bro, ste, m.small), on), metallic=on, roughness=mix(0.8, 0.18 + 0.1 * fine + 0.2 * old * (1 - m.small), on), height=m.height))
