import '../../../core/theme/app_tones.dart';
import '../../../widgets/art/paper_art.dart';
import '../../education/article_sources.dart';

/// A page of a day: a sentence or two and a picture.
///
/// The picture is a [scene] (PaperArt) or a [symbol] (AppSymbol), never both.
class CoursePage {
  const CoursePage(this.text, {this.scene, this.symbol})
    : assert((scene == null) != (symbol == null));

  final String text;
  final ArtScene? scene;
  final String? symbol;
}

/// One small day: read the pages, do the activity. About two minutes.
class CourseDay {
  const CourseDay({
    required this.title,
    required this.pages,
    required this.activity,
    required this.sources,
  });

  final String title;
  final List<CoursePage> pages;

  /// Something small to do today, that can be ticked.
  final String activity;

  /// Everything the pages say about health rests on these.
  final List<ArticleSource> sources;

  /// Words in the day, for the two-minute check.
  int get words =>
      [for (final page in pages) page.text, activity, title]
          .join(' ')
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .length;
}

enum CourseId {
  understandCycle('understand-cycle'),
  easierPeriods('easier-periods'),
  sleepBeforePeriod('sleep-before-period'),
  eatingAndIron('eating-and-iron'),
  moodsBeforePeriod('moods-before-period'),
  doctorAboutPain('doctor-about-pain');

  const CourseId(this.key);

  /// Stored. Never changes.
  final String key;

  static CourseId? byKey(String? key) {
    for (final id in values) {
      if (id.key == key) return id;
    }
    return null;
  }
}

class Course {
  const Course({
    required this.id,
    required this.title,
    required this.summary,
    required this.scene,
    required this.tone,
    required this.days,
  });

  final CourseId id;
  final String title;
  final String summary;
  final ArtScene scene;
  final AppTone tone;
  final List<CourseDay> days;

  /// Every course here is about periods and the cycle, so none is offered in
  /// pregnancy, after a birth or after a loss.
  bool get cyclic => true;
}
