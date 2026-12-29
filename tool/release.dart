import 'dart:io';

/// Conventional Commit parsed from git history.
class ReleaseCommit {
  const ReleaseCommit({
    required this.hash,
    required this.subject,
    required this.type,
    this.scope,
    this.breaking = false,
    this.description = '',
  });

  final String hash;
  final String subject;
  final String type;
  final String? scope;
  final bool breaking;
  final String description;
}

/// Version bump selected from the collected commits.
enum VersionBump { none, patch, minor, major }

final RegExp _commitPattern = RegExp(
  r'^([a-zA-Z]+)(?:\(([^)]+)\))?(!)?: (.+)$',
);

/// Parses one commit subject and body into a Conventional Commit description.
ReleaseCommit? parseConventionalCommit({
  required String hash,
  required String subject,
  String body = '',
}) {
  final match = _commitPattern.firstMatch(subject.trim());
  if (match == null) return null;
  final type = match.group(1)!.toLowerCase();
  final scope = match.group(2);
  final bang = match.group(3) != null;
  final description = match.group(4)!.trim();
  final breaking =
      bang ||
      body.contains('BREAKING CHANGE:') ||
      body.contains('BREAKING-CHANGE:');
  return ReleaseCommit(
    hash: hash,
    subject: subject.trim(),
    type: type,
    scope: scope,
    breaking: breaking,
    description: description,
  );
}

VersionBump calculateBump(Iterable<ReleaseCommit> commits) {
  var bump = VersionBump.none;
  for (final commit in commits) {
    if (commit.breaking) return VersionBump.major;
    if (commit.type == 'feat') {
      bump = VersionBump.minor;
    } else if (commit.type == 'fix' || commit.type == 'perf') {
      if (bump == VersionBump.none) bump = VersionBump.patch;
    }
  }
  return bump;
}

/// Parses `major.minor.patch+build` from pubspec's version line.
({int major, int minor, int patch, int build}) parseVersion(String raw) {
  final match = RegExp(r'^(\d+)\.(\d+)\.(\d+)(?:\+(\d+))?$')
      .firstMatch(raw.trim());
  if (match == null) {
    throw FormatException('Versi tidak dikenali: $raw');
  }
  return (
    major: int.parse(match.group(1)!),
    minor: int.parse(match.group(2)!),
    patch: int.parse(match.group(3)!),
    build: int.parse(match.group(4) ?? '0'),
  );
}

String nextVersion(
  String current, {
  required VersionBump bump,
  int? buildNumber,
}) {
  final version = parseVersion(current);
  var major = version.major;
  var minor = version.minor;
  var patch = version.patch;
  switch (bump) {
    case VersionBump.major:
      major += 1;
      minor = 0;
      patch = 0;
    case VersionBump.minor:
      minor += 1;
      patch = 0;
    case VersionBump.patch:
      patch += 1;
    case VersionBump.none:
      break;
  }
  final build = buildNumber ?? version.build + 1;
  return '$major.$minor.$patch+$build';
}

/// User-facing release notes grouped by change type.
///
/// Internal commits (ci, chore, test, docs) are left out so the GitHub
/// Releases changelog stays readable for regular users.
String renderReleaseNotes({
  required String version,
  required Iterable<ReleaseCommit> commits,
}) {
  final buffer = StringBuffer()
    ..writeln('## v$version')
    ..writeln();
  const sections = <String, String>{
    'feat': 'Fitur baru',
    'fix': 'Perbaikan',
    'perf': 'Peningkatan performa',
    'refactor': 'Perubahan internal',
  };
  var wroteAny = false;
  for (final entry in sections.entries) {
    final selected = commits
        .where((commit) => commit.type == entry.key)
        .toList();
    if (selected.isEmpty) continue;
    wroteAny = true;
    buffer
      ..writeln('### ${entry.value}')
      ..writeln();
    for (final commit in selected) {
      final marker = commit.breaking ? '**BREAKING** ' : '';
      final text = commit.description.isEmpty
          ? commit.subject
          : commit.description;
      buffer.writeln('- $marker$text (${commit.hash.substring(0, 7)})');
    }
    buffer.writeln();
  }
  final breaking = commits.where((commit) => commit.breaking).toList();
  if (breaking.isNotEmpty) {
    buffer
      ..writeln('### Perubahan yang memutus kompatibilitas')
      ..writeln();
    for (final commit in breaking) {
      buffer.writeln('- ${commit.subject} (${commit.hash.substring(0, 7)})');
    }
    buffer.writeln();
  }
  if (!wroteAny && breaking.isEmpty) {
    buffer
      ..writeln('Pembaruan internal dan dokumentasi.')
      ..writeln();
  }
  return buffer.toString();
}

/// Reads commits from git between [baseRef] and HEAD.
List<ReleaseCommit> readCommits({String? baseRef}) {
  final range = (baseRef == null || baseRef.isEmpty)
      ? 'HEAD'
      : '$baseRef..HEAD';
  final result = Process.runSync('git', [
    'log',
    '--reverse',
    '--pretty=format:%H%x1f%s%x1f%b%x1e',
    range,
  ]);
  if (result.exitCode != 0) {
    stderr.write(result.stderr);
    exit(result.exitCode);
  }
  final parsed = <ReleaseCommit>[];
  for (final chunk in (result.stdout as String).split('\x1e')) {
    final clean = chunk.trim();
    if (clean.isEmpty) continue;
    final parts = clean.split('\x1f');
    if (parts.length < 2) continue;
    final commit = parseConventionalCommit(
      hash: parts[0].trim(),
      subject: parts[1].trim(),
      body: parts.length > 2 ? parts.sublist(2).join('\x1f') : '',
    );
    if (commit != null) parsed.add(commit);
  }
  return parsed;
}

String? detectBaseRef({String? explicit}) {
  if (explicit != null && explicit.isNotEmpty) return explicit;
  final semver = Process.runSync('git', [
    'describe',
    '--tags',
    '--abbrev=0',
    '--match',
    'v[0-9]*',
  ]);
  if (semver.exitCode == 0) return (semver.stdout as String).trim();
  final numeric = Process.runSync('git', [
    'describe',
    '--tags',
    '--abbrev=0',
    '--match',
    '[0-9]*',
  ]);
  if (numeric.exitCode == 0) return (numeric.stdout as String).trim();
  final latest = Process.runSync('git', [
    'rev-parse',
    '--verify',
    'refs/tags/latest',
  ]);
  if (latest.exitCode == 0) return 'latest';
  return null;
}

String readPubspecVersion() {
  final file = File('pubspec.yaml');
  final lines = file.readAsLinesSync();
  for (final line in lines) {
    if (line.startsWith('version:')) {
      return line.substring('version:'.length).trim();
    }
  }
  throw StateError('Baris version tidak ditemukan di pubspec.yaml');
}

void writePubspecVersion(String version) {
  final file = File('pubspec.yaml');
  final lines = file.readAsLinesSync();
  var found = false;
  final updated = [
    for (final line in lines)
      if (line.startsWith('version:'))
        (found = true) ? 'version: $version' : line
      else
        line,
  ];
  if (!found) throw StateError('Baris version tidak ditemukan di pubspec.yaml');
  file.writeAsStringSync('${updated.join('\n')}\n');
}

Future<void> main(List<String> args) async {
  var apply = false;
  var notesOnly = false;
  var tag = false;
  var commit = false;
  var push = false;
  String? baseRef;
  String? notesPath;
  int? buildNumber;
  VersionBump? forcedBump;

  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    switch (arg) {
      case '--apply':
        apply = true;
      case '--notes-only':
        notesOnly = true;
      case '--tag':
        tag = true;
      case '--commit':
        commit = true;
      case '--push':
        push = true;
      case '--hex':
      // no-op compatibility guard
      case '--from-tag':
        baseRef = args[++i];
      case '--notes':
        notesPath = args[++i];
      case '--build-number':
        buildNumber = int.parse(args[++i]);
      case '--bump':
        final value = args[++i];
        forcedBump = switch (value) {
          'none' => VersionBump.none,
          'patch' => VersionBump.patch,
          'minor' => VersionBump.minor,
          'major' => VersionBump.major,
          _ => throw ArgumentError('Bump tidak dikenali: $value'),
        };
      case '--help':
      case '-h':
        stdout.writeln('''
Pemakaian: dart run tool/release.dart [opsi]

Opsi:
  --from-tag <ref>       Hitung commit setelah ref (default: tag semver/latest)
  --notes-only           Cetak hanya catatan rilis (untuk workflow GitHub)
  --bump <jenis>         Paksa none|patch|minor|major
  --build-number <n>     Ganti build number di pubspec.yaml
  --apply                Tulis versi baru ke pubspec.yaml dan catatan rilis
  --notes <path>         Lokasi catatan rilis (default build/release-notes.md)
  --tag                  Buat tag anotasi v<versi> setelah --apply
  --commit               Commit perubahan pubspec.yaml (chore(release))
  --push                 Push commit dan tag (hanya dengan --commit dan --tag)
  --help                 Tampilkan bantuan

Tanpa --apply, skrip hanya menampilkan rencana (dry-run).
''');
        return;
      default:
        stderr.writeln('Opsi tidak dikenali: $arg');
        exitCode = 64;
        return;
    }
  }

  if (push && (!commit || !tag)) {
    stderr.writeln('--push membutuhkan --commit dan --tag.');
    exitCode = 64;
    return;
  }

  final base = detectBaseRef(explicit: baseRef);
  final commits = readCommits(baseRef: base);
  final current = readPubspecVersion();
  if (notesOnly) {
    stdout.write(
      renderReleaseNotes(version: current.split('+').first, commits: commits),
    );
    return;
  }
  final bump = forcedBump ?? calculateBump(commits);
  if (bump == VersionBump.none && forcedBump == null) {
    stdout.writeln(
      'Tidak ada commit feat/fix/perf/BREAKING setelah '
      '${base ?? 'awal repo'}; versi tetap $current.',
    );
  }
  final next = nextVersion(current, bump: bump, buildNumber: buildNumber);
  final notes = renderReleaseNotes(
    version: next.split('+').first,
    commits: commits,
  );

  stdout
    ..writeln('Versi saat ini : $current')
    ..writeln('Base ref       : ${base ?? '(awal repo)'}')
    ..writeln('Jumlah commit  : ${commits.length}')
    ..writeln('Bump           : ${bump.name}')
    ..writeln('Versi baru     : $next')
    ..writeln()
    ..write(notes);

  if (!apply) {
    stdout
      ..writeln()
      ..writeln('Dry-run. Jalankan dengan --apply untuk menulis perubahan.');
    return;
  }

  writePubspecVersion(next);
  final targetNotes = notesPath ?? 'build/release-notes.md';
  final notesFile = File(targetNotes);
  notesFile.parent.createSync(recursive: true);
  notesFile.writeAsStringSync(notes);
  stdout.writeln('pubspec.yaml -> $next');
  stdout.writeln('Catatan rilis -> $targetNotes');

  final tagName = 'v${next.split('+').first}';
  if (commit) {
    final add = Process.runSync('git', ['add', 'pubspec.yaml']);
    if (add.exitCode != 0) {
      stderr.write(add.stderr);
      exit(add.exitCode);
    }
    final result = Process.runSync('git', [
      'commit',
      '-m',
      'chore(release): $tagName',
    ]);
    if (result.exitCode != 0) {
      stderr.write(result.stderr);
      exit(result.exitCode);
    }
    stdout.write(result.stdout);
  }
  if (tag) {
    final result = Process.runSync('git', [
      'tag',
      '-a',
      tagName,
      '-m',
      'Rilis $tagName',
    ]);
    if (result.exitCode != 0) {
      stderr.write(result.stderr);
      exit(result.exitCode);
    }
    stdout.writeln('Tag dibuat: $tagName');
  }
  if (push) {
    final result = Process.runSync('git', ['push', '--follow-tags']);
    if (result.exitCode != 0) {
      stderr.write(result.stderr);
      exit(result.exitCode);
    }
    stdout.write(result.stdout);
  }
}
