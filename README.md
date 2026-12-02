# Zap — projet de départ (app native Flutter)

Zap mélange des vidéos courtes et de la messagerie. Ce dossier est le point de départ d'une **vraie app iPhone et Android**.

## Ce qui est déjà écrit
- Thème avec la palette froide (marine nuit, bleu électrique, cyan glacé, argent, rouge en touche)
- Connexion par code reçu par e-mail, ou avec Google
- Barre du bas : Accueil, Discussions, Caméra, Appels, Profil
- Fil vidéo à défilement vertical : aimer, enregistrer, partager dans un groupe, CD de musique qui tourne, nom du son
- Caméra : selfie par défaut, mode photo et vidéo, retourner la caméra, galerie
- Effets de couleur : Normal, Glace, Noir et blanc, Néon (gratuits) ; Cyber, Nuit rouge, Éclat (VIP). L'effet est enregistré avec la publication et appliqué à l'affichage
- VIP : badge sur le profil, les commentaires et le fil, effets exclusifs, vidéos jusqu'à 3 minutes au lieu d'1 minute
- Commentaires sur chaque publication
- Profils : photo, nom, pseudo, bio, statistiques, grille de publications, modification du profil
- Abonnements : suivre, ne plus suivre, listes d'abonnés et d'abonnements
- Publication : légende, visibilité (public, amis, groupe), envoi vers Supabase Storage
- Discussions de groupe en temps réel, avec les vidéos partagées
- Base de données complète (`supabase/schema.sql`) : profils, groupes, vidéos, commentaires, likes, favoris, abonnements, messages, avec règles de sécurité

## Ce qui reste à construire
1. Montage vidéo (couper, son, texte, effets)
2. Lecture d'une vidéo partagée en touchant sa bulle dans le chat
3. Achat du VIP : l'écran le présente, mais l'achat n'est pas branché. Il faut un achat intégré (RevenueCat ou `in_app_purchase`) qui, une fois validé par un serveur, passe `profiles.is_vip` à vrai. L'app ne peut pas le modifier elle-même, c'est voulu
   Photo de profil (le champ `avatar_url` existe), lecture d'une photo dans le chat
4. Liens vidéo sécurisés : le stockage est public pour l'instant, donc une vidéo « amis » ou « groupe » est accessible à qui connaît son lien exact (passer aux liens signés)
5. Messages privés à deux (la table les gère déjà : `recipient_id`)
6. Appels audio et vidéo (LiveKit ou Agora)
7. Notifications, modération (signalement, blocage), musique avec licences, âge minimum et RGPD

## Limite des effets
Les effets ne sont pas gravés dans le fichier : ils sont appliqués à l'affichage dans l'app. Quelqu'un qui télécharge le fichier brut le verrait sans effet. Pour graver les effets, il faudra un traitement vidéo (FFmpeg ou un service comme Mux).

## Sans ordinateur et sans abonnement Claude (Android)
GitHub peut compiler l'app à ta place, depuis ton téléphone, avec le fichier `build-android.yml`. Les offres gratuites de GitHub et de Supabase changent : vérifie leurs conditions sur leurs sites.

1. Crée un compte gratuit sur github.com, puis un dépôt **public** nommé `zap` (le gratuit est le plus large pour les compilations automatiques ; ton code sera visible, mais pas tes clés).
2. Dézippe `zap_native.zip` dans l'app Fichiers, puis sur github.com : « Add file », « Upload files », et envoie tout le contenu, y compris les dossiers `lib` et `supabase`, et `pubspec.yaml`.
3. Toujours sur GitHub : « Add file », « Create new file ». Dans le nom, tape `.github/workflows/build-android.yml`, puis colle le contenu de `build-android.yml`.
4. Sur supabase.com, crée un projet, ouvre « SQL Editor », colle tout `supabase/schema.sql` et lance-le. Dans « Project Settings », « API », copie l'adresse du projet et la clé « anon ».
5. Dans ton dépôt GitHub : « Settings », « Secrets and variables », « Actions », « New repository secret ». Crée `SUPABASE_URL` et `SUPABASE_ANON_KEY` avec ces deux valeurs.
6. Onglet « Actions » : lance « Construire l'app Android ». Au bout de quelques minutes, ouvre l'exécution et télécharge `zap-android`, qui contient l'APK. Sur Android, ouvre-le pour installer (autorise l'installation depuis cette source).
7. Si la compilation échoue : copie le message d'erreur du journal et envoie-le à Claude dans une conversation avec le code. Il corrige, tu renvoies le fichier modifié sur GitHub, et GitHub recompile.

Limites : cela produit une app Android à installer à la main, pas encore sur Google Play. Pour iPhone, il faut un compte développeur Apple payant et un Mac (ou un service de compilation payant). La connexion avec Google dans l'app demande une configuration supplémentaire : la connexion par code e-mail marche sans.

## Démarrer (sur un ordinateur)
1. Installe Flutter (https://docs.flutter.dev/get-started/install).
2. Crée un projet vide : `flutter create zap_app`, puis copie dans `zap_app` les dossiers `lib/` et `supabase/` et le fichier `pubspec.yaml` de ce dossier (remplace les existants).
3. Crée un projet gratuit sur https://supabase.com, ouvre l'éditeur SQL et colle tout `supabase/schema.sql`.
4. Dans Supabase, section Authentication : garde « Email » activé et ajoute « Google » avec tes identifiants Google Cloud.
5. Lance : `flutter pub get` puis
   `flutter run --dart-define=SUPABASE_URL=ton_url --dart-define=SUPABASE_ANON_KEY=ta_cle_anon`
6. Pour la caméra, ajoute les autorisations caméra et micro dans `android/app/src/main/AndroidManifest.xml` et `ios/Runner/Info.plist`.

## Publier
Un compte développeur Apple (App Store) et un compte Google Play sont nécessaires. Vérifie leurs tarifs sur leurs sites.

## Consigne à donner à l'IA (Claude Code)
> Ce dossier est le projet de départ de l'app mobile Zap, en Flutter avec Supabase. Lis le README et `supabase/schema.sql`. Construis les éléments de la liste « Ce qui reste à construire », dans l'ordre, un à la fois. Garde la palette de `lib/theme.dart`, un style à plat, et tous les textes en français. Après chaque étape, explique simplement ce que tu as fait et demande-moi de valider avant de continuer.
