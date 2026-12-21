#!/usr/bin/env python3
"""Vérifications statiques du XAML assemblé (pas de WPF sous Linux).

- assemble MainWindow.xaml + Theme.xaml + Pages/*.xaml comme le fait le chargeur PowerShell
- XML bien formé
- {StaticResource X} : clé définie AVANT l'usage
- x:Name uniques (hors modèles)
- types d'éléments connus, attributs suspects
- géométries (mini-langage WPF) valides
Usage : python3 check_xaml.py <racine_projet> [dossier_de_sortie]
"""
import re
import sys
from pathlib import Path
from lxml import etree

root = Path(sys.argv[1])
out = Path(sys.argv[2]) if len(sys.argv) > 2 else root.parent
out.mkdir(parents=True, exist_ok=True)
ui = root / "src" / "UI"
_names = re.search(r"PageNames\s*=\s*@\(([^)]*)\)", (root / "ClickByChris.ps1").read_text(encoding="utf-8-sig"))
PAGES = re.findall(r"'(\w+)'", _names.group(1))

def read(p):
    return p.read_text(encoding="utf-8-sig")

xaml = read(ui / "MainWindow.xaml").replace("<!--THEME-->", read(ui / "Theme.xaml"))
for p in PAGES:
    tag = f"<!--PAGE:{p}-->"
    assert tag in xaml, f"placeholder manquant {tag}"
    xaml = xaml.replace(tag, read(ui / "Pages" / f"{p}.xaml"))
assert "<!--PAGE:" not in xaml, "emplacement de page sans page correspondante dans PageNames"
(out / "assembled.xaml").write_text(xaml, encoding="utf-8")

errors = []
try:
    doc = etree.fromstring(xaml.encode("utf-8"))
except etree.XMLSyntaxError as e:
    print("XML INVALIDE :", e)
    sys.exit(1)

XNS = "http://schemas.microsoft.com/winfx/2006/xaml"
PNS = "http://schemas.microsoft.com/winfx/2006/xaml/presentation"

KNOWN = set("""Window Grid Border StackPanel DockPanel WrapPanel UniformGrid Canvas ScrollViewer TextBlock Image Button
RadioButton CheckBox ToggleButton TextBox ListBox ListBoxItem ItemsControl ProgressBar ContentControl ContentPresenter
Viewbox Path Ellipse Rectangle Track Thumb ScrollBar ToolTip ResourceDictionary SolidColorBrush LinearGradientBrush
RadialGradientBrush GradientStop Geometry Style Setter Trigger DataTrigger ControlTemplate DataTemplate
DropShadowEffect ColumnDefinition RowDefinition RotateTransform ScaleTransform TranslateTransform TransformGroup
Run""".split())

PROPERTY_ELEMENT = re.compile(r"^[A-Za-z]+\.[A-Za-z]+$")
PANELS_NO_PADDING = {"Grid", "StackPanel", "WrapPanel", "UniformGrid", "Canvas", "DockPanel"}
BAD_ATTRS = {"Spacing", "RowSpacing", "ColumnSpacing", "BoxShadow", "PlaceholderText", "Placeholder", "IsVisible", "CornerRadius"}
CORNER_OK = {"Border"}

defined_keys = {}
order = {}
for i, el in enumerate(doc.iter()):
    order[el] = i

def local(tag):
    return tag.split("}")[-1] if isinstance(tag, str) else None

def in_template(el):
    p = el.getparent()
    while p is not None:
        if local(p.tag) in ("ControlTemplate", "DataTemplate"):
            return True
        p = p.getparent()
    return False

# clés de ressources
for el in doc.iter():
    if not isinstance(el.tag, str):
        continue
    k = el.get(f"{{{XNS}}}Key")
    if k:
        if k in defined_keys:
            errors.append(f"Clé en double : {k}")
        defined_keys[k] = order[el]

# références StaticResource / DynamicResource
ref_re = re.compile(r"\{(StaticResource|DynamicResource)\s+([A-Za-z0-9_]+)\}")
used_keys = set()
for el in doc.iter():
    if not isinstance(el.tag, str):
        continue
    for attr, val in el.attrib.items():
        for kind, key in ref_re.findall(val):
            used_keys.add(key)
            if key not in defined_keys:
                errors.append(f"Ressource introuvable : {key} (sur <{local(el.tag)}> {local(attr)})")
            elif kind == "StaticResource" and defined_keys[key] > order[el]:
                errors.append(f"Ressource utilisée avant d'être définie : {key}")

# noms
names = {}
for el in doc.iter():
    if not isinstance(el.tag, str):
        continue
    n = el.get(f"{{{XNS}}}Name") or el.get("Name")
    if n and not in_template(el):
        if n in names:
            errors.append(f"x:Name en double : {n}")
        names[n] = local(el.tag)

# types et attributs
for el in doc.iter():
    if not isinstance(el.tag, str):
        continue
    t = local(el.tag)
    if PROPERTY_ELEMENT.match(t):
        continue
    if t not in KNOWN:
        errors.append(f"Type d'élément inconnu (à vérifier) : {t}")
    for attr in el.attrib:
        a = local(attr)
        if a in BAD_ATTRS and not (a == "CornerRadius" and t in CORNER_OK):
            errors.append(f"Attribut suspect {a} sur <{t}>")
        if a == "Padding" and t in PANELS_NO_PADDING:
            errors.append(f"Padding n'existe pas sur <{t}>")
        if a == "Text" and t in ("Button", "RadioButton", "CheckBox", "ToggleButton"):
            errors.append(f"Text n'existe pas sur <{t}> (utiliser Content)")
    # Setter Property=... TargetName dans Style (hors template) interdit
    if t == "Setter" and el.get("TargetName"):
        p = el.getparent()
        while p is not None and local(p.tag) not in ("ControlTemplate", "DataTemplate", "Style"):
            p = p.getparent()
        if p is not None and local(p.tag) == "Style":
            errors.append("Setter avec TargetName dans un Style (interdit hors modèle)")

# géométries
CMD_ARGS = {"M": 2, "L": 2, "H": 1, "V": 1, "C": 6, "S": 4, "Q": 4, "T": 2, "A": 7, "Z": 0}
tok_re = re.compile(r"[MLHVCSQTAZmlhvcsqtaz]|[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?")

def check_geom(key, data):
    s = data.strip()
    toks = tok_re.findall(s)
    leftover = tok_re.sub("", s).replace(",", "").strip()
    if leftover:
        return f"caractères inattendus « {leftover[:20]} »"
    if not toks or toks[0] not in "Mm":
        return "doit commencer par M"
    i = 0
    cmd = None
    while i < len(toks):
        t = toks[i]
        if t.isalpha():
            cmd = t.upper()
            i += 1
            if cmd == "Z":
                continue
            n = CMD_ARGS[cmd]
            if i + n > len(toks) or any(x.isalpha() for x in toks[i:i + n]):
                return f"arguments manquants après {t}"
            i += n
        else:
            if cmd is None or cmd == "Z":
                return "nombre sans commande"
            n = CMD_ARGS[cmd]
            if i + n > len(toks) or any(x.isalpha() for x in toks[i:i + n]):
                return f"répétition incomplète de {cmd}"
            i += n
    return None

geom_count = 0
for el in doc.iter():
    if isinstance(el.tag, str) and local(el.tag) == "Geometry":
        geom_count += 1
        err = check_geom(el.get(f"{{{XNS}}}Key"), el.text or "")
        if err:
            errors.append(f"Géométrie {el.get(f'{{{XNS}}}Key')} invalide : {err}")
    if isinstance(el.tag, str) and local(el.tag) == "Path" and el.get("Data") and not el.get("Data").startswith("{"):
        err = check_geom("Path", el.get("Data"))
        if err:
            errors.append(f"Path Data invalide : {err}")

unused = sorted(k for k in defined_keys if k not in used_keys)
(out / "xaml_names.txt").write_text("\n".join(sorted(names)), encoding="utf-8")
(out / "xaml_keys.txt").write_text("\n".join(sorted(defined_keys)), encoding="utf-8")

print(f"Éléments : {len(order)}  |  clés : {len(defined_keys)}  |  noms : {len(names)}  |  géométries : {geom_count}")
print("Clés non utilisées dans le XAML (peuvent servir au code) :", ", ".join(unused) or "aucune")
if errors:
    print(f"\n{len(errors)} PROBLÈME(S) :")
    for e in errors:
        print("  -", e)
    sys.exit(1)
print("XAML OK")
