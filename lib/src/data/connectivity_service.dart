import 'package:connectivity_plus/connectivity_plus.dart';

/// Thin seam over connectivity detection so the sync engine can be tested
/// with a scripted fake instead of platform channels.
abstract class ConnectivityService {
  /// Emits whenever the device gains or loses a network interface.
  /// Deduplicated: listeners only hear actual transitions.
  Stream<bool> get onlineChanges;

  Future<bool> get isOnline;
}

class PluginConnectivityService implements ConnectivityService {
  PluginConnectivityService([Connectivity? plugin])
      : _plugin = plugin ?? Connectivity();

  final Connectivity _plugin;

  @override
  Stream<bool> get onlineChanges =>
      _plugin.onConnectivityChanged.map(_hasNetwork).distinct();

  @override
  Future<bool> get isOnline async => _hasNetwork(await _plugin.checkConnectivity());

  // connectivity_plus reports which interfaces are up, not whether the
  // internet is actually reachable. That's fine here: a false positive just
  // means one failed upload attempt, which the retry loop absorbs anyway.
  static bool _hasNetwork(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);
}
