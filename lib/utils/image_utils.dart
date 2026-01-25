import 'package:camera/camera.dart';
import 'package:image/image.dart' as img;

class ImageUtils {
  static img.Image? convertCameraImage(CameraImage image) {
    if (image.format.group == ImageFormatGroup.yuv420) {
      return _convertYUV420ToImage(image);
    } else if (image.format.group == ImageFormatGroup.bgra8888) {
      return _convertBGRA8888ToImage(image);
    }
    return null;
  }

  static img.Image _convertBGRA8888ToImage(CameraImage image) {
    return img.Image.fromBytes(
      width: image.width,
      height: image.height,
      bytes: image.planes[0].bytes.buffer,
      order: img.ChannelOrder.bgra,
    );
  }

  static img.Image _convertYUV420ToImage(CameraImage image) {
    final int width = image.width;
    final int height = image.height;
    
    // Y Plane (Luma)
    final int yRowStride = image.planes[0].bytesPerRow;
    final int? yPixelStride = image.planes[0].bytesPerPixel; // Usually 1

    // UV Planes (Chroma)
    final int uvRowStride = image.planes[1].bytesPerRow;
    final int? uvPixelStride = image.planes[1].bytesPerPixel;

    final img.Image processedImage = img.Image(width: width, height: height);

    for (int h = 0; h < height; h++) {
      final int uvRowStart = uvRowStride * (h >> 1);
      final int yRowStart = yRowStride * h;

      for (int w = 0; w < width; w++) {
        final int uvIndex = uvRowStart + (uvPixelStride! * (w >> 1));
        
        // Correctly calculate Y index using the row stride
        final int index = yRowStart + (w * (yPixelStride ?? 1));

        final y = image.planes[0].bytes[index];
        final u = image.planes[1].bytes[uvIndex];
        final v = image.planes[2].bytes[uvIndex];

        // Standard BT.601 conversion with clamping
        int r = (y + (1.370705 * (v - 128))).round();
        int g = (y - (0.337633 * (u - 128)) - (0.698001 * (v - 128))).round();
        int b = (y + (1.732446 * (u - 128))).round();

        // Clamp to 0-255
        if (r < 0) {
          r = 0;
        } else if (r > 255) {
          r = 255;
        }
        if (g < 0) {
          g = 0;
        } else if (g > 255) {
          g = 255;
        }
        if (b < 0) {
          b = 0;
        } else if (b > 255) {
          b = 255;
        }

        processedImage.setPixelRgb(w, h, r, g, b);
      }
    }
    return processedImage;
  }
}
