# Six-in-one ring mail, 10 cm across: dense European mail, bright rings leaning in tight rows, each caught by six others, hardly a gap
@helper
def torus(dx, dy, ang, tilt, big, thin):
    u, v = dx * cos(ang) + dy * sin(ang), (dy * cos(ang) - dx * sin(ang)) / cos(tilt)
    r = max(hypot(u, v), 0.0001)
    g = hypot(u / r, v / r / cos(tilt))
    d = (r - big) / g / thin
    return v * sin(tilt) + thin * sqrt(max(1 - d * d, 0)) if abs(d) < 1 else -9

rust = 0.2         # rust in the depths
@pixel(units=6, out="height id")
def form(x, y):
    best, me = 0, 0
    q = 0.375
    for k in range(5):
        j = floor(y / q) + k - 2
        s = 1 - 2 * (abs(j) % 2)
        o = 0.5 * (abs(floor(j / 1)) % 2) 
        for n in range(3):
            i = floor(x - o) + n - 1
            z = torus(x - i - o - 0.5, y - (j + 0.5) * q, 0.0, 0.62 * s, 0.43, 0.085) + 0.5
            if z > best:
                best, me = z, 1 + (i + 6) % 6 + 6 * ((j + 16) % 16)
    return max(best, 0), me
m    = form()
r    = tile_random(m.id, seed=107).value
on   = m.height.threshold(0.05)
d    = fine_detail(id=m.id, size=0.02, specks=0.3, pits=0.25, seed=114)
soft = fbm(freq=7, octaves=8, gain=0.7, seed=121)
red  = (soft - 0.35 * m.height - 0.45 + 0.4 * rust).smoothstep(0, 0.05).threshold(0.5) * on
material(relief=0.085, tile_size=0.1, base=surface(albedo=mix("#25272a", mix(mix("#a9adb0", "#dadcdd", 0.5 * r + 0.5 * d.tone), "#7a4c32", red), on), metallic=on * (1 - red), roughness=mix(0.8, 0.2 + 0.12 * d.tone + 0.5 * red, on), height=m.height))
