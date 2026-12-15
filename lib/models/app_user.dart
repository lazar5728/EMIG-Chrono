enum AppRole {
  student,
  delegate,
  teacher,
  admin;

  String get label => switch (this) {
    AppRole.student => 'Étudiant',
    AppRole.delegate => 'Délégué',
    AppRole.teacher => 'Enseignant',
    AppRole.admin => 'Scolarité',
  };

  static AppRole fromValue(Object? value) => switch (value) {
    'delegate' => AppRole.delegate,
    'teacher' => AppRole.teacher,
    'admin' => AppRole.admin,
    _ => AppRole.student,
  };
}

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.classId = 'm2-oigl',
    this.className = 'M2 OIGL',
    this.teacherId,
    this.teacherName,
  });

  final String id;
  final String name;
  final String email;
  final AppRole role;
  final String classId;
  final String className;
  final String? teacherId;
  final String? teacherName;

  factory AppUser.fromProfile({
    required String id,
    required String email,
    required Map<String, dynamic> profile,
  }) {
    return AppUser(
      id: id,
      name: profile['name'] as String? ?? email.split('@').first,
      email: email,
      role: AppRole.fromValue(profile['role']),
      classId: profile['classId'] as String? ?? '',
      className: profile['className'] as String? ?? '',
      teacherId: profile['teacherId'] as String?,
      teacherName: profile['teacherName'] as String?,
    );
  }
}
