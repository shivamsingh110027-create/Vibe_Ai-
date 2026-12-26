import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';

void main() {
  runApp(const VibeAIApp());
}

class VibeAIApp extends StatelessWidget {
  const VibeAIApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'VibeAI',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF07040E),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFA855F7),
          secondary: Color(0xFF38BDF8),
          surface: Color(0xFF120D21),
        ),
      ),
      home: const EditorScreen(),
    );
  }
}

class FilterOption {
  final String name;
  final List<double> matrix;
  const FilterOption(this.name, this.matrix);
}

const List<double> kIdentityMatrix = [
  1, 0, 0, 0, 0,
  0, 1, 0, 0, 0,
  0, 0, 1, 0, 0,
  0, 0, 0, 1, 0,
];

const List<FilterOption> kFilters = [
  FilterOption('Original', kIdentityMatrix),
  FilterOption('Modern Movie', [
    0.96, 0.04, 0.00, 0,  4,
    0.02, 0.96, 0.02, 0,  2,
    0.00, 0.04, 0.92, 0, -2,
    0,    0,    0,    1,  0,
  ]),
  FilterOption('Vibrant', [
    1.28, -0.22, -0.04, 0, -8,
   -0.08,  1.18, -0.06, 0, -8,
   -0.08, -0.20,  1.32, 0, -6,
    0,     0,     0,    1,  0,
  ]),
  FilterOption('Pastel', [
    0.70, 0.20, 0.04, 0, 22,
    0.08, 0.78, 0.08, 0, 20,
    0.08, 0.20, 0.68, 0, 24,
    0,    0,    0,    1,  0,
  ]),
  FilterOption('B&W', [
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0,      0,      0,      1, 0,
  ]),
  FilterOption('Retro Film', [
    0.90, 0.16, 0.04, 0, 14,
    0.06, 0.86, 0.08, 0,  8,
    0.04, 0.14, 0.68, 0, -4,
    0,    0,    0,    1,  0,
  ]),
  FilterOption('Golden Hour', [
    1.12, 0.06, 0.00, 0,  16,
    0.04, 1.02, 0.00, 0,   6,
    0.00, 0.02, 0.78, 0, -10,
    0,    0,    0,    1,   0,
  ]),
  FilterOption('Cool Night', [
    0.84, 0.00, 0.08, 0, -12,
    0.02, 0.96, 0.08, 0,  -4,
    0.06, 0.10, 1.24, 0,  16,
    0,    0,    0,    1,   0,
  ]),
  FilterOption('Fade Matte', [
    0.86, 0.04, 0.04, 0, 20,
    0.04, 0.86, 0.04, 0, 18,
    0.04, 0.04, 0.84, 0, 20,
    0,    0,    0,    1,  0,
  ]),
];

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  final ImagePicker _picker = ImagePicker();
  final GlobalKey _repaintKey = GlobalKey();

  File? _image;
  int _selectedFilterIndex = 1;
  double _intensity = 1.0;
  double _brightness = 0.0;
  double _contrast = 1.0;
  double _saturation = 1.0;
  int _rotationTurns = 0;
  bool _flipH = false;
  bool _comparing = false;
  bool _saving = false;
  int _activeTab = 0;

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: const Color(0xFF1B1430),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    final XFile? picked = await _picker.pickImage(source: source);
    if (picked != null) {
      setState(() {
        _image = File(picked.path);
        _rotationTurns = 0;
        _flipH = false;
        _selectedFilterIndex = 1;
        _intensity = 1.0;
        _brightness = 0.0;
        _contrast = 1.0;
        _saturation = 1.0;
        _comparing = false;
      });
    }
  }

  Future<void> _cropImage() async {
    if (_image == null) return;
    final CroppedFile? cropped = await ImageCropper().cropImage(
      sourcePath: _image!.path,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Crop Photo',
          toolbarColor: const Color(0xFF07040E),
          toolbarWidgetColor: Colors.white,
          activeControlsWidgetColor: const Color(0xFFA855F7),
          lockAspectRatio: false,
        ),
        IOSUiSettings(title: 'Crop Photo'),
      ],
    );
    if (cropped != null) {
      setState(() {
        _image = File(cropped.path);
        _rotationTurns = 0;
      });
    }
  }

  Future<void> _saveToGallery() async {
    if (_image == null || _saving) return;
    setState(() => _saving = true);
    try {
      final hasAccess = await Gal.hasAccess();
      if (!hasAccess) {
        await Gal.requestAccess();
      }
      final boundary =
          _repaintKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        _showSnack('Photo ready nahi hai');
        return;
      }
      final ui.Image img = await boundary.toImage(pixelRatio: 2.5);
      final ByteData? byteData =
          await img.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        _showSnack('Save karne mein error aaya');
        return;
      }
      await Gal.putImageBytes(
        byteData.buffer.asUint8List(),
        name: 'vibeai_${DateTime.now().millisecondsSinceEpoch}',
      );
      _showSnack('Photo Gallery mein save ho gayi!');
    } catch (e) {
      _showSnack('Save failed: permission check karein');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  List<double> _blendedFilterMatrix(List<double> target, double t) {
    return List<double>.generate(
      20,
      (i) => kIdentityMatrix[i] + (target[i] - kIdentityMatrix[i]) * t,
    );
  }

  List<double> _brightnessContrastMatrix(double b, double c) {
    final double translate = 128.0 * (1.0 - c) + b;
    return [
      c, 0, 0, 0, translate,
      0, c, 0, 0, translate,
      0, 0, c, 0, translate,
      0, 0, 0, 1, 0,
    ];
  }

  List<double> _saturationMatrix(double s) {
    final double inv = 1.0 - s;
    const double r = 0.2126, g = 0.7152, b = 0.0722;
    return [
      inv * r + s, inv * g,     inv * b,     0, 0,
      inv * r,     inv * g + s, inv * b,     0, 0,
      inv * r,     inv * g,     inv * b + s, 0, 0,
      0,           0,           0,           1, 0,
    ];
  }

  void _resetAll() {
    setState(() {
      _selectedFilterIndex = 0;
      _intensity = 1.0;
      _brightness = 0.0;
      _contrast = 1.0;
      _saturation = 1.0;
      _rotationTurns = 0;
      _flipH = false;
      _comparing = false;
    });
    _showSnack('Saari edits reset ho gayin');
  }

  @override
  Widget build(BuildContext context) {
    final activeFilter = kFilters[_selectedFilterIndex];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF120D21),
        elevation: 0,
        title: RichText(
          text: const TextSpan(
            style: TextStyle(fontSize: 20),
            children: [
              TextSpan(
                text: 'Vibe',
                style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
              ),
              TextSpan(
                text: 'AI',
                style: TextStyle(fontWeight: FontWeight.w300, color: Color(0xFF38BDF8)),
              ),
            ],
          ),
        ),
        actions: [
          if (_image != null) ...[
            IconButton(
              tooltip: 'Before / After',
              icon: Icon(
                Icons.compare,
                color: _comparing ? const Color(0xFF38BDF8) : Colors.white70,
              ),
              onPressed: () => setState(() => _comparing = !_comparing),
            ),
            IconButton(
              tooltip: 'Reset',
              icon: const Icon(Icons.restart_alt, color: Colors.white70),
              onPressed: _resetAll,
            ),
            Padding(
              padding: const EdgeInsets.only(right: 10, top: 8, bottom: 8),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFA855F7),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: _saving ? null : _saveToGallery,
                icon: _saving
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.download, size: 16),
                label: const Text('Save', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xFF0E091B),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: const Color(0xFFA855F7).withValues(alpha: 0.3),
                  ),
                ),
                child: _image == null
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.auto_awesome,
                            size: 52,
                            color: Color(0xFFA855F7),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Edit karne ke liye photo chunein',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              ElevatedButton.icon(
                                onPressed: () => _pickImage(ImageSource.gallery),
                                icon: const Icon(Icons.photo_library),
                                label: const Text('Gallery'),
                              ),
                              const SizedBox(width: 12),
                              OutlinedButton.icon(
                                onPressed: () => _pickImage(ImageSource.camera),
                                icon: const Icon(Icons.camera_alt),
                                label: const Text('Camera'),
                              ),
                            ],
                          ),
                        ],
                      )
                    : GestureDetector(
                        onLongPressStart: (_) => setState(() => _comparing = true),
                        onLongPressEnd: (_) => setState(() => _comparing = false),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: RepaintBoundary(
                                key: _repaintKey,
                                child: Transform(
                                  alignment: Alignment.center,
                                  transform: Matrix4.identity()
                                    ..scale(_flipH ? -1.0 : 1.0, 1.0),
                                  child: RotatedBox(
                                    quarterTurns: _rotationTurns,
                                    child: _comparing
                                        ? Image.file(_image!, fit: BoxFit.contain)
                                        : ColorFiltered(
                                            colorFilter: ColorFilter.matrix(
                                              _saturationMatrix(_saturation),
                                            ),
                                            child: ColorFiltered(
                                              colorFilter: ColorFilter.matrix(
                                                _brightnessContrastMatrix(
                                                  _brightness,
                                                  _contrast,
                                                ),
                                              ),
                                              child: ColorFiltered(
                                                colorFilter: ColorFilter.matrix(
                                                  _blendedFilterMatrix(
                                                    activeFilter.matrix,
                                                    _intensity,
                                                  ),
                                                ),
                                                child: Image.file(
                                                  _image!,
                                                  fit: BoxFit.contain,
                                                ),
                                              ),
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                            ),
                            if (_comparing)
                              Positioned(
                                top: 10,
                                left: 10,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.72),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Text(
                                    'BEFORE',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                ),
                              ),
                            Positioned(
                              top: 10,
                              right: 10,
                              child: IconButton.filledTonal(
                                icon: const Icon(Icons.add_photo_alternate, size: 18),
                                onPressed: () => _pickImage(ImageSource.gallery),
                                tooltip: 'Nayi photo',
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
          ),
          if (_image != null)
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
              decoration: const BoxDecoration(
                color: Color(0xFF120D21),
                border: Border(top: BorderSide(color: Colors.white12)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_activeTab == 0) _buildFiltersPanel(),
                  if (_activeTab == 1) _buildAdjustPanel(),
                  if (_activeTab == 2) _buildCropPanel(),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _navItem(0, Icons.auto_awesome_mosaic, 'Filters (8)'),
                      _navItem(1, Icons.tune, 'Adjust'),
                      _navItem(2, Icons.crop_rotate, 'Crop & Rotate'),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFiltersPanel() {
    return Column(
      children: [
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: kFilters.length,
            separatorBuilder: (context, index) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final selected = index == _selectedFilterIndex;
              return ChoiceChip(
                label: Text(kFilters[index].name),
                selected: selected,
                selectedColor: const Color(0xFFA855F7),
                backgroundColor: const Color(0xFF1B1430),
                labelStyle: TextStyle(
                  color: selected ? Colors.white : Colors.white70,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) => setState(() => _selectedFilterIndex = index),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Text('Intensity', style: TextStyle(fontSize: 12, color: Colors.white70)),
            Expanded(
              child: Slider(
                value: _intensity,
                min: 0.0,
                max: 1.0,
                onChanged: (v) => setState(() => _intensity = v),
              ),
            ),
            SizedBox(
              width: 38,
              child: Text(
                '${(_intensity * 100).round()}%',
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAdjustPanel() {
    return Column(
      children: [
        _sliderRow('Brightness', _brightness, -50, 50,
            (v) => setState(() => _brightness = v), '${_brightness.round()}'),
        _sliderRow('Contrast', _contrast, 0.5, 1.6,
            (v) => setState(() => _contrast = v), '${(_contrast * 100).round()}%'),
        _sliderRow('Saturation', _saturation, 0.0, 2.0,
            (v) => setState(() => _saturation = v), '${(_saturation * 100).round()}%'),
      ],
    );
  }

  Widget _sliderRow(String label, double value, double min, double max,
      ValueChanged<double> onChanged, String readout) {
    return Row(
      children: [
        SizedBox(
          width: 72,
          child: Text(label, style: const TextStyle(fontSize: 12, color: Colors.white70)),
        ),
        Expanded(
          child: Slider(value: value, min: min, max: max, onChanged: onChanged),
        ),
        SizedBox(
          width: 40,
          child: Text(
            readout,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  Widget _buildCropPanel() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _cropImage,
              icon: const Icon(Icons.crop),
              label: const Text('Crop'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () =>
                  setState(() => _rotationTurns = (_rotationTurns + 1) % 4),
              icon: const Icon(Icons.rotate_right),
              label: const Text('Rotate'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => setState(() => _flipH = !_flipH),
              icon: const Icon(Icons.flip),
              label: const Text('Flip'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _navItem(int index, IconData icon, String label) {
    final active = _activeTab == index;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => setState(() => _activeTab = index),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: active ? const Color(0xFF38BDF8) : Colors.white54),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: active ? Colors.white : Colors.white54,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
