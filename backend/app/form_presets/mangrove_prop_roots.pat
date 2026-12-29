# Mangrove roots, 2 m across: arching stilt roots tangled over wet grey mud, a tide line of pale barnacles and crust on the wood

tide = 0.5         # barnacles and crust
depth = 0.5        # how deep it is, from flat to strong
@pixel(units=6, out="h id c along")
def stilts(x, y):
    best, me, cc, al = 0, 0, 0, 0
    for lay in range(4):
        sx = 1 + rnd(lay, 0, 621)
        px = x + 1.1 * noise(x, y, 5, 3.2, 622 + lay) + 0.25 * noise(x, y, 1.6, 1.1, 632 + lay)
        q = (px + y * (floor(3 * rnd(lay, 1, 623)) - 1) * (0.5 if lay < 9 else 1) * 2) * 0.6667 + 0.41 * lay
        i = floor(q)
        for m in range(3):
            k = i + m - 1
            a = (k + 40) % 4
            c = q - k - 0.25 - 0.5 * rnd(a, lay, 624)
            w = (0.1 + 0.1 * rnd(a, lay, 625)) * (1 + 0.18 * noise(x, y, 0.7, 0.7, 626))
            if abs(c) < w:
                r = sqrt(1 - (c / w) ** 2)
                z = 0.12 + 0.17 * lay + 0.12 * noise(x, y, 2.2, 2.2, 640 + lay + 5 * a) + 0.22 * r
                if z > best:
                    best, me, cc, al = z, 1 + a + 4 * lay, c / w, r
    return best, me, cc, al
s    = stilts()
r    = tile_random(s.id, seed=627).value
d    = fine_detail(id=s.id, size=0.02, specks=0.4, pits=0.3, cracks=0.4, seed=628)
fibr = fbm(freq=30, octaves=5, gain=0.7, seed=629)
crust = colonies(size=0.03, levels=3, amount=0.3 + 0.6 * tide, texture="granular", grain=0.008, seed=630)
wet  = fbm(freq=3, octaves=5, gain=0.5, seed=631)
wood = mix(mix("#6a4f3c", "#9b7a5e", 0.6 * r + 0.4 * fibr), "#7d8060", 0.3 * d.tint) * (0.5 + 0.8 * d.tone)
wood = mix(wood, mix("#b7b2a2", "#d8d3c2", d.tone), crust.mask * 0.75)
mud  = mix("#3f3a33", "#5d564b", wet) * (0.7 + 0.5 * d.tone)
on   = s.h.smoothstep(0.1, 0.16)
material(relief=0.12 * (0.5 + depth), tile_size=2.0, base=surface(albedo=mix(mud, wood, on), roughness=mix(0.2 + 0.4 * wet.smoothstep(0.4, 0.6), 0.8, on), height=max(s.h, 0.09 + 0.06 * wet) + on * (0.02 * crust.height * crust.mask + 0.015 * fibr) + 0.008 * d.height))
