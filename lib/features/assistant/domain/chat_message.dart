/// One speech bubble in Assistant.
///
/// History lives in memory as long as the application is running and is lost during application
/// closed. Never written to the database.
enum RoleMessage { user, assistant }

class ChatMessage {
  const ChatMessage({
    required this.role,
    required this.text,
    this.failed = false,
    this.responder,
  });

  const ChatMessage.user(this.text)
    : role = RoleMessage.user,
      failed = false,
      responder = null;

  const ChatMessage.assistant(this.text, {this.responder})
    : role = RoleMessage.assistant,
      failed = false;

  const ChatMessage.error(this.text)
    : role = RoleMessage.assistant,
      failed = true,
      responder = null;

  final RoleMessage role;
  final String text;

  /// True if this message is an error message, not a model answer.
  final bool failed;

  /// Answering sources, e.g. `Groq · llama-3.3-70b-versatile`.
  ///
  /// `null` for user message and error message: neither originates from
  /// model, so mentioning a provider there would be misleading.
  final String? responder;

  bool get fromUser => role == RoleMessage.user;
}
