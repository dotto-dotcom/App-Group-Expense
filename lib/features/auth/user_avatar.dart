import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../models/app_user.dart';

class UserAvatar extends StatelessWidget {
  final AppUser? user;
  final String fallbackName;
  final double radius;

  const UserAvatar({
    super.key,
    required this.user,
    this.fallbackName = '',
    this.radius = 20,
  });

  @override
  Widget build(BuildContext context) {
    final bytes = _decode(user?.avatarBase64);
    if (bytes != null) {
      return CircleAvatar(
        radius: radius,
        backgroundImage: MemoryImage(bytes),
      );
    }
    final initial = user?.initial ??
        (fallbackName.isNotEmpty ? fallbackName[0].toUpperCase() : '?');
    return CircleAvatar(
      radius: radius,
      child: Text(initial, style: TextStyle(fontSize: radius * 0.8)),
    );
  }

  static Uint8List? _decode(String? data) {
    if (data == null || data.isEmpty) return null;
    try {
      return base64Decode(data);
    } on FormatException {
      return null;
    }
  }
}
