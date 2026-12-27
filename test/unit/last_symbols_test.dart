import 'package:cyclecare/core/theme/app_symbols.g.dart';
import 'package:cyclecare/features/birth_control/domain/birth_control_method.dart';
import 'package:cyclecare/features/education/domain/library_articles.dart';
import 'package:cyclecare/features/health/domain/pain_entry.dart';
import 'package:cyclecare/features/partner/domain/partner_help.dart';
import 'package:cyclecare/features/partner/domain/partner_share_settings.dart';
import 'package:cyclecare/features/partner/partner_kit.dart';
import 'package:cyclecare/features/pregnancy/application/postpartum_records_controller.dart';
import 'package:cyclecare/features/pregnancy/presentation/postpartum_view.dart';
import 'package:cyclecare/features/tracking/domain/log_symbols.g.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the two kinds of pill have pictures of their own', () {
    expect(BirthControlMethod.pill.symbol, 'pill_pack');
    expect(BirthControlMethod.progestinPill.symbol, 'mini_pill');
    expect(appSymbols, contains('mini_pill'));
  });

  test('every pain place and relief method in the diary has a picture', () {
    for (final place in diaryLocationOptions) {
      final symbol = painPlaceSymbol(place);
      expect(symbol, isNotNull, reason: place);
      expect(appSymbols, contains(symbol), reason: place);
    }
    for (final remedy in reliefOptions) {
      final symbol = reliefSymbol(remedy);
      expect(symbol, isNotNull, reason: remedy);
      expect(appSymbols, contains(symbol), reason: remedy);
    }
    expect(painPlaceSymbol('Thighs'), 'thigh_pain');
    expect(logSymbols['painLocation|Lower belly'], 'lower_belly_pain');
    expect(logSymbols['painLocation|Lower belly'], isNot('cramps'));
  });

  test('each partner idea has a picture, and no two share one', () {
    final symbols = [for (final idea in HelpIdea.values) helpIdeaSymbol(idea)];
    for (final s in symbols) {
      expect(appSymbols, contains(s));
    }
    expect(symbols.toSet(), hasLength(symbols.length));
    expect(partnerCategorySymbol(PartnerCategory.note), 'a_message');
  });

  test('feeding and articles use their own pictures', () {
    expect(feedingSymbol(FeedingType.breast), 'breastfeeding');
    expect(feedingSymbol(FeedingType.formula), 'bottle_feeding');
    for (final type in FeedingType.values) {
      final s = feedingSymbol(type);
      if (s != null) expect(appSymbols, contains(s));
    }
    String symbolOf(String id) =>
        kLibraryArticles.firstWhere((a) => a.id == id).symbol;
    expect(symbolOf('adenomyosis'), 'condition_adenomyosis');
    expect(symbolOf('fibroids'), 'condition_fibroids');
    expect(symbolOf('period-products'), 'period_products');
  });
}
