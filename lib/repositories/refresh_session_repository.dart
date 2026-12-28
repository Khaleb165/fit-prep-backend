import 'package:fit_prep_backend/database/app_database.dart';
import 'package:postgres/postgres.dart';

abstract class RefreshSessionRepository {
  Future<void> create(String hash, String userId, DateTime expiresAt);
  Future<String?> rotate(String oldHash, String newHash, DateTime now);
  Future<void> revoke(String hash);
}

class InMemoryRefreshSessionRepository implements RefreshSessionRepository {
  final _sessions =
      <String, ({String userId, DateTime expiresAt, String? previous})>{};

  @override
  Future<void> create(String hash, String userId, DateTime expiresAt) async {
    _sessions[hash] = (userId: userId, expiresAt: expiresAt, previous: null);
  }

  @override
  Future<String?> rotate(String oldHash, String newHash, DateTime now) async {
    final session = _sessions[oldHash];
    if (session == null || !session.expiresAt.isAfter(now)) return null;
    _sessions.remove(oldHash);
    _sessions[newHash] = (
      userId: session.userId,
      expiresAt: session.expiresAt,
      previous: oldHash,
    );
    return session.userId;
  }

  @override
  Future<void> revoke(String hash) async {
    _sessions.removeWhere(
      (key, value) => key == hash || value.previous == hash,
    );
  }
}

class PostgresRefreshSessionRepository implements RefreshSessionRepository {
  PostgresRefreshSessionRepository(this._database);
  final AppDatabase _database;

  @override
  Future<void> create(String hash, String userId, DateTime expiresAt) async {
    await _database.execute(
      Sql.named(
        'INSERT INTO refresh_sessions (token_hash, user_id, expires_at) '
        'VALUES (@hash, @user, @expiry)',
      ),
      parameters: {'hash': hash, 'user': userId, 'expiry': expiresAt},
    );
  }

  @override
  Future<String?> rotate(String oldHash, String newHash, DateTime now) async {
    final rows = await _database.execute(
      Sql.named(
        'UPDATE refresh_sessions '
        'SET previous_hash = token_hash, token_hash = @new_hash '
        'WHERE token_hash = @old_hash AND expires_at > @now RETURNING user_id',
      ),
      parameters: {'old_hash': oldHash, 'new_hash': newHash, 'now': now},
    );
    return rows.isEmpty ? null : rows.first[0]! as String;
  }

  @override
  Future<void> revoke(String hash) async {
    await _database.execute(
      Sql.named(
        'DELETE FROM refresh_sessions '
        'WHERE token_hash = @hash OR previous_hash = @hash',
      ),
      parameters: {'hash': hash},
    );
  }
}
