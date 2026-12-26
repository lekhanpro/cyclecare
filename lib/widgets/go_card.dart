import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_tokens.dart';
import 'app_card.dart';
import 'list_row.dart';

/// Ways onward, together in one card: a picture, a name, and what is there.
class GoCard extends StatelessWidget {
  const GoCard(this.places, {super.key, this.onOpen});

  /// The `AppSymbol`, the name, one line about it, and the route.
  final List<(String, String, String, String)> places;

  /// In place of simply opening the route.
  final ValueChanged<String>? onOpen;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.xs,
    ),
    child: Column(
      children: [
        for (final (i, (symbol, title, line, route)) in places.indexed)
          ListRow(
            key: ValueKey('go-$route'),
            symbol: symbol,
            title: title,
            subtitle: line,
            showChevron: true,
            showDivider: i < places.length - 1,
            onTap: () =>
                onOpen == null ? context.push<void>(route) : onOpen!(route),
          ),
      ],
    ),
  );
}
