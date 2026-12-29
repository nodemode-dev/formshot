# Parachute nylon, 1.5 m across: thin crackling panels in cream and orange that meet in taped seams, billowing with soft puckers
air = 0.6          # how much the cloth billows
@pixel(units=8, out="k seam u v")
def panel(x, y):
    p, q = x / 4, y / 4
    n = floor(p)
    a = p - n - 0.5
    s = q + abs(a) * 1.0
    m = floor(s * 2)
    b = s * 2 - m
    e = min(0.5 - abs(a), min(b, 1 - b) * 0.4)
    return (m + n) % 2, smoothstep(e, 0.035, 0.028), a, b
p    = panel()
puck = aniso_noise(scale=(3, 34), octaves=4, gain=0.55, seed=266)
puff = warp(fbm(freq=3, octaves=3, gain=0.5, mode="billow", seed=703), amount=0.06, freq=3, octaves=2, seed=759)
f    = folded(count=(5, 5), fold=0.0, rumple=0.7, crumple=0.55, stiff=0.55, seed=437)
grid_ = max(waves(shape="sine", freq=(64, 0)).smoothstep(0.88, 0.99), waves(shape="sine", freq=(0, 64)).smoothstep(0.88, 0.99))
fine = fbm(freq=128, octaves=3, gain=0.9, seed=397)
col  = mix(mix("#d9d2bd", "#efe9d8", fine), mix("#c95a20", "#e67a35", fine), p.k)
col  = mix(col * (0.88 + 0.16 * f.height), "#f0ece0", 0.12 * grid_ + 0.15 * f.crease)
col  = mix(col, mix("#b9b09a", "#d4ccb6", fine), p.seam)
bulge = (1 - abs(p.u) * 2) * (1 - abs(p.v - 0.5) * 2)
material(relief=0.045, tile_size=1.5, base=surface(albedo=col, roughness=0.34 + 0.14 * fine + 0.2 * p.seam, height=0.45 * f.height + air * (0.35 * bulge + 0.18 * puff) + 0.1 * puck * (1 - bulge) + 0.02 * p.seam))
