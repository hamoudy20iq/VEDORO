import 'package:flutter/material.dart';

const vedoroPurple = Color(0xFF8B2BFA);
const vedoroPink = Color(0xFFEC28D7);
const vedoroInk = Color(0xFF10091F);

/// Shared VEDORO identity: gradient V ribbon, play mark and wordmark.
class VedoroBrand extends StatelessWidget {
  const VedoroBrand({super.key, this.markSize = 88, this.showWordmark = true, this.compact = false});
  final double markSize;
  final bool showWordmark;
  final bool compact;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: markSize,
        height: markSize,
        padding: EdgeInsets.all(markSize * .13),
        decoration: BoxDecoration(
          color: vedoroInk,
          borderRadius: BorderRadius.circular(markSize * .25),
          border: Border.all(color: vedoroPurple.withValues(alpha: .75), width: 1.4),
          boxShadow: [BoxShadow(color: vedoroPurple.withValues(alpha: .22), blurRadius: 22, spreadRadius: 1)],
        ),
        child: Stack(alignment: Alignment.center, children: [
          ShaderMask(
            shaderCallback: (bounds) => const LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [vedoroPink, vedoroPurple, Color(0xFFB56CFF)],
            ).createShader(bounds),
            child: Text('V', textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: markSize * .69,
                height: 1, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic)),
          ),
          Positioned(
            child: Icon(Icons.play_arrow_rounded, color: Colors.white,
              size: markSize * .30, shadows: const [Shadow(color: vedoroPink, blurRadius: 8)]),
          ),
        ]),
      ),
      if (showWordmark) ...[
        SizedBox(height: compact ? 7 : 11),
        ShaderMask(
          shaderCallback: (bounds) => const LinearGradient(
            colors: [Colors.white, Color(0xFFE6D7FF), Color(0xFFF0B8FF)],
          ).createShader(bounds),
          child: Text('VEDORO', style: TextStyle(color: Colors.white,
            fontSize: compact ? 22 : 30, fontWeight: FontWeight.w900, letterSpacing: 3.2)),
        ),
      ],
    ],
  );
}

class VedoroWatermark extends StatelessWidget {
  const VedoroWatermark({super.key, this.opacity = .62});
  final double opacity;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: opacity,
    child: DecoratedBox(
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: .28),
        borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white24)),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.play_arrow_rounded, size: 13, color: Color(0xFFE45AF0)),
          SizedBox(width: 2),
          Text('VEDORO', style: TextStyle(color: Colors.white, fontSize: 10,
            fontWeight: FontWeight.w900, letterSpacing: 1.1)),
        ]),
      ),
    ),
  );
}
