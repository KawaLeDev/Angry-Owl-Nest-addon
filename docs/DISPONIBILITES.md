# Disponibilités : récupérer les données

Chaque joueur remplit **Guilde › Disponibilités › Ma semaine** (clic ou glisser sur les cases, puis
**Enregistrer**). Les grilles circulent dans la guilde comme le reste ; chacun voit la carte de chaleur
dans **Toute la guilde**.

## Sortir les données (deux façons)

**1. Le bouton (le plus simple)**
1. Guilde › Disponibilités › **Exporter (JSON)**.
2. Le texte est déjà sélectionné : **Ctrl+C**.
3. Colle-le dans un fichier `disponibilites.json`, ou directement dans Claude.

**2. Le fichier de sauvegarde (automatique)**
Après un `/reload` ou une déconnexion, tout ce que ton add-on a reçu est écrit dans :
`World of Warcraft\_forever_\WTF\Account\<TON COMPTE>\SavedVariables\AngryOwlNest.lua`
(`AngryOwlNestDB.export.json` : l'export complet). Claude Code peut lire ce fichier directement.

## Le format

```json
{ "format": "angry-owl-nest/export", "version": 1,
  "sections": { "availability": [ { "player": "Ana Costa", "characters": ["ana-costa", "ana-reroll"],
      "utc_offset_minutes": 60, "note": "pas les semaines paires",
      "week": { "mon": "000000000000000000002222", "...": "..." } } ] } }
```

Le format complet est décrit dans `contracts/export-1.schema.json`. **Réglages › Tout exporter** donne
toutes les sections d'un coup.

- Chaque jour = 24 caractères, de 0 h à 23 h, **à l'heure locale du joueur**.
- `2` disponible, `1` si besoin, `0` pas dispo.
- `utc_offset_minutes` permet d'aligner des joueurs de fuseaux différents (60 = Paris en hiver).
- Un joueur = une grille, même avec plusieurs persos.

## Demander un planning à Claude

> Voici les disponibilités de ma guilde (JSON). Trouve les 3 meilleurs créneaux de 3 h par semaine
> pour un raid de 10 joueurs, en comptant « si besoin » comme moitié, et dis-moi qui manque à chaque fois.
