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

Sans Firebase configuré, l’application propose une démonstration autonome
alimentée par des données fictives. Elle ne crée ni compte ni écriture réseau en
mode démonstration.

## Lancer l’application

1. Installer Flutter et Dart (Dart `^3.13.5`).
2. À la racine du projet, exécuter `flutter pub get`.
3. Pour la démonstration, lancer `flutter run`.
4. Pour connecter Firebase, créer un fichier local non versionné
   `firebase.env.json` contenant `FIREBASE_API_KEY`, `FIREBASE_APP_ID`,
   `FIREBASE_MESSAGING_SENDER_ID` et `FIREBASE_PROJECT_ID`, avec les valeurs
   des applications Firebase de votre propre projet. Pour le Web, ajouter
   `FIREBASE_AUTH_DOMAIN` et `FIREBASE_VAPID_KEY` si nécessaires. Lancer ensuite
   `flutter run --dart-define-from-file=firebase.env.json`.
5. Activer **Email/Password** dans Firebase Authentication et créer la base
   Cloud Firestore.
6. Déployer les règles et index : `firebase deploy --only firestore:rules,firestore:indexes`.

Les valeurs de configuration Firebase sont injectées au lancement et ignorées
par Git ; aucun identifiant de votre projet n’est inclus dans le dépôt. Au
premier lancement sans cette configuration, l’application reste en mode
démonstration.

## Modèle Firestore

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

Les nouveaux comptes étudiants s’inscrivent avec le code de classe fourni par
la scolarité. Une Cloud Function valide ce code et crée leur profil avec le
rôle et la classe autorisés. Créer les documents `classes/m1-oigl`,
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

Le cache hors ligne Firestore est utilisé par les SDK mobiles. La liste de
démonstration est également disponible sans réseau, sans être présentée comme
une synchronisation Firebase.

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
