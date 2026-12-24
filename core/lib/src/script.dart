/// How a drawing behaves: its states, what moves in them, and what makes it go
/// from one to another. All of it is optional.
class Script {
  Script({this.start, List<Part>? parts, List<Track>? moves, List<StateRule>? states, List<Trigger>? triggers, List<Input>? inputs, List<Tie>? ties, List<When>? whens})
    : parts = parts ?? [],
      moves = moves ?? [],
      states = states ?? [],
      triggers = triggers ?? [],
      inputs = inputs ?? [],
      ties = ties ?? [],
      whens = whens ?? [];

  /// The state it begins in; calm when it does not say.
  String? start;
  final List<Part> parts;

  /// Lines with the same [Track.move] play together.
  final List<Track> moves;
  final List<StateRule> states;
  final List<Trigger> triggers;

  /// The numbers an app can set, the parts that follow them, and the states
  /// they call for.
  final List<Input> inputs;
  final List<Tie> ties;
  final List<When> whens;

  bool get isEmpty => start == null && parts.isEmpty && moves.isEmpty && states.isEmpty && triggers.isEmpty && inputs.isEmpty && ties.isEmpty && whens.isEmpty;

  Script copy() => Script(
    start: start,
    parts: [for (final p in parts) p.copy()],
    moves: [for (final m in moves) m.copy()],
    states: [for (final s in states) s.copy()],
    triggers: [...triggers],
    inputs: [...inputs],
    ties: [for (final t in ties) t.copy()],
    whens: [...whens],
  );

  Input? input(String? name) => inputs.where((i) => i.name == name).firstOrNull;

  /// The state that [values] call for: that of the first [When] that is true,
  /// or null when none is. An input that is not in [values] is where it begins.
  String? called(Map<String, double> values) {
    for (final w in whens) {
      final v = values[w.input] ?? input(w.input)?.start;
      if (v != null && w.holds(v)) return w.to;
    }
    return null;
  }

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

/// What a [Track] or a [Tie] changes. [wide] and [tall] stretch one way only.
enum Way {
  turn,
  x,
  y,
  size,
  wide,
  tall;

  /// Whether it is in per cent, and so rests at 100.
  bool get scales => index >= size.index;
  double get rest => scales ? 100 : 0;
}

/// One line of a move: what happens to one part, over and over.
class Track {
  Track(this.move, this.seconds, this.part, this.way, this.values);
  String move, part;

  /// How long it takes from the first value to the last.
  double seconds;
  Way way;

  /// Evenly spread in time. Degrees for a turn, units for x and y, and per cent
  /// for size, wide and tall.
  List<double> values;

  double get rest => way.rest;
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

/// A number that an app sets, like a battery's charge, and its range.
class Input {
  const Input(this.name, this.from, this.to, [double? start]) : start = start ?? from;
  final String name;

  /// The two ends. [from] may be the larger one.
  final double from, to;

  /// What it is until the app says otherwise.
  final double start;

  double clamp(double v) => from < to ? v.clamp(from, to) : v.clamp(to, from);

  /// How far along [v] is, from 0 to 1.
  double along(double v) => ((v - from) / (to - from)).clamp(0, 1);
}

/// "This part follows that input."
class Tie {
  Tie(this.input, this.part, this.way, this.values);
  String input, part;
  Way way;

  /// Evenly spread over the input's range, in the units of [Track.values].
  List<double> values;

  Tie copy() => Tie(input, part, way, [...values]);

  /// The value when the input is [along] its range, from 0 to 1.
  double at(double along) {
    final n = values.length - 1, u = along * n, i = u.floor().clamp(0, n - 1);
    return values[i] + (values[i + 1] - values[i]) * (u - i);
  }
}

/// "While the input is below 20, be sad." While one is true, its state stands in
/// for the one the drawing starts in.
class When {
  const When(this.input, this.sign, this.than, this.to);
  final String input;

  /// One of [signs].
  final String sign;
  final double than;
  final String to;
  static const signs = ['<', '<=', '>', '>=', '='];

  bool holds(double v) => switch (sign) {
    '<' => v < than,
    '<=' => v <= than,
    '>' => v > than,
    '>=' => v >= than,
    _ => v == than,
  };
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
