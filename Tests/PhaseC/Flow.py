from pathlib import Path
def ui(name):
    return Path('App/UI', name + '.swift').read_text()
home, rooms, form, store = map(ui, ('SalaApp','RoomLibraryB','RoomSetupC','Store'))
assert 'RoomSetupC(draft:draft)' in home and 'case .room: store.roomActions.create(RoomDraftC())' in home
assert 'rooms.create(item)' in rooms and 'rooms.create(RoomDraftC())' in rooms
assert 'RoomImportValidator.validate(data)' in form and 'RoomBridge.convert' in form
assert 'draft.source ?? data' in form and 'model.pick(amp)' in form
assert 'RoomDraftC.incomplete(raw)' in store and 'RoomFilesC.save(draft)' in store
assert 'try preserveC()' in store and 'options:.withoutOverwriting' in store
assert 'store.updateLimitsC' in rooms
print("PASS C: routes, review, recovery, preferences")
assert 'candidatesC?.filter' in store and 'guard self.allowedC(f.project)' in store
