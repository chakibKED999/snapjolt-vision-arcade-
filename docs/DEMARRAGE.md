# Lancer SnapJolt

SnapJolt propose trois jeux de caméra. La version **Lab** utilise le PC comme serveur de jeu et comme environnement de test Firebase. Les deux modèles d’IA s’exécutent sur le PC. L’application Android communique avec lui par USB. La version web utilise la webcam et le même serveur.

![Trois écrans de SnapJolt avec des données de démonstration](showcase.png)

## Premier essai sur le PC

1. Si tu as reçu `SnapJolt-PlayKit.zip`, extrais tout le dossier dans un chemin court, par exemple `C:\Dev\snapjolt`. Sur le PC de développement, tu peux directement utiliser le dossier du projet.
2. Double-clique sur **`Play-Web.cmd`**. Laisse la fenêtre ouverte. Le premier démarrage peut prendre quelques minutes.
3. Le navigateur s’ouvre sur [l’arcade locale](http://127.0.0.1:18440/). Choisis **FR** si nécessaire. Clique sur **Créer un compte**. Utilise un prénom et un nom fictifs, une adresse telle que `testeur@example.test` et un mot de passe de test de huit caractères au minimum. Ne réutilise aucun vrai mot de passe.
4. Ouvre **Jeux**, puis **Jolt Duel**. Lis la notice sur les photos, accepte si tu souhaites jouer, puis autorise la caméra. Ferme les autres applications qui utilisent la webcam.
5. À la fin de la séance, ferme l’application, appuie une fois sur **Ctrl+C** dans le terminal et attends la fin de l’export. Cette étape préserve les comptes de démonstration et les scores dans `.local/state`. Une fermeture brutale peut perdre les dernières modifications.

## Essai sur un téléphone Android

Le téléphone doit disposer d’une caméra et tourner sous Android 7 ou version ultérieure. Choisis un câble USB qui transporte les données.

1. Arrête d’abord le lanceur web. Active les options développeur et le débogage USB sur ton téléphone. Branche-le au PC et vérifie la demande d’autorisation affichée par Android avant de l’accepter.
2. Lance **`Install-and-play.cmd`**. Le script démarre les services locaux, installe ou met à jour **SnapJolt Lab** et ouvre l’application. Confirme sur le téléphone si Android le demande.
3. Pour les séances suivantes, utilise **`Play-USB.cmd`** et ouvre l’application déjà installée. Le câble et le terminal restent nécessaires pendant la partie.
4. Arrête le serveur avec **Ctrl+C** avant de débrancher le câble. Désactive le débogage USB si tu ne l’utilises plus.

Le serveur écoute sur le PC en boucle locale. Le lanceur crée des redirections `adb reverse` pour les ports 19139, 18139 et 18140. Il retire à la fermeture les redirections qu’il a créées. Aucune ouverture du pare-feu ni adresse IP à saisir.

Si plusieurs téléphones ou émulateurs sont branchés, relève l’identifiant dans `adb devices`, puis utilise `python tool/local.py --install --device IDENTIFIANT`. Si tu n’as que les sources, lance `Run-Flutter.cmd` avec Flutter installé, ou fabrique d’abord le kit avec `python tool/build_lab.py`.

## Réussir les premières parties

| Jeu | Action | Conseils |
| --- | --- | --- |
| **Jolt Duel** | Gagne au moins trois des cinq manches de pierre, feuille, ciseaux. | Lis l’indice. Si Blitz exclut les ciseaux, une paume peut gagner contre la pierre ou faire égalité avec la feuille. |
| **Echo Pop** | Mémorise les séries de deux, trois puis quatre gestes. Prends une photo pour chaque geste. | Utilise le retardateur de trois secondes pour poser le téléphone. L’icône de répétition permet de revoir les gestes. |
| **Snap Bingo** | Sélectionne une grille et aligne trois objets reconnus. | Commence par les objets disponibles dans la pièce. Une tasse, une chaise ou un clavier se distinguent mieux si l’arrière-plan est simple. |

Un seul geste bien éclairé doit apparaître dans le cadre, avec les doigts et le poignet visibles. Garde les visages, les écrans privés et les documents personnels hors champ. Le jeu envoie une photo après chaque déclenchement. Une image non reconnue consomme une tentative. Une erreur de connexion permet de réessayer le même tour.

Le défi du jour rapporte 75 points supplémentaires à sa première réussite. Il change à minuit UTC. Le bouton de fermeture permet de reprendre une partie plus tard ou de terminer avec les points obtenus. Une partie quittée avant toute photo ne crée aucune entrée dans l’historique.

## Sur un autre PC Windows

| Outil | Version de référence | Nécessaire pour |
| --- | --- | --- |
| Python 64 bits | 3.13 | FastAPI, MediaPipe et les lanceurs |
| Node.js et npm | 24 et 11 | La suite d’émulation Firebase |
| JDK | 21 | L’émulateur Firestore |
| Chrome ou Edge récent | Avec accès à une webcam | La démo web |
| Android SDK Platform-Tools | `adb` dans le PATH ou sous le SDK | Le téléphone USB |
| Flutter et SDK Android | Flutter 3.47.7, Dart 3.13.5, SDK 37 | La modification des sources et la compilation |

La première installation des dépendances et de l’émulateur Firestore demande une connexion internet. Les fichiers des modèles et les modules Firebase utilisés par le navigateur sont déjà dans le kit. Lance le kit une fois sur le PC de soutenance avant la séance.

```powershell
python --version
node --version
npm.cmd --version
java -version
python tool/local.py --setup
python tool/local.py --web
```

## En cas de problème

- **Le navigateur ne s’ouvre pas** — attends le message de démarrage, puis ouvre [127.0.0.1 sur le port 18440](http://127.0.0.1:18440/). Vérifie [l’état du serveur](http://127.0.0.1:18140/health). Si une autre fenêtre SnapJolt fonctionne, ferme-la avec Ctrl+C.
- **La caméra est refusée** — réactive l’autorisation dans les réglages du site ou les paramètres Android de SnapJolt, puis réessaie. Les notifications Android restent facultatives.
- **Le téléphone est hors ligne** — vérifie que `adb devices` indique `device`, reconnecte le câble et relance `Play-USB.cmd`. L’APK Lab seul ne contient pas le serveur.
- **Mot de passe oublié** — utilise le bouton de réinitialisation. En mode Lab, ouvre sur le PC le dernier lien indiqué dans `.local/firebase.log`. Dans Firebase en production, le lien arrive par e-mail.
- **Compte de test à supprimer** — passe par **Profil → Réglages → Supprimer le compte** ou [la page locale de suppression](http://127.0.0.1:18140/account/delete?lang=fr). La suppression exige le mot de passe et retire aussi les scores de ce compte.
- **Après une modification de code** — utilise `python tool/build_lab.py` pour régénérer les versions web et Android. `Play-Web.cmd` utilise le client déjà compilé quand il existe.

Pour la soutenance, consulte le [dossier technique SEM](PROJET_SEM.md). Pour une version indépendante du PC, suis le [guide de publication](RELEASE.md).
