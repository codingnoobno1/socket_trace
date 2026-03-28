// Copyright 2024 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file or at https://developers.google.com/open-source/licenses/bsd.

import 'dart:io';
import 'dart:convert';
import 'package:socket_trace/socket_trace.dart';

void main(List<String> args) async {
  int port = 4000;
  bool interactive = args.contains('--interactive') || args.contains('-i');
  
  if (args.contains('--help') || args.contains('-h')) {
    print('Usage: dart run socket_trace [port] [--interactive]');
    print('Options:');
    print('  port              Port for debug server (default: 4000)');
    print('  -i, --interactive Start interactive echo client with live table view');
    return;
  }

  if (interactive) {
    await _runInteractiveMode();
    return;
  }

  if (args.isNotEmpty && !args[0].startsWith('-')) {
    final parsedPort = int.tryParse(args[0]);
    if (parsedPort != null) {
      port = parsedPort;
    }
  }

  print('🚀 Starting Socket Trace Debug Server...');
  final started = await EmbeddedDebugServer.start(port: port);
  
  if (started) {
    print('✅ Server is live at http://localhost:$port');
    print('CTRL+C to stop');
  } else {
    print('❌ Failed to start server on port $port');
    exit(1);
  }
}

Future<void> _runInteractiveMode() async {
  const echoUrl = 'wss://echo.websocket.org';
  print('🔍 Socket Trace - Interactive Mode');
  print('📡 Connecting to $echoUrl...');

  try {
    // We use the library's own connect method to get a ProfileableWebSocket
    final socket = await SocketTrace.connect(echoUrl);
    print('✅ Connected! Type messages to send. Type "exit" to quit.\n');

    socket.listen(
      (data) {
        print('\n📥 Received: $data');
        _printEventTable(socket.buffer);
        stdout.write('> ');
      },
      onDone: () => print('\n📡 Connection closed by server.'),
      onError: (e) => print('\n❌ Error: $e'),
    );

    stdout.write('> ');
    await for (final line in stdin.transform(utf8.decoder).transform(const LineSplitter())) {
      if (line.toLowerCase() == 'exit' || line.toLowerCase() == 'quit') {
        await socket.close();
        break;
      }

      if (line.isNotEmpty) {
        socket.add(line);
        print('📤 Sent: $line');
        _printEventTable(socket.buffer);
        stdout.write('> ');
      }
    }
  } catch (e) {
    print('❌ Failed to connect: $e');
  }
}

void _printEventTable(List<SocketEvent> events) {
  if (events.isEmpty) return;

  final last10 = events.length > 10 ? events.sublist(events.length - 10) : events;

  print('\n┌' + '─' * 62 + '┐');
  print('│ ' + 'LATEST 10 SOCKET EVENTS'.padRight(61) + '│');
  print('├' + '─' * 4 + '┬' + '─' * 12 + '┬' + '─' * 12 + '┬' + '─' * 10 + '┬' + '─' * 18 + '┤');
  print('│ #  │ Time       │ Direction  │ Type     │ Size (bytes)     │');
  print('├' + '─' * 4 + '┼' + '─' * 12 + '┼' + '─' * 12 + '┼' + '─' * 10 + '┼' + '─' * 18 + '┤');

  for (var i = 0; i < last10.length; i++) {
    final event = last10[i];
    final index = (events.length - last10.length + i + 1).toString().padRight(2);
    final time = '${event.time.hour.toString().padLeft(2, '0')}:${event.time.minute.toString().padLeft(2, '0')}:${event.time.second.toString().padLeft(2, '0')}';
    final direction = event.direction.toUpperCase().padRight(10);
    final type = event.type.padRight(8);
    final size = event.size.toString().padRight(16);

    print('│ $index │ $time   │ $direction │ $type │ $size │');
  }

  print('└' + '─' * 4 + '┴' + '─' * 12 + '┴' + '─' * 12 + '┴' + '─' * 10 + '┴' + '─' * 18 + '┘');
}
