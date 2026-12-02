import 'package:flutter/material.dart';
import '../models/course.dart';
import '../models/schedule.dart';
import '../utils/app_modal_sheet.dart';
import 'course_detail_sheet.dart';
import 'dart:math' as math;
import '../utils/app_colors.dart';

const double _cellHeight = 68.0;
const double _denseCellHeight = 84.0;
const double _minimumCompactCellHeight = 52.0;
const double _sectionLabelWidth = 44.0;
const double _courseCardInset = 2.0;
const double _denseCourseCardInset = 1.0;

class ScheduleGrid extends StatefulWidget {
  final List<Course> courses;
  final List<Course>? allCourses;
  final bool showNonCurrentWeekCourses;
  final bool isCurrentWeek;
  final VoidCallback onCourseDeleted;
  final VoidCallback onCourseEdited;
  final int totalWeeks;
  final int dailySections;
  final int weekNumber;
  final int currentWeek;
  final DateTime? semesterStart;
  final List<String> sectionStartTimes;
  final int sectionDuration;

  const ScheduleGrid({
    super.key,
    required this.courses,
    this.allCourses,
    this.showNonCurrentWeekCourses = true,
    required this.isCurrentWeek,
    required this.onCourseDeleted,
    required this.onCourseEdited,
    required this.totalWeeks,
    required this.weekNumber,
    required this.currentWeek,
    required this.sectionStartTimes,
    required this.sectionDuration,
    this.dailySections = 12,
    this.semesterStart,
  });

  @override
  State<ScheduleGrid> createState() => _ScheduleGridState();
}

class _ScheduleGridState extends State<ScheduleGrid> {
  @override
  void initState() {
    super.initState();
    PaintingBinding.instance.systemFonts.addListener(_onFontsChanged);
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_onFontsChanged);
    super.dispose();
  }

  void _onFontsChanged() {
    // 网页端可能在首次布局后才加载中文备用字体，字体变化时重新测量。
    setState(() {});
  }

  String _getStartTime(int section) =>
      Schedule.sectionStartTimeAt(widget.sectionStartTimes, section);

  String _getEndTime(int section) =>
      Schedule.calcEndTime(_getStartTime(section), widget.sectionDuration);

  /// 推算该周周一日期
  /// 优先用学期开始日期计算（准确且不受学期结束影响），
  /// 否则回退到用当前周与今日推算。
  DateTime _getWeekMonday() {
    if (widget.semesterStart != null) {
      return DateTime(
        widget.semesterStart!.year,
        widget.semesterStart!.month,
        widget.semesterStart!.day,
      ).add(Duration(days: (widget.weekNumber - 1) * 7));
    }
    // 学期未设置：把本周一当作第 1 周的起点来推算各周日期
    // （此时 currentWeek 为 -1，不能参与计算）
    final now = DateTime.now();
    final todayMonday = now.subtract(Duration(days: now.weekday - 1));
    return todayMonday.add(Duration(days: (widget.weekNumber - 1) * 7));
  }

  /// 计算本周实际需要显示的天数（周末有课才显示）
  /// 如果开启了显示非本周课程且传入了全部课程，若任意周在周末有课也展开周末
  int _getVisibleDays() {
    final listToCheck =
        (widget.showNonCurrentWeekCourses && widget.allCourses != null)
        ? widget.allCourses!
        : widget.courses;
    final hasWeekend = listToCheck.any(
      (c) => c.weeks.isNotEmpty && c.dayOfWeek >= 6,
    );
    return hasWeekend ? 7 : 5;
  }

  void _showCourseDetail(Course course) {
    showAppModalSheet(
      context,
      builder: (_) => CourseDetailSheet(
        course: course,
        onDeleted: widget.onCourseDeleted,
        onEdited: widget.onCourseEdited,
        totalWeeks: widget.totalWeeks,
        sectionStartTimes: widget.sectionStartTimes,
        sectionDuration: widget.sectionDuration,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final todayWeekday = DateTime.now().weekday;
    final weekMonday = _getWeekMonday();
    final visibleDays = _getVisibleDays();
    final allList = widget.allCourses ?? widget.courses;

    // 本页课程已按周分组，只需校验周次，避免每次构建时重扫全部课程。
    final currentWeekCourses = widget.courses
        .where((c) => c.weeks.contains(widget.weekNumber))
        .toList();
    final currentCoursesByDay = <int, List<Course>>{
      for (var day = 1; day <= visibleDays; day++) day: <Course>[],
    };
    for (final course in currentWeekCourses) {
      currentCoursesByDay[course.dayOfWeek]?.add(course);
    }

    // 按天归类并筛选非本周课程（空位且优先展示距离当前查看周最近的课程）
    final otherCoursesByDay = <int, List<Course>>{
      for (var day = 1; day <= visibleDays; day++) day: <Course>[],
    };

    if (widget.showNonCurrentWeekCourses) {
      final otherWeekCoursesByDay = <int, List<Course>>{
        for (var day = 1; day <= visibleDays; day++) day: <Course>[],
      };
      for (final course in allList) {
        if (course.weeks.isEmpty || course.weeks.contains(widget.weekNumber)) {
          continue;
        }
        otherWeekCoursesByDay[course.dayOfWeek]?.add(course);
      }

      for (var day = 1; day <= visibleDays; day++) {
        final dayCurrent = currentCoursesByDay[day] ?? [];
        final candidates = <({Course course, int distance, int minWeek})>[];
        for (final course in otherWeekCoursesByDay[day]!) {
          final overlapsCurrent = dayCurrent.any(
            (cur) =>
                course.startSection <= cur.endSection &&
                course.endSection >= cur.startSection,
          );
          if (overlapsCurrent) continue;

          var distance = 999;
          var minWeek = 999;
          for (final week in course.weeks) {
            final diff = (week - widget.weekNumber).abs();
            if (diff < distance) distance = diff;
            if (week < minWeek) minWeek = week;
          }
          candidates.add((
            course: course,
            distance: distance,
            minWeek: minWeek,
          ));
        }

        // 排序规则：距离当前周最近的排在最前；距离相同时按最小周次与节次排序
        candidates.sort((a, b) {
          if (a.distance != b.distance) {
            return a.distance.compareTo(b.distance);
          }
          if (a.minWeek != b.minWeek) {
            return a.minWeek.compareTo(b.minWeek);
          }
          return a.course.startSection.compareTo(b.course.startSection);
        });

        // 贪心选择互不冲突的非本周课程
        final selectedOther = <Course>[];
        for (final candidate in candidates) {
          final course = candidate.course;
          final hasConflict = selectedOther.any(
            (sel) =>
                course.startSection <= sel.endSection &&
                course.endSection >= sel.startSection,
          );
          if (!hasConflict) {
            selectedOther.add(course);
          }
        }
        otherCoursesByDay[day] = selectedOther;
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // 手机按可用高度调整节次行高；七天窄列继续使用紧凑卡片样式。
        final compact = constraints.maxWidth < 600;
        final denseSevenDays =
            visibleDays == 7 &&
            (constraints.maxWidth - _sectionLabelWidth) / visibleDays < 60;
        final labelWidth = denseSevenDays ? 36.0 : _sectionLabelWidth;
        final availableForDays = constraints.maxWidth - labelWidth;
        final dayWidth = availableForDays / visibleDays;
        final textScale = MediaQuery.textScalerOf(context).scale(10.5) / 10.5;
        final scaledText = math.max(1.0, textScale);
        final preferredCellHeight =
            (denseSevenDays ? _denseCellHeight : _cellHeight) * scaledText;
        // 目标单列最大宽度为 180 逻辑像素。
        const targetMaxDayWidth = 180.0;
        final gridWidth = dayWidth > targetMaxDayWidth
            ? labelWidth + visibleDays * targetMaxDayWidth
            : constraints.maxWidth;
        final horizontalMargin = MediaQuery.sizeOf(context).width < 600
            ? 0.0
            : 4.0;
        final border = Border.all(
          color: context.colors.borderLight.withValues(alpha: 0.65),
        );
        final cardInset = denseSevenDays
            ? _denseCourseCardInset
            : _courseCardInset;

        var cellHeight = denseSevenDays ? preferredCellHeight : _cellHeight;
        if (compact) {
          // 以约 360×840 逻辑像素的 9:21 手机容纳 11 节为目标。
          // 保留 52 逻辑像素的最小行高，屏幕放不下时仍可滚动。
          final fittedCellHeight =
              math.max(0.0, constraints.maxHeight - 49) /
              math.max(1, widget.dailySections);
          cellHeight = fittedCellHeight.clamp(
            _minimumCompactCellHeight * scaledText,
            preferredCellHeight,
          );

          // 为本周跨节课程的标题、地点和教师留足空间，行高最多增至首选值。
          if (cellHeight < preferredCellHeight) {
            final cardWidth =
                (gridWidth -
                        horizontalMargin * 2 -
                        border.dimensions.horizontal -
                        labelWidth) /
                    visibleDays -
                cardInset * 2;
            late final cardText = _CourseCardText(
              context,
              cardWidth,
              denseSevenDays,
            );
            for (final course in currentWeekCourses) {
              final sections = course.endSection - course.startSection + 1;
              if (sections < 2) continue;
              final requiredHeight =
                  (cardText.fullHeight(course) + cardInset * 2) / sections;
              cellHeight = math.max(cellHeight, requiredHeight.ceilToDouble());
              if (cellHeight >= preferredCellHeight) {
                cellHeight = preferredCellHeight;
                break;
              }
            }
          }
        }

        return Center(
          child: SizedBox(
            width: gridWidth,
            child: Container(
              margin: EdgeInsets.symmetric(horizontal: horizontalMargin),
              decoration: BoxDecoration(
                color: context.colors.surface,
                border: border,
                borderRadius: BorderRadius.circular(20),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Column(
                  children: [
                    _buildHeader(
                      todayWeekday,
                      weekMonday,
                      visibleDays,
                      labelWidth,
                      compact,
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.only(bottom: compact ? 0 : 12),
                        child: _buildBody(
                          todayWeekday,
                          visibleDays,
                          currentCoursesByDay,
                          otherCoursesByDay,
                          labelWidth,
                          cellHeight,
                          denseSevenDays,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ── 标题行 ─────────────────────────────────────────────────
  Widget _buildHeader(
    int todayWeekday,
    DateTime weekMonday,
    int visibleDays,
    double labelWidth,
    bool compact,
  ) {
    const dayChars = ['', '一', '二', '三', '四', '五', '六', '日'];
    return Container(
      color: context.colors.surface,
      padding: EdgeInsets.symmetric(vertical: compact ? 4 : 8),
      child: Row(
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(
              '${weekMonday.month}月',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: context.colors.textSecondary,
              ),
            ),
          ),
          for (int day = 1; day <= visibleDays; day++)
            Expanded(
              child: Builder(
                builder: (context) {
                  final date = weekMonday.add(Duration(days: day - 1));
                  final isToday = widget.isCurrentWeek && day == todayWeekday;
                  return Column(
                    children: [
                      Text(
                        '周${dayChars[day]}',
                        style: TextStyle(
                          fontSize: compact ? 10 : 11,
                          color: context.colors.textSecondary,
                        ),
                      ),
                      SizedBox(height: compact ? 1 : 6),
                      Container(
                        width: compact ? 24 : 32,
                        height: compact ? 24 : 32,
                        decoration: BoxDecoration(
                          color: isToday
                              ? context.colors.primary
                              : Colors.transparent,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '${date.day}',
                          style: TextStyle(
                            fontSize: compact ? 14 : 16,
                            fontWeight: FontWeight.w600,
                            color: isToday
                                ? context.colors.onPrimary
                                : context.colors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  // ── 主体 ───────────────────────────────────────────────────
  Widget _buildBody(
    int todayWeekday,
    int visibleDays,
    Map<int, List<Course>> currentCoursesByDay,
    Map<int, List<Course>> otherCoursesByDay,
    double labelWidth,
    double cellHeight,
    bool denseSevenDays,
  ) {
    final totalHeight = cellHeight * widget.dailySections;

    return SizedBox(
      height: totalHeight,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 节次标签列（固定宽度）
          SizedBox(
            width: labelWidth,
            height: totalHeight,
            child: Column(
              children: List.generate(widget.dailySections, (i) {
                final section = i + 1;
                return Container(
                  height: cellHeight,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: context.colors.borderLight.withValues(
                          alpha: 0.5,
                        ),
                        width: 1,
                      ),
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$section',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: context.colors.primary.withValues(
                              alpha: 0.6,
                            ),
                          ),
                        ),
                        Text(
                          _getStartTime(section),
                          style: TextStyle(
                            fontSize: 8,
                            color: context.colors.textSecondary,
                          ),
                        ),
                        Text(
                          _getEndTime(section),
                          style: TextStyle(
                            fontSize: 7,
                            color: context.colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
          // 每天的列，用 Expanded 平分剩余宽度
          for (int day = 1; day <= visibleDays; day++)
            Expanded(
              child: _buildDayColumn(
                day,
                todayWeekday,
                totalHeight,
                currentCoursesByDay[day] ?? [],
                otherCoursesByDay[day] ?? [],
                cellHeight,
                denseSevenDays,
              ),
            ),
        ],
      ),
    );
  }

  // ── 单天列 ────────────────────────────────────────────────
  Widget _buildDayColumn(
    int day,
    int todayWeekday,
    double totalHeight,
    List<Course> dayCourses,
    List<Course> dayOtherCourses,
    double cellHeight,
    bool denseSevenDays,
  ) {
    final isToday = widget.isCurrentWeek && day == todayWeekday;
    final isWeekend = day >= 6;
    final cardInset = denseSevenDays ? _denseCourseCardInset : _courseCardInset;
    return SizedBox(
      height: totalHeight,
      child: Stack(
        children: [
          // 背景格线
          Column(
            children: List.generate(
              widget.dailySections,
              (i) => Container(
                height: cellHeight,
                decoration: BoxDecoration(
                  color: isToday
                      ? context.colors.primary.withValues(alpha: 0.04)
                      : isWeekend
                      ? const Color(0xFF000000).withValues(alpha: 0.01)
                      : Colors.transparent,
                  border: Border(
                    bottom: BorderSide(
                      color: context.colors.borderLight.withValues(alpha: 0.5),
                      width: 1,
                    ),
                    right: BorderSide(
                      color: context.colors.borderLight.withValues(alpha: 0.5),
                      width: 0.5,
                    ),
                  ),
                ),
              ),
            ),
          ),
          // 非本周课程（空位虚化/变淡显示）
          for (final course in dayOtherCourses)
            Positioned(
              top: (course.startSection - 1) * cellHeight + cardInset,
              left: cardInset,
              right: cardInset,
              height:
                  (course.endSection - course.startSection + 1) * cellHeight -
                  cardInset * 2,
              child: RepaintBoundary(
                child: _CourseBlock(
                  course: course,
                  isNonCurrentWeek: true,
                  dense: denseSevenDays,
                  onTap: () => _showCourseDetail(course),
                ),
              ),
            ),
          // 本周正式课程（绝对定位）
          for (final course in dayCourses)
            Positioned(
              top: (course.startSection - 1) * cellHeight + cardInset,
              left: cardInset,
              right: cardInset,
              height:
                  (course.endSection - course.startSection + 1) * cellHeight -
                  cardInset * 2,
              child: RepaintBoundary(
                child: _CourseBlock(
                  course: course,
                  isNonCurrentWeek: false,
                  dense: denseSevenDays,
                  onTap: () => _showCourseDetail(course),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── 课程块（独立 StatelessWidget，用 LayoutBuilder 获取实际宽度）──
class _CourseBlock extends StatelessWidget {
  final Course course;
  final bool dense;
  final VoidCallback onTap;
  final bool isNonCurrentWeek;

  const _CourseBlock({
    required this.course,
    this.dense = false,
    required this.onTap,
    this.isNonCurrentWeek = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.colorSchemeFor(
      course.colorValue,
      Theme.of(context).brightness,
    );
    final foreground = isNonCurrentWeek
        ? context.colors.textSecondary
        : colors.onPrimaryContainer;
    return Semantics(
      button: true,
      label:
          '${course.name}，${course.location}，${course.teacher}，第${course.startSection}至${course.endSection}节${isNonCurrentWeek ? '，非本周' : ''}',
      child: Material(
        color: isNonCurrentWeek
            ? context.colors.surfaceContainer
            : Color.alphaBlend(
                colors.primaryContainer.withValues(alpha: 0.6),
                context.colors.surface,
              ),
        borderRadius: BorderRadius.circular(dense ? 8 : 14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cardText = _CourseCardText(
                context,
                constraints.maxWidth,
                dense,
              );
              final availableHeight = math.max(
                0.0,
                constraints.maxHeight - cardText.verticalOverhead,
              );
              final name = '${course.name}${isNonCurrentWeek ? ' (非本周)' : ''}';
              final weekLabel = isNonCurrentWeek
                  ? '[${Course.formatWeeksSummary(course.weeks)}]'
                  : '';

              // 只测量实际会绘制的文本。普通课程不测周次，标题放不下时
              // 也不再测量地点和教师。
              final nameMetrics = cardText.measure(name, cardText.nameStyle);
              final weekMetrics = isNonCurrentWeek
                  ? cardText.measure(weekLabel, cardText.weekStyle)
                  : null;
              final showWeeks =
                  weekMetrics != null &&
                  availableHeight >=
                      nameMetrics.heightFor(1) +
                          _courseMetadataGap +
                          weekMetrics.heightFor(1);
              final weekHeight = showWeeks
                  ? weekMetrics.heightFor(1) + _courseMetadataGap
                  : 0.0;
              final nameBudget = availableHeight - weekHeight;
              final nameLines = math.max(1, nameMetrics.fitLines(nameBudget));
              final nameFits = nameLines >= nameMetrics.lineCount;
              var remaining = nameBudget - nameMetrics.heightFor(nameLines);
              final showMetadata =
                  nameFits &&
                  (!cardText.compact ||
                      course.endSection > course.startSection);
              final locationMetrics = showMetadata && course.location.isNotEmpty
                  ? cardText.measure(course.location, cardText.infoStyle)
                  : null;
              final teacherMetrics = showMetadata && course.teacher.isNotEmpty
                  ? cardText.measure(course.teacher, cardText.teacherStyle)
                  : null;
              // 空间允许时先为教师姓名留一行，再让上课地点换行。
              // 课程名称始终优先分配空间。
              final teacherReserve =
                  teacherMetrics != null &&
                      remaining >=
                          teacherMetrics.heightFor(1) + _courseMetadataGap
                  ? teacherMetrics.heightFor(1) + _courseMetadataGap
                  : 0.0;
              final locationGap = cardText.locationGap;
              var locationLines = 0;
              if (locationMetrics != null) {
                locationLines = locationMetrics.fitLines(
                  remaining - locationGap - teacherReserve,
                );
                // 如果给教师姓名留出一行会让上课地点完全消失，
                // 就优先显示上课地点。
                if (locationLines == 0) {
                  locationLines = locationMetrics.fitLines(
                    remaining - locationGap,
                  );
                }
              }
              if (locationLines > 0) {
                remaining -=
                    locationGap + locationMetrics!.heightFor(locationLines);
              }
              final teacherLines =
                  teacherMetrics?.fitLines(remaining - _courseMetadataGap) ?? 0;

              return Padding(
                padding: EdgeInsets.all(cardText.padding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 18,
                      height: _courseMarkerHeight,
                      decoration: BoxDecoration(
                        color: isNonCurrentWeek
                            ? context.colors.textSecondary
                            : colors.primary,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    SizedBox(height: cardText.markerGap),
                    Flexible(
                      child: Text(
                        name,
                        maxLines: nameLines,
                        overflow: TextOverflow.ellipsis,
                        style: cardText.nameStyle.copyWith(color: foreground),
                      ),
                    ),
                    if (showWeeks) ...[
                      const SizedBox(height: _courseMetadataGap),
                      Text(
                        weekLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: cardText.weekStyle.copyWith(color: foreground),
                      ),
                    ],
                    if (locationLines > 0) ...[
                      SizedBox(height: locationGap),
                      Text(
                        course.location,
                        maxLines: locationLines,
                        overflow: TextOverflow.ellipsis,
                        style: cardText.infoStyle.copyWith(color: foreground),
                      ),
                    ],
                    if (teacherLines > 0) ...[
                      const SizedBox(height: _courseMetadataGap),
                      Text(
                        course.teacher,
                        maxLines: teacherLines,
                        overflow: TextOverflow.ellipsis,
                        style: cardText.teacherStyle.copyWith(
                          color: foreground,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

const double _courseMarkerHeight = 3;
const double _courseMetadataGap = 3;

/// 课表估算行高和课程卡片绘制时使用相同的文字样式及间距。
class _CourseCardText {
  _CourseCardText(BuildContext context, double width, this.dense)
    : compact = width < 65,
      narrow = width < 96,
      cardWidth = width,
      textDirection = Directionality.of(context),
      textScaler = MediaQuery.textScalerOf(context),
      baseStyle = Theme.of(context).textTheme.bodyMedium!;

  final bool dense;
  final bool compact;
  final bool narrow;
  final double cardWidth;
  final TextDirection textDirection;
  final TextScaler textScaler;
  final TextStyle baseStyle;

  double get padding => dense ? 3 : (compact ? 5 : (narrow ? 6 : 9));
  double get markerGap => dense ? 3 : 5;
  double get locationGap => dense ? 4 : 5;
  double get verticalOverhead =>
      padding * 2 + _courseMarkerHeight + markerGap + 1;

  late final TextStyle nameStyle = baseStyle.copyWith(
    fontSize: dense ? 10.5 : (compact ? 11 : (narrow ? 12 : 13)),
    fontWeight: FontWeight.w600,
    height: dense ? 1.2 : 1.3,
    letterSpacing: 0,
  );
  late final TextStyle infoStyle = baseStyle.copyWith(
    fontSize: compact ? 9 : (narrow ? 10 : 11),
    height: dense ? 1.25 : 1.3,
    letterSpacing: 0,
  );
  late final TextStyle weekStyle = infoStyle.copyWith(
    fontSize: compact ? 8 : 10,
  );
  late final TextStyle teacherStyle = infoStyle.copyWith(
    fontSize: dense ? 9 : 10,
  );

  _TextMetrics measure(String text, TextStyle style) => _TextMetrics.measure(
    text,
    style,
    textDirection: textDirection,
    textScaler: textScaler,
    maxWidth: math.max(1.0, cardWidth - padding * 2),
  );

  double fullHeight(Course course) =>
      verticalOverhead +
      measure(course.name, nameStyle).totalHeight +
      (course.location.isNotEmpty
          ? locationGap + measure(course.location, infoStyle).totalHeight
          : 0) +
      (course.teacher.isNotEmpty
          ? _courseMetadataGap +
                measure(course.teacher, teacherStyle).totalHeight
          : 0);
}

/// 一次布局缓存行高，避免反复调用 computeLineMetrics 和前缀求和。
class _TextMetrics {
  _TextMetrics._(this._prefixHeights, this.lineCount, this.totalHeight);

  factory _TextMetrics.measure(
    String text,
    TextStyle style, {
    required TextDirection textDirection,
    required TextScaler textScaler,
    required double maxWidth,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: textDirection,
      textScaler: textScaler,
    )..layout(maxWidth: maxWidth);
    final lines = painter.computeLineMetrics();
    final heights = List<double>.filled(lines.length + 1, 0);
    for (var i = 0; i < lines.length; i++) {
      heights[i + 1] = heights[i] + lines[i].height;
    }
    final metrics = _TextMetrics._(
      heights,
      lines.length,
      painter.height.ceilToDouble(),
    );
    painter.dispose();
    return metrics;
  }

  final List<double> _prefixHeights;
  final int lineCount;
  final double totalHeight;

  double heightFor(int count) {
    if (count >= lineCount) return totalHeight;
    if (count <= 0) return 0;
    return _prefixHeights[count].ceilToDouble();
  }

  int fitLines(double budget) {
    var count = 0;
    for (var i = 1; i <= lineCount; i++) {
      if (heightFor(i) > budget) break;
      count = i;
    }
    return count;
  }
}
