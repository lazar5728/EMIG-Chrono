# EMIG Chrono

Application Flutter de consultation de l’emploi du temps et de pointage des
cours de l’EMIG. L’interface mobile suit la maquette EMIG Chrono et la vue
hebdomadaire reprend les créneaux, pauses et séances du PDF M2 OIGL fourni.

## Profils

- **Étudiant** : consulte l’emploi du temps de sa classe et ses alertes.
- **Délégué** : consulte le planning, pointe la présence de l’enseignant et
  les heures réelles, puis suit les volumes horaires cumulés.
- **Enseignant** : consulte ses propres cours et son profil.
- **Scolarité** : gère les séances, classes, matières, salles et enseignants.

## Comptes locaux

Sur application installée, l’inscription crée le fichier texte
`emig_accounts.json` dans le dossier privé des documents. Dans un navigateur,
les mêmes données sont conservées dans le stockage local du navigateur. La
connexion vérifie l’adresse e-mail et le mot de passe à partir de ces données.
Le mot de passe n’est pas conservé en clair : seul un hachage avec sel est
enregistré.

Ces comptes restent locaux à l’appareil ou au profil du navigateur et ne sont
pas synchronisés entre plusieurs appareils. Les comptes Firebase antérieurs ne
sont pas importés automatiquement; ils doivent être réinscrits ici.

## Lancer l’application

1. Installer Flutter et Dart (Dart `^3.13.5`).
2. À la racine du projet, exécuter `flutter pub get`.
3. Lancer l’application installée avec `flutter run`.
4. Choisir **Inscription** pour créer le premier compte, puis utiliser la même
   adresse e-mail et le même mot de passe pour les connexions suivantes.

La connexion locale est indépendante de Firebase. Les autres intégrations
Firebase ne sont pas initialisées par ce parcours.

## Icône et écran de lancement

L’image source de l’icône est `assets/images/emig_chrono_icon.jpg`. Pour
régénérer les icônes Android, iOS, Windows, macOS et Web après un changement,
exécuter `dart run flutter_launcher_icons`. Les écrans de lancement natifs
Android et iOS utilisent également cette image. Après génération, reconstruire
et relancer l’application pour actualiser l’icône déjà installée; sur Windows,
Flutter peut demander d’activer le Mode développeur pour créer les liens des
plugins.

## Ancienne architecture Firebase

Les collections et fonctions décrites ci-dessous restent dans le dépôt comme
référence du précédent backend. Le parcours actuel d’inscription et de
connexion ne les utilise pas et n’initialise pas Firebase.

- `users/{uid}` : `name`, `email`, `role`, `classId`, `className`.
- `classes/{classId}` : nom et année de promotion.
- `matieres/{subjectId}` : nom et `volumeHours`.
- `salles/{roomId}` : nom et capacité.
- `enseignants/{teacherId}` : nom et adresse électronique.
- `seances/{sessionId}` : `classId`, `subjectId`, `teacherId`, `roomId`,
  libellés, `startAt`, `endAt`, `dateKey` et `cancelled`.
- `pointages/{sessionId}` : statut de présence, `actualStart`, `actualEnd`,
  `subjectId`, `classId` et `delegateId`.
- `notifications/{notificationId}` : message ciblé, classe et date de création.

Dans l’ancien parcours serveur, les nouveaux comptes étudiants s’inscrivaient
avec le code de classe fourni par la scolarité. Une Cloud Function validait ce
code et créait leur profil avec le rôle et la classe autorisés. Créer les
documents `classes/m1-oigl`,
`classes/l3-oigl` et `classes/l2-oigl`, puis configurer le
secret serveur sous la forme d’un objet JSON associant un code à chaque classe,
par exemple
`{"m1-oigl":"CODE_M1","l3-oigl":"CODE_L3","l2-oigl":"CODE_L2"}`,
avec `firebase functions:secrets:set EMIG_CLASS_ENROLLMENT_CODES`. Les rôles de
délégué, enseignant et administration doivent être attribués par un
administrateur de confiance via Firebase Admin SDK; ne donnez jamais les
permissions Admin SDK à l’application cliente. Fournir à chaque étudiant le
code correspondant à sa classe. Pour qu’un enseignant voie ses séances,
l’identifiant du document dans `enseignants` doit être son UID Firebase
Authentication, attribué par la scolarité.

Le cache hors ligne Firestore était utilisé par les SDK mobiles dans ce
parcours serveur; il n’est pas utilisé par la connexion locale actuelle.

## Notifications et fonctions serveur

Chaque étudiant et délégué autorisé enregistre le jeton FCM de son appareil
sur son propre profil. Les règles Firestore limitent l’écriture du jeton au
profil authentifié et interdisent de modifier le rôle ou la classe pendant cet
enregistrement. Une Cloud Function résout côté serveur
les jetons des seuls utilisateurs rattachés à la classe concernée, puis détecte
les changements de salle, d’horaire, d’enseignant ou les annulations pour
envoyer les alertes ciblées. Contrairement à un topic FCM public, un étudiant
ne peut pas s’abonner depuis le client aux alertes d’une autre classe. Une
tâche planifiée envoie le rappel 15 minutes avant le cours et enregistre son
envoi pour éviter les doublons.

Déployer les fonctions depuis le dépôt nécessite d’installer les dépendances
dans `functions/` puis d’exécuter `firebase deploy --only functions`. Les
fonctions utilisent l’Admin SDK côté serveur; aucun secret ni jeton FCM n’est
stocké dans le client.

## Validation

- `flutter analyze`
- `flutter test`
- Tests des règles Firestore : installer Node.js 20, exécuter `npm install`
  dans `functions/`, puis `npm run test:rules`.

Le PDF de la semaine est généré localement à partir des séances consultées et
peut être enregistré ou partagé.
