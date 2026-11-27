# Sécurité

## Signaler une faille

Si vous découvrez une faille de sécurité dans Click by Chris Tools, merci de **ne pas** la publier dans un ticket public.
Écrivez plutôt à **chris.clickby@gmail.com** en décrivant le problème et, si possible, la façon de le reproduire.
Vous recevrez une réponse dès que possible, et la correction sera publiée dans une nouvelle version.

## Versions suivies

Seule la dernière version publiée dans les [Releases](https://github.com/christophe939/ClickByChris-Tools/releases) reçoit des correctifs.

## Ce que fait l'outil (et ce qu'il ne fait pas)

- Il fonctionne uniquement sur le PC où il est lancé et **n'envoie aucune donnée** : pas de télémétrie, journaux conservés localement.
- Les applications sont installées avec **winget** depuis les sources officielles des éditeurs.
- La commande en une ligne télécharge le zip depuis les Releases de ce dépôt et **vérifie son empreinte SHA-256** avant de l'installer.
- Les optimisations sont **sauvegardées et annulables**, et un point de restauration est proposé avant de les appliquer.
- L'outil **n'active pas** Windows ni Office de façon illégale.
