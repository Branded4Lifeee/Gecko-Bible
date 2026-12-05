import 'package:flutter/material.dart';

import 'player.dart';

/// What is being read, above the bar at the foot, wherever the reader goes.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key, required this.player, required this.onOpen});

  final ReadingPlayer player;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        if (!player.active) return const SizedBox.shrink();
        final preparing = player.state == PlayState.preparing;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Material(
            color: scheme.surfaceContainerHigh,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: scheme.primary.withValues(alpha: 0.28)),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onOpen,
              child: Row(
                children: [
                  IconButton(
                    tooltip: player.playing ? 'Pause' : 'Play',
                    icon: preparing
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(player.playing ? Icons.pause : Icons.play_arrow),
                    onPressed: preparing ? null : player.toggle,
                  ),
                  Expanded(
                    child: Text(
                      '${player.title}, ${player.reader.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Stop reading',
                    icon: const Icon(Icons.close),
                    onPressed: player.stop,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
