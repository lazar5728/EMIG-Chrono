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

À l’inscription, l’utilisateur choisit Étudiant, Délégué ou Enseignant.
Étudiants et délégués sélectionnent leur classe; l’enseignant associe son compte
à un profil enseignant présent dans le planning. Les classes actuellement
proposées sont M2 OIGL, M1 OIGL, L3 OIGL et L2 OIGL. En l’absence de compte
Scolarité, l’écran d’inscription propose de configurer le premier compte de
gestion locale. Une fois connecté, Scolarité peut consulter les comptes de cet
appareil et attribuer un rôle, une classe ou un profil enseignant.

Sur application installée, l’inscription crée le fichier texte
`emig_accounts.json` dans le dossier privé des documents. Dans un navigateur,
les mêmes données sont conservées dans le stockage local du navigateur. La
connexion vérifie l’adresse e-mail et le mot de passe à partir de ces données.
Le mot de passe n’est pas conservé en clair : seul un hachage avec sel est
enregistré.

Ces comptes restent locaux à l’appareil ou au profil du navigateur et ne sont
pas synchronisés entre plusieurs appareils. Les comptes Firebase antérieurs ne
sont pas importés automatiquement; ils doivent être réinscrits ici.
Les rôles locaux ne sont pas vérifiés par un serveur. La création du premier
compte Scolarité est donc une étape de configuration opérée par la personne
responsable sur l’appareil désigné; ce mode local ne peut pas prouver son
identité. Toute personne pouvant utiliser l’inscription avant cette première
configuration pourrait initialiser le compte Scolarité; le responsable doit
donc configurer l’appareil avant de le remettre aux utilisateurs.
Les rôles et les changements ne sont pas partagés avec les autres téléphones.

## Lancer l’application

1. Installer Flutter et Dart (Dart `^3.13.5`).
2. À la racine du projet, exécuter `flutter pub get`.
3. Lancer l’application installée avec `flutter run`.
4. Sur l’appareil de la Scolarité, créer le premier compte proposé pour
   configurer l’accès Scolarité.
5. Inscrire ensuite les autres comptes sur cet appareil, puis attribuer les
   rôles et profils depuis **Gestion > Comptes**.
6. Utiliser l’adresse e-mail et le mot de passe enregistrés pour se connecter.

La connexion locale est indépendante de Firebase. Les autres intégrations
Firebase ne sont pas initialisées par ce parcours.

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
