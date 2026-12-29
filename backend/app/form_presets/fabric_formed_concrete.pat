# Fabric-formed concrete, 1.6 m across: concrete poured in a cloth bag and tied back, taut pillows, puckered folds around every button and a sheen of the weave
tension = 0.6      # how hard the ties pull
grime = 0.25       # stains
@pixel(units=4, out="h1 id r")
def lay(x, y):
    best, sum, who = 9, 0, 0
    for k in range(9):
        j = floor(y) + floor(k / 3) - 1
        off = 0.5 * (abs(j) % 2)
        i = floor(x - off) + k % 3 - 1
        dx, dy = x - i - off - 0.5, y - j - 0.5
        r = hypot(dx, dy)
        a = atan2(dy, dx)
        n = 0
        fold = 0.5 + 0.5 * cos(a * 11 + 6 * rnd((i + 8) % 4, (j + 8) % 4, 1) + 1.2 * sin(3 * a))
        sum = sum + exp(-r * 5.5) * (1 + 0.5 * fold * smoothstep(r, 0.04, 0.2)) 
        if r < best:
            best, who = r, 1 + (i + 8) % 4 + 4 * ((j + 8) % 4)
    return 1 - clamp(sum * 1.0, 0, 1), who, best
w    = lay()
thread = aniso_noise(scale=(260, 40), octaves=2, seed=1081) + aniso_noise(scale=(40, 260), octaves=2, seed=1082)
d    = fine_detail(size=0.03, specks=0.25, pits=0.2, seed=1083)
soft = fbm(freq=5, octaves=9, gain=0.66, seed=1084)
bulge = w.h1.smoothstep(0, 0.95)
btn  = w.r.smoothstep(0.055, 0.045)
wall = mix("#8f8c86", "#bcb8b0", 0.45 * soft + 0.55 * bulge) * (0.7 + 0.6 * d.tone) * (0.92 + 0.08 * thread)
wall = mix(wall, "#59554e", (grime * soft.smoothstep(0.45, 0.75) + 0.35 * w.r.smoothstep(0.12, 0.05)).clamp(0, 0.8))
material(relief=0.09, tile_size=1.6, base=surface(albedo=wall, roughness=0.55 + 0.25 * soft, height=(0.3 + 0.7 * tension) * bulge + 0.03 * soft + 0.01 * thread - 0.12 * btn))
