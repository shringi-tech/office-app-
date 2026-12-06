import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

class ShimmerLoader extends StatelessWidget {
  final double width;
  final double height;
  final double borderRadius;
  final EdgeInsetsGeometry? margin;

  const ShimmerLoader({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = 8.0,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: margin,
      child: Shimmer.fromColors(
        baseColor: isDark ? Colors.grey[800]! : Colors.grey[300]!,
        highlightColor: isDark ? Colors.grey[700]! : Colors.grey[100]!,
        child: Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        ),
      ),
    );
  }

  static Widget feedSkeleton() {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 3,
      itemBuilder: (context, index) {
        return Card(
          margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const ShimmerLoader(width: 40, height: 40, borderRadius: 20),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const ShimmerLoader(width: 120, height: 14),
                        const SizedBox(width: 6),
                        const ShimmerLoader(width: 80, height: 10),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const ShimmerLoader(width: double.infinity, height: 16),
                const SizedBox(height: 8),
                const ShimmerLoader(width: 200, height: 16),
                const SizedBox(height: 16),
                const ShimmerLoader(width: double.infinity, height: 180, borderRadius: 12),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const ShimmerLoader(width: 60, height: 24, borderRadius: 12),
                    const ShimmerLoader(width: 60, height: 24, borderRadius: 12),
                    const ShimmerLoader(width: 60, height: 24, borderRadius: 12),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static Widget listSkeleton() {
    return ListView.builder(
      itemCount: 6,
      itemBuilder: (context, index) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
          child: Row(
            children: [
              const ShimmerLoader(width: 50, height: 50, borderRadius: 25),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ShimmerLoader(width: 150, height: 16),
                    const SizedBox(height: 8),
                    const ShimmerLoader(width: 250, height: 12),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
