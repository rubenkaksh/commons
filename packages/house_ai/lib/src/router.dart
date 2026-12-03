import 'engine.dart';

/// Words that mean the prompt changes something or needs judgement: Sonnet.
const mutatingWords = {
  'add', 'approve', 'set', 'change', 'status', 'write', 'edit', 'create',
  'delete', 'run', 'build', 'fix', 'implement', 'plan', 'design', 'decide',
  'compare', 'why', 'should', 'review',
};

/// Words that mean a plain lookup: a cheap engine is enough.
const exploreWords = {'find', 'list', 'where', 'show'};

/// Prompts longer than this go to Sonnet.
const maxCheapPromptLength = 280;

class RouteDecision {
  const RouteDecision(this.engine, this.rule, this.why);

  /// The chosen engine, always one of `available`; null only for
  /// `fallback-none` (the UI shows "no engine available").
  final ChatEngine? engine;

  /// `explore-verb`, `default`, `fallback-haiku`, `fallback-none` or `forced`.
  final String rule;

  /// Shown in the chip tooltip, e.g. `explore verb "list" -> hunter`.
  final String why;
}

/// First-match-wins routing of a prompt to an engine. No Flutter, no IO.
class HouseRouter {
  const HouseRouter();

  static const _sonnetId = 'claude-sonnet';
  static const _haikuId = 'claude-haiku';
  static const _hunterId = 'opencode-hunter';

  static String? _firstWord(String lower, Set<String> words) {
    for (final w in words) {
      if (RegExp('\\b$w\\b').hasMatch(lower)) return w;
    }
    return null;
  }

  /// `available` = the registry's discover() result; disabled engines are
  /// ignored. Returns null for an empty prompt (the UI keeps Send disabled).
  RouteDecision? route(String prompt, List<ChatEngine> available) {
    final text = prompt.trim();
    if (text.isEmpty) return null;
    ChatEngine? pick(String id) =>
        available.where((e) => e.id == id && e.available).firstOrNull;
    final sonnet = pick(_sonnetId);
    final haiku = pick(_haikuId);

    RouteDecision sonnetOrFallback(String why) {
      if (sonnet != null) return RouteDecision(sonnet, 'default', why);
      if (haiku != null) {
        return RouteDecision(haiku, 'fallback-haiku', 'Sonnet unavailable -> Haiku');
      }
      return const RouteDecision(null, 'fallback-none', 'no engine available');
    }

    final lower = text.toLowerCase();
    final mutating = _firstWord(lower, mutatingWords);
    if (mutating != null) {
      return sonnetOrFallback('"$mutating" needs judgement -> Sonnet');
    }
    if (text.length > maxCheapPromptLength || text.contains('\n')) {
      return sonnetOrFallback('long prompt -> Sonnet');
    }
    final verb = _firstWord(lower, exploreWords);
    if (verb != null) {
      final hunter = pick(_hunterId);
      if (hunter != null) {
        return RouteDecision(hunter, 'explore-verb', 'explore verb "$verb" -> hunter');
      }
      if (haiku != null) {
        return RouteDecision(
          haiku,
          'fallback-haiku',
          'explore verb "$verb", hunter unavailable -> Haiku',
        );
      }
    }
    return sonnetOrFallback('default -> Sonnet');
  }

  /// Retry/ask paths bypass the rules and are always explicit.
  RouteDecision forced(ChatEngine engine) =>
      RouteDecision(engine, 'forced', 'you chose ${engine.label}');
}
