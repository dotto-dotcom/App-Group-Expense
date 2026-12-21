import 'package:flutter/material.dart';

/// [UserAvatar] hiển thị hình ảnh đại diện của người dùng.
/// Nếu chưa có ảnh [imageUrl], tự động tạo chữ cái đầu từ [name] hoặc icon mặc định.
class UserAvatar extends StatelessWidget {
  final String? imageUrl;
  final String? name;
  final double radius;
  final Color? backgroundColor;
  final Color? textColor;
  final bool showBorder;
  final Color? borderColor;

  const UserAvatar({
    super.key,
    this.imageUrl,
    this.name,
    this.radius = 20.0,
    this.backgroundColor,
    this.textColor,
    this.showBorder = false,
    this.borderColor,
  });

  String get _initials {
    if (name == null || name!.trim().isEmpty) return '?';
    final parts = name!.trim().split(' ');
    if (parts.length == 1) {
      return parts[0][0].toUpperCase();
    }
    return '${parts[0][0]}${parts[parts.length - 1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final defaultBg = backgroundColor ?? Theme.of(context).primaryColor.withAlpha(38);
    final defaultText = textColor ?? Theme.of(context).primaryColor;

    Widget avatarContent;
    if (imageUrl != null && imageUrl!.isNotEmpty) {
      avatarContent = CircleAvatar(
        radius: radius,
        backgroundImage: NetworkImage(imageUrl!),
        backgroundColor: defaultBg,
      );
    } else {
      avatarContent = CircleAvatar(
        radius: radius,
        backgroundColor: defaultBg,
        child: Text(
          _initials,
          style: TextStyle(
            fontSize: radius * 0.8,
            fontWeight: FontWeight.bold,
            color: defaultText,
          ),
        ),
      );
    }

    if (!showBorder) return avatarContent;

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: borderColor ?? Theme.of(context).primaryColor,
          width: 2,
        ),
      ),
      child: avatarContent,
    );
  }
}
