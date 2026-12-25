/// Why someone flagged an answer.
enum ReportReason {
  wrong('Wrong or misleading'),
  unsafe('Could harm someone'),
  offensive('Offensive or upsetting'),
  other('Something else');

  const ReportReason(this.label);
  final String label;
}

/// A prefilled, public issue on the project page. The person reads it and
/// presses send there.
///
/// It never holds the question or any records, and the answer only when
/// [answer] is passed because the person chose to include it.
Uri buildAnswerReport({
  required ReportReason reason,
  required String source,
  String? answer,
}) => Uri.https('github.com', '/lekhanpro/cyclecare/issues/new', {
  'title': 'Assistant answer: ${reason.label.toLowerCase()}',
  'body': [
    'Reason: ${reason.label}',
    'Answered by: $source',
    if (answer != null)
      // Long query strings are refused by browsers and by GitHub.
      '\nAnswer:\n${answer.length > 3000 ? '${answer.substring(0, 3000)}...' : answer}',
  ].join('\n'),
});
