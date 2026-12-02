class UserModel {
  final int? id;
  final String? uid;
  final String name;
  final String email;
  final String authProvider;
  final String createdAt;

  const UserModel({
    this.id,
    this.uid,
    required this.name,
    required this.email,
    this.authProvider = 'local',
    required this.createdAt,
  });

  String get effectiveUserId {
    final cleanUid = (uid ?? '').trim();
    if (cleanUid.isNotEmpty) return cleanUid;
    if (id != null) return id.toString();
    return email.trim();
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      id: map['id'] as int?,
      uid: map['uid'] as String?,
      name: map['name'] as String,
      email: map['email'] as String,
      authProvider: (map['auth_provider'] as String?) ?? 'local',
      createdAt: map['created_at'] as String,
    );
  }
}