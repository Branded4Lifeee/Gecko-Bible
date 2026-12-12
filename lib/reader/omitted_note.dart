import 'package:flutter/material.dart';

import '../data/omitted_verses.dart';
import '../i18n/i18n.dart';

/// A quiet line where the main text skips a verse number. It says why, and a
/// tap opens the verse as an older text gives it.
class OmittedNote extends StatefulWidget {
  const OmittedNote({
    super.key,
    required this.number,
    required this.found,
    required this.textSize,
  });

  /// The number the main text skips.
  final int number;

  /// The verse from an older text; null if none is to be had here.
  final OmittedText? found;
  final double textSize;

  @override
  State<OmittedNote> createState() => _OmittedNoteState();
}

class _OmittedNoteState extends State<OmittedNote> {
  bool open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final found = widget.found;
    final quiet = TextStyle(
      fontSize: widget.textSize * 0.8,
      height: 1.4,
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: found == null ? null : () => setState(() => open = !open),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          fill(
                            t(
                              'Verse {n} is not in the oldest manuscripts, so the main text skips it.',
                            ),
                            {'n': widget.number},
                          ),
                          style: quiet,
                        ),
                      ),
                      if (found != null)
                        Icon(
                          open ? Icons.expand_less : Icons.expand_more,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                    ],
                  ),
                  if (open && found != null) ...[
                    const SizedBox(height: 6),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${widget.number}  ',
                            style: TextStyle(
                              fontSize: widget.textSize * 0.65,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          TextSpan(text: found.text),
                        ],
                      ),
                      style: TextStyle(
                        fontFamily: 'Spectral',
                        fontSize: widget.textSize * 0.95,
                        height: 1.55,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(found.source, style: quiet),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
