import 'dart:async';
import 'dart:convert';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:permission_handler/permission_handler.dart';

import '../core/domain.dart';
import 'cache_native.dart' if (dart.library.js_interop) 'cache_web.dart';

enum CameraStatus { starting, live, denied, blocked, missing, failed, stopped }

/// Strip EXIF (including GPS), correct orientation, shrink and encode off the UI isolate.
String preparePhoto(Uint8List bytes) {
  // Both CameraX and camera_web supply JPEG. Avoid probing every image
  // decoder for truncated or unsupported captures.
  if (bytes.length < 16 || bytes[0] != 0xff || bytes[1] != 0xd8) {
    throw const ArcadeError('bad_image');
  }
  img.Image? decoded;
  try {
    decoded = img.decodeJpg(bytes);
  } catch (_) {
    throw const ArcadeError('bad_image');
  }
  if (decoded == null) throw const ArcadeError('bad_image');
  var image = img.bakeOrientation(decoded);
  if (image.width > 960 || image.height > 960) {
    image = image.width > image.height
        ? img.copyResize(
            image,
            width: 960,
            interpolation: img.Interpolation.average,
          )
        : img.copyResize(
            image,
            height: 960,
            interpolation: img.Interpolation.average,
          );
  }
  final pixels = image.getBytes(order: img.ChannelOrder.rgb);
  final clean = img.Image.fromBytes(
    width: image.width,
    height: image.height,
    bytes: pixels.buffer,
    bytesOffset: pixels.offsetInBytes,
    numChannels: 3,
  );
  return base64Encode(img.encodeJpg(clean, quality: 86));
}

abstract class Lens extends ChangeNotifier {
  CameraStatus get status;
  bool get canFlip;
  Widget view();
  Future<void> start();
  Future<void> flip();
  Future<void> stop();
  Future<String> capture();
}

class CameraLens extends Lens {
  CameraLens({required this.front});
  bool front;
  bool _disposed = false;
  bool _taking = false;
  int _version = 0;
  CameraController? _controller;
  CameraStatus _status = CameraStatus.stopped;
  Future<void> _queue = Future.value();
  List<CameraDescription> _devices = [];

  @override
  CameraStatus get status => _status;
  @override
  bool get canFlip => _devices.length > 1;
  @override
  Widget view() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const SizedBox();
    }
    final size = controller.value.previewSize!;
    if (kIsWeb) {
      return Center(
        child: AspectRatio(
          aspectRatio: size.aspectRatio,
          child: controller.buildPreview(),
        ),
      );
    }
    // Show the full camera frame so no unseen edges end up in the submitted shot.
    return Center(child: CameraPreview(controller));
  }

  void _change(CameraStatus status) {
    if (_disposed) return;
    _status = status;
    notifyListeners();
  }

  Future<void> _release() async {
    final old = _controller;
    _controller = null;
    if (old != null) {
      old.removeListener(_onCameraChanged);
      try {
        await old.dispose();
      } catch (_) {
        // The OS can detach a camera during permission and lifecycle changes.
        // Keep the serial queue usable for a fresh controller on resume.
      }
    }
  }

  void _onCameraChanged() {
    if (_controller?.value.hasError == true && _status == CameraStatus.live) {
      _change(CameraStatus.failed);
    }
  }

  @override
  Future<void> start() {
    if (_disposed) return Future.value();
    final token = ++_version;
    _change(CameraStatus.starting);
    _queue = _queue.then((_) => _open(token));
    return _queue;
  }

  Future<void> _open(int token) async {
    if (token != _version) return;
    await _release();
    try {
      if (!kIsWeb) {
        final permission = await Permission.camera.request();
        if (token != _version) return;
        if (!permission.isGranted) {
          _change(
            permission.isPermanentlyDenied || permission.isRestricted
                ? CameraStatus.blocked
                : CameraStatus.denied,
          );
          return;
        }
        try {
          await sweepCaptures();
        } catch (_) {
          /* No cached captures to clean. */
        }
      }
      _devices = await availableCameras();
      if (token != _version) return;
      if (_devices.isEmpty) {
        _change(CameraStatus.missing);
        return;
      }
      final direction = front
          ? CameraLensDirection.front
          : CameraLensDirection.back;
      final selected =
          _devices.where((d) => d.lensDirection == direction).firstOrNull ??
          _devices.first;
      final controller = CameraController(
        selected,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      _controller = controller;
      await controller.initialize().timeout(const Duration(seconds: 15));
      if (token != _version) {
        await _release();
        return;
      }
      if (!kIsWeb) {
        try {
          await controller.setFlashMode(FlashMode.off);
        } on CameraException {
          /* No flash. */
        }
        try {
          await controller.lockCaptureOrientation(DeviceOrientation.portraitUp);
        } on CameraException {
          /* EXIF is still handled before upload. */
        }
      }
      if (token != _version) {
        await _release();
        return;
      }
      controller.addListener(_onCameraChanged);
      _change(CameraStatus.live);
    } catch (error) {
      await _release();
      if (token != _version) return;
      final denied =
          error is CameraException &&
          (error.code.toLowerCase().contains('denied') ||
              error.code.toLowerCase().contains('permission'));
      _change(denied ? CameraStatus.denied : CameraStatus.failed);
    }
  }

  @override
  Future<void> flip() {
    if (_taking) return Future.value();
    front = !front;
    return start();
  }

  @override
  Future<void> stop() {
    _version++;
    _change(CameraStatus.stopped);
    _queue = _queue.then((_) => _release());
    return _queue;
  }

  @override
  Future<String> capture() async {
    final controller = _controller;
    if (_taking || _status != CameraStatus.live || controller == null) {
      throw const ArcadeError('camera');
    }
    _taking = true;
    try {
      final picture = await controller.takePicture();
      late Uint8List raw;
      try {
        raw = await picture.readAsBytes();
      } finally {
        await discardCapture(picture.path);
      }
      return await compute(preparePhoto, raw, debugLabel: 'camera JPEG');
    } on ArcadeError {
      rethrow;
    } catch (_) {
      throw const ArcadeError('camera');
    } finally {
      _taking = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(stop());
    super.dispose();
  }
}
