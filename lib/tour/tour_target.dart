import 'package:flutter/widgets.dart';

/// Where the things the tour points at currently are.
class TourRegistry {
  final _targets = <String, BuildContext>{};

  BuildContext? operator [](String id) {
    final context = _targets[id];
    return context != null && context.mounted ? context : null;
  }
}

class TourScope extends InheritedWidget {
  const TourScope({super.key, required this.registry, required super.child});

  final TourRegistry registry;

  @override
  bool updateShouldNotify(TourScope old) => old.registry != registry;
}

/// Names [child] so that the tour can point at it. Does nothing elsewhere.
class TourTarget extends StatefulWidget {
  const TourTarget({super.key, required this.id, required this.child});

  final String id;
  final Widget child;

  @override
  State<TourTarget> createState() => _TourTargetState();
}

class _TourTargetState extends State<TourTarget> {
  TourRegistry? registry;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    registry = context
        .dependOnInheritedWidgetOfExactType<TourScope>()
        ?.registry;
    registry?._targets[widget.id] = context;
  }

  @override
  void didUpdateWidget(TourTarget old) {
    super.didUpdateWidget(old);
    if (old.id == widget.id) return;
    if (registry?._targets[old.id] == context) {
      registry?._targets.remove(old.id);
    }
    registry?._targets[widget.id] = context;
  }

  @override
  void dispose() {
    // Another widget may have taken the name over already.
    if (registry?._targets[widget.id] == context) {
      registry?._targets.remove(widget.id);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
