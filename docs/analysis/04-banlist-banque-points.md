# Banlist, banque, commandes, points : ce que font les autres

Étude du 9 décembre 2026, pour la banlist (faite) et les prochaines pages (Banque, Points, Commandes).
Code lu, pas exécuté. **Licence = ce qu'on a le droit de reprendre** : MIT on peut s'en inspirer et
reprendre du code avec la notice ; sans licence, « tous droits réservés » ou AGPL : idées seulement.

| Add-on | Sujet | Client | Licence | Pour nous |
|---|---|---|---|---|
| [Global Ignore List](https://github.com/IceyPop/GlobalIgnoreList) | ignore, filtres de chat | **Forever (16001)** + retail | aucune | idées + faits Forever |
| [GuildSharedIgnore](https://github.com/avarishd/GuildSharedIgnore) | liste de signalements de guilde | Legion 7.3.5 | MIT | idées (comparaison) |
| [GBankClassic](https://github.com/GrumpyPlayer/GBankClassic) | persos « banquiers » | Classic | MIT | idées pour Banque |
| [CraftScan](https://github.com/pavenarius/CraftScanPvP) | commandes repérées dans le chat | retail 12.0 | MIT | idées pour Commandes |
| [CEPGP](https://github.com/sadsfae/CEPGP-Retail) | points EP/GP | retail | AGPL | idées seulement |
| [BagSync](https://github.com/Xruptor/BagSync) | objets de tous ses persos | tous | tous droits réservés | concept seulement, code non lu |

## 1. Faits WoW: Forever appris (et appliqués)

Global Ignore List est le seul de la liste à viser Forever explicitement ; ses cas particuliers valent
de l'or :

- **`UnitName(unit)` rend « Prénom », « Nom »** : la deuxième valeur est le nom de famille, pas un
  royaume. Notre banlist ne lisait que la première : corrigé avec `Util.UnitName` (testé).
- **Menus clic droit** : `contextData.name` + `contextData.server` ; sur un nom de chat il n'y a pas
  d'unité. Lu avec `Util.MenuName` (le « serveur » est pris comme nom de famille s'il n'a ni chiffre
  ni parenthèse). *À vérifier en jeu.*
- **Valeurs secrètes** : le texte du chat et même le contenu des messages d'add-on peuvent être
  secrets (combats, JcJ). CraftScan a dû être forké pour ça. Notre Transport testait le préfixe avant
  de vérifier : corrigé.
- La liste d'ignorés de Blizzard « se réinitialise à chaque connexion » sur Forever (d'après l'auteur) :
  raison de plus pour garder notre propre liste.
- Global Ignore List n'active ses retouches de la recherche de groupe **que** sur MoP et retail, pas
  sur Forever : la recherche de groupe Forever reste à vérifier avant d'y toucher.

## 2. Banlist : comparaison

| | GuildSharedIgnore | Global Ignore List | **Nest** |
|---|---|---|---|
| Partage | guilde, chacun peut tout modifier et supprimer | export/import de texte | guilde, chacun signe les siens |
| Suppression | n'importe qui, pierre tombale | locale | la sienne ; officier efface un nom |
| Usurpation | possible (nom d'auteur déclaré) | sans objet | refusée (auteur = expéditeur) |
| Alertes | groupe, chat filtré, invitation refusée | groupe, duel et invitation refusés | infobulle, groupe, invitation, chuchotement |
| Recherche de groupe | masque et bloque « Inviter » | colore en rouge | *pas encore* |

À retenir :
- **Ne pas faire comme GuildSharedIgnore** : il remplace `InviteUnit` et retire des lignes des listes
  de la recherche de groupe. Sur un client moderne, toucher aux fonctions et données de Blizzard
  « contamine » l'interface (taint) et peut bloquer des actions protégées. Global Ignore List se
  contente de `hooksecurefunc` (colorer, ajouter une ligne d'infobulle) : c'est la voie sûre.
- **Invitation de groupe** : on avertit (`PARTY_INVITE_REQUEST`), on ne refuse pas à la place du
  joueur. Fait.
- **Alliances (plus tard)** : le format texte de Global Ignore List (`GIL:TYPE:version:base64.somme`,
  aperçu avant import, 100 lignes max) est un bon modèle : un officier exporte, l'officier de la guilde
  amie colle et voit ce qu'il importe. Ça marche aussi en passant par Discord.
- Idées secondaires : annuler la dernière suppression ; importer la liste d'ignorés du jeu.

## 3. Banque (page « bientôt »)

- La vraie banque de guilde existe sur Forever si `C_GuildBank.IsGuildBankEnabled()` (voir
  `01-guildos.md` §5, GuildOS la lit déjà en détail).
- GBankClassic gère l'autre cas, fréquent : des **persos banquiers**. Un banquier est désigné par
  « gbank » dans sa **note d'officier** : seuls les officiers peuvent l'écrire, c'est une ancre de
  confiance gratuite (on lit la note, on n'écrit jamais). Il enregistre aussi les échanges et courriers
  du banquier (`TRADE_*`, `MAIL_*`) en un journal : base pour « qui a donné quoi ».
- Il gère des **demandes** (« j'aimerais 20 Étoffes lunaires ») que le banquier remplit par courrier.
- Pour Nest : le stock d'un banquier = son propre enregistrement (déjà notre modèle de confiance).

## 4. Commandes (page « bientôt »)

- CraftScan repère dans le chat les demandes (« LF BS », lien d'objet) qu'un de nos persos sait
  fabriquer, et alerte. Version Nest possible et légère : dans le **canal de guilde**, quand un lien
  d'objet fabricable par la guilde passe, afficher qui sait le faire (comme l'infobulle). Toujours
  vérifier `issecretvalue` sur le texte.
- Une commande en bonne et due forme = un enregistrement du demandeur (objet, quantité, qui fournit
  les composants), que l'artisan « prend » avec son propre enregistrement.

## 5. Points (page « bientôt »)

- CEPGP écrit les points dans les **notes d'officier** (`GuildRosterSetOfficerNote`). Nest ne modifie
  jamais le roster (règle de sûreté) : les points seront des enregistrements écrits par des officiers
  (autorité « officier » déjà prévue dans Protocol).
- Idée reprise : un **journal** lisible par tous (qui a donné ou retiré combien, pourquoi), et une
  « dégradation » (decay) éventuelle, décidée par la guilde.
