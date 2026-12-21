import 'dart:io';

class PathUtils {
  static String? _cachedProjectRoot;

  static String get projectRoot {
    if (_cachedProjectRoot != null) {
      return _cachedProjectRoot!;
    }

    final envPath = Platform.environment['SENTIENT_AI_ROOT'] ??
        Platform.environment['COTHINK_ROOT'];
    if (envPath != null && Directory(envPath).existsSync()) {
      _cachedProjectRoot = envPath;
      return envPath;
    }

    Directory dir = Directory.current;
    for (int i = 0; i < 5; i++) {
      if (_isProjectRoot(dir)) {
        _cachedProjectRoot = dir.path;
        return dir.path;
      }
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }

    _cachedProjectRoot = Directory.current.path;
    return _cachedProjectRoot!;
  }

  static bool _isProjectRoot(Directory dir) {
    return File('${dir.path}/Cargo.toml').existsSync() &&
        File('${dir.path}/pubspec.yaml').existsSync();
  }

  static String scriptPath(String scriptName) =>
      '$projectRoot/cothink-system/$scriptName';
}
