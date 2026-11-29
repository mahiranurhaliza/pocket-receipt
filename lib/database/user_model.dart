class UserModel {
  final int? id;
  final String name;
  final String email;
  final String authProvider;
  final String createdAt;

  const UserModel({
    this.id,
    required this.name,
    required this.email,
    this.authProvider = 'local',
    required this.createdAt,
  });

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      id: map['id'] as int?,
      name: map['name'] as String,
      email: map['email'] as String,
      authProvider: (map['auth_provider'] as String?) ?? 'local',
      createdAt: map['created_at'] as String,
    );
  }
}