import 'dart:async';
import 'dart:js_interop';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scoreboard_core/scoreboard_core.dart';
import 'package:web/web.dart' as web;

import '../display/display_output.dart';
import '../scoreboard/scoreboard_view.dart';

const _displayParameter = 'scoreboardDisplay';
const _channelPrefix = 'scoreboard-display-';
const _ready = 'ready';
const _closed = 'closed';
const _statePrefix = 'state:';

bool startDisplayIfRequested() {
  final id = Uri.base.queryParameters[_displayParameter];
  if (id == null || id.isEmpty) return false;
  runApp(WebDisplayApp(id: id));
  return true;
}

DisplayOutput createDisplayOutput() => WebDisplayOutput();

class WebDisplayOutput implements DisplayOutput {
  WebDisplayOutput()
    : _id = List.generate(
        16,
        (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join() {
    _channel = web.BroadcastChannel('$_channelPrefix$_id');
    _channel.onmessage = ((web.MessageEvent event) {
      if (event.data?.dartify() == _ready && _latest != null) {
        _channel.postMessage('$_statePrefix$_latest'.toJS);
      }
    }).toJS;
    _pageHide = ((web.Event _) => _closeDisplay()).toJS;
    web.window.addEventListener('pagehide', _pageHide);
  }

  final String _id;
  late final web.BroadcastChannel _channel;
  late final JSFunction _pageHide;
  web.Window? _display;
  String? _latest;

  @visibleForTesting
  String get sessionId => _id;

  @override
  bool get isAvailable => true;

  // Synchronous so window.open remains in the click's user activation.
  @override
  int monitorCount() => 1;

  @override
  Future<void> open({int? monitor}) {
    final url = Uri.base.replace(
      queryParameters: {...Uri.base.queryParameters, _displayParameter: _id},
      fragment: '',
    );
    final opened = web.window.open(url.toString(), '_blank');
    if (opened == null) throw const DisplayOpenException();
    _display?.close();
    _display = opened;
    return Future.value();
  }

  @override
  void show(DisplayMessage message) {
    _latest = message.encode();
    _channel.postMessage('$_statePrefix$_latest'.toJS);
  }

  void _closeDisplay() {
    _channel.postMessage(_closed.toJS);
    _display?.close();
    _display = null;
  }

  @override
  Future<void> dispose() async {
    web.window.removeEventListener('pagehide', _pageHide);
    _closeDisplay();
    _channel.close();
  }
}

class WebDisplayApp extends StatefulWidget {
  const WebDisplayApp({super.key, required this.id});

  final String id;

  @override
  State<WebDisplayApp> createState() => _WebDisplayAppState();
}

class _WebDisplayAppState extends State<WebDisplayApp> {
  late final web.BroadcastChannel _channel;
  DisplayMessage? _message;

  @override
  void initState() {
    super.initState();
    _channel = web.BroadcastChannel('$_channelPrefix${widget.id}');
    _channel.onmessage = ((web.MessageEvent event) {
      final data = event.data?.dartify();
      if (data == _closed) {
        web.window.close();
        if (mounted) setState(() => _message = null);
      } else if (data is String && data.startsWith(_statePrefix)) {
        setState(
          () => _message = DisplayMessage.decode(
            data.substring(_statePrefix.length),
          ),
        );
      }
    }).toJS;
    _channel.postMessage(_ready.toJS);
  }

  @override
  void dispose() {
    _channel.close();
    super.dispose();
  }

  Future<void> _toggleFullScreen() async {
    if (web.document.fullscreenElement == null) {
      await web.document.documentElement!.requestFullscreen().toDart;
    } else {
      await web.document.exitFullscreen().toDart;
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData.dark(),
    home: Scaffold(
      backgroundColor: Colors.black,
      body: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () {
            if (web.document.fullscreenElement != null) {
              web.document.exitFullscreen();
            }
          },
        },
        child: Focus(
          autofocus: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onDoubleTap: _toggleFullScreen,
            child: _message == null
                ? const SizedBox.expand()
                : ScoreboardView(
                    layout: _message!.layout,
                    values: _message!.values,
                  ),
          ),
        ),
      ),
    ),
  );
}
