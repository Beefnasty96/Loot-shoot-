"""Traces the M9's lower frame from the side photo into point lists (4x photo pixels)."""
import cv2, numpy as np, sys
im = cv2.imread(sys.argv[1])
big = cv2.resize(im, (1320, 884), interpolation=cv2.INTER_CUBIC)
g = cv2.cvtColor(big, cv2.COLOR_BGR2GRAY)
sil = (g < 185).astype(np.uint8)
sil = cv2.morphologyEx(sil, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
# fill the little light specks (screw heads, lanyard hole stays: it's outside the regions we keep)
white = (1 - sil).astype(np.uint8)
op = np.zeros_like(sil)
for seed in [(620, 380), (800, 380), (700, 455)]:
    ff = white.copy(); mask = np.zeros((ff.shape[0] + 2, ff.shape[1] + 2), np.uint8)
    cv2.floodFill(ff, mask, seed, 2)
    op |= (ff == 2).astype(np.uint8)
opening = cv2.morphologyEx(op, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (61, 61)))
trig = opening & sil
# fill interior specks of the silhouette (everything not reachable from the border and not the opening)
ff = white.copy(); mask = np.zeros((ff.shape[0] + 2, ff.shape[1] + 2), np.uint8)
cv2.floodFill(ff, mask, (2, 2), 2)
solid = ((ff != 2) & (opening == 0)).astype(np.uint8)
H, W = solid.shape
yy, xx = np.mgrid[0:H, 0:W]
lower = solid & (yy > 262) & (yy < 792)
grip = lower & (xx >= 872)
ring = cv2.dilate(opening, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (64, 64))) & ~opening.astype(bool)
guard = lower & ring.astype(bool) & ~grip & (yy > 300)
frame = lower & ~guard & ~grip & (xx >= 182)
src = solid & (xx >= 880 + (yy - 250) * 0.1925) & (yy >= 246) & (yy <= 784) & ~((xx > 1165) & (yy < 345))
panel = cv2.erode(src.astype(np.uint8), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (25, 25)))


def poly(m, eps=2.5, inner=False):
    cs, hier = cv2.findContours(m.astype(np.uint8), cv2.RETR_CCOMP if inner else cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    c = max(cs, key=cv2.contourArea)
    a = cv2.approxPolyDP(c, eps, True)[:, 0, :]
    return [(int(x), int(y)) for x, y in a]


out = {"GRIP": poly(grip), "GUARD": poly(guard | opening.astype(bool)), "OPENING": poly(opening), "FRAME_LOW": poly(frame),
       "TRIGGER": poly(trig, 1.5), "PANEL": poly(panel)}
with open(sys.argv[2], "w") as fh:
    fh.write('"""Outlines traced from the reference photo of the M9\'s left side (tools: OpenCV contours\n'
             'of the photo\'s dark silhouette, 4x pixels; see m9_build.P for the scale). Generated."""\n')
    for k, v in out.items():
        fh.write("%s = %r\n" % (k, v))
img = np.full((H, W, 3), 255, np.uint8)
for k, col in (("FRAME_LOW", (120, 160, 120)), ("GUARD", (200, 120, 120)), ("GRIP", (120, 120, 200)), ("PANEL", (60, 60, 60)), ("OPENING", (255, 255, 255)), ("TRIGGER", (0, 0, 255))):
    cv2.fillPoly(img, [np.array(out[k], np.int32)], col)
cv2.imwrite("/tmp/trace/vis.png", img)
print({k: len(v) for k, v in out.items()})
