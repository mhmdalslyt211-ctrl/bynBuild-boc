import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'memory_repair_section.dart';
import 'post_format_recovery.dart';
import 'recovery_engine.dart';
import 'storage_section_view.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SmartPhotoRecoveryApp());
}

class SmartPhotoRecoveryApp extends StatelessWidget {
  const SmartPhotoRecoveryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'مستعيد الصور الذكي',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFFFFFFF),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0D47A1),
          primary: const Color(0xFF0D47A1),
          secondary: const Color(0xFFFF6D00),
          surface: const Color(0xFFFFFFFF),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0D47A1),
          foregroundColor: Colors.white,
          centerTitle: true,
          elevation: 0,
        ),
      ),
      home: const StoreBrandSplashScreen(),
    );
  }
}

class StoreBrandSplashScreen extends StatefulWidget {
  const StoreBrandSplashScreen({super.key});

  @override
  State<StoreBrandSplashScreen> createState() => _StoreBrandSplashScreenState();
}

class _StoreBrandSplashScreenState extends State<StoreBrandSplashScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 2), _openMain);
  }

  void _openMain() {
    if (!mounted) return;
    _timer?.cancel();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const RecoveryMainScreen()),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E17),
      body: GestureDetector(
        onTap: _openMain,
        behavior: HitTestBehavior.opaque,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 18),
                  decoration: BoxDecoration(
                    color: const Color(0xFF05070C),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: const Color(0xFFFF6D00),
                      width: 1.5,
                    ),
                  ),
                  child: const Column(
                    children: [
                      Icon(
                        Icons.smartphone,
                        size: 54,
                        color: Color(0xFFFF6D00),
                      ),
                      SizedBox(height: 12),
                      Text(
                        'الصليت للإلكترونيات',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFFFF6D00),
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'والهواتف الذكية',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFF4FC3F7),
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const CircularProgressIndicator(color: Color(0xFFFF6D00)),
                const SizedBox(height: 12),
                const Text(
                  'المطور / محمد الصليت • 772593396',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RecoveryMainScreen extends StatefulWidget {
  const RecoveryMainScreen({super.key});

  @override
  State<RecoveryMainScreen> createState() => _RecoveryMainScreenState();
}

class _RecoveryMainScreenState extends State<RecoveryMainScreen> {
  int _tabIndex = 0;
  DeviceReport? _report;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadReport();
  }

  Future<void> _loadReport() async {
    setState(() => _loading = true);
    final report = await RecoveryEngine.analyzeDevice();
    if (!mounted) return;
    setState(() {
      _report = report;
      _loading = false;
    });
  }

  Future<void> _requestPermission() async {
    if (_report == null) return;
    await RecoveryEngine.requestProperStoragePermission(_report!.sdkInt);
    await _loadReport();
  }

  void _showDeveloperDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text(
          'معلومات المطور',
          style: TextStyle(color: Color(0xFF0D47A1), fontWeight: FontWeight.bold),
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('المطور / محمد الصليت', style: TextStyle(fontWeight: FontWeight.bold)),
            SizedBox(height: 6),
            Text('رقم التواصل: 772593396'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(const ClipboardData(text: '772593396'));
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('تم نسخ الرقم 772593396')),
              );
            },
            child: const Text('نسخ الرقم'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allRoots = _report?.storageRoots ?? [];
    final internalRoots = RecoveryEngine.getInternalRoots(allRoots);
    final externalRoots = RecoveryEngine.getExternalRoots(allRoots);
    final hasPerm = _report?.hasFullStoragePermission ?? false;

    final pages = [
      StorageSectionView(
        title: 'الذاكرة الداخلية',
        emptyMessage: 'تعذر الوصول إلى مسار الذاكرة الداخلية.',
        targetRoots: internalRoots,
        hasFullPermission: hasPerm,
        onRequestPermission: _requestPermission,
      ),
      StorageSectionView(
        title: 'الذاكرة الخارجية',
        emptyMessage:
            'لا توجد بطاقة ذاكرة خارجية متصلة أو لم يتعرف عليها الجوال. راجع تبويب إصلاح الذواكر أو افحصها عبر قارئ بطاقات على الكمبيوتر.',
        targetRoots: externalRoots,
        hasFullPermission: hasPerm,
        onRequestPermission: _requestPermission,
      ),
      MemoryRepairSection(
        report: _report,
        hasFullPermission: hasPerm,
        onRequestPermission: _requestPermission,
      ),
      PostFormatRecoveryTab(
        report: _report,
        onGoToInternal: () => setState(() => _tabIndex = 0),
      ),
      _buildDeviceTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('مستعيد الصور الذكي'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadReport,
          ),
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: _showDeveloperDialog,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : pages[_tabIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tabIndex,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFFFF6D00),
        unselectedItemColor: const Color(0xFF0D47A1),
        selectedLabelStyle: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold),
        unselectedLabelStyle: const TextStyle(fontSize: 10.5),
        onTap: (i) => setState(() => _tabIndex = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.phone_android), label: 'الداخلية'),
          BottomNavigationBarItem(icon: Icon(Icons.sd_card), label: 'الخارجية'),
          BottomNavigationBarItem(icon: Icon(Icons.build_circle), label: 'إصلاح الذواكر'),
          BottomNavigationBarItem(icon: Icon(Icons.history), label: 'بعد الفورمات'),
          BottomNavigationBarItem(icon: Icon(Icons.devices), label: 'الجهاز'),
        ],
      ),
    );
  }

  Widget _buildDeviceTab() {
    final r = _report;
    if (r == null) return const SizedBox.shrink();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFF4F7FC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF0D47A1).withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  r.isSupported ? Icons.verified : Icons.error_outline,
                  color: r.isSupported ? Colors.green[700] : Colors.red,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${r.brand} ${r.model} • Android ${r.androidVersion} (${r.architecture})',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
                Text(
                  r.isSupported ? 'مدعوم' : 'غير مدعوم',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: r.isSupported ? Colors.green[700] : Colors.red,
                  ),
                ),
              ],
            ),
            const Divider(height: 18),
            ...r.requirements.map(
              (req) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      req.isMet ? Icons.check_circle : Icons.warning_amber_rounded,
                      size: 18,
                      color: req.isMet ? Colors.green[700] : const Color(0xFFFF6D00),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            req.title,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          Text(
                            req.description,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (!r.hasFullStoragePermission) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6D00),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _requestPermission,
                  icon: const Icon(Icons.folder_open),
                  label: const Text('منح صلاحية الوصول للملفات'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
