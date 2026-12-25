// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/course.dart';
import 'course_detail_dialog.dart';

class CourseCard extends StatelessWidget {
  final Course course;
  final int currentWeek;
  final bool isSubColumn;
  final List<Course> allClusterCourses;

  const CourseCard({
    super.key,
    required this.course,
    required this.currentWeek,
    this.isSubColumn = false,
    this.allClusterCourses = const [],
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isWide = MediaQuery.sizeOf(context).width >= 720;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final allowTwoLineRoom =
        !isSubColumn && course.stepCount >= 2 && textScale <= 1.2;
    final isCurrent = course.isActiveInWeek(currentWeek);
    final baseColor = course.themeColor;
    final hasOverlapping = allClusterCourses.length > 1;

    // 针对浅色/深色背景优化文字明度对比度，彻底解决桌面端亮黄/浅青色文字发虚难辨的问题
    final hsl = HSLColor.fromColor(baseColor);
    final highContrastBrandColor = isDark
        ? hsl.withLightness(hsl.lightness.clamp(0.78, 0.90)).toColor()
        : hsl
            .withLightness(hsl.lightness.clamp(0.18, 0.30))
            .withSaturation(hsl.saturation.clamp(0.55, 0.92))
            .toColor();

    // 非本周课程采用柔和低饱和度风格，本周课程结合高光描边融入液态玻璃环境光背景
    final cardBgColor = isCurrent
        ? baseColor.withValues(alpha: isDark ? 0.28 : 0.20)
        : (isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.white.withValues(alpha: 0.56));

    final borderColor = isCurrent
        ? baseColor.withValues(alpha: isDark ? 0.62 : 0.52)
        : (isDark
            ? Colors.white.withValues(alpha: 0.14)
            : Colors.grey.withValues(alpha: 0.28));

    final textColor = isCurrent
        ? highContrastBrandColor
        : (isDark ? Colors.grey[400]! : Colors.grey[700]!);

    final titleSize = isSubColumn ? (isWide ? 11.5 : 10.0) : (isWide ? 13.0 : 11.5);
    final roomSize = isSubColumn ? (isWide ? 10.0 : 8.5) : (isWide ? 11.0 : 9.5);
    final padVal = isSubColumn ? 3.5 : (isWide ? 7.0 : 5.0);

    return InkWell(
      onTap: () => CourseDetailDialog.show(
        context,
        course,
        currentWeek,
        allCourses: allClusterCourses.isNotEmpty ? allClusterCourses : [course],
      ),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        margin: EdgeInsets.all(isSubColumn ? 1.0 : 2.0),
        decoration: BoxDecoration(
          color: cardBgColor,
          gradient: isCurrent
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    baseColor.withValues(alpha: isDark ? 0.34 : 0.24),
                    baseColor.withValues(alpha: isDark ? 0.20 : 0.13),
                  ],
                )
              : null,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: borderColor,
            width: isCurrent ? 1.15 : 0.8,
          ),
          boxShadow: isCurrent
              ? [
                  BoxShadow(
                    color: baseColor.withValues(alpha: isDark ? 0.16 : 0.11),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isTightHeight = constraints.maxHeight < 66;
            final vPad = isTightHeight ? 2.5 : padVal;
            final showStatusBadge =
                (!isCurrent || isSubColumn) && constraints.maxHeight >= 70;

            return Stack(
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: padVal,
                    vertical: vPad,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.max,
                    children: [
                      // 课程名称（使用 Expanded 约束剩余高度，确保 300dp 窄屏 + 1.5x 字号缩放零溢出）
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(right: hasOverlapping ? 16.0 : 0.0),
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: Text(
                              course.name,
                              maxLines: isTightHeight ? 1 : (isSubColumn ? 2 : 3),
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: titleSize,
                                fontWeight: FontWeight.w600,
                                color: textColor,
                                height: 1.25,
                              ),
                            ),
                          ),
                        ),
                      ),

                      // 教室信息
                      if (course.room.isNotEmpty) ...[
                        SizedBox(height: isTightHeight ? 1 : 2),
                        Row(
                          crossAxisAlignment: allowTwoLineRoom
                              ? CrossAxisAlignment.start
                              : CrossAxisAlignment.center,
                          children: [
                            Padding(
                              padding: EdgeInsets.only(top: allowTwoLineRoom ? 1.5 : 0.0),
                              child: Icon(
                                Icons.location_on,
                                size: isSubColumn ? 9.5 : (isWide ? 12.0 : 10.5),
                                color: textColor.withValues(alpha: 0.82),
                              ),
                            ),
                            const SizedBox(width: 2),
                            Expanded(
                              child: Text(
                                course.room,
                                maxLines: allowTwoLineRoom ? 2 : 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: roomSize,
                                  color: textColor.withValues(alpha: 0.92),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],

                      // 状态标签（仅在非本周或真正冲突并列，且高度充裕时展示）
                      if (showStatusBadge && !isCurrent) ...[
                        const SizedBox(height: 1),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 3.5, vertical: 0.5),
                          decoration: BoxDecoration(
                            color: Colors.grey.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: Text(
                            '非本周',
                            style: TextStyle(
                              fontSize: isWide ? 9.0 : 7.5,
                              color: isDark ? Colors.grey[400] : Colors.grey[600],
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ] else if (showStatusBadge && isSubColumn) ...[
                        const SizedBox(height: 1),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 3.5, vertical: 0.5),
                          decoration: BoxDecoration(
                            color: baseColor.withValues(alpha: 0.20),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: Text(
                            '本周',
                            style: TextStyle(
                              fontSize: isWide ? 9.0 : 7.5,
                              color: textColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // 重叠/多课程角标 (例如: +1, +2, +4)
                if (hasOverlapping)
                  Positioned(
                    top: 3,
                    right: 3,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: (isCurrent
                                ? hsl.withLightness(hsl.lightness.clamp(0.28, 0.42)).toColor()
                                : (isDark ? const Color(0xFF546E7A) : const Color(0xFF616161)))
                            .withValues(alpha: 0.90),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.layers_rounded, size: 8.5, color: Colors.white),
                          const SizedBox(width: 1.5),
                          Text(
                            '+${allClusterCourses.length - 1}',
                            style: const TextStyle(
                              fontSize: 8.0,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              height: 1.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
