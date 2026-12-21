# Journal des versions

## [2.0.0-alpha.20] — 2026-12-21

### Corrigé : l'animation de démarrage ne se lançait pas
- Sur les PC où les **effets d'animation de Windows** sont désactivés (Paramètres > Accessibilité > Effets visuels, ou réglage « meilleures performances »), l'outil sautait l'animation sans rien dire. Elle se lance maintenant dans tous les cas. Pour la couper, mettez `"splash": false` dans `config/settings.json` > `window`.
- Le **journal** (page Logs) dit maintenant si l'animation s'est lancée (« Animation de démarrage lancée… »), pourquoi elle est coupée, ou à quelle étape elle a échoué, avec la ligne du code.

### Nouveau : l'animation « Le yin et le yang », avec un bruitage
- **Le yin et le yang de lumière** : un vrai yin-yang jaune et bleu (les couleurs du logo) apparaît flou, tourne de plus en plus vite pendant que les deux lumières du logo tournent autour en spirale, puis il se concentre en un point.
- **L'impact** : éclair, trait de lumière, onde de choc et étincelles.
- **La mise au point** : les deux C du logo sortent de l'éclair, flous et tournoyants, et deviennent nets comme un objectif d'appareil photo qui fait le point. Les deux cercles se dessinent en tournant, du flou au net, puis le « BY » apparaît et un **reflet de lumière** traverse le logo.
- **Le nom** « Click by Chris Tools » passe du flou au net, puis la lumière s'ouvre et le logo rejoint sa place sur la page de bienvenue. De la **poussière de lumière** dérive pendant toute l'animation.
- **Bruitage de démarrage** (`assets/splash/demarrage.wav`, créé pour l'outil) : une montée qui tourne avec les lumières, un gros impact grave au moment de l'éclair, un tintement pour le « BY », un scintillement sur le reflet, puis un souffle pendant le passage à l'outil. Il est calé sur l'image.
- **Page de bienvenue** : lien **Revoir l'animation** et interrupteur **Son au démarrage** (le choix est gardé, même après une mise à jour). Le son peut aussi être coupé par défaut avec `"splashSound": false` dans `config/settings.json` > `window`.
- L'animation dure environ 5,5 secondes ; un clic ou une touche la passe et coupe le son.

### Technique
- `src/UI/UI.Splash.ps1` : courbes de vitesse identiques à l'aperçu (`KeySpline`), yin-yang dessiné en formes vectorielles, reflet limité au dessin du logo (masque d'opacité), son joué avec `System.Media.SoundPlayer` (chargé avant l'affichage, lancé juste avant l'image).

## [2.0.0-alpha.19] — 2026-12-21

### Nouveau : l'animation de démarrage « La fusion » et l'onglet Click by Chris Tools
- **Animation de démarrage** (environ 5 secondes) :
  1. **Le yin et le yang** : la lumière jaune et la lumière bleue du logo tournent l'une autour de l'autre en spirale, avec leurs traînées, et dessinent les deux cercles du logo.
  2. **La fusion** : elles se percutent au centre, avec un éclair, un trait de lumière, une onde de choc et des étincelles.
  3. **Le logo** : les deux C sortent de l'éclair en tournoyant et se verrouillent, puis le « BY » apparaît, avec un halo.
  4. **Le nom** « Click by Chris Tools », avec « Entretenir · Réparer · Améliorer ».
  5. **Le passage à l'outil** : la lumière s'ouvre et le logo vole jusqu'à sa place sur la page de bienvenue, puis les textes apparaissent un par un.
- L'animation est **dessinée en direct par l'outil, pas en vidéo** : elle est nette sur tous les écrans, 4K compris, et le téléchargement reste léger. Le logo est découpé en calques dans `assets/splash`.
- Un **clic** ou une **touche** passe l'animation. L'**analyse du PC** tourne pendant l'animation, et ses résultats s'affichent juste après, pour que l'animation reste fluide. Sans accélération graphique, le flou et les halos sont retirés pour la même raison.
- L'animation ne s'affiche pas quand les **animations de Windows sont désactivées** (accessibilité). Pour la couper, mettez `"splash": false` dans `config/settings.json` > `window`.
- **Onglet « Click by Chris Tools »** : le logo et le nom en haut du menu deviennent un onglet, qui s'ouvre au lancement. La page de bienvenue affiche :
  - « Bienvenue sur Click by Chris Tools » et « Parcourez l'outil pour entretenir, réparer et améliorer votre PC, en toute simplicité » ;
  - « Cliquez sur Accueil pour commencer vos dépannages ou vos optimisations » ;
  - les boutons **Commencer**, qui mène à l'accueil, et **Revoir le guide** ;
  - le résultat de l'analyse du PC, par exemple « PC analysé : 3 conseils à voir », avec un lien vers les conseils.
- Le guide de démarrage et la question des statistiques anonymes attendent la fin de l'animation. La première bulle du guide s'affiche sur la page de bienvenue.

### Technique
- Nouveaux fichiers : `src/UI/UI.Splash.ps1`, `src/UI/Pages/Welcome.xaml`, et le logo découpé en calques dans `assets/splash` (cercle jaune, cercle bleu, les deux C, « BY », logo complet).
- `tools/check_xaml.py` connaît les transformations WPF (rotation, échelle, déplacement) et les `Run`.

## [2.0.0-alpha.18] — 2026-12-21

### Nouveau : un outil clair pour un client autonome
- **Mode Simple ou Complet** (en bas du menu). Le mode Simple garde les pages du quotidien : Accueil, Infos PC, Mon matériel, Conseils, Applications, Optimisation, Drivers, Dépannage, Après une panne et Contact / Aide. Dans la barre d'actions, il garde Scan PC, Restauration et Rapport PC. Le mode Complet affiche tous les outils du technicien (profils PC, compatibilité, outils, raccourcis, carnet, logs, assistant TOUT FAIRE). Le mode Simple est choisi au premier lancement ; le choix est gardé, même après une mise à jour.
- **« Que voulez-vous faire ? »** en haut de l'accueil, avec 8 cartes : Mon PC est lent, Réparer un problème, Mon PC a planté, Me protéger des pannes, Installer des logiciels, Bien régler mon matériel, Alléger Windows, Demander de l'aide. Chaque carte ouvre la bonne page.
- **Guide de démarrage** au premier lancement : 6 bulles qui entourent les endroits utiles (accueil, résumé du PC, menu, barre d'actions, aide). Boutons Passer, Précédent et Suivant ; touches Échap et flèches. On peut le revoir avec « Revoir le guide » en bas du menu, ou avec la touche F1. La question des statistiques anonymes attend la fin du guide.
- **Infobulles en langage simple** sur chaque page du menu, pour savoir à quoi elle sert.
- **Page Contact / Aide** : ajout de YouTube, Facebook et du site Click by Chris à côté d'Instagram, Snapchat et TikTok.

### Technique
- Nouveaux fichiers : `src/UI/UI.Guide.ps1` et `config/guide.json` (cartes, bulles du guide, pages et boutons du mode Simple). Ce fichier est vérifié par `tools/check_ps.py` : pages, icônes, éléments entourés, et éléments du guide qui ne doivent pas être masqués en mode Simple.
- Choix enregistrés dans `config/settings.user.json` > `ui` (`mode`, `tutorialSeen`), fichier gardé lors des mises à jour.

## [2.0.0-alpha.17] — 2026-12-21

### Nouveau
- **Page « Mon matériel »** (après Infos PC) : conseils selon le modèle du processeur, de la carte graphique, de la mémoire et de l'écran, et ce qui est compatible pour améliorer le PC. L'outil explique et vérifie : il ne fait jamais d'overclocking ni d'undervolt à votre place.
  - **Vérifications** : écran principal branché sur la carte mère alors que le PC a une carte graphique (erreur très courante), fréquence réglée de chaque écran par rapport à son maximum, mémoire en double canal (et barrettes mal placées), vitesse de la mémoire (profil XMP ou EXPO), pilote graphique, planification GPU accélérée (nécessaire à la génération d'images DLSS des RTX 40 et 50), Resizable BAR (NVIDIA RTX, lu avec nvidia-smi), fréquence variable de Windows, mode Jeu, plan d'alimentation, intégrité de la mémoire (conseil : la laisser activée, elle protège Windows contre des attaques). Bouton vers le bon réglage de Windows.
  - **Processeur** : débloqué ou non, carte mère et chipset, ce qu'on peut régler, températures, mise à jour du BIOS conseillée pour les Intel de 13e et 14e génération, processeurs compatibles avec le socket.
  - **Carte graphique** : mémoire vidéo réelle (au-delà de 4 Go), pilote, température (NVIDIA), ce que sait faire la carte (DLSS, génération d'images, FSR, XeSS, Reflex, Anti-Lag, Smart Access Memory…), limite d'images par seconde conseillée selon l'écran.
  - **Mémoire** : chaque barrette (taille, vitesse réelle et prévue d'après sa référence, marque, emplacement), emplacements libres et barrette compatible à ajouter. Mémoire soudée (LPDDR) reconnue. Pas de conseil XMP sur PC portable ni sur les cartes mères Intel qui bloquent la vitesse de la mémoire (H410, B460, H510, H610…).
  - **Écran** : définition et fréquence réglées, maximum possible, modèle.
  - **Améliorer ce PC** : par quoi commencer sur ce PC (SSD si Windows est sur un disque dur, 16 Go de mémoire), ce qu'il faut vérifier avant d'acheter une pièce (mémoire, SSD, carte graphique, processeur), et demande de conseil à Click by Chris avec les infos du PC jointes.
- Nouveaux conseils : écran branché sur la carte mère, écran réglé sous sa fréquence maximale, mémoire en simple canal, barrettes sur le même canal, mémoire plus lente que prévu (XMP/EXPO).

### Technique
- Nouveaux fichiers : `src/Engine/Hardware.ps1` (relevé pendant l'analyse du PC, fréquences réelles des écrans via l'API Windows EnumDisplaySettings), `src/UI/UI.Hardware.ps1`, `src/UI/Pages/Hardware.xaml`, `config/materiel.json` (familles de cartes graphiques, sockets), vérifié par `tools/check_ps.py`.

## [2.0.0-alpha.16] — 2026-12-21

### Nouveau
- **Page « Après une panne »** (après Dépannage).
- **Pourquoi mon PC a planté ?** : lecture des journaux de Windows sur 30 jours (lecture seule).
  - écrans bleus avec leur nom et une explication simple (44 codes courants), lus dans le journal et, en administrateur, dans les fichiers Minidump (même si le journal a été vidé) ;
  - arrêts brutaux (coupure de courant, blocage, bouton d'alimentation maintenu), erreurs matérielles (WHEA), erreurs de disque (avec le numéro du disque, pour repérer une clé USB), carte graphique qui ne répondait plus, applications qui plantent, mises à jour en échec ;
  - **cause la plus probable** et autres pistes, avec quoi faire et un bouton (vérifier le disque, tester la mémoire, réparer Windows, voir les pilotes, réparer Windows Update…) ;
  - si les plantages ont commencé **dans les 72 heures après une mise à jour**, l'outil le signale et propose de la désinstaller ou de mettre les mises à jour en pause ;
  - **Copier le résumé** (sans nom du PC ni nom d'utilisateur).
- **Mises à jour de Windows** : historique avec dates et résultats (les définitions de Microsoft Defender sont comptées à part), **Mettre en pause 7 jours** et **Reprendre** (comme dans Windows Update), **Désinstaller la dernière mise à jour** cumulative (avec DISM, après confirmation, pause d'une semaine cochée par défaut), liens vers Windows Update et son historique.
- **Après une réparation : à vérifier** : liste à cocher, avec un bouton quand l'outil peut aider.
- Nouveaux conseils : écrans bleus récents (« À faire vite » à partir de 3 en 30 jours), arrêts brutaux, erreurs de disque, aucun plantage, mises à jour en pause. Ils apparaissent aussi dans le rapport PC et dans les demandes d'aide.

### Technique
- Nouveaux fichiers : `src/Engine/Crash.ps1`, `src/Engine/Updates.ps1`, `src/UI/UI.Crash.ps1`, `src/UI/Pages/Crash.xaml`, `config/plantages.json` (codes d'écran bleu, causes et conseils, liste « à vérifier ») ; `tools/check_ps.py` vérifie ce catalogue.
- Requêtes XPath sur les journaux : un fournisseur absent ne fait pas échouer l'analyse, et « aucun événement » n'est pas une erreur.

## [2.0.0-alpha.15] — 2026-12-21

### Nouveau
- **Prêt en cas de panne** (en tête de la page Dépannage) : ce qui fera la différence le jour où Windows ne démarre plus, vérifié pendant l'analyse du PC.
  - protection du système (points de restauration) sur le disque Windows, point de restauration récent, menu de récupération de Windows (WinRE), copie automatique du registre, clé de secours, chiffrement BitLocker et clé de récupération ;
  - un bouton pour chaque point à préparer, et **Tout préparer** : active la protection du système (avec au moins 5 % du disque réservé aux points de restauration, jamais moins qu'avant), crée un point de restauration, réactive le menu de récupération, active la copie du registre et en fait une première tout de suite.
- **Clé de secours USB** : le menu de secours Click by Chris (`SECOURS.cmd`) copié sur une clé USB, sans l'effacer, avec son mode d'emploi. Depuis l'invite de commandes du menu de récupération de Windows, il trouve Windows tout seul (même si les lettres des disques ont changé) et propose :
  - **bilan de la panne** enregistré sur la clé, sans rien modifier : disques et partitions, BitLocker, mise à jour restée en attente, dernières mises à jour et derniers pilotes installés, points de restauration lisibles, état du registre et de sa copie, écrans bleus (minidumps copiés), rapport de réparation automatique (SrtTrail), journaux de Windows, configuration du démarrage, avec un résumé et des conseils ;
  - **sauvegarde des fichiers** sur la clé (Bureau, Documents, Images, Vidéos, Musique, Téléchargements, Favoris, OneDrive), avec la taille de chaque dossier et la place libre sur la clé ;
  - revenir à un point de restauration, annuler une mise à jour restée bloquée, vérifier le disque, réparer les fichiers système et le démarrage, mode sans échec au prochain démarrage (et retour au démarrage normal) ;
  - outils avancés : remettre le registre depuis sa copie automatique ou depuis un point de restauration (le registre actuel est toujours copié avant, pour pouvoir annuler), déverrouiller un disque BitLocker, explorateur de fichiers, disques et lettres ;
  - toute réparation demande de taper OUI, avertit de ne pas éteindre le PC, et tout est noté dans `journal.txt` sur la clé. Lancé depuis un Windows qui fonctionne, le menu passe en mode test (bilan et sauvegarde seulement).
- En préparant la clé, la **clé de récupération BitLocker** peut y être enregistrée (case à cocher, décochée par défaut) : le menu de secours déverrouille alors le disque tout seul.
- **Lecteur de récupération Windows** : ouvre l'assistant de Microsoft (après explication) ; le menu Click by Chris peut ensuite être ajouté sur la même clé.
- Nouveaux conseils : protection du système désactivée ou interdite, menu de récupération désactivé, copie du registre, clé de secours à préparer, BitLocker (clé de récupération à garder, protection en pause). Ils apparaissent aussi dans le rapport PC et dans le bilan joint aux demandes d'aide.

### Modifié
- Après un point de restauration créé avec l'outil, les conseils et la carte « Prêt en cas de panne » se mettent à jour sans relancer l'analyse.
- Secteur Click by Chris : à domicile dans l'Oise (60), et à distance partout en France (page Contact et README).

### Technique
- Nouveaux fichiers : `src/Engine/Rescue.ps1`, `src/UI/UI.Rescue.ps1`, `secours/SECOURS.cmd` (ASCII : la console de récupération affiche mal les accents) et `secours/LISEZ-MOI.txt`.
- Actions de conseil `ready` (préparation de la page Dépannage) et `url` (page web en https) ; préparations décrites dans `config/troubleshoot.json` (`ready`, `rescue`).
- `tools/check_cmd.py` vérifie les fichiers `.cmd` (étiquettes, parenthèses dans les blocs, `!` et `%`, ASCII) ; `tools/check_ps.py` vérifie les préparations et les nouvelles actions.

## [2.0.0-alpha.14] — 2026-12-02

### Nouveau
- **Carnet d'entretien** (nouvelle page, après Conseils) : « la dernière fois, c'était quand ? ».
  - **Noté par Windows**, lu pendant l'analyse du PC : dernière installation et dernière recherche de mises à jour Windows, dernière analyse antivirus et définitions de Microsoft Defender, dernière optimisation des disques (défragmentation ou TRIM), dernier point de restauration, dernier redémarrage et date d'installation de Windows. En vert : récent ; en orange : à surveiller ; en bleu : simple repère.
  - **Fait avec Click by Chris Tools** : chaque réparation, optimisation (et annulation), installation, désinstallation, mise à jour des applications, fonctionnalité Windows, raccourcis, rapport PC, point de restauration et TOUT FAIRE (avec chacune de ses étapes) est noté avec la date, le résultat et le détail.
  - **Copier le carnet** et **Effacer** (après confirmation ; les dates de Windows ne sont pas touchées).
- Page **Dépannage** : chaque réparation rapide affiche **la dernière fois qu'elle a été faite** (ex. « Vider le cache DNS — Dernière fois : 02/12/2026 · il y a 3 jours »).
- **Dernier entretien** sur l'accueil (carte « Résumé de mon PC ») et dans « Copier le résumé ».
- Le **rapport PC** a une section « Carnet d'entretien » (dates de Windows + 15 dernières actions de l'outil).
- Les demandes d'aide avec « Joindre les infos du PC » indiquent le dernier entretien fait avec l'outil.

### Technique
- Carnet gardé sur le PC dans `%ProgramData%\ClickByChris\carnet.json` (300 dernières actions, rien n'est envoyé) ; un fichier abîmé est mis de côté au lieu d'être écrasé. En mode démo, rien n'est écrit : les actions simulées sont notées pour la session seulement.
- Chaque tâche indique ce qu'elle note dans le carnet (`Start-CbcTask -CarnetKey`) ; nouveaux fichiers `src/Engine/Carnet.ps1`, `src/UI/UI.Carnet.ps1` et `src/UI/Pages/Carnet.xaml`.

## [2.0.0-alpha.13] — 2026-12-02

### Nouveau
- **Optimisation intelligente** : la page Optimisation commence par une carte « Config conseillée pour ce PC fixe » ou « … pour ce PC portable », selon le type de PC détecté pendant l'analyse.
  - **PC fixe** : plan « Performances élevées », enregistrement vidéo en arrière-plan coupé, mode Jeu, et Windows allégé (télémétrie, publicités, recherche Bing, extensions de fichiers affichées) ;
  - **PC portable** : même base, mais avec le plan « Utilisation normale » qui ménage la batterie et la chaleur, et rien qui touche à l'hibernation ;
  - sur un PC de moins de 8 Go de mémoire, la config ajoute « Désactiver les Widgets » et « Réduire les animations », et dit pourquoi ;
  - chaque réglage de la config est affiché en vert s'il est déjà en place, en bleu s'il reste à faire ;
  - « Cocher cette config » coche exactement ces optimisations ; « Voir la config PC fixe / portable » permet de prendre l'autre si la détection s'est trompée ;
  - au premier lancement, si rien n'a encore été modifié, la config conseillée est cochée automatiquement : TOUT FAIRE l'applique directement.
- **« Déjà activé »** sur chaque réglage de la page Optimisation : l'outil lit l'état actuel du PC (registre, services, plan d'alimentation, hibernation, applications installées) pendant l'analyse et après chaque optimisation. « Activé en partie » et « Indisponible sur ce PC » sont aussi signalés.
- « Appliquer » et TOUT FAIRE **passent les réglages déjà en place** (« Déjà activé sur ce PC : rien à changer ») ; la fenêtre de confirmation les liste avant de lancer.
- Nouveau réglage dans SAFE : **plan d'alimentation « Utilisation normale »** (équilibré), conseillé sur les portables.
- Nouveaux conseils : portable en « Performances élevées » (la batterie se vide plus vite), PC fixe en « Économies d'énergie », et « Optimisations conseillées pour ce PC » avec ce qui reste à faire. Ils apparaissent aussi dans le rapport PC et dans le bilan joint aux demandes d'aide.

### Modifié
- Les deux plans d'alimentation ne peuvent plus être cochés en même temps : cocher l'un décoche l'autre.
- Si le plan « Performances élevées » n'existe pas sur le PC (fréquent sur les PC récents en veille moderne), il est signalé « Indisponible sur ce PC » et ignoré, au lieu de finir en erreur.
- `config/tweaks.json` : configs `pcConfigs`, groupes de réglages (`group`), valeur par défaut de Windows quand une clé de registre est absente (`ifMissing`) et vérification d'état (`check`) ; `tools/check_ps.py` vérifie que les configs ne contiennent que des réglages sûrs et annulables, et rien de déconseillé sur portable.

## [2.0.0-alpha.12] — 2026-12-02

### Nouveau
- **Résumé de mon PC** sur l'accueil : PC fixe ou portable, système, processeur, mémoire, carte graphique et stockage, avec le bilan et les 3 conseils les plus importants. Boutons « Voir tous les conseils », « Copier le résumé », « Rapport PC complet » et « Envoyer à Click by Chris ».
- **Page Conseils** (après Infos PC) : bilan de santé et conseils pour ce PC, classés « À faire vite », « Conseillé » et « Bon à savoir ».
  - chaque conseil explique pourquoi en deux lignes simples, et propose un bouton quand l'outil peut agir (nettoyer, Windows Update, point de restauration, pilotes, démarrage…) ; rien n'est lancé sans accord ;
  - « Ce qui va bien » et « Non vérifié » sont listés à part ;
  - « Réanalyser » relance l'analyse, par exemple après un nettoyage.
- Nouvelles vérifications : pare-feu (en tenant compte des pare-feu d'autres éditeurs), état des disques (panne signalée), périphériques en erreur, dernier point de restauration, programmes au démarrage, version de Windows (Windows 10, versions de Windows 11 qui ne sont plus mises à jour), pilote d'affichage de base.
- Le **rapport PC** présente le bilan de santé et les conseils du plus important au moins important, avec un résumé en haut.
- La **demande d'aide** joint le bilan de santé en version courte (sans nom), et le relais Cloudflare 1.1.0 l'affiche dans Discord.
- Textes, seuils et actions des conseils dans `config/conseils.json` ; `tools/check_ps.py` vérifie le catalogue et son lien avec le moteur.

### Modifié
- Détection PC fixe ou portable plus sûre : type de boîtier déclaré par le fabricant d'abord, puis présence d'une batterie (une batterie d'onduleur ne trompe plus l'outil). Le type de PC apparaît aussi dans « Copier le rapport ».
- Le bilan de santé est fait au lancement (pendant l'analyse du PC) ; il ne cherche plus de batterie sur un PC fixe.

## [2.0.0-alpha.11] — 2026-12-02

### Nouveau
- **Profils PC** (nouvelle page, après Infos PC) : un profil coche d'un coup les applications, les composants de compatibilité et les optimisations adaptés à un usage.
  - 7 profils prêts à l'emploi : PC gamer, PC bureautique, PC familial, PC étudiant, PC création, PC simple (parents, grands-parents, avec l'Assistance rapide) et PC développeur ;
  - « Détails » montre tout le contenu d'un profil avant de le choisir ; après le choix, l'outil propose de lancer TOUT FAIRE ;
  - « Enregistrer ma sélection » garde les cases cochées comme un profil personnel (dans `Documents\Click by Chris\Profils`) ;
  - « Exporter » et « Importer un profil » : un fichier `.json` à garder ou à partager ;
  - sur un PC portable, les réglages déconseillés sur portable restent décochés ;
  - un profil ne peut que cocher des cases de l'outil : il ne peut rien installer ni exécuter d'autre. Les éléments inconnus sont ignorés et signalés.
- Le profil PC choisi est rappelé dans l'assistant TOUT FAIRE, dans le journal et dans le rapport PC (« personnalisé » si la sélection a été modifiée depuis).
- Accueil : bouton « Choisir un profil PC » à côté de TOUT FAIRE, et une étape de plus dans « Étapes à suivre ».

### Modifié
- Page Optimisation : SAFE, GAMING et AVANCÉ s'appellent maintenant des « catégories », pour ne pas les confondre avec les profils PC.
- Les composants de la page Compatibilité ont un identifiant fixe (`key` dans `config/runtimes.json`), utilisé par les profils.
- Mise à jour avec la commande en une ligne : le dossier `Profils` du mode démo est conservé.

## [2.0.0-alpha.10] — 2026-12-02

### Nouveau
- **Demande d'aide** dans la page Contact / Aide :
  - prénom, moyen de répondre, type de problème et description ;
  - infos du PC jointes si on le souhaite (sans nom du PC ni nom d'utilisateur) ;
  - la demande arrive sur le serveur Discord Click by Chris, avec un numéro (`T-XXXXX`) ;
  - sans connexion, la demande est copiée et l'outil propose Discord ou l'e-mail.
- **Statistiques anonymes et facultatives** : accord demandé au premier lancement, interrupteur dans la page Contact / Aide. Une ligne par lancement (version, Windows, type de PC, processeur, mémoire, carte graphique) et par opération (nom, résultat, durée). Jamais de nom, de nom du PC, de fichier ni d'adresse IP.
- **Relais Cloudflare** (dossier `relais`) entre l'outil et Discord : les liens Discord restent secrets, les messages sont vérifiés (mentions bloquées, limites anti-spam), rien n'est enregistré. Guide d'installation pas à pas inclus. Le relais officiel est en ligne (`https://relais.clickbychris.workers.dev`) et déjà réglé dans l'outil.

### Modifié
- Les réglages personnels (`config/settings.user.json`) gardent désormais plusieurs sections : enregistrer les chemins de la page Outils n'efface plus le choix des statistiques.
- Ressource « Signaler un bug » : pour les bugs de l'outil (issues GitHub), à ne pas confondre avec la demande d'aide.

## [2.0.0-alpha.9] — 2026-11-28

### Corrigé
- Rapport PC imprimé : la mise en page « petit écran » ne s'applique plus sur une feuille A4. Le rapport garde ses colonnes, comme à l'écran.
- Rapport PC imprimé : le navigateur n'ajoute plus son en-tête et son pied de page (adresse du fichier sur le PC, date). Les marges sont gérées par le rapport, sur chaque page.

### Nouveau
- Bilan de santé : un disque de données ou de sauvegarde presque plein (moins de 10 % libres) est signalé.
- Bilan de santé : l'usure de la batterie est aussi lue avec le rapport de batterie de Windows, quand les informations WMI ne sont pas disponibles (le cas de beaucoup de PC portables).

## [2.0.0-alpha.8] — 2026-11-28

### Nouveau
- **Rapport PC en HTML**, à remettre au client : bouton **Rapport PC** dans la barre d'actions, et **Rapport HTML** dans la page Infos PC.
  - En-tête Click by Chris avec le logo, la date et une référence d'intervention.
  - Zones à compléter dans la page : client, contact, motif, remarques et conseils.
  - Le PC en résumé et un **bilan de santé** avec des conseils : espace disque, SSD, activation, antivirus, mises à jour Windows, redémarrage en attente, mémoire, batterie, pilote graphique.
  - Les **opérations réalisées** pendant la session, avec leur résultat.
  - Un bouton **Imprimer ou enregistrer en PDF** et une zone de signature.
- Le rapport est un seul fichier, enregistré dans `Documents\Click by Chris\Rapports`. Il est créé sur le PC, rien n'est envoyé sur Internet.
- Accueil : nouvelle étape « Créer le rapport PC à remettre au client ».

### Modifié
- Une mise à jour avec la commande en une ligne garde aussi le dossier `Rapports` de l'outil (rapports créés en mode démo).

## [2.0.0-alpha.7] — 2026-11-28

### Nouveau
- **Page Contact** : les réseaux sociaux Click by Chris (Instagram, Snapchat, TikTok : @ClickByChris60), et une présentation du service de dépannage (Oise et Seine-et-Marne).

### Corrigé
- Le badge « MODE DÉMO » en bas de la barre latérale n'est plus coupé : le texte passe à la ligne si la place manque.

## [2.0.0-alpha.6] — 2026-11-27

### Nouveau
- **Nouveau nom : Click by Chris Tools** (dépôt `ClickByChris-Tools`), aligné sur la marque Click by Chris.
- **Nouveau logo en haute définition**, à fond transparent, et une icône dédiée pour la fenêtre et la barre des tâches.
- **Nouvelle page GitHub** : bannière, présentation complète, services Click by Chris et contact.
- **La commande d'installation marche sans version publiée** : si les Releases sont vides, elle récupère directement la version du dépôt.

### Modifié
- Commande d'installation : `irm https://raw.githubusercontent.com/christophe939/ClickByChris-Tools/main/install.ps1 | iex`.
- L'outil s'installe dans `%LOCALAPPDATA%\ClickByChris-Tools`, avec le raccourci **Click by Chris Tools** dans le menu Démarrer.

## [2.0.0-alpha.5] — 2026-11-27

### Nouveau
- **README entièrement réécrit** : présentation, démarrage rapide, rôle de chaque page, guides pas à pas, sécurité, solutions aux problèmes courants, contact.
- **Nouvelle installation en une ligne** (`irm … | iex`) :
  - télécharge la dernière version publiée et vérifie son empreinte SHA-256 ;
  - installe l'outil dans `%LOCALAPPDATA%\ClickByChris-Tools`, en gardant les journaux et les réglages personnels lors d'une mise à jour ;
  - ajoute un raccourci au menu Démarrer ;
  - option `-Demo` pour découvrir l'outil sans rien modifier.
- Formulaires GitHub pour signaler un problème ou proposer une idée, guide de contribution (`CONTRIBUTING.md`) et politique de sécurité (`SECURITY.md`).
- Les outils de vérification et de construction (`tools/`) sont inclus dans le dépôt.

### Corrigé
- Assistance rapide : c'est la personne qui aide qui obtient le code à 6 chiffres, et la personne aidée qui le saisit. Le texte de la page Dépannage disait l'inverse.

## [2.0.0-alpha.4] — 2026-11-27

### Nouveau
- **240 applications** reprises de WinUtil (Chris Titus Tech, licence MIT), traduites et rangées en 12 catégories, dont **Dépannage & assistance à distance** (Assistance rapide, TeamViewer, AnyDesk, RustDesk, UltraViewer, Malwarebytes, outils Sysinternals, désinstalleurs, pilotes…).
- Page Applications : filtres par catégorie, recherche sur le nom et l'usage (« pdf », « vpn »…), colonnes automatiques, boutons **Désinstaller** et **Tout mettre à jour**.
- Applications du Microsoft Store (identifiants `msstore:`), par exemple WhatsApp, ChatGPT et l'Assistance rapide.
- Nouvelle page **Dépannage** :
  - assistance à distance : ouvrir ou installer chaque outil, avec un mode d'emploi pour aider un ami ;
  - 14 réparations rapides : fichiers système (DISM + SFC), disque, réseau, cache DNS, Windows Update, WinGet, heure, fichiers temporaires, Explorateur, impression, Microsoft Store, cache des icônes, rapport de batterie, connexion automatique ;
  - 20 panneaux et outils Windows ;
  - 10 fonctionnalités Windows (.NET 3.5, WSL, Bac à sable, Hyper-V, NFS, OpenSSH, sauvegarde du registre, menu F8…).

### Différences volontaires avec WinUtil
- « Réparer Windows Update » ne supprime que les réglages qui bloquent les mises à jour : WinUtil efface toutes les stratégies du PC (registre et stratégies de groupe).
- Autologon n'est lancé qu'après vérification de sa signature Microsoft.
- Les runtimes .NET et Visual C++ restent dans la page Compatibilité.

## [2.0.0-alpha.3] — 2026-11-26

### Nouveau
- **Plein écran au démarrage** : la fenêtre occupe tout l'écran, barre des tâches comprise.
- Le bouton en haut à droite, ou la touche **F11**, bascule entre plein écran et fenêtre redimensionnable. Le double-clic sur la barre du haut, Win+Haut et Win+Bas passent aussi d'un mode à l'autre.
- Réglage `window.startFullScreen` dans `config/settings.json` pour démarrer en fenêtre.

### Corrigé
- La demande de confirmation à la fermeture (opération en cours) est rattachée à la fenêtre principale et ne peut plus passer derrière.

## [2.0.0-alpha.2] — 2026-11-26

### Corrigé
- Plantage au démarrage pendant la création des cartes « Infos PC » (« La propriété HorizontalAlignment est introuvable ») : dans `New-CbcIconTile` et `New-CbcCategoryCard`, une variable locale portait le même nom qu'un paramètre texte (PowerShell ne distingue pas les majuscules), ce qui transformait l'élément d'interface en texte.
- Variable locale `$switch` renommée (nom réservé par PowerShell dans les blocs `switch`).
- La console n'est plus masquée quand l'outil est lancé depuis un terminal déjà ouvert (`Launch_Debug.cmd`, lancement manuel).

### Vérifications ajoutées
- Nouveaux contrôles automatiques avant chaque version : paramètres écrasés par une variable du même nom, valeurs parasites dans la sortie des fonctions, variables non définies, propriétés WPF inexistantes, valeurs d'énumération invalides, appels de fonctions (arguments, paramètres obligatoires), chaînes de format et expressions régulières.

## [2.0.0-alpha.1] — 2026-11-26

Refonte complète de l'outil.

### Nouveau
- Interface **WPF** inspirée des maquettes : barre latérale, 10 pages, barre d'actions, thème sombre violet, icônes vectorielles, fenêtre sans bordure.
- Toutes les opérations tournent **en arrière-plan** : l'interface ne gèle plus pendant les installations ; bouton « Arrêter ».
- **Mode démo** (`Launch_Demo.cmd`) : tout est simulé, idéal pour découvrir l'outil. `Launch_Debug.cmd` lance la même démo en gardant la console visible pour diagnostiquer un problème de démarrage.
- Catalogues **JSON** (`config/`) : ajouter une appli ou un réglage ne demande plus de toucher au code.
- Optimisations **annulables** (sauvegarde de l'état d'origine) avec niveau de risque affiché.
- Point de restauration via CIM : fonctionne aussi avec PowerShell 7 ; la limite « un point par 24 h » est levée le temps de la création.
- winget : un seul appel par appli, résultat lu dans le **code retour** (plus d'analyse du texte français/anglais), identifiants de repli.
- Spotify installé en mode utilisateur (son installateur refuse les droits administrateur).
- Infos PC enrichies (type de RAM, disque SSD/NVMe, activation, temps allumé) + « Copier le rapport ».
- Drivers : détection de la carte graphique et du fabricant, lien direct vers le bon site.
- Outils : chemins configurables et sauvegardés, aperçu des dossiers, accès aux outils Windows de dépannage.
- Raccourcis : seules les applis réellement installées sont proposées, destination au choix.
- Logs : filtres fonctionnels, compteurs, copie, rapport CSV après chaque opération.

### Retiré
- Bouton d'activation Windows/Office (script tiers de contournement de licence).
- Désactivation de Windows Defender, désactivation du service de partage de connexion, suppression de l'appli Xbox / Courrier / Mobile connecté en mode « safe ».
- Lecteur de musique (mis en attente) et code en double.

## [1.0.0] — 2026-06-16
- Première version publique (PowerShell + WinForms).
