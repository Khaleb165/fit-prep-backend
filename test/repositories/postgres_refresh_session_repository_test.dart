import 'dart:io';

import 'package:fit_prep_backend/database/app_database.dart';
import 'package:fit_prep_backend/repositories/refresh_session_repository.dart';
import 'package:postgres/postgres.dart';
import 'package:test/test.dart';

void main() {
  final url = Platform.environment['PLAN_TEST_DATABASE_URL'];
  test(
    'concurrent refresh rotates exactly once and old-token logout revokes',
    () async {
      final db = AppDatabase.fromUrl(url!);
      final user = 'refresh-test-${DateTime.now().microsecondsSinceEpoch}';
      try {
        await db.ensureMigrated();
        await db.execute(
          Sql.named(
            'INSERT INTO users (id, username, email, password_hash) '
            "VALUES (@id, @id, @id, 'test')",
          ),
          parameters: {'id': user},
        );
        final repo = PostgresRefreshSessionRepository(db);
        final now = DateTime.now().toUtc();
        await repo.create('old-$user', user, now.add(const Duration(days: 1)));
        final results = await Future.wait([
          repo.rotate('old-$user', 'next-a-$user', now),
          repo.rotate('old-$user', 'next-b-$user', now),
        ]);
        expect(results.whereType<String>(), [user]);
        await repo.revoke('old-$user');
        expect(await repo.rotate('next-a-$user', 'third-a-$user', now), isNull);
        expect(await repo.rotate('next-b-$user', 'third-b-$user', now), isNull);
      } finally {
        await db.execute(
          Sql.named('DELETE FROM users WHERE id = @id'),
          parameters: {'id': user},
        );
        await db.close();
      }
    },
    skip: url == null
        ? 'Set PLAN_TEST_DATABASE_URL to a disposable PostgreSQL database.'
        : false,
  );
}
