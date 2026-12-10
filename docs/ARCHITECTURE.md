# Angry Owl Nest — Architecture

Add-on de guilde tout-en-un pour **Angry Owl** (WoW: Forever, Horde, RP-PvP).
Licence MIT. Interface `16001`. Lua 5.1. Aucune bibliothèque externe.

Ce document est la référence technique. Les décisions et leurs raisons sont dans `docs/DECISIONS.md`,
l'étude des add-ons existants dans `docs/analysis/`.

---

## 1. Principes

1. **Sûr par défaut.** Tout ce qui arrive du réseau est hostile jusqu'à preuve du contraire : borné,
   validé par schéma, rattaché à son expéditeur. Voir §5.
2. **Modulaire.** Un noyau minuscule, des modules indépendants qui ne se parlent que par le bus
   d'événements et des API publiques. Un module qui plante n'arrête pas les autres.
3. **Réutilisable.** Le noyau ne connaît pas Angry Owl : nom, couleurs et textes sont dans `Brand/` et
   `Locales/`. Une autre guilde peut forker en changeant ces deux dossiers.
4. **Conforme à Blizzard.** Gratuit, code lisible, aucune demande de dons, aucune action protégée,
   aucune automatisation de jeu. Les actions de chat ne partent que d'un clic.
5. **Discret.** Pas de pop-up, de son ni de spam. Une fenêtre qu'on ouvre, des lignes d'infobulle.
6. **Zéro effort pour les membres.** Un membre ne saisit rien et ne clique sur aucun « synchroniser » :
   l'add-on lit ce que le jeu montre déjà (métiers, sacs, banque, échanges) et partage tout seul, sans
   que le joueur le voie. Seuls les officiers font quelques réglages.
7. **Testé hors jeu.** Chaque module logique a ses tests `lua5.1` avec un client simulé, y compris des
   tests de sûreté à plusieurs clients.

## 2. Arborescence

```
AngryOwlNest/
  AngryOwlNest.toc
  Brand/Brand.lua          nom, couleurs, emblème (seul fichier propre à Angry Owl avec Locales)
  Core/
    Boot.lua               démarrage (chargé en dernier), commande /nest
    Namespace.lua          table privée `ns`, version, registre de modules, démarrage isolé
    Util.lua               valeurs secrètes, nettoyage de texte, noms Forever, temps, tables
    Schema.lua             validation déclarative des données reçues
    Bus.lua                bus d'événements interne + aiguillage des événements du jeu
    Store.lua              SavedVariables : version de schéma, migrations, espaces par module, plafonds
    Locale.lua             `ns.L`, repli sur la clé
    Guild.lua              roster, rangs, qui est officier, appartenance
  Net/
    Codec.lua              sérialisation texte maison, sûre et bornée (pas de LibSerialize)
    Transport.lua          préfixe, découpage en morceaux, débit 10 + 1/s, file en verrouillage
    Protocol.lua           enveloppe, types de messages, politique canal/autorité, déduplication
    Replica.lua            réplication générique d'enregistrements (hello / demande / envoi)
  Data/
    Recipes.lua            catalogue des recettes par métier (généré, tools/gen_recipes.py)
    Cooldowns.lua          recharges de métier (sort, durée, objets produits, réactifs)
  Modules/
    Characters.lua         mes persos (compte), fiche de perso (niveau, classe, or, stuff)
    Professions.lua        métiers et rangs, recettes connues, recharges
    Economy.lua            prix (Auctionator ou saisie), or passif estimé
    Players.lua            joueurs de la guilde = regroupement des persos par compte, confirmé
    Crafting.lua           index « qui sait fabriquer quoi » sur les enregistrements prof + le catalogue
    Farm.lua               farm de guilde (objectifs) et registre des dons (officiers), export JSON
    Availability.lua       disponibilités : ma grille (compte), enregistrements avail, export JSON
    Banlist.lua            banlist partagée : mes signalements (compte), enregistrements ban / banmod
    (Contribution.lua)     phase 1b : banque de guilde, grand livre, points
  UI/
    Theme.lua              jetons noir et or, polices, tailles
    Widgets.lua            briques : panneau, bouton, onglet, liste défilante, barre, badge
    Window.lua             fenêtre : sections (barre latérale) et pages (onglets)
    Minimap.lua            bouton de mini-carte (sans bibliothèque)
    Tooltips.lua           « Angry Owl : Ana, Bob +2 » sur les objets fabricables
    Pages/PlayerView.lua   composant réutilisable : un joueur, ses persos, ses fiches
    Pages/Character.lua    Perso › Mes persos
    Pages/Economy.lua      Économie › Or passif, Banque, Points, Prix
    Pages/Crafting.lua     Artisanat › Recettes de la guilde, Artisans, Commandes
    Pages/Guild.lua        Guilde › Roster, Agenda, Officiers
    Pages/Banlist.lua      Banlist (section à part, au-dessus des Réglages) : liste, formulaire, Alliances
    Pages/Farm.lua         Guilde › Farm et Guilde › Dons
    Pages/Availability.lua Guilde › Disponibilités (ma semaine, toute la guilde, export)
    Pages/Settings.lua     Réglages
  Locales/frFR.lua, enUS.lua
  Media/                   emblème et textures (TGA)
tests/                     client simulé + tests unitaires + tests multi-clients
docs/
```

## 3. Cycle de vie

1. Chaque fichier enregistre son module : `ns:Module("Name", { deps = {...} })`.
2. `ADDON_LOADED` → `Store` ouvre la base, applique les migrations.
3. `PLAYER_LOGIN` → les modules sont initialisés dans l'ordre des dépendances, chacun sous `xpcall`.
   Un échec est noté (`/nest status`) et les modules qui en dépendent restent éteints.
4. `PLAYER_ENTERING_WORLD` (premier) → `OnEnable` : abonnements aux événements, premiers scans différés.

## 4. Données

### 4.1 SavedVariables `AngryOwlNestDB` (au niveau du compte)

```lua
AngryOwlNestDB = {
  schema = 1,                 -- version du format, migrations dans Store.lua
  account = {                 -- ce qui appartient à ce compte WoW
    id = "k3j9...",           -- identifiant aléatoire du compte (pas un secret)
    chars = { [charKey] = CharRecord },   -- mes persos, écrits par eux-mêmes
  },
  guilds = {
    [guildKey] = {            -- une base par guilde (clé : nom de guilde en minuscules)
      records = { [kind] = { [id] = StoredRecord } },   -- tout ce qui est répliqué
      seen = { ... },         -- état de réplication
      prices = { ... },       -- prix saisis par la guilde
    },
  },
  settings = { ... },         -- réglages de l'interface
}
```

### 4.2 Enregistrement stocké

```lua
StoredRecord = {
  a = "ana costa",   -- auteur (clé de perso) : à qui appartient l'enregistrement
  r = 17,            -- révision (heure serveur, strictement croissante pour un auteur)
  d = { ... },       -- données validées par le schéma du type
  c = true,          -- confirmé : reçu de l'auteur lui-même, ou garanti par un officier
  via = "bob",       -- qui nous l'a transmis (si relayé)
  at = 1733750000,   -- reçu à
}
```

### 4.3 Identité

- **Clé de perso** : nom complet en minuscules, « prénom nom » (`Util.CharKey`). Les formes « Prénom-Nom »
  (expéditeur), « Prénom Nom-Serveur » (roster, chuchotement) s'y ramènent. Les majuscules accentuées sont
  aussi mises en minuscules (`Util.Lower`, « Élise » → « élise »), comme le fait le bot.
- **Slug** (`Util.Slug`) : la clé avec des tirets, « ana-costa ». C'est **la même clé que le bot Discord**
  (`normalizeSlug` dans le dépôt du bot), vérifiée par un test qui lance Node.
- **Joueur** : une personne = un compte WoW = plusieurs persos. Chaque perso publie l'identifiant de son
  compte et la liste des persos de ce compte. Deux persos sont reliés **seulement si chacun liste l'autre
  dans un enregistrement confirmé**. Un perso ne peut donc pas s'attacher au compte de quelqu'un d'autre.
  Un officier peut aussi désigner le perso principal.

## 5. Modèle de sécurité

### Menaces
Un membre de la guilde avec un add-on modifié ; un joueur hors guilde qui chuchote ; une vieille version ;
une donnée corrompue dans les SavedVariables ; un client qui sature la mémoire ou le processeur.

### Défenses
| Couche | Règle |
|---|---|
| Transport | Message ≤ 255 octets ; ≤ 32 morceaux par message ; `1 ≤ i ≤ n` ; ≤ 4 messages en cours par expéditeur, 64 au total ; expiration 30 s ; aucune décompression |
| Codec | Profondeur ≤ 6 ; ≤ 2 000 éléments ; texte ≤ 1 024 ; seulement nombres finis, textes, booléens, tables ; aucune exécution de code |
| Protocole | Version, type connu, `id` dédupliqué ; canal permis par type ; expéditeur dans le roster ; horodatage ≤ maintenant + 15 min |
| Autorité | `self` : l'auteur doit être l'expéditeur pour être confirmé ; `officer` : l'expéditeur doit être officier ; copie relayée = non confirmée |
| Schéma | Chaque type déclare ses champs, types et bornes ; le reste est ignoré |
| Affichage | Tout texte reçu passe par `Util.CleanText` (codes `|c`, `|T`, `|H`, `|K`, retours à la ligne retirés) |
| Officiers | Calculés depuis le roster du jeu (rangs) ; jamais crus d'un message |
| Actions | Aucune fonction protégée ; aucune action de chat sans clic |
| Valeurs secrètes | `Util.Readable(...)` avant toute comparaison ou calcul |

## 6. Réplication (Net/Replica.lua)

Chaque type d'enregistrement (`char`, `prof`, `cd`…) se déclare avec : schéma, autorité, taille max,
durée de vie. La réplication est générique :

1. **Hello** (GUILD, 15 s après la connexion puis toutes les 15 min) : pour chaque type, un résumé
   `{ nombre, empreinte }` de ce qu'on détient.
2. Si l'empreinte diffère : **inventaire** `{ id → révision }` (par paquets) demandé par chuchotement au
   pair, ou annoncé en GUILD.
3. On **demande** les enregistrements plus récents ; le détenteur **envoie**, après une attente aléatoire
   (pour qu'un seul réponde), en sautant ce qui a déjà circulé.
4. À chaque changement local, le propriétaire **publie** son enregistrement (confirmé pour tous les
   clients en ligne).

« La révision la plus haute gagne », bornée à maintenant + 15 min. Une copie confirmée n'est jamais
remplacée par une copie non confirmée de même révision.

## 7. Interface

Fenêtre unique, plate et moderne, noir et or (couleurs mesurées sur le logo officiel, `docs/UI.md`).

Deux niveaux : les **sections** de la barre latérale sont fixes (`Window.SECTIONS` : Perso, Économie,
Artisanat, Guilde, puis en bas Banlist et Réglages) ; les **pages** sont des onglets, déclarées par les fichiers de `UI/Pages/`
avec `Window.AddPage{ section, key, title, order, build, show, soon }`. Une page `soon` est visible mais
pas cliquable : tout le monde voit ce qui arrive. Ajouter une fonction = ajouter une page, sans toucher au
reste. `Window.Show(section, page, args)` ouvre une page (par exemple la fiche d'un artisan).

Une page est construite à sa première ouverture, et redessinée (au plus deux fois par seconde) quand les
données changent.

## 8. Banlist

- **Mes signalements** sont dans `AngryOwlNestDB.account.bans` (`{ u, e = { {n, k, t, at} } }`), donc
  communs à tous mes persos. Chacun de mes persos les publie comme enregistrement `ban` (au plus 40).
- **Agrégat** : pour chaque joueur (persos regroupés par `Players`), seul son enregistrement le plus
  récent compte ; un joueur = au plus un signalement par nom.
- **Motifs** : `scam`, `ninja`, `toxic`, `other` (précision obligatoire). Noms et précisions passent par
  `S.Text` (codes d'échappement retirés), 48 et 80 caractères.
- **Modération** : un officier publie un enregistrement `banmod` `{ x = { nom = date } }` ; il cache les
  signalements faits jusqu'à cette date. Compté seulement si son auteur est officier aujourd'hui.
- **Alertes** (réglage `banAlerts`) : infobulle de joueur, entrée dans le groupe, chuchotement reçu ;
  une fois par nom et par session ; jamais rien d'envoyé au joueur signalé.
- **Portée** : la guilde (comme tout `Replica`). Le partage entre guildes est une décision à part (D15).

## 9. Disponibilités

- Ma grille est dans `AngryOwlNestDB.account.avail` : `{ u, tz, g, n }`. `g` = 168 caractères `0/1/2`
  (lundi 0 h … dimanche 23 h, heure locale), `tz` = décalage UTC en minutes, `n` = précision (80).
- Publiée comme enregistrement `avail` ; un joueur = sa grille la plus récente, tous persos confondus.
- **Fuseaux** : la carte de la guilde décale chaque grille de (mon décalage − le sien). Le décalage est
  rafraîchi à chaque connexion (heure d'été), sans toucher aux heures.
- **Export** : `Availability.Export()` → JSON `angry-owl-nest/availability/1` (`docs/DISPONIBILITES.md`).
  Le module ne fait que collecter ; le calcul du planning se fait hors du jeu.

## 10. Farm de guilde et dons

- **Objectifs** : enregistrement `farm` par officier `{ u, g = { {id, i, w, t, p, x} } }` (objet, quantité
  voulue, où le trouver, pour quel objet fabriqué, terminé). Comptés seulement si l'auteur est officier.
- **Registre** : enregistrements `don`, plusieurs pages par officier (`"ana costa#3"`, `idOk` vérifie que
  la page est bien à son auteur). Entrée `{ w = donneur, i = objet (0 = or), n, t, s = trade|mail|bank|manual, c }`.
  Une page est pleine à 100 entrées **ou** 6,8 ko (elle doit tenir dans un message) ; envoi regroupé
  (au plus une fois toutes les 2 s par page).
- **Confiance** : seuls les officiers écrivent ; un membre ne peut ni écrire dans la page d'un officier
  (auteur = expéditeur), ni faire compter la sienne.
- **Échanges** : chez un officier, `TRADE_SHOW` (partenaire membre de la guilde), photo des objets et de
  l'or reçus à chaque changement, validation sur le message `ERR_TRADE_COMPLETE`. Rien n'est compté si
  l'officier a donné quelque chose (achat). Réglage `farmTrades`.
- **Progression** d'un objectif = dons de cet objet depuis sa publication. Le registre ne fait que
  grandir : le futur système de récompenses le lira tel quel.
- *Plus tard* : courrier (`MAIL_*`) et journal de la banque de guilde.

## 11. Règles de guilde et points

- **Règles** (`Modules/Rules.lua`) : enregistrement `rules` par officier ; les règles de la guilde sont le
  plus récent écrit par un officier actuel. Aujourd'hui : valeur en points d'une pièce d'or, d'un objet
  non listé, d'objets précis, et multiplicateur « liste de farm ». Demain : planning de raid, boutique…
  (nouveaux champs optionnels). Lisibles par tous dans Guilde › Officiers.
- **Points** (`Modules/Points.lua`) : jamais stockés, **recalculés** à partir du registre des dons et des
  règles. Changer un barème s'applique à tout l'historique ; rien à réparer. Les dépenses (boutique,
  enchères) seront des entrées d'officier soustraites au même endroit.
- Valeurs entières : points en centièmes (250 = 2,5), bonus en pourcentage (150 = ×1,5).

## 11 bis. Agenda

- `evt` : un enregistrement par auteur, ses événements `{id, k, t, at, d, n, max, x}` (20 ouverts au plus),
  comptés seulement si l'auteur a le droit de proposer ce type (`Rules.MayPost` ; `rules.perm`, par
  défaut raid = officiers). Retirés un jour après leur début.
- `rsvp` : un enregistrement par perso, ses réponses `{ ["auteur#id"] = {s = yes|maybe|no, r = tank|heal|dps} }`.
- Alertes (réglage `eventAlerts`) : nouvel événement reçu en cours de session (pas l'arriéré de la
  connexion), puis rappel 15 min avant pour ceux qui viennent.
- Annonce en guilde et invitations : seulement sur un clic de l'organisateur, une invitation par clic.
- **Hebdomadaire** (`w`) : `at` est la première date ; l'occurrence affichée est calculée (`Events.Occurrence`),
  le calendrier se recalcule au moins chaque minute. Les réponses portent l'occurrence (`o`, optionnel : les
  anciennes versions l'omettent et leur réponse vaut pour la semaine en cours). Les présences sont
  distinctes par occurrence (`ev` + `at`). L'organisateur vient chaque semaine sauf réponse contraire.
- **Public** (`aud`, une étiquette) : seuls les joueurs qui l'ont sont alertés ; tout le monde voit l'événement.

## 11 ter. Présences

- `att` : registre des officiers (plusieurs pages, comme `don`). Entrée `{ ev, k, t, at, v, w }` : l'événement,
  son type, son titre, son début, la date de validation, les présents. Seuls les officiers écrivent ; une
  nouvelle validation du même événement remplace l'ancienne (la plus récente compte).
- Points : chaque joueur présent (une fois par événement, persos regroupés) reçoit `rules.pts.event[type]`.
  Le registre survit aux événements, qui quittent l'agenda un jour après leur début.

## 11 quater. Boutique

- `shop` : les offres d'un officier `{ id, t, i, p, s, n, x }` (prix en centièmes de point, stock, fermé).
- `ask` : les demandes d'un perso `{ [offre] = { at, n } }` ; une demande ne déplace aucun point.
- `spend` : registre des officiers (pages) `{ o, w, p, t, at, c }` ; seul ce registre fait baisser un solde.
- Solde = points gagnés (Points) − dépensés ; une remise est refusée si le solde ne suffit pas. Une demande
  est close par une remise postérieure ; le stock restant = stock − remises.

## 11 quinquies. Banque

- `gbank` : une vue d'un onglet de la banque de guilde `{ u, n, m, i }` (nom d'onglet, or en cuivre,
  objet → nombre), id « perso#onglet ». N'importe quel membre qui ouvre la banque la lit et la partage ;
  pour chaque onglet, la vue la plus récente gagne.
- `bstock` : le stock d'un personnage banquier, page 1 = sacs (+ son or), page 2 = banque (lue à chaque
  ouverture). Compté seulement si le perso figure dans `rules.bankers` (désignés par les officiers).
- Au plus 300 objets différents par page (~4 Ko). Économie › Banque montre le total par objet, où il est,
  l'âge de chaque source, et les objectifs de farm comparés au stock. Section d'export `bank`.

## 12. Le contrat avec l'extérieur (bot, site)

Un add-on ne peut pas aller sur Internet. Il donne ses données dans **un seul format JSON versionné**,
décrit par `contracts/export-1.schema.json` (JSON Schema) et vérifié par les tests sur une vraie sortie.

- **Enveloppe** : `{ format: "angry-owl-nest/export", version: 1, addon_version, guild, exported_at,
  exported_by, sections: { players, professions, banlist, availability, farm_goals, donations, points, events, attendance, shop } }`.
- **Sections déclarées par les modules** : `ns.Export.Section("nom", fn)`. Une nouvelle fonction ajoute sa
  section sans toucher au reste.
- **Deux sorties** :
  1. copier-coller : Réglages › Tout exporter, ou le bouton Exporter d'une page (mêmes sections) ;
  2. fichier : à la déconnexion, l'export complet est écrit dans `AngryOwlNestDB.export.json`
     (SavedVariables). Un petit programme compagnon pourra le lire et l'envoyer au bot.
- **Règles du contrat** : seulement ce que la guilde partage déjà en jeu ; persos identifiés par slug ;
  dates ISO 8601 UTC ; on peut **ajouter** des champs (le lecteur ignore ceux qu'il ne connaît pas) ;
  changer le sens d'un champ = version 2.
- **Sens retour (bot → jeu)**, plus tard : un texte à coller dans le jeu ou un fichier
  `AngryOwlNestBridgeDB` écrit jeu fermé, **validé comme une donnée réseau** (jamais cru sur parole).

## 13. Compatibilité entre versions de l'add-on

Une guilde aura toujours des membres sur des versions différentes. Règles :

- **Champ nouveau = optionnel** (`S.Opt`). Les anciennes versions ignorent les champs inconnus.
- **Listes qui pourront grandir** (motifs de banlist, sources de dons) : `S.Tag()`, n'importe quel mot
  bien formé est accepté ; l'interface montre un mot inconnu comme « Autre ». On n'**écrit** que les
  valeurs connues.
- **Limites** : on accepte plus que ce qu'on écrit (ex. banlist : 40 écrits, 64 acceptés), pour qu'une
  version future puisse relever une limite sans casser les anciennes. La vraie borne reste la taille
  d'un message.
- **Nouveau type d'enregistrement** : les anciennes versions l'ignorent sans erreur.
- **Protocole** : `Protocol.VERSION` ne change que pour une rupture de l'enveloppe ; un message d'une
  version plus récente est ignoré.
- **Base locale** : `Store.SCHEMA` + migrations ; une base plus récente que l'add-on est mise de côté,
  jamais écrasée.
- Chaque perso publie sa version d'add-on : Guilde › Officiers montre qui doit mettre à jour.
- **Demandes d'inventaire** : la limite par demandeur grandit avec le nombre de types d'enregistrement
  (2 par type), sinon chaque nouvelle fonction réduirait ce qu'un retardataire peut rattraper.

## 14. Noms pour chuchoter et inviter

Les noms Forever ont un espace ; une cible de chuchotement non. `Guild.WhisperName` remplace les espaces par
des tirets (« Bob-Doe », « Bob-Doe-12 »), comme GuildOS (`WhisperTarget`). Vaut pour `/w`, les invitations
et les chuchotements entre add-ons. Le simulateur de test refuse désormais une cible avec un espace :
l'ancienne forme cassait tout le rattrapage par chuchotement. Une copie reçue de seconde main (non
confirmée) est redemandée à son auteur s'il est en ligne.
