import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../config/theme.dart';

/// Cross-platform avatar widget supporting network URLs, base64 data URIs,
/// and graceful fallback initials/icons.
class AppAvatar extends StatelessWidget {
  final String? imageSource;
  final String fallbackName;
  final double size;
  final Color? backgroundColor;
  final Color? borderColor;
  final double borderWidth;

  const AppAvatar({
    super.key,
    this.imageSource,
    this.fallbackName = 'U',
    this.size = 48,
    this.backgroundColor,
    this.borderColor,
    this.borderWidth = 2,
  });

  Uint8List? _decodeDataUri(String src) {
    try {
      final commaIndex = src.indexOf(',');
      if (commaIndex == -1) return null;
      final base64Str = src.substring(commaIndex + 1);
      return base64Decode(base64Str);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? AppColors.primaryFixedDim;
    final trimmed = imageSource?.trim() ?? '';

    Widget imageWidget;
    if (trimmed.startsWith('data:image')) {
      final bytes = _decodeDataUri(trimmed);
      if (bytes != null) {
        imageWidget = Image.memory(
          bytes,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _fallbackWidget(bg),
        );
      } else {
        imageWidget = _fallbackWidget(bg);
      }
    } else if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      imageWidget = Image.network(
        trimmed,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fallbackWidget(bg),
      );
    } else {
      imageWidget = _fallbackWidget(bg);
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: bg,
        border: borderWidth > 0
            ? Border.all(
                color: borderColor ?? Colors.white,
                width: borderWidth,
              )
            : null,
      ),
      child: ClipOval(child: imageWidget),
    );
  }

  Widget _fallbackWidget(Color bg) {
    final initial = fallbackName.trim().isNotEmpty
        ? fallbackName.trim()[0].toUpperCase()
        : 'U';
    return Container(
      width: size,
      height: size,
      color: bg,
      alignment: Alignment.center,
      child: fallbackName.trim().isNotEmpty
          ? Text(
              initial,
              style: TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w800,
                fontSize: size * 0.4,
              ),
            )
          : Icon(Icons.person, size: size * 0.55, color: AppColors.primary),
    );
  }
}

