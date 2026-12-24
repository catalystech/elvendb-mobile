// How the next question is to be answered: the three switches by the
// composer. The rules are the desktop's. Reasoning and Deep dive exclude
// each other and are remembered on the phone under the desktop's keys;
// Genius goes with either, costs several times more, and is never
// remembered: it is off every time the page opens.
import 'package:shared_preferences/shared_preferences.dart';

enum ChatMode { reasoning, deepDive, genius }

class ChatModes {
  const ChatModes({
    this.reasoning = false,
    this.deepDive = false,
    this.genius = false,
  });

  final bool reasoning;
  final bool deepDive;
  final bool genius;

  /// The everyday answer: every switch off.
  static const plain = ChatModes();

  static const reasoningKey = 'isReasoning';
  static const deepDiveKey = 'isDeepDive';

  bool get any => reasoning || deepDive || genius;

  bool has(ChatMode m) => switch (m) {
    ChatMode.reasoning => reasoning,
    ChatMode.deepDive => deepDive,
    ChatMode.genius => genius,
  };

  /// The switches after [m] is pressed.
  ChatModes flip(ChatMode m) => switch (m) {
    ChatMode.reasoning => ChatModes(reasoning: !reasoning, genius: genius),
    ChatMode.deepDive => ChatModes(deepDive: !deepDive, genius: genius),
    ChatMode.genius => ChatModes(
      reasoning: reasoning,
      deepDive: deepDive,
      genius: !genius,
    ),
  };

  /// What the question's request says about them. `mode` is left out
  /// altogether unless Genius is on.
  Map<String, dynamic> get wire => {
    'reasoning': reasoning,
    'deepdive': deepDive,
    if (genius) 'mode': 'genius',
  };

  /// What was remembered on this phone. Genius never is. [prefs] is
  /// null in the demo, which remembers nothing.
  static ChatModes remembered(SharedPreferences? prefs) {
    final deep = prefs?.getBool(deepDiveKey) ?? false;
    return ChatModes(
      // Both set is not a state the switches can reach.
      reasoning: !deep && (prefs?.getBool(reasoningKey) ?? false),
      deepDive: deep,
    );
  }

  Future<void> remember(SharedPreferences? prefs) async {
    if (prefs == null) return;
    await prefs.setBool(reasoningKey, reasoning);
    await prefs.setBool(deepDiveKey, deepDive);
  }

  /// Kept with a question, so asking it again asks it the same way.
  Map<String, dynamic> toJson() => {
    if (reasoning) 'reasoning': true,
    if (deepDive) 'deepDive': true,
    if (genius) 'genius': true,
  };

  static ChatModes? read(Object? json) {
    if (json is! Map) return null;
    final deep = json['deepDive'] == true;
    return ChatModes(
      reasoning: !deep && json['reasoning'] == true,
      deepDive: deep,
      genius: json['genius'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ChatModes &&
      other.reasoning == reasoning &&
      other.deepDive == deepDive &&
      other.genius == genius;

  @override
  int get hashCode => Object.hash(reasoning, deepDive, genius);
}
