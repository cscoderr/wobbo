/// How a drawing behaves: its states, what moves in them, and what makes it go
/// from one to another. All of it is optional.
class Script {
  Script({this.start, List<Part>? parts, List<Track>? moves, List<StateRule>? states, List<Trigger>? triggers})
    : parts = parts ?? [],
      moves = moves ?? [],
      states = states ?? [],
      triggers = triggers ?? [];

  /// The state it begins in; calm when it does not say.
  String? start;
  final List<Part> parts;

  /// Lines with the same [Track.move] play together.
  final List<Track> moves;
  final List<StateRule> states;
  final List<Trigger> triggers;

  bool get isEmpty => start == null && parts.isEmpty && moves.isEmpty && states.isEmpty && triggers.isEmpty;

  Script copy() =>
      Script(start: start, parts: [for (final p in parts) p.copy()], moves: [for (final m in moves) m.copy()], states: [for (final s in states) s.copy()], triggers: [...triggers]);

  Part? part(String? name) => parts.where((p) => p.name == name).firstOrNull;

  /// What [state] means here: what the drawing says, filled in with what the
  /// word means everywhere.
  StateRule rule(String state) {
    final mine = states.where((s) => s.name == state).firstOrNull, usual = standardStates[state];
    if (mine == null) return usual ?? StateRule(state);
    if (usual == null) return mine;
    return StateRule(
      state,
      left: mine.left ?? usual.left,
      right: mine.right ?? usual.right,
      look: mine.look ?? usual.look,
      like: mine.like ?? usual.like,
      plays: mine.plays,
      then: mine.then,
      after: mine.after,
      act: mine.act,
    );
  }

  /// The moves that play in [state]: those it names, and those no state names.
  Set<String> playing(String state) {
    final named = {for (final s in states) ...s.plays}, mine = rule(state).plays;
    return {
      for (final m in moves)
        if (mine.contains(m.move) || !named.contains(m.move)) m.move,
    };
  }

  /// What answers [event] in [state], or null when nothing does. A line that
  /// names the state wins over one that does not.
  Trigger? answer(String event, String state) {
    Trigger? any;
    for (final t in triggers) {
      if (t.event != event) continue;
      if (t.from == state) return t;
      if (t.from == null) any ??= t;
    }
    return any;
  }

  /// Where [event] leads from [state], or null when it leads nowhere.
  String? next(String event, String state) => answer(event, state)?.to;
}

/// Something a whole drawing does once, on a tap or after a while.
enum Act { hop, spin, flip, shake, grow, squash }

/// States every drawing with eyes knows without being told.
const standardStates = {
  'asleep': StateRule._('asleep', left: 0, right: 0, like: 'calm'),
  'sleepy': StateRule._('sleepy', left: .45, right: .45, like: 'calm'),
  'wink': StateRule._('wink', left: 1, right: -1, like: 'happy'),
  'laugh': StateRule._('laugh', left: -1, right: -1, like: 'happy'),
  'surprised': StateRule._('surprised', left: 1.12, right: 1.12, like: 'calm'),
  'angry': StateRule._('angry', left: .7, right: .7, like: 'sad'),
};

/// A piece that moves as one, like an arm, and the point it turns round.
class Part {
  Part(this.name, this.x, this.y);
  String name;
  double x, y;
  Part copy() => Part(name, x, y);
}

/// What a [Track] changes.
enum Way { turn, x, y, size }

/// One line of a move: what happens to one part, over and over.
class Track {
  Track(this.move, this.seconds, this.part, this.way, this.values);
  String move, part;

  /// How long it takes from the first value to the last.
  double seconds;
  Way way;

  /// Evenly spread in time. Degrees for a turn, units for x and y, and per cent
  /// for size.
  List<double> values;

  double get rest => way == Way.size ? 100 : 0;
  Track copy() => Track(move, seconds, part, way, [...values]);

  /// The value [t] seconds in, easing in and out of every key.
  double at(double t) {
    final n = values.length - 1, u = (t / seconds) % 1 * n, i = u.floor().clamp(0, n - 1), f = u - i;
    return values[i] + (values[i + 1] - values[i]) * f * f * (3 - 2 * f);
  }
}

/// What one state looks like and where it leads.
class StateRule {
  StateRule(this.name, {this.left, this.right, this.look, this.like, List<String>? plays, this.then, this.after = 0, this.act}) : plays = plays ?? [];
  const StateRule._(this.name, {this.left, this.right, this.like}) : look = null, plays = const [], then = null, after = 0, act = null;
  final String name;

  /// How open each eye is: 1 open, 0 shut, -1 shut and smiling, or a little
  /// above 1 for wide open. Null leaves them open.
  final double? left, right;

  /// Where the eyes point when there is nothing to watch, each from -1 to 1.
  final ({double x, double y})? look;

  /// The state whose shapes to show when no shape is tagged with this one.
  final String? like;
  final List<String> plays;

  /// Goes to [then] by itself, [after] seconds from now.
  final String? then;
  final double after;

  /// What it does as it goes to [then]. When [then] is this very state, it
  /// stays, and does this again and again.
  final Act? act;

  StateRule copy() => change();
  StateRule change({double? left, double? right, String? like, List<String>? plays}) => StateRule(
    name,
    left: left ?? this.left,
    right: right ?? this.right,
    look: look,
    like: like ?? this.like,
    plays: [...plays ?? this.plays],
    then: then,
    after: after,
    act: act,
  );

  /// The same, but leading to [to] after [seconds], or nowhere, and doing [act]
  /// on the way.
  StateRule leading(String? to, double seconds, [Act? act]) =>
      StateRule(name, left: left, right: right, look: look, like: like, plays: [...plays], then: to, after: to == null ? 0 : seconds, act: to == null ? null : act);
}

/// "On this event, go to that state", or do something, or both.
class Trigger {
  const Trigger(this.event, this.to, {this.from, this.act});

  /// `tap`, or any word your app fires.
  final String event;

  /// Null stays where it is.
  final String? to;
  final Act? act;

  /// Only while in this state; null means always.
  final String? from;
}
