"""Incorpora solo il payload già cifrato da chiudi.js. Nessun accesso alla password."""
from pathlib import Path
import base64, json, sys

root = Path(sys.argv[1])
meta = json.loads((root / 'info.json').read_text())
body = b''.join((root / part).read_bytes() for part in meta['parti'])
if len(body) != meta['peso'] or not body.startswith(b'SALA1'):
    raise ValueError("IPA cifrata incompleta")
template = Path(__file__).with_name('apri-misure.html').read_text()
if template.count('__SALA_BYTES__') != 1:
    raise ValueError('Template incompatibile')
Path('Sala-Misure.html').write_text(template.replace('__BUILD__',str(meta['build'])).replace('__SALA_BYTES__',base64.b64encode(body).decode('ascii')))
