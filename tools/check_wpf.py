#!/usr/bin/env python3
"""Propriétés WPF inexistantes et valeurs d'énumération invalides dans le PowerShell.

PowerShell n'échoue qu'à l'exécution (« La propriété X est introuvable dans cet objet »).
Le type de chaque variable est suivi dans l'ordre du code : New-Object, fonctions
New-Cbc* (type de retour déduit automatiquement), éléments nommés du XAML ($ui.Nom).
Usage : python3 -I check_wpf.py <racine_projet> <assembled.xaml>
"""
import importlib.util
import re
import sys
from pathlib import Path

from lxml import etree

spec = importlib.util.spec_from_file_location('cr', str(Path(__file__).with_name('check_runtime.py')))
cr = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cr)

root = Path(sys.argv[1])
xaml = Path(sys.argv[2])

H = {
    'DependencyObject': (None, ''),
    'UIElement': ('DependencyObject', 'AllowDrop BitmapEffect CacheMode Clip ClipToBounds Effect Focusable IsEnabled IsHitTestVisible IsManipulationEnabled Opacity OpacityMask RenderTransform RenderTransformOrigin SnapsToDevicePixels Uid Visibility IsMouseOver IsFocused IsVisible IsKeyboardFocused IsKeyboardFocusWithin DesiredSize RenderSize Dispatcher InputBindings CommandBindings'),
    'FrameworkElement': ('UIElement', 'ActualHeight ActualWidth BindingGroup ContextMenu Cursor DataContext FlowDirection FocusVisualStyle ForceCursor Height HorizontalAlignment InputScope Language LayoutTransform Margin MaxHeight MaxWidth MinHeight MinWidth Name OverridesDefaultStyle Parent Resources Style Tag TemplatedParent ToolTip Triggers UseLayoutRounding VerticalAlignment Width IsLoaded IsInitialized'),
    'Control': ('FrameworkElement', 'Background BorderBrush BorderThickness FontFamily FontSize FontStretch FontStyle FontWeight Foreground HorizontalContentAlignment IsTabStop Padding TabIndex Template VerticalContentAlignment'),
    'ContentControl': ('Control', 'Content ContentStringFormat ContentTemplate ContentTemplateSelector HasContent'),
    'ButtonBase': ('ContentControl', 'ClickMode Command CommandParameter CommandTarget IsPressed'),
    'Button': ('ButtonBase', 'IsCancel IsDefault'),
    'ToggleButton': ('ButtonBase', 'IsChecked IsThreeState'),
    'CheckBox': ('ToggleButton', ''),
    'RadioButton': ('ToggleButton', 'GroupName'),
    'Label': ('ContentControl', 'Target'),
    'ToolTip': ('ContentControl', 'Placement PlacementTarget HorizontalOffset VerticalOffset IsOpen HasDropShadow StaysOpen PlacementRectangle'),
    'ScrollViewer': ('ContentControl', 'CanContentScroll HorizontalScrollBarVisibility VerticalScrollBarVisibility PanningMode IsDeferredScrollingEnabled HorizontalOffset VerticalOffset ExtentHeight ExtentWidth ViewportHeight ViewportWidth ScrollableHeight ScrollableWidth'),
    'Window': ('ContentControl', 'AllowsTransparency DialogResult Icon Left Owner ResizeMode ShowActivated ShowInTaskbar SizeToContent TaskbarItemInfo Title Top Topmost WindowStartupLocation WindowState WindowStyle IsActive RestoreBounds OwnedWindows'),
    'ListBoxItem': ('ContentControl', 'IsSelected'),
    'ItemsControl': ('Control', 'AlternationCount DisplayMemberPath GroupStyle GroupStyleSelector IsGrouping IsTextSearchEnabled IsTextSearchCaseSensitive ItemBindingGroup ItemContainerStyle ItemContainerStyleSelector Items ItemsPanel ItemsSource ItemStringFormat ItemTemplate ItemTemplateSelector HasItems ItemContainerGenerator'),
    'Selector': ('ItemsControl', 'IsSynchronizedWithCurrentItem SelectedIndex SelectedItem SelectedValue SelectedValuePath'),
    'ListBox': ('Selector', 'SelectionMode SelectedItems'),
    'ComboBox': ('Selector', 'IsDropDownOpen IsEditable IsReadOnly MaxDropDownHeight Text StaysOpenOnEdit SelectionBoxItem'),
    'TextBoxBase': ('Control', 'AcceptsReturn AcceptsTab AutoWordSelection CaretBrush HorizontalScrollBarVisibility IsReadOnly IsReadOnlyCaretVisible IsUndoEnabled SelectionBrush SelectionOpacity SpellCheck UndoLimit VerticalScrollBarVisibility IsInactiveSelectionHighlightEnabled SelectionTextBrush'),
    'TextBox': ('TextBoxBase', 'CaretIndex CharacterCasing MaxLength MaxLines MinLines SelectedText SelectionLength SelectionStart Text TextAlignment TextDecorations TextWrapping LineCount'),
    'RangeBase': ('Control', 'LargeChange Maximum Minimum SmallChange Value'),
    'ProgressBar': ('RangeBase', 'IsIndeterminate Orientation'),
    'Track': ('FrameworkElement', 'Maximum Minimum Value Orientation ViewportSize IsDirectionReversed Thumb DecreaseRepeatButton IncreaseRepeatButton'),
    'Panel': ('FrameworkElement', 'Background Children IsItemsHost'),
    'StackPanel': ('Panel', 'Orientation CanHorizontallyScroll CanVerticallyScroll ScrollOwner'),
    'WrapPanel': ('Panel', 'ItemHeight ItemWidth Orientation'),
    'DockPanel': ('Panel', 'LastChildFill'),
    'Grid': ('Panel', 'ShowGridLines ColumnDefinitions RowDefinitions'),
    'UniformGrid': ('Panel', 'Columns FirstColumn Rows'),
    'Canvas': ('Panel', ''),
    'Decorator': ('FrameworkElement', 'Child'),
    'Border': ('Decorator', 'Background BorderBrush BorderThickness CornerRadius Padding'),
    'Viewbox': ('Decorator', 'Stretch StretchDirection'),
    'TextBlock': ('FrameworkElement', 'Background BaselineOffset FontFamily FontSize FontStretch FontStyle FontWeight Foreground Inlines IsHyphenationEnabled LineHeight LineStackingStrategy Padding Text TextAlignment TextDecorations TextEffects TextTrimming TextWrapping'),
    'Image': ('FrameworkElement', 'Source Stretch StretchDirection'),
    'Shape': ('FrameworkElement', 'Fill Stretch Stroke StrokeDashArray StrokeDashCap StrokeDashOffset StrokeEndLineCap StrokeLineJoin StrokeMiterLimit StrokeStartLineCap StrokeThickness'),
    'Ellipse': ('Shape', ''), 'Rectangle': ('Shape', 'RadiusX RadiusY'),
    'Path': ('Shape', 'Data'), 'Line': ('Shape', 'X1 X2 Y1 Y2'),
    'ContentPresenter': ('FrameworkElement', 'Content ContentTemplate ContentSource RecognizesAccessKey ContentStringFormat ContentTemplateSelector'),
    'Separator': ('Control', ''),
    'Popup': ('FrameworkElement', 'Child IsOpen Placement PlacementTarget AllowsTransparency StaysOpen PopupAnimation HorizontalOffset VerticalOffset'),
    'FrameworkContentElement': ('DependencyObject', 'Cursor DataContext Name Style Tag ToolTip Language Resources FocusVisualStyle ForceCursor ContextMenu OverridesDefaultStyle BindingGroup InputScope Parent IsEnabled Focusable'),
    'TextElement': ('FrameworkContentElement', 'Background FontFamily FontSize FontStretch FontStyle FontWeight Foreground TextEffects'),
    'Inline': ('TextElement', 'BaselineAlignment FlowDirection TextDecorations'),
    'Run': ('Inline', 'Text'), 'Span': ('Inline', 'Inlines'),
    'Hyperlink': ('Span', 'Command CommandParameter CommandTarget NavigateUri TargetName'),
    'Bold': ('Span', ''), 'Italic': ('Span', ''), 'Underline': ('Span', ''), 'LineBreak': ('Inline', ''),
    'ColumnDefinition': ('DependencyObject', 'Width MinWidth MaxWidth SharedSizeGroup ActualWidth'),
    'RowDefinition': ('DependencyObject', 'Height MinHeight MaxHeight SharedSizeGroup ActualHeight'),
    'DispatcherTimer': (None, 'Interval IsEnabled Tag Dispatcher'),
    'SolidColorBrush': (None, 'Color Opacity Transform RelativeTransform'),
    'DropShadowEffect': (None, 'BlurRadius Color Direction Opacity ShadowDepth RenderingBias'),
    'BitmapImage': (None, 'UriSource CacheOption DecodePixelWidth DecodePixelHeight CreateOptions StreamSource BaseUri'),
    'WindowChrome': (None, 'CaptionHeight CornerRadius GlassFrameThickness NonClientFrameEdges ResizeBorderThickness UseAeroCaptionButtons'),
}
PROPS = {}


def props(t):
    if t in PROPS:
        return PROPS[t]
    parent, own = H[t]
    res = {p.lower() for p in own.split()}
    if parent:
        res |= props(parent)
    PROPS[t] = res
    return res


ENUMS = {
    'horizontalalignment': 'left center right stretch', 'horizontalcontentalignment': 'left center right stretch',
    'verticalalignment': 'top center bottom stretch', 'verticalcontentalignment': 'top center bottom stretch',
    'visibility': 'visible hidden collapsed', 'orientation': 'horizontal vertical',
    'textwrapping': 'nowrap wrap wrapwithoverflow', 'texttrimming': 'none characterellipsis wordellipsis',
    'textalignment': 'left right center justify', 'stretch': 'none fill uniform uniformtofill',
    'windowstate': 'normal minimized maximized', 'resizemode': 'noresize canminimize canresize canresizewithgrip',
    'windowstyle': 'none singleborderwindow threedborderwindow toolwindow',
    'horizontalscrollbarvisibility': 'disabled auto hidden visible', 'verticalscrollbarvisibility': 'disabled auto hidden visible',
    'fontweight': 'thin extralight ultralight light normal regular medium demibold semibold bold extrabold ultrabold black heavy extrablack ultrablack',
    'fontstyle': 'normal italic oblique', 'flowdirection': 'lefttoright righttoleft',
    'windowstartuplocation': 'manual centerscreen centerowner', 'sizetocontent': 'manual width height widthandheight',
    'selectionmode': 'single multiple extended', 'clickmode': 'release press hover',
    'cursor': 'hand arrow wait ibeam no sizeall sizens sizewe sizenwse sizenesw cross help appstarting none pen uparrow scrollall',
}
ENUMS = {k: set(v.split()) for k, v in ENUMS.items()}
FONT_WEIGHTS = {w.lower() for w in 'Thin ExtraLight UltraLight Light Normal Regular Medium DemiBold SemiBold Bold ExtraBold UltraBold Black Heavy ExtraBlack UltraBlack'.split()}

# Éléments nommés du XAML
X = '{http://schemas.microsoft.com/winfx/2006/xaml}Name'
UI = {}
for el in etree.parse(str(xaml)).iter():
    if isinstance(el.tag, str):
        n = el.get(X) or el.get('Name')
        if n:
            UI[n.lower()] = etree.QName(el).localname
UI_TYPE = {k: (v if v in H else None) for k, v in UI.items()}

report = []
returns = {}       # fonction -> type (str) ou dict clé -> type


def rhs_type(rhs, orig_rhs, env):
    rhs = rhs.strip()
    m = re.match(r'New-Object\s+(?:-TypeName\s+)?([\w.]+)', rhs, re.I)
    if m:
        t = m.group(1).split('.')[-1]
        return t if t in H else None
    m = re.match(r'\(?\s*([A-Z][a-z]+-Cbc\w+)', rhs)
    if m:
        return returns.get(m.group(1).lower())
    m = re.match(r'\$(?:ui|Global:Cbc\.UI)\.(\w+)\s*$', rhs, re.I)
    if m:
        return UI_TYPE.get(m.group(1).lower())
    m = re.match(r"\$(?:ui|Global:Cbc\.UI)\[\s*'(\w+)'\s*\]\s*$", orig_rhs.strip(), re.I)
    if m:
        return UI_TYPE.get(m.group(1).lower())
    if re.match(r'\$Global:Cbc\.Window\s*$', rhs, re.I):
        return 'Window'
    m = re.match(r'\$(\w+)\s*$', rhs)
    if m:
        return env.get(m.group(1).lower())
    m = re.match(r'@\{(.*)\}\s*$', rhs)
    if m:
        d = {}
        for part in re.split(r';', m.group(1)):
            km = re.match(r'\s*(\w+)\s*=\s*\$(\w+)\s*$', part)
            if km and isinstance(env.get(km.group(2).lower()), str):
                d[km.group(1).lower()] = env[km.group(2).lower()]
        return d or None
    return None


def check_member(t, member, label, ln, what, value=None):
    if not isinstance(t, str) or t not in H:
        return
    if member.lower() not in props(t):
        report.append(f'PROP    {label}:{ln}: {what} : la propriété « {member} » n\'existe pas sur {t}')
        return
    if value is not None and member.lower() in ENUMS:
        v = value.strip()
        vm = re.match(r"^'([^']*)'$", v)
        if vm and vm.group(1).lower() not in ENUMS[member.lower()]:
            report.append(f'ENUM    {label}:{ln}: {what} = \'{vm.group(1)}\' : valeur invalide pour {member}')


def analyze(name, code, orig, base, label, collect):
    env = {}
    uses_ui = bool(re.search(r'\$ui\s*=\s*\$Global:Cbc\.UI\b', code, re.I))
    events = []
    for m in re.finditer(r'(?<![\w:$.])\$(\w+)[ \t]*=(?!=)[ \t]*([^\n;]*)', code):
        events.append((m.start(), 'assign', m))
    for m in re.finditer(r'foreach\s*\(\s*\$(\w+)\s+in\b', code, re.I):
        events.append((m.start(), 'loop', m))
    for m in re.finditer(r'(?<![\w:$.])\$(\w+)((?:\.\w+)+)[ \t]*(=(?!=)[ \t]*[^\n;]*)?', code):
        events.append((m.start(), 'member', m))
    for m in re.finditer(r'\$Global:Cbc\.UI((?:\.\w+)+)[ \t]*(=(?!=)[ \t]*[^\n;]*)?', code, re.I):
        events.append((m.start(), 'uimember', m))
    for pos, kind, m in sorted(events, key=lambda e: e[0]):
        ln = code.count('\n', 0, pos) + base
        if kind == 'assign':
            var = m.group(1).lower()
            if var in ('null',):
                continue
            o = orig[m.start(2):m.end(2)]
            env[var] = rhs_type(m.group(2), o, env)
        elif kind == 'loop':
            env[m.group(1).lower()] = None
        elif kind == 'member':
            var = m.group(1).lower()
            chain = m.group(2).split('.')[1:]
            setter = m.group(3)
            value = orig[m.start(3) + 1:m.end(3)] if setter else None
            followed_by_call = code[m.end(2):m.end(2) + 1] == '(' and not setter
            if var == 'ui' and uses_ui:
                t = UI_TYPE.get(chain[0].lower())
                chain = chain[1:]
                prefix = '$ui.' + m.group(2).split('.')[1]
            else:
                t = env.get(var)
                prefix = '$' + m.group(1)
            if isinstance(t, dict) and chain:
                t = t.get(chain[0].lower())
                prefix += '.' + chain[0]
                chain = chain[1:]
            if not chain:
                continue
            if followed_by_call and len(chain) == 1:
                continue            # appel de méthode : non vérifié
            if len(chain) == 1 and setter:
                check_member(t, chain[0], label, ln, f'{prefix}.{chain[0]}', value)
            elif len(chain) >= 2 or (len(chain) == 1 and not followed_by_call):
                check_member(t, chain[0], label, ln, f'{prefix}.{chain[0]}', value if len(chain) == 1 else None)
        elif kind == 'uimember':
            chain = m.group(1).split('.')[1:]
            if not chain:
                continue
            t = UI_TYPE.get(chain[0].lower())
            if chain[0].lower() not in UI and chain[0][0].isupper():
                report.append(f'PROP    {label}:{ln}: $Global:Cbc.UI.{chain[0]} : aucun élément de ce nom dans le XAML')
                continue
            rest = chain[1:]
            setter = m.group(2)
            value = orig[m.start(2) + 1:m.end(2)] if setter else None
            followed_by_call = code[m.end(1):m.end(1) + 1] == '('
            if rest and not (followed_by_call and len(rest) == 1):
                check_member(t, rest[0], label, ln, f'$Global:Cbc.UI.{chain[0]}.{rest[0]}', value if len(rest) == 1 else None)
    if collect:
        rets = list(re.finditer(r'\breturn\s+(.+)', code))
        if rets:
            r = rets[-1].group(1).strip()
            o = orig[rets[-1].start(1):rets[-1].end(1)]
            t = rhs_type(r.strip('()').strip() if r.startswith('(New-Object') else r, o, env)
            if t:
                returns[name.lower()] = t


units = []
for path in sorted(list(root.glob('*.ps1')) + list(root.glob('src/**/*.ps1'))):
    rel = str(path.relative_to(root))
    src = path.read_text(encoding='utf-8-sig')
    code, _ = cr.sanitize(src)
    for m in re.finditer(r'(?im)^[ \t]*function\s+([\w-]+)\s*\{', code):
        o = m.end() - 1
        e = cr.match(code, o, '{', '}')
        units.append((m.group(1), code[o + 1:e], src[o + 1:e], code.count('\n', 0, o + 1) + 1, f'{rel} {m.group(1)}'))
    # poids de police passés à New-CbcText -Weight
    for m in re.finditer(r"-Weight\s+'(\w+)'", src):
        if m.group(1).lower() not in FONT_WEIGHTS:
            report.append(f"ENUM    {rel}:{src.count(chr(10), 0, m.start()) + 1}: -Weight '{m.group(1)}' n'existe pas dans FontWeights")

for _ in range(3):                      # propage les types de retour des fonctions
    for u in units:
        analyze(*u[:4], u[4], True)
report.clear()
for u in units:
    analyze(*u[:4], u[4], False)

print('Types de retour déduits :', ', '.join(f'{k}→{v if isinstance(v, str) else "{" + ",".join(f"{a}:{b}" for a, b in v.items()) + "}"}' for k, v in sorted(returns.items())))
print('\n'.join(sorted(set(report))))
print('---')
print('Résumé :', f'{len(set(report))} problème(s)' if report else 'aucun problème')
