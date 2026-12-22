/// What the pipeline baked into this build, so a tester can see exactly which one they have.
class BuildInfo {
  const BuildInfo({required this.number, required this.commit});

  /// Set with --dart-define in fastlane/Fastfile.
  static const current = BuildInfo(
    number: int.fromEnvironment('BUILD_NUMBER'),
    commit: String.fromEnvironment('GIT_SHA'),
  );

  /// Seconds since 1970. Zero for a local run.
  final int number;
  final String commit;

  bool get isLocal => number == 0;

  /// The build number is a timestamp, so it also says when the build was made.
  DateTime get builtAt =>
      DateTime.fromMillisecondsSinceEpoch(number * 1000, isUtc: true);

  String get shortCommit => commit.length > 7 ? commit.substring(0, 7) : commit;
}
