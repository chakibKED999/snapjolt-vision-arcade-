import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/domain.dart';
import '../core/session.dart';

extension DisplayStrings on BuildContext {
  String number(num value) =>
      NumberFormat.decimalPattern(fr ? 'fr' : 'en').format(value);
  String when(DateTime time) =>
      DateFormat.MMMd(fr ? 'fr' : 'en').add_Hm().format(time);

  String roomName(Room room) => switch (room) {
    Room.desk => t('Office', 'Bureau'),
    Room.home => t('Lounge', 'Salon'),
    Room.kitchen => t('Kitchen', 'Cuisine'),
  };

  String sign(String? code) => switch (code) {
    'rock' => t('Rock', 'Pierre'),
    'paper' => t('Paper', 'Feuille'),
    'scissors' => t('Scissors', 'Ciseaux'),
    'point' => t('Point up', 'Index levé'),
    'up' => t('Thumbs up', 'Pouce levé'),
    'down' => t('Thumbs down', 'Pouce baissé'),
    'love' => t('Love', 'Amour'),
    'mouse' => t('Mouse', 'Souris'),
    'laptop' => t('Laptop', 'PC portable'),
    'keyboard' => t('Keyboard', 'Clavier'),
    'book' => t('Book', 'Livre'),
    'chair' => t('Chair', 'Chaise'),
    'cup' => t('Cup', 'Tasse'),
    'bottle' => t('Bottle', 'Bouteille'),
    'cell phone' => t('Phone', 'Téléphone'),
    'clock' => t('Clock', 'Horloge'),
    'tv' => t('TV', 'Télé'),
    'remote' => t('Remote', 'Télécommande'),
    'apple' => t('Apple', 'Pomme'),
    'banana' => t('Banana', 'Banane'),
    'orange' => 'Orange',
    'fork' => t('Fork', 'Fourchette'),
    'spoon' => t('Spoon', 'Cuillère'),
    'couch' => t('Sofa', 'Canapé'),
    'bowl' => t('Bowl', 'Bol'),
    _ => t('No match', 'Non reconnu'),
  };

  String failure(Object? error) {
    final code = switch (error) {
      ArcadeError e => e.code,
      FirebaseException e => e.code,
      _ => '',
    };
    return switch (code) {
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' ||
      'invalid-login-credentials' => t(
        'Check your email and password and try again.',
        'Vérifie ton e-mail et ton mot de passe.',
      ),
      'email-already-in-use' => t(
        'That email has an account. Sign in or reset your password.',
        'Cet e-mail est déjà utilisé. Connecte-toi ou réinitialise ton mot de passe.',
      ),
      'weak-password' => t(
        'Choose a longer password with a mix of characters.',
        'Choisis un mot de passe plus long et varié.',
      ),
      'invalid-email' => t(
        'Enter a valid email address.',
        'Saisis une adresse e-mail valide.',
      ),
      'user-disabled' => t(
        'This account has been disabled.',
        'Ce compte a été désactivé.',
      ),
      'slow_down' || 'too-many-requests' => t(
        'Take a short break, then try again in a minute.',
        'Fais une pause et réessaie dans une minute.',
      ),
      'sign_in' || 'reauthenticate' || 'requires-recent-login' => t(
        'Please sign in again to continue.',
        'Reconnecte-toi pour continuer.',
      ),
      'deleting' => t(
        'Deletion is in progress. Retry deletion to finish.',
        'Suppression en cours. Relance la suppression pour terminer.',
      ),
      'config' => t(
        'This build is missing its connection settings.',
        'Configuration de connexion manquante.',
      ),
      'bad_image' || 'image_size' => t(
        'That picture could not be read. Take another photo.',
        'Photo illisible. Prends une autre photo.',
      ),
      'busy' => t(
        'The camera service is busy. Try again shortly.',
        'Le service est occupé. Réessaie dans un instant.',
      ),
      'another_game' => t(
        'Finish your saved game first.',
        'Termine ta partie en cours.',
      ),
      'not_active' || 'already_finished' => t(
        'This game has ended. Go back to the arcade.',
        'Cette partie est terminée. Retourne à l’arcade.',
      ),
      'invalid_request' => t(
        'Check the details and try again.',
        'Vérifie les informations saisies.',
      ),
      'stale_turn' || 'pending_turn' => t(
        'This turn changed. Reload your game.',
        'Le tour a changé. Recharge la partie.',
      ),
      'camera' => t(
        'The camera is busy. Close other camera apps and retry.',
        'La caméra est occupée. Ferme les autres applis et réessaie.',
      ),
      'offline' || 'network-request-failed' || 'unavailable' =>
        read.api.local
            ? t(
                'Can’t reach SnapJolt Lab. Start the local host and check your USB connection.',
                'SnapJolt Lab est inaccessible. Démarre le serveur local et vérifie le câble USB.',
              )
            : t(
                'Can’t reach SnapJolt. Check your connection and try again.',
                'SnapJolt est inaccessible. Vérifie ta connexion et réessaie.',
              ),
      _ => t(
        'Something went wrong. Please try again.',
        'Une erreur est survenue. Réessaie.',
      ),
    };
  }
}

extension GameCopy on Game {
  String get title => switch (this) {
    Game.duel => 'Jolt Duel',
    Game.echo => 'Echo Pop',
    Game.bingo => 'Snap Bingo',
  };
  String get heroName => switch (this) {
    Game.duel => 'Blitz',
    Game.echo => 'Pip',
    Game.bingo => 'Pico',
  };
  String tag(BuildContext c) => switch (this) {
    Game.duel => c.t('Strategy', 'Stratégie'),
    Game.echo => c.t('Memory', 'Mémoire'),
    Game.bingo => c.t('Discovery', 'Exploration'),
  };
  String tagline(BuildContext c) => switch (this) {
    Game.duel => c.t(
      'Beat Blitz at rock, paper, scissors.',
      'Défie Blitz à pierre-feuille-ciseaux.',
    ),
    Game.echo => c.t(
      'Watch the signs. Play them back.',
      'Retiens les gestes et reproduis-les.',
    ),
    Game.bingo => c.t(
      'Find three things in a row.',
      'Aligne trois objets autour de toi.',
    ),
  };
  List<String> rules(BuildContext c) => switch (this) {
    Game.duel => [
      c.t(
        'Show a fist, flat palm or V to the camera. Blitz picks a move before you shoot.',
        'Montre un poing, une paume ou un V. Blitz joue avant ta photo.',
      ),
      c.t(
        'Rock beats scissors. Scissors beat paper. Paper beats rock. Use the clue to rule out one move.',
        'La pierre bat les ciseaux, les ciseaux battent la feuille et la feuille bat la pierre. L’indice élimine un geste.',
      ),
      c.t(
        'Win 3 of 5 throws. Get 60 per win, 10 per draw and 40 extra for a sweep. You have 10 photos.',
        'Gagne 3 manches sur 5. Une victoire vaut 60 points, un nul 10 et un sans-faute 40 de plus. Tu as 10 photos.',
      ),
    ],
    Game.echo => [
      c.t(
        'Watch Pip’s hand signs before they disappear. Each round adds one more sign.',
        'Mémorise les gestes de Pip avant qu’ils disparaissent. Chaque série ajoute un geste.',
      ),
      c.t(
        'Repeat the sequence in order, one photo per sign. A wrong sign costs a heart. You have 3 hearts and 15 photos.',
        'Reproduis la série dans l’ordre, un geste par photo. Une erreur coûte un cœur. Tu as 3 cœurs et 15 photos.',
      ),
      c.t(
        'Clear all 3 sequences. Get 35 per sign and 30 extra for each complete sequence.',
        'Termine les 3 séries. Gagne 35 points par geste et 30 de plus par série réussie.',
      ),
    ],
    Game.bingo => [
      c.t(
        'Pick a room, then tap a tile on the board. Find that object and take a photo.',
        'Choisis une pièce et touche une case. Trouve l’objet et prends-le en photo.',
      ),
      c.t(
        'Fill any row, column or diagonal in 10 photos. You can switch targets between photos.',
        'Complète une ligne, colonne ou diagonale en 10 photos. Tu peux changer de cible entre deux photos.',
      ),
      c.t(
        'Each tile is worth 50 points. Complete a line to earn another 120.',
        'Chaque case rapporte 50 points. Une ligne complète rapporte 120 points de plus.',
      ),
    ],
  };
}

const badges = <String, (String, String, String, String, String)>{
  'debut': (
    'star',
    'First snap',
    'Premier clic',
    'Finish a game',
    'Termine une partie',
  ),
  'duelist': (
    'glove',
    'Knockout',
    'K.-O.',
    'Win Jolt Duel',
    'Gagne à Jolt Duel',
  ),
  'mastermind': (
    'brain',
    'Total recall',
    'Sans oubli',
    'Clear Echo Pop',
    'Réussis Echo Pop',
  ),
  'scout': (
    'camera',
    'Sharp eye',
    'Œil de lynx',
    'Win Snap Bingo',
    'Gagne à Snap Bingo',
  ),
  'daily': (
    'target',
    'On target',
    'Dans le mille',
    'Clear a daily game',
    'Gagne le défi du jour',
  ),
  'triple': (
    'crown',
    'Triple crown',
    'Triplé',
    'Clear all 3 games',
    'Remporte les 3 jeux',
  ),
  'club': (
    'gem',
    '1K club',
    'Club 1K',
    'Earn 1,000 points',
    'Gagne 1 000 points',
  ),
  'streak': (
    'fire',
    'On a roll',
    'En série',
    'Play 3 days in a row',
    'Joue 3 jours de suite',
  ),
};
