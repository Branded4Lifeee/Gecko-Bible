// Draws the arc diagram of assets/arcs.bin.gz to a PNG, with the same code
// the app uses, so the picture can be looked at without running the app.
//
//   dart run tool/render_arcs.dart assets/arcs.bin.gz out.png [width] [height] [BOOKCODE]

import 'dart:io';
import 'dart:typed_data';

import 'package:gecko_bible/connect/arc_data.dart';

void main(List<String> args) {
  final data = ArcData.parse(File(args[0]).readAsBytesSync());
  final width = args.length > 2 ? int.parse(args[2]) : 1800;
  final height = args.length > 3 ? int.parse(args[3]) : 560;
  final book = args.length > 4
      ? data.books.indexWhere((each) => each.code == args[4])
      : -1;
  final watch = Stopwatch()..start();
  final pixels = drawArcs(ArcDrawing(data, width, height, highlight: book));
  stdout.writeln(
    '${data.links} links drawn in ${watch.elapsedMilliseconds} ms',
  );
  File(args[1]).writeAsBytesSync(_png(pixels, width, height));
}

Uint8List _png(Uint8List rgba, int width, int height) {
  final raw = BytesBuilder();
  for (var y = 0; y < height; y++) {
    raw.addByte(0);
    raw.add(Uint8List.sublistView(rgba, y * width * 4, (y + 1) * width * 4));
  }
  final out = BytesBuilder()..add([137, 80, 78, 71, 13, 10, 26, 10]);
  void chunk(String type, List<int> body) {
    final head = ByteData(4)..setUint32(0, body.length);
    out.add(head.buffer.asUint8List());
    final typed = [...type.codeUnits, ...body];
    out.add(typed);
    final crc = ByteData(4)..setUint32(0, _crc(typed));
    out.add(crc.buffer.asUint8List());
  }

  final header = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8)
    ..setUint8(9, 6);
  chunk('IHDR', header.buffer.asUint8List());
  chunk('IDAT', zlib.encode(raw.toBytes()));
  chunk('IEND', const []);
  return out.toBytes();
}

int _crc(List<int> bytes) {
  var crc = 0xffffffff;
  for (final byte in bytes) {
    crc ^= byte;
    for (var k = 0; k < 8; k++) {
      crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xedb88320 : crc >> 1;
    }
  }
  return crc ^ 0xffffffff;
}
