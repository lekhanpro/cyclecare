import '../../../core/platform/platform_parts.dart';

/// What a switch that reminds may say: [onPhone], or the truth about a web
/// version that nothing can wake.
String reminderWords(String onPhone, {String? onWeb}) => canNotifyWhenClosed
    ? onPhone
    : onWeb ??
          'Shows while CycleCare is open. To hear it at any time, put your '
              'reminders in your calendar, under Reminders.';
