<div align="center">

<img src="assets/readme/banner.jpg" alt="Click by Chris Tools : installer, optimiser et dépanner un PC en quelques clics" width="100%">

<br>

[![Version](https://img.shields.io/badge/version-2.0.0--alpha.19-339BE4)](CHANGELOG.md)
[![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4)](#configuration-requise)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1-5391FE)](#configuration-requise)
[![Licence MIT](https://img.shields.io/badge/licence-MIT-22C55E)](LICENSE)
[![Discord](https://img.shields.io/badge/Discord-rejoindre-5865F2)](https://discord.gg/c4jUPmvc7p)

**[Installer en une commande](#démarrage-rapide)** · [Télécharger le zip](https://github.com/christophe939/ClickByChris-Tools/archive/refs/heads/main.zip) · [En cas de problème](#en-cas-de-problème) · [Services Click by Chris](#besoin-dun-dépannage--click-by-chris) · [Contact](#contact-et-aide)

</div>

---

## Sommaire

- [Présentation](#présentation)
- [Aperçu](#aperçu)
- [Démarrage rapide](#démarrage-rapide)
- [Ce que fait l'outil](#ce-que-fait-loutil)
- [Guides pas à pas](#guides-pas-à-pas)
- [Sécurité et confidentialité](#sécurité-et-confidentialité)
- [En cas de problème](#en-cas-de-problème)
- [Besoin d'un dépannage ? Click by Chris](#besoin-dun-dépannage--click-by-chris)
- [Contact et aide](#contact-et-aide)
- [Pour les développeurs](#pour-les-développeurs)
- [Feuille de route](#feuille-de-route)
- [Crédits et licence](#crédits-et-licence)

---

## Présentation

**Click by Chris Tools** est un outil gratuit et open source pour Windows 10 et 11. Il réunit dans une seule fenêtre tout ce qu'il faut pour **préparer un PC neuf**, **l'optimiser** et **le dépanner**, pour soi ou pour aider ses proches, y compris à distance.

Il est écrit en PowerShell avec une interface moderne (WPF) : rien à installer, il fonctionne avec ce qui est déjà présent dans Windows.

**Les points forts**

- **240 applications** installables en un clic (navigateurs, jeux, bureautique, outils de dépannage…), avec désinstallation et mise à jour de toutes les applications.
- **Résumé et conseils pour ce PC** dès l'accueil : le PC en un coup d'œil (PC fixe ou portable), un bilan de santé et des conseils classés par importance, avec le pourquoi et un bouton pour agir.
- **Profils PC** prêts à l'emploi (gamer, bureautique, familial, étudiant…) : les applications, la compatibilité et les optimisations adaptées sont cochées d'un coup. Vous pouvez aussi enregistrer, exporter et partager vos propres profils.
- **Optimisations annulables** : chaque réglage est sauvegardé avant d'être modifié, et un point de restauration est proposé.
- **Page Dépannage** : prise en main à distance, 14 réparations rapides (fichiers système, réseau, Windows Update…), panneaux et fonctionnalités Windows.
- **Rapport PC** à remettre au client : bilan de santé du PC et opérations réalisées, prêt à imprimer ou à enregistrer en PDF.
- **Demande d'aide intégrée** : on décrit son problème dans l'outil, et la demande arrive directement sur le Discord Click by Chris, avec le résumé du PC et son bilan de santé.
- **Mode démo** pour tout découvrir sans rien modifier.
- **Journal détaillé** de chaque opération et rapport CSV.
- Interface en français, plein écran, thème sombre.

---

## Aperçu

<table>
<tr>
<td align="center" width="50%"><img src="assets/readme/screens/accueil.jpg" alt="Page d'accueil de Click by Chris Tools"><br><b>Accueil</b> · les étapes et le bouton TOUT FAIRE</td>
<td align="center" width="50%"><img src="assets/readme/screens/applications.jpg" alt="Page Applications"><br><b>Applications</b> · 240 applis, recherche et filtres</td>
</tr>
<tr>
<td align="center" width="50%"><img src="assets/readme/screens/optimisation.jpg" alt="Page Optimisation"><br><b>Optimisation</b> · 3 catégories, tout est annulable</td>
<td align="center" width="50%"><img src="assets/readme/screens/depannage.jpg" alt="Page Dépannage"><br><b>Dépannage</b> · assistance à distance et réparations</td>
</tr>
<tr>
<td align="center" width="50%"><img src="assets/readme/screens/infos-pc.jpg" alt="Page Infos PC"><br><b>Infos PC</b> · le matériel et Windows en détail</td>
<td align="center" width="50%"><img src="assets/readme/screens/drivers.jpg" alt="Page Drivers"><br><b>Drivers</b> · carte graphique et fabricant détectés</td>
</tr>
<tr>
<td align="center" colspan="2"><img src="assets/readme/screens/rapport-pc.jpg" alt="Exemple de rapport PC : en-tête Click by Chris, résumé du PC, bilan de santé et opérations réalisées"><br><b>Rapport PC</b> · le rapport d'intervention à remettre au client (exemple avec des données fictives)</td>
</tr>
</table>

---

## Démarrage rapide

### Configuration requise

| | |
|---|---|
| **Système** | Windows 10 (version 2004 ou plus récente) ou Windows 11, 64 bits |
| **PowerShell** | Windows PowerShell 5.1, déjà inclus dans Windows |
| **Droits** | Administrateur : l'outil les demande au lancement (sauf en mode démo) |
| **Internet** | Nécessaire pour installer des applications et pour certaines réparations |
| **winget** | Inclus dans Windows 11 et Windows 10 à jour. S'il manque : page **Dépannage → Réparer WinGet** |

### Méthode 1 : la commande en une ligne (recommandée)

1. Faites un clic droit sur le bouton **Démarrer**, puis choisissez **Terminal** (ou **Windows PowerShell**).
2. Collez cette commande puis appuyez sur **Entrée** :

   ```powershell
   irm tinyurl.com/ClickByChrisTools | iex
   ```

   Le lien court mène au script d'installation de ce dépôt. Si votre réseau bloque TinyURL, utilisez l'adresse complète :

   ```powershell
   irm https://raw.githubusercontent.com/christophe939/ClickByChris-Tools/main/install.ps1 | iex
   ```

3. Acceptez la demande d'autorisation de Windows : l'outil a besoin des droits administrateur.

La commande télécharge la dernière version publiée dans les [Releases](https://github.com/christophe939/ClickByChris-Tools/releases) et **vérifie son empreinte SHA-256**. Si aucune version n'est encore publiée, elle prend directement la version du dépôt. Elle installe ensuite l'outil dans `%LOCALAPPDATA%\ClickByChris-Tools` et le lance. Un raccourci **Click by Chris Tools** est ajouté au menu Démarrer pour les fois suivantes. Relancer la commande met l'outil à jour, sans perdre vos journaux ni vos réglages.

<details>
<summary>Découvrir l'outil sans rien modifier (mode démo)</summary>

```powershell
& ([scriptblock]::Create((irm tinyurl.com/ClickByChrisTools))) -Demo
```

Le script d'installation est lisible ici : [`install.ps1`](install.ps1).

</details>

### Méthode 2 : télécharger le zip

1. Téléchargez **[le zip de l'outil](https://github.com/christophe939/ClickByChris-Tools/archive/refs/heads/main.zip)** (ou, quand elle existe, la dernière version des [Releases](https://github.com/christophe939/ClickByChris-Tools/releases/latest) : fichier `ClickByChris-Tools.zip`).
2. Faites un clic droit sur le zip → **Propriétés** → cochez **Débloquer** → **OK**. Cela évite les avertissements de Windows.
3. Faites un clic droit sur le zip → **Extraire tout**. L'outil a besoin de tous ses fichiers : ne le lancez pas depuis l'intérieur du zip.
4. Double-cliquez sur le lanceur de votre choix :

| Lanceur | À quoi il sert |
|---|---|
| `Launch_Demo.cmd` | **Mode démo** : tout est simulé, rien n'est modifié. Idéal pour découvrir l'outil. |
| `Launch_ClickByChris.cmd` | **Mode normal** : les droits administrateur sont demandés. |
| `Launch_Debug.cmd` | Mode démo avec la console visible, pour voir une erreur si rien ne s'ouvre. |

---

## Ce que fait l'outil

### Pour un client autonome

- **Mode Simple ou Complet** (en bas du menu). Le mode Simple montre seulement les pages du quotidien. Le mode Complet affiche aussi les outils du technicien : profils PC, compatibilité, outils, raccourcis, carnet, logs et l'assistant TOUT FAIRE. Au premier lancement, l'outil démarre en mode Simple, et le choix est gardé.
- **« Que voulez-vous faire ? »** en haut de l'accueil : PC lent, problème à réparer, plantage, se protéger des pannes, installer des logiciels, bien régler son matériel, alléger Windows, demander de l'aide. Chaque carte ouvre la bonne page.
- **Guide de démarrage** au premier lancement : 6 bulles montrent où tout se trouve. On le revoit avec « Revoir le guide » en bas du menu, ou avec la touche **F1**.
- **Infobulles** : passez la souris sur une page du menu pour savoir à quoi elle sert.

Les cartes, les bulles du guide et les pages du mode Simple se modifient dans `config/guide.json`.

### Les pages

| Page | Ce qu'elle fait |
|---|---|
| **Click by Chris Tools** (en haut du menu) | La page d'ouverture, après l'animation de démarrage : bienvenue, boutons **Commencer** et **Revoir le guide**, le résultat de l'analyse du PC, **Revoir l'animation** et **Son au démarrage** |
| **Accueil** | Carte **Résumé de mon PC** (type de PC, infos principales, bilan et 3 conseils les plus importants), accès rapide à chaque page et bouton **TOUT FAIRE** |
| **Infos PC** | Processeur, carte graphique, mémoire, disques, version et activation de Windows… avec les boutons « Copier le rapport » et « Rapport HTML » |
| **Mon matériel** | Processeur, carte graphique, mémoire et écran : vérifications pour jouer (fréquence de l'écran, double canal, XMP/EXPO, pilote, planification GPU, Resizable BAR…), conseils selon le modèle et ce qui est compatible pour l'améliorer |
| **Conseils** | Bilan de santé et conseils pour ce PC, du plus important au moins important, avec le pourquoi et un bouton pour agir |
| **Carnet d'entretien** | Ce que Windows a noté (mises à jour, antivirus, disques, point de restauration…) et tout ce qui a été fait avec l'outil sur ce PC, avec la date et le résultat |
| **Profils PC** | 7 profils prêts à l'emploi qui cochent d'un coup applications, compatibilité et optimisations ; vos propres profils à enregistrer, exporter et importer |
| **Applications** | 240 applications en 12 catégories ; filtres, recherche, installation, désinstallation, mise à jour globale |
| **Compatibilité** | Visual C++ (2005 à 2022), .NET Desktop Runtime, .NET Framework 3.5, WebView2, DirectX, XNA, OpenAL |
| **Optimisation** | Config conseillée selon le PC (fixe ou portable), « Déjà activé » sur chaque réglage, trois catégories (SAFE, GAMING, AVANCÉ) ; chaque réglage est sauvegardé et annulable |
| **Drivers** | Détecte la carte graphique et le fabricant du PC, ouvre les pages officielles des pilotes |
| **Dépannage** | **Prêt en cas de panne** et **clé de secours USB**, assistance à distance, réparations rapides, panneaux et fonctionnalités Windows |
| **Après une panne** | **Pourquoi mon PC a planté ?** (écrans bleus expliqués, arrêts brutaux, erreurs de disque et matérielles, cause la plus probable), **mises à jour de Windows** (historique, pause d'une semaine, désinstallation de la dernière) et ce qu'il faut vérifier après une réparation |
| **Outils** | Structure de dossiers de travail et accès direct aux outils Windows |
| **Raccourcis** | Crée les raccourcis des applications installées (sur le Bureau ou dans le dossier d'administration) |
| **Contact / Aide** | Demande d'aide envoyée sur le Discord Click by Chris, statistiques anonymes (facultatives), Discord, e-mail, réseaux sociaux (Instagram, Snapchat, TikTok, YouTube, Facebook), site Click by Chris, liens utiles et crédits |
| **Logs** | Journal filtrable de toutes les opérations, copie et ouverture du fichier |

### Profils PC

Un profil coche d'un coup les applications, les composants de compatibilité et les optimisations adaptés à un usage. Il remplace la sélection actuelle : vous pouvez ensuite tout vérifier et ajuster dans les pages, puis lancer **TOUT FAIRE**.

| Profil | Pour qui | Ce qui est coché (exemples) |
|---|---|---|
| **PC gamer** | Jouer | Steam, Epic Games, Discord, tous les Visual C++, DirectX, mode Jeu |
| **PC bureautique** | Travail et télétravail | LibreOffice, Acrobat Reader, PDF24, Thunderbird, Zoom, Teams |
| **PC familial** | Toute la famille | Chrome, VLC, Spotify, ImageGlass, LibreOffice, WhatsApp, Zoom |
| **PC étudiant** | Cours et devoirs | ONLYOFFICE, Obsidian, PDF24, Zotero, Teams, Discord |
| **PC création** | Photo, vidéo, musique, streaming | OBS Studio, GIMP, Paint.NET, Audacity, HandBrake, ShareX |
| **PC simple** | Parents et grands-parents | Chrome, VLC, Acrobat Reader, LibreOffice, Assistance rapide |
| **PC développeur** | Coder | Git, Visual Studio Code, Windows Terminal, PowerShell 7, Node.js, Python |

- **Détails** montre tout le contenu d'un profil avant de le choisir.
- **Enregistrer ma sélection** garde les cases cochées comme un profil personnel, dans `Documents\Click by Chris\Profils`.
- **Exporter** crée un fichier `.json` à garder ou à envoyer à un ami ; **Importer un profil** l'ajoute à « Mes profils ».
- Sur un PC portable, les réglages déconseillés sur portable (plan d'alimentation « Performances élevées ») restent décochés.
- Un profil ne contient que les noms d'éléments de l'outil : il ne peut **rien installer ni exécuter d'autre** que ce que proposent déjà les pages. Un élément inconnu (profil créé avec une autre version) est simplement ignoré, et signalé.

### Applications

- **240 applications** reprises du projet [WinUtil](https://github.com/ChrisTitusTech/winutil), décrites en français et rangées en 12 catégories : Navigateurs, Communication, Multimédia, Gaming, Bureautique & documents, Utilitaires, **Dépannage & assistance à distance**, Diagnostic matériel, Réseau & sécurité, Développement, Outils Microsoft, Partage & auto-hébergement.
- **Recherche** sur le nom et sur l'usage : tapez « pdf », « vpn » ou « mot de passe ».
- Boutons **Installer**, **Désinstaller** et **Tout mettre à jour**.
- Installation avec **winget**, le gestionnaire de paquets officiel de Windows. Les installateurs viennent des sites des éditeurs, et le résultat est vérifié par le code retour de winget.
- Les applications du **Microsoft Store** (WhatsApp, ChatGPT, Assistance rapide…) s'installent aussi.
- Survolez une application pour voir sa description, sa source et si elle est libre (open source).

### Optimisation

- **Optimisation intelligente** : en haut de la page, la carte « Config conseillée pour ce PC fixe » ou « … pour ce PC portable » propose les réglages adaptés au type de PC détecté, avec le pourquoi.
  - **PC fixe** : plan « Performances élevées », enregistrement vidéo en arrière-plan coupé, mode Jeu, Windows allégé (télémétrie, publicités, recherche Bing) et extensions de fichiers affichées.
  - **PC portable** : la même base avec le plan « Utilisation normale », qui ménage la batterie et la chaleur ; l'hibernation n'est pas touchée.
  - Moins de 8 Go de mémoire : « Désactiver les Widgets » et « Réduire les animations » sont ajoutés.
  - En vert, ce qui est déjà en place ; en bleu, ce qui reste à faire. **Cocher cette config** coche exactement ces réglages ; **Voir la config PC fixe / portable** permet de choisir l'autre si la détection s'est trompée.
  - Au premier lancement, si rien n'a été modifié, la config conseillée est cochée d'office : TOUT FAIRE l'applique directement.
- **« Déjà activé »** : l'état actuel de chaque réglage est lu sur le PC (registre, services, plan d'alimentation, hibernation, applications installées). Les réglages déjà en place sont passés par « Appliquer » et TOUT FAIRE, sans rien changer.
- Trois catégories : **SAFE** (confidentialité et confort, sans risque), **GAMING** (mode jeu, plan d'alimentation, Game DVR…) et **AVANCÉ** (réglages plus profonds, signalés). Un seul plan d'alimentation peut être coché à la fois.
- **Avant chaque modification, la valeur d'origine est sauvegardée** : le bouton **Annuler les modifications** remet tout comme avant.
- Un **point de restauration** est proposé avant d'appliquer. Les réglages impossibles à annuler ne s'appliquent que si ce point a bien été créé.

### Dépannage

| Section | Contenu |
|---|---|
| **Prêt en cas de panne** | Ce qui aidera le jour où Windows ne démarre plus : protection du système, point de restauration récent, menu de récupération de Windows, copie automatique du registre, clé de secours, chiffrement BitLocker. Un bouton pour chaque point à préparer, et **Tout préparer** |
| **Clé de secours USB** | Le menu de secours Click by Chris copié sur une clé USB (sans l'effacer) : bilan de la panne, sauvegarde des fichiers, point de restauration, mise à jour bloquée, disque, fichiers système, démarrage, mode sans échec, registre, BitLocker. Voir [Préparer une clé de secours](#préparer-une-clé-de-secours-et-sen-servir) |
| **Assistance à distance** | Assistance rapide (intégrée à Windows), TeamViewer, AnyDesk, RustDesk, UltraViewer : un bouton pour ouvrir, un pour installer |
| **Réparations rapides** | Fichiers système (DISM + SFC), disque, réseau, cache DNS, Windows Update, WinGet, heure, fichiers temporaires, Explorateur, impression, Microsoft Store, cache des icônes, rapport de batterie, connexion automatique |
| **Outils et panneaux Windows** | 20 accès directs : panneau de configuration, programmes, gestion de l'ordinateur, réseau, alimentation, restauration du système, moniteur de fiabilité, diagnostic de la mémoire… |
| **Fonctionnalités Windows** | .NET Framework 3.5, composants multimédias hérités, WSL, Bac à sable, Hyper-V, client NFS, serveur OpenSSH, sauvegarde du registre, menu F8 |

Chaque réparation affiche sa durée estimée et indique si un redémarrage sera nécessaire.

### TOUT FAIRE

Le bouton **TOUT FAIRE** enchaîne, dans l'ordre : point de restauration → structure de dossiers → compatibilité → applications → optimisations → raccourcis. Une fenêtre récapitulative permet de choisir les étapes avant de lancer, et un résumé s'affiche à la fin. Si un profil PC a été choisi, son nom est rappelé dans cette fenêtre, dans le journal et dans le rapport PC (« personnalisé » si la sélection a été modifiée depuis).

### Résumé et conseils pour ce PC

Au lancement, l'outil analyse le PC (en lecture seule). L'accueil affiche aussitôt la carte **Résumé de mon PC** : PC fixe ou portable, système, processeur, mémoire, carte graphique, stockage, puis le bilan et les 3 conseils les plus importants.

La page **Conseils** donne la liste complète, classée du plus important au moins important :

| Niveau | Exemples |
|---|---|
| 🔴 **À faire vite** | Disque système presque plein, aucun antivirus actif, pare-feu coupé, disque qui signale une panne, Windows Update très en retard |
| 🟠 **Conseillé** | Passer à un SSD, mettre à jour le pilote graphique, alléger le démarrage, créer un point de restauration, activer la protection du système, réactiver le menu de récupération de Windows, passer de Windows 10 à Windows 11, redémarrage en attente, batterie usée, périphérique en erreur |
| 🔵 **Bon à savoir** | Mémoire un peu juste, redémarrer de temps en temps, autre disque presque plein, Windows pas activé, copie automatique du registre, clé de secours à préparer, clé de récupération BitLocker à garder |

- Chaque conseil explique **pourquoi** en deux lignes simples, que l'on peut montrer au client.
- Quand l'outil peut agir, un **bouton** le propose : nettoyer, ouvrir Windows Update, créer un point de restauration, voir les pilotes… Rien n'est lancé sans votre accord.
- **Ce qui va bien** est listé à part, et ce qui n'a pas pu être vérifié est signalé au lieu d'être deviné.
- **Copier le résumé** met le résumé et les conseils dans le presse-papiers (sans le nom du PC ni le nom d'utilisateur), et **Envoyer à Click by Chris** ouvre une demande d'aide avec le résumé joint.
- La détection PC fixe ou portable lit le type de boîtier déclaré par le fabricant, puis la présence d'une batterie.

Les textes, les seuils (par exemple « disque presque plein sous 10 % ») et les actions sont dans `config/conseils.json`.

### Mon matériel

La page **Mon matériel** conseille selon le modèle détecté (lecture seule : l'outil explique et vérifie, il ne fait jamais d'overclocking ni d'undervolt à votre place).

- **Vérifications pour jouer et travailler confortablement** : écran branché sur la carte graphique (et pas sur la carte mère), écran réglé à sa fréquence maximale (un écran 144 ou 165 Hz laissé à 60 Hz est l'erreur la plus courante), mémoire en double canal, profil XMP ou EXPO, pilote graphique récent, planification GPU (nécessaire à la génération d'images DLSS), Resizable BAR (cartes NVIDIA RTX), fréquence variable (G-SYNC / FreeSync), mode Jeu, plan d'alimentation et intégrité de la mémoire (avec ce qu'elle protège). Un bouton ouvre le bon réglage de Windows.
- **Processeur** : débloqué ou non (K, X3D…), carte mère et chipset, ce que l'on peut régler (overclocking possible ou non, PBO, températures), mise à jour du BIOS conseillée pour les Intel de 13e et 14e génération, et les processeurs compatibles avec le socket.
- **Carte graphique** : mémoire vidéo, pilote, température, ce que sait faire la carte (DLSS, génération d'images, FSR, XeSS, Reflex, Anti-Lag…) et conseils (limite d'images par seconde selon l'écran, undervolt pas à pas).
- **Mémoire** : chaque barrette (taille, vitesse réelle et prévue, référence, emplacement), emplacements libres, et la barrette compatible à ajouter.
- **Écran** : définition et fréquence réglées, et le maximum possible.
- **Améliorer ce PC** : par quoi commencer sur ce PC, ce qu'il faut vérifier avant d'acheter une pièce, et demande de conseil à Click by Chris avec les infos du PC jointes.

Les familles de cartes graphiques et les sockets sont dans `config/materiel.json`.

### Après une panne

La page **Après une panne** répond à « pourquoi mon PC a planté ? », en lisant les journaux de Windows (lecture seule, 30 derniers jours) :

- **écrans bleus**, avec leur nom et une explication simple (44 codes courants : `VIDEO_TDR_FAILURE`, `INACCESSIBLE_BOOT_DEVICE`, `WHEA_UNCORRECTABLE_ERROR`…), lus dans le journal et dans les fichiers Minidump ;
- **arrêts brutaux** (coupure de courant, bouton maintenu, blocage), **erreurs matérielles**, **erreurs de disque**, **carte graphique bloquée**, **applications qui plantent** et **mises à jour en échec** ;
- la **cause la plus probable** (disque, matériel, mémoire, pilote, carte graphique, fichiers de Windows…) avec quoi faire et un bouton : vérifier le disque, tester la mémoire, réparer Windows, voir les pilotes ;
- si les plantages ont commencé **juste après une mise à jour**, l'outil le dit et propose de la désinstaller.

Section **Mises à jour de Windows** : l'historique avec les dates et les échecs, **Mettre en pause 7 jours** (comme dans Windows Update) puis **Reprendre**, et **Désinstaller la dernière mise à jour** (mise à jour cumulative, avec DISM, après confirmation, avec la pause en option).

Enfin, **Après une réparation : à vérifier** : une liste à cocher (redémarrages, fichiers, point de restauration, « Prêt en cas de panne », pilotes, disque, antivirus, sauvegarde).

**Copier le résumé** met le bilan des plantages dans le presse-papiers (sans le nom du PC ni le nom d'utilisateur), pour l'envoyer à Click by Chris.

### Carnet d'entretien

La page **Carnet d'entretien** répond à « la dernière fois, c'était quand ? ».

- **Noté par Windows** (lu pendant l'analyse, même si l'outil n'a jamais servi sur ce PC) :
  - dernière installation et dernière recherche de mises à jour Windows ;
  - dernière analyse antivirus et dernières définitions de Microsoft Defender ;
  - dernière optimisation des disques (défragmentation ou TRIM faits par Windows) ;
  - dernier point de restauration (en administrateur), dernier redémarrage, date d'installation de Windows.

  En vert ce qui est récent, en orange ce qui est à surveiller (par exemple pas de mise à jour depuis 45 jours), en bleu les simples repères. Ce que Windows ne fournit pas sur un PC (autre antivirus, droits administrateur manquants) est indiqué au lieu d'être deviné.
- **Fait avec Click by Chris Tools** : chaque réparation, optimisation, installation, mise à jour, rapport ou TOUT FAIRE est noté avec la date, le résultat et le détail (survolez une ligne).
- Sur la page **Dépannage**, chaque réparation rapide indique **la dernière fois qu'elle a été faite** (« Dernière fois : 02/12/2026 · il y a 3 jours » ou « Jamais faite avec l'outil sur ce PC »).
- L'accueil affiche le **dernier entretien**, et le carnet est repris dans le **rapport PC** et dans les demandes d'aide (si « Joindre les infos du PC » est coché).
- Le carnet reste **sur le PC** (`%ProgramData%\ClickByChris\carnet.json`, 300 dernières actions) : rien n'est envoyé, il est gardé quand l'outil est mis à jour, et **Effacer** le vide après confirmation. En mode démo, les actions simulées ne sont notées que pour la session.

### Rapport PC

Le bouton **Rapport PC** (barre d'actions) ou **Rapport HTML** (page Infos PC) crée le rapport d'intervention à remettre au client :

- l'en-tête **Click by Chris** avec le logo, la date et une référence d'intervention ;
- des zones à compléter directement dans la page : client, contact, motif, remarques et conseils ;
- **le PC en résumé** : système, processeur, mémoire, carte graphique, fabricant, stockage ;
- le **bilan de santé et les conseils**, du plus important au moins important : espace et état des disques, SSD ou disque dur, antivirus, pare-feu, mises à jour et version de Windows, activation, redémarrage, point de restauration, programmes au démarrage, mémoire, batterie, pilote graphique, périphériques en erreur ;
- les **opérations réalisées** pendant la session (applications, optimisations, réparations…), avec leur résultat et le profil PC utilisé ;
- une zone de signature et vos coordonnées.

Le rapport est **un seul fichier HTML** (le logo est inclus), enregistré dans `Documents\Click by Chris\Rapports`. Il s'ouvre dans le navigateur, où le bouton **Imprimer ou enregistrer en PDF** le transforme en PDF. Il est créé sur le PC : rien n'est envoyé sur Internet.

### Demande d'aide et statistiques anonymes

- **Demande d'aide** (page Contact / Aide) : prénom, moyen de vous répondre (e-mail, pseudo Discord ou téléphone), type de problème et description. Les infos du PC peuvent être jointes : Windows, processeur, mémoire, carte graphique, stockage, le bilan de santé et ses conseils (en version courte) et les erreurs rencontrées dans l'outil, jamais le nom du PC ni le nom d'utilisateur. La demande arrive sur le serveur Discord privé de Click by Chris, avec un numéro (`T-XXXXX`). Sans connexion, elle est copiée et l'outil propose de l'envoyer par Discord ou par e-mail.
- **Statistiques anonymes, facultatives** : au premier lancement, l'outil demande votre accord. Si vous acceptez, il envoie à chaque lancement et à chaque opération : la version de l'outil, la version de Windows, le type de PC, le processeur, la mémoire, la carte graphique, le nom de l'opération, son résultat et sa durée. Vous pouvez changer d'avis à tout moment dans la page Contact / Aide.
- Les deux passent par un petit relais hébergé chez Cloudflare, dont le code est dans le dossier [`relais`](relais). Il protège les liens Discord, bloque les abus et n'enregistre rien.

### Affichage

- **Animation de démarrage « Le yin et le yang »** (5,5 secondes, avec un bruitage) : un yin-yang de lumière jaune et bleue apparaît flou et tourne de plus en plus vite, avec les deux lumières du logo en spirale autour, puis tout se concentre dans un éclair. Les deux C du logo en sortent flous et tournoyants et deviennent nets comme un objectif qui fait le point, les cercles se dessinent, un reflet traverse le logo, puis le logo rejoint sa place dans l'onglet **Click by Chris Tools**. L'animation est dessinée en direct, pas en vidéo : elle est nette sur tous les écrans, 4K compris, et l'outil reste léger. Un clic ou une touche la passe, et l'analyse du PC tourne pendant ce temps. Sur la page de bienvenue : **Revoir l'animation** et l'interrupteur **Son au démarrage**. Pour couper l'animation, mettez `"splash": false` dans `config/settings.json` (et `"splashSound": false` pour le son seul).
- L'outil s'ouvre **en plein écran**. Le bouton en haut à droite, ou la touche **F11**, bascule entre plein écran et fenêtre.
- Pour démarrer en fenêtre, mettez `"startFullScreen": false` dans `config/settings.json`.

---

## Guides pas à pas

### Préparer un PC neuf

1. Lancez l'outil (méthode 1 ou 2). L'analyse du PC démarre toute seule : regardez le **Résumé de mon PC** sur l'accueil, et la page **Conseils** si quelque chose est signalé.
2. Page **Profils PC** : cliquez sur **Choisir** sous le profil qui correspond (PC gamer, bureautique, familial…). Les applications, la compatibilité et les optimisations sont cochées d'un coup.
3. Si besoin, ajustez dans les pages **Applications**, **Compatibilité** et **Optimisation**. Sans profil, Chrome, Discord, VLC, 7-Zip et Notepad++ sont cochées par défaut, et la page Optimisation coche la config conseillée pour ce PC fixe ou portable (les réglages marqués « Déjà activé » seront passés).
4. Cliquez sur **TOUT FAIRE** (ou sur **Lancer TOUT FAIRE** juste après avoir choisi le profil), vérifiez les étapes, puis lancez. La progression s'affiche en bas de la fenêtre et un résumé apparaît à la fin.

### Créer et partager son propre profil

1. Cochez ce que vous voulez dans les pages **Applications**, **Compatibilité** et **Optimisation** (vous pouvez partir d'un profil prêt à l'emploi).
2. Page **Profils PC → Enregistrer ma sélection** : donnez-lui un nom (par exemple « Pack client » ou « PC de Julie »). Il apparaît dans **Mes profils**.
3. **Exporter** crée un fichier `.json` : envoyez-le à un ami, ou gardez-le sur une clé USB pour vos dépannages.
4. Sur l'autre PC : **Profils PC → Importer un profil**, choisissez le fichier, puis **Choisir ce profil**.

### Aider un ami à distance

1. Envoyez-lui la commande d'installation (méthode 1), à coller dans **Terminal** :
   `irm tinyurl.com/ClickByChrisTools | iex`
2. Chez lui : page **Dépannage → Assistance à distance**.
3. **Avec l'Assistance rapide** (`Ctrl + Win + Q`) : c'est **vous** qui cliquez sur « Aider quelqu'un » et qui vous connectez avec votre compte Microsoft. Vous obtenez un code à 6 chiffres que votre ami saisit de son côté.
   **Avec TeamViewer, AnyDesk, RustDesk ou UltraViewer** : c'est l'inverse, il vous donne l'identifiant affiché sur son écran.
4. Une fois connecté, lancez les réparations utiles : réseau, Windows Update, fichiers système…

> Ne prenez la main que sur le PC de personnes qui vous l'ont demandé, et ne laissez jamais un inconnu prendre la main sur le vôtre.

### Diagnostiquer un PC en arrivant chez un client

1. Lancez l'outil : en quelques secondes, l'accueil affiche le **Résumé de mon PC** et les conseils les plus importants.
2. Ouvrez la page **Conseils** : chaque point dit pourquoi il compte. Montrez-les au client pour expliquer ce que vous allez faire.
3. Utilisez les boutons des conseils (nettoyer, Windows Update, point de restauration…), puis cliquez sur **Réanalyser** pour vérifier.
4. Terminez par le **Rapport PC** : le bilan et les conseils y sont, avec les opérations réalisées.

### Préparer une clé de secours (et s'en servir)

**Pendant que le PC marche :**

1. Page **Dépannage → Prêt en cas de panne** : cliquez sur **Tout préparer** (protection du système, point de restauration, menu de récupération de Windows, copie du registre).
2. Branchez une clé USB (32 Go ou plus, en exFAT ou NTFS, pour sauvegarder des photos), cliquez sur **Actualiser**, puis sur **Préparer cette clé**. La clé n'est pas effacée : `SECOURS.cmd`, `LISEZ-MOI.txt` et un dossier `ClickByChris-Secours` y sont ajoutés.
3. Si le disque est chiffré avec BitLocker, vous pouvez cocher **Enregistrer aussi la clé de récupération** : le menu de secours pourra alors déverrouiller le disque tout seul. Rangez la clé USB en lieu sûr, pas avec le PC.
4. Facultatif : **Lecteur de récupération Windows** ouvre l'assistant de Microsoft, qui efface une clé et y copie le menu de récupération de Windows (pour démarrer même si celui du PC est abîmé). Cliquez ensuite sur **Préparer cette clé** : le menu Click by Chris s'ajoute sur la même clé.

**Le jour où Windows ne démarre plus :**

1. Branchez la clé et ouvrez le menu bleu de récupération (il s'ouvre tout seul après 2 ou 3 démarrages ratés) : **Options avancées → Dépannage → Options avancées → Invite de commandes**.
2. Tapez la lettre de la clé suivie de deux-points (`D:`), Entrée, puis `SECOURS` et Entrée. Si le fichier est introuvable, essayez `E:`, `F:`…
3. Commencez toujours par **1** (bilan de la panne, enregistré sur la clé) puis **2** (sauvegarde des fichiers). Le choix **A** explique quoi faire selon la panne : mise à jour bloquée, point de restauration, disque, fichiers système, démarrage, mode sans échec.

Toute réparation demande de taper `OUI`, et tout est noté dans `ClickByChris-Secours\journal.txt`. Pour tester sans panne : maintenez **Maj** en cliquant sur **Redémarrer**, puis **Dépannage → Options avancées → Invite de commandes** : le bilan, la sauvegarde et l'aide ne modifient rien.

### Remettre un rapport à un client

1. Faites votre intervention avec l'outil : applications, optimisations, réparations… Chaque opération est notée pour le rapport.
2. À la fin, cliquez sur **Rapport PC** : le rapport s'ouvre dans le navigateur.
3. Cliquez dans les zones en pointillés pour écrire le nom du client, le motif de l'intervention et vos remarques.
4. Cliquez sur **Imprimer ou enregistrer en PDF** : imprimez-le, ou choisissez « Enregistrer au format PDF » pour l'envoyer par e-mail.

> Le rapport reste aussi sur le PC du client, dans `Documents\Click by Chris\Rapports`.

### Annuler des optimisations

- Page **Optimisation → Annuler les modifications** : les valeurs d'origine sauvegardées sont remises en place.
- Pour revenir plus loin en arrière : page **Dépannage → Restauration du système**, puis choisissez le point créé par l'outil (« ClickByChris - avant optimisation »).

### Mettre à jour toutes les applications

Page **Applications → Tout mettre à jour**. Toutes les applications que winget sait mettre à jour le sont, y compris celles installées sans l'outil.

---

## Sécurité et confidentialité

- **Code source ouvert** : tout ce que fait l'outil est lisible dans ce dépôt.
- **Mode démo** : toutes les actions sont simulées, aucun droit administrateur n'est demandé.
- **Réglages annulables** : sauvegarde automatique avant chaque modification, point de restauration proposé, réglages risqués signalés.
- **Profils PC sans risque caché** : un profil importé ne fait que cocher des cases de l'outil. Il ne peut rien installer ni exécuter d'autre, et vous voyez tout ce qu'il coche avant de lancer quoi que ce soit.
- **Statistiques anonymes, et seulement avec votre accord** : rien n'est envoyé sans votre réponse à la question posée au premier lancement, et ce choix se change dans la page Contact / Aide. Elles ne contiennent jamais de nom, de nom du PC, de fichier ni d'adresse IP (voir [Demande d'aide et statistiques anonymes](#demande-daide-et-statistiques-anonymes)). Les journaux restent sur le PC, dans le dossier `Logs`, et les rapports PC dans `Documents\Click by Chris\Rapports`.
- **Demande d'aide** : elle n'est envoyée que lorsque vous cliquez sur « Envoyer la demande », avec ce que vous avez écrit et, si vous le cochez, les infos du PC et son bilan de santé (sans nom du PC ni nom d'utilisateur).
- **Sources officielles** : les applications sont installées avec winget depuis les sites des éditeurs. Quand une version est publiée dans les Releases, la commande en une ligne vérifie l'empreinte SHA-256 de son zip. Autologon est téléchargé chez Microsoft et sa signature numérique est vérifiée avant lancement.
- **Pas de piratage** : l'outil n'active pas Windows ni Office illégalement. Il affiche seulement l'état d'activation.
- Téléchargez toujours l'outil depuis ce dépôt (ou avec la commande ci-dessus).

Une faille de sécurité ? Voir [SECURITY.md](SECURITY.md).

---

## En cas de problème

<details>
<summary><b>Rien ne s'ouvre quand je lance l'outil</b></summary>

Lancez **`Launch_Debug.cmd`** : c'est le mode démo avec la console visible. Si une erreur s'affiche, faites-en une capture d'écran et envoyez-la (voir [Contact et aide](#contact-et-aide)).
</details>

<details>
<summary><b>Un message d'erreur s'affiche au démarrage</b></summary>

L'erreur est enregistrée dans le dossier **`Logs`** de l'outil : fichier `crash_*.log`, et `interface_assemblee.xaml` si c'est l'interface qui pose problème. Joignez ces fichiers à votre message.
</details>

<details>
<summary><b>« Windows a protégé votre ordinateur » (écran bleu SmartScreen)</b></summary>

Cliquez sur **Informations complémentaires**, puis **Exécuter quand même**. Pour l'éviter, débloquez le zip avant de l'extraire : clic droit → Propriétés → **Débloquer**.
</details>

<details>
<summary><b>« L'exécution de scripts est désactivée sur ce système »</b></summary>

Les lanceurs `.cmd` et la commande en une ligne contournent cette restriction pour l'outil seulement, sans rien changer à votre système. Si vous lancez `ClickByChris.ps1` à la main, utilisez :

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -STA -File .\ClickByChris.ps1
```
</details>

<details>
<summary><b>La commande en une ligne affiche « téléchargement impossible »</b></summary>

Vérifiez la connexion Internet, puis réessayez. Certaines connexions d'entreprise ou d'école bloquent GitHub : utilisez alors la [méthode 2](#méthode-2--télécharger-le-zip) depuis une autre connexion.
</details>

<details>
<summary><b>« winget introuvable » ou les applications ne s'installent pas</b></summary>

Page **Dépannage → Réparer WinGet**, ou installez « App Installer » depuis le Microsoft Store. Le code d'erreur exact de chaque application est indiqué dans la page **Logs**.
</details>

<details>
<summary><b>Une application refuse de s'installer ou de se désinstaller</b></summary>

- Fermez l'application si elle est ouverte, puis recommencez.
- Spotify refuse les droits administrateur : l'outil l'installe automatiquement en mode utilisateur, dans une fenêtre séparée.
- Les applications du Microsoft Store demandent que le Store fonctionne : en cas de blocage, utilisez **Dépannage → Réinitialiser le Microsoft Store**.
</details>

<details>
<summary><b>Mon antivirus bloque l'outil</b></summary>

Les scripts PowerShell téléchargés sur Internet déclenchent parfois une fausse alerte. Le code est entièrement lisible dans ce dépôt. Vérifiez que vous l'avez bien téléchargé ici, puis autorisez le dossier de l'outil dans votre antivirus.
</details>

<details>
<summary><b>Je veux revenir en arrière après une optimisation</b></summary>

Voir [Annuler des optimisations](#annuler-des-optimisations).
</details>

<details>
<summary><b>L'outil est trop grand ou trop petit à l'écran</b></summary>

Appuyez sur **F11** pour passer en fenêtre et la redimensionner, ou mettez `"startFullScreen": false` dans `config/settings.json`.
</details>

**Toujours bloqué ?** Ouvrez un ticket avec le formulaire [« Signaler un problème »](https://github.com/christophe939/ClickByChris-Tools/issues/new/choose). Indiquez la version de l'outil (affichée en bas de la barre latérale), votre version de Windows et le contenu du journal.

---

## Besoin d'un dépannage ? Click by Chris

Click by Chris Tools est l'outil que j'ai créé pour mes propres dépannages. **Click by Chris**, c'est aussi un service de dépannage informatique :

| | |
|---|---|
| **Réparation & installation** | Réparation, installation et configuration de vos appareils |
| **Sauvegarde de données** | Sauvegarde et restauration de vos fichiers |
| **Maintenance & assistance** | Suivi et aide, même à distance |
| **Nettoyage & entretien** | Nettoyage système Android, Apple et Windows |
| **Tous vos appareils** | PC, consoles, téléphones, iPhone, et l'aide pour les sites, le streaming et les jeux |

- **Secteur** : à domicile dans l'Oise (60), et à distance partout en France
- **Réponse rapide garantie**
- **Rapport d'intervention** remis à la fin du dépannage : l'état du PC et tout ce qui a été fait
- [Instagram](https://www.instagram.com/clickbychris60/) · [TikTok](https://www.tiktok.com/@clickbychris60) · [YouTube](https://www.youtube.com/@ClickByChris60) · [Facebook](https://www.facebook.com/profile.php?id=61596768887639) · [Snapchat](https://www.snapchat.com/add/clickbychris60) : **@ClickByChris60**
- Site : [christophe939.github.io](https://christophe939.github.io)
- E-mail : [chris.clickby@gmail.com](mailto:chris.clickby@gmail.com)

---

## Contact et aide

| Moyen | Pour quoi |
|---|---|
| [**Discord ClickByChris**](https://discord.gg/c4jUPmvc7p) | Questions, aide en direct, nouveautés |
| **E-mail** : [chris.clickby@gmail.com](mailto:chris.clickby@gmail.com) | Message privé, demande de dépannage |
| **[Instagram](https://www.instagram.com/clickbychris60/) · [Snapchat](https://www.snapchat.com/add/clickbychris60) · [TikTok](https://www.tiktok.com/@clickbychris60)** : @ClickByChris60 | Actualités et contact Click by Chris |
| [**Tickets GitHub**](https://github.com/christophe939/ClickByChris-Tools/issues) | Signaler un bug ou proposer une idée |

Pour une aide plus rapide, indiquez : la version de l'outil, votre version de Windows, ce que vous avez fait, une capture d'écran et, si possible, le contenu du journal (page **Logs → Copier**).

---

## Pour les développeurs

### Organisation du projet

```
ClickByChris-Tools/
├── ClickByChris.ps1          Point d'entrée (droits administrateur, chargement des modules)
├── Launch_*.cmd              Lanceurs : normal, démo, diagnostic
├── install.ps1               Installation en une ligne (irm … | iex)
├── config/                   Catalogues JSON : applications, compatibilité, optimisations,
│                             dépannage, structure, raccourcis, drivers, profils PC, conseils,
│                             plantages, matériel, accueil et guide (guide.json), réglages
├── src/
│   ├── Core/                 Outils communs, journal
│   ├── Engine/               Moteur : winget, optimisations, dépannage, point de restauration, rapport PC…
│   └── UI/                   Interface WPF : fenêtre, thème, pages XAML, actions
├── assets/                   Logo, icône et images de cette page
├── secours/                  Menu de la clé de secours (SECOURS.cmd, ASCII) et son mode d'emploi
├── relais/                   Relais Cloudflare vers Discord (demandes d'aide, statistiques) et son guide
└── tools/                    Vérifications automatiques et construction de la version (Python)
```

Toutes les opérations longues tournent **en arrière-plan** : l'interface ne se fige jamais, et chaque étape est écrite dans le journal.

### Ajouter une application

Dans `config/apps.json`, ajoutez une ligne dans la catégorie voulue :

```json
{ "name": "LibreOffice", "id": "TheDocumentFoundation.LibreOffice", "desc": "Suite bureautique libre" }
```

L'identifiant se trouve avec `winget search libreoffice`. Pour une application du Microsoft Store : `"id": "msstore:9XXXXXXXXXXX"`. Ajoutez `"default": true` pour qu'elle soit cochée par défaut.

### Ajouter ou modifier un conseil

Les textes des conseils sont dans `config/conseils.json` : niveau (`urgent`, `conseil`, `info`, `unknown` ou `ok`), titre, pourquoi, version courte pour les demandes d'aide (`fact`) et action éventuelle. Les valeurs entre accolades (`{free}`, `{days}`…) sont remplacées par ce qui a été mesuré. La logique qui décide quel conseil afficher est dans `src/Engine/Advice.ps1`. `python3 tools/build.py` vérifie que chaque conseil utilisé existe dans le catalogue, et que chaque action pointe vers une réparation, une page ou des Paramètres valides.

### Ajouter ou modifier un profil PC

Les profils prêts à l'emploi sont dans `config/profiles.json`. Chaque profil liste les identifiants des applications (`apps.json`), les clés des composants de compatibilité (champ `key` de `runtimes.json`) et les identifiants des optimisations (`tweaks.json`). `python3 tools/build.py` vérifie que chaque élément existe.

### Ajouter une réparation ou une optimisation

- **Réparation** : une entrée dans `config/troubleshoot.json` (`fixes`) et le code correspondant dans `Invoke-CbcFix` (`src/Engine/Troubleshoot.ps1`).
- **Optimisation** : une entrée dans `config/tweaks.json`, composée d'actions `registry`, `service`, `powerplan`, `command`, `process` ou `appx`. La sauvegarde pour l'annulation est automatique.
  - « Déjà activé » est calculé à partir des actions : `ifMissing` donne la valeur que Windows utilise quand une clé de registre est absente, `check` décrit ce qu'il faut lire quand l'action ne se vérifie pas d'elle-même (ex. `powercfg /hibernate off`).
  - `group` : deux réglages du même groupe ne peuvent pas être cochés ensemble (ex. les plans d'alimentation).
  - Configs conseillées : `pcConfigs` (`desktop` et `laptop`), avec `tweaks` et des `extras` ajoutés sous condition (`ramBelowGb`). Seuls des réglages à risque faible et annulables y sont acceptés.

### Vérifier et construire une version

Depuis la racine du dépôt (Python 3 et le module `lxml` sont nécessaires) :

```bash
python3 tools/build.py
```

Le script prépare les fichiers pour Windows (UTF-8 avec BOM, fins de ligne CRLF). Il lance six vérificateurs : XAML, syntaxe PowerShell 5.1 et JSON, pièges d'exécution, propriétés WPF, appels de fonctions, et fichiers `.cmd` (étiquettes, parenthèses dans les blocs, `!` et `%`, ASCII). Il crée ensuite dans `dist/` le zip de la Release et son empreinte SHA-256.

Les règles à respecter sont détaillées dans [CONTRIBUTING.md](CONTRIBUTING.md).

---

## Feuille de route

- [x] Interface WPF fidèle aux maquettes, tâches en arrière-plan, mode démo, plein écran
- [x] Optimisations annulables, point de restauration fiable, winget jugé par ses codes retour
- [x] Catalogue de 240 applications, désinstallation et mise à jour globale
- [x] Page Dépannage : assistance à distance, réparations rapides, fonctionnalités Windows
- [x] Installation en une ligne, avec vérification SHA-256 des versions publiées
- [x] Nouveau nom, nouveau logo en haute définition et nouvelle page
- [x] Rapport PC en HTML à remettre au client : bilan de santé, opérations réalisées, impression en PDF
- [x] Demande d'aide (ticket) envoyée au serveur Discord Click by Chris, et statistiques d'utilisation anonymes et facultatives
- [x] Profils PC prêts à l'emploi (« PC gamer », « PC bureautique »…), enregistrables, exportables et importables
- [x] Résumé du PC sur l'accueil et conseils pour ce PC (avec le pourquoi), joints au rapport PC et aux demandes d'aide
- [x] Optimisation intelligente : configs PC fixe et PC portable conseillées, et « Déjà activé » sur chaque réglage
- [x] Carnet d'entretien : la dernière fois que chaque action a été faite sur le PC
- [x] Prêt en cas de panne et clé de secours USB (bilan, sauvegarde et réparations quand Windows ne démarre plus)
- [x] Après une panne : « Pourquoi mon PC a planté ? », historique des mises à jour, pause d'une semaine, désinstallation de la dernière
- [x] Mon matériel : conseils processeur, carte graphique, mémoire et écran selon le modèle, avec la compatibilité des améliorations
- [x] Mode Simple pour les clients, accueil « Que voulez-vous faire ? » et guide de démarrage
- [x] Animation de démarrage « La fusion » (logo en yin et yang) et onglet de bienvenue Click by Chris Tools
- [x] Animation « Le yin et le yang » avec mise au point du logo, reflet et bruitage de démarrage
- [ ] Réglages supplémentaires dans Optimisation (préférences Windows, DNS, plans d'alimentation) et profils Windows Update
- [ ] Lecteur de musique pendant les opérations (en attente)

L'historique détaillé des versions est dans [CHANGELOG.md](CHANGELOG.md).

---

## Crédits et licence

- Créé par **Click by Chris** ([@christophe939](https://github.com/christophe939)).
- Le catalogue d'applications et une partie des réparations sont repris et adaptés de [**WinUtil**](https://github.com/ChrisTitusTech/winutil) de Chris Titus Tech (licence MIT). Détails dans [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
- Distribué sous **licence MIT** : voir [LICENSE](LICENSE).

<div align="center">

Si l'outil vous a rendu service, laissez une ⭐ au dépôt et parlez-en autour de vous !

</div>
