import 'package:flutter/material.dart';
import '../theme.dart';

// Крупное число с подписью, без рамки и значка.
class StatTile extends StatelessWidget {
  final String value;
  final String label;

  const StatTile({super.key, required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(color: context.c.muted)),
        ],
      );
}
