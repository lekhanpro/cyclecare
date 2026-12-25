/// Why someone flagged an answer.
enum ReportReason {
  wrong('Wrong or misleading'),
  unsafe('Could harm someone'),
  offensive('Offensive or upsetting'),
  other('Something else');

  const ReportReason(this.label);
  final String label;
}

/// The address people can write to about the app.
const supportEmail = 'codecrafters@lekhanhr.online';

/// A prefilled email. The person reads it and presses send in their own mail
/// app; nothing is sent from here.
///
/// It never holds the question or any records, and the answer only when
/// [answer] is passed because the person chose to include it.
Uri buildAnswerReport({
  required ReportReason reason,
  required String source,
  String? answer,
}) {
  final body = [
    'Reason: ${reason.label}',
    'Answered by: $source',
    if (answer != null)
      // Mail apps refuse very long links.
      '\nAnswer:\n${answer.length > 3000 ? '${answer.substring(0, 3000)}...' : answer}',
  ].join('\n');
  // Built by hand: Uri would encode spaces as '+', which mail apps show.
  String encode(String value) => Uri.encodeComponent(value);
  return Uri.parse(
    'mailto:$supportEmail'
    '?subject=${encode('CycleCare answer: ${reason.label.toLowerCase()}')}'
    '&body=${encode(body)}',
  );
}
