#!/usr/bin/env python3
"""Construit config/apps.json : catalogue WinUtil (MIT, Chris Titus Tech) + ajouts ClickByChris.

Usage : python3 -I build_catalog.py <winutil/config/applications.json> <projet/config/apps.json>
"""
import json
import sys
from collections import OrderedDict
from pathlib import Path

src = json.loads(Path(sys.argv[1]).read_text(encoding='utf-8-sig'))
out = Path(sys.argv[2])

CATS = [  # clé, nom affiché, icône, dégradé
    ('browsers', 'Navigateurs', 'IcoGlobe', 'GradBlue'),
    ('comms', 'Communication', 'IcoChat', 'GradGreen'),
    ('media', 'Multimédia', 'IcoVideo', 'GradPink'),
    ('games', 'Gaming', 'IcoGamepad', 'GradOrange'),
    ('docs', 'Bureautique & documents', 'IcoFile', 'GradSlate'),
    ('utils', 'Utilitaires', 'IcoToolbox', 'GradAmber'),
    ('help', 'Dépannage & assistance à distance', 'IcoLifebuoy', 'GradRed'),
    ('hw', 'Diagnostic matériel', 'IcoCpu', 'GradTeal'),
    ('net', 'Réseau & sécurité', 'IcoShield', 'GradBlue'),
    ('dev', 'Développement', 'IcoCode', 'GradViolet'),
    ('ms', 'Outils Microsoft', 'IcoMonitor', 'GradSlate'),
    ('share', 'Partage & auto-hébergement', 'IcoDrive', 'GradGreen'),
]
BY_WINUTIL = {'Browsers': 'browsers', 'Communications': 'comms', 'Multimedia Tools': 'media', 'Games': 'games',
              'Document': 'docs', 'Utilities': 'utils', 'Pro Tools': 'net', 'Development': 'dev',
              'Microsoft Tools': 'ms', 'Selfhosted Tools': 'share'}
MOVE = {  # id winget -> catégorie ClickByChris
    **{i: 'help' for i in ['AnyDesk.AnyDesk', 'TeamViewer.TeamViewer', 'GlavSoft.TightVNC', 'Parsec.Parsec',
                           'Klocman.BulkCrapUninstaller', 'RevoUninstaller.RevoUninstaller', 'WiseCleaner.WiseProgramUninstaller',
                           'GlennDelahoy.SnappyDriverInstallerOrigin', 'TechPowerUp.NVCleanstall', 'Wagnardsoft.DisplayDriverUninstaller',
                           'Rufus.Rufus', 'Ventoy.Ventoy', 'WinsiderSS.SystemInformer', 'Microsoft.Sysinternals.Autoruns',
                           'Microsoft.Sysinternals.ProcessExplorer', 'Microsoft.Sysinternals.ProcessMonitor', 'Microsoft.Sysinternals.TCPView']},
    **{i: 'hw' for i in ['CrystalDewWorld.CrystalDiskInfo', 'CrystalDewWorld.CrystalDiskMark', 'Maxon.CinebenchR23', 'CPUID.CPU-Z',
                         'TechPowerUp.GPU-Z', 'REALiX.HWiNFO', 'CPUID.HWMonitor', 'Guru3D.Afterburner']},
    **{i: 'dev' for i in ['gerardog.gsudo', 'WerWolv.ImHex']},
}
EXCLUDE = {'Microsoft.DotNet.DesktopRuntime.6', 'Microsoft.DotNet.DesktopRuntime.8', 'Microsoft.DotNet.DesktopRuntime.9',
           'Microsoft.DotNet.DesktopRuntime.10', 'Microsoft.VCRedist.2015+.x86', 'Microsoft.VCRedist.2015+.x64'}  # page Compatibilité
HELP_ORDER = ['msstore:9P7BP5VNWKX5', 'TeamViewer.TeamViewer', 'AnyDesk.AnyDesk', 'RustDesk.RustDesk', 'DucFabulous.UltraViewer',
              'GlavSoft.TightVNC', 'Parsec.Parsec']

# Ajouts propres à ClickByChris (absents de WinUtil)
EXTRA = [
    ('help', 'msstore:9P7BP5VNWKX5', 'Assistance rapide', 'https://support.microsoft.com/windows/quick-assist', False),
    ('help', 'RustDesk.RustDesk', 'RustDesk', 'https://rustdesk.com/', True),
    ('help', 'DucFabulous.UltraViewer', 'UltraViewer', 'https://www.ultraviewer.net/', False),
    ('help', 'Malwarebytes.Malwarebytes', 'Malwarebytes', 'https://www.malwarebytes.com/', False),
    ('help', 'Ookla.Speedtest.Desktop', 'Speedtest by Ookla', 'https://www.speedtest.net/apps/windows', False),
    ('browsers', 'Opera.OperaGX', 'Opera GX', 'https://www.opera.com/gx', False),
    ('media', 'Spotify.Spotify', 'Spotify', 'https://www.spotify.com/', False),
]
# Réglages particuliers repris de l'ancien catalogue
SPECIAL = {
    'Google.Chrome': {'default': True},
    'Discord.Discord': {'default': True},
    'VideoLAN.VLC': {'default': True},
    '7zip.7zip': {'default': True},
    'Notepad++.Notepad++': {'default': True},
    'Mozilla.Firefox': {'id': 'Mozilla.Firefox.fr', 'fallbackIds': ['Mozilla.Firefox']},
    'Devolutions.UniGetUI': {'fallbackIds': ['MartiCliment.UniGetUI']},
    'Spotify.Spotify': {'asUser': True, 'detect': '{AppData}\\Spotify\\Spotify.exe',
                        'note': "L'installateur de Spotify refuse les droits administrateur : il est lancé en mode utilisateur."},
}
NAMES = {
    'Google.Chrome': 'Google Chrome', 'Mozilla.Firefox': 'Mozilla Firefox', 'Microsoft.Edge': 'Microsoft Edge',
    'Microsoft.Teams': 'Microsoft Teams', 'Microsoft.VisualStudioCode': 'Visual Studio Code', 'VSCodium.VSCodium': 'VSCodium',
    'AIMP.AIMP': 'AIMP', 'BlenderFoundation.Blender': 'Blender', 'File-New-Project.EarTrumpet': 'EarTrumpet',
    'PeterPawlowski.foobar2000': 'foobar2000', 'GIMP.GIMP.3': 'GIMP', 'DuongDieuPhap.ImageGlass': 'ImageGlass',
    'VideoLAN.VLC': 'VLC Media Player', 'ShareX.ShareX': 'ShareX', 'Cyanfish.NAPS2': 'NAPS2', 'JanDeDobbeleer.OhMyPosh': 'Oh My Posh',
    'Starship.Starship': 'Starship', 'Syncthing.Syncthing': 'Syncthing', 'WiseCleaner.WiseProgramUninstaller': 'Wise Program Uninstaller',
    'xM4ddy.OFGB': 'OFGB', 'Rufus.Rufus': 'Rufus', 'clsid2.mpc-hc': 'MPC-HC', 'Python.Python.3.14': 'Python 3',
    'CrystalDewWorld.CrystalDiskInfo': 'CrystalDiskInfo', 'CrystalDewWorld.CrystalDiskMark': 'CrystalDiskMark',
    'MoonlightGameStreamingProject.Moonlight': 'Moonlight', 'LizardByte.Sunshine': 'Sunshine', 'ElectronicArts.EADesktop': 'EA app',
    'ItchIo.Itch': 'itch.io', 'Tox.qTox': 'qTox', 'OpenJS.NodeJS': 'Node.js', 'OpenJS.NodeJS.LTS': 'Node.js LTS',
    'Wagnardsoft.DisplayDriverUninstaller': 'DDU (Display Driver Uninstaller)', 'MHNexus.HxD': 'HxD', 'Microsoft.PowerShell': 'PowerShell 7',
    'Element.Element': 'Element (Matrix)', 'msstore:9NKSQGP7F2NH': 'WhatsApp', 'msstore:9NT1R1C2HH7J': 'ChatGPT',
    'Anthropic.Claude': 'Claude', 'sylikc.JPEGView': 'JPEGView', 'JetBrains.Toolbox': 'JetBrains Toolbox', 'Unity.UnityHub': 'Unity Hub',
    'Klocman.BulkCrapUninstaller': 'Bulk Crap Uninstaller (BCU)', 'Microsoft.Sysinternals.RDCMan': 'RDCMan',
}
FR = {
    # Navigateurs
    'Brave.Brave': 'Navigateur rapide qui bloque pubs et pisteurs', 'Google.Chrome': 'Le navigateur web de Google',
    'Hibbiki.Chromium': 'Version open source de Chrome', 'Microsoft.Edge': 'Le navigateur de Microsoft, intégré à Windows',
    'Mozilla.Firefox': 'Navigateur libre de Mozilla, en français', 'Mozilla.Firefox.ESR': 'Firefox en version longue durée, très stable',
    'Ablaze.Floorp': 'Navigateur basé sur Firefox, très personnalisable', 'ImputNet.Helium': 'Navigateur Chromium léger et sans pistage',
    'LibreWolf.LibreWolf': 'Firefox renforcé pour la vie privée', 'MullvadVPN.MullvadBrowser': 'Navigateur anti-pistage de Mullvad et Tor',
    'TorProject.TorBrowser': 'Navigation anonyme via le réseau Tor', 'eloston.ungoogled-chromium': 'Chromium sans aucun service Google',
    'Vivaldi.Vivaldi': 'Navigateur riche en fonctions et personnalisable', 'Waterfox.Waterfox': 'Navigateur basé sur Firefox, axé confidentialité',
    'Zen-Team.Zen-Browser': 'Navigateur moderne basé sur Firefox, onglets verticaux', 'Opera.OperaGX': 'Navigateur pensé pour les joueurs',
    # Communication
    'ChatterinoTeam.Chatterino': 'Client de chat pour Twitch', 'Discord.Discord': 'Discussions vocales et textuelles entre amis',
    'SpikeHD.Dorion': 'Client Discord léger', 'Element.Element': 'Messagerie chiffrée sur le réseau Matrix',
    'Proton.ProtonMail': 'Messagerie e-mail chiffrée Proton Mail', 'Tox.qTox': 'Messagerie chiffrée pair à pair',
    'OpenWhisperSystems.Signal': 'Messagerie chiffrée de bout en bout', 'SlackTechnologies.Slack': "Messagerie d'équipe pour le travail",
    'Microsoft.Teams': 'Réunions et discussions de Microsoft', 'TeamSpeakSystems.TeamSpeakClient': 'Chat vocal pour les jeux (TeamSpeak 3)',
    'TeamSpeakSystems.TeamSpeakClient.Beta.6': 'Nouvelle version de TeamSpeak (bêta)', 'Telegram.TelegramDesktop': 'Messagerie rapide et multiplateforme',
    'Mozilla.Thunderbird': 'Logiciel de messagerie e-mail de Mozilla', 'Betterbird.Betterbird': 'Thunderbird avec des améliorations',
    'Vencord.Vesktop': 'Client Discord avec Vencord intégré', 'Rakuten.Viber': 'Appels et messages gratuits',
    'msstore:9NKSQGP7F2NH': 'WhatsApp sur ordinateur (Microsoft Store)', 'Zoom.Zoom': 'Visioconférences',
    # Multimédia
    'AIMP.AIMP': 'Lecteur audio léger et complet', 'Audacity.Audacity': 'Enregistrement et montage audio',
    'BlenderFoundation.Blender': 'Modélisation et animation 3D', 'calibre.calibre': 'Gestion et conversion de livres numériques',
    'File-New-Project.EarTrumpet': 'Volume par application dans la barre des tâches', 'AdrienAllard.FileConverter': 'Convertir des fichiers depuis le clic droit',
    'PeterPawlowski.foobar2000': 'Lecteur audio avancé', 'GIMP.GIMP.3': 'Retouche photo libre', 'HandBrake.HandBrake': 'Conversion et compression de vidéos',
    'DuongDieuPhap.ImageGlass': "Visionneuse d'images rapide", 'IrfanSkiljan.IrfanView': "Visionneuse d'images légère",
    'Apple.iTunes': 'Musique et synchronisation iPhone', 'CodecGuide.K-LiteCodecPack.Standard': 'Pack de codecs audio et vidéo',
    'mpc-qt.mpc-qt': 'Lecteur vidéo inspiré de MPC-HC', 'shinchiro.mpv': 'Lecteur vidéo minimaliste et puissant',
    'clsid2.mpc-hc': 'Lecteur vidéo léger et classique', 'nomacs.nomacs': "Visionneuse d'images libre",
    'OBSProject.OBSStudio': "Enregistrement d'écran et streaming", 'dotPDN.PaintDotNet': "Retouche d'images simple et rapide",
    'ShareX.ShareX': "Captures et enregistrements d'écran", 'VideoLAN.VLC': 'Lit tous les formats audio et vidéo', 'Spotify.Spotify': 'Musique en streaming',
    # Gaming
    'Blizzard.BattleNet': 'Lanceur des jeux Blizzard', 'Cemu.Cemu': 'Émulateur Wii U', 'ElectronicArts.EADesktop': 'Lanceur des jeux EA',
    'ES-DE.EmulationStation-DE': 'Interface unique pour vos émulateurs', 'EpicGames.EpicGamesLauncher': 'Boutique Epic et jeux gratuits',
    'Nvidia.GeForceNow': 'Jeux en streaming dans le cloud', 'GOG.Galaxy': 'Lanceur des jeux GOG sans DRM',
    'HeroicGamesLauncher.HeroicGamesLauncher': 'Lanceur libre pour Epic, GOG et Amazon', 'ItchIo.Itch': 'Jeux indépendants itch.io',
    'Modrinth.ModrinthApp': 'Gestion des mods Minecraft', 'Playnite.Playnite': 'Bibliothèque unique pour tous vos jeux',
    'PrismLauncher.PrismLauncher': 'Lanceur Minecraft multi-instances', 'Valve.Steam': 'La plateforme de jeux PC', 'Roblox.Roblox': 'Plateforme de jeux Roblox',
    'Ubisoft.Connect': 'Lanceur des jeux Ubisoft', 'VirtualDesktop.Streamer': 'Streaming du PC vers un casque VR', 'Overwolf.CurseForge': 'Gestionnaire de mods pour vos jeux',
    # Bureautique & documents
    'Adobe.Acrobat.Reader.64-bit': "Lecteur PDF d'Adobe", 'Foxit.FoxitReader': 'Lecteur PDF rapide', 'Joplin.Joplin': 'Prise de notes synchronisée',
    'TheDocumentFoundation.LibreOffice': 'Suite bureautique libre (traitement de texte, tableur…)', 'Cyanfish.NAPS2': 'Numérisation de documents',
    'Obsidian.Obsidian': 'Notes reliées en Markdown', 'KDE.Okular': 'Lecteur de documents universel', 'ONLYOFFICE.DesktopEditors': 'Suite bureautique compatible Office',
    'TrackerSoftware.PDF-XChangeEditor': 'Lecture et annotation de PDF', 'geeksoftwareGmbH.PDF24Creator': 'Créer, fusionner et compresser des PDF',
    'PDFgear.PDFgear': 'Éditeur PDF gratuit', 'PDFsam.PDFsam': 'Fusionner et découper des PDF', 'pbek.QOwnNotes': 'Notes Markdown compatibles Nextcloud',
    'Automattic.Simplenote': 'Notes simples synchronisées', 'SumatraPDF.SumatraPDF': 'Lecteur PDF ultra léger', 'Xournal++.Xournal++': 'Prise de notes manuscrites',
    'DigitalScholar.Zotero': 'Gestion de références bibliographiques',
    # Utilitaires
    'AgileBits.1Password': 'Gestionnaire de mots de passe', '7zip.7zip': "Compression et extraction d'archives", 'amir1376.ABDownloadManager': 'Gestionnaire de téléchargements',
    'AutoHotkey.AutoHotkey': 'Automatiser clavier et souris', 'Bitwarden.Bitwarden': 'Gestionnaire de mots de passe libre', 'Blur009.BlurAutoClicker': 'Clic automatique',
    'Dropbox.Dropbox': 'Stockage et partage en ligne', 'ente-io.auth-desktop': 'Codes de double authentification', 'FilesCommunity.Files': 'Explorateur de fichiers moderne',
    'flux.flux': "Adapte la couleur de l'écran le soir", 'Google.GoogleDrive': 'Stockage en ligne de Google', 'Tonec.InternetDownloadManager': 'Accélérateur de téléchargements (payant)',
    'sylikc.JPEGView': "Visionneuse d'images légère", 'KeePassXCTeam.KeePassXC': 'Coffre de mots de passe local', 'MiniTool.PartitionWizard.Free': 'Gestion des partitions de disque',
    'rcmaehl.MSEdgeRedirect': 'Ouvre les liens de Windows dans votre navigateur', 'M2Team.NanaZip': '7-Zip modernisé, intégré à Windows 11', 'OPAutoClicker.OPAutoClicker': 'Clic automatique simple',
    'OpenRGB.OpenRGB': 'Contrôle des éclairages RGB', 'Oracle.VirtualBox': 'Machines virtuelles', 'Fleex255.PolicyPlus': 'Éditeur de stratégies pour toutes les éditions de Windows',
    'Giorgiotani.Peazip': 'Archiveur libre', 'BitSum.ProcessLasso': 'Optimisation des priorités des processus', 'Proton.ProtonAuthenticator': 'Codes de double authentification Proton',
    'Proton.ProtonDrive': 'Stockage en ligne chiffré', 'Proton.ProtonPass': 'Gestionnaire de mots de passe Proton', 'qBittorrent.qBittorrent': 'Client torrent libre sans publicité',
    'Nilesoft.Shell': 'Menu clic droit personnalisable', 'WhirlwindFX.SignalRgb': 'Synchronisation des éclairages RGB', 'StartIsBack.StartAllBack': 'Menu Démarrer classique (payant)',
    'Ghisler.TotalCommander': 'Gestionnaire de fichiers à deux panneaux', 'JAMSoftware.TreeSize.Free': 'Voir ce qui remplit le disque', 'CharlesMilette.TranslucentTB': 'Barre des tâches transparente',
    'voidtools.Everything': 'Recherche de fichiers instantanée', 'Devolutions.UniGetUI': 'Interface graphique pour winget et les gestionnaires de paquets', 'RARLab.WinRAR': 'Archiveur RAR et ZIP',
    'AntibodySoftware.WizTree': "Analyse ultra rapide de l'espace disque", 'MHNexus.HxD': 'Éditeur hexadécimal', 'glzr-io.glazewm': 'Gestionnaire de fenêtres en mosaïque',
    'xM4ddy.OFGB': 'Supprime les publicités de Windows 11', 'Deskflow.Deskflow': 'Partager clavier et souris entre plusieurs PC', 'Cloudflare.Warp': 'VPN gratuit et DNS rapide de Cloudflare',
    # Dépannage & assistance à distance
    'msstore:9P7BP5VNWKX5': "Aide à distance intégrée à Windows (raccourci Ctrl+Win+Q)", 'TeamViewer.TeamViewer': 'Prise en main à distance',
    'AnyDesk.AnyDesk': 'Prise en main à distance rapide', 'RustDesk.RustDesk': 'Prise en main à distance libre', 'DucFabulous.UltraViewer': 'Prise en main à distance simple',
    'GlavSoft.TightVNC': 'Contrôle à distance via VNC', 'Parsec.Parsec': 'Bureau à distance très fluide, idéal pour les jeux',
    'Malwarebytes.Malwarebytes': 'Analyse et suppression des logiciels malveillants', 'Microsoft.Sysinternals.Autoruns': 'Tout ce qui démarre avec Windows',
    'Microsoft.Sysinternals.ProcessExplorer': 'Gestionnaire des tâches avancé', 'Microsoft.Sysinternals.ProcessMonitor': 'Surveille fichiers, registre et processus',
    'Microsoft.Sysinternals.TCPView': 'Connexions réseau en temps réel', 'WinsiderSS.SystemInformer': 'Surveillance avancée du système',
    'Klocman.BulkCrapUninstaller': 'Désinstallation en masse et nettoyage des restes', 'RevoUninstaller.RevoUninstaller': 'Désinstallation complète avec nettoyage',
    'WiseCleaner.WiseProgramUninstaller': 'Désinstallation forcée des programmes récalcitrants', 'GlennDelahoy.SnappyDriverInstallerOrigin': 'Installation de pilotes, même hors ligne',
    'Wagnardsoft.DisplayDriverUninstaller': 'Supprime complètement un pilote graphique', 'TechPowerUp.NVCleanstall': 'Installation allégée des pilotes NVIDIA',
    'Rufus.Rufus': 'Créer une clé USB démarrable', 'Ventoy.Ventoy': 'Clé USB multiboot avec plusieurs ISO', 'Ookla.Speedtest.Desktop': 'Tester la vitesse de la connexion',
    # Diagnostic matériel
    'CPUID.CPU-Z': 'Détails du processeur, de la carte mère et de la RAM', 'TechPowerUp.GPU-Z': 'Détails de la carte graphique',
    'REALiX.HWiNFO': 'Informations et capteurs très détaillés', 'CPUID.HWMonitor': 'Températures, tensions et ventilateurs',
    'CrystalDewWorld.CrystalDiskInfo': 'Santé des disques (SMART)', 'CrystalDewWorld.CrystalDiskMark': 'Vitesse des disques',
    'Maxon.CinebenchR23': 'Test de performance du processeur', 'Guru3D.Afterburner': 'Surveillance et réglages de la carte graphique',
    # Réseau & sécurité
    'Famatech.AdvancedIPScanner': 'Trouver les appareils du réseau local', 'angryziber.AngryIPScanner': "Scanner d'adresses IP et de ports",
    'Insecure.Nmap': 'Exploration et audit réseau', 'PuTTY.PuTTY': 'Client SSH et Telnet', 'WinSCP.WinSCP': 'Transferts de fichiers SFTP et FTP',
    'WiresharkFoundation.Wireshark': 'Analyse du trafic réseau', 'MullvadVPN.MullvadVPN': 'VPN anonyme Mullvad', 'Tailscale.Tailscale': 'Réseau privé entre vos appareils',
    'OpenVPNTechnologies.OpenVPNConnect': 'Client VPN OpenVPN', 'Proton.ProtonVPN': 'VPN Proton avec offre gratuite',
    'Henry++.simplewall': 'Pare-feu simple pour contrôler les connexions', 'WireGuard.WireGuard': 'VPN moderne et rapide',
    # Développement
    'Bruno.Bruno': "Client d'API, alternative à Postman", 'msstore:9NT1R1C2HH7J': 'Application ChatGPT (Microsoft Store)', 'Anthropic.Claude': 'Application de bureau Claude',
    'Anthropic.ClaudeCode': 'Claude Code en ligne de commande', 'Kitware.CMake': 'Outil de compilation multiplateforme', 'OpenAI.Codex': 'Agent de code OpenAI en ligne de commande',
    'Anysphere.Cursor': 'Éditeur de code avec IA', 'Docker.DockerDesktop': 'Conteneurs Docker', 'Schniz.fnm': 'Gestionnaire de versions de Node.js', 'Git.Git': 'Gestion de versions Git',
    'GitExtensionsTeam.GitExtensions': 'Interface graphique pour Git', 'GitHub.cli': 'GitHub en ligne de commande', 'GitHub.GitHubDesktop': 'Application GitHub',
    'GoLang.Go': 'Langage Go', 'Hugo.Hugo.Extended': 'Générateur de sites statiques', 'Amazon.Corretto.8.JDK': 'Java 8 (Amazon Corretto)',
    'Amazon.Corretto.21.JDK': 'Java 21 (Amazon Corretto)', 'Amazon.Corretto.25.JDK': 'Java 25 (Amazon Corretto)', 'JetBrains.Toolbox': 'Installe et met à jour les IDE JetBrains',
    'JesseDuffield.lazygit': 'Git dans le terminal', 'Neovim.Neovim': 'Éditeur de texte Vim modernisé', 'OpenJS.NodeJS': 'Node.js (dernière version)',
    'OpenJS.NodeJS.LTS': 'Node.js (version longue durée)', 'pnpm.pnpm': 'Gestionnaire de paquets JavaScript', 'Notepad++.Notepad++': 'Éditeur de texte et de code',
    'SST.opencode': 'Agent de code IA dans le terminal', 'JanDeDobbeleer.OhMyPosh': 'Invite de commande personnalisée', 'Postman.Postman': "Test d'API",
    'Python.Python.3.14': 'Langage Python', 'Rustlang.Rust.MSVC': 'Langage Rust', 'Starship.Starship': 'Invite de commande rapide et personnalisable',
    'SublimeHQ.SublimeText.4': 'Éditeur de code rapide', 'Unity.UnityHub': 'Moteur de jeu Unity', 'Hashicorp.Vagrant': 'Environnements de développement virtuels',
    'Microsoft.VisualStudio.2022.Community': 'IDE Visual Studio 2022', 'Microsoft.VisualStudio.Community': 'IDE Visual Studio 2026',
    'Microsoft.VisualStudioCode': 'Éditeur de code de Microsoft', 'VSCodium.VSCodium': 'VS Code sans télémétrie', 'Yarn.Yarn': 'Gestionnaire de paquets JavaScript',
    'astral-sh.uv': 'Gestionnaire Python ultra rapide', 'ZedIndustries.Zed': 'Éditeur de code très rapide', 'RubyInstallerTeam.Ruby.4.0': 'Langage Ruby',
    'rjpcomputing.luaforwindows': 'Langage Lua', 'gerardog.gsudo': 'Commande sudo pour Windows', 'WerWolv.ImHex': 'Éditeur hexadécimal pour développeurs',
    # Outils Microsoft
    'Microsoft.Sysinternals.RDCMan': 'Gérer plusieurs bureaux à distance', 'CodingWondersSoftware.DISMTools.Stable': 'Interface graphique pour DISM',
    'Nlitesoft.NTLite': 'Personnaliser une image Windows', 'Microsoft.NuGet': 'Gestionnaire de paquets .NET', 'Microsoft.OneDrive': 'Stockage en ligne de Microsoft',
    'Microsoft.PowerShell': 'PowerShell 7, la version moderne', 'Microsoft.PowerToys': 'Outils pratiques de Microsoft', 'Microsoft.Sysinternals.PsTools': "Outils d'administration en ligne de commande",
    'Microsoft.WindowsTerminal': 'Terminal moderne de Windows',
    # Partage & auto-hébergement
    'Jellyfin.JellyfinMediaPlayer': 'Lecteur pour votre serveur Jellyfin', 'Jellyfin.Server': 'Serveur multimédia personnel libre', 'XBMCFoundation.Kodi': 'Centre multimédia',
    'LocalSend.LocalSend': 'Partager des fichiers en local, comme AirDrop', 'MoonlightGameStreamingProject.Moonlight': 'Recevoir le streaming de jeux',
    'Netbird.Netbird': 'Réseau privé entre vos appareils', 'Nextcloud.NextcloudDesktop': 'Synchronisation avec Nextcloud', 'Plex.PlexMediaServer': 'Serveur multimédia Plex',
    'Plex.Plex': 'Lecteur Plex', 'LizardByte.Sunshine': 'Serveur de streaming de jeux', 'GermanCoding.SyncTrayzor': 'Syncthing dans la barre des tâches',
    'Syncthing.Syncthing': 'Synchronisation de fichiers entre appareils',
}

apps = OrderedDict((key, []) for key, *_ in CATS)
seen = set()
for key, v in src.items():
    if key.startswith('_'):
        continue
    wid = v['winget']
    if wid in EXCLUDE:
        continue
    cat = MOVE.get(wid, BY_WINUTIL[v['category']])
    entry = OrderedDict(name=NAMES.get(wid, v['content']), id=wid, desc=FR[wid], link=v.get('link', ''))
    if v.get('foss'):
        entry['foss'] = True
    entry.update(SPECIAL.get(wid, {}))
    apps[cat].append(entry)
    seen.add(wid)
for cat, wid, name, link, foss in EXTRA:
    assert wid not in seen, wid
    entry = OrderedDict(name=name, id=wid, desc=FR[wid], link=link)
    if foss:
        entry['foss'] = True
    entry.update(SPECIAL.get(wid, {}))
    apps[cat].append(entry)

catalog = {'source': 'Catalogue repris de WinUtil (Chris Titus Tech, licence MIT) et complété par ClickByChris', 'categories': []}
for key, name, icon, grad in CATS:
    items = apps[key]
    if key == 'help':
        rank = {w: i for i, w in enumerate(HELP_ORDER)}
        items.sort(key=lambda a: (rank.get(a['id'], 99), a['name'].lower()))
    else:
        items.sort(key=lambda a: a['name'].lower())
    catalog['categories'].append(OrderedDict(name=name, icon=icon, gradient=grad, apps=items))

out.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
total = sum(len(c['apps']) for c in catalog['categories'])
print(f'{total} applications dans {len(CATS)} catégories :')
for c in catalog['categories']:
    print(f"  {c['name']:36} {len(c['apps']):3}")
print('par défaut :', [a['name'] for c in catalog['categories'] for a in c['apps'] if a.get('default')])
