# Analyse de GuildOS — ce qu'on garde, ce qu'on corrige

Étude du dépôt `danielcosta42/guildos`, commit `6f17065` (8 décembre 2026), licence MIT.
Taille : ~200 000 lignes de Lua hors bibliothèques (Core 13 k, Modules 75 k, UI 54 k, Locales 53 k),
106 modules, 68 fichiers d'interface, 298 scripts de test sous `tools/`.

Ce document sert de mémoire au projet Angry Owl Nest. On n'y recopie pas le code : on note les
mécanismes, les pièges qu'ils ont découverts en jeu, et ce qu'on fait mieux.

---

## 1. Faits sur WoW: Forever appris par GuildOS (les plus précieux)

Source : `docs/forever/README.md`, ADR dans `.memory/decisions.md`, et le code.

| Fait | Conséquence pour nous |
|---|---|
| Le client est le client retail (moteur Midnight) avec le type de jeu `camelot`. Ni `classic` ni `mainline`. | On code contre l'API retail. Aucun shim Classic ne charge (`UnitBuff`, `GetTalentInfo` absents). |
| `## Interface: 16001` (règle `GetBuildInfo` pour 1.60.1). | TOC : `## Interface: 16001`. |
| Pas de royaumes. Un nom est « Prénom Nom ». L'expéditeur d'un message d'add-on s'écrit « Prénom-Nom » (trait d'union). | Notre clé de personnage n'est jamais « Nom-Royaume ». On normalise : espace ↔ trait d'union, une seule fonction. |
| `GetRealmName()` peut renvoyer nil ou "". | Ne jamais concaténer un royaume. |
| ~4 000 entrées d'API ont des valeurs « secrètes » (Secret Values). Comparer, concaténer, indexer ou calculer sur un secret lève une erreur. `UnitName`, `UnitClass`, `UnitGUID`, `UnitStat`… peuvent être secrets. | Toute lecture d'unité ou de chat passe par une garde `IsSecret` (via `issecretvalue`/`canaccessvalue` s'ils existent). |
| `CHAT_MSG_GUILD`, `WHISPER`, `SYSTEM`… arrivent secrets pendant un « chat lockdown » (rencontre de boss, M+, match PvP). `CHAT_MSG_ADDON` n'est pas marqué secret. | On ne lit jamais le chat pour de la logique. Les messages d'add-on restent fiables. |
| `SendAddonMessage` refuse un argument secret et renvoie `Enum.SendAddonMessageResult` (11 = `AddOnMessageLockdown`). | Notre transport lit le code retour et remet en file d'attente. |
| `SendChatMessage` (canal guilde), invitations et `/who` exigent un clic du joueur ; depuis un timer : « Interface action failed because of an AddOn ». | Aucune action qui écrit dans le chat ou invite n'est lancée par un timer. Toujours un bouton. |
| API métiers Classic disparue (`GetNumTradeSkills`, `GetTradeSkillInfo`, `GetCraftInfo`…). Forever a `C_TradeSkillUI`. | Voir §4. |
| Infobulles : `OnTooltipSetItem` n'existe plus. On utilise `TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, fn)`. | Idem pour nous. |
| `InviteUnit`, `GetItemQualityColor`, `GetItemCount` globaux supprimés → `C_PartyInfo.InviteUnit`, `C_Item.*`. | Couche Compat minimale dès le départ. |
| Talents : un seul arbre de traits par classe (`C_ClassTalents`, `C_Traits`), les trois arbres classiques côte à côte (colonnes séparées de >2200 en `PosX`). | Pour la « spé » affichée, on compte les points par bande de position. Plus tard. |
| La guilde est un « club » : `C_Club.GetGuildClubId()`, historique du chat guilde lisible via `C_Club` hors lockdown. | Option future (fil d'actualité). |
| Banque de guilde : présente si `C_GuildBank.IsGuildBankEnabled()` répond vrai. Journal limité à 25 lignes par onglet. | Notre module banque teste cette fonction et dort sinon. |
| Les SavedVariables ne se rechargeaient pas sur une ancienne bêta (corrigé). `ReloadUI()` est protégé. | Un bouton « Sauvegarder » fait le `/reload` sur clic du joueur. |
| Le joueur peut choisir une interface « classique » ou « moderne » (`C_GameRules`). | Notre fenêtre ne dépend pas des atlas de Blizzard. |
| Niveau maximum : 60. | Constante lue d'un seul endroit. |
| Comptes d'essai et vétérans : ne peuvent pas envoyer de messages d'add-on (patch 12.1.7, 1er déc. 2026). | Mode « lecture seule » affiché, sans erreur. |

## 2. Architecture de GuildOS

- **Un global unique** `GuildOS`, sous-tables par module (`GuildOS.CommSystem`, `GuildOS.GuildBank`…).
  Chargement dans l'ordre du `.toc`. Chaque module a `Initialize()`, appelé par `Core:_InitModules()` sous
  `pcall` (un module qui plante n'empêche pas les autres de démarrer — ADR-0012). Bonne idée, gardée.
- **Base par guilde** : `GuildOSDB["NomGuilde-Royaume"]`, plus une base `_noguild` quand le perso est sans
  guilde. Défauts copiés à la résolution. Migrations au cas par cas, dispersées dans les modules.
- **État de session** dans `GuildOS.State` (non sauvegardé).
- **Localisation** : `GuildOS.L["English key"]` avec repli par métatable. 10 langues.
- **Compat** : 4 200 lignes qui enveloppent chaque appel sensible à la version (Anniversary, Forever, Retail).
- **UI** : une seule fenêtre, onglets (« salles »), thème par jetons de couleur + textures générées en Python
  (`tools/salao_art.py`) pour coins arrondis et dégradés. Deux skins.
- **Tests** : `luajit` avec un client simulé (stubs de `CreateFrame`, `C_Timer`…), un script par sujet
  (`tools/*.lua`), y compris des tests de « mutation » pour vérifier que les gardes servent à quelque chose.

Leurs propres notes (`.local-memory/current-architecture.md`) listent les défauts qu'ils n'ont pas pu
corriger à cause de la taille : accès direct à la base partout, chaînes « magiques » de types de message,
Core aux 6 responsabilités, pas de bus d'événements, pas de limite de croissance des SavedVariables.

**Leçon :** un projet qui grossit sans frontières devient impossible à refactorer. On pose les frontières
au jour 1 : bus d'événements, dépôt de données par module, protocole versionné, schémas de validation.

## 3. Synchronisation (CommSystem + SyncService)

### Transport
- Préfixe d'add-on unique. Bibliothèques : `LibSerialize` (sérialisation binaire), `LibDeflate`
  (compression + `EncodeForWoWAddonChannel`), `ChatThrottleLib` (débit), `AceComm-3.0`.
- Message court : `"S:" .. encodé`. Long : `"M:<id>:<i>:<n>:<morceau>"`, réassemblé côté réception,
  expiration après N secondes sans morceau.

### Enveloppe v2 (`SyncService`)
`{ v, id, av, dom, act, ts, rev, pv, src, data }` — version de protocole, identifiant de message,
version d'add-on, domaine, action, horodatage, révision, version de charge utile, origine.

- Déduplication par `id` (ensemble des 500 derniers).
- Révision par entité : « la plus haute gagne ». Pour les écritures concurrentes d'officiers, révision =
  `max(heure serveur, dernière + 1)`, égalité tranchée de façon déterministe (`Wins`).
- **Domaines officiers** : n'acceptés que d'un officier ET sur le canal GUILD (un homonyme d'un autre
  royaume pouvait chuchoter en se faisant passer pour l'officier — bug #78, #81).
- **Actions membres autorisées par domaine** (liste blanche) : un mot d'action global avait permis à un
  membre de se promouvoir officier partout (bug #108).
- **Domaines du canal OFFICER** : notes privées envoyées uniquement sur le canal officier, jamais à un membre.
- **Domaines « GUILD seulement »** : jamais par chuchotement.
- ACK optionnel + une relance pour les messages critiques.
- File d'envoi cadencée (0,15 s) pour éviter les saccades au login ; file de traitement différée pour les
  domaines lourds (métiers), hors combat.

### Ce qui est faible (on corrige)
1. **Morceaux non bornés.** `total` et `idx` ne sont pas plafonnés ni vérifiés (`idx` peut dépasser
   `total`). Un pair malveillant peut faire grossir la mémoire. → Plafond de morceaux, `1 ≤ idx ≤ total`,
   plafond de messages en attente par expéditeur.
2. **Décompression non bornée.** `DecompressDeflate` sans taille max : une petite charge peut se
   décompresser en très gros (bombe de décompression). → Taille compressée et décompressée plafonnées.
3. **Désérialisation sans schéma.** `StoreReceivedData` fusionne n'importe quelle clé reçue dans la fiche
   du membre (`existing[k] = v`). → Chaque domaine valide sa charge par un schéma (types, longueurs,
   bornes) et ne copie que les champs connus.
4. **Fiche membre acceptée par chuchotement.** Le « broadcast » de données perso est accepté sur n'importe
   quel canal (lié au nom de l'expéditeur, mais un non-membre peut chuchoter). → Données de membre :
   GUILD seulement, et l'expéditeur doit figurer dans le roster.
5. **Points de dons calculés sur un journal alimenté par des membres.** Les lectures du journal de banque
   partagées par n'importe quel membre entrent dans le grand livre ; un officier attribue ensuite des points
   à partir de ce grand livre. Un membre peut donc fabriquer une ligne « dépôt » et se faire créditer.
   → Chaque ligne garde sa provenance ; seules les lignes **lues par un officier lui-même** (ou relayées
   par un officier) donnent des points.
6. **Révision « la plus haute gagne » sans plafond.** Une révision énorme envoyée par un officier
   compromis bloque l'entité pour toujours. → Révision bornée à `heure serveur + marge`.

## 4. Métiers (le meilleur morceau de GuildOS)

ADR-0022, `Modules/Professions.lua`, `Data/ProfCatalogForever.lua` (généré par `tools/prof_catalog.py`
depuis les tables DB2 du client via wago.tools).

- `GetProfessions()` + `GetProfessionInfo(i)` donnent métiers et rangs **sans ouvrir de fenêtre**.
- `IsPlayerSpell(recipeID)` dit si une recette est connue, et correspond exactement à la liste de la
  fenêtre de métier (alors que `C_SpellBook.IsSpellInSpellBook` ne correspond pas).
- Donc : un **catalogue statique** de toutes les recettes de Forever (par ligne de compétence) + une boucle
  `IsPlayerSpell` = toutes les recettes connues, sans clic du joueur.
- Clés : métier par **identifiant de ligne de compétence** (171 = Alchimie, 197 = Couture…), recette par
  **identifiant de sort**. Jamais par nom (les noms dépendent de la langue).
- Synchro : un résumé par métier avec un **hash Adler-32** de la liste triée des recettes ; la liste complète
  n'est envoyée que si le hash change. Très économe.
- Le catalogue doit être régénéré à chaque build ; les recettes apprises absentes du catalogue sont ajoutées
  en « extra » quand la fenêtre est ouverte.
- Les membres sans l'add-on : métiers principaux visibles via le roster des Communautés (sans rang).

**On reprend cette approche telle quelle** (et le catalogue sous licence MIT, en le citant), ou on régénère
le nôtre avec le même principe.

**Ce que GuildOS ne fait pas** et que Horadrim Codex fait : les **recharges** (Étoffe lunaire, Transmutation
d'arcanite, Tamis à sel). On l'ajoute : `C_Spell.GetSpellCooldown(spellID)` lu hors combat, à la connexion
et après chaque craft, stocké en heure serveur de fin.

## 5. Banque de guilde

- Lecture des onglets (`QueryGuildBankTab`, `GetGuildBankItemInfo`), de l'or et des journaux
  (`QueryGuildBankLog`, `GetGuildBankTransaction`, `GetGuildBankMoneyTransaction`).
- Le journal du jeu n'a ni identifiant ni heure absolue (« il y a N heures »), et ne garde que 25 lignes par
  onglet. GuildOS reconstruit un **grand livre** sans doublons : alignement de la nouvelle lecture sur la fin
  de ce qui est connu, puis appariement des lignes égales à moins de N heures, et un identifiant de ligne
  (`lid`) déterministe (« onglet:type:objet:quantité:or:heure#n »). Deux dépôts identiques dans la même heure
  restent deux lignes. Une ligne sans nom (le jeu ne l'a pas encore résolu) fusionne avec sa jumelle nommée.
- Fonctions : inventaire consultable de partout, besoins fixés par les officiers, demandes d'objets,
  tri d'onglet (un déplacement = un retrait pour le jeu), taxe de banque, points pour les dons.

**On reprend l'algorithme du grand livre** (c'est le plus difficile à bien faire), avec la provenance des
lignes en plus (voir §3, point 5).

## 6. Points (DKP/EPGP)

`Modules/Points.lua` (3 000 lignes). **Journal d'événements** : chaque gain/dépense est une entrée avec un
`opId` unique, appliquée une seule fois partout (idempotent), publiée en « delta » ; snapshot d'officier
pour les retardataires. Plafonds hebdomadaires par motif, décroissance, etc.

**On garde le modèle « journal d'opérations idempotent »** pour nos points de contribution. Pas l'EPGP
(le loot reste à Raid Night Forever + Gargul).

## 7. Compagnon et site

- **Export** : une chaîne `"GOSCOMP1:" .. EncodeForPrint(CompressDeflate(json))` à copier-coller (versionnée,
  17 versions documentées).
- **Import** : `"GOSROST1:"` dans l'autre sens.
- **Inbox.lua** : un fichier Lua **dans le dossier de l'add-on** que le compagnon réécrit
  (`GuildOSInbox = {...}`) et que le jeu charge au `/reload`. C'est le même principe que l'AppHelper de TSM.
  Risque : c'est du code exécuté par le jeu ; le compagnon doit écrire uniquement des données, avec un
  échappement strict.

**On prévoit dès maintenant** : un module `Bridge` qui lit `AngryOwlNestInbox` (données externes,
validées par schéma comme tout ce qui vient du réseau) et un export versionné. Le compagnon viendra plus tard.

## 8. Interface

Thème par jetons de couleur, skins, textures générées. Une fenêtre unique, des onglets. Trop de choses :
c'est précisément le reproche de l'utilisateur (« trop de trucs, moche »).

**Pour Nest :** peu de sections, design plat moderne noir et or, typographie lisible, une section
« Joueurs » centrée sur la personne et ses persos.

## 9. Bonnes pratiques à copier

- Chaque module démarre sous `pcall` ; un échec est listé (`/nest status`) sans bloquer le reste.
- Coalescence des rafraîchissements d'UI (au plus une fois par N secondes) — évite les saccades.
- Files de travail différées hors combat pour les traitements lourds.
- Tests hors jeu avec `luajit` et un client simulé, y compris « secret values » qui lèvent à chaque usage.
- Tests de « confiance » (`tools/comm-trust.lua`) : vérifier qu'un membre ne peut pas envoyer un message
  d'officier.
- `.luacheckrc` strict.
- Publication CurseForge avec `BigWigsMods/packager` (saveur `forever`, alias `camelot`).
