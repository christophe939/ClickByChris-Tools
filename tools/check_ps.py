#!/usr/bin/env python3
"""Vérifications statiques du PowerShell (pas de pwsh sous Linux).

- délimiteurs () {} [] équilibrés, en tenant compte des chaînes, here-strings et commentaires
- guillemets typographiques interdits (PowerShell les traite comme de vrais guillemets)
- syntaxe PowerShell 7 uniquement (?? ?. && ||) interdite : cible Windows PowerShell 5.1
- "$var:" dans une chaîne entre guillemets doubles (interprété comme lecteur/portée)
- fonctions *-Cbc* appelées mais jamais définies
- éléments d'interface ($ui.X) et ressources (Ico*, Grad*…) inexistants dans le XAML
- JSON valides et cohérents
Usage : python3 check_ps.py <racine_projet> <dossier_contenant_xaml_names.txt>
"""
import json
import re
import sys
from pathlib import Path

root = Path(sys.argv[1])
meta = Path(sys.argv[2])
names = set((meta / "xaml_names.txt").read_text(encoding="utf-8").split())
keys = set((meta / "xaml_keys.txt").read_text(encoding="utf-8").split())
errors, warnings = [], []
SMART = "‘’‚‛“”„"
SCOPES = {"env", "script", "global", "local", "private", "using", "function", "variable"}

def scan(path):
    src = path.read_text(encoding="utf-8-sig")
    lines = src.split("\n")
    stack = []          # (char, line)
    i, n, line = 0, len(src), 1
    mode = ["code"]     # pile : code | dq | sq | hdq | hsq | sub
    pairs = {")": "(", "}": "{", "]": "["}
    def err(msg, ln=None):
        errors.append(f"{path.relative_to(root)}:{ln or line}: {msg}")
    while i < n:
        c = src[i]
        m = mode[-1]
        if c == "\n":
            line += 1
        if m in ("code", "sub"):
            if c == "<" and src.startswith("<#", i):
                j = src.find("#>", i + 2)
                if j < 0:
                    err("commentaire <# non fermé"); break
                line += src.count("\n", i, j)
                i = j + 2; continue
            if c == "#":
                j = src.find("\n", i)
                i = n if j < 0 else j
                continue
            if c in SMART:
                err(f"guillemet typographique {c!r} dans le code")
            if c == "@" and src.startswith("@'", i) and src[i + 2:i + 3] in ("\n", "\r"):
                mode.append("hsq"); i += 2; continue
            if c == "@" and src.startswith('@"', i) and src[i + 2:i + 3] in ("\n", "\r"):
                mode.append("hdq"); i += 2; continue
            if c == "'":
                mode.append("sq"); i += 1; continue
            if c == '"':
                mode.append("dq"); i += 1; continue
            if c == "`":
                if src[i + 1:i + 2] == "\n":
                    line += 1
                i += 2; continue
            for op in ("??", "?.", "&&", "||"):
                if src.startswith(op, i):
                    err(f"opérateur PowerShell 7 « {op} » (incompatible 5.1)")
            if c in "({[":
                stack.append((c, line))
            elif c in ")}]":
                if c == ")" and stack and stack[-1][0] == "SUB":
                    stack.pop(); mode.pop(); i += 1; continue
                if not stack or stack[-1][0] != pairs[c]:
                    err(f"« {c} » sans ouverture correspondante")
                else:
                    stack.pop()
            i += 1; continue
        if m == "sq":
            if c in "‘’‚‛":
                err("guillemet typographique simple dans une chaîne '…' : la chaîne se termine ici !")
            if c == "'":
                if src.startswith("''", i):
                    i += 2; continue
                mode.pop()
            i += 1; continue
        if m == "dq":
            if c in "“”„":
                err("guillemet typographique double dans une chaîne \"…\" : la chaîne se termine ici !")
            if c == "`":
                i += 2; continue
            if c == '"':
                if src.startswith('""', i):
                    i += 2; continue
                mode.pop(); i += 1; continue
            if c == "$" and src.startswith("$(", i):
                stack.append(("SUB", line)); mode.append("sub"); i += 2; continue
            mvar = re.match(r"\$([A-Za-z_][A-Za-z0-9_]*):", src[i:])
            if mvar and mvar.group(1).lower() not in SCOPES:
                err(f"« ${mvar.group(1)}: » dans une chaîne : utilisez ${{{mvar.group(1)}}}: ou $($…)")
            i += 1; continue
        if m in ("hsq", "hdq"):
            term = "'@" if m == "hsq" else '"@'
            if c == "\n" and src.startswith(term, i + 1):
                line += 1
                mode.pop(); i += 3; continue
            if m == "hdq" and c == "$" and src.startswith("$(", i):
                stack.append(("SUB", line)); mode.append("sub"); i += 2; continue
            i += 1; continue
    if len(mode) > 1:
        err(f"chaîne ou bloc non fermé en fin de fichier (mode {mode[-1]})")
    for ch, ln in stack:
        err(f"« {ch} » jamais fermé", ln)
    return src

ps_files = sorted(root.rglob("*.ps1"))
sources = {}
for f in ps_files:
    sources[f] = scan(f)

# fonctions définies / appelées
defined = set()
for s in sources.values():
    defined |= set(re.findall(r"(?im)^\s*function\s+([A-Za-z]+-Cbc[A-Za-z]+)", s))
called = {}
for f, s in sources.items():
    code = re.sub(r"(?m)#.*$", "", s)
    for fn in re.findall(r"\b([A-Z][A-Za-z]+-Cbc[A-Za-z]+)\b", code):
        called.setdefault(fn, set()).add(f.name)
for fn, where in sorted(called.items()):
    if fn not in defined:
        errors.append(f"Fonction appelée mais jamais définie : {fn} (dans {', '.join(sorted(where))})")


# paramètres nommés utilisés dans les appels
params = {}
for s in sources.values():
    for m in re.finditer(r"(?im)^\s*function\s+([A-Za-z]+-Cbc[A-Za-z]+)\s*\{", s):
        body = s[m.end():]
        pm = re.match(r"\s*(?:#[^\n]*\n\s*)*param\s*\(", body, re.I)
        names_ = set()
        if pm:
            depth, j = 1, pm.end()
            while j < len(body) and depth:
                if body[j] == "(": depth += 1
                elif body[j] == ")": depth -= 1
                j += 1
            names_ = {x.lower() for x in re.findall(r"\$([A-Za-z_][A-Za-z0-9_]*)", body[pm.end():j])}
        params[m.group(1)] = names_
COMMON = {"erroraction", "warningaction", "verbose", "debug", "outvariable", "whatif"}
for f, s in sources.items():
    code = re.sub(r"(?m)^\s*#.*$", "", s)
    for m in re.finditer(r"\b([A-Z][A-Za-z]+-Cbc[A-Za-z]+)\b", code):
        fn = m.group(1)
        if fn not in params: continue
        start = m.end()
        prev = code[max(0, m.start() - 9):m.start()]
        if "function" in prev: continue
        depth, j, args = 0, start, ""
        while j < len(code):
            ch = code[j]
            if ch in "({[": depth += 1
            elif ch in ")}]":
                if depth == 0: break
                depth -= 1
            elif ch in "\n|;" and depth == 0:
                if ch == "\n" and code[j - 1] == "`": j += 1; continue
                break
            args += ch if depth == 0 else " "
            j += 1
        args = re.sub(r"'[^']*'|\"[^\"]*\"", " ", args)
        for pn in re.findall(r"(?:^|\s)-([A-Za-z]+)(?::|\b)", args):
            low = pn.lower()
            if low in COMMON or low in ("f", "eq", "ne", "match", "and", "or", "not", "gt", "lt", "ge", "le", "join", "split", "replace", "as", "is", "contains", "notmatch", "in", "notin", "like"):
                continue
            if low not in params[fn]:
                errors.append(f"{f.name} : {fn} appelé avec -{pn}, paramètre inexistant")

# éléments d'interface
ui_refs = set()
for f, s in sources.items():
    ui_refs |= set(re.findall(r"\$ui\.([A-Za-z][A-Za-z0-9_]*)", s))
    ui_refs |= set(re.findall(r"\$Global:Cbc\.UI\.([A-Za-z][A-Za-z0-9_]*)", s))
    ui_refs |= set(re.findall(r"\$ui\[\s*'([A-Za-z0-9_]+)'\s*\]", s))
    for lst in re.findall(r"foreach \(\$name in @\(([^)]*)\)\)", s):
        ui_refs |= set(re.findall(r"'([A-Za-z0-9_]+)'", lst))
methods = {"ContainsKey", "Keys", "Values", "Count", "Add", "Remove"}
pages = ["Home", "Info", "Apps", "Runtimes", "Optimize", "Drivers", "Tools", "Shortcuts", "Contact", "Logs"]
for p in pages:
    ui_refs |= {f"Nav{p}", f"Page{p}"}
for lvl in ["INFO", "WARN", "ERROR", "OK"]:
    ui_refs |= {f"LogFilter{lvl}", f"LogCount{lvl}"}
main = sources[root / "ClickByChris.ps1"]
ab = re.search(r"ActionButtons\s*=\s*@\(([^)]*)\)", main, re.S)
if ab:
    ui_refs |= set(re.findall(r"'([A-Za-z0-9_]+)'", ab.group(1)))
for r in sorted(ui_refs - methods):
    if r not in names:
        errors.append(f"Élément d'interface introuvable dans le XAML : {r}")

# ressources utilisées dans le code
res_refs = set()
for s in sources.values():
    res_refs |= set(re.findall(r"'((?:Ico|Grad)[A-Za-z]+)'", s))
    res_refs |= set(re.findall(r"Get-CbcResource\s+'([A-Za-z]+)'", s))
    res_refs |= set(re.findall(r"-Foreground\s+'([A-Za-z]+)'", s))
for r in sorted(res_refs):
    if r not in keys:
        errors.append(f"Ressource XAML introuvable : {r}")

# JSON
cfg = root / "config"
def load(name):
    try:
        return json.loads((cfg / name).read_text(encoding="utf-8"))
    except Exception as e:
        errors.append(f"JSON invalide {name} : {e}")
        return {}
settings, apps, runtimes, tweaks, structure, shortcuts, drivers = (
    load("settings.json"), load("apps.json"), load("runtimes.json"), load("tweaks.json"),
    load("structure.json"), load("shortcuts.json"), load("drivers.json"))
def need_key(k, where):
    if k and k not in keys:
        errors.append(f"{where} : ressource « {k} » inexistante")
ids = set()
for cat in apps.get("categories", []):
    need_key(cat.get("icon"), f"apps.json/{cat['name']}"); need_key(cat.get("gradient"), f"apps.json/{cat['name']}")
    for a in cat["apps"]:
        if a["id"] in ids: errors.append(f"apps.json : id en double {a['id']}")
        ids.add(a["id"])
        if not re.match(r"^([^.\s:]+(\.[^.\s]+)+|msstore:[0-9A-Z]{12})$", a["id"]): errors.append(f"apps.json : id suspect {a['id']}")
        if not a.get("desc"): errors.append(f"apps.json : description manquante pour {a['name']}")
trouble = load("troubleshoot.json")
for t in trouble.get("remote", []):
    need_key(t.get("icon"), f"troubleshoot.json/{t.get('id')}"); need_key(t.get("gradient"), f"troubleshoot.json/{t.get('id')}")
    if not re.match(r"^([^.\s:]+(\.[^.\s]+)+|msstore:[0-9A-Z]{12})$", t.get("package", "")): errors.append(f"troubleshoot.json : paquet suspect {t.get('package')}")
    _trouble_paths = globals().setdefault("_trouble_paths", [])
    _trouble_paths.extend((pth, f"troubleshoot.json/{t.get('id')}") for pth in t.get("paths", []))
    if not t.get("paths") and not t.get("appx"): errors.append(f"troubleshoot.json : {t.get('id')} sans moyen d'ouverture")
fix_ids = set()
for f in trouble.get("fixes", []):
    need_key(f.get("icon"), f"troubleshoot.json/{f.get('id')}"); need_key(f.get("gradient"), f"troubleshoot.json/{f.get('id')}")
    fix_ids.add(f.get("id"))
for f in trouble.get("features", []):
    if not f.get("features") and not f.get("script"): errors.append(f"troubleshoot.json : fonctionnalité {f.get('id')} vide")
# « Prêt en cas de panne » : chaque préparation du catalogue est gérée par Invoke-CbcReady (et inversement)
ready_ids = set()
for r in trouble.get("ready", []):
    need_key(r.get("icon"), f"troubleshoot.json/{r.get('id')}"); need_key(r.get("gradient"), f"troubleshoot.json/{r.get('id')}")
    for field in ("id", "name", "desc"):
        if not r.get(field): errors.append(f"troubleshoot.json/ready : « {field} » manquant")
    ready_ids.add(r.get("id"))
_rescue_src = root / "src" / "Engine" / "Rescue.ps1"
if _rescue_src.exists():
    _ready_body = _rescue_src.read_text(encoding="utf-8-sig").split("function Invoke-CbcReady", 1)[1].split("\nfunction ", 1)[0]
    _ready_engine = set(re.findall(r"^\s*'(\w+)'\s*\{", _ready_body, re.M))
    for missing in sorted(ready_ids - _ready_engine): errors.append(f"troubleshoot.json : préparation « {missing} » absente de Invoke-CbcReady")
    for extra in sorted(_ready_engine - ready_ids): errors.append(f"Invoke-CbcReady : préparation « {extra} » absente du catalogue")
_rescue = trouble.get("rescue", {})
if trouble.get("ready") and not (_rescue.get("intro") and _rescue.get("steps") and _rescue.get("recoveryDrive")):
    errors.append("troubleshoot.json : textes « rescue » (intro, steps, recoveryDrive) incomplets")
if trouble.get("ready") and not (root / "secours" / "SECOURS.cmd").exists():
    errors.append("secours/SECOURS.cmd manquant : la clé de secours ne peut pas être préparée")
for p in trouble.get("panels", []):
    need_key(p.get("icon"), f"troubleshoot.json/{p.get('name')}")
    if not p.get("file"): errors.append(f"troubleshoot.json : panneau sans fichier {p.get('name')}")
# chaque réparation du catalogue doit exister dans Invoke-CbcFix (et inversement)
_fix_src = (root / "src" / "Engine" / "Troubleshoot.ps1").read_text(encoding="utf-8-sig")
_engine_ids = set(re.findall(r"^\s*'(\w+)'\s*\{\s*\w+-Cbc\w+ -Name \$Name\s*\}", _fix_src, re.M))
for missing in sorted(fix_ids - _engine_ids): errors.append(f"troubleshoot.json : réparation « {missing} » absente de Invoke-CbcFix")
for extra in sorted(_engine_ids - fix_ids): errors.append(f"Invoke-CbcFix : réparation « {extra} » absente du catalogue")
_scripts = set(re.findall(r"^\s*'(\w+)'\s*\{", _fix_src.split("function Invoke-CbcFeatureScript", 1)[1].split("function Enable-CbcSshServer", 1)[0], re.M))
for f in trouble.get("features", []):
    if f.get("script") and f["script"] not in _scripts: errors.append(f"troubleshoot.json : script « {f['script']} » absent de Invoke-CbcFeatureScript")
rkeys = set()
for g in runtimes.get("groups", []):
    need_key(g.get("icon"), "runtimes.json"); need_key(g.get("gradient"), "runtimes.json")
    for it in g["items"]:
        if not it.get("ids") and not it.get("feature"): errors.append(f"runtimes.json : {it['name']} sans ids ni feature")
        k = it.get("key", "")
        if not re.match(r"^[a-z0-9]+$", k): errors.append(f"runtimes.json : clé « key » manquante ou invalide pour {it['name']}")
        elif k in rkeys: errors.append(f"runtimes.json : clé en double {k}")
        rkeys.add(k)
ACTIONS = {"registry": {"path", "name", "kind", "value"}, "service": {"name", "startup"}, "powerplan": {"scheme"},
           "command": {"file", "apply", "undo"}, "process": {"name"}, "appx": {"packages"}}
prof = {p["key"] for p in tweaks.get("profiles", [])}
for p in tweaks.get("profiles", []):
    need_key(p.get("icon"), "tweaks.json/profil"); need_key(p.get("gradient"), "tweaks.json/profil")
tids = set()
for t in tweaks.get("tweaks", []):
    if t["id"] in tids: errors.append(f"tweaks.json : id en double {t['id']}")
    tids.add(t["id"])
    if t["profile"] not in prof: errors.append(f"tweaks.json : profil inconnu {t['profile']}")
    for a in t["actions"]:
        req = ACTIONS.get(a["type"])
        if req is None: errors.append(f"tweaks.json : action inconnue {a['type']}"); continue
        miss = req - set(a)
        if miss: errors.append(f"tweaks.json/{t['id']} : champs manquants {miss}")
        if a["type"] == "registry":
            if not re.match(r"^HK(LM|CU):\\", a["path"]): errors.append(f"tweaks.json/{t['id']} : chemin registre invalide {a['path']}")
            if a["kind"] not in {"DWord", "String", "QWord", "ExpandString", "MultiString", "Binary"}: errors.append(f"tweaks.json/{t['id']} : type {a['kind']}")
        if a["type"] == "service" and a["startup"] not in {"Automatic", "Manual", "Disabled", "AutomaticDelayed"}:
            errors.append(f"tweaks.json/{t['id']} : démarrage {a['startup']}")
        if a["type"] == "powerplan" and not re.match(r"^(SCHEME_(MIN|MAX|BALANCED)|[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12})$", a["scheme"]):
            errors.append(f"tweaks.json/{t['id']} : plan d'alimentation inconnu {a['scheme']}")
        if "ifMissing" in a and a["type"] != "registry":
            errors.append(f"tweaks.json/{t['id']} : « ifMissing » réservé aux actions registre")
        # « check » : ce qui est lu pour savoir si le réglage est déjà en place (« Déjà activé »)
        chk = a.get("check")
        if chk is not None:
            creq = {"registry": {"path", "name", "kind", "value"}, "service": {"name", "startup"}}.get(chk.get("type"))
            if creq is None: errors.append(f"tweaks.json/{t['id']} : « check » de type inconnu {chk.get('type')}")
            elif creq - set(chk): errors.append(f"tweaks.json/{t['id']} : « check » incomplet {creq - set(chk)}")
            elif chk["type"] == "registry" and not re.match(r"^HK(LM|CU):\\", chk["path"]):
                errors.append(f"tweaks.json/{t['id']} : chemin registre invalide dans « check »")
    if "group" in t and not re.match(r"^[a-z]+$", str(t["group"])):
        errors.append(f"tweaks.json/{t['id']} : groupe invalide {t['group']}")
# Configs conseillées PC fixe / PC portable (carte « Optimisation intelligente »)
tweak_by_id = {t["id"]: t for t in tweaks.get("tweaks", [])}
cfg_keys = [c.get("key") for c in tweaks.get("pcConfigs", [])]
if sorted(cfg_keys) != ["desktop", "laptop"]:
    errors.append(f"tweaks.json : « pcConfigs » doit contenir exactement desktop et laptop (trouvé {cfg_keys})")
for c in tweaks.get("pcConfigs", []):
    where = f"tweaks.json/pcConfigs/{c.get('key')}"
    for field in ("name", "description", "why", "icon", "gradient"):
        if not c.get(field): errors.append(f"{where} : « {field} » manquant")
    need_key(c.get("icon"), where); need_key(c.get("gradient"), where)
    base = c.get("tweaks", [])
    if not base: errors.append(f"{where} : aucune optimisation")
    if len(base) != len(set(base)): errors.append(f"{where} : doublon dans tweaks")
    extras = c.get("extras", [])
    for e in extras:
        if e.get("id") not in tweak_by_id: errors.append(f"{where} : extra inconnu « {e.get('id')} »")
        if not isinstance(e.get("ramBelowGb"), (int, float)) or e["ramBelowGb"] <= 0: errors.append(f"{where} : « ramBelowGb » invalide pour {e.get('id')}")
        if not e.get("reason"): errors.append(f"{where} : raison manquante pour {e.get('id')}")
    groups = {}
    for tid in list(base) + [e.get("id") for e in extras]:
        tw = tweak_by_id.get(tid)
        if tw is None: errors.append(f"{where} : optimisation inconnue « {tid} »"); continue
        g = tw.get("group")
        if g and groups.setdefault(g, tid) != tid: errors.append(f"{where} : « {groups[g]} » et « {tid} » sont du même groupe {g}")
        if c.get("key") == "laptop" and tw.get("laptopWarning"): errors.append(f"{where} : « {tid} » est déconseillé sur portable")
        if tw.get("risk", "low") != "low" or tw.get("reversible", True) is False: errors.append(f"{where} : « {tid} » n'est pas un réglage sûr (risque faible et annulable)")
# Profils PC : chaque élément doit exister dans les catalogues (sinon il serait ignoré sans bruit)
profiles = load("profiles.json")
pids = set()
for p in profiles.get("profiles", []):
    where = f"profiles.json/{p.get('id')}"
    if not re.match(r"^[a-z0-9-]+$", p.get("id", "")): errors.append(f"{where} : id invalide")
    if p.get("id") in pids: errors.append(f"{where} : id en double")
    pids.add(p.get("id"))
    if not p.get("name") or len(p["name"]) > 60: errors.append(f"{where} : nom manquant ou trop long")
    if not p.get("description"): errors.append(f"{where} : description manquante")
    if not p.get("icon") or not p.get("gradient"): errors.append(f"{where} : icône ou dégradé manquant")
    need_key(p.get("icon"), where); need_key(p.get("gradient"), where)
    for field, known in (("apps", ids), ("runtimes", rkeys), ("tweaks", tids)):
        values = p.get(field, [])
        if len(values) != len(set(values)): errors.append(f"{where} : doublon dans {field}")
        for v in values:
            if v not in known: errors.append(f"{where} : {field} inconnu « {v} »")
    if not (p.get("apps") or p.get("runtimes") or p.get("tweaks")): errors.append(f"{where} : profil vide")
# Conseils : niveaux, textes, actions, et lien avec src/Engine/Advice.ps1
conseils = load("conseils.json")
levels = {"urgent", "conseil", "info", "unknown", "ok"}
placeholders = {"letter", "free", "size", "pct", "name", "names", "profiles", "date", "days", "os", "version", "state", "count", "ram", "gpu",
                "plan", "config", "total", "done", "todo", "when", "hz", "max"}
advice_fix_ids = {f.get("id") for f in trouble.get("fixes", [])}
main_src = (root / "ClickByChris.ps1").read_text(encoding="utf-8-sig") if (root / "ClickByChris.ps1").exists() else ""
m_pages = re.search(r"PageNames\s*=\s*@\(([^)]*)\)", main_src)
page_names = set(re.findall(r"'([^']+)'", m_pages.group(1))) if m_pages else set()
cids = set()
for c in conseils.get("checks", []):
    where = f"conseils.json/{c.get('id')}"
    if not re.match(r"^[a-z0-9-]+$", c.get("id", "")): errors.append(f"{where} : id invalide")
    if c.get("id") in cids: errors.append(f"{where} : id en double")
    cids.add(c.get("id"))
    if c.get("level") not in levels: errors.append(f"{where} : niveau inconnu « {c.get('level')} »")
    for field in ("title", "why", "tag"):
        if not c.get(field): errors.append(f"{where} : « {field} » manquant")
    if c.get("level") in ("urgent", "conseil", "info") and not c.get("fact"):
        errors.append(f"{where} : « fact » manquant (version courte pour les demandes d'aide)")
    for field in ("title", "why", "fact"):
        for ph in re.findall(r"\{(\w+)\}", c.get(field, "")):
            if ph not in placeholders: errors.append(f"{where} : valeur inconnue {{{ph}}} dans {field}")
    a = c.get("action")
    if a:
        kind, target = a.get("type"), a.get("target", "")
        if not a.get("label"): errors.append(f"{where} : action sans libellé")
        if kind == "fix" and target not in advice_fix_ids: errors.append(f"{where} : réparation inconnue « {target} »")
        elif kind == "ready" and target not in {r.get("id") for r in trouble.get("ready", [])}: errors.append(f"{where} : préparation inconnue « {target} »")
        elif kind == "url" and not re.match(r"^https://[\w.-]+(/\S*)?$", target): errors.append(f"{where} : adresse invalide « {target} » (https seulement)")
        elif kind == "page" and page_names and target not in page_names: errors.append(f"{where} : page inconnue « {target} »")
        elif kind == "settings" and not target.startswith("ms-settings:"): errors.append(f"{where} : page des Paramètres invalide « {target} »")
        elif kind == "run" and not re.match(r"^[a-z0-9]+\.(msc|cpl|exe)$", target): errors.append(f"{where} : outil Windows invalide « {target} »")
        elif kind not in ("fix", "ready", "page", "settings", "run", "restore", "url"): errors.append(f"{where} : type d'action inconnu « {kind} »")
for k, v in conseils.get("thresholds", {}).items():
    if not isinstance(v, (int, float)): errors.append(f"conseils.json : seuil {k} non numérique")
advice_src = root / "src" / "Engine" / "Advice.ps1"
if advice_src.exists():
    used = set(re.findall(r"Add-CbcAdviceItem \$list \$Catalog '([a-z0-9-]+)'", advice_src.read_text(encoding="utf-8-sig")))
    for u in sorted(used - cids): errors.append(f"Advice.ps1 : conseil « {u} » absent de conseils.json")
    for u in sorted(cids - used): errors.append(f"conseils.json : conseil « {u} » jamais utilisé par Advice.ps1")
# Pourquoi mon PC a planté ? : codes d'écran bleu, causes et liste « à vérifier » (config/plantages.json)
def check_action(a, where):
    kind, target = a.get("type"), a.get("target", "")
    if not a.get("label"): errors.append(f"{where} : action sans libellé")
    if kind == "fix" and target not in advice_fix_ids: errors.append(f"{where} : réparation inconnue « {target} »")
    elif kind == "page" and page_names and target not in page_names: errors.append(f"{where} : page inconnue « {target} »")
    elif kind == "settings" and not target.startswith("ms-settings:"): errors.append(f"{where} : page des Paramètres invalide « {target} »")
    elif kind == "run" and not re.match(r"^[a-z0-9]+\.(msc|cpl|exe)$", target): errors.append(f"{where} : outil Windows invalide « {target} »")
    elif kind not in ("fix", "page", "settings", "run", "restore"): errors.append(f"{where} : type d'action inconnu « {kind} »")
crash = load("plantages.json")
if not isinstance(crash.get("days"), int) or crash["days"] <= 0: errors.append("plantages.json : « days » doit être un entier positif")
crash_cats = crash.get("categories", {})
for needed in ("disque", "materiel", "memoire", "systeme", "graphique", "pilote", "alimentation", "coupure", "inconnu", "maj", "application", "demarrage", "verifier"):
    if needed not in crash_cats: errors.append(f"plantages.json : catégorie « {needed} » manquante (utilisée par Crash.ps1)")
for name, cat in crash_cats.items():
    where = f"plantages.json/categories/{name}"
    if not isinstance(cat.get("weight"), (int, float)): errors.append(f"{where} : « weight » non numérique")
    for field in ("title", "advice"):
        if not cat.get(field): errors.append(f"{where} : « {field} » manquant")
    if cat.get("action"): check_action(cat["action"], where)
seen_codes = set()
for c in crash.get("codes", []):
    where = f"plantages.json/codes/{c.get('code')}"
    if not re.match(r"^0x[0-9A-F]{8}$", c.get("code", "")): errors.append(f"{where} : code au format 0x0000009F attendu")
    if c.get("code") in seen_codes: errors.append(f"{where} : code en double")
    seen_codes.add(c.get("code"))
    if c.get("category") not in crash_cats: errors.append(f"{where} : catégorie inconnue « {c.get('category')} »")
    for field in ("name", "text"):
        if not c.get(field): errors.append(f"{where} : « {field} » manquant")
for i, step in enumerate(crash.get("afterRepair", []), 1):
    where = f"plantages.json/afterRepair/{i}"
    if not step.get("text"): errors.append(f"{where} : « text » manquant")
    if step.get("action"): check_action(step["action"], where)
_crash_src = root / "src" / "Engine" / "Crash.ps1"
if _crash_src.exists():
    for cat in sorted(set(re.findall(r"-Category '([a-z]+)'", _crash_src.read_text(encoding="utf-8-sig"))) - set(crash_cats)):
        errors.append(f"Crash.ps1 : catégorie « {cat} » absente de plantages.json")
# Client autonome : « Que voulez-vous faire ? », guide de démarrage, mode Simple (config/guide.json)
guide = load("guide.json")
_main_src = (root / "ClickByChris.ps1").read_text(encoding="utf-8-sig") if (root / "ClickByChris.ps1").exists() else ""
_m = re.search(r"PageNames\s*=\s*@\(([^)]*)\)", _main_src)
_pages = set(re.findall(r"'([^']+)'", _m.group(1))) if _m else set()
if not guide.get("quick"): errors.append("guide.json : liste « quick » vide")
for i, q in enumerate(guide.get("quick", []), 1):
    where = f"guide.json/quick/{i}"
    for field in ("title", "text", "icon", "gradient", "page"):
        if not q.get(field): errors.append(f"{where} : « {field} » manquant")
    need_key(q.get("icon"), where); need_key(q.get("gradient"), where)
    if _pages and q.get("page") not in _pages: errors.append(f"{where} : page inconnue « {q.get('page')} »")
if not guide.get("tutorial"): errors.append("guide.json : liste « tutorial » vide")
for i, t in enumerate(guide.get("tutorial", []), 1):
    where = f"guide.json/tutorial/{i}"
    for field in ("title", "text"):
        if not t.get(field): errors.append(f"{where} : « {field} » manquant")
    if t.get("target") and t["target"] not in names: errors.append(f"{where} : élément d'interface introuvable « {t['target']} »")
    if t.get("page") and _pages and t["page"] not in _pages: errors.append(f"{where} : page inconnue « {t['page']} »")
simple = guide.get("simpleMode", {})
if simple.get("default") not in ("simple", "expert"): errors.append("guide.json : simpleMode.default doit valoir simple ou expert")
for pg in simple.get("pages", []):
    if _pages and pg not in _pages: errors.append(f"guide.json/simpleMode : page inconnue « {pg} »")
for pg in ("Welcome", "Home", "Contact"):
    if pg not in simple.get("pages", []): errors.append(f"guide.json/simpleMode : la page « {pg} » doit rester visible")
for b in simple.get("actions", []):
    if b not in names: errors.append(f"guide.json/simpleMode : bouton introuvable « {b} »")
for t in guide.get("tutorial", []):
    if t.get("target", "").startswith("Nav") and t["target"] not in ("NavScroll", "NavPanel") and t["target"][3:] not in simple.get("pages", []):
        errors.append(f"guide.json/tutorial : « {t['target']} » est masqué en mode Simple")

# Mon matériel : familles de cartes graphiques, sockets (config/materiel.json)
hardware = load("materiel.json")
for i, f in enumerate(hardware.get("gpuFamilies", []), 1):
    where = f"materiel.json/gpuFamilies/{i}"
    try: re.compile(f.get("match", ""))
    except re.error as e: errors.append(f"{where} : expression invalide ({e})")
    if not f.get("match") or not f.get("label") or not f.get("features"): errors.append(f"{where} : match, label et features obligatoires")
for i, sk in enumerate(hardware.get("sockets", []), 1):
    where = f"materiel.json/sockets/{i}"
    try: re.compile(sk.get("match", ""))
    except re.error as e: errors.append(f"{where} : expression invalide ({e})")
    if not sk.get("text"): errors.append(f"{where} : « text » manquant")
if not hardware.get("upgrade"): errors.append("materiel.json : texte « upgrade » manquant")
if not all(isinstance(x, str) and x for x in hardware.get("checklist", [])): errors.append("materiel.json : « checklist » doit être une liste de textes")
roots = {r["key"] for r in structure.get("roots", [])}
for l in structure.get("links", []):
    if l["root"] not in roots: errors.append(f"structure.json : racine inconnue {l['root']}")
    if l["type"] == "folder" and l.get("target") not in roots: errors.append("structure.json : cible de dossier inconnue")
TOK = {"{Desktop}", "{ProgramFiles}", "{ProgramFilesX86}", "{LocalAppData}", "{AppData}", "{ProgramData}", "{Programs}",
       "{CommonPrograms}", "{UserProfile}", "{SystemDrive}"}
def check_tokens(text, where):
    for tok in re.findall(r"\{[A-Za-z0-9]+\}", text):
        if tok not in TOK: errors.append(f"{where} : jeton de chemin inconnu {tok}")
for _pth, _where in globals().get("_trouble_paths", []): check_tokens(_pth, _where)
for cat in shortcuts.get("categories", []):
    need_key(cat.get("icon"), "shortcuts.json"); need_key(cat.get("gradient"), "shortcuts.json")
    for a in cat["apps"]:
        if not a.get("targets") and not a.get("links"): errors.append(f"shortcuts.json : {a['name']} sans cible")
        for t in a.get("targets", []) + a.get("links", []): check_tokens(t, f"shortcuts.json/{a['name']}")
for cat in apps.get("categories", []):
    for a in cat["apps"]:
        if a.get("detect"): check_tokens(a["detect"], f"apps.json/{a['name']}")
for k, v in settings.get("paths", {}).items(): check_tokens(v, f"settings.json/{k}")
for v in drivers.get("vendors", []):
    need_key(v.get("icon"), "drivers.json"); need_key(v.get("gradient"), "drivers.json")
for r in settings.get("resources", []): need_key(r.get("icon"), "settings.json/resources")
for q in settings.get("quickTools", []): need_key(q.get("icon"), "settings.json/quickTools")

print(f"Fichiers PowerShell : {len(ps_files)}  |  fonctions Cbc définies : {len(defined)}  |  appelées : {len(called)}")
print(f"Références interface : {len(ui_refs - methods)}  |  ressources : {len(res_refs)}")
unused = sorted(defined - set(called))
if unused:
    print("Fonctions définies mais jamais appelées (info) :", ", ".join(unused))
if errors:
    print(f"\n{len(errors)} PROBLÈME(S) :")
    for e in errors:
        print("  -", e)
    sys.exit(1)
print("PowerShell + JSON OK")
