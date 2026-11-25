import '../core/database/db_values.dart';

/// The owner's account on this phone (mirror of the Supabase user).
class Profile {
  const Profile({
    required this.id,
    required this.email,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String email;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toRow() => {
        'id': id,
        'email': email,
        'created_at': DbValues.ms(createdAt),
        'updated_at': DbValues.ms(updatedAt),
      };

  static Profile fromRow(Map<String, Object?> row) => Profile(
        id: row['id']! as String,
        email: row['email']! as String,
        createdAt: DbValues.date(row['created_at']),
        updatedAt: DbValues.date(row['updated_at']),
      );
}
