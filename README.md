# Angry Owl Nest — l'add-on en jeu

L'add-on de guilde d'**Angry Owl** (Horde, RP-PvP) sur WoW: Forever. Libre (MIT) : d'autres guildes peuvent
l'utiliser et l'adapter. Il prépare ses données pour le bot Discord de la guilde (format décrit dans `contracts/`).
Un seul add-on pour la vie de la guilde, noir et or, qui ne demande rien à personne.

**Version 0.9.0 : Perso, Économie, Artisanat, Banlist, Agenda, Farm, Dons, Points de guilde, Disponibilités, Officiers.**

## Le menu

L'add-on est entièrement en anglais (choix de la guilde). Les noms ci-dessous sont ceux affichés en jeu.

| Section | Pages |
|---|---|
| **Guild** (s'ouvre dessus) | Calendar · Roster · Bank · Charter · Officers |
| **User** | Availability · My characters · Passive gold · Profile (étiquettes par perso) · My schedule |
| **Crafting** | Guild recipes · Crafters · Orders · Farm · Prices |
| **Raid** | Guides · Raid events · Pre-raid check · Roster rules · Raiding elsewhere |
| **PvP** | Kill on sight · PvP events · Sightings |
| **Shop** | Shop · Contribution · Donations |
| **Banlist** | Banlist · Alliances *(bientôt)* |
| **Settings** | partage, mini-carte, infobulles, transparence, taille de la fenêtre, diagnostic |

La fenêtre se déplace en la tirant, et s'agrandit en tirant le coin en bas à droite (double-clic sur le coin :
taille normale). Pour la rendre plus petite : Réglages › Taille de la fenêtre.

## Ce qu'il fait

- **Recettes de la guilde** : toutes les recettes connues dans la guilde, par métier, avec recherche,
  filtre « quelqu'un en ligne » et « personne ne l'a ». Une recette : compétence requise, composants avec
  ce que tu as dans tes sacs, artisans (en ligne d'abord) et un bouton **Chuchoter** qui prépare le
  message sans l'envoyer.
- **Artisans** : pour chaque métier, les membres classés par compétence (Apprenti, Compagnon, Expert,
  Artisan), en ligne ou non, nombre de recettes ; un clic ouvre sa fiche.
- **Infobulles** : sur un objet que la guilde sait fabriquer, « Angry Owl : Ana, Bob +2 ».
- **Banlist** : n'importe quel membre signale un joueur avec un motif (Arnaque, Ninja loot,
  Comportement toxique, ou Autre avec une précision obligatoire) et une précision facultative.
  - Partagée avec toute la guilde et entre tous tes persos.
  - Alerte dans l'infobulle du joueur, quand il entre dans ton groupe, t'invite ou te chuchote.
  - Pour signaler : clic droit sur le joueur › « Signaler à la banlist », ou `/nest ban Prénom Nom`
    (ou `/nest ban` avec le joueur en cible).
  - Chaque signalement est signé. Tu peux retirer le tien ; un officier peut effacer un nom.
  - **Import my ignore list** (page Banlist) : un clic ajoute toute ta liste d'ignorés du jeu, signée par
    toi (motif Autre). Chaque membre peut le faire.
- **Charter** (Guild › Charter) : les règles de la guilde, seules sur la page. À la première ouverture (et
  quand les officiers changent le texte), l'add-on s'ouvre dessus : un clic sur **I have read and accept the
  guild rules**. Les officiers modifient le texte avec **Edit the charter**.
- **Roster rules** (Raid) : les règles du roster raid ; les raideurs cliquent **I accept these rules**. Les
  officiers y voient qui a accepté quoi.
- **Raiding elsewhere** (Raid) : prévenir les officiers (au moins une semaine avant) qu'on utilise son ID
  hors de la guilde. Les officiers voient la liste, avec **LATE** si c'est moins d'une semaine.
- **Commandes** (Artisanat) : sur une recette, un clic sur **Order** (quantité 1, modifiable ensuite).
  Les artisans de la guilde qui connaissent la recette sont prévenus ; l'un clique **I'll make it**, puis
  **Done**. Tu es prévenu, tu cliques **Received**.
- **Guides** (Raid › Guides) : les raids et donjons de Forever, lisibles en jeu. Clic sur un raid : sa
  présentation et la liste des boss ; clic sur un boss : la stratégie, l'équipement et les consommables.
  - Un membre clique **Propose a change** : un officier la vérifie, la corrige si besoin, et
    l'approuve (Raid › Guides › Proposals). Ensuite toute la guilde la voit.
  - Un officier modifie directement, ajoute un boss ou un donjon.
  - Les notes sur les nouveaux raids (ouverts le 9 décembre) sont marquées **UNVERIFIED** : à la guilde de
    les confirmer ou corriger.
- **Kill on sight** (PvP) : la liste des ennemis à abattre. Pour en ajouter un : clic droit
  sur lui › « Add to kill on sight », ou `/nest kos` avec lui en cible (marche dans une macro).
  - Dès qu'un membre le croise (barre de nom, survol, cible) : un **crâne** sur lui, un son, un message à
    l'écran, et toute la guilde reçoit « Untel repéré à tel endroit ».
  - Une alerte par nom toutes les 2 minutes. Se coupe dans Réglages.
  - Le crâne : seul, il n'est visible que par toi ; en groupe, seuls le chef et les assistants peuvent marquer.
- **Farm de guilde** : les officiers publient ce qu'il faut farmer (objet, quantité, où le trouver), ou un
  objet fabriqué avec tous ses composants. Chacun voit l'infobulle réelle de l'objet, le met en lien dans le
  chat (Maj+clic), ouvre sa page Wowhead, et voit la progression et qui a donné. L'infobulle de l'objet,
  partout dans le jeu, affiche « Farm de guilde : 120 / 500 ».
- **Dons** : le registre de qui a donné quoi, tenu **par les officiers seulement** (un membre ne peut pas
  gonfler ses propres dons). Après un échange où un officier reçoit quelque chose d'un membre sans rien
  donner en retour, une petite fenêtre demande « record as a guild donation? » : un clic. Les échanges de
  service (enchantement, crochetage : objet dans la case « ne sera pas échangé ») ne sont jamais proposés.
  Le reste (courrier, banque) s'ajoute à la main. Un don enregistré par erreur s'annule dans Guild ›
  Donations. Export JSON pour le futur système de récompenses.
- **Calendar** (Guild) : un seul agenda pour tout ; User › My schedule ne montre que tes événements, Raid ›
  Raid events et PvP › PvP events ne montrent que leur type. Heures en AM/PM.
   proposer un donjon, un farm, un raid… en deux clics (type, « Maintenant » / « +30 min » /
  heure). Tous les membres en ligne avec l'add-on sont prévenus (message et son), puis rappel 15 min avant à
  ceux qui viennent. S'inscrire en un clic (Je viens / Peut-être / Non, et Tank / Soin / DPS).
  L'organisateur annonce dans le canal de guilde et invite d'un clic par personne. `/nest event` ouvre le
  formulaire. Par défaut, tout le monde propose ; les raids sont réservés aux officiers (réglable dans
  Guilde › Officiers, type par type). **Chaque semaine** : un événement publié une fois revient toutes les
  semaines (inscriptions et présences séparées par semaine). **Pour : Raiders…** : seuls les joueurs qui
  ont cette étiquette sont prévenus.
- **Points de guilde** (Guilde › Contribution) : une monnaie de guilde (rien à voir avec l'honneur JcJ).
  On en gagne en **donnant** à la guilde et en **venant aux sorties** (présence validée par un officier
  dans l'Agenda). Les officiers fixent la valeur de chaque chose (Guilde › Officiers) ; changer le barème
  recalcule tout. Chacun voit le classement et le détail. La future boutique dépensera ces points.
- **Boutique** (Shop) : les officiers proposent des récompenses (un objet ou autre chose) à un
  prix en points de guilde, avec un stock si besoin. Un membre clique « Demander » ; l'officier la remet en
  jeu puis clique « Livré » : les points sont retirés à ce moment-là (refusé si le solde ne suffit pas).
  Chacun a ses **points gagnés** (le classement) et son **solde** (ce qui reste à dépenser).
- **Banque** (Guild › Bank) : tout ce que la guilde possède, sans rien taper. Quand un membre ouvre la
  banque de guilde, l'add-on la lit et la partage. Les officiers peuvent aussi désigner des **personnages
  banquiers** (Guilde › Officiers) : leurs sacs et leur banque comptent dans le stock. Recherche, quantité
  par objet, où il se trouve, et les objectifs de farm comparés au stock.
- **Officiers** : le barème (modifiable par les officiers, lisible par tous) et qui a quelle version de
  l'add-on.
- **Tout exporter** (Réglages) : toutes les données partagées, en JSON, au format que lira le bot Discord
  (`contracts/export-1.schema.json`). Aussi écrit dans les fichiers de sauvegarde à la déconnexion.
- **Disponibilités** : chacun peint sa semaine type, heure par heure (Disponible, Si besoin, Pas dispo),
  une seule fois pour tous ses persos. « Toute la guilde » montre combien de joueurs sont là à chaque heure
  (survol : qui). **Exporter (JSON)** sort tout pour faire un planning de raid avec Claude :
  [docs/DISPONIBILITES.md](docs/DISPONIBILITES.md).
- **Vérification avant raid** (Raid › Vérification, `/nest check`) : hors combat, chaque membre qui a
  l'add-on répond avec sa durabilité la plus basse, son flacon, sa nourriture et son niveau d'objet ; ceux qui
  n'ont pas l'add-on sont signalés. Un clic annonce les manques au groupe ou au raid.
- **Étiquettes** (Perso › Profil) : Raider, JcJ, JcE, RP, Artisan, Farmer, Montée de niveau, Détente.
  Chacun choisit les siennes, pour tous ses persos ; le roster les affiche et se filtre par étiquette.
- **Mes persos / Roster** : persos regroupés par compte, fiches résumé, métiers, équipement.
- **Or passif** : recharges de métier (Étoffe lunaire, transmutations, Tamis à sel), comptes à rebours,
  gain par mois, et ce que tu pourrais gagner en plus.
- Les recettes sont lues **sans ouvrir la fenêtre de métier**.
- `/nest` ouvre la fenêtre, `/nest event`, `/nest check`, `/nest ban`, `/nest status`, `/nest sync`.

## Installer

**Avec CurseForge** (le plus simple, mises à jour automatiques) : chercher « Angry Owl Nest ».

**À la main** :
1. Télécharger le fichier `.zip` de la dernière version :
   https://github.com/KawaLeDev/Angry-Owl-Nest-addon/releases/latest
2. Fermer WoW. Supprimer l'ancien dossier `AngryOwlNest` s'il existe.
3. Dézipper dans `World of Warcraft\_forever_\Interface\AddOns\` : on doit obtenir
   `AddOns\AngryOwlNest\AngryOwlNest.toc`.
4. Lancer le jeu, taper `/nest`. Si la liste des add-ons indique « périmé », cocher « Charger les add-ons
   périmés ».

Installé à la main, l'add-on ne se met pas à jour tout seul : il prévient dans le chat quand un membre de
la guilde a une version plus récente.

**Un problème ?** Taper `/nest log` et envoyer le texte à un officier.

## Sûreté

Tout ce qui arrive des autres clients est traité comme hostile : bornes partout, pas de décompression,
schéma strict, et **une donnée n'est crue que si elle vient de son auteur** (ou d'un officier qui s'en
porte garant). Détail : [docs/ARCHITECTURE.md §5](docs/ARCHITECTURE.md).

Conforme à la politique de Blizzard : gratuit, code lisible, aucune demande de dons, aucune action
protégée, rien n'est envoyé dans le chat sans clic.

## Développer

```
lua5.1 tests/run.lua     # logique et multi-clients (267 vérifications)
lua5.1 tests/ui.lua      # ouvre chaque page contre des frames simulées
luacheck .               # 0 avertissement
```

La CI GitHub (`.github/workflows/ci.yml`) lance les trois à chaque push.

- `docs/ARCHITECTURE.md` : la référence technique. `docs/DECISIONS.md` : les choix et leurs raisons.
- `docs/analysis/` : GuildOS, les autres add-ons libres, l'artisanat (GuildForge, Ultimate Profession Master),
  banlist, banque, commandes et points (Global Ignore List, GBankClassic, CraftScan…).
- `tools/gen_recipes.py` : régénère le catalogue de recettes ; `tools/make_emblem.py` : l'emblème depuis
  `docs/design/angry-owl-logo.png`.

## Licence

L'add-on est sous licence MIT (`LICENSE`). Le catalogue de recettes vient de
[GuildOS](https://github.com/danielcosta42/guildos) (MIT).
