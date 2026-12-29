# Fitched willow basket, 40 cm across: openwork of upright willow rods bound by narrow twined bands, light shows between the sticks, laundry basket
bark = 0.35        # share of rods with dark bark
@pixel(units=16, out="height id")
def fitch(x, y):
    best, me = 0, 0
    w = x + 0.12 * noise(x, y, 4, 5, 891)
    i = floor(w)
    a = (w - i - 0.5) / (0.27 + 0.05 * rnd(i % 16, 1, 892))
    if abs(a) < 1:
        best, me = 0.3 + 0.35 * sqrt(1 - a * a), 1 + i % 16
    j = floor(y / 5.3334)
    b = y - 5.3334 * j - 2.6667
    for n in range(4):
        s = n % 2
        row = 1 if n > 1 else -1
        t = x / 2 + 0.5 * s + 0.5 * (n > 1)
        c = 0.36 * row + 0.2 * sin(6.2832 * t) * 1.0
        z = 0.5 + 0.5 * cos(6.2832 * t)
        e = (b - c) / 0.23
        if abs(e) < 1 and 0.15 + 0.5 * z + 0.32 * sqrt(1 - e * e) > best:
            best, me = 0.15 + 0.5 * z + 0.32 * sqrt(1 - e * e), 100 + n + 4 * j + 20 * floor(x / 5.3334)
    return best, me
k    = fitch()
r    = tile_random(k.id, seed=893).value
s    = tile_random(k.id, seed=894).value
d    = fine_detail(id=k.id, size=0.03, specks=0.35, pits=0.2, cracks=0.2, seed=895)
rod  = mix(mix("#a57a45", "#d6ae74", r), mix("#5a3a24", "#85603d", r), (bark - s).smoothstep(0, 0.02)) * (0.5 + 0.9 * d.tone) * (0.35 + 0.65 * k.height.smoothstep(0.1, 0.8))
gap  = (k.id == 0)
material(relief=0.03, tile_size=0.4, base=surface(albedo=mix(rod, "#4a3d31", gap), roughness=0.5 + 0.25 * d.tone, height=k.height + 0.015 * d.height, opacity=1 - gap))
