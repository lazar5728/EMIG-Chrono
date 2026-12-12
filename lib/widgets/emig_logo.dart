import 'package:flutter/material.dart';

class EmigLogo extends StatelessWidget {
  const EmigLogo({
    super.key,
    this.size = 46,
    this.background,
    this.padding = 5,
  });

  final double size;
  final Color? background;
  final double padding;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(padding),
    decoration: BoxDecoration(
      color: background ?? Colors.transparent,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Image.asset(
      'assets/images/emig_logo.png',
      fit: BoxFit.contain,
      semanticLabel: 'Logo EMIG',
    ),
  );
}
