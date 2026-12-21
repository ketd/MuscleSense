"""Check the packaged library, including scenes and previews referenced by the catalogs."""
import json
import sys
from pathlib import Path
from zipfile import ZipFile

package, directory = sys.argv[1:]
content = Path(__file__).resolve().parents[2] / 'content'
files = {path.name for path in content.iterdir() if path.is_file() and not path.name.startswith('.')}
required = {'CREDITS.txt', 'splits.json', 'metrics.json', 'muscles.json'}
for sex in ('male', 'female'):
    required.add(f'atlas-{sex}.bin')
    for item in json.loads((content / 'exercises.json').read_text()):
        name = f"{item['id']}-{sex}"
        required.update((f'{name}.msa', f'preview-{name}.png'))
for item in json.loads((content / 'equipment.json').read_text()):
    name = 'gear-' + item['id']
    required.update((f'{name}.msa', f'{name}.png'))
if required - files:
    raise SystemExit(f'Missing source assets: {sorted(required - files)}')
with ZipFile(package) as archive:
    for name in sorted(files):
        if archive.read(f'{directory}/{name}') != (content / name).read_bytes():
            raise SystemExit(f'Content mismatch: {name}')
print(f'{package}: verified {len(files)} assets')
