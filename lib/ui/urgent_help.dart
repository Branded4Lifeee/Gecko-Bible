import 'package:flutter/material.dart';

import '../guide/guide_content.dart';

/// Shown wherever someone's words suggest they may be in danger.
class UrgentHelpCard extends StatelessWidget {
  const UrgentHelpCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.secondaryContainer,
      margin: const EdgeInsets.only(top: 16),
      child: const Padding(
        padding: EdgeInsets.all(16),
        child: Text(urgentHelp),
      ),
    );
  }
}
