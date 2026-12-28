import 'dart:ui';

import '../../models/analysis_result.dart';
import '../theme/app_theme.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// Example: "Mar 8, 2026 at 11:36 PM"
String formatDateTime(DateTime date) {
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  final period = date.hour >= 12 ? 'PM' : 'AM';
  return '${_months[date.month - 1]} ${date.day}, ${date.year} at $hour:$minute $period';
}

Color statusColor(String tumorType, String risk) {
  if (!AnalysisResult.isTumor(tumorType)) return AppColors.success;
  return risk == 'High' ? AppColors.danger : AppColors.warning;
}
