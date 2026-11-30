import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';


/// Step 24: scan the QR tag on a unit.
/// The QR code holds only the serial number, e.g. EXT-P1-0001.
/// Closes with the serial (or [typeInstead]); the caller opens the page.
class ScanUnitScreen extends StatefulWidget {
  const ScanUnitScreen({super.key});

  /// Result meaning "show the type-the-serial dialog instead".
  static const typeInstead = '__type__';

  @override
  State<ScanUnitScreen> createState() => _ScanUnitScreenState();
}

class _ScanUnitScreenState extends State<ScanUnitScreen> {
  final _controller = MobileScannerController();
  bool _found = false; // use only the first code seen

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_found) return;
    for (final code in capture.barcodes) {
      final serial = code.rawValue?.trim().toUpperCase() ?? '';
      if (serial.isEmpty) continue;
      _found = true;
      await _controller.stop(); // stop the camera before leaving
      if (mounted) context.pop(serial);
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Scan QR tag'),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'Camera is not available.\n${error.errorCode.name}\n\n'
                  'Allow camera access, or type the serial instead.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
          // Square guide in the middle
          Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 3),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 32,
            child: Column(
              children: [
                const Text(
                  'Point the camera at the QR tag on the unit.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontSize: 15),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white),
                    backgroundColor: Colors.black45,
                  ),
                  onPressed: () => context.pop(ScanUnitScreen.typeInstead),
                  icon: const Icon(Icons.keyboard),
                  label: const Text('Type the serial instead'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
