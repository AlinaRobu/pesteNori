import 'package:flutter/material.dart';

class ProfilePicture extends StatelessWidget {
  final String? imageUrl;
  final AssetImage? image;
  final double radius;
  final VoidCallback? onTap;

  const ProfilePicture({
    super.key,
    this.imageUrl,
    this.image,
    this.radius = 60,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final photo = imageUrl?.isNotEmpty == true ? NetworkImage(imageUrl!) : null;

    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          CircleAvatar(
            radius: radius,
            backgroundColor: const Color.fromARGB(255, 238, 238, 238),
            foregroundImage: photo,
            // Leave the local avatar visible if the download fails.
            onForegroundImageError: photo == null ? null : (_, _) {},
            backgroundImage: image,
            child: image == null
                ? Icon(
                    Icons.person,
                    size: radius,
                    color: const Color.fromARGB(255, 158, 158, 158),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}
