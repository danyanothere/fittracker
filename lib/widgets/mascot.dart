import 'package:flutter/material.dart';
import '../theme.dart';

enum MascotPose { hello, strong, rest, record, match, offline, login }

// Макс, маскот. Появляется только там, где есть что сказать: вход, отдых, матч,
// готовая тренировка, пустой дневник, нет сети.
class Mascot extends StatelessWidget {
  final MascotPose pose;
  final double? height;
  const Mascot(this.pose, {super.key, this.height});

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/mascot/${pose.name}.webp',
        height: height,
        fit: BoxFit.contain,
        alignment: Alignment.bottomCenter,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
      );
}

// Маленький портрет Макса и его реплика по делу.
class MaxSays extends StatelessWidget {
  final String text;
  const MaxSays(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(
            width: 60,
            height: 60,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: context.c.high, shape: BoxShape.circle),
            child: Image.asset('assets/mascot/face.webp',
                filterQuality: FilterQuality.medium, excludeFromSemantics: true),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Макс',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(color: context.c.accent)),
                Text(text),
              ],
            ),
          ),
        ],
      );
}
