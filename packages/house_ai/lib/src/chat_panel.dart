import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'chat_palette.dart';
import 'chat_store.dart';
import 'engine.dart';
import 'engine_icon.dart';
import 'runner.dart';

/// Where the panel gets its engines and runners; tests inject a fake.
abstract class ChatBackend {
  Future<List<ChatEngine>> engines();
  ChatRunner runner();
}

/// Side panel: talk to an agent about the workspace or one item.
class ChatPanel extends StatefulWidget {
  const ChatPanel({
    super.key,
    required this.backend,
    required this.store,
    required this.chatContext,
    required this.onClose,
    required this.palette,
    this.onGeneral,
    this.onRetryWith,
    this.title = 'HOUSE AI',
    this.emptyTitle = 'Ask a question',
    this.emptyHint = 'The agent reads your files. It changes nothing unless you ask.',
  });

  final ChatBackend backend;
  final ChatStore store;
  final ChatContext chatContext;
  final VoidCallback onClose;
  final ChatPalette palette;

  /// Header title, and the empty-state texts.
  final String title, emptyTitle, emptyHint;

  /// Called with the Sonnet engine and the reply when "Retry with Sonnet" is
  /// tapped. Null (the default) hides the engine chip and that button.
  final void Function(ChatEngine engine, ChatMsg reply)? onRetryWith;

  /// Switch from a card thread to the general one; null hides the button.
  final VoidCallback? onGeneral;

  @override
  State<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends State<ChatPanel> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  List<ChatEngine>? _engines;
  String? _enginesError;
  String _engineId = ChatEngine.defaultId;
  ChatRunner? _runner;
  StreamSubscription<ChatEvent>? _sub;
  bool _streaming = false;
  String? _lastAsk;

  ChatThread get _thread => widget.store.thread(widget.chatContext.key);
  ChatEngine? get _engine =>
      _engines?.where((e) => e.id == _engineId).firstOrNull;

  @override
  void initState() {
    super.initState();
    _engineId = widget.store.lastEngine ?? ChatEngine.defaultId;
    widget.backend.engines().then(
      (es) {
        if (!mounted) return;
        setState(() {
          _engines = es;
          if (!es.any((e) => e.id == _engineId)) {
            // A stale pick (e.g. the removed claude-opus) falls back to the default.
            _engineId = es.any((e) => e.id == ChatEngine.defaultId)
                ? ChatEngine.defaultId
                : (es.isEmpty ? _engineId : es.first.id);
          }
        });
      },
      onError: (Object e) {
        if (mounted) setState(() => _enginesError = '$e');
      },
    );
  }

  @override
  void dispose() {
    // A run still going when the panel closes must not outlive it.
    if (_streaming) _runner?.stop();
    _sub?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _persist() => widget.store.save().catchError((_) {});

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_scroll.hasClients) {
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
    }
  });

  void _send() {
    final text = _input.text.trim();
    final e = _engine;
    if (text.isEmpty || _streaming || e == null || !e.available) return;
    _input.clear();
    setState(() => _thread.messages.add(ChatMsg(MsgRole.owner, text)));
    _run(e, text);
  }

  void _retry() {
    final e = _engine;
    final ask = _lastAsk;
    if (ask == null || e == null || !e.available || _streaming) return;
    setState(() {
      if (_thread.messages.lastOrNull?.role == MsgRole.error) {
        _thread.messages.removeLast();
      }
    });
    _run(e, ask);
  }

  void _run(ChatEngine e, String text) {
    _lastAsk = text;
    final t = _thread;
    final session = t.sessionFor(e.id);
    final brief = widget.chatContext.brief;
    final sent = session == null && brief != null ? '$brief\n\n$text' : text;
    final runner = _runner = widget.backend.runner();
    ChatMsg? reply;
    setState(() => _streaming = true);
    widget.store.lastEngine = e.id;
    _sub = runner.send(e, sent, sessionId: session).listen(
      (ev) {
        if (!mounted) return;
        setState(() {
          switch (ev) {
            case TextEvent(:final text):
              if (reply == null) {
                reply = ChatMsg(MsgRole.agent, text, engineId: e.id);
                t.messages.add(reply!);
              } else {
                reply!.text += text;
              }
            case ToolEvent(:final tool, :final summary):
              t.messages.add(ChatMsg(MsgRole.tool, summary, tool: tool));
              reply = null;
            case SessionEvent(:final id):
              t
                ..sessionId = id
                ..sessionEngine = e.id;
            case ErrorEvent(:final message, :final exitCode):
              t.messages.add(
                ChatMsg(MsgRole.error, message, exitCode: exitCode),
              );
            case DoneEvent(:final stopped):
              if (stopped) {
                t.messages.add(
                  ChatMsg(MsgRole.tool, 'stopped by you', tool: 'stop'),
                );
              }
              _streaming = false;
          }
        });
        _toBottom();
      },
      onDone: () {
        if (mounted) setState(() => _streaming = false);
        _persist();
      },
      onError: (Object err) {
        if (!mounted) return;
        setState(() {
          t.messages.add(ChatMsg(MsgRole.error, '$err'));
          _streaming = false;
        });
        _persist();
      },
    );
    _toBottom();
  }

  void _stop() => _runner?.stop();

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return Material(
      color: p.panel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(p),
          Divider(height: 1, color: p.line),
          Expanded(child: _body(p)),
          Divider(height: 1, color: p.line),
          _composer(p),
        ],
      ),
    );
  }

  Widget _header(ChatPalette p) {
    final t = Theme.of(context).textTheme;
    final card = widget.chatContext.key != ChatContext.general.key;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 4, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.forum_outlined, color: p.ink, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.title,
                  style: t.titleSmall?.copyWith(color: p.ink),
                ),
              ),
              IconButton(
                tooltip: 'Close chat',
                onPressed: widget.onClose,
                icon: Icon(Icons.close, color: p.ink2),
              ),
            ],
          ),
          Row(
            children: [
              Icon(
                card ? Icons.sticky_note_2_outlined : Icons.dashboard_outlined,
                size: 16,
                color: p.ink2,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  widget.chatContext.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodySmall?.copyWith(color: p.ink2),
                ),
              ),
              if (card && widget.onGeneral != null)
                TextButton(
                  onPressed: widget.onGeneral,
                  child: const Text('General thread'),
                ),
            ],
          ),
          const SizedBox(height: 6),
          _picker(p),
        ],
      ),
    );
  }

  Widget _picker(ChatPalette p) {
    final es = _engines;
    if (_enginesError != null) {
      return Text(
        'Could not list engines: $_enginesError',
        style: TextStyle(color: p.redInk),
      );
    }
    if (es == null) {
      return Row(
        children: [
          const SizedBox.square(
            dimension: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 8),
          Text('Finding engines…', style: TextStyle(color: p.ink2)),
        ],
      );
    }
    return DropdownButton<String>(
      key: const Key('engine-picker'),
      value: es.any((e) => e.id == _engineId) ? _engineId : null,
      isExpanded: true,
      isDense: true,
      underline: const SizedBox.shrink(),
      dropdownColor: p.panel,
      onChanged: _streaming
          ? null
          : (id) {
              if (id == null) return;
              setState(() => _engineId = id);
              widget.store.lastEngine = id;
              _persist();
            },
      items: [
        for (final e in es)
          DropdownMenuItem(
            value: e.id,
            enabled: e.available,
            child: Row(
              children: [
                EngineIcon(e, size: 20),
                const SizedBox(width: 10),
                Text(e.label, style: TextStyle(color: p.ink)),
                if (!e.available) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      e.reason ?? 'unavailable',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.ink2, fontSize: 12),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _body(ChatPalette p) {
    final ms = _thread.messages;
    final e = _engine;
    return Column(
      children: [
        if (e != null && !e.available)
          Container(
            key: const Key('engine-unavailable'),
            width: double.infinity,
            color: p.amberBg,
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Icon(Icons.block, color: p.amberInk, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${e.label} is unavailable: ${e.reason ?? 'unknown'}. '
                    'Pick another engine.',
                    style: TextStyle(color: p.amberInk),
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: ms.isEmpty
              ? _empty(p)
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.all(12),
                  itemCount: ms.length + (_streaming ? 1 : 0),
                  itemBuilder: (_, i) =>
                      i == ms.length ? _typing(p) : _msg(p, ms[i], i),
                ),
        ),
      ],
    );
  }

  Widget _empty(ChatPalette p) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.chat_bubble_outline, size: 40, color: p.ink2),
          const SizedBox(height: 10),
          Text(
            widget.emptyTitle,
            textAlign: TextAlign.center,
            style: TextStyle(color: p.ink, fontSize: 15),
          ),
          const SizedBox(height: 4),
          Text(
            widget.emptyHint,
            textAlign: TextAlign.center,
            style: TextStyle(color: p.ink2, fontSize: 12),
          ),
        ],
      ),
    ),
  );

  Widget _typing(ChatPalette p) => Padding(
    key: const Key('chat-streaming'),
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        const SizedBox.square(
          dimension: 14,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: 8),
        Text(
          '${_engine?.label ?? 'Agent'} is working…',
          style: TextStyle(color: p.ink2, fontSize: 12),
        ),
      ],
    ),
  );

  static const _toolIcons = {
    'read': Icons.description_outlined,
    'bash': Icons.terminal,
    'search': Icons.search,
    'stop': Icons.stop_circle_outlined,
  };

  Widget _msg(ChatPalette p, ChatMsg m, int i) {
    switch (m.role) {
      case MsgRole.owner:
        return Align(
          alignment: Alignment.centerRight,
          child: Container(
            margin: const EdgeInsets.only(left: 40, top: 6, bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: p.accent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: SelectableText(m.text, style: TextStyle(color: p.accentInk)),
          ),
        );
      case MsgRole.agent:
        final eng = _engines?.where((e) => e.id == m.engineId).firstOrNull;
        final hook = widget.onRetryWith;
        final sonnet = _engines
            ?.where((e) => e.id == ChatEngine.defaultId && e.available)
            .firstOrNull;
        final bubble = Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: p.panel2,
            border: Border.all(color: p.line),
            borderRadius: BorderRadius.circular(12),
          ),
          child: SelectableText(m.text, style: TextStyle(color: p.ink)),
        );
        if (hook != null) {
          return Padding(
            padding: const EdgeInsets.only(right: 24, top: 6, bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eng != null) EngineChip(eng, palette: p),
                const SizedBox(height: 4),
                bubble,
                if (eng != null && eng.id != ChatEngine.defaultId && sonnet != null)
                  TextButton.icon(
                    key: const Key('retry-with-sonnet'),
                    onPressed: _streaming ? null : () => hook(sonnet, m),
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Retry with Sonnet'),
                  ),
              ],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(right: 24, top: 6, bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eng != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4, right: 8),
                  child: EngineIcon(eng, size: 18),
                ),
              Flexible(child: bubble),
            ],
          ),
        );
      case MsgRole.tool:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              Icon(
                _toolIcons[m.tool] ?? Icons.build_outlined,
                size: 14,
                color: p.ink2,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  m.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.ink2,
                    fontSize: 12,
                    fontFamily: 'Menlo',
                  ),
                ),
              ),
            ],
          ),
        );
      case MsgRole.error:
        final last = i == _thread.messages.length - 1;
        return Container(
          key: const Key('chat-error'),
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: p.redBg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.error_outline, color: p.redInk, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      m.exitCode == null
                          ? 'The run failed'
                          : 'The run failed (exit ${m.exitCode})',
                      style: TextStyle(
                        color: p.redInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (last && !_streaming && _lastAsk != null)
                    TextButton.icon(
                      onPressed: _retry,
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text('Retry'),
                      style: TextButton.styleFrom(foregroundColor: p.redInk),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              SelectableText(
                m.text,
                style: TextStyle(
                  color: p.redInk,
                  fontSize: 12,
                  fontFamily: 'Menlo',
                ),
              ),
            ],
          ),
        );
    }
  }

  Widget _composer(ChatPalette p) {
    final e = _engine;
    final canSend = e != null && e.available && !_streaming;
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.enter): _send,
              },
              child: TextField(
                key: const Key('chat-input'),
                controller: _input,
                minLines: 1,
                maxLines: 5,
                enabled: e?.available ?? false,
                style: TextStyle(color: p.ink),
                decoration: InputDecoration(
                  hintText: e == null
                      ? 'Pick an engine'
                      : 'Message ${e.label} (Enter sends)',
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _streaming
              ? FilledButton.icon(
                  key: const Key('chat-stop'),
                  onPressed: _stop,
                  style: FilledButton.styleFrom(
                    backgroundColor: p.red,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.stop),
                  label: const Text('Stop'),
                )
              : IconButton.filled(
                  key: const Key('chat-send'),
                  tooltip: 'Send',
                  onPressed: canSend ? _send : null,
                  icon: const Icon(Icons.send),
                ),
        ],
      ),
    );
  }
}

/// The engine that wrote a reply: its icon and short name; the tooltip carries
/// the full label (and the routing reason when one is given).
class EngineChip extends StatelessWidget {
  const EngineChip(this.engine, {super.key, required this.palette, this.why});
  final ChatEngine engine;
  final ChatPalette palette;
  final String? why;

  /// `Haiku` for `claude-haiku`, `hunter` for `opencode-hunter`.
  String get shortLabel => engine.kind == EngineKind.claude
      ? '${engine.name[0].toUpperCase()}${engine.name.substring(1)}'
      : engine.name;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: why ?? engine.label,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        EngineIcon(engine, size: 16),
        const SizedBox(width: 6),
        Text(shortLabel, style: TextStyle(color: palette.ink2, fontSize: 12)),
      ],
    ),
  );
}
