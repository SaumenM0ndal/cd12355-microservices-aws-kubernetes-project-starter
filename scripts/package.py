"""Package only project sources and the seven captured screenshots."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

root = Path(__file__).resolve().parents[1]
names = ['01-codebuild', '02-ecr', '03-services', '04-pods',
         '05-postgres', '06-deployment', '07-cloudwatch']
photos = [root / 'screenshots' / (name + '.png') for name in names]
missing = [f.name for f in photos if not f.exists() or
           not f.read_bytes().startswith(b'\x89PNG\r\n\x1a\n')]
if missing:
    raise SystemExit('Missing or invalid PNG files: ' + ', '.join(missing))
screenshots_guide = root / "screenshots" / "README.md"
files = [root / n for n in ('Dockerfile', 'buildspec.yml', 'README.md',
         'LICENSE.txt', '.dockerignore', '.gitignore', 'LAB.md')]
for pattern in ('analytics/*.py', 'analytics/requirements.txt', 'db/*.sql',
                'deployment/**/*.yaml', 'scripts/*.sh', 'scripts/*.py'):
    files.extend(sorted(root.glob(pattern)))
out = root / 'Coworking-Submission.zip'
with ZipFile(out, 'w', ZIP_DEFLATED) as archive:
    for f in files + photos + [screenshots_guide]:
        archive.write(f, f.relative_to(root))
with ZipFile(out) as archive:
    assert archive.testzip() is None
print(out)
