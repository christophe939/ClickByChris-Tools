#!/usr/bin/env python3
"""Vérifications statiques des fichiers .cmd (pas de cmd.exe sous Linux).

Pièges de cmd.exe invisibles avant l'exécution sur un PC :
- caractère non ASCII (la console de récupération de Windows affiche mal les accents) ;
- « goto » ou « call : » vers une étiquette qui n'existe pas ;
- parenthèse fermante dans un texte « echo » à l'intérieur d'un bloc ( … ) :
  cmd ferme le bloc à cet endroit et la suite de la ligne devient une commande ;
- blocs ( … ) non refermés ;
- « ! » seul dans un fichier en EnableDelayedExpansion (il disparaît du texte) ;
- « % » seul (à doubler en %%) ;
- < > | & non échappés dans un texte « echo » (redirection ou nouvelle commande).
Usage : python3 -I check_cmd.py <racine_projet>
"""
import re
import sys
from pathlib import Path

root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path('.')
errors = []
COMPARE = {'equ', 'neq', 'lss', 'leq', 'gtr', 'geq'}


def strip_comment(line):
    s = line.lstrip()
    low = s.lower()
    if low.startswith('::') or low == 'rem' or low.startswith('rem ') or low.startswith('@rem '):
        return ''
    return line


def check_percent(text, where):
    t = re.sub(r'%%~?[a-zA-Z$:]*[a-zA-Z]', '', text)                  # variables de FOR (%%a, %%~nxF)
    t = t.replace('%%', '')                                            # % littéral
    t = re.sub(r'%~[a-zA-Z$:]*[0-9]', '', t)                           # %~d0, %~1
    t = re.sub(r'%[0-9*]', '', t)                                      # %1, %*
    t = re.sub(r'%[A-Za-z_][A-Za-z0-9_#$.\-]*(:[^%]*)?%', '', t)       # %VAR%, %VAR:~0,8%
    if '%' in t:
        errors.append(f'{where} : « % » seul (à doubler en %% ou variable mal fermée)')


def check_bang(text, where):
    t = re.sub(r'![A-Za-z_][A-Za-z0-9_#$.\-%]*(:[^!]*)?!', '', text)
    if '!' in t:
        errors.append(f'{where} : « ! » seul : il disparaît avec EnableDelayedExpansion')


class Line:
    def __init__(self, text, where):
        self.s = text
        self.i = 0
        self.where = where

    def eof(self):
        return self.i >= len(self.s)

    def peek(self, n=1):
        return self.s[self.i:self.i + n]

    def skip_spaces(self):
        while not self.eof() and self.s[self.i] in ' \t,;=':
            self.i += 1

    def token(self):
        """Un « mot » de cmd : guillemets compris, s'arrête aux espaces et opérateurs."""
        self.skip_spaces()
        start = self.i
        quoted = False
        while not self.eof():
            c = self.s[self.i]
            if c == '"':
                quoted = not quoted
            elif not quoted and c == '^':
                self.i += 2
                continue
            elif not quoted and (c in ' \t()&|<>' or (c in ',;' and self.i > start)):
                break
            self.i += 1
        return self.s[start:self.i]


def parse_file(path):
    rel = path.relative_to(root)
    raw = path.read_bytes()
    for n, b in enumerate(raw.split(b'\n'), 1):
        if any(x > 127 for x in b):
            errors.append(f'{rel}:{n} : caractère non ASCII')
    text = raw.decode('ascii', errors='replace').replace('\r\n', '\n')
    lines = text.split('\n')
    delayed = 'enabledelayedexpansion' in text.lower()
    labels = {l.strip()[1:].split()[0].lower() for l in lines if re.match(r'^\s*:[A-Za-z_]', l)}
    depth = 0
    open_line = []
    for n, line in enumerate(lines, 1):
        where = f'{rel}:{n}'
        code = strip_comment(line)
        if not code.strip() or re.match(r'^\s*:[A-Za-z_]', code):
            continue
        check_percent(code, where)
        if delayed:
            check_bang(code, where)
        for m in re.finditer(r'(?i)\bgoto\s+:?([A-Za-z_][\w.-]*)', code):
            if m.group(1).lower() != 'eof' and m.group(1).lower() not in labels:
                errors.append(f'{where} : étiquette « {m.group(1)} » introuvable (goto)')
        for m in re.finditer(r'(?i)\bcall\s+:([A-Za-z_][\w.-]*)', code):
            if m.group(1).lower() not in labels:
                errors.append(f'{where} : étiquette « {m.group(1)} » introuvable (call)')
        depth = parse_line(Line(code, where), depth, open_line, n)
    if depth > 0:
        errors.append(f'{rel} : {depth} bloc(s) jamais refermé(s) (ouvert ligne {open_line[-1] if open_line else "?"})')


def parse_line(L, depth, open_line, n):
    """Suit les blocs ( … ) d'une ligne. Renvoie la profondeur en fin de ligne."""
    expect_command = True
    while True:
        L.skip_spaces()
        if L.eof():
            return depth
        c = L.peek()
        if c == '@':
            L.i += 1
            continue
        if c == '(':
            if expect_command:
                depth += 1
                open_line.append(n)
            L.i += 1
            continue
        if c == ')':
            if depth == 0:
                errors.append(f'{L.where} : « ) » sans bloc ouvert')
            else:
                depth -= 1
                open_line.pop()
            L.i += 1
            after_close(L)
            expect_command = True
            continue
        if c in '&|':
            while not L.eof() and L.peek() in '&|':
                L.i += 1
            expect_command = True
            continue
        if c in '<>' or (c.isdigit() and L.s[L.i + 1:L.i + 2] in ('>', '<')):
            read_redirection(L)
            continue
        word = L.token()
        if not word:
            L.i += 1
            continue
        low = word.lower()
        if low in ('if',):
            parse_if(L)
            expect_command = True
            continue
        if low == 'for':
            # tout jusqu'à « do »
            m = re.compile(r'(?i)\sdo\s').search(L.s, L.i)
            if not m:
                errors.append(f'{L.where} : for sans « do »')
                return depth
            # parenthèses du « in (…) » : ignorées
            L.i = m.end()
            expect_command = True
            continue
        if low == 'else':
            expect_command = True
            continue
        if low.startswith('echo'):
            depth = read_echo(L, depth, open_line)
        else:
            # autre commande : lire les arguments jusqu'à un opérateur
            depth = read_args(L, depth, open_line)
        expect_command = True


def after_close(L):
    """Après « ) » : seulement else, ), &, |, redirection ou fin de ligne."""
    save = L.i
    L.skip_spaces()
    rest = L.s[L.i:]
    if not rest.strip():
        return
    if re.match(r'(?i)(else\b|\)|&|\||[0-9]?>|<)', rest):
        L.i = save
        return
    errors.append(f'{L.where} : texte après une « ) » qui ferme un bloc → {rest[:40]!r} (parenthèse dans un echo ?)')
    L.i = len(L.s)


def read_redirection(L):
    if L.peek().isdigit():
        L.i += 1
    while not L.eof() and L.peek() in '<>&':
        if L.peek() == '&' and not L.s[L.i + 1:L.i + 2].isdigit():
            break
        L.i += 1
    L.token()


def read_echo(L, depth, open_line):
    """Texte d'un echo : une « ) » ferme le bloc en cours ; < > | & sont des opérateurs."""
    quoted = False
    while not L.eof():
        c = L.peek()
        if c == '"':
            quoted = not quoted
        elif not quoted and c == '^':
            L.i += 2
            continue
        elif not quoted and c == ')' and depth > 0:
            return depth
        elif not quoted and c in '&|':
            return depth
        elif not quoted and c in '<>':
            # redirection en fin d'echo (>nul, >>fichier) : acceptée si suivie d'une cible
            if not re.match(r'[<>]{1,2}\s*("[^"]+"|[^\s()&|]+)\s*(2>&1|2>nul|$|&|\))', L.s[L.i:], re.I):
                errors.append(f'{L.where} : « {c} » dans un texte echo (redirection involontaire ?)')
            read_redirection(L)
            continue
        L.i += 1
    return depth


def read_args(L, depth, open_line):
    quoted = False
    while not L.eof():
        c = L.peek()
        if c == '"':
            quoted = not quoted
        elif not quoted and c == '^':
            L.i += 2
            continue
        elif not quoted and c == ')' and depth > 0:
            return depth
        elif not quoted and c in '&|':
            return depth
        elif not quoted and c in '<>':
            read_redirection(L)
            continue
        L.i += 1
    return depth


def parse_if(L):
    """Saute la condition d'un if (/i, not, exist, defined, errorlevel, ==, EQU…)."""
    w = L.token()
    if w.lower() == '/i':
        w = L.token()
    if w.lower() == 'not':
        w = L.token()
    low = w.lower()
    if low in ('exist', 'defined', 'errorlevel', 'cmdextversion'):
        L.token()
        return
    if '==' in w:
        if w.endswith('=='):
            L.token()
        return
    save = L.i
    op = L.token()
    if op.lower() in COMPARE:
        L.token()
        return
    if op == '==' or op.startswith('=='):
        if op == '==':
            L.token()
        return
    L.i = save


for f in sorted(root.rglob('*.cmd')):
    if any(p in ('dist', '.git') for p in f.relative_to(root).parts):
        continue
    parse_file(f)

print('\n'.join(errors))
print('---')
if errors:
    print(f'Résumé : {len(errors)} problème(s) dans les fichiers .cmd')
    sys.exit(1)
print(f'Résumé : fichiers .cmd OK')
