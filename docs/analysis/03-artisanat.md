# Artisanat : comment font les add-ons existants

Étude du 9 décembre 2026, avant de coder la section Artisanat de Nest.
Dépôts lus : GuildOS (MIT), GuildForge (domaine public), Ultimate Profession Master (MIT).
Lu pour les idées seulement : ProfessionMaster de Terynas (tous droits réservés, rien n'est repris).

| Add-on | Licence | Taille | Approche |
|---|---|---|---|
| [GuildOS](https://github.com/danielcosta42/guildos) | MIT | 200 k lignes (tout l'add-on) | Catalogue statique + `IsPlayerSpell`, aucun clic nécessaire |
| [GuildForge](https://github.com/TheFrosty02/GuildForge) | Domaine public (Unlicense) | 4 200 lignes, un seul fichier + bot Discord Python | Lecture de la fenêtre de métier ; listes par profession, deltas, réactifs partagés |
| [Ultimate Profession Master](https://github.com/Pimptasty/TOGProfessionMaster) | MIT | 70 k lignes, Ace3 | Synchro « hash puis fetch » par feuilles, onglets Navigateur / Guilde / Recharges / Recettes manquantes / Profit HV |
| [ProfessionMaster](https://github.com/Terynas/ProfessionMaster) | Tous droits réservés | 8,5 k lignes | Navigateur des métiers de ses propres rerolls ; pas de guilde |

## 1. Lire les recettes d'un perso

| Méthode | Qui | Avantage | Limite |
|---|---|---|---|
| `IsPlayerSpell(recetteID)` sur un catalogue de toutes les recettes de Forever | GuildOS, **Nest** | Rien à ouvrir : tout est lu à la connexion | Le catalogue doit être régénéré quand Blizzard ajoute des recettes |
| Fenêtre de métier (`C_TradeSkillUI.GetAllRecipeIDs` + `GetRecipeInfo`) | GuildForge, UPM | Donne aussi les réactifs et l'icône | Le joueur doit ouvrir chaque métier une fois |

**Choix Nest :** catalogue + `IsPlayerSpell` (déjà en place), et en complément, quand la fenêtre est
ouverte, on ajoute les recettes absentes du catalogue (cas des nouveautés). Le catalogue de GuildOS
contient aussi les **réactifs** et la **compétence requise** de chaque recette : on les garde, donc Nest
n'a pas besoin de faire circuler les réactifs entre joueurs comme GuildForge.

## 2. Synchroniser

- **GuildForge** : un message court de présence par joueur ; les listes de recettes (`L|`/`M|`) ne
  partent que si elles ont changé (hash) ; apprendre une recette envoie juste le delta (`U|old~new~+id`) ;
  les réactifs d'une recette partent une fois pour toute la guilde. Deux préfixes : un rapide pour la
  présence, un lent pour les listes.
- **UPM** : arbre de hashs (une feuille par métier et par perso, des agrégats par guilde), échange des
  hashs puis demande des seules feuilles différentes. Leur note : ne jamais ré-horodater une donnée qui
  n'a pas changé, sinon un relais périmé « gagne » contre le propriétaire.
- **Nest** : un enregistrement `prof` par perso, révision = heure serveur, résumé `{nombre, empreinte}` par
  type au `hello`, inventaire puis demande des seuls enregistrements plus récents. Même principe, déjà
  testé. La révision n'est changée que si le contenu change (comparaison du texte encodé) : la leçon d'UPM
  est déjà respectée.

**Faiblesse vue chez GuildForge :** `senderMatches` accepte tout message quand le nom de l'expéditeur est
« secret » (verrouillage du chat). Nest refuse au contraire tout message dont l'expéditeur est illisible.

## 3. Recharges

- UPM lit `GetSpellCooldown` à la connexion et sur `BAG_UPDATE_COOLDOWN`. Les transmutations forment un
  groupe à part (recharge partagée).
- **Tamis à sel :** c'est la recharge d'un **objet** (15846), pas d'un sort. UPM la lit avec
  `C_Container.GetItemCooldown`, puis `C_Item.GetItemCooldown`, et ne considère « prête » une réponse nulle
  qu'après avoir essayé les deux. **Nest corrige sa lecture en conséquence** (il lisait le sort 19566).

## 4. Interface : ce qui marche

- **GuildForge, accueil** : nouvelles de la guilde (paliers de compétence, première recette apprise dans
  la guilde), qui est en ligne avec l'add-on, recharges prêtes.
- **GuildForge, par métier** : les artisans classés par compétence avec une barre colorée par palier
  (Apprenti, Compagnon, Expert, Artisan), point vert si en ligne, dernière connexion sinon. Clic sur un
  artisan = seulement ses recettes.
- **Recette dépliée** : réactifs avec « ce que j'ai / ce qu'il faut », bouton « Demander à un artisan »
  (chuchotement préparé au meilleur artisan en ligne), lien Maj-clic dans le chat.
- **Infobulles** : « Fabricable par » sur l'objet, « Sert à » sur le réactif, au plus trois noms (en ligne
  d'abord) puis « +N ».
- **Recettes que personne n'a** : GuildForge les apprend en visitant les maîtres ; Nest les a directement
  par son catalogue.
- **Tableau des demandes** (GuildForge) et **commandes** (GuildOS) : à faire dans un second temps.
- **Tout par identifiant** : noms affichés dans la langue de chacun.

## 5. Ce que Nest fait pour la v0.2 (Artisanat)

1. **Recettes de la guilde** : filtre par métier (avec le nombre d'artisans), recherche, filtre « en ligne »
   et « personne ne l'a » ; une recette = son nom, sa qualité, ses artisans. Détail : compétence requise,
   réactifs avec ce que j'ai sur moi, artisans (en ligne d'abord), bouton « Chuchoter » qui prépare le
   message sans l'envoyer.
2. **Artisans** : par métier, les membres classés par compétence, barre et palier, en ligne, nombre de
   recettes ; clic = sa fiche.
3. **Infobulle d'objet** : « Angry Owl : Ana, Bob +2 » (en ligne d'abord), activable dans les Réglages.
4. **Tamis à sel** lu comme une recharge d'objet.

Plus tard : commandes, demandes, nouvelles de la guilde, profit HV par recette.
