#!/usr/bin/env python3
"""Construit la version à publier et vérifie tout le code (Python 3 + lxml).

Depuis la racine du dépôt :   python3 tools/build.py

1. copie l'application dans dist/ClickByChris-Tools (sans tools/, .github/, install.ps1…) ;
2. prépare les fichiers pour Windows : .ps1 en UTF-8 avec BOM (accents sous Windows PowerShell 5.1),
   fins de ligne CRLF, lanceurs .cmd en ASCII ;
3. lance les vérificateurs : XAML, PowerShell + JSON, pièges d'exécution, propriétés WPF, appels,
   fichiers .cmd (menu de la clé de secours) ;
4. crée les fichiers de la Release : ClickByChris-Tools.zip, son empreinte .sha256 et les notes de version ;
5. crée dist/depot : le dépôt complet prêt à publier (mêmes conversions), vérifié lui aussi.
"""
import hashlib
import re
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

tools = Path(__file__).resolve().parent
repo = tools.parent
dist = repo / 'dist'
app = dist / 'ClickByChris-Tools'
checks_dir = dist / '.verifications'
depot = dist / 'depot'

COMMON = ('.git', 'dist', 'Logs', 'Rapports', 'Profils', 'Temp', '*.log', 'settings.user.json', '__pycache__', '*.zip')
APP_EXCLUDE = shutil.ignore_patterns(*COMMON, '.github', 'tools', 'install.ps1', '.gitattributes', '.gitignore',
                                     'CONTRIBUTING.md', 'SECURITY.md', 'readme', 'relais')
REPO_EXCLUDE = shutil.ignore_patterns(*COMMON)
CRLF = ('.ps1', '.cmd', '.xaml', '.json', '.md')
LF = ('.yml', '.yaml', '.py')
LF_NAMES = ('.gitattributes', '.gitignore')
NO_BOM = ('install.ps1',)  # lu par « irm | iex » : pas de BOM


def windows_ready(folder):
    n_bom = n_txt = 0
    for f in folder.rglob('*'):
        if not f.is_file():
            continue
        suffix = f.suffix.lower()
        if suffix not in CRLF + LF and f.name not in LF_NAMES + ('LICENSE',):
            continue
        text = f.read_bytes().decode('utf-8-sig').replace('\r\n', '\n')
        if suffix in LF or f.name in LF_NAMES:
            data = text.encode('utf-8')
        else:
            data = text.replace('\n', '\r\n').encode('utf-8')
        if suffix == '.ps1' and f.name not in NO_BOM:
            data = b'\xef\xbb\xbf' + data
            n_bom += 1
        if suffix == '.cmd' and any(b > 127 for b in data):
            sys.exit(f'ÉCHEC : caractère non ASCII dans {f.name}')
        f.write_bytes(data)
        n_txt += 1
    return n_bom, n_txt


def run(script, *args, fatal=True):
    res = subprocess.run([sys.executable, '-I', str(tools / script), *map(str, args)], capture_output=True, text=True)
    lines = [l for l in res.stdout.strip().splitlines() if l.strip()]
    last = lines[-1] if lines else res.stderr.strip()[-300:]
    print(f'  {script:18} {last}')
    if res.returncode != 0 and fatal:
        print(res.stdout[-3000:], res.stderr[-3000:])
        sys.exit(f'ÉCHEC : {script}')


def zip_folder(folder, target, top):
    with zipfile.ZipFile(target, 'w', zipfile.ZIP_DEFLATED) as z:
        for f in sorted(folder.rglob('*')):
            if f.is_file():
                z.write(f, Path(top) / f.relative_to(folder))
    with zipfile.ZipFile(target) as z:
        bad = z.testzip()
        if bad:
            sys.exit(f'ÉCHEC : archive corrompue ({bad})')
        return len(z.namelist())


shutil.rmtree(dist, ignore_errors=True)
checks_dir.mkdir(parents=True)

# 1-3. Application
shutil.copytree(repo, app, ignore=APP_EXCLUDE)
n_bom, n_txt = windows_ready(app)
print(f'Application : {n_bom} .ps1 avec BOM, {n_txt} fichiers texte convertis')
run('check_xaml.py', app, checks_dir)
run('check_ps.py', app, checks_dir)
run('check_runtime.py', app)
run('check_wpf.py', app, checks_dir / 'assembled.xaml')
run('check_calls.py', app)
run('check_cmd.py', app)

# 4. Release
zip_path = dist / 'ClickByChris-Tools.zip'
count = zip_folder(app, zip_path, 'ClickByChris-Tools')
digest = hashlib.sha256(zip_path.read_bytes()).hexdigest().upper()
(dist / 'ClickByChris-Tools.zip.sha256').write_text(f'{digest}  ClickByChris-Tools.zip\n', encoding='ascii')
changelog = (repo / 'CHANGELOG.md').read_text(encoding='utf-8-sig')
section = re.search(r'^## \[([^\]]+)\][^\n]*\n(.*?)(?=^## \[|\Z)', changelog, re.S | re.M)
version = section.group(1) if section else 'inconnue'
notes = section.group(2).strip() if section else ''
(dist / 'NOTES_DE_VERSION.md').write_text(
    f'{notes}\n\n---\n\n**Installation en une ligne** (PowerShell) :\n\n```powershell\nirm tinyurl.com/ClickByChrisTools | iex\n```\n\n'
    f'Ou téléchargez `ClickByChris-Tools.zip` ci-dessous, extrayez-le et lancez `Launch_Demo.cmd` pour découvrir l\'outil.\n\n'
    f'Empreinte SHA-256 du zip : `{digest}`\n', encoding='utf-8')
print(f'Release {version} : {zip_path.name} ({count} fichiers, {zip_path.stat().st_size // 1024} Ko), SHA-256 {digest[:16]}…')

# 5. Dépôt complet
shutil.copytree(repo, depot, ignore=REPO_EXCLUDE)
windows_ready(depot)
print('Dépôt :')
run('check_ps.py', depot, checks_dir)
run('check_runtime.py', depot, fatal=False)
run('check_calls.py', depot)
run('check_cmd.py', depot)
count = zip_folder(depot, dist / 'ClickByChris-depot-GitHub.zip', 'ClickByChris-Tools')
print(f'Dépôt prêt à publier : dist/depot ({count} fichiers)')
