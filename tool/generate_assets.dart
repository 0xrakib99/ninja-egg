// Generate Ninja Egg icon PNGs and sound WAVs (binaries not in git snapshot).
// Run from project root:  dart run tool/generate_assets.dart
// Dart port of generate_assets.py so a fresh clone needs no Python/Pillow.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

void main() {
  final root = File(Platform.script.toFilePath()).parent.parent.path;
  const densities = {
    'mdpi': 48,
    'hdpi': 72,
    'xhdpi': 96,
    'xxhdpi': 144,
    'xxxhdpi': 192,
  };
  densities.forEach((name, size) {
    final dir = Directory(
      '$root/android/app/src/main/res/mipmap-$name',
    )..createSync(recursive: true);
    File('${dir.path}/ic_launcher.png').writeAsBytesSync(drawIcon(size));
  });
  final audio = Directory('$root/assets/audio')..createSync(recursive: true);
  tone('${audio.path}/click.wav', [(880, 0.07)]);
  tone('${audio.path}/catch.wav', [(660, 0.08), (990, 0.1)]);
  tone('${audio.path}/golden.wav', [(880, 0.09), (1175, 0.09), (1568, 0.16)]);
  tone('${audio.path}/rotten.wav', [(300, 0.12), (220, 0.16)]);
  tone('${audio.path}/bomb.wav', [(90, 0.35), (60, 0.3)], 0.8);
  tone(
    '${audio.path}/gameover.wav',
    [(523, 0.18), (440, 0.18), (349, 0.18), (262, 0.34)],
  );
  const scale = [523, 587, 659, 784, 880, 784, 659, 587];
  tone(
    '${audio.path}/music.wav',
    [for (var r = 0; r < 2; r++) for (final f in scale) (f, 0.5)],
    0.22,
  );
  stdout.writeln('icon + audio generated');
}

typedef Rgb = (int, int, int);
const bg = (23, 21, 43);

Uint8List drawIcon(int size) {
  final s = size / 512;
  bool ellipse(num x, num y, num x1, num y1, num x2, num y2) {
    final cx = (x1 + x2) / 2, cy = (y1 + y2) / 2;
    final rx = (x2 - x1) / 2, ry = (y2 - y1) / 2;
    final dx = (x - cx) / rx, dy = (y - cy) / ry;
    return dx * dx + dy * dy <= 1;
  }

  bool rect(num x, num y, num x1, num y1, num x2, num y2) =>
      x >= x1 && x < x2 && y >= y1 && y < y2;
  bool poly(num x, num y, List<(num, num)> pts) {
    var inside = false;
    for (var i = 0, j = pts.length - 1; i < pts.length; j = i++) {
      final (xi, yi) = pts[i];
      final (xj, yj) = pts[j];
      if ((yi > y) != (yj > y) &&
          x < (xj - xi) * (y - yi) / (yj - yi) + xi) {
        inside = !inside;
      }
    }
    return inside;
  }

  Rgb pixel(num px, num py) {
    final x = px / s, y = py / s;
    var c = bg;
    if (ellipse(x, y, 360, 40, 460, 140)) c = (255, 248, 225);
    if (ellipse(x, y, 335, 28, 435, 128)) c = bg;
    if (ellipse(x, y, 156, 90, 356, 370)) c = (255, 183, 3);
    if (ellipse(x, y, 200, 140, 250, 240)) c = (255, 224, 130);
    if (poly(x, y, [(356, 185), (450, 150), (430, 235)])) {
      c = (108, 60, 233);
    }
    if (rect(x, y, 156, 180, 356, 225)) c = (108, 60, 233);
    if (ellipse(x, y, 215, 245, 240, 270)) c = bg;
    if (ellipse(x, y, 275, 245, 300, 270)) c = bg;
    if (poly(x, y, [(96, 380), (416, 380), (376, 480), (136, 480)])) {
      c = (176, 125, 79);
    }
    if (rect(x, y, 86, 366, 426, 392)) c = (141, 90, 43);
    return c;
  }

  final raw = BytesBuilder();
  for (var y = 0; y < size; y++) {
    raw.addByte(0);
    for (var x = 0; x < size; x++) {
      final (r, g, b) = pixel(x + 0.5, y + 0.5);
      raw.add([r, g, b]);
    }
  }
  final ihdr = ByteData(13)
    ..setUint32(0, size)
    ..setUint32(4, size)
    ..setUint8(8, 8) // bit depth
    ..setUint8(9, 2); // RGB
  return (BytesBuilder()
        ..add([137, 80, 78, 71, 13, 10, 26, 10])
        ..add(chunk('IHDR', ihdr.buffer.asUint8List()))
        ..add(chunk('IDAT', ZLibEncoder().convert(raw.toBytes())))
        ..add(chunk('IEND', const [])))
      .toBytes();
}

Uint8List chunk(String type, List<int> data) {
  final body = [...type.codeUnits, ...data];
  final out = ByteData(4 + body.length + 4)
    ..setUint32(0, data.length)
    ..setUint32(4 + body.length, crc32(body));
  final bytes = out.buffer.asUint8List();
  bytes.setRange(4, 4 + body.length, body);
  return bytes;
}

int crc32(List<int> data) {
  var crc = 0xFFFFFFFF;
  for (final byte in data) {
    crc ^= byte;
    for (var i = 0; i < 8; i++) {
      crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}

void tone(String path, List<(int, double)> notes, [double volume = 0.5]) {
  const rate = 22050;
  final samples = <int>[];
  for (final (freq, dur) in notes) {
    final n = (rate * dur).round();
    for (var i = 0; i < n; i++) {
      final env = 1 - i / n;
      samples.add(
        (32767 * volume * env * math.sin(2 * math.pi * freq * i / rate))
            .round(),
      );
    }
  }
  final data = ByteData(samples.length * 2);
  for (var i = 0; i < samples.length; i++) {
    data.setInt16(i * 2, samples[i], Endian.little);
  }
  final header = ByteData(44);
  void str(int offset, String v) =>
      header.buffer.asUint8List().setRange(offset, offset + v.length, v.codeUnits);
  str(0, 'RIFF');
  header.setUint32(4, 36 + data.lengthInBytes, Endian.little);
  str(8, 'WAVEfmt ');
  header.setUint32(16, 16, Endian.little);
  header.setUint16(20, 1, Endian.little);
  header.setUint16(22, 1, Endian.little);
  header.setUint32(24, rate, Endian.little);
  header.setUint32(28, rate * 2, Endian.little);
  header.setUint16(32, 2, Endian.little);
  header.setUint16(34, 16, Endian.little);
  str(36, 'data');
  header.setUint32(40, data.lengthInBytes, Endian.little);
  File(path).writeAsBytesSync([
    ...header.buffer.asUint8List(),
    ...data.buffer.asUint8List(),
  ]);
}
