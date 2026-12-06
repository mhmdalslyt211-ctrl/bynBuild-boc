import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:image/image.dart' as img;
import 'package:permission_handler/permission_handler.dart';

class RequirementItem {
  final String title;
  final String description;
  final bool isMet;

  RequirementItem({
    required this.title,
    required this.description,
    required this.isMet,
  });
}

class DeviceReport {
  final String brand;
  final String model;
  final int sdkInt;
  final String androidVersion;
  final String architecture;
  final bool isSupported;
  final bool hasFullStoragePermission;
  final bool hasSdCard;
  final List<String> storageRoots;
  final List<RequirementItem> requirements;

  DeviceReport({
    required this.brand,
    required this.model,
    required this.sdkInt,
    required this.androidVersion,
    required this.architecture,
    required this.isSupported,
    required this.hasFullStoragePermission,
    required this.hasSdCard,
    required this.storageRoots,
    required this.requirements,
  });
}

enum ImageQualityLevel { high, medium, thumbnail }

class RecoveredPhoto {
  final String path;
  final String name;
  final int sizeBytes;
  final int width;
  final int height;
  final String format;
  final String sourceCategory;
  final ImageQualityLevel quality;
  final String hash;
  bool isSelected;

  RecoveredPhoto({
    required this.path,
    required this.name,
    required this.sizeBytes,
    required this.width,
    required this.height,
    required this.format,
    required this.sourceCategory,
    required this.quality,
    required this.hash,
    this.isSelected = false,
  });

  String get resolutionText => '${width}x$height';

  String get sizeFormatted {
    if (sizeBytes >= 1024 * 1024) {
      return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
    }
    return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
  }
}

class _ScanConfig {
  final SendPort sendPort;
  final List<String> roots;
  final bool highQualityOnly;

  _ScanConfig({
    required this.sendPort,
    required this.roots,
    required this.highQualityOnly,
  });
}

class RecoveryEngine {
  static Future<DeviceReport> analyzeDevice() async {
    final deviceInfo = DeviceInfoPlugin();
    final info = await deviceInfo.androidInfo;
    final sdk = info.version.sdkInt;
    final arch = info.supportedAbis.isNotEmpty
        ? info.supportedAbis.first
        : 'arm64-v8a';
    final supported = sdk >= 21;

    bool hasPerm = false;
    if (sdk >= 30) {
      hasPerm = await Permission.manageExternalStorage.isGranted;
    } else {
      hasPerm = await Permission.storage.isGranted;
    }

    final roots = <String>[];
    bool sdDetected = false;

    final internal = Directory('/storage/emulated/0');
    if (await internal.exists()) {
      roots.add(internal.path);
    }

    final storageDir = Directory('/storage');
    if (await storageDir.exists()) {
      try {
        await for (final entity in storageDir.list(followLinks: false)) {
          final name = entity.path.split('/').last;
          if (entity is Directory &&
              name != 'emulated' &&
              name != 'self' &&
              name.isNotEmpty) {
            roots.add(entity.path);
            sdDetected = true;
          }
        }
      } catch (_) {}
    }

    final requirements = <RequirementItem>[
      RequirementItem(
        title: 'توافق النظام والمعالج',
        description: supported
            ? 'Android ${info.version.release} (SDK $sdk) • $arch — متوافق'
            : 'إصدار أندرويد غير مدعوم',
        isMet: supported,
      ),
      RequirementItem(
        title: sdk >= 30
            ? 'صلاحية الوصول الشامل للملفات'
            : 'صلاحية قراءة وكتابة الذاكرة',
        description: hasPerm
            ? 'مفعّلة للفحص العميق والمجلدات المخفية'
            : 'مطلوبة لتمكين فحص المسارات والملفات المتاحة',
        isMet: hasPerm,
      ),
      RequirementItem(
        title: 'الذاكرة الخارجية (بطاقة SD)',
        description: sdDetected
            ? 'تم اكتشاف بطاقة ذاكرة خارجية متصلة'
            : 'لا توجد بطاقة SD متصلة حالياً أو لم يتعرف عليها النظام',
        isMet: sdDetected,
      ),
    ];

    return DeviceReport(
      brand: info.brand.toUpperCase(),
      model: info.model,
      sdkInt: sdk,
      androidVersion: info.version.release,
      architecture: arch,
      isSupported: supported,
      hasFullStoragePermission: hasPerm,
      hasSdCard: sdDetected,
      storageRoots: roots,
      requirements: requirements,
    );
  }

  static Future<bool> requestProperStoragePermission(int sdkInt) async {
    if (sdkInt >= 30) {
      final status = await Permission.manageExternalStorage.request();
      return status.isGranted;
    }
    final status = await Permission.storage.request();
    return status.isGranted;
  }

  static List<String> getInternalRoots(List<String> allRoots) {
    return allRoots.where((p) => p.startsWith('/storage/emulated/0')).toList();
  }

  static List<String> getExternalRoots(List<String> allRoots) {
    return allRoots.where((p) => !p.startsWith('/storage/emulated/0')).toList();
  }

  static String? detectImageSignature(Uint8List bytes) {
    if (bytes.length < 12) return null;
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      return 'JPG';
    }
    if (bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'PNG';
    }
    if (bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'WEBP';
    }
    return null;
  }

  static Stream<Map<String, dynamic>> deepScanInIsolate({
    required List<String> roots,
    required bool highQualityOnly,
  }) async* {
    final receivePort = ReceivePort();
    final isolate = await Isolate.spawn<_ScanConfig>(
      _scanIsolateEntry,
      _ScanConfig(
        sendPort: receivePort.sendPort,
        roots: roots,
        highQualityOnly: highQualityOnly,
      ),
    );

    try {
      await for (final message in receivePort) {
        if (message is Map) {
          final map = Map<String, dynamic>.from(message);
          yield map;
          if (map['type'] == 'done') break;
        }
      }
    } finally {
      receivePort.close();
      isolate.kill(priority: Isolate.immediate);
    }
  }

  static Future<void> _scanIsolateEntry(_ScanConfig config) async {
    final seenHashes = <String>{};
    int foundCount = 0;
    int scanned = 0;

    const excluded = {
      '/storage/emulated/0/Android/obb',
      '/storage/emulated/0/Pictures/Restored_Smart_Photos',
    };

    for (final rootPath in config.roots) {
      final rootDir = Directory(rootPath);
      if (!await rootDir.exists()) continue;

      final queue = <Directory>[rootDir];
      while (queue.isNotEmpty) {
        final current = queue.removeLast();
        if (excluded.contains(current.path)) continue;

        List<FileSystemEntity> entities;
        try {
          entities = current.listSync(followLinks: false);
        } catch (_) {
          continue;
        }

        for (final entity in entities) {
          if (entity is Directory) {
            queue.add(entity);
          } else if (entity is File) {
            scanned++;
            if (scanned % 45 == 0) {
              config.sendPort.send(<String, dynamic>{
                'type': 'progress',
                'scanned': scanned,
                'found': foundCount,
                'currentPath': current.path,
              });
            }

            final item = await _inspectFile(
              file: entity,
              seenHashes: seenHashes,
              highQualityOnly: config.highQualityOnly,
            );

            if (item != null) {
              foundCount++;
              config.sendPort.send(<String, dynamic>{
                'type': 'found',
                'photoMap': <String, dynamic>{
                  'path': item.path,
                  'name': item.name,
                  'sizeBytes': item.sizeBytes,
                  'width': item.width,
                  'height': item.height,
                  'format': item.format,
                  'sourceCategory': item.sourceCategory,
                  'qualityIndex': item.quality.index,
                  'hash': item.hash,
                },
                'scanned': scanned,
                'found': foundCount,
              });
            }
          }
        }
      }
    }

    config.sendPort.send(<String, dynamic>{
      'type': 'done',
      'scanned': scanned,
      'found': foundCount,
    });
  }

  static Future<RecoveredPhoto?> _inspectFile({
    required File file,
    required Set<String> seenHashes,
    required bool highQualityOnly,
  }) async {
    try {
      final stat = await file.stat();
      if (stat.size < 15 * 1024 || stat.size > 40 * 1024 * 1024) return null;

      final raf = await file.open(mode: FileMode.read);
      final header = await raf.read(16);
      await raf.close();

      final format = detectImageSignature(header);
      if (format == null) return null;

      final bytes = await file.readAsBytes();
      if (format == 'JPG' && bytes.length >= 2) {
        if (bytes[bytes.length - 2] != 0xFF || bytes[bytes.length - 1] != 0xD9) {
          return null;
        }
      }

      final decoded = img.decodeImage(bytes);
      if (decoded == null || decoded.width <= 0 || decoded.height <= 0) {
        return null;
      }

      final w = decoded.width;
      final h = decoded.height;

      final ImageQualityLevel quality;
      if (w >= 720 && h >= 720 && stat.size >= 80 * 1024) {
        quality = ImageQualityLevel.high;
      } else if (w >= 320 && h >= 320) {
        quality = ImageQualityLevel.medium;
      } else {
        quality = ImageQualityLevel.thumbnail;
      }

      if (highQualityOnly && quality != ImageQualityLevel.high) {
        return null;
      }

      final digest = sha1.convert(bytes).toString();
      if (seenHashes.contains(digest)) return null;
      seenHashes.add(digest);

      final lower = file.path.toLowerCase();
      String category = 'ذاكرة الهاتف';
      if (!file.path.startsWith('/storage/emulated/0')) {
        category = 'بطاقة SD خارجية';
      } else if (lower.contains('.thumbnail') || lower.contains('cache')) {
        category = 'ملفات الكاش والصور المصغرة';
      } else if (lower.contains('whatsapp') || lower.contains('telegram')) {
        category = 'وسائط تطبيقات التواصل';
      } else if (lower.contains('/.')) {
        category = 'مجلدات مخفية';
      }

      return RecoveredPhoto(
        path: file.path,
        name: file.path.split('/').last,
        sizeBytes: stat.size,
        width: w,
        height: h,
        format: format,
        sourceCategory: category,
        quality: quality,
        hash: digest,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<int> restoreSelectedPhotos(List<RecoveredPhoto> selected) async {
    final targetDir =
        Directory('/storage/emulated/0/Pictures/Restored_Smart_Photos');
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }

    int count = 0;
    for (final item in selected) {
      try {
        final src = File(item.path);
        if (!await src.exists()) continue;
        final ext = item.format.toLowerCase();
        final name = 'IMG_${DateTime.now().millisecondsSinceEpoch}_$count.$ext';
        await src.copy('${targetDir.path}/$name');
        count++;
      } catch (_) {}
    }
    return count;
  }
}
