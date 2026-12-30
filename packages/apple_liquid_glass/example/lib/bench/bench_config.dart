import 'dart:io';

/// What the Mac asks of a bench on a phone: the `key=value` pairs, split by
/// `;`, of the Android properties debug.bench.cfg, cfg2 and cfg3, which hold 91
/// characters each. Empty anywhere else.
final Map<String, String> benchConfig = _read();

Map<String, String> _read() {
  if (!Platform.isAndroid) return const {};
  return {
    for (final name in const ['cfg', 'cfg2', 'cfg3'])
      for (final pair
          in (Process.runSync('getprop', ['debug.bench.$name']).stdout
                  as String)
              .trim()
              .split(';'))
        if (pair.indexOf('=') case final at when at > 0)
          pair.substring(0, at): pair.substring(at + 1),
  };
}
