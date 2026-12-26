// Measures what frames cost in a running profile build.
//
//   flutter build apk --profile --target-platform android-x64
//   adb install -r build/app/outputs/flutter-apk/app-profile.apk
//   adb shell am start -n com.lekhanpro.cyclecare/.MainActivity
//   dart run tool/dev/frame_timeline.dart [--device emulator-5580] [step ...]
//
// Steps: home, scroll, tabs, care, idle, first-calendar (and -log, -insights,
// -care-tab), or cmd:"<adb shell command>". Default: home, tabs and care.
// Add --spans to list every span in the trace.
// The VM service address is read from logcat and forwarded for you.
//
// Render passes and saveLayers per frame depend only on what the app draws, so
// compare those between builds. Milliseconds also depend on the machine: put a
// plain list through the same session before reading anything into them.
//
// The app must be on Home with the tab bar visible. Taps assume a 1080 x 2400
// screen.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

const _tabs = [142, 345, 957, 540, 740];
const _tabY = 2190;

const _scroll =
    'for i in 1 2 3; do input swipe 540 1700 540 500 250; '
    'input swipe 540 500 540 1700 250; done; sleep 0.4';

final Map<String, String> _steps = {
  'home': 'input tap ${_tabs[0]} $_tabY; sleep 1; $_scroll',
  'scroll': _scroll,
  'tabs': [
    for (final x in [_tabs[1], _tabs[3], _tabs[4], _tabs[0]])
      'input tap $x $_tabY; sleep 0.8',
  ].join('; '),
  // The first visit to each tab, so start the app afresh before this one.
  for (final (i, name) in [
    'today',
    'calendar',
    'log',
    'insights',
    'care-tab',
  ].indexed)
    'first-$name': 'input tap ${_tabs[i]} $_tabY; sleep 1.2',
  'care': 'input tap ${_tabs[4]} $_tabY; sleep 2; echo; sleep 4',
  'idle': 'sleep 4',
};

late final String _device;

Future<String> _adb(List<String> args) async {
  final result = await Process.run('adb', ['-s', _device, ...args]);
  return '${result.stdout}';
}

class _Vm {
  _Vm(this._socket) {
    _socket.listen((message) {
      final json = jsonDecode(message as String) as Map<String, dynamic>;
      _waiting.remove(json['id'])?.complete(json);
    });
  }

  final WebSocket _socket;
  final Map<String, Completer<Map<String, dynamic>>> _waiting = {};
  int _next = 0;

  Future<Map<String, dynamic>> call(
    String method, [
    Map<String, Object?> params = const {},
  ]) async {
    final id = '${++_next}';
    final answer = _waiting[id] = Completer();
    _socket.add(
      jsonEncode({
        'jsonrpc': '2.0',
        'id': id,
        'method': method,
        'params': params,
      }),
    );
    final json = await answer.future;
    if (json['error'] case final error?) throw StateError('$method: $error');
    return json['result'] as Map<String, dynamic>;
  }
}

/// Finds the newest VM service in logcat, forwards its port and connects.
Future<_Vm> _connect() async {
  final log = await _adb(['logcat', '-d', '-s', 'flutter:I']);
  final match = RegExp(r'http://127\.0\.0\.1:(\d+)(/\S*)').allMatches(log);
  if (match.isEmpty) {
    stderr.writeln('No VM service in logcat. Is a profile build running?');
    exit(1);
  }
  final port = match.last.group(1)!;
  await _adb(['forward', 'tcp:$port', 'tcp:$port']);
  final path = match.last.group(2)!.replaceAll(RegExp(r'/*$'), '');
  return _Vm(await WebSocket.connect('ws://127.0.0.1:$port$path/ws'));
}

/// Every span in the trace as name to durations in milliseconds.
Map<String, List<double>> _spans(List<Map<String, dynamic>> events) {
  final open = <String, List<int>>{};
  final spans = <String, List<double>>{};
  for (final event in events) {
    final name = '${event['name']}';
    final key = '$name/${event['tid']}/${event['id'] ?? ''}';
    switch (event['ph']) {
      case 'X':
        (spans[name] ??= []).add((event['dur'] as num) / 1000);
      case 'B' || 'b':
        (open[key] ??= []).add(event['ts'] as int);
      case 'E' || 'e' when open[key]?.isNotEmpty ?? false:
        (spans[name] ??= []).add(
          ((event['ts'] as int) - open[key]!.removeLast()) / 1000,
        );
    }
  }
  return spans;
}

double _at(List<double> values, double share) {
  final sorted = [...values]..sort();
  return sorted[(sorted.length * share).floor().clamp(0, sorted.length - 1)];
}

Future<void> _measure(_Vm vm, String name, String command, bool all) async {
  // Settle first, so the step before is not counted.
  final parts = command.split('; echo; ');
  if (parts.length > 1) await _adb(['shell', parts.first]);
  await vm.call('clearVMTimeline');
  await _adb(['shell', parts.last]);
  final trace = await vm.call('getVMTimeline');
  final events = (trace['traceEvents'] as List).cast<Map<String, dynamic>>();
  final spans = _spans(events);
  final raster = spans['GPURasterizer::Draw'] ?? const [];
  if (raster.isEmpty) {
    stdout.writeln('${name.padRight(10)} no frames');
    return;
  }
  int count(bool Function(String) test) => spans.entries
      .where((e) => test(e.key))
      .fold(0, (sum, e) => sum + e.value.length);
  final passes = count((n) => n.startsWith('RenderPass'));
  final layers = count((n) => n.contains('saveLayer'));
  // Everything Dart does for one frame: build, layout, paint and semantics.
  final dart = spans['Animator::BeginFrame'] ?? const [0.0];
  String ms(double value) => value.toStringAsFixed(1);
  stdout.writeln(
    '${name.padRight(10)} frames ${'${raster.length}'.padLeft(3)}'
    '   passes/frame ${(passes / raster.length).toStringAsFixed(1)}'
    '   saveLayers/frame ${(layers / raster.length).toStringAsFixed(1)}'
    '   raster ${ms(_at(raster, .5))} p90 ${ms(_at(raster, .9))}'
    '   dart p95 ${ms(_at(dart, .95))} worst ${ms(_at(dart, 1))}',
  );
  if (!all) return;
  final rows = spans.entries.toList()
    ..sort(
      (a, b) => b.value
          .fold<double>(0, (x, y) => x + y)
          .compareTo(a.value.fold<double>(0, (x, y) => x + y)),
    );
  for (final row in rows.take(40)) {
    stdout.writeln(
      '  ${row.key.padRight(46)} n ${'${row.value.length}'.padLeft(5)}'
      '  median ${ms(_at(row.value, .5))}  p95 ${ms(_at(row.value, .95))}',
    );
  }
}

Future<void> main(List<String> args) async {
  final names = <String>[];
  var device = 'emulator-5580';
  var all = false;
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--device') {
      device = args[++i];
    } else if (args[i] == '--spans') {
      all = true;
    } else {
      names.add(args[i]);
    }
  }
  _device = device;
  final vm = await _connect();
  await vm.call('setVMTimelineFlags', {
    'recordedStreams': ['Dart', 'Embedder'],
  });
  for (final name in names.isEmpty ? ['home', 'tabs', 'care'] : names) {
    final command = name.startsWith('cmd:') ? name.substring(4) : _steps[name];
    if (command == null) {
      stderr.writeln('Unknown step: $name');
      exit(64);
    }
    await _measure(vm, name.split(':').first, command, all);
  }
  exit(0);
}
