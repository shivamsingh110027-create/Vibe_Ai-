import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const VibeAIApp());
}

class VibeAIApp extends StatelessWidget {
  const VibeAIApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VibeAI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0A0A14),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF8B5CF6),
          secondary: Color(0xFF38BDF8),
          surface: Color(0xFF141426),
        ),
        sliderTheme: const SliderThemeData(
          activeTrackColor: Color(0xFF8B5CF6),
          inactiveTrackColor: Color(0xFF2B2B45),
          thumbColor: Color(0xFF38BDF8),
          overlayColor: Color(0x338B5CF6),
        ),
      ),
      home: const EditorHomePage(),
    );
  }
}

class VibeFilter {
  final String name;
  final List<double> matrix;
  final Color previewColor;

  const VibeFilter({
    required this.name,
    required this.matrix,
    required this.previewColor,
  });
}

const List<double> _identityMatrix = [
  1, 0, 0, 0, 0,
  0, 1, 0, 0, 0,
  0, 0, 1, 0, 0,
  0, 0, 0, 1, 0,
];

const List<VibeFilter> _filters = [
  VibeFilter(
    name: 'Original',
    previewColor: Color(0xFF64748B),
    matrix: _identityMatrix,
  ),
  VibeFilter
