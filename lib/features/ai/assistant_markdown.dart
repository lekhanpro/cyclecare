import 'package:flutter/foundation.dart';

// The small part of Markdown that models use in short answers. Anything else
// stays as the text it was: an unknown mark is better shown than dropped.

enum MarkdownKind { heading, bullet, numbered, paragraph }

@immutable
class MarkdownSpan {
  const MarkdownSpan(this.text, {this.bold = false, this.italic = false});
  final String text;
  final bool bold;
  final bool italic;

  @override
  bool operator ==(Object other) =>
      other is MarkdownSpan &&
      other.text == text &&
      other.bold == bold &&
      other.italic == italic;

  @override
  int get hashCode => Object.hash(text, bold, italic);

  @override
  String toString() => '($text${bold ? ' b' : ''}${italic ? ' i' : ''})';
}

@immutable
class MarkdownBlock {
  const MarkdownBlock(this.kind, this.spans, {this.marker = ''});
  final MarkdownKind kind;
  final List<MarkdownSpan> spans;

  /// "1." for a numbered item.
  final String marker;

  String get plainText => spans.map((s) => s.text).join();
}

@immutable
class MarkdownDocument {
  const MarkdownDocument(this.blocks, this.links);
  final List<MarkdownBlock> blocks;

  /// https links in the order they appear, without repeats.
  final List<Uri> links;
}

final _link = RegExp(r'\[([^\]]+)\]\((https?://[^\s)]+)\)');
final _bareUrl = RegExp(r'https://[^\s<>()\[\]"]+');
final _numbered = RegExp(r'^(\d{1,3})[.)]\s+');

MarkdownDocument parseMarkdown(String source) {
  final links = <Uri>{};
  void addLink(String text) {
    final uri = Uri.tryParse(text.replaceAll(RegExp(r'[.,;:!?*_]+$'), ''));
    if (uri != null && uri.scheme == 'https' && uri.host.contains('.')) {
      links.add(uri);
    }
  }

  final blocks = <MarkdownBlock>[];
  for (final raw in source.split('\n')) {
    var line = raw.trim();
    if (line.isEmpty || line.startsWith('```') || line == '---') continue;
    line = line.replaceAllMapped(_link, (match) {
      addLink(match.group(2)!);
      return match.group(1)!;
    });
    for (final match in _bareUrl.allMatches(line)) {
      addLink(match.group(0)!);
    }

    var kind = MarkdownKind.paragraph;
    var marker = '';
    final number = _numbered.firstMatch(line);
    if (line.startsWith('#')) {
      kind = MarkdownKind.heading;
      line = line.replaceFirst(RegExp(r'^#+\s*'), '');
    } else if (RegExp(r'^[-*•]\s+').hasMatch(line)) {
      kind = MarkdownKind.bullet;
      line = line.substring(1).trimLeft();
    } else if (number != null) {
      kind = MarkdownKind.numbered;
      marker = '${number.group(1)}.';
      line = line.substring(number.end);
    }
    final spans = _spans(line);
    if (spans.isNotEmpty) {
      blocks.add(MarkdownBlock(kind, spans, marker: marker));
    }
  }
  return MarkdownDocument(blocks, links.toList());
}

/// Bold, italic and code marks. A mark needs its pair, so "5 * 3" and a lone
/// underscore stay as written.
List<MarkdownSpan> _spans(String text) {
  final pattern = RegExp(
    r'\*\*(.+?)\*\*|__(.+?)__|(?<![\w*])\*([^\s*][^*]*?)\*(?![\w*])|'
    r'(?<![\w_])_([^\s_][^_]*?)_(?![\w_])|`([^`]+)`',
  );
  final spans = <MarkdownSpan>[];
  var start = 0;
  for (final match in pattern.allMatches(text)) {
    if (match.start > start) {
      spans.add(MarkdownSpan(text.substring(start, match.start)));
    }
    final bold = match.group(1) ?? match.group(2);
    final italic = match.group(3) ?? match.group(4);
    spans.add(
      MarkdownSpan(
        bold ?? italic ?? match.group(5)!,
        bold: bold != null,
        italic: italic != null,
      ),
    );
    start = match.end;
  }
  if (start < text.length) spans.add(MarkdownSpan(text.substring(start)));
  return spans;
}
