from pathlib import Path
import re

ui = Path("App/UI")
def source(name):
    return (ui / (name + ".swift")).read_text()

app, menu, rooms, dock, store = map(source, ["SalaApp", "ExploreB", "RoomLibraryB", "HomeDockB", "Store"])
groups = re.findall(r'SectionB\(title: String\(localized: "([^"]+)"', menu)
assert groups == ["Ascolta", "Visita", "Migliora", "Costruisci"]
tools = dict(re.findall(r'ToolB\(String\(localized: "([^"]+)"\), (.+)\),?$', menu, re.M))
assert len(tools) == menu.count("ToolB(")
expected = {"Cinema personale": ".visit(.cinema)", "Auto": ".car",
            "Materiali porosi": ".porous", "Rilievo e microfono": ".survey",
            "Ascolta prima e dopo": ".panel(.listen)", "Verifica acustica": ".audit",
            "Misura la stanza": ".panel(.measure)"}
assert "Visita una sala" not in menu and "Le mie stanze" not in menu
assert "if !searching && query.isEmpty" in menu and "isPresented: $searching" in menu
for name, route in expected.items():
    assert tools[name] == route, name
for route in tools.values():
    if route.startswith(".panel("):
        panel = route.split("(.")[1].split(")")[0].split("(")[0]
        assert re.search(r'\.' + panel + r'\b', source("Panels")), route
assert 'RoomStage(inset:' in app and 'HomeDockB(' in app
assert 'panel == .score' in app and 'n == .background' in app
assert 'set(was, forKey: "progetto")' in store
assert "MeasurementFormatter()" in dock
assert "store.startEvening()" in dock and "store.routes.show(.explore)" in dock
assert "Tutti gli strumenti" in menu and "localizedStandardContains" in menu
for action in ("create", "select", "rename", "duplicate", "deleteCurrent"):
    assert "rooms." + action + "(" in rooms
assert "target == rooms.currentID" in rooms
assert "UUID().uuidString" in store and "TrialBook" not in rooms
print("PASS B: 4 groups,", len(tools), "catalog entries, launch and library contracts")
