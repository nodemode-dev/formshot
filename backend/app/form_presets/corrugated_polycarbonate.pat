# Corrugated polycarbonate, 1.2 m across: milky translucent wave sheets of a lean-to, screw caps on the crests, green algae in the valleys, sun-yellowed
algae = 0.4        # green in the valleys
yellow = 0.35      # sun-yellowed
@pixel(units=8, out="h1 id cap")
def lay(x, y):
    lap = y / 8
    c = 0.5 + 0.5 * cos(6.2831853 * x)
    sheet = floor((x + 0.5) / 4) % 2
    edge = (x + 0.5) % 4
    up = 0.06 * smoothstep(edge, 0.03, 0.0)
    i = round(x / 2) * 2
    px, py = x - i, (y + 2) % 4 - 2
    r = hypot(px, py)
    cap = sqrt(max(1 - (r / 0.17) ** 2, 0))
    ring = smoothstep(r, 0.30, 0.24)
    return c + up + 0.16 * (y / 8) * 0 + 0.10 * ring + 0.22 * cap, 1 + sheet, cap + 0.4 * ring
w    = lay()
soft = fbm(freq=4, octaves=9, gain=0.67, seed=1611)
run  = warp(aniso_noise(scale=(40, 3), octaves=5, gain=0.65, seed=1612), amount=0.012, freq=6, seed=1613)
d    = fine_detail(size=0.02, specks=0.25, pits=0.1, seed=1614)
low  = w.h1.smoothstep(0.55, 0.05)
deep = tiles(count=(1, 2), gap=0, bevel=0).uv.y
bat  = (0.07 - abs(deep - 0.5)).smoothstep(0, 0.012)
wall = ramp((0.65 * w.h1 + 0.35 * soft).clamp(), ["#8fa9ab", "#b8cccb", "#dce5e0"])
wall = mix(wall, "#d6cb96", 0.6 * yellow * (0.5 + soft))
wall = wall * (1 - 0.28 * bat) * (0.85 + 0.3 * d.tone)
grow = (low * (0.4 + run) - 1.0 + 0.9 * algae).smoothstep(0, 0.35)
wall = mix(wall, "#66773f", 0.8 * grow)
scr  = scratches(count=120, length=(0.02, 0.1), width=0.0012, seed=1616)
wall = mix(wall, "#e8ece8", 0.3 * scr)
wall = mix(wall, "#4e5450", w.cap.smoothstep(0.42, 0.6))
material(relief=0.022, tile_size=1.2, base=surface(albedo=wall, roughness=0.16 + 0.35 * grow + 0.15 * scr + 0.1 * soft, height=w.h1 + 0.01 * soft))
