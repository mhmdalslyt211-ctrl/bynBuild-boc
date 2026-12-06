import 'dart:io';
import 'package:flutter/material.dart';
import 'recovery_engine.dart';

class _MemoryCheckResult {
  final String path;
  final bool exists;
  final bool readable;
  final bool writable;
  final int rootFiles;
  final String title;
  final String advice;
  final bool ok;

  _MemoryCheckResult({
    required this.path,
    required this.exists,
    required this.readable,
    required this.writable,
    required this.rootFiles,
    required this.title,
    required this.advice,
    required this.ok,
  });
}

class MemoryRepairSection extends StatefulWidget {
  final DeviceReport? report;
  final bool hasFullPermission;
  final VoidCallback onRequestPermission;

  const MemoryRepairSection({
    super.key,
    required this.report,
    required this.hasFullPermission,
    required this.onRequestPermission,
  });

  @override
  State<MemoryRepairSection> createState() => _MemoryRepairSectionState();
}

class _MemoryRepairSectionState extends State<MemoryRepairSection> {
  bool _running = false;
  List<_MemoryCheckResult> _items = [];

  Future<void> _checkMemories() async {
    if (!widget.hasFullPermission) {
      widget.onRequestPermission();
      return;
    }

    final roots = widget.report?.storageRoots ?? [];
    setState(() {
      _running = true;
      _items = [];
    });

    final results = <_MemoryCheckResult>[];

    if (roots.isEmpty) {
      results.add(
        _MemoryCheckResult(
          path: 'غير متاح',
          exists: false,
          readable: false,
          writable: false,
          rootFiles: 0,
          title: 'لم يتعرف الجهاز على وحدة تخزين',
          advice:
              'إذا لم يتعرف الجوال على الذاكرة أو لم تستجب للتهيئة، لا تفرمتها وافحصها عبر قارئ بطاقات على الكمبيوتر بأدوات القراءة الخام وحفظ المسترجع على قرص آخر.',
          ok: false,
        ),
      );
    } else {
      for (final root in roots) {
        final dir = Directory(root);
        final exists = await dir.exists();
        bool readable = false;
        bool writable = false;
        int fileCount = 0;

        if (exists) {
          try {
            final entries = dir.listSync(followLinks: false);
            readable = true;
            for (final e in entries) {
              if (e is File) fileCount++;
            }
          } catch (_) {
            readable = false;
          }

          try {
            final tmp = File('$root/.alsalait_probe.tmp');
            await tmp.writeAsString('OK', flush: true);
            final readBack = await tmp.readAsString();
            writable = readBack == 'OK';
            if (await tmp.exists()) {
              await tmp.delete();
            }
          } catch (_) {
            writable = false;
          }
        }

        final ok = exists && readable && writable;
        final title = !exists
            ? 'المسار غير متاح حالياً'
            : ok
                ? 'استجابة القراءة والكتابة سليمة'
                : readable
                    ? 'الذاكرة مقيدة الكتابة أو لا تستجيب للتهيئة'
                    : 'خلل في استجابة القراءة أو نظام الملفات';

        final advice = !exists
            ? 'الذاكرة لا تظهر كمسار نشط؛ أعد تركيبها أو افحصها عبر الكمبيوتر دون تهيئة.'
            : ok
                ? 'الذاكرة تستجيب طبيعياً. يُنصح بسحب الصور المهمة أولاً قبل أي عملية تهيئة.'
                : 'لا تقم بالتهيئة العشوائية؛ اسحب ما يمكن قراءته فوراً، وإذا رفضت التهيئة أو بها عطل عميق فافحصها على الكمبيوتر أو عند فني متخصص.';

        results.add(
          _MemoryCheckResult(
            path: root,
            exists: exists,
            readable: readable,
            writable: writable,
            rootFiles: fileCount,
            title: title,
            advice: advice,
            ok: ok,
          ),
        );
      }
    }

    if (!mounted) return;
    setState(() {
      _items = results;
      _running = false;
    });
  }

  @override
  Widget build(BuildContext context) {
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
              border: Border.all(color: const Color(0xFF0D47A1).withValues(alpha: 0.25)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'قسم إصلاح وتشخيص الذواكر',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Color(0xFF0D47A1),
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'يفحص استجابة الذاكرة للقراءة والكتابة ويوجهك لحالات عدم التعرف أو عدم الاستجابة للتهيئة دون تعريض البيانات للضياع.',
                  style: TextStyle(fontSize: 12.5, height: 1.45),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF6D00),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: _running ? null : _checkMemories,
              icon: Icon(_running ? Icons.hourglass_top : Icons.health_and_safety),
              label: Text(
                _running ? 'جاري فحص الذواكر...' : 'فحص سلامة واستجابة الذواكر',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 12),
          ..._items.map(
            (item) => Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: item.ok ? Colors.green.shade400 : const Color(0xFFFF6D00),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Color(0xFF0D47A1),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'المسار: ${item.path} • قراءة: ${item.readable ? "نعم" : "لا"} • كتابة: ${item.writable ? "نعم" : "لا"}',
                    style: const TextStyle(fontSize: 11.5, color: Colors.black54),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.advice,
                    style: const TextStyle(fontSize: 12.5, height: 1.45),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
