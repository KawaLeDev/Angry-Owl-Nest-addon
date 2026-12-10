# Décisions

Chaque décision : le choix, pourquoi, ce que ça coûte. Les plus récentes en bas.

## D1 — Réécrire plutôt que forker GuildOS
GuildOS (200 000 lignes, 106 modules) a les bonnes idées mais ses propres notes listent des défauts de
structure qu'il ne peut plus corriger (accès direct à la base partout, types de messages éparpillés, pas
de bus d'événements). On reprend ses connaissances (docs/analysis/01-guildos.md) et son catalogue de
recettes (MIT), pas son code. **Coût :** il faut tout réécrire et tout re-tester.

## D2 — Aucune bibliothèque externe
Pas de LibSerialize, LibDeflate, ChatThrottleLib ni Ace3. Un codec texte maison (`Net/Codec.lua`) borné
pour des entrées hostiles, sans compression (donc sans bombe de décompression), et un régulateur de débit
interne calé sur la règle du serveur (10 messages puis 1 par seconde par préfixe). **Coût :** des messages
un peu plus longs ; les listes de recettes sont compactées à la main (écarts en base 36).

## D3 — Une donnée n'est crue que de son auteur
Le jeu dit qui a envoyé un message, pas qui a écrit son contenu (leçon de Leather Gear Solid). Chaque
enregistrement porte son auteur ; il est « confirmé » si l'expéditeur est l'auteur, ou un officier qui s'en
porte garant. Une copie confirmée n'est jamais remplacée par une copie non confirmée. **Coût :** un perso
jamais croisé en ligne n'est connu que par copie non confirmée, jusqu'à ce qu'un officier relaie.

## D4 — Rerolls liés par preuve mutuelle
Deux persos ne forment un joueur que si chacun liste l'autre dans son propre enregistrement confirmé, avec
le même identifiant de compte. **Coût :** un reroll n'apparaît rattaché qu'après s'être connecté une fois
avec l'add-on.

## D5 — Officiers lus dans les permissions du jeu
Les officiers sont la suite de rangs du haut qui lisent le chat officier (drapeau de rang 3). Jamais cru
d'un message. Si le jeu ne répond pas : rangs 0 et 1.

## D6 — Chuchotements : nom exact, serveur compris
Sur Forever, le même prénom-nom sur un autre serveur est quelqu'un d'autre. Un chuchotement n'est lu que
si son expéditeur correspond au nom complet du roster, partie serveur comprise, et on répond à ce nom-là.

## D7 — Recettes par `IsPlayerSpell` sur un catalogue
Méthode découverte par GuildOS (leur ADR-0022) : pas besoin d'ouvrir la fenêtre de métier. Le catalogue
doit être régénéré quand Blizzard ajoute des recettes (`tools/gen_recipes.py`).

## D8 — Revenu passif : la méthode publiée par Kami-Labs
Gain par recharge = produit × prix × 0,95 − réactifs ; par mois = gain × 720 h ÷ durée de la recharge.
Les transmutations partagent une recharge : une seule compte, la meilleure. Prix : Auctionator, puis TSM,
puis le dernier prix vu, ou un prix saisi qui passe devant.

## D9 — Pas de bouton « Soutenir »
La politique de Blizzard interdit de demander des dons dans un add-on.

## D10 — Un seul dépôt pour le bot et l'add-on
(Remplacé le 10/12 : l'add-on a son propre dépôt public, voir D24.) L'add-on vivait dans `addon/` du dépôt du bot. Ils partagent le logo, la doc et, plus tard, le format
d'échange (compagnon). L'add-on a sa propre licence MIT ; le bot garde la sienne.

## D11 — Couleurs du logo officiel
Les couleurs viennent de `docs/design/angry-owl-logo.png` (`docs/UI.md`) : Owl Gold `#CD9F43` en
principal. L'emblème de la fenêtre et de la mini-carte est le hibou seul (recadré du logo), le sceau
complet est réservé aux grandes tailles.

## D12 — Menu à deux niveaux, pages déclarées
Sections fixes, pages ajoutées par fichier (`Window.AddPage`). Les pages à venir sont affichées « bientôt ».
Le composant `PlayerView` sert trois pages (Mes persos, Or passif, Roster) au lieu d'être recopié.

## D13 — Artisanat sans trafic supplémentaire
L'index « qui sait fabriquer quoi » est calculé localement à partir des enregistrements `prof` déjà
synchronisés et du catalogue (qui contient les composants). Contrairement à GuildForge, rien ne circule
en plus pour les composants. « Personne ne l'a » vient du catalogue, sans visite chez les maîtres.

## D14 — Tamis à sel = recharge d'objet
Lu avec `C_Container.GetItemCooldown`, puis `C_Item.GetItemCooldown`, puis `GetItemCooldown`, comme
Ultimate Profession Master : une API qui ne répond rien ne veut pas dire « prêt ».

## D15 — Banlist : partagée dans la guilde, signée, modérée
Tout membre peut signaler (c'est voulu : rapide). Contreparties : chaque signalement est signé de son
auteur et il ne peut parler qu'en son nom (même règle que les autres enregistrements), il peut le
retirer, et un officier peut effacer un nom pour toute la guilde.
Pas encore de partage entre guildes : hors de la guilde, il n'y a ni roster ni officiers pour savoir à qui
faire confiance, donc n'importe qui pourrait inonder ou fausser la liste. À décider : alliances de guildes
approuvées par les officiers (en jeu ou via le bot Discord). La page « Alliances » est affichée
« bientôt » en attendant. Piste retenue : un texte d'export avec aperçu avant import (modèle Global Ignore
List, `docs/analysis/04-banlist-banque-points.md`).

## D16 — Disponibilités : collecter en jeu, calculer dehors
Une grille par joueur (heures locales + décalage UTC), partagée comme les autres enregistrements.
Le jeu sert à saisir et à voir ; le planning « idéal » se calcule hors du jeu (export JSON, fichier de
sauvegarde), avec Claude ou le bot. Granularité : l'heure (suffisant pour caler un raid, 168 cases).

## D17 — Coins arrondis, verre noir, grand sceau
Demande de Kawa (10/12) : noir et or partout, coins plus ronds, un peu de transparence, le logo complet
en grand. Les coins arrondis sont de petites images blanches (`Media/Round*.tga`, `Ring*.tga`, générées
par `tools/make_shapes.py`) étirées par découpage de texture (`SetTextureSliceMargins`) : les coins gardent
leur taille. Si le client ne sait pas faire, ou si le rendu déplaît, Réglages › « Coins arrondis » revient
aux coins carrés. Le fond de la fenêtre a une opacité réglable (100 / 90 / 80 / 70 %). Le sceau complet
(168 px) est en haut de la barre latérale ; la mini-carte garde le hibou seul, en plus grand.

## D18 — Dons : les officiers tiennent le registre
Le futur système de récompenses dépendra de ce registre, donc personne ne doit pouvoir gonfler ses propres
dons : seuls les officiers écrivent (comme un trésorier). L'échange vers un officier est enregistré tout
seul pour que ce soit sans effort ; un achat (l'officier donne de l'or ou un objet) n'est pas un don.
Collecter dès maintenant, décider du barème plus tard : le registre garde tout, avec la date et la source.
Limite connue : si un officier perd son grade, ses enregistrements ne comptent plus (on ne connaît que les
grades actuels) ; à revoir avec le système de récompenses.

## D19 — Un contrat d'export versionné, prêt pour le bot et le site
Revue d'architecture du 10/12 avant le passage en public. Les deux exports existants (dispos, dons) avaient
chacun leur format et leur code JSON : remplacés par un encodeur unique (`Core/Json.lua`) et une enveloppe
commune (`Modules/Export.lua`), décrite par un JSON Schema (`contracts/`) que le bot pourra valider (zod).
L'export complet est aussi écrit dans les SavedVariables à la déconnexion : base d'un compagnon automatique.
Les noms sont mis en minuscules comme en JavaScript (accents compris) pour que le slug soit identique à
celui du bot ; corrigé avant la diffusion, sans migration.

## D20 — Tolérance entre versions
Une valeur d'énumération inconnue faisait rejeter tout l'enregistrement par les anciennes versions
(ex. un nouveau motif de banlist). Remplacé par `S.Tag()` et des limites acceptées plus larges que celles
écrites. Voir ARCHITECTURE §13.

## D21 — Panneau des officiers d'abord, points calculés
Récompenses, farm et planning dépendent de « ce que les officiers ont décidé » : un enregistrement `rules`
unique, lisible par tous (transparence). Les points ne sont pas stockés mais recalculés depuis le registre
des dons : le barème peut changer sans corrompre l'historique. Le piège connu des systèmes à dons (donner
des objets sans valeur) est évité : un objet ne vaut que ce que les officiers décident (0 par défaut).

## D22 — Agenda : vite et pour tout le monde
Le but est de déclencher des sorties de guilde : deux clics pour proposer, une alerte pour tous les membres
en ligne, un clic pour venir, invitation d'un clic. Tout le monde propose des donjons et des farms ; les
raids sont aux officiers par défaut, réglable type par type (`rules.perm`). Les présences pourront plus
tard rapporter des points (même registre, même barème).

## D23 — Cibles de chuchotement avec des tirets
Découvert en relisant GuildOS pour l'agenda : un nom Forever avec espace n'est pas une cible valide. Corrigé
partout (`Guild.WhisperName`) et le simulateur rendu aussi strict que le jeu. À confirmer en jeu, mais
GuildOS, conçu pour Forever, fait exactement ainsi.

## D24 — Dépôt public à part
Le 10/12, l'add-on part dans son propre dépôt public (KawaLeDev/Angry-Owl-Nest-addon), avec un historique
neuf ; le bot Discord reste privé. Le contrat `contracts/export-1.schema.json` est la seule chose que le bot
lit de l'add-on. Vérification avant publication : aucun mot de passe, jeton, clé, courriel ou adresse IP
dans les fichiers.

## D25 — Présences validées par les officiers ; « Points » devient « Contribution »
Les présences rapportent des points de guilde, donc seuls les officiers les valident (un organisateur ne
peut pas distribuer des points à ses amis). Les points ont quitté Économie pour Guilde › Contribution :
Kawa les prenait pour des points JcJ ; ce sont des points de guilde (dons + présences).

## D26 — Vérification avant raid : chacun répond pour soi, hors combat
Le client moderne cache les données de combat, et aucun add-on ne lit la durabilité d'un autre joueur. Donc
la vérification marche comme un appel entre add-ons : le chef demande (canal de guilde, avec la liste du
groupe), chaque add-on répond avec son propre état (chuchotement), au plus une fois toutes les 20 s par
demandeur. Ce qu'un joueur dit de lui-même est sa parole : assez pour voir qui a oublié de réparer.
Une nouvelle section « Raid » accueille ce genre d'outils (un add-on jumeau reste possible plus tard).

## D27 — Boutique : demander ne coûte rien, seul l'officier débite
Les points ne bougent qu'au moment où un officier enregistre la remise (registre `spend`, officiers seuls),
après l'avoir faite en jeu : pas de points perdus pour une récompense jamais reçue, pas d'achat sans
officier. On distingue les points gagnés (le classement, la contribution) du solde (ce qui reste).

## D28 — Banque : deux sources, aucune saisie
Forever ne documente pas clairement sa banque de guilde, et beaucoup de guildes y utilisent des personnages
banquiers. L'add-on lit donc les deux : la banque de guilde quand un membre l'ouvre (vue la plus récente par
onglet) et les sacs/banque des personnages que les officiers désignent. Personne ne tape de quantités :
le stock est ce que le jeu montre, daté et signé par celui qui l'a vu.

## D29 — Les membres ne font rien, la Guilde ouvre la fenêtre
Règle de Kawa : un membre n'a aucune saisie ni synchro à faire, tout se partage tout seul. La fenêtre
s'ouvre sur Guilde › Roster (première section du menu) ; les sections du menu sont des boutons encadrés aux
coins arrondis, texte centré, blanc au repos et or quand sélectionné.

## D30 — Étiquettes par personnage
Kawa : « ce perso-là est mon perso JcJ, celui-là mon artisan ». Chaque personnage a ses étiquettes ; on
peut étiqueter un reroll depuis son main (le champ `ct` du record liste les étiquettes de tous les persos du
compte, compté seulement pour les persos liés du même joueur). Les étiquettes d'un joueur = celles de tous
ses persos (filtre du roster, public des événements). Les anciennes étiquettes de compte (0.8) sont copiées
une fois sur chaque perso.

## D31 — Importer sa liste d'ignorés : un clic, pas automatique
Chaque membre peut verser sa liste d'ignorés du jeu (50 noms au plus) dans la banlist, signée par lui, motif
« Autre ». C'est un bouton et non un import automatique : on ignore parfois quelqu'un pour une raison
personnelle (un ami bavard), et un signalement doit rester un choix. La limite de signalements par compte
passe de 40 à 60 (les versions plus anciennes en acceptent 64).

## D32 — Fenêtre redimensionnable sans autre add-on
Un coin à tirer (en bas à droite) agrandit la fenêtre ; on ne descend pas sous la taille d'origine, pour
laquelle les pages sont dessinées. Pour plus petit, Réglages › Taille de la fenêtre (échelle 80–130 %).
Aucun conflit avec les add-ons qui déplacent les fenêtres (BlizzMove, MoveAny…) : ils visent les fenêtres
de Blizzard ; si quelqu'un les applique quand même à la nôtre, le dernier réglage gagne, rien ne casse.

## D33 — Tuer à vue
Le pendant de la banlist pour les ennemis : même partage (une liste par compte, record `kos`, effacement
par un officier `kosmod`). Quand un membre voit un nom de la liste (barre de nom, survol, cible) : son,
message à l'écran (plus de crâne : voir D42), et un message d'add-on `kosseen` à la guilde avec la zone.
Une alerte par nom toutes les 2 minutes. Un `kosseen` sur un nom absent de la liste est ignoré. Aucun
message n'est jamais envoyé dans le chat ni à l'ennemi. Les noms de joueurs restent lisibles en monde
ouvert sous Midnight ; un nom secret est simplement ignoré.

## D34 — Guides de raids et donjons : livrés + écrits par la guilde
Une encyclopédie en jeu (Raid › Guides). Le texte de base est livré avec l'add-on (`Data/Guides.lua`) :
seulement des faits vérifiés (taille, niveau, entrées, liste des boss) et la stratégie d'Onyxia. Les
raids de Forever ont ouvert le 9 décembre 2026 : leurs stratégies ne sont pas inventées, la guilde les
écrit. Officiers : record `guide` (la version d'officier la plus récente gagne, une page peut être ajoutée
ou retirée). Membres : `guidesub`, une proposition que seuls les officiers voient ; approuver = l'officier
l'enregistre (corrigée si besoin) ; refuser = `guidemod`. Section d'export `guides`.

## D35 — Commandes d'artisanat
Un clic sur une recette crée une commande (quantité 1). Record `order` par personnage (10 commandes
ouvertes au plus, 14 jours), réponses des artisans dans `orderack` (pris / fait, la plus récente gagne).
Seuls les artisans qui connaissent la recette la voient et sont prévenus ; le membre est prévenu quand
elle est prise et faite. Aucun message n'est envoyé dans le chat : chuchoter reste un bouton.

## D36 — Charte de la guilde
Règles de la guilde (tout le monde) et du roster raid (raideurs), écrites par les officiers (record
`charter`, la plus récente d'un officier gagne ; texte de départ rédigé d'après Kawa). Chaque joueur accepte
en un clic (`sign`, pour tout son compte) ; la fenêtre s'ouvre sur la charte tant que les règles de la guilde
ne sont pas acceptées, et à nouveau quand elles changent. La synchro n'est jamais bloquée. Règle de Kawa :
on peut utiliser son ID hors de la guilde à condition de prévenir au moins une semaine avant (`away`) ;
sinon on sort du roster raid. L'add-on signale les avis tardifs aux officiers.

## D37 — Add-on en anglais uniquement ; charte sur trois pages
Kawa veut une interface 100 % anglaise : la traduction française est retirée (plus de `frFR.lua`, plus de
choix de langue ; le texte intégré des guides et de la charte est en anglais). La charte est découpée :
Guild › Charter ne montre que les règles de la guilde (seule page imposée à l'ouverture) ; Raid › Roster
rules (règles du roster, et pour les officiers qui a accepté quoi) ; Raid › Raiding elsewhere (les avis).
Un build « dev » est republié automatiquement sur GitHub à chaque changement testé (CurseForge : seulement
sur le feu vert de Kawa).

## D38 — Un échange n'est plus jamais compté tout seul ; la boutique a sa section
Un échange d'enchantement a été compté comme des dons. Désormais, après un échange où l'officier reçoit sans
rien donner, l'add-on demande « record as a guild donation? » (un clic) ; les échanges avec la case « ne sera
pas échangé » (services) ne sont pas proposés. La boutique quitte Guild et devient sa propre section (Shop).
Les filtres de l'agenda partagent la place à gauche du bouton « Post an event » (ils se chevauchaient).

## D39 — Plus de section Économie
L'or passif est personnel : il va dans Character. La banque est à la guilde : Guild › Bank. Les prix vont
dans Crafting. Les onglets se resserrent tout seuls quand il y en a trop pour la largeur.

## D40 — Menu en six sections, un seul agenda, heures AM/PM
Guild (Calendar, Roster, Bank, Charter, Officers) · User (Availability, My characters, Passive gold, Profile,
My schedule) · Crafting · Raid (Guides, Raid events, Pre-raid check, Roster rules, Raiding elsewhere) · PvP
(Kill on sight, PvP events, Sightings) · Shop (Shop, Contribution, Farm, Donations) ; en bas Banlist et
Settings. Un seul agenda (Guild › Calendar) : My schedule, Raid events et PvP events n'en sont que des filtres,
pour ne pas éparpiller l'information. Heures en 12 h (AM/PM) et dates en anglais (« Dec 10 ») ; la saisie
accepte « 9pm », « 9:30 PM » ou « 21:00 ».

## D41 — Numéros de version
Chaque changement est enregistré (historique GitHub) et chaque build de test a son numéro :
« version-devN » (N = nombre de changements), par ex. 0.9.0-dev214. Un build de test passe après le
précédent et avant la version stable du même numéro (0.9.0). Une version stable (publiée sur CurseForge sur le
feu vert de Kawa) porte un numéro simple (0.9.0, 1.0.0) ; juste après, le numéro de base passe au suivant
(0.9.1) pour que les builds de test suivants soient « plus récents ». Le message en jeu « une version plus
récente est dans la guilde » marche donc aussi pour ceux qui installent à la main.

## D42 — Pas de marque automatique (tuer à vue)
Retiré le 2026-12-10, avant l'accès anticipé : l'add-on ne pose plus de crâne sur un ennemi de la liste.
`SetRaidTarget` est une fonction protégée depuis le patch 12.0 (warcraft.wiki.gg, API:SetRaidTarget) et
Blizzard a annoncé que WoW Forever restreint les add-ons qui marquent automatiquement. Garder l'appel aurait
affiché « action bloquée » à chaque rencontre et mis en risque la validation CurseForge. Restent : son,
message à l'écran, message à la guilde. Validé par Kawa.
