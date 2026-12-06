import 'dart:io';
import 'package:flutter/material.dart';
import 'recovery_engine.dart';

class StorageSectionView extends StatefulWidget {
  final String title;
  final String emptyMessage;
  final List<String> targetRoots;
  final bool hasFullPermission;
  final VoidCallback onRequestPermission;

  const StorageSectionView({
    super.key,
    required this.title,
    required this.emptyMessage,
    required this.targetRoots,
    required this.hasFullPermission,
    required this.onRequestPermission,
  });

  @override
  State<StorageSectionView> createState() => _StorageSectionViewState();
}

class _StorageSectionViewState extends State<StorageSectionView> {
  bool _isScanning = false;
  bool _scanCompleted = false;
  bool _highQualityOnly = true;
  int _scannedCount = 0;
  String _currentPath = '';
  String? _errorMessage;
  List<RecoveredPhoto> _photos = [];

  Future<void> _startScan() async {
    setState(() => _errorMessage = null);

    if (!widget.hasFullPermission) {
      widget.onRequestPermission();
      return;
    }

    if (widget.targetRoots.isEmpty) {
      setState(() {
        _errorMessage = widget.emptyMessage;
        _scanCompleted = true;
      });
      return;
    }

    setState(() {
      _isScanning = true;
      _scanCompleted = false;
      _scannedCount = 0;
      _currentPath = 'جاري تجهيز محرك الفحص...';
      _photos = [];
    });

    try {
      await for (final event in RecoveryEngine.deepScanInIsolate(
        roots: widget.targetRoots,
        highQualityOnly: _highQualityOnly,
      )) {
        if (!mounted) return;
        if (event['type'] == 'progress') {
          setState(() {
            _scannedCount = event['scanned'] as int;
            _currentPath = event['currentPath'] as String;
          });
        } else if (event['type'] == 'found') {
          final m = Map<String, dynamic>.from(event['photoMap'] as Map);
          final photo = RecoveredPhoto(
            path: m['path'] as String,
            name: m['name'] as String,
            sizeBytes: m['sizeBytes'] as int,
            width: m['width'] as int,
            height: m['height'] as int,
            format: m['format'] as String,
            sourceCategory: m['sourceCategory'] as String,
            quality: ImageQualityLevel.values[m['qualityIndex'] as int],
            hash: m['hash'] as String,
          );
          setState(() {
            _photos.add(photo);
            _scannedCount = event['scanned'] as int;
          });
        } else if (event['type'] == 'done') {
          setState(() {
            _isScanning = false;
            _scanCompleted = true;
            _scannedCount = event['scanned'] as int;
          });
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isScanning = false;
        _scanCompleted = true;
        _errorMessage = 'تعذر إتمام الفحص: $e';
      });
    }
  }

  Future<void> _restoreSelected() async {
    final selected = _photos.where((p) => p.isSelected).toList();
    if (selected.isEmpty) return;

    final count = await RecoveryEngine.restoreSelectedPhotos(selected);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'تم حفظ $count صورة بجودتها الأصلية في Pictures/Restored_Smart_Photos',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedCount = _photos.where((p) => p.isSelected).length;
    final allSelected = _photos.isNotEmpty && _photos.every((p) => p.isSelected);

    return Column(
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF8F2),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFFF6D00).withValues(alpha: 0.6)),
          ),
          child: const Row(
            children: [
              Icon(Icons.verified_user, color: Color(0xFFFF6D00), size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'تنبيه: لا يعرض التطبيق إلا نتائج حقيقية وسليمة متوفرة فعلياً دون نتائج وهمية.',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0D47A1),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0D47A1),
                  ),
                ),
              ),
              if (_photos.isNotEmpty)
                TextButton(
                  onPressed: () {
                    setState(() {
                      for (final p in _photos) {
                        p.isSelected = !allSelected;
                      }
                    });
                  },
                  child: Text(
                    allSelected ? 'إلغاء التحديد' : 'تحديد الكل',
                    style: const TextStyle(color: Color(0xFFFF6D00)),
                  ),
                ),
            ],
          ),
        ),
        SwitchListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          title: const Text(
            'وضوح وجودة عالية فقط (HD 720p+)',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
          activeColor: const Color(0xFFFF6D00),
          value: _highQualityOnly,
          onChanged:
              _isScanning ? null : (val) => setState(() => _highQualityOnly = val),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0D47A1),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: _isScanning ? null : _startScan,
              icon: Icon(_isScanning ? Icons.hourglass_top : Icons.search),
              label: Text(
                _isScanning
                    ? 'جاري الفحص...'
                    : 'بدء فحص ${widget.title}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ),
        if (_isScanning)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const LinearProgressIndicator(color: Color(0xFFFF6D00)),
                const SizedBox(height: 6),
                Text(
                  'تم فحص $_scannedCount ملف • تم العثور على ${_photos.length} صورة حقيقية',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
                Text(
                  _currentPath,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),
        Expanded(child: _buildBody()),
        if (selectedCount > 0)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            color: const Color(0xFF0D47A1),
            child: SafeArea(
              top: false,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6D00),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: _restoreSelected,
                icon: const Icon(Icons.restore),
                label: Text(
                  'استعادة المحدد ($selectedCount) بالجودة الكاملة',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildBody() {
    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Text(
            _errorMessage!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.redAccent, fontSize: 13),
          ),
        ),
      );
    }

    if (_photos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Text(
            _isScanning
                ? 'جاري البحث عن الصور...'
                : _scanCompleted
                    ? 'لم يتم العثور على صور حقيقية قابلة للاستعادة في المسارات المتاحة حالياً.'
                    : widget.targetRoots.isEmpty
                        ? widget.emptyMessage
                        : 'اضغط على زر الفحص لبدء البحث.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.black54, fontSize: 13),
          ),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(10),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 0.8,
      ),
      itemCount: _photos.length,
      itemBuilder: (context, index) {
        final photo = _photos[index];
        return GestureDetector(
          onTap: () => setState(() => photo.isSelected = !photo.isSelected),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: photo.isSelected
                    ? const Color(0xFFFF6D00)
                    : Colors.grey.shade300,
                width: photo.isSelected ? 2.5 : 1,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(
                    File(photo.path),
                    fit: BoxFit.cover,
                    cacheWidth: 320,
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: Icon(
                      photo.isSelected
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      color: photo.isSelected
                          ? const Color(0xFFFF6D00)
                          : Colors.white,
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.68),
                      padding: const EdgeInsets.all(4),
                      child: Text(
                        '${photo.resolutionText} • ${photo.sizeFormatted}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
