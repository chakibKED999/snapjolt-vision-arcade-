# SnapJolt · Projet SEM M2 IV 2026–2027

**Université des sciences et de la technologie Houari Boumediene · Département Informatique**

**Question de départ** — Comment transformer une caméra de smartphone en manette de jeu sans filmer en continu ni installer un modèle d’IA sur le téléphone ?

SnapJolt utilise une photo par action. Dans **Jolt Duel**, une main devient un choix stratégique. Dans **Echo Pop**, elle permet de reproduire une suite mémorisée. Dans **Snap Bingo**, le joueur décide quels objets reconnaître pour compléter une ligne. Les trois jeux partagent l’authentification, le classement et le système de points.

Le sujet cite la recherche d’une plante comme exemple, puis propose aussi les objets et les panneaux. Le choix retenu couvre deux familles d’images avec des classes déjà prises en charge par des modèles préentraînés. Aucun entraînement ni rendu de scène en réalité augmentée n’est nécessaire.

[Accueil](screens/accueil.png) · [Jeux](screens/jeux.png) · [Grille](screens/grille.png) · [Mémoire](screens/memoire.png) · [Score](screens/points.png)

## 1. Vérifier les exigences

| Sujet du projet | Démonstration dans l’application | Implémentation |
| --- | --- | --- |
| Inscription, nom, prénom, e-mail et connexion Firebase | Créer un compte, se déconnecter et se reconnecter | `lib/ui/auth.dart`, `lib/core/network.dart`, `backend/arcade/repository.py` |
| Mot de passe oublié et session persistante | Demander un lien puis rouvrir l’application déjà connectée | `lib/core/session.dart`, `lib/main.dart` |
| Message de bienvenue, nom complet, points et rang | Consulter l’accueil après une partie | `lib/ui/home.dart` et `Arcade.profile` |
| Deuxième interface de sélection et au moins deux jeux | Ouvrir **Jeux** puis les trois fiches de règles | `Library`, `lib/play/intro.dart` et `GET /v1/games` |
| Caméra, permission et image JSON | Refuser, réessayer, autoriser puis prendre une photo | `lib/play/lens.dart`, `finder.dart` et `network.dart` |
| Serveur Python et modèles préentraînés | Afficher le geste ou l’objet reconnu et le niveau de confiance | `backend/arcade/api.py` et `vision.py` |
| Validation côté serveur et attribution de points | Montrer un mauvais geste, réessayer puis comparer le score | `games.py`, `repository.py` et `lib/play/results.dart` |
| Sons, retour utilisateur et notifications | Activer les sons et, sur Android, les rappels et alertes de badges | `lib/core/preferences.dart`, `assets/sounds` et le manifeste Android |
| Sauvegarde Firebase, date, jeu, tentatives et résultat | Filtrer **Historique** après plusieurs parties | `players/{uid}/history`, `lib/ui/records.dart` |
| Classement général actualisé | Garder le classement ouvert sur un second client de test | `standings`, flux Firestore et rang personnel |
| Éléments supplémentaires | Défi quotidien, huit badges, statistiques, reprise, carte de score, deux langues | `games.award`, `lib/ui/profile.dart`, `lib/play/score_card.dart` |

## 2. Chemin d’une photo

```text
Téléphone Flutter
  ├── Firebase Authentication ─────────────── connexion et jeton ID
  ├── Firestore en lecture ────────────────── historique privé et classement
  └── HTTP JSON avec jeton ID ──▶ FastAPI
                                  ├── contrôle des droits et de la partie
                                  ├── MediaPipe sur CPU, uniquement au serveur
                                  ├── application de la règle de jeu
                                  └── transaction Firestore via Firebase Admin
```

1. Le client obtient un jeton Firebase. L’API vérifie ce jeton et utilise l’identifiant authentifié. Le client ne choisit jamais l’identité créditée.
2. Le serveur prépare le tour. Il choisit le coup de Blitz avant la photo, la suite de Pip ou la grille de Pico. Le coup caché de Blitz n’apparaît pas dans la réponse.
3. Après accord du joueur et permission du système, la caméra fournit un aperçu. Le retardateur est facultatif. Le déclenchement produit une seule image. Le client corrige l’orientation, reconstruit les pixels sans métadonnées et compresse en JPEG de qualité 86, côté le plus long limité à 960 pixels.
4. Le client transmet le JPEG en Base64 dans un objet JSON. Le serveur limite le corps à 1 550 000 octets, le champ image à 1 500 000 caractères et l’image décodée à deux millions de pixels. La plus petite dimension doit atteindre 96 pixels.
5. Le modèle renvoie une classe et un indice de confiance. Le serveur conserve uniquement la prédiction nécessaire à la reprise. Le client demande la validation avec l’identifiant du tour. Le serveur applique la règle, puis renvoie l’état actualisé. Une prédiction ambiguë n’équivaut pas à une réponse correcte.
6. Le client affiche la décision et joue le son associé. À la fin, le serveur enregistre dans une transaction l’historique, le total, les statistiques, les badges et la ligne du classement.

### Contrat HTTP

Les routes `/v1` exigent `Authorization: Bearer <jeton Firebase>`. Les réponses d’erreur utilisent un code métier tel que `stale_turn`, `busy` ou `bad_image`. Les erreurs de validation ne renvoient pas les photos au client.

| Méthode et chemin | Données ou effet |
| --- | --- |
| `GET /health` | Identifie le service, sa version, le projet et le mode local |
| `GET /v1/games` | Catalogue, limites, date UTC, défi et prime |
| `PUT /v1/me` | Enregistre ou modifie `first`, `last` et `avatar`. L’e-mail provient du jeton |
| `GET /v1/me` | Profil, rang, statistiques et partie en cours |
| `DELETE /v1/me` | Supprime les parties, le classement, le profil et le compte après authentification récente |
| `POST /v1/runs` | Reçoit `id` au format UUID, `game` et `room`. Un seul jeu actif par compte |
| `GET /v1/runs/{id}` | Reprend l’état autorisé, y compris l’identifiant d’une prédiction en attente |
| `POST /v1/runs/{id}/classify` | Reçoit `id` du tour, `version` égale au nombre de tentatives, `jpeg` et `target` pour le Bingo |
| `POST /v1/runs/{id}/validate` | Reçoit seulement `id` du tour. Le serveur récupère sa propre prédiction et calcule les points |
| `POST /v1/runs/{id}/finish` | Renvoie le bilan déjà enregistré lors d’un nouvel envoi. Avant toute photo, annule la partie sans créer d’historique |

La même requête de validation peut être rejouée après une coupure sans compter le tour deux fois. Un verrou de courte durée limite les conflits entre requêtes du même joueur sur une instance. Les transactions Firestore assurent la cohérence entre instances. L’inférence s’effectue hors transaction.

### Modèles et classes

- **[Gesture Recognizer](https://developers.google.com/edge/mediapipe/solutions/vision/gesture_recognizer)** utilise les classes `Closed_Fist`, `Open_Palm` et `Victory` pour le duel. La mémoire ajoute `Pointing_Up` et `Thumb_Up`. `Thumb_Down` et `ILoveYou` peuvent signaler un geste hors consigne. Le seuil de reconnaissance retenu est de 0,53. Si plusieurs gestes dépassent ce seuil, le joueur doit recommencer avec une seule main.
- **[EfficientDet-Lite2](https://developers.google.com/edge/mediapipe/solutions/vision/object_detector)** détecte jusqu’à 20 objets avec un seuil de 0,35. Parmi les objets admis dans le jeu, la cible choisie est prioritaire si elle est détectée. Ces seuils sont des paramètres du jeu et ne mesurent pas un taux de réussite global.

| Grille | Neuf classes en anglais telles que fournies au serveur |
| --- | --- |
| Bureau | laptop, keyboard, mouse, book, cup, chair, bottle, cell phone, clock |
| Salon | cup, bowl, bottle, chair, book, tv, remote, couch, clock |
| Cuisine | apple, bottle, cup, bowl, banana, spoon, fork, orange, chair |

Les trois grilles réunissent 18 classes distinctes. Pour une démonstration reproductible, préparer une tasse, une chaise, un clavier, un livre et une bouteille. La disposition de la grille varie à chaque partie. Pour le test automatisé de détection, une horloge de l’échantillon `multi_objects.jpg` est recherchée.

## 3. Règles et classement

| Jeu | Limite | Barème |
| --- | --- | --- |
| Jolt Duel | Cinq manches, dix photos au maximum | 60 points par victoire, 10 par égalité et 40 supplémentaires pour cinq victoires. Trois victoires suffisent pour réussir |
| Echo Pop | Trois cœurs et quinze photos | 35 points par geste correct, 30 supplémentaires par série terminée. Une série parfaite de neuf gestes donne 405 points |
| Snap Bingo | Dix photos et huit lignes possibles | 50 points par nouvelle case et 120 supplémentaires pour la première ligne. Trois bonnes photos alignées valent 270 points |

Le premier succès quotidien dans le jeu désigné donne 75 points supplémentaires. Le record personnel est calculé avant cette prime. Le rang est égal à un plus le nombre de joueurs ayant strictement plus de points. Les ex aequo partagent le même rang. Le classement affiche les 50 premiers et le rang du joueur connecté. La série de jours progresse avec les parties enregistrées à des dates UTC consécutives.

Les documents `players/{uid}` et leur historique sont privés. Les parties en cours sont réservées au serveur. La collection `standings` expose aux joueurs connectés uniquement le pseudo, l’avatar, le nombre de parties et les points. Les règles Firestore interdisent toute écriture depuis l’application. La suppression du compte exige une vérification récente du mot de passe.

## 4. Liens avec les TP et le cours

Les exercices des TP servent de références techniques. Le cahier des charges du projet définit le produit final.

| Support | Application dans SnapJolt |
| --- | --- |
| Installation et configuration Flutter, TP1 | Projet Flutter, exécution Android et navigateur, APK local et préparation de la signature de distribution |
| TP2 | Ressources dans `pubspec.yaml`, navigation, formulaires, widgets et animation de l’interface |
| TP Firebase | `firebase_core`, `firebase_auth`, `cloud_firestore`, session, historique et flux temps réel |
| TP3 Flutter et Java | Lecture d’effets par `just_audio`, arrêt du son en arrière-plan et libération des lecteurs. Les rappels passent par le planificateur Android |
| TP4 Flutter et Java | `camera`, `permission_handler`, `path_provider` et `path`. Gestion de l’autorisation, de l’aperçu et des fichiers temporaires |
| TP5 Flutter | `Future`, `async/await`, lecture et suppression du JPEG temporaire, reprise après interruption réseau |
| TP6 Flutter et cours de systèmes mobiles | Cycle de vie, coût CPU, batterie et mémoire. Le téléphone envoie une photo par action, arrête la caméra en pause et déporte l’IA vers le serveur |

### Mesures à faire sur téléphone

Sur un téléphone autorisé, garder `python tool/local.py --usb` ouvert et lancer `flutter run --profile -d IDENTIFIANT --dart-define=SNAPJOLT_LAB=true` depuis un deuxième terminal. Observer avec Android Studio Profiler et Flutter DevTools. Relever la mémoire au repos, après dix photos et après fermeture du jeu. Comparer le CPU pendant l’aperçu, la compression et la pause. Vérifier que l’indicateur caméra disparaît en arrière-plan. Mesurer sur le même téléphone, avec les mêmes conditions d’éclairage et de connexion. Aucun résultat de consommation n’est présumé.

## 5. Démonstration proposée

1. **Compte et identité** — créer un profil de démonstration et montrer le pseudo distinct du nom réel.
2. **Jolt Duel** — expliquer l’indice, montrer le geste et le résultat, puis vérifier un tour avec la même main hors cadre pour observer la nouvelle tentative.
3. **Echo Pop** — montrer la mémorisation, un geste réussi et la perte d’un cœur après un geste différent.
4. **Snap Bingo** — sélectionner une grille et valider une case. Mettre en pause, revenir à l’accueil et reprendre.
5. **Firebase** — terminer la partie, montrer les points, l’historique et le classement. Pour deux clients, conserver le serveur de `Play-USB.cmd`, ouvrir le client installé et lancer `flutter run -d chrome` dans un autre terminal avec un deuxième compte.
6. **Architecture et limites** — présenter le contrat de classification, les contrôles côté serveur et les essais restants sur appareil. Voir [le rapport de vérification](VERIFY.md).

Le sujet prévoit un groupe de cinq à six étudiants. Une répartition possible couvre l’interface, l’authentification et les données, la caméra et les ressources mobiles, le serveur et le barème, les modèles et l’évaluation, puis les essais et la démonstration. Les auteurs et contributions réels sont à indiquer par le groupe.
