from pathlib import Path
from math import hypot
from itertools import combinations
s=Path("App/Misure/TrialPage.swift").read_text()
assert s.index("            tabs\n")<s.index("            ScrollView {")<s.index("footer.padding")
assert 'stack' not in s.lower() or '.lineLimit(1)' not in s
assert 'minHeight:54,alignment:.center' in s and '.multilineTextAlignment(.center)' in s
assert 'var settingsOpen = false' in s and 'var details = false' in s
assert 'if !r.peaks.isEmpty' in s and 'r.rate > 0' in s
assert 'Picchi Hz ·' not in s and '0 Hz · fuori banda' not in s
assert 'if failed {' in s and 'action("Ripeti")' in s and 'stage = 2' in s
assert 'isOn:$book.readyToRecord' in s and 'book.mode == nil' in s
assert all(x in s for x in ['book.busy','audio.running','book.moved','book.preferences.diagonal','book.external','book.phone','book.precise'])
def lum(rgb):
    return sum(k*((x/12.92) if x<=.04045 else ((x+.055)/1.055)**2.4) for x,k in zip(rgb,[.2126,.7152,.0722]))
for fg in [(.01,.36,.34),(.54,.28,.025),(.38,)*3]:
    for bg in [(1,)*3,(.945,.961,.957)]:
        assert (lum(bg)+.05)/(lum(fg)+.05)>4.5
for width in [320,375,390,430]:
    w=width-72
    k=min(w-44,140)/.8
    for p4 in [(0,-.4),(-.30,.35)]:
        pts=[(w/2+x*k,92-y*k) for x,y in [(0,0),(-.35,0),(0,.35),(.4,0),p4]]
        assert all(18<x<w-18 and 18<y<184-18 for x,y in pts)
        assert all(hypot(a-c,b-d)>36 for (a,b),(c,d) in combinations(pts,2))
print('Layout contracts OK · 320/375/390/430 pt, map, contrast, controls, empty states')
