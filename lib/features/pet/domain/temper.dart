import '../rig/pet_rig_engine.dart' show PetMood;
import 'companion_day.dart';

/// How the companion rests at this hour of this day.
///
/// It keeps the person company rather than mirroring a score: soft on a hard
/// day or a period, asleep when it is late, and never sad.
PetMood restingMood(CompanionDay? day, DateTime now) {
  if (now.hour >= 23 || now.hour < 5) return PetMood.asleep;
  if (day == null || day.loss) return PetMood.calm;
  final record = day.todayRecord;
  final late = now.hour >= 21;
  if (day.gentle) return late ? PetMood.sleepy : PetMood.tender;
  if (late || record?.energy == 'Low') return PetMood.sleepy;
  final moods = record?.moods ?? const [];
  if (moods.any(_heavy.contains)) return PetMood.tender;
  return moods.any(_light.contains) ? PetMood.happy : PetMood.calm;
}

const _heavy = {
  'Sad',
  'Anxious',
  'Stressed',
  'Emotional',
  'Depressed',
  'Worried',
  'Lonely',
  'Exhausted',
  'Tormented',
  'Ashamed',
  'Panicky',
  'Ill',
};
const _light = {
  'Happy',
  'Energetic',
  'Excited',
  'Hopeful',
  'Playful',
  'Proud',
  'Hyped',
  'Silly',
};
