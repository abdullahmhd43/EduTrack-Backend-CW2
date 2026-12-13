enum UserRole { student, lecturer, admin }

UserRole roleFromString(String? v) {
  switch (v) {
    case 'lecturer':
      return UserRole.lecturer;
    case 'admin':
      return UserRole.admin;
    default:
      return UserRole
          .student; // accounts cached before roles existed are students
  }
}

extension UserRoleX on UserRole {
  String get label => switch (this) {
        UserRole.student => 'Student',
        UserRole.lecturer => 'Lecturer',
        UserRole.admin => 'Administrator',
      };
}

class User {
  final String id;
  final String name;
  final String email;
  final String studentId;
  final String program;

  /// Comes from the server. It is only used to choose which screens to show;
  /// every protected API re-checks the role on the server.
  final UserRole role;

  const User({
    required this.id,
    required this.name,
    required this.email,
    this.studentId = '',
    this.program = '',
    this.role = UserRole.student,
  });

  bool get isStudent => role == UserRole.student;
  bool get isLecturer => role == UserRole.lecturer;
  bool get isAdmin => role == UserRole.admin;

  factory User.fromJson(Map<String, dynamic> j) => User(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        email: (j['email'] ?? '').toString(),
        studentId: (j['studentId'] ?? '').toString(),
        program: (j['program'] ?? '').toString(),
        role: roleFromString(j['role']?.toString()),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'studentId': studentId,
        'program': program,
        'role': role.name
      };

  User copyWith({String? name, String? studentId, String? program}) => User(
      id: id,
      name: name ?? this.name,
      email: email,
      studentId: studentId ?? this.studentId,
      program: program ?? this.program,
      role: role);
}
