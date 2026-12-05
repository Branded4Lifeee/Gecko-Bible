import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../device/device.dart';
import '../theme.dart';

/// The colours a verse picture can be drawn in.
enum PictureLook {
  lapis('Lapis', [Lapis.high, Lapis.deep], Lapis.ivory, Lapis.gold),
  parchment(
    'Parchment',
    [Color(0xFFF8F0DC), Color(0xFFEBDDBA)],
    Color(0xFF2B2117),
    Color(0xFF8A5A12),
  ),
  night(
    'Night',
    [Color(0xFF14161F), Color(0xFF000000)],
    Color(0xFFF4F0E4),
    Color(0xFFE2B65C),
  );

  const PictureLook(this.title, this.paper, this.ink, this.gold);

  final String title;
  final List<Color> paper;
  final Color ink;
  final Color gold;
}

const pictureSize = Size(1080, 1350);

/// Draws a verse and its reference as a PNG.
Future<Uint8List> versePicture({
  required String verse,
  required String reference,
  required PictureLook look,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final whole = Offset.zero & pictureSize;
  canvas.drawRect(
    whole,
    Paint()
      ..shader = ui.Gradient.linear(
        whole.topRight,
        whole.bottomLeft,
        look.paper,
      ),
  );
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..color = look.gold.withValues(alpha: 0.7);
  canvas.drawRRect(
    RRect.fromRectAndRadius(whole.deflate(46), const Radius.circular(36)),
    line,
  );

  TextPainter words(
    String text,
    double size,
    Color color, {
    FontWeight weight = FontWeight.w400,
  }) => TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: 'Spectral',
        fontFamilyFallback: const ['GeckoMarks'],
        fontSize: size,
        height: 1.45,
        fontWeight: weight,
        color: color,
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: pictureSize.width - 220);

  // The largest size at which the verse fits.
  const room = 860.0;
  var size = 68.0;
  var body = words(verse, size, look.ink);
  while (body.height > room && size > 22) {
    size -= 2;
    body.dispose();
    body = words(verse, size, look.ink);
  }
  final name = words(reference, 44, look.gold, weight: FontWeight.w600);
  final app = words('Gecko Bible', 30, look.gold.withValues(alpha: 0.8));

  final top = (pictureSize.height - body.height - name.height - 56) / 2 - 30;
  body.paint(canvas, Offset((pictureSize.width - body.width) / 2, top));
  final under = top + body.height + 28;
  canvas.drawLine(
    Offset(pictureSize.width / 2 - 60, under),
    Offset(pictureSize.width / 2 + 60, under),
    line,
  );
  name.paint(canvas, Offset((pictureSize.width - name.width) / 2, under + 22));
  app.paint(
    canvas,
    Offset((pictureSize.width - app.width) / 2, pictureSize.height - 130),
  );
  body.dispose();
  name.dispose();
  app.dispose();

  final picture = recorder.endRecording();
  final image = await picture.toImage(
    pictureSize.width.toInt(),
    pictureSize.height.toInt(),
  );
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return data!.buffer.asUint8List();
}

/// Shows the picture of a verse in a chosen look, ready to send.
class VersePictureScreen extends StatefulWidget {
  const VersePictureScreen({
    super.key,
    required this.verse,
    required this.reference,
    required this.device,
    this.folder = getTemporaryDirectory,
  });

  final String verse;
  final String reference;
  final Device device;

  /// Where the picture is put for the phone to send it from.
  final Future<Directory> Function() folder;

  @override
  State<VersePictureScreen> createState() => _VersePictureScreenState();
}

class _VersePictureScreenState extends State<VersePictureScreen> {
  var look = PictureLook.lapis;
  late var picture = _draw();

  Future<Uint8List> _draw() => versePicture(
    verse: widget.verse,
    reference: widget.reference,
    look: look,
  );

  Future<void> _share() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await picture;
      final folder = Directory('${(await widget.folder()).path}/share');
      await folder.create(recursive: true);
      const name = 'verse.png';
      await File('${folder.path}/$name').writeAsBytes(bytes);
      await widget.device.sharePicture(name);
    } on PlatformException {
      messenger.showSnackBar(
        const SnackBar(content: Text('The phone could not send the picture.')),
      );
    } on FileSystemException {
      messenger.showSnackBar(
        const SnackBar(content: Text('The picture could not be saved.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Share as a picture')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: pictureSize.aspectRatio,
                    child: FutureBuilder<Uint8List>(
                      future: picture,
                      builder: (context, snapshot) => switch (snapshot.data) {
                        null => const Center(
                          child: CircularProgressIndicator(),
                        ),
                        final bytes => ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.memory(
                            bytes,
                            gaplessPlayback: true,
                            semanticLabel:
                                '${widget.verse} ${widget.reference}',
                          ),
                        ),
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final each in PictureLook.values)
                    ChoiceChip(
                      label: Text(each.title),
                      selected: each == look,
                      onSelected: (_) => setState(() {
                        look = each;
                        picture = _draw();
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                icon: const Icon(Icons.share),
                label: const Text('Share'),
                onPressed: _share,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
