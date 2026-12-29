# Flow-banded rhyolite, 30 cm across: thin cream, rose and wine lines of stiff lava, crumpled and rolled over on themselves

crumple = 0.55     # how crumpled the flow is
@pixel(units=8, out="t")
def lava(x, y, k):
    a = 6.2832 / 8
    y1 = y + 1.6 * k * sin(a * (x * 2 + 1.3 * sin(a * y * 2))) * (0.5 + 0.5 * noise(x, y, 4, 4, 781))
    x1 = x + 1.2 * k * sin(a * 3 * y1 + 1)
    y2 = y1 + 0.55 * k * sin(a * 7 * x1 + 2 * noise(x, y, 3, 3, 782)) * smoothstep(noise(x, y, 3, 3, 783), -0.3, 0.3)
    return y2 + 0.05 * fbm(x, y, 0.5, 0.5, 784, 3)
@pixel(units=8, out="b1 b2")
def lines(x, y, t):
    return noise(1, t, 8, 0.14, 785), noise(x, t, 8, 0.045, 786)
l = lines(lava(k=crumple))
ball = scatter(count=150, size=0.012, scale=(0.2, 1), profile="flat", value=(0.5, 1), seed=787)
d = fine_detail(size=0.015, specks=0.45, pits=0.1, seed=788)
stone = ramp(0.5 + 0.38 * l.b1 + 0.22 * l.b2, [(0.1, "#6b2f35"), (0.3, "#a45c58"), (0.47, "#d3a390"), (0.62, "#ead7c2"), (0.8, "#c08b86"), (0.95, "#8b5a60")])
stone = mix(stone, "#e9ddd0", 0.8 * (ball > 0.3)) * (0.66 + 0.68 * d.tone)
material(relief=0.0012, tile_size=0.3, base=surface(albedo=stone, roughness=0.3 + 0.15 * d.tone, height=0.5 + 0.1 * d.height + 0.05 * l.b1))
