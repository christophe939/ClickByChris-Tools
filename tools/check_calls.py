#!/usr/bin/env python3
"""Appels de fonctions *-Cbc*, chaînes de format -f et expressions régulières.

- trop d'arguments positionnels pour la fonction appelée ;
- paramètre obligatoire absent (PowerShell attendrait une saisie dans une console cachée) ;
- -f : accolades invalides ou index supérieur au nombre d'arguments ;
- -match / -replace / -split : expression régulière invalide (contrôle approché avec Python).
Usage : python3 -I check_calls.py <racine_projet>
"""
import importlib.util
import json
import re
import sys
from pathlib import Path

spec = importlib.util.spec_from_file_location('cr', str(Path(__file__).with_name('check_runtime.py')))
cr = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cr)
root = Path(sys.argv[1])
report = []
files = sorted(list(root.glob('*.ps1')) + list(root.glob('src/**/*.ps1')))

# ---------- signatures ----------
SIG = {}
for path in files:
    src = path.read_text(encoding='utf-8-sig')
    code, _ = cr.sanitize(src)
    for m in re.finditer(r'(?im)^[ \t]*function\s+([\w-]+)\s*\{', code):
        o = m.end() - 1
        e = cr.match(code, o, '{', '}')
        body, obody = code[o + 1:e], src[o + 1:e]
        params, _ = cr.parse_params(body)
        sig = []
        for typ, name, piece in params:
            opiece = obody[body.find(piece):body.find(piece) + len(piece)] if piece in body else piece
            sig.append({
                'name': name.lower(),
                'switch': (typ or '').lower() == 'switch',
                'mandatory': bool(re.search(r'Mandatory\s*(?:=\s*\$true)?\s*[,)]', opiece, re.I)),
                'default': '=' in re.sub(r'\[[^\]]*\]', '', piece).split('$' + name, 1)[-1],
            })
        SIG[m.group(1).lower()] = sig


def tokens(code, i):
    """Arguments d'une commande à partir de la position i (fin : | ; ) } fin de ligne)."""
    n, out, cur, d = len(code), [], '', 0
    while i < n:
        ch = code[i]
        if d == 0 and (ch in '|;)}' or (ch == '\n' and not cur.endswith('`'))):
            break
        if ch == '`' and i + 1 < n and code[i + 1] == '\n':
            if cur:
                out.append(cur); cur = ''
            i += 2; continue
        if ch in "'\"":
            j = i + 1
            while j < n and code[j] != ch:
                j += 1
            cur += code[i:j + 1]; i = j + 1; continue
        if ch in '([{':
            d += 1
        elif ch in ')]}':
            d -= 1
        if ch in ' \t\n' and d == 0:
            if cur:
                out.append(cur); cur = ''
        else:
            cur += ch
        i += 1
    if cur:
        out.append(cur)
    return out


for path in files:
    rel = str(path.relative_to(root))
    src = path.read_text(encoding='utf-8-sig')
    code, heres = cr.sanitize(src)
    units = [(code, src, 0)]
    for line0, text in heres:
        if 'Cbc' in text and 'DllImport' not in text:
            hc, _ = cr.sanitize(text)
            units.append((hc, text, line0 - 1))
    for ucode, usrc, off in units:
        for m in re.finditer(r'(?<![\w-])([A-Z][a-zA-Z]+-Cbc\w+)\b', ucode):
            name = m.group(1)
            before = ucode[max(0, m.start() - 12):m.start()]
            if re.search(r'function\s+$', before) or name.lower() not in SIG:
                continue
            ln = ucode.count('\n', 0, m.start()) + 1 + off
            sig = SIG[name.lower()]
            args = tokens(ucode, m.end())
            bound, positional, k = set(), 0, 0
            while k < len(args):
                a = args[k]
                pm = re.match(r'^-(\w+)(:.*)?$', a)
                if pm and not re.match(r'^-\d', a):
                    pname = pm.group(1).lower()
                    cands = [p for p in sig if p['name'].startswith(pname)]
                    exact = [p for p in cands if p['name'] == pname]
                    p = exact[0] if exact else (cands[0] if len(cands) == 1 else None)
                    if p is None:
                        report.append(f'APPEL   {rel}:{ln}: {name} -{pm.group(1)} : paramètre inconnu ou ambigu')
                        k += 1; continue
                    bound.add(p['name'])
                    if not p['switch'] and not pm.group(2):
                        k += 1
                elif a.startswith('@') and not a.startswith(('@(', '@{', "@'", '@"')):
                    bound.add('*splat*')
                else:
                    positional += 1
                k += 1
            if '*splat*' in bound:
                continue
            free = [p for p in sig if not p['switch'] and p['name'] not in bound]
            if positional > len(free):
                report.append(f'APPEL   {rel}:{ln}: {name} reçoit {positional} argument(s) positionnel(s), {len(free)} possible(s) → {" ".join(args)[:80]}')
            filled = {p['name'] for p in free[:positional]} | bound
            for p in sig:
                if p['mandatory'] and p['name'] not in filled:
                    report.append(f'APPEL   {rel}:{ln}: {name} sans le paramètre obligatoire -{p["name"]}')

    # ---------- chaînes de format ----------
    for m in re.finditer(r"('(?:[^']|'')*'|\"(?:[^\"`]|`.)*\")\s*-f\s+", src):
        s = m.group(1)[1:-1]
        ln = src.count('\n', 0, m.start()) + 1
        if not code[m.start():m.start() + 1] in "'\"":
            continue                                    # dans un commentaire ou une autre chaîne
        stripped = s.replace('{{', '').replace('}}', '')
        bad = re.sub(r'\{\d+(?:,-?\d+)?(?::[^{}]*)?\}', '', stripped)
        if '{' in bad or '}' in bad:
            report.append(f'FORMAT  {rel}:{ln}: accolade invalide dans {m.group(1)[:60]}')
            continue
        idx = [int(x) for x in re.findall(r'\{(\d+)', stripped)]
        if idx:
            args = tokens(code, m.end())
            nargs = len([a for a in ' '.join(args).split(',')]) if args else 0
            first = args[0] if args else ''
            if first.startswith(('@(', '$')) and nargs == 1:
                continue                                # tableau ou variable : non vérifiable
            if max(idx) + 1 > nargs:
                report.append(f'FORMAT  {rel}:{ln}: {{{max(idx)}}} mais {nargs} argument(s) → {m.group(1)[:50]} -f {" ".join(args)[:40]}')

    # ---------- expressions régulières ----------
    for m in re.finditer(r"-(?:i|c)?(?:match|notmatch|replace|split)\s+'((?:[^']|'')*)'", src, re.I):
        if code[m.start()] != '-':
            continue
        pat = m.group(1).replace("''", "'")
        ln = src.count('\n', 0, m.start()) + 1
        try:
            re.compile(pat)
        except re.error as ex:
            report.append(f'REGEX   {rel}:{ln}: {pat!r} : {ex}')

for jf in sorted(root.glob('config/*.json')):
    data = json.loads(jf.read_text(encoding='utf-8-sig'))
    def walk(o, key=''):
        if isinstance(o, dict):
            for k, v in o.items():
                walk(v, k)
        elif isinstance(o, list):
            for v in o:
                walk(v, key)
        elif isinstance(o, str) and key.lower() in ('pattern', 'regex', 'match'):
            try:
                re.compile(o)
            except re.error as ex:
                report.append(f'REGEX   {jf.relative_to(root)}: {o!r} : {ex}')
    walk(data)

print('\n'.join(report))
print('---')
print('Résumé :', f'{len(report)} problème(s)' if report else 'aucun problème', f'({len(SIG)} fonctions analysées)')
