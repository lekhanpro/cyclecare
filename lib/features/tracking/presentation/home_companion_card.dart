import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../pet/pet_companion.dart';
import '../../pet/pet_models.dart';
import '../../pet/pet_provider.dart';

/// The companion's place on Home. Home knows nothing else about it.
class CompanionHomeCard extends ConsumerStatefulWidget {
  const CompanionHomeCard({super.key});

  @override
  ConsumerState<CompanionHomeCard> createState() => _CompanionHomeCardState();
}

class _CompanionHomeCardState extends ConsumerState<CompanionHomeCard> {
  final _animation = PetAnimationController();

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pet = ref.watch(petProvider).valueOrNull ?? const PetState();
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, _) {
          final playing = _animation.isPlaying;
          return Row(
            children: [
              PetCompanion(
                type: pet.type,
                name: pet.name,
                width: 80,
                controller: _animation,
                showControls: false,
                showHint: false,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextButton.icon(
                      onPressed: () => context.go(AppRoutes.pet),
                      icon: const Icon(AppIcons.forward, size: 15),
                      label: Text('Visit ${pet.name}'),
                    ),
                    TextButton.icon(
                      key: const ValueKey('home-companion-motion'),
                      onPressed: () => _animation.setPlaying(!playing),
                      icon: Icon(playing ? AppIcons.pause : AppIcons.play),
                      label: Text(playing ? 'Pause motion' : 'Play motion'),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
