/// The home screen widgets. [id] is what android_kotlin/Widgets.kt calls each.
enum WidgetKind {
  verse('verse', 'Verse of the day'),
  resume('continue', 'Continue reading'),
  plan('plan', "Today's reading"),
  memory('memory', 'Verse to learn');

  const WidgetKind(this.id, this.title);

  final String id;
  final String title;
}

/// The looks each widget can take, drawn by tool/make_widgets.py.
enum WidgetLook {
  art('Icon artwork'),
  page('Manuscript page'),
  words('Original words'),
  engraving('Doré engraving');

  const WidgetLook(this.title);

  final String title;
}
