# Relais Discord : demandes d'aide et statistiques

Ce dossier contient le **relais** entre Click by Chris Tools et le serveur Discord Click by Chris. C'est un petit programme gratuit hébergé chez Cloudflare (un « Worker »).

**Relais officiel :** `https://relais.clickbychris.workers.dev` (en ligne depuis le 2 décembre 2026, déjà réglé dans `config/settings.json`). Le guide ci-dessous sert à recréer le relais ou à en installer un pour une copie de l'outil.

```
Click by Chris Tools  ──►  Relais Cloudflare  ──►  Discord
 (formulaire, stats)       (vérifie et trie)       (#demandes-aide, #stats-outil)
```

**Pourquoi un relais ?** Pour écrire sur Discord, il faut un lien de webhook. Ce lien est secret : quelqu'un qui le connaît peut écrire dans le salon ou même supprimer le webhook. S'il était dans le code de l'outil, qui est public, n'importe qui pourrait le récupérer. Le relais garde les liens bien au chaud chez Cloudflare. Il vérifie aussi chaque message avant de le transmettre :

- format et longueur des champs ;
- mentions bloquées : personne ne peut faire `@everyone` ;
- limites anti-spam : 5 demandes d'aide et 120 statistiques par heure et par connexion.

Le relais n'enregistre rien et ne transmet jamais l'adresse IP à Discord.

---

## 1. Préparer Discord (5 minutes)

1. **Salon des demandes d'aide** : créez un salon de type **Forum**, par exemple `demandes-aide`, et rendez-le **privé** (vous et vos aides seulement). Les demandes contiennent le moyen de contacter le client, elles ne doivent pas être publiques. Chaque demande y deviendra un post, avec son numéro (`T-XXXXX`).
   > Dans les réglages du forum, n'activez pas « Exiger des tags » : les posts envoyés par le relais n'en ont pas.
2. **Salon des statistiques** : créez un salon **texte privé**, par exemple `stats-outil`.
3. **Webhooks** : **Paramètres du serveur → Intégrations → Webhooks → Nouveau webhook**.
   - Premier webhook : nommez-le `Click by Chris Tools`, choisissez le salon `demandes-aide`, puis **Copier l'URL du webhook**.
   - Second webhook : même chose avec le salon `stats-outil`.

   Gardez ces deux liens pour vous : ne les collez ni sur GitHub ni sur Discord.
4. **Notifications** (conseillé) : sur le forum `demandes-aide`, réglez les notifications sur **Tous les messages** pour être prévenu sur votre téléphone à chaque nouvelle demande.

## 2. Créer le relais sur Cloudflare (10 minutes, gratuit)

1. Créez un compte gratuit sur [dash.cloudflare.com](https://dash.cloudflare.com/sign-up). L'offre gratuite des Workers suffit largement, aucune carte bancaire n'est demandée.
2. Allez dans **Workers & Pages → Create (Créer)**, choisissez **Create Worker** (modèle « Hello World »), nommez-le `clickbychris-relais`, puis cliquez sur **Deploy**.
3. Cliquez sur **Edit code**, effacez tout le code affiché, collez le contenu du fichier [`worker.js`](worker.js) de ce dossier, puis cliquez sur **Deploy**.
4. Revenez sur le Worker : **Settings → Variables and Secrets → Add**, puis ajoutez deux variables de type **Secret** :

   | Nom de la variable | Valeur |
   |---|---|
   | `WEBHOOK_TICKETS` | le lien du webhook du salon `demandes-aide` |
   | `WEBHOOK_STATS` | le lien du webhook du salon `stats-outil` |

   Cliquez sur **Deploy** pour enregistrer.
5. Ouvrez l'adresse du Worker dans le navigateur, du type `https://clickbychris-relais.<votre-nom>.workers.dev`. La page doit afficher : `Relais Click by Chris Tools 1.2.0 : en ligne.` (la version 1.1.0 a ajouté le bilan de santé joint aux demandes d'aide, la 1.2.0 le formulaire du site).

## 3. Brancher l'outil

Mettez l'adresse du Worker dans `config/settings.json` :

```json
"support": {
  "relayUrl": "https://clickbychris-relais.<votre-nom>.workers.dev",
  ...
}
```

Puis publiez une nouvelle version. Dans l'outil :

- **Contact / Aide → Demande d'aide** : envoyez une demande de test, un post apparaît dans `demandes-aide` ;
- au lancement suivant, l'outil demande l'accord pour les statistiques anonymes. Si vous acceptez, une ligne arrive dans `stats-outil` à chaque lancement et à chaque opération.

Tant que `relayUrl` est vide, le formulaire reste utilisable : la demande est copiée, et l'outil propose de l'envoyer par Discord ou par e-mail.

## 4. Formulaire du site (facultatif)

Le relais reçoit aussi les demandes du formulaire du site **https://christophe939.github.io** :

- seule cette adresse est acceptée depuis un navigateur : c'est la ligne `SITE_ORIGIN` en haut de `worker.js`. Si le site change d'adresse (par exemple un nom de domaine à vous), modifiez cette ligne puis cliquez sur **Deploy** ;
- un champ caché piège les robots, et la limite de 5 demandes par heure et par connexion s'applique aussi au site ;
- les demandes du site arrivent dans le même forum que celles de l'outil, avec « Site Click by Chris » en bas du message.

## Ce qui arrive sur Discord

**Une demande d'aide** (un post dans le forum) :

> **T-7K3QF · PC lent · Julie**
> **Demande d'aide T-7K3QF**
> Mon PC est très lent depuis la dernière mise à jour…
> Client : Julie · Répondre à : julie@exemple.fr · Problème : PC lent
> *Infos du PC : Windows 11 Famille 24H2, AMD Ryzen 5 5500U, 16 Go DDR4…*

**Les statistiques** (une ligne par événement) :

> 🚀 **Lancement** · v2.0.0-alpha.10 · Windows 11 Professionnel 24H2 · portable · AMD Ryzen 5 3500U · 12 Go DDR4 · AMD Radeon Vega 8
> ✅ **Installation des applications** · 5 réussie(s) · 2 min 10 s · v2.0.0-alpha.10
> ⚠️ **Optimisation Windows** · 8 réussie(s), 1 avertissement(s) · 4 s · v2.0.0-alpha.10

## En cas de problème

| Problème | Solution |
|---|---|
| L'outil indique « Envoi impossible » | Vérifiez l'adresse dans `relayUrl` et que la page du Worker affiche « en ligne ». |
| La page du Worker affiche une erreur | Recollez `worker.js` dans **Edit code**, puis **Deploy**. |
| Rien n'arrive sur Discord | Vérifiez les deux secrets (noms exacts `WEBHOOK_TICKETS` et `WEBHOOK_STATS`, liens complets). |
| Un lien de webhook a fuité | Supprimez le webhook dans Discord, créez-en un nouveau et remplacez le secret dans Cloudflare. L'outil n'a pas besoin d'être mis à jour. |

Pour mettre à jour le relais : **Edit code**, collez la nouvelle version de `worker.js`, puis **Deploy**.
