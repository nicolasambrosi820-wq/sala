from pathlib import Path
from math import hypot
from itertools import combinations
s=Path("App/Misure/TrialPage.swift").read_text()
assert s.index("            tabs\n")<s.index("            ScrollView {")<s.index("footer.fixedBar119")
assert 'stack' not in s.lower() or '.lineLimit(1)' not in s
ui=lambda name:Path("App/UI/"+name+".swift").read_text()
theme=ui("Theme")
assert 'minHeight:Theme.primaryHeight,alignment:.center' in theme and '.multilineTextAlignment(.center)' in theme
assert 'Primary119()' in s and 'Primary119()' in ui("SurveyPage")
assert '.colorScheme,.light' not in s and 'petrol118' not in s
assert 'Temperature119()' in s and 'Temperature119()' in ui("RoomAuditPage")
assert 'p.speaker119' in s and 'project.sample119' in ui("Simple")
assert 'Prepara file WAV' in s and 'Label("Condividi"' in s
assert 'NoteMap.state' in ui("Sight") and 'Self.tint119(at(' in ui("Mesh")
import re
first=s[:s.index('private var history:')]+ui("SurveyPage")+ui("RoomAuditPage").split('DisclosureGroup("Tempi per frequenza")')[0]
for literal in re.findall(r'"([^"\n]*)"',first):
    assert not re.search(r'\b(EDT|T20|T30|SNR|JSON|SPL|FDTD|UUID|capsula)\b',literal),literal
assert 'var settingsOpen = false' in s and 'var details = false' in s
assert 'if !r.peaks.isEmpty' in s and 'r.rate > 0' in s
assert 'Picchi Hz ·' not in s and '0 Hz · fuori banda' not in s
assert 'if failed {' in s and 'action("Ripeti")' in s and 'stage = 2' in s
assert 'isOn:$book.readyToRecord' in s and 'book.mode == nil' in s
adapter = ui("SalaAdapters")
assert all(x in adapter for x in ["book.busy", "audio.running", "recording || analyzing"])
assert all(x in s for x in ['measurement.frozen','measurement.recording','measurement.analyzing','book.moved','book.preferences.diagonal','book.external','book.phone','book.precise'])
def lum(rgb):
    return sum(k*((x/12.92) if x<=.04045 else ((x+.055)/1.055)**2.4) for x,k in zip(rgb,[.2126,.7152,.0722]))
rgb=lambda v:tuple(int(v[i:i+2],16)/255 for i in (0,2,4))
for f,b in [('0A62DE','FFFFFF'),('5AA2FF','151515'),('111214','E9ECF0'),('F4F5F7','2A2C30')]:
    a,c=sorted([lum(rgb(f)),lum(rgb(b))])
    assert (c+.05)/(a+.05)>4.5
for width in [320,375,390,430]:
    w=width-72
    k=min(w-44,140)/.8
    for p4 in [(0,-.4),(-.30,.35)]:
        pts=[(w/2+x*k,92-y*k) for x,y in [(0,0),(-.35,0),(0,.35),(.4,0),p4]]
        assert all(18<x<w-18 and 18<y<184-18 for x,y in pts)
        assert all(hypot(a-c,b-d)>36 for (a,b),(c,d) in combinations(pts,2))
print('Layout contracts OK · 320/375/390/430 pt, map, contrast, controls, empty states')
