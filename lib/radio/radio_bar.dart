import 'package:flutter/material.dart';

import 'radio_player.dart';

/// The station playing, above the foot of the screen.
class RadioBar extends StatelessWidget {
  const RadioBar({super.key, required this.radio, this.onOpen});

  final RadioPlayer radio;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: radio,
      builder: (context, _) {
        final station = radio.station;
        if (!radio.active || station == null) return const SizedBox.shrink();
        final note =
            radio.problem ??
            switch (radio.state) {
              RadioState.connecting => 'Connecting…',
              RadioState.paused => 'Paused',
              _ => 'Christian radio',
            };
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
                    tooltip: radio.playing ? 'Pause radio' : 'Play radio',
                    icon: Icon(radio.playing ? Icons.pause : Icons.play_arrow),
                    onPressed: radio.toggle,
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            station.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            note,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Stop radio',
                    icon: const Icon(Icons.close),
                    onPressed: radio.stop,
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
