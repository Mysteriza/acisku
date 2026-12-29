import 'package:flutter_test/flutter_test.dart';

import '../../tool/release.dart';

void main() {
  test('parsing Conventional Commit dan breaking change', () {
    final feat = parseConventionalCommit(
      hash: 'abcdef1234567890',
      subject: 'feat(search): tambah pencarian global',
    );
    expect(feat, isNotNull);
    expect(feat!.type, 'feat');
    expect(feat.scope, 'search');
    expect(feat.breaking, isFalse);

    final breaking = parseConventionalCommit(
      hash: '1234567890abcdef',
      subject: 'fix(api)!: ubah format backup',
      body: 'BREAKING CHANGE: versi lama tidak didukung',
    );
    expect(breaking!.breaking, isTrue);

    expect(
      parseConventionalCommit(hash: 'x', subject: 'commit bebas tanpa format'),
      isNull,
    );
  });

  test('menentukan bump dari kumpulan commit', () {
    ReleaseCommit commit(String type, {bool breaking = false}) => ReleaseCommit(
      hash: '1234567',
      subject: '$type: contoh',
      type: type,
      breaking: breaking,
    );

    expect(calculateBump([commit('docs'), commit('chore')]), VersionBump.none);
    expect(calculateBump([commit('fix')]), VersionBump.patch);
    expect(calculateBump([commit('fix'), commit('feat')]), VersionBump.minor);
    expect(
      calculateBump([commit('feat'), commit('fix', breaking: true)]),
      VersionBump.major,
    );
  });

  test('menghitung versi berikutnya dan build number', () {
    expect(nextVersion('1.1.0+2', bump: VersionBump.minor), '1.2.0+3');
    expect(nextVersion('1.1.0+2', bump: VersionBump.major), '2.0.0+3');
    expect(nextVersion('1.1.0+2', bump: VersionBump.patch), '1.1.1+3');
    expect(
      nextVersion('1.1.0+2', bump: VersionBump.minor, buildNumber: 2063),
      '1.2.0+2063',
    );
    expect(nextVersion('1.1.0+2', bump: VersionBump.none), '1.1.0+3');
  });

  test('membuat catatan rilis per jenis perubahan', () {
    final notes = renderReleaseNotes(
      version: '1.2.0',
      commits: const [
        ReleaseCommit(
          hash: 'abcdef1234',
          subject: 'feat(search): pencarian global',
          type: 'feat',
          scope: 'search',
          description: 'pencarian global',
        ),
        ReleaseCommit(
          hash: '1234567890',
          subject: 'fix(backup): perbaiki restore lokal',
          type: 'fix',
          scope: 'backup',
          description: 'perbaiki restore lokal',
        ),
      ],
    );

    expect(notes, contains('## v1.2.0'));
    expect(notes, contains('### Fitur baru'));
    expect(notes, contains('- pencarian global (abcdef1)'));
    expect(notes, contains('### Perbaikan'));
    expect(notes, contains('perbaiki restore lokal'));
  });

  test('catatan rilis pengguna menyembunyikan commit internal', () {
    final notes = renderReleaseNotes(
      version: '1.2.1',
      commits: const [
        ReleaseCommit(
          hash: 'abcdef1234',
          subject: 'feat: tambah fitur',
          type: 'feat',
          description: 'tambah fitur',
        ),
        ReleaseCommit(
          hash: '1234567890',
          subject: 'ci: ubah workflow',
          type: 'ci',
          description: 'ubah workflow',
        ),
        ReleaseCommit(
          hash: 'fedcba0987',
          subject: 'chore(release): v1.2.1',
          type: 'chore',
          description: 'v1.2.1',
        ),
      ],
    );
    expect(notes, contains('tambah fitur'));
    expect(notes, isNot(contains('ubah workflow')));
    expect(notes, isNot(contains('v1.2.1 (')));
  });
}
