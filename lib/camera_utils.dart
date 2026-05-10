import 'dart:typed_data';
import 'package:camera/camera.dart';

Uint8List convertYUV420ToNV21(CameraImage image) {
  final int width = image.width;
  final int height = image.height;
  final int ySize = width * height;
  final int uvSize = width * height ~/ 4;

  final Uint8List nv21 = Uint8List(ySize + uvSize * 2);

  final yBuffer = image.planes[0].bytes;
  final uBuffer = image.planes[1].bytes;
  final vBuffer = image.planes[2].bytes;

  final int yRowStride = image.planes[0].bytesPerRow;
  final int yPixelStride = image.planes[0].bytesPerPixel ?? 1;

  final int uvRowStride = image.planes[1].bytesPerRow;
  final int uvPixelStride = image.planes[1].bytesPerPixel ?? 1;

  int idY = 0;
  int idUV = ySize;

  for (int y = 0; y < height; y++) {
    int yOffset = y * yRowStride;
    for (int x = 0; x < width; x++) {
      nv21[idY++] = yBuffer[yOffset + x * yPixelStride];
    }
  }

  for (int y = 0; y < height ~/ 2; y++) {
    int uvOffset = y * uvRowStride;
    for (int x = 0; x < width ~/ 2; x++) {
      nv21[idUV++] = vBuffer[uvOffset + x * uvPixelStride];
      nv21[idUV++] = uBuffer[uvOffset + x * uvPixelStride];
    }
  }

  return nv21;
}
