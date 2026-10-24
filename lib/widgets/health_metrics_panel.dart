import 'package:flutter/material.dart';
import '../models/elderly_model.dart';
import '../utils/localization.dart';
import '../utils/app_colors.dart';
import 'health_chart.dart';

/// Khu chỉ số sức khỏe ở màn chi tiết: nhịp tim + sóng ECG là chính, nhiệt độ ở dòng phụ.
/// Dữ liệu sóng ECG và nhiệt độ hiện là mô phỏng.
class HealthMetricsPanel extends StatelessWidget {
  final ElderlyModel elderly;
  final VoidCallback? onTap;

  const HealthMetricsPanel({super.key, required this.elderly, this.onTap});

  @override
  Widget build(BuildContext context) {
    final isOffline = elderly.isOffline;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.ink400 : AppColors.ink500;
    final border = isDark ? AppColors.ink700 : AppColors.ink200;
    final bpm = elderly.heartRate;
    final abnormal = !isOffline && (bpm > 100 || bpm < 60);
    final statusText = isOffline ? Localization.translate('statusOffline') : (abnormal ? 'Bất thường' : 'Bình thường');
    final statusColor = isOffline ? muted : (abnormal ? AppColors.dangerText(isDark) : AppColors.successDeep);

    return Material(
      color: isDark ? AppColors.ink800 : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(Localization.translate('heartRate'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: muted)),
                      ),
                      Text('MÔ PHỎNG', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.8, color: muted)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        isOffline ? '--' : '$bpm',
                        style: TextStyle(fontSize: 40, fontWeight: FontWeight.bold, color: abnormal ? AppColors.dangerText(isDark) : (isDark ? Colors.white : AppColors.ink800)),
                      ),
                      const SizedBox(width: 5),
                      Text('BPM', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: muted)),
                      const Spacer(),
                      Text(statusText, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: statusColor)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  HealthChart(bpm: bpm, isOffline: isOffline, waveColor: AppColors.dangerDeep),
                  const SizedBox(height: 6),
                  Text('Điện tâm đồ (ECG)', style: TextStyle(fontSize: 11, color: muted)),
                ],
              ),
            ),
            Divider(height: 1, color: border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Expanded(child: Text(Localization.translate('temperature'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: muted))),
                  Text(
                    isOffline ? '--' : '36.5 °C',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: isDark ? Colors.white : AppColors.ink800),
                  ),
                  if (onTap != null) ...[
                    const SizedBox(width: 8),
                    Icon(Icons.chevron_right, size: 20, color: muted),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
