#!/usr/bin/env python3
"""Pièges d'exécution de Windows PowerShell 5.1 invisibles pour une analyse syntaxique.

1. Paramètre typé écrasé par une variable locale du même nom (PowerShell ignore la casse :
   [string]$Icon puis $icon = <objet>  ->  l'objet est converti en texte).
2. Valeurs qui « fuient » dans la sortie d'une fonction (.Add() qui renvoie un index,
   New-Item, commandes natives…) et transforment le résultat en tableau.
3. Variables lues dans une fonction sans y être définies (faute de frappe, portée).
4. Variables lues dans un gestionnaire d'événement / rappel sans y être définies
   (pas de fermeture en PowerShell : les variables locales n'existent plus à l'exécution).
5. Affectation de variables automatiques en lecture seule ($host, $error…).
6. Syntaxe ou paramètres propres à PowerShell 6/7.
Usage : python3 -I check_runtime.py <racine_projet>
"""
import re
import sys
from pathlib import Path

root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path('.')
report = []

AUTO = {
    '_', 'args', 'this', 'input', 'true', 'false', 'null', 'error', 'host', 'pid', 'home',
    'pshome', 'psversiontable', 'myinvocation', 'pscmdlet', 'psboundparameters',
    'psscriptroot', 'pscommandpath', 'executioncontext', 'matches', 'lastexitcode',
    'foreach', 'switch', 'event', 'eventargs', 'sender', 'eventsubscriber', 'pwd',
    'profile', 'psitem', 'ofs', 'shellid', 'psculture', 'psuiculture', 'stacktrace',
    'erroractionpreference', 'verbosepreference', 'warningpreference',
    'confirmpreference', 'debugpreference', 'informationpreference',
    'progresspreference', 'whatifpreference', 'nestedpromptlevel', 'psedition',
    'psdefaultparametervalues', 'consolefilename', 'psemailserver',
}
READONLY = {'host', 'error', 'pid', 'home', 'pshome', 'psversiontable', 'executioncontext',
            'shellid', 'true', 'false', 'myinvocation', 'pscmdlet', 'psboundparameters',
            'this', 'input', 'psitem', '_', 'args', 'foreach', 'switch'}
VOID_METHODS = {
    'clear', 'close', 'dispose', 'stop', 'freeze', 'setvalue', 'show', 'hide', 'kill',
    'refresh', 'scrolltoend', 'scrollintoview', 'scrolltotop', 'scrolltohome', 'enqueue',
    'save', 'set', 'reset', 'cancel', 'delete', 'flush', 'writeline', 'write', 'sort',
    'reverse', 'setresourcereference', 'begininit', 'endinit', 'updatelayout',
    'invalidatevisual', 'selectall', 'select', 'shutdown', 'dragmove', 'push',
    'clearvalue', 'copyto', 'addrange', 'removeat', 'removerange', 'raiseevent',
    'exit', 'setapartmentstate', 'open', 'wait', 'waitforexit', 'bringintoview',
}
VOID_STATIC = {
    'settext', 'writealltext', 'appendalltext', 'writealllines', 'appendalllines',
    'copy', 'delete', 'move', 'setcolumn', 'setrow', 'setcolumnspan', 'setrowspan',
    'sleep', 'setenvironmentvariable', 'collect', 'sendwait', 'setleft', 'settop',
    'setzindex', 'setdock', 'setisenabled', 'writeallbytes', 'exit',
}
OUTPUT_CMDLETS = (
    'New-Item', 'New-ItemProperty', 'Invoke-CimMethod', 'Invoke-WmiMethod', 'New-Object',
    'New-CimInstance', 'New-PSDrive', 'Remove-AppxProvisionedPackage', 'Add-AppxPackage',
    'Register-ObjectEvent', 'Invoke-WebRequest', 'Invoke-RestMethod', 'Invoke-Expression',
    'Test-Path', 'Join-Path', 'Split-Path', 'Resolve-Path', 'Get-', 'Select-Object',
    'Where-Object', 'Sort-Object', 'Measure-Object', 'ConvertTo-', 'ConvertFrom-',
    'Enable-WindowsOptionalFeature', 'Disable-WindowsOptionalFeature',
)
NATIVE = r'(?:sc|dism|powercfg|reg|taskkill|winget|netsh|bcdedit|schtasks|cmd|wevtutil|ipconfig|gpupdate|sfc|chkdsk|wmic|cleanmgr|rundll32|regsvr32|msiexec|setx|takeown|icacls|attrib|robocopy|xcopy)(?:\.exe)?'
KEYWORDS = re.compile(r'^(?:if|elseif|else|while|foreach|for|switch|do|until|try|catch|finally|return|throw|param|function|break|continue|exit|trap|begin|process|end|filter|class|enum)\b', re.I)
SCOPED = r'(?:global|script|env|local|private|using|function|variable|alias)'


def sanitize(src):
    """Même longueur que src : commentaires et contenus de chaînes remplacés par des espaces.
    Dans les chaînes extensibles, les références $var et $( … ) restent visibles.
    Renvoie aussi le contenu des here-strings littérales (pour les scripts de tâches)."""
    out = list(src)
    n, i = len(src), 0
    heres = []
    stack, depth = ['code'], []

    def blank(a, b):
        for k in range(a, min(b, n)):
            if out[k] != '\n':
                out[k] = ' '

    while i < n:
        m, c = stack[-1], src[i]
        if m in ('code', 'sub'):
            if src.startswith('<#', i):
                j = src.find('#>', i + 2)
                j = n if j < 0 else j + 2
                blank(i, j); i = j; continue
            if c == '#' and (i == 0 or not (src[i - 1].isalnum() or src[i - 1] in '_$-')):
                j = src.find('\n', i)
                j = n if j < 0 else j
                blank(i, j); i = j; continue
            if src.startswith("@'", i) and src[i + 2:i + 3] in ('\n', '\r'):
                body = src.find('\n', i) + 1
                j = src.find("\n'@", i + 2)
                j = n if j < 0 else j
                heres.append((src.count('\n', 0, body) + 1, src[body:j]))
                blank(i + 2, j); i = j + 3; continue
            if src.startswith('@"', i) and src[i + 2:i + 3] in ('\n', '\r'):
                stack.append('hdq'); i += 2; continue
            if c == "'":
                j = i + 1
                while j < n:
                    if src[j] == "'":
                        if j + 1 < n and src[j + 1] == "'":
                            j += 2; continue
                        break
                    j += 1
                blank(i + 1, j); i = j + 1; continue
            if c == '"':
                stack.append('dq'); i += 1; continue
            if c == '`':
                i += 2; continue
            if m == 'sub':
                if c == '(':
                    depth[-1] += 1
                elif c == ')':
                    depth[-1] -= 1
                    if depth[-1] == 0:
                        depth.pop(); stack.pop(); i += 1; continue
            i += 1; continue
        # chaîne extensible (dq) ou here-string extensible (hdq)
        if m == 'dq' and c == '"':
            if i + 1 < n and src[i + 1] == '"':
                out[i] = out[i + 1] = ' '; i += 2; continue
            stack.pop(); i += 1; continue
        if m == 'hdq' and c == '\n' and src.startswith('"@', i + 1):
            stack.pop(); i += 3; continue
        if c == '`':
            out[i] = ' '
            if i + 1 < n and src[i + 1] != '\n':
                out[i + 1] = ' '
            i += 2; continue
        if c == '$' and i + 1 < n and src[i + 1] == '(':
            stack.append('sub'); depth.append(1); i += 2; continue
        if c == '$' and i + 1 < n and (src[i + 1].isalnum() or src[i + 1] in '_{'):
            j = i + 1
            if src[j] == '{':
                k = src.find('}', j)
                j = n if k < 0 else k + 1
            else:
                while j < n and (src[j].isalnum() or src[j] in '_:'):
                    j += 1
            i = j; continue
        if c != '\n':
            out[i] = ' '
        i += 1
    return ''.join(out), heres


def match(code, i, o, c):
    d = 0
    for k in range(i, len(code)):
        if code[k] == o:
            d += 1
        elif code[k] == c:
            d -= 1
            if d == 0:
                return k
    return len(code) - 1


def split_top(text, sep=','):
    parts, d, cur = [], 0, ''
    for ch in text:
        if ch in '([{':
            d += 1
        elif ch in ')]}':
            d -= 1
        if ch == sep and d == 0:
            parts.append(cur); cur = ''
        else:
            cur += ch
    parts.append(cur)
    return parts


def lineno(code, idx, base=1):
    return code.count('\n', 0, idx) + base


def assigned(code):
    names = set()
    for m in re.finditer(r'(?<![\w:$])\$(\w+)\s*(?:=(?!=)|\+=|-=|\*=|/=|%=|\+\+|--)', code):
        names.add(m.group(1).lower())
    for m in re.finditer(r'foreach\s*\(\s*\$(\w+)\s+in\b', code, re.I):
        names.add(m.group(1).lower())
    for m in re.finditer(r'\[ref\]\s*\$(\w+)', code, re.I):
        names.add(m.group(1).lower())
    for m in re.finditer(r'param\s*\(', code, re.I):
        e = match(code, m.end() - 1, '(', ')')
        for v in re.findall(r'\$(\w+)', code[m.end():e]):
            names.add(v.lower())
    for m in re.finditer(r'-(?:ErrorVariable|OutVariable|PipelineVariable|ev|ov)\s+(\w+)', code, re.I):
        names.add(m.group(1).lower())
    for m in re.finditer(r'\$(\w+)\s*,\s*\$(\w+)\s*=(?!=)', code):
        names.update({m.group(1).lower(), m.group(2).lower()})
    return names


def used(code):
    res = {}
    for m in re.finditer(r'(?<![\w:`$])\$(?!' + SCOPED + r':)(\w+)', code, re.I):
        res.setdefault(m.group(1).lower(), m.start())
    return res


def statements(code):
    pos = 0
    for frag in re.split(r'[\n;{}]', code):
        yield pos, frag
        pos += len(frag) + 1


def leaks(code, base, label):
    for pos, frag in statements(code):
        s = frag.strip()
        if not s or KEYWORDS.match(s) or s.lower().startswith(('[void]', '$null')):
            continue
        if re.search(r'\|\s*Out-Null\b|>\s*\$null', s, re.I):
            continue
        if re.match(r'^(?:\[[\w.\[\]]+\]\s*)*\$[\w:]+(?:\.\w+|\[[^\]]*\])*\s*(?:=|\+=|-=|\*=|/=)(?!=)', s):
            continue
        ln = lineno(code, pos, base)
        m = re.match(r'^\$[\w:]+(?:\.\w+|\[[^\]]*\])*\.(\w+)\s*\(', s)
        if m:
            meth = m.group(1).lower()
            if meth not in VOID_METHODS and not meth.startswith(('add_', 'remove_')):
                report.append(f'FUITE   {label}:{ln}: .{m.group(1)}() renvoie une valeur → {s[:90]}')
            continue
        m = re.match(r'^\[[\w.]+\]::(\w+)\s*\(', s)
        if m and m.group(1).lower() not in VOID_STATIC:
            report.append(f'FUITE   {label}:{ln}: ::{m.group(1)}() renvoie une valeur → {s[:90]}')
            continue
        if re.match(r'^&\s*(?:\$|' + NATIVE + r'\b)', s, re.I) or re.match(r'^' + NATIVE + r'\b', s, re.I):
            report.append(f'FUITE   {label}:{ln}: sortie de commande non capturée → {s[:90]}')
            continue
        for cmd in OUTPUT_CMDLETS:
            if s.lower().startswith(cmd.lower()):
                report.append(f'FUITE   {label}:{ln}: {cmd} écrit dans la sortie → {s[:90]}')
                break


def analyze_unit(code, base, label, params=None, known=frozenset(), skip=0):
    params = params or []
    body_assigned = assigned(code)
    # 1. paramètres typés écrasés (après le bloc param)
    for typ, name, _ in params:
        if typ and typ.lower() not in ('object', 'psobject', 'object[]'):
            for m in re.finditer(r'(?<![\w:$])\$' + name + r'\s*(?:=(?!=)|\+=|-=)', code[skip:], re.I):
                report.append(f'TYPE    {label}:{lineno(code, skip + m.start(), base)}: {m.group(0).split("=")[0].strip()} réaffecte le paramètre [{typ}]${name}')
            for m in re.finditer(r'foreach\s*\(\s*\$' + name + r'\s+in\b', code[skip:], re.I):
                report.append(f'TYPE    {label}:{lineno(code, skip + m.start(), base)}: boucle sur le paramètre [{typ}]${name}')
    # variables locales typées réaffectées
    decl = {}
    for m in re.finditer(r'\[([A-Za-z_][\w.]*(?:\[\])?)\][ \t]*\$(\w+)[ \t]*=(?!=)', code):
        if m.group(1).lower() not in ('ref', 'void', 'object', 'psobject'):
            decl.setdefault(m.group(2).lower(), (m.group(1), m.start()))
    for name, (typ, start) in decl.items():
        for m in re.finditer(r'(?<![\w:$\]])\$' + name + r'\s*=(?!=)', code, re.I):
            if m.start() > start + 2:
                report.append(f'TYPE    {label}:{lineno(code, m.start(), base)}: réaffecte la variable typée [{typ}]${name}')
    # 3. variables lues sans être définies
    defined = body_assigned | {p[1].lower() for p in params} | AUTO | known
    for name, pos in used(code).items():
        if name not in defined:
            report.append(f'VAR     {label}:{lineno(code, pos, base)}: ${name} lue sans être définie ici')
    # 4. gestionnaires d'événements et rappels
    pat = re.compile(r'(?:\.(?:add|remove)_\w+\(\s*(?:\[[\w.]+\]\s*)?|-On\w+\s+|-Action\s+|\$[\w:.]+\s*=\s*)\{', re.I)
    for m in pat.finditer(code):
        o = m.end() - 1
        e = match(code, o, '{', '}')
        block = code[o:e + 1]
        inner = assigned(block) | AUTO | known
        for name, pos in used(block).items():
            if name not in inner:
                report.append(f'RAPPEL  {label}:{lineno(code, o + pos, base)}: ${name} utilisée dans un gestionnaire/rappel sans y être définie')
    # 5. variables automatiques
    for m in re.finditer(r'(?<![\w:$])\$(\w+)\s*=(?!=)', code):
        if m.group(1).lower() in READONLY:
            report.append(f'AUTO    {label}:{lineno(code, m.start(), base)}: affectation de la variable automatique ${m.group(1)}')
    for _, name, _ in params:
        if name.lower() in READONLY | {'event', 'sender', 'matches'}:
            report.append(f'AUTO    {label}: paramètre nommé comme une variable automatique : ${name}')
    leaks(code, base, label)


def parse_params(body):
    m = re.match(r'\s*(?:\[CmdletBinding\([^)]*\)\]\s*)?param\s*\(', body, re.I)
    if not m:
        return [], 0
    o = m.end() - 1
    e = match(body, o, '(', ')')
    params = []
    for piece in split_top(body[o + 1:e]):
        bare = re.sub(r'\[\w+\([^\]]*\)\]', lambda x: ' ' * len(x.group(0)), piece)
        vm = re.search(r'\$(\w+)', bare)
        if not vm:
            continue
        types = re.findall(r'\[([A-Za-z_][\w.]*(?:\[\])?)\]', piece[:vm.start()])
        params.append((types[-1] if types else None, vm.group(1), piece))
    return params, e + 1


SCRIPT_LEVEL = {'cbcsync', 'cbcrootpath'}

PS7 = [
    (r'(?<![|\w])\s\?\s+[^{]', 'opérateur ternaire ? : (PowerShell 7)'),
    (r'\?\?=?', 'opérateur ?? (PowerShell 7)'),
    (r'-AsHashtable\b', '-AsHashtable (PowerShell 6+)'),
    (r'-AsArray\b', '-AsArray (PowerShell 6+)'),
    (r'-AsByteStream\b', '-AsByteStream (PowerShell 6+)'),
    (r'utf8NoBOM|utf8BOM', 'encodage utf8NoBOM/utf8BOM (PowerShell 6+)'),
    (r'-Parallel\b', 'ForEach-Object -Parallel (PowerShell 7)'),
    (r'-SkipCertificateCheck\b', '-SkipCertificateCheck (PowerShell 6+)'),
    (r'Where-Object\s+-Not\b', 'Where-Object -Not (PowerShell 6+)'),
    (r'Sort-Object[^|\n]*-(?:Top|Bottom)\b', 'Sort-Object -Top/-Bottom (PowerShell 6+)'),
    (r'-LeafBase\b|Split-Path[^|\n]*-Extension\b', 'Split-Path -LeafBase/-Extension (PowerShell 6+)'),
    (r'-AdditionalChildPath\b', 'Join-Path -AdditionalChildPath (PowerShell 6+)'),
    (r'-EnumsAsStrings\b', '-EnumsAsStrings (PowerShell 6+)'),
    (r'ConvertFrom-Json[^|\n]*-Depth\b', 'ConvertFrom-Json -Depth (PowerShell 6.2+)'),
    (r'-UseQuotes\b|-QuoteFields\b', '-UseQuotes/-QuoteFields (PowerShell 7)'),
    (r'\bTest-Json\b|\bJoin-String\b|\bGet-Error\b|\$PSStyle\b', 'commande PowerShell 7'),
    (r'-replace\s+[^,\n]+,\s*\{', '-replace avec bloc de script (PowerShell 6+)'),
]


def join_path_args(code):
    for m in re.finditer(r'\bJoin-Path\b', code):
        i, n, args, cur, d = m.end(), len(code), [], '', 0
        while i < n:
            ch = code[i]
            if d == 0 and ch in '|;\n}':
                break
            if d == 0 and ch == ')':
                break
            if ch in "'\"":
                j = code.find(ch, i + 1)
                j = n if j < 0 else j
                cur += 'S'; i = j + 1; continue
            if ch in '([{':
                d += 1
            elif ch in ')]}':
                d -= 1
            if ch in ' \t' and d == 0:
                if cur:
                    args.append(cur); cur = ''
            else:
                cur += ch
            i += 1
        if cur:
            args.append(cur)
        positional = [a for a in args if not a.startswith('-')]
        if len(positional) > 2:
            yield m.start(), ' '.join(args)

def main():
    for path in sorted(list(root.glob('*.ps1')) + list(root.glob('src/**/*.ps1'))):
        rel = str(path.relative_to(root))
        src = path.read_text(encoding='utf-8-sig')
        code, heres = sanitize(src)
        for rx, msg in PS7:
            for m in re.finditer(rx, code):
                report.append(f'PS7     {rel}:{lineno(code, m.start())}: {msg} → {code[max(0, m.start() - 20):m.end() + 20].strip()[:80]}')
        for pos, txt in join_path_args(code):
            report.append(f'PS7     {rel}:{lineno(code, pos)}: Join-Path avec plus de 2 chemins (PowerShell 6+) → Join-Path {txt[:70]}')
        covered = []
        for m in re.finditer(r'(?im)^[ \t]*function\s+([\w-]+)\s*\{', code):
            o = m.end() - 1
            e = match(code, o, '{', '}')
            covered.append((m.start(), e))
            body = code[o + 1:e]
            params, skip = parse_params(body)
            analyze_unit(body, lineno(code, o + 1), f'{rel} {m.group(1)}', params, SCRIPT_LEVEL, skip)
        # code de niveau script (hors fonctions)
        top = list(code)
        for a, b in covered:
            for k in range(a, b + 1):
                if top[k] != '\n':
                    top[k] = ' '
        top = ''.join(top)
        leaks(top, 1, f'{rel} (script)')
        # scripts de tâches stockés dans des here-strings littérales
        for line0, text in heres:
            if 'Cbc' in text and 'DllImport' not in text:
                hcode, _ = sanitize(text)
                analyze_unit(hcode, line0, f'{rel} (script de tâche, ligne {line0})', [], SCRIPT_LEVEL | {'taskargs', 'cbcroot'})

    kinds = {}
    for r in report:
        kinds[r.split()[0]] = kinds.get(r.split()[0], 0) + 1
    print('\n'.join(report))
    print('---')
    print('Résumé :', ', '.join(f'{k} {v}' for k, v in sorted(kinds.items())) or 'aucun problème')


if __name__ == '__main__':
    main()
