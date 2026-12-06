import 'package:flutter/material.dart';
import 'recovery_engine.dart';

class PostFormatRecoveryTab extends StatelessWidget {
  final DeviceReport? report;
  final VoidCallback onGoToInternal;

  const PostFormatRecoveryTab({
    super.key,
    required this.report,
    required this.onGoToInternal,
  });

  @override
  Widget build(BuildContext context) {
    final sdk = report?.sdkInt ?? 0;
    final hasSd = report?.hasSdCard ?? false;
    final encrypted = sdk >= 23;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF4F7FC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFF6D00).withValues(alpha: 0.6)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'الاستعادة بعد الفورمات (قسم للتطوير اللاحق)',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Color(0xFF0D47A1),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  encrypted
                      ? 'إصدار النظام (Android ${report?.androidVersion ?? "-"}) يعتمد التشفير في أغلب الأجهزة؛ الاستعادة المباشرة من الذاكرة الداخلية بعد الفورمات غير متاحة عبر تطبيق عادي، وسيتم تطوير أدوات هذا القسم لاحقاً.'
                      : 'الجهاز ضمن إصدار أندرويد قديم؛ قراءة القطاعات الخام للذاكرة الداخلية بدون روت تبقى محدودة، وهذا القسم مخصص للتطوير اللاحق.',
                  style: const TextStyle(fontSize: 12.5, height: 1.5),
                ),
                const SizedBox(height: 8),
                Text(
                  hasSd
                      ? 'توجد بطاقة SD متصلة: إذا لم تُفرمت البطاقة، يُنصح بفحصها في تبويب الخارجية أو عبر الكمبيوتر.'
                      : 'لا توجد بطاقة SD متصلة حالياً.',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0D47A1),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0D47A1),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: onGoToInternal,
              icon: const Icon(Icons.phone_android),
              label: const Text('الذهاب إلى فحص الذاكرة الداخلية'),
            ),
          ),
        ],
      ),
    );
  }
}
