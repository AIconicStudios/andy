import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'lens_engine.dart';
import 'theme.dart';

/// The back camera, shared by the memory lens and the food scanner.
/// Releases the camera when the app goes to the background.
class LensCamera extends ChangeNotifier with WidgetsBindingObserver {
  LensCamera() {
    WidgetsBinding.instance.addObserver(this);
  }

  CameraController? controller;
  String? problem;
  bool busy = false;
  bool _disposed = false;

  bool get ready => controller?.value.isInitialized ?? false;

  Future<void> start() async {
    if (kIsWeb) {
      problem = 'The camera needs the phone app. It is not available in this preview.';
      _notify();
      return;
    }
    try {
      await lens.init();
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw CameraException('none', 'No camera found');
      final back = cameras.firstWhere(
          (c) => c.lensDirection == CameraLensDirection.back,
          orElse: () => cameras.first);
      final c = CameraController(back, ResolutionPreset.high,
          enableAudio: false);
      await c.initialize();
      if (_disposed) {
        await c.dispose();
        return;
      }
      controller = c;
      problem = null;
    } on CameraException catch (e) {
      problem = e.code.contains('ccessDenied')
          ? 'Andy needs camera permission. Allow it in your phone settings.'
          : 'Could not open the camera. ${e.description ?? ''}';
    } catch (_) {
      problem = 'Could not open the camera.';
    }
    _notify();
  }

  /// Takes a photo and reads it. Returns null if the camera is not ready or
  /// already busy. The photo file is deleted afterwards; the sighting keeps
  /// a small copy.
  Future<Sighting?> look() async {
    final c = controller;
    if (c == null || !c.value.isInitialized || busy) return null;
    busy = true;
    _notify();
    String? path;
    try {
      final shot = await c.takePicture();
      path = shot.path;
      return await lens.look(path);
    } catch (_) {
      return null;
    } finally {
      if (path != null) {
        try {
          await File(path).delete();
        } catch (_) {}
      }
      busy = false;
      _notify();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      final c = controller;
      controller = null;
      c?.dispose();
      _notify();
    } else if (state == AppLifecycleState.resumed && controller == null) {
      start();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    controller?.dispose();
    super.dispose();
  }
}

/// Full-screen camera preview, or why there is none.
class CameraBackdrop extends StatelessWidget {
  const CameraBackdrop({super.key, required this.camera});
  final LensCamera camera;

  @override
  Widget build(BuildContext context) {
    final c = camera.controller;
    if (c != null && c.value.isInitialized) {
      return FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: c.value.previewSize!.height,
          height: c.value.previewSize!.width,
          child: CameraPreview(c),
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: camera.problem == null
            ? const CircularProgressIndicator(color: Colors.white)
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.videocam_off_rounded,
                      color: Colors.white54, size: 48),
                  const SizedBox(height: 16),
                  Text(camera.problem!,
                      textAlign: TextAlign.center,
                      style:
                          const TextStyle(color: Colors.white, fontSize: 16)),
                ],
              ),
      ),
    );
  }
}

/// Snap: Andy checks when you tap. Live: he keeps checking while you point.
class LensModeToggle extends StatelessWidget {
  const LensModeToggle({super.key, required this.live, required this.onChanged});
  final bool live;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget part(String text, IconData icon, bool on) => Expanded(
          child: Semantics(
            button: true,
            selected: live == on,
            label: '$text mode',
            child: GestureDetector(
              onTap: () => onChanged(on),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: live == on ? AndyColors.brand : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 16, color: Colors.white),
                    const SizedBox(width: 6),
                    Text(text,
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
          ),
        );
    return Container(
      width: 170,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
          color: Colors.black54, borderRadius: BorderRadius.circular(23)),
      child: Row(
        children: [
          part('Snap', Icons.camera_alt_rounded, false),
          part('Live', Icons.radar_rounded, true),
        ],
      ),
    );
  }
}

/// Runs [scan] over and over while [active] says so, with a pause between
/// looks. Used for live mode.
class LiveLoop {
  LiveLoop(this.scan, this.active);
  final Future<void> Function() scan;
  final bool Function() active;
  int _run = 0;
  bool _running = false;

  /// Starts the loop unless it is already going.
  void start() {
    if (_running) return;
    _running = true;
    final run = ++_run;
    () async {
      try {
        while (run == _run && active()) {
          await scan();
          await Future<void>.delayed(const Duration(milliseconds: 700));
        }
      } finally {
        if (run == _run) _running = false;
      }
    }();
  }

  void stop() {
    _run++;
    _running = false;
  }
}

/// The round shutter button.
class ShutterButton extends StatelessWidget {
  const ShutterButton(
      {super.key, required this.busy, required this.onTap, required this.icon, required this.label});
  final bool busy;
  final VoidCallback onTap;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 4),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: AndyColors.gradient.sublist(0, 2),
              ),
            ),
            child: busy
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 3),
                  )
                : Icon(icon, color: Colors.white, size: 36),
          ),
        ),
      );
}

/// A rounded caption pill over the camera.
class CameraCaption extends StatelessWidget {
  const CameraCaption(this.text, {super.key, this.live = false});
  final String text;
  final bool live;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
            color: Colors.black54, borderRadius: BorderRadius.circular(20)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (live) ...[
              const _Pulse(),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
}

class _Pulse extends StatefulWidget {
  const _Pulse();

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: 0.3, end: 1.0).animate(_c),
        child: Container(
          width: 10,
          height: 10,
          decoration: const BoxDecoration(
              color: Color(0xFF4ADE80), shape: BoxShape.circle),
        ),
      );
}
