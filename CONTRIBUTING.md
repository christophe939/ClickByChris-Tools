# Contribuer à Click by Chris Tools

Merci de vouloir améliorer l'outil ! Voici comment proposer une idée ou une modification.

## Proposer une idée ou signaler un problème

Utilisez les formulaires des [tickets GitHub](https://github.com/christophe939/ClickByChris-Tools/issues/new/choose) :
« Signaler un problème » ou « Proposer une idée ». Pour discuter, rejoignez le [Discord](https://discord.gg/c4jUPmvc7p).

## Ajouter une application

1. Trouvez son identifiant avec `winget search <nom>` (ou `msstore:<identifiant>` pour le Microsoft Store).
2. Ajoutez-la dans la bonne catégorie de `config/apps.json`, avec une courte description en français :

   ```json
   { "name": "LibreOffice", "id": "TheDocumentFoundation.LibreOffice", "desc": "Suite bureautique libre" }
   ```

## Modifier le code

- **Compatibilité** : le code doit fonctionner avec **Windows PowerShell 5.1**. Pas de syntaxe propre à PowerShell 7 (`??`, `?.`, `&&`, `||`, opérateur ternaire…).
- **Encodage** : les fichiers `.ps1` sont en UTF-8 avec BOM. `tools/build.py` s'en charge pour la version publiée.
- **Guillemets** : jamais de guillemets typographiques (‘ ’ “ ”) dans le code : PowerShell les prend pour de vrais guillemets.
- **Interface** : en français. Les opérations longues passent par `Start-CbcTask`, qui les lance en arrière-plan.
- **Sécurité** : chaque optimisation doit être annulable ou signalée comme non réversible. Aucun contournement de licence.

## Vérifier avant de proposer

Depuis la racine du dépôt (Python 3 et `lxml` nécessaires) :

```bash
python3 tools/build.py
```

Les cinq vérificateurs doivent passer (XAML, PowerShell et JSON, pièges d'exécution, propriétés WPF, appels de fonctions).
Testez ensuite sur Windows avec `Launch_Demo.cmd`, puis en mode normal.

## Licence

En contribuant, vous acceptez que votre contribution soit distribuée sous la [licence MIT](LICENSE) du projet.
