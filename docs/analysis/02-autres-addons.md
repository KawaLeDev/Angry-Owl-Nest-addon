# Autres add-ons de guilde Forever en open source

Recherche GitHub du 9 décembre 2026 (« wow forever guild addon »). Lus en détail : trois dépôts sous
licence MIT. On en retient les idées et les faits vérifiés en jeu ; le code de Nest est écrit à neuf.

| Dépôt | Licence | Taille | Ce qu'on en retient |
|---|---|---|---|
| [Friftycode/leather-gear-solid](https://github.com/Friftycode/leather-gear-solid) | MIT | 19 k lignes | Le meilleur document sur l'API Forever et la confiance entre clients (`docs/forever-api.md`), tests de sûreté multi-clients |
| [Harl3yVT/gfoa-guildsync](https://github.com/Harl3yVT/gfoa-guildsync) | MIT | 15 k lignes | Recharges de métier, un add-on « données seules » pour le pont Discord, discrétion (« rien d'intrusif ») |
| [LUCA5G00N/dead-tired-addon](https://github.com/LUCA5G00N/dead-tired-addon) | MIT | 22 k lignes | Inventaire de toutes les fonctions `C_*` du client Forever bêta (`reference/SPEC_forever_namespaces.md`) |

Autres dépôts repérés, non lus (licence absente ou autre) : GuildKompass (contributions en or),
borjes-magasin, yeahnahmate, monster-jam-bis (add-on + compagnon), guildsim (assistant Windows à mises à
jour signées), KillOnSight (GPL-3.0), greenfang-toolkit (MIT).

---

## 1. Leather Gear Solid — la confiance, poussée au bout

### Principe central
> « Le jeu dit qui a envoyé un message, pas qui a écrit l'enregistrement qu'il contient. »

- **Provenance.** Un enregistrement d'officier (attribution, annonce, soirée de raid, sondage, réglage)
  n'est cru que s'il vient **de l'add-on d'un officier lui-même**. Un membre peut relayer une copie pour
  ceux qui se connectent plus tard, mais elle est gardée à part, marquée « non confirmée », et ne compte
  pour rien tant qu'un officier n'a pas dit la même chose.
- **Parole du membre.** Un vote ou une réponse à une soirée ne compte que si le perso du membre l'a envoyé
  lui-même (ou un officier qui le compte). Une copie relayée reste « non confirmée » partout.
- **Qui est officier** n'est cru que du maître de guilde, ou d'un officier qui relaie le réglage du maître.
- **Horodatages :** un tampon plus de 15 minutes dans le futur est refusé.
- **Chuchotements :** lus seulement d'un membre de la guilde, sous le nom exact du roster.
- **Canal officier :** considéré privé seulement si les droits de rang le garantissent
  (`C_GuildInfo.GuildControlGetRankFlags(rang)[3]` = lecture du chat officier) : les officiers sont la suite
  ininterrompue de rangs du haut qui lisent le chat officier, et aucun rang en dessous ne le lit.
- **Noms reçus nettoyés** des codes d'échappement (`|c`, `|T`, `|H`, retours à la ligne) : sinon un nom peut
  afficher une icône, une couleur ou un lien.
- **Compatibilité avant :** une clé de réglage inconnue est gardée et relayée telle quelle (24 clés max,
  valeurs simples, textes de 160 caractères), pour qu'une version future puisse en ajouter.
- **Listes de souhaits :** engagement par empreinte SHA-256 salée, publication seulement au verrouillage
  (schéma « commit-reveal »). Idée réutilisable pour des votes secrets.

### Faits API vérifiés en jeu
- **Interdits aux add-ons** (même sur clic) : changer un rang, écrire une note publique ou officier,
  renvoyer, inviter dans la guilde, changer le message du jour. Les commandes `/gpromote`, `/ginvite`…
  n'existent pas sur Forever. → Nest ne propose jamais ces actions ; au mieux il ouvre la fenêtre de guilde
  du jeu (`ToggleGuildFrame()`, hors combat).
- **Autorisés** : roster (`GetGuildRosterInfo` : 8e valeur = note officier, 17e = GUID), `C_Club` (rôles,
  métiers principaux), lecture du message du jour, chat de guilde par clic, chuchotement et invitation de
  groupe (`C_PartyInfo.InviteUnit(nom)`), messages d'add-on, ouverture de la fenêtre de guilde.
- `GUILD_ROSTER_UPDATE` arrive avec `canRequestRosterUpdate` : à vrai, la liste détenue est périmée et il
  faut redemander (`C_GuildInfo.GuildRoster()`), au plus toutes les 10 s.
- `GetProfessions()` renvoie des **places fixes** (deux métiers principaux, puis secourisme, pêche, cuisine)
  avec `nil` dans une place vide : lire par position, pas avec `ipairs`.
- `GetNumSkillLines` / `GetSkillLineInfo` n'existent que sous `C_SkillInfo`.
- **Liens d'objets :** la qualité est un numéro (`|cnIQ4:`), les suffixes aléatoires sont des « bonus IDs »
  (13e champ = nombre de bonus, puis les bonus). L'enchantement est le 2e champ. Son texte se lit via
  `C_TooltipInfo.GetHyperlink` (ligne de type `ItemEnchantmentPermanent`).
- Un enchantement posé sur un objet porté ne déclenche pas `PLAYER_EQUIPMENT_CHANGED` : écouter aussi
  `ENCHANT_SPELL_COMPLETED` et `UNIT_INVENTORY_CHANGED`.
- `C_Timer.NewTicker` passe le ticker en premier argument au callback.
- Débit serveur : 10 messages d'un coup, puis 1 par seconde.
- Les chuchotements entre add-ons ne sont pas garantis : l'add-on se chuchote à lui-même pour le tester.

### Tests
`test/mock.lua` simule un client ; `test/safety.lua` fait tourner **plusieurs clients** dans le même
processus (un officier, un membre, un add-on modifié, une version ancienne) et vérifie ce que chacun peut
faire croire aux autres. On adopte ce style.

## 2. GFoA Guild Sync — discrétion et pont Discord

- **« Rien d'intrusif »** : pas de pop-up, pas de spam de chat, pas de son ; tout est une ligne d'infobulle ou
  une fenêtre qu'on ouvre soi-même. Bonne règle par défaut pour Nest.
- **Artisans dans les infobulles** : « La guilde peut fabriquer : Nom (Couture 285) » sur un objet,
  « Réactif pour : … » sur un réactif. Très utile, peu coûteux.
- **Recharges de métier** lues dans la fenêtre de métier : `C_TradeSkillUI.GetRecipeCooldown(recipeID)`,
  stockées en heure de fin. Nest ajoute une lecture passive par `C_Spell.GetSpellCooldown` (présente sur
  Forever d'après l'inventaire de dead-tired) — à vérifier en jeu.
- **Pont Discord sans fichier Lua exécutable** : un second add-on « données seules »
  (`GFoAGuildSyncBotData`, aucun code, juste `## SavedVariables`) dont le fichier de sauvegarde est réécrit
  par l'outil d'envoi quand le jeu est fermé. Le jeu le charge au démarrage ; l'add-on principal le lit.
  Les membres sans l'outil reçoivent ces données relayées par un officier (chuchotement, morceaux).
  → Alternative plus propre au `Inbox.lua` de GuildOS. **Nest réservera un add-on `AngryOwlNest_Bridge`**
  pour cela en phase 2.
- Partage **opt-in** des statistiques personnelles (désactivé par défaut, l'or encore à part).

## 3. dead-tired — l'inventaire de l'API

`reference/SPEC_forever_namespaces.md` liste chaque espace `C_*` et ses fonctions sur la bêta 1.60.1-69913.
Utilisé pour vérifier qu'une fonction existe avant de l'appeler. Exemples confirmés :
`C_GuildBank.IsGuildBankEnabled`, `C_Secrets.*` (27 fonctions), `C_Spell.GetSpellCooldown`,
`C_TradeSkillUI.GetRecipeCooldown`, `C_TradeSkillUI.GetProfessionInfoBySkillLineID`.

---

## Synthèse : règles de sûreté retenues pour Nest

1. **L'expéditeur est la seule vérité.** On sait qui a envoyé ; on ne sait pas qui a écrit. Chaque
   enregistrement porte un « auteur » et n'est **confirmé** que si l'expéditeur est l'auteur, ou un officier
   pour un enregistrement d'officier.
2. **Canal :** données de guilde sur GUILD seulement ; chuchotements acceptés seulement d'un membre du
   roster ; canal OFFICER seulement si les droits de rang le rendent privé.
3. **Bornes partout :** taille du message brut, nombre de morceaux, taille décompressée, profondeur et
   nombre d'éléments des tables, longueur des textes, horodatage ≤ maintenant + 15 min.
4. **Schéma par type de message** : champs connus, types vérifiés, le reste ignoré (ou gardé tel quel et
   borné pour la compatibilité avant).
5. **Textes nettoyés** des codes d'échappement avant affichage.
6. **Jamais d'action protégée** (rangs, notes, invitations de guilde) ; actions de chat uniquement sur clic.
7. **Valeurs secrètes** testées avant tout usage.
