import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

// Фото человека, а без фото первые буквы имени.
class Avatar extends StatelessWidget {
  final String name;
  final Uint8List? photo;
  final double radius;
  const Avatar({super.key, required this.name, this.photo, this.radius = 28});

  static String initials(String name) => name
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .take(2)
      .map((w) => String.fromCharCode(w.runes.first).toUpperCase())
      .join();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: radius,
      backgroundColor: scheme.primaryContainer,
      foregroundImage: photo == null ? null : MemoryImage(photo!),
      child: Text(initials(name),
          style: TextStyle(
              fontSize: radius * 0.6,
              fontWeight: FontWeight.w700,
              color: scheme.onPrimaryContainer)),
    );
  }
}

// Фото из галереи; null: человек передумал.
Future<Uint8List?> pickAvatar() async {
  final file = await ImagePicker()
      .pickImage(source: ImageSource.gallery, maxWidth: 1024, maxHeight: 1024);
  return file == null ? null : squarePng(await file.readAsBytes());
}

// Квадрат из середины снимка 256 на 256: этого хватает, а на сервер уходит мало.
Future<Uint8List> squarePng(Uint8List bytes, {int size = 256}) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final image = (await codec.getNextFrame()).image;
  final side = math.min(image.width, image.height).toDouble();
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawImageRect(
    image,
    Rect.fromCenter(
        center: Offset(image.width / 2, image.height / 2), width: side, height: side),
    Offset.zero & Size.square(size.toDouble()),
    Paint()..filterQuality = FilterQuality.medium,
  );
  final small = await recorder.endRecording().toImage(size, size);
  final data = await small.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  small.dispose();
  codec.dispose();
  return data!.buffer.asUint8List();
}
