/// No transfer API. This model reports only the result of reading a user-selected file.
final class HeldUfwImport {
  final String state;
  final int? bytes;
  final String? sha256;
  const HeldUfwImport(this.state, {this.bytes, this.sha256});
  static const int maxBytes = 16 * 1024 * 1024;
  factory HeldUfwImport.decode(Object? raw) {
    if (raw is! Map) return const HeldUfwImport('invalid');
    final state = raw['state'];
    if (state == 'cancelled' || state == 'timeout' || state == 'invalid') {
      return HeldUfwImport(state as String);
    }
    final n = raw['bytes'];
    final digest = raw['sha256'];
    if (state != 'held' || n is! int || n <= 0 || n > maxBytes ||
        digest is! String || !RegExp(r'^[0-9a-f]{64}$').hasMatch(digest)) {
      return const HeldUfwImport('invalid');
    }
    return HeldUfwImport('held', bytes: n, sha256: digest);
  }
  // An import never authorizes or invokes a transfer, even if caller adds flags.
  bool get permitsTransfer => false;
}

/// Offline vocabulary only, for future producer-authorized native callback audit.
/// Never wire to an OTA start or mark a void method return as success.
enum HeldNativeOtaState { uploading, completedUnverified, failed, unknown }
HeldNativeOtaState nativeOtaState(int raw) => switch (raw) {
  0 => HeldNativeOtaState.uploading,
  1 => HeldNativeOtaState.completedUnverified,
  2 => HeldNativeOtaState.failed,
  _ => HeldNativeOtaState.unknown,
};

/// Generation gate shared by picker UI and tests; no stale completion after cancel.
final class HeldImportGate {
  int _epoch = 0;
  bool _busy = false;
  int? _activeTicket;
  int? get activeTicket => _activeTicket;
  bool get busy => _busy;
  int? begin() {
    if (_busy) return null;
    _busy = true;
    _activeTicket = ++_epoch;
    return _activeTicket;
  }
  bool accepts(int token) => _busy && token == _epoch;
  bool finish(int token) {
    if (!accepts(token)) return false;
    _busy = false;
    _activeTicket = null;
    return true;
  }
  // Invalidate prior callback now, keep busy until native cancel acknowledged/timeout.
  int? cancelPending() => _busy ? ++_epoch : null;
  void invalidate() { ++_epoch; _busy = false; _activeTicket = null; }
}
