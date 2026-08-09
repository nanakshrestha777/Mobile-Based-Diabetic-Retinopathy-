import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';
import 'auth_screen.dart';
import 'home_screen.dart';
import 'database/app_database.dart';
import 'database/screening_record.dart';

// ─────────────────────────────────────────────────────────────────────────────
// CONSTANTS
// ─────────────────────────────────────────────────────────────────────────────

// TODO: Replace with your host PC LAN IP, for example: http://192.168.1.69:8000
const String _apiBaseUrl = 'http://192.168.120.1:8000';
const Duration _requestTimeout = Duration(seconds: 45);

// Stage metadata
const List<_StageInfo> _drStages = [
  _StageInfo(
    index: 0,
    label: 'Healthy',
    shortLabel: 'Healthy',
    color: Color(0xFF1B8E59),
    lightColor: Color(0xFFEAF7F0),
    icon: Icons.check_circle_outline_rounded,
  ),
  _StageInfo(
    index: 1,
    label: 'Mild DR',
    shortLabel: 'Mild',
    color: Color(0xFF2E86AB),
    lightColor: Color(0xFFE8F4F8),
    icon: Icons.warning_amber_rounded,
  ),
  _StageInfo(
    index: 2,
    label: 'Moderate DR',
    shortLabel: 'Moderate',
    color: Color(0xFFE07B39),
    lightColor: Color(0xFFFDF3EC),
    icon: Icons.warning_rounded,
  ),
  _StageInfo(
    index: 3,
    label: 'Severe DR',
    shortLabel: 'Severe',
    color: Color(0xFFD64045),
    lightColor: Color(0xFFFDECEC),
    icon: Icons.error_outline_rounded,
  ),
  _StageInfo(
    index: 4,
    label: 'Proliferative DR',
    shortLabel: 'Proliferative',
    color: Color(0xFF8B0000),
    lightColor: Color(0xFFF9E5E5),
    icon: Icons.dangerous_outlined,
  ),
];

// ─────────────────────────────────────────────────────────────────────────────
// DATA MODELS
// ─────────────────────────────────────────────────────────────────────────────

class _StageInfo {
  const _StageInfo({
    required this.index,
    required this.label,
    required this.shortLabel,
    required this.color,
    required this.lightColor,
    required this.icon,
  });

  final int index;
  final String label;
  final String shortLabel;
  final Color color;
  final Color lightColor;
  final IconData icon;
}

class _PredictionResult {
  const _PredictionResult({
    required this.prediction,
    required this.label,
    required this.probability,
    required this.stageLabel,
    required this.stagePrediction,
    required this.stageProbs,
    required this.heatmapBytes,
    required this.overlayBytes,
    required this.inferenceMs,
  });

  final int prediction; // 0=Healthy, 1=DR detected (binary)
  final String label; // e.g. "Healthy"
  final double probability; // Stage-1 sigmoid prob
  final String stageLabel; // e.g. "Mild DR"
  final int stagePrediction; // 0–4
  final List<double> stageProbs; // 5-class distribution
  final Uint8List? heatmapBytes;
  final Uint8List? overlayBytes;
  final int inferenceMs;

  bool get isDrDetected => prediction == 1;
}

enum _VisualizationMode { original, heatmap, overlay }

// ─────────────────────────────────────────────────────────────────────────────
// APP ROOT
// ─────────────────────────────────────────────────────────────────────────────

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  bool _isLoggedIn = false;
  bool _showSplash = true;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) setState(() => _showSplash = false);
    });
  }

  void _handleLoginSuccess() => setState(() => _isLoggedIn = true);
  void _handleLogout() => setState(() => _isLoggedIn = false);

  void _startScreening(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ImageScreen(onBack: () => Navigator.of(context).pop()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(),
      home: _showSplash
          ? const AppStartupScreen()
          : _isLoggedIn
          ? HomeScreen(
              onStartScreening: _startScreening,
              onLogout: _handleLogout,
            )
          : AuthScreen(onLoginSuccess: _handleLoginSuccess),
    );
  }

  ThemeData _buildTheme() {
    const Color primary = Color(0xFF0A4F6B);
    const Color secondary = Color(0xFF1A8E84);
    const Color surface = Color(0xFFF4F8FA);

    return ThemeData(
      colorScheme: const ColorScheme.light(
        primary: primary,
        secondary: secondary,
        surface: surface,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
      ),
      fontFamily: 'Georgia',
      useMaterial3: true,
      scaffoldBackgroundColor: surface,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: Color(0xFF0D2E3A),
        titleTextStyle: TextStyle(
          color: Color(0xFF0D2E3A),
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
          fontFamily: 'Georgia',
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFCFDEE4)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFCFDEE4)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primary, width: 1.5),
        ),
        labelStyle: const TextStyle(color: Color(0xFF5A7A87)),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          textStyle: WidgetStateProperty.all(
            const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: primary,
        thumbColor: primary,
        inactiveTrackColor: Color(0xFFCFDEE4),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SPLASH / STARTUP SCREEN (unchanged from original)
// ─────────────────────────────────────────────────────────────────────────────

class AppStartupScreen extends StatefulWidget {
  const AppStartupScreen({super.key});

  @override
  State<AppStartupScreen> createState() => _AppStartupScreenState();
}

class _AppStartupScreenState extends State<AppStartupScreen> {
  late final VideoPlayerController _ctrl;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _ctrl = VideoPlayerController.asset('assets/branding/nayan_animation.mp4')
      ..setLooping(true)
      ..setVolume(0);
    _ctrl.initialize().then((_) {
      if (!mounted) return;
      _ctrl.play();
      setState(() => _ready = true);
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF4F9FB), Color(0xFFE6F0F3), Color(0xFFFCFAF6)],
          ),
        ),
        child: Stack(
          children: [
            _decorCircle(
              top: -70,
              right: -40,
              size: 210,
              color: const Color(0x220A5D73),
            ),
            _decorCircle(
              bottom: -100,
              left: -70,
              size: 250,
              color: const Color(0x221A8E84),
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _LogoCircle(controller: _ctrl, ready: _ready),
                  const SizedBox(height: 20),
                  const Text(
                    'नयन',
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0A4F6B),
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Diabetic Retinopathy Screening',
                    style: TextStyle(fontSize: 14, color: Color(0xFF4E6F7B)),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: 140,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: const LinearProgressIndicator(minHeight: 3),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Positioned _decorCircle({
    double? top,
    double? bottom,
    double? left,
    double? right,
    required double size,
    required Color color,
  }) {
    return Positioned(
      top: top,
      bottom: bottom,
      left: left,
      right: right,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      ),
    );
  }
}

class _LogoCircle extends StatelessWidget {
  const _LogoCircle({required this.controller, required this.ready});
  final VideoPlayerController controller;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 140,
      height: 140,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFD0E4EA)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A0A4F6B),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: ClipOval(
        child: ready
            ? FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: controller.value.size.width,
                  height: controller.value.size.height,
                  child: VideoPlayer(controller),
                ),
              )
            : Padding(
                padding: const EdgeInsets.all(20),
                child: Image.asset(
                  'assets/branding/नयन.png',
                  fit: BoxFit.contain,
                ),
              ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// MAIN SCREENING SCREEN
// ─────────────────────────────────────────────────────────────────────────────

class ImageScreen extends StatefulWidget {
  final VoidCallback onBack;
  const ImageScreen({super.key, required this.onBack});

  @override
  State<ImageScreen> createState() => _ImageScreenState();
}

class _ImageScreenState extends State<ImageScreen>
    with TickerProviderStateMixin {
  // ── state
  final ImagePicker _picker = ImagePicker();
  final AppDatabase _db = AppDatabase.instance;

  XFile? _selectedImage;
  Uint8List? _selectedImageBytes;

  bool _isLoading = false;
  bool _isPreludeRunning = false;

  _PredictionResult? _result;
  String? _errorText;
  int? _savedRecordId;

  _VisualizationMode _vizMode = _VisualizationMode.original;

  // ── patient form
  final _nameCtrl = TextEditingController();
  final _patientIdCtrl = TextEditingController();
  final _ageCtrl = TextEditingController();
  final _durationCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String _gender = 'Male';
  String _diabetesType = 'Type 2';
  String _eyeSide = 'Left';

  // ── animation
  late final AnimationController _resultAnimCtrl;
  late final Animation<double> _resultFadeAnim;

  // ── loading video
  late final VideoPlayerController _loadingVideoCtrl;
  bool _loadingVideoReady = false;

  @override
  void initState() {
    super.initState();
    _db.init();

    _resultAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _resultFadeAnim = CurvedAnimation(
      parent: _resultAnimCtrl,
      curve: Curves.easeOutCubic,
    );

    _loadingVideoCtrl =
        VideoPlayerController.asset('assets/branding/nayan_animation.mp4')
          ..setLooping(true)
          ..setVolume(0);
    _loadingVideoCtrl.initialize().then((_) {
      if (!mounted) return;
      setState(() => _loadingVideoReady = true);
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _patientIdCtrl.dispose();
    _ageCtrl.dispose();
    _durationCtrl.dispose();
    _notesCtrl.dispose();
    _resultAnimCtrl.dispose();
    _loadingVideoCtrl.dispose();
    super.dispose();
  }

  // ── API call ────────────────────────────────────────────────────────────────

  Future<_PredictionResult> _callApi(Uint8List imageBytes) async {
    final sw = Stopwatch()..start();

    final uri = Uri.parse('$_apiBaseUrl/predict');
    final request = http.MultipartRequest('POST', uri)
      ..files.add(
        http.MultipartFile.fromBytes(
          'image',
          imageBytes,
          filename: 'fundus.jpg',
        ),
      );

    final http.StreamedResponse streamed;
    try {
      streamed = await request.send().timeout(_requestTimeout);
    } on TimeoutException {
      throw const _ApiException(
        'Connection timed out. Ensure your device is on the same Wi-Fi network as the host PC.',
      );
    } on SocketException catch (e) {
      throw _ApiException(
        'Cannot reach server at $_apiBaseUrl. Check Wi-Fi and confirm the server is running.\n\nDetails: $e',
      );
    }

    sw.stop();
    final body = await streamed.stream.bytesToString();

    if (streamed.statusCode != 200) {
      throw _ApiException('Server error ${streamed.statusCode}: $body');
    }

    final Map<String, dynamic> data;
    try {
      data = jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {
      throw const _ApiException('Unexpected server response (not valid JSON).');
    }

    // parse stage_probs
    final rawProbs = data['stage_probs'];
    final List<double> stageProbs = rawProbs is List
        ? rawProbs.map((e) => (e as num).toDouble()).toList()
        : List<double>.filled(5, 0.0);

    Uint8List? heatmapBytes;
    Uint8List? overlayBytes;
    final heatmapStr = data['heatmap']?.toString() ?? '';
    final overlayStr = data['overlay']?.toString() ?? '';
    if (heatmapStr.isNotEmpty) heatmapBytes = base64Decode(heatmapStr);
    if (overlayStr.isNotEmpty) overlayBytes = base64Decode(overlayStr);

    return _PredictionResult(
      prediction: (data['prediction'] as num?)?.toInt() ?? 0,
      label: data['label']?.toString() ?? 'Unknown',
      probability: (data['probability'] as num?)?.toDouble() ?? 0.0,
      stageLabel: data['stage_label']?.toString() ?? 'Unknown',
      stagePrediction: (data['stage_prediction'] as num?)?.toInt() ?? 0,
      stageProbs: stageProbs,
      heatmapBytes: heatmapBytes,
      overlayBytes: overlayBytes,
      inferenceMs: sw.elapsedMilliseconds,
    );
  }

  // ── flow ────────────────────────────────────────────────────────────────────

  Future<void> _pickImage(ImageSource source) async {
    final XFile? file = await _picker.pickImage(
      source: source,
      imageQuality: 90,
      maxWidth: 1600,
      maxHeight: 1600,
    );
    if (file == null) return;

    Uint8List? bytes;
    if (kIsWeb) bytes = await file.readAsBytes();

    setState(() {
      _selectedImage = file;
      _selectedImageBytes = bytes;
      _result = null;
      _errorText = null;
      _savedRecordId = null;
      _vizMode = _VisualizationMode.original;
      _notesCtrl.clear();
    });
    _resultAnimCtrl.reset();
  }

  Future<void> _startDetectionFlow() async {
    if (_selectedImage == null) {
      _showError('Please select a fundus image first.');
      return;
    }

    if (_loadingVideoReady) {
      _loadingVideoCtrl.seekTo(Duration.zero);
      _loadingVideoCtrl.play();
    }

    setState(() {
      _isPreludeRunning = true;
      _errorText = null;
    });

    try {
      await _showPreludeDialog();
      if (!mounted) return;
      await _runDetection();
    } finally {
      if (mounted) setState(() => _isPreludeRunning = false);
      if (_loadingVideoReady) _loadingVideoCtrl.pause();
    }
  }

  Future<void> _runDetection() async {
    setState(() {
      _isLoading = true;
      _errorText = null;
    });

    try {
      final imageBytes = kIsWeb
          ? (_selectedImageBytes ??
                (throw const _ApiException('Image bytes unavailable.')))
          : await _selectedImage!.readAsBytes();

      final result = await _callApi(imageBytes);

      setState(() {
        _result = result;
        _vizMode = _VisualizationMode.original;
        _isLoading = false;
      });

      _resultAnimCtrl.forward();
      await _saveToDatabase(result);
    } on _ApiException catch (e) {
      setState(() {
        _errorText = e.message;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorText = 'Unexpected error: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _showPreludeDialog() async {
    const phases = [
      'Calibrating image...',
      'Focusing retinal features...',
      'Starting inference...',
    ];
    final notifier = ValueNotifier<int>(0);

    final timer = Timer.periodic(const Duration(milliseconds: 750), (t) {
      final next = notifier.value + 1;
      if (next >= phases.length) {
        t.cancel();
        if (mounted && Navigator.of(context, rootNavigator: true).canPop()) {
          Navigator.of(context, rootNavigator: true).pop();
        }
      } else {
        notifier.value = next;
      }
    });

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
          child: ValueListenableBuilder<int>(
            valueListenable: notifier,
            builder: (_, phase, __) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: const BoxDecoration(
                    color: Color(0xFFE8F4F8),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.remove_red_eye_outlined,
                    color: Color(0xFF0A4F6B),
                    size: 34,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  phases[phase],
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0D2E3A),
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Analyzing retina features...',
                  style: TextStyle(fontSize: 13, color: Color(0xFF5A7A87)),
                ),
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(40),
                  child: const LinearProgressIndicator(minHeight: 5),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    timer.cancel();
    notifier.dispose();
  }

  Future<void> _saveToDatabase(_PredictionResult result) async {
    final record = ScreeningRecord(
      patientName: _nameCtrl.text.trim(),
      patientId: _patientIdCtrl.text.trim(),
      age: int.tryParse(_ageCtrl.text.trim()),
      gender: _gender,
      diabetesType: _diabetesType,
      diabetesDurationYears: int.tryParse(_durationCtrl.text.trim()),
      eyeSide: _eyeSide,
      label: result.label,
      confidence: result.probability,
      predictedStageLabel: result.stageLabel,
      notes: _notesCtrl.text.trim(),
      source: 'unified-5stage-api',
      createdAt: DateTime.now(),
    );
    final id = await _db.insertScreening(record);
    if (mounted) setState(() => _savedRecordId = id);
  }

  Future<void> _saveNotes() async {
    if (_savedRecordId == null) {
      _showSnack('No record to update yet.');
      return;
    }
    await _db.updateNotes(_savedRecordId!, _notesCtrl.text.trim());
    if (mounted) _showSnack('Notes saved.');
  }

  void _clearAll() {
    setState(() {
      _selectedImage = null;
      _selectedImageBytes = null;
      _result = null;
      _errorText = null;
      _savedRecordId = null;
      _vizMode = _VisualizationMode.original;
      _notesCtrl.clear();
    });
    _resultAnimCtrl.reset();
  }

  void _showError(String msg) => setState(() => _errorText = msg);

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // ── build ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isBusy = _isLoading || _isPreludeRunning;
    final hasResult = _result != null;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: _buildAppBar(),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF4F9FB), Color(0xFFE6F0F3), Color(0xFFFCFAF6)],
          ),
        ),
        child: Stack(
          children: [
            _buildDecorCircle(top: -80, right: -50, size: 220),
            _buildDecorCircle(
              bottom: -90,
              left: -60,
              size: 240,
              secondary: true,
            ),
            SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildHeader(),
                        const SizedBox(height: 12),
                        _buildDisclaimerBanner(),
                        const SizedBox(height: 12),
                        _buildPatientForm(),
                        const SizedBox(height: 12),
                        _buildImageCard(isBusy),
                        if (hasResult) ...[
                          const SizedBox(height: 12),
                          _buildVisualizationToggle(),
                          const SizedBox(height: 12),
                        ],
                        const SizedBox(height: 12),
                        _buildActionButtons(isBusy),
                        if (isBusy) ...[
                          const SizedBox(height: 12),
                          _buildLoadingIndicator(),
                        ],
                        if (_errorText != null) ...[
                          const SizedBox(height: 12),
                          _buildErrorCard(),
                        ],
                        if (hasResult) ...[
                          const SizedBox(height: 12),
                          _buildResultPanel(),
                          const SizedBox(height: 12),
                          _buildNotesCard(),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── UI components ───────────────────────────────────────────────────────────

  AppBar _buildAppBar() {
    return AppBar(
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Icon(
            Icons.remove_red_eye_outlined,
            size: 20,
            color: Color(0xFF0A4F6B),
          ),
          SizedBox(width: 8),
          Text('Nayan'),
        ],
      ),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
        onPressed: widget.onBack,
      ),
    );
  }

  Widget _buildDecorCircle({
    double? top,
    double? bottom,
    double? left,
    double? right,
    required double size,
    bool secondary = false,
  }) {
    return Positioned(
      top: top,
      bottom: bottom,
      left: left,
      right: right,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: secondary ? const Color(0x1A1A8E84) : const Color(0x1A0A4F6B),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0EEF3),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.biotech_outlined,
                  color: Color(0xFF0A4F6B),
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DR Screening',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0D2E3A),
                        letterSpacing: 0.2,
                      ),
                    ),
                    Text(
                      'Unified 5-Stage Joint Probability System',
                      style: TextStyle(fontSize: 12, color: Color(0xFF5A7A87)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDisclaimerBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF4C77D)),
      ),
      child: const Row(
        children: [
          Icon(Icons.info_outline_rounded, color: Color(0xFF8A5B08), size: 18),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'AI screening support only. Always confirm with clinical evaluation.',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF734A05),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPatientForm() {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            title: 'Patient Information',
            icon: Icons.person_outlined,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Patient Name',
                    prefixIcon: Icon(Icons.badge_outlined, size: 18),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _patientIdCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Patient ID',
                    prefixIcon: Icon(Icons.tag_rounded, size: 18),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ageCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Age (years)',
                    prefixIcon: Icon(Icons.cake_outlined, size: 18),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _gender,
                  decoration: const InputDecoration(
                    labelText: 'Gender',
                    prefixIcon: Icon(Icons.person_outline, size: 18),
                  ),
                  items: ['Male', 'Female', 'Other']
                      .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                      .toList(),
                  onChanged: (v) => setState(() => _gender = v ?? _gender),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _diabetesType,
                  decoration: const InputDecoration(
                    labelText: 'Diabetes Type',
                    prefixIcon: Icon(
                      Icons.medical_information_outlined,
                      size: 18,
                    ),
                  ),
                  items: ['Type 1', 'Type 2', 'Unknown']
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (v) =>
                      setState(() => _diabetesType = v ?? _diabetesType),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _durationCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Duration (years)',
                    prefixIcon: Icon(Icons.timeline_outlined, size: 18),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: 'Left',
                label: Text('Left Eye'),
                icon: Icon(Icons.visibility_outlined, size: 16),
              ),
              ButtonSegment(
                value: 'Right',
                label: Text('Right Eye'),
                icon: Icon(Icons.visibility_outlined, size: 16),
              ),
            ],
            selected: {_eyeSide},
            onSelectionChanged: (s) => setState(() => _eyeSide = s.first),
          ),
        ],
      ),
    );
  }

  Widget _buildImageCard(bool isBusy) {
    return _Card(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: AspectRatio(aspectRatio: 1.0, child: _buildImageContent()),
      ),
    );
  }

  Widget _buildImageContent() {
    if (_result != null) {
      switch (_vizMode) {
        case _VisualizationMode.original:
          return _buildImageWidget();
        case _VisualizationMode.heatmap:
          if (_result!.heatmapBytes != null) {
            return Image.memory(_result!.heatmapBytes!, fit: BoxFit.cover);
          }
          return _buildNoVizPlaceholder('No heatmap available');
        case _VisualizationMode.overlay:
          if (_result!.overlayBytes != null) {
            return Image.memory(_result!.overlayBytes!, fit: BoxFit.cover);
          }
          return _buildNoVizPlaceholder('No overlay available');
      }
    }

    if (_selectedImage != null) return _buildImageWidget();
    return _buildEmptyImagePlaceholder();
  }

  Widget _buildImageWidget() {
    if (kIsWeb && _selectedImageBytes != null) {
      return Image.memory(_selectedImageBytes!, fit: BoxFit.cover);
    }
    if (_selectedImage != null) {
      return Image.file(File(_selectedImage!.path), fit: BoxFit.cover);
    }
    return _buildEmptyImagePlaceholder();
  }

  Widget _buildEmptyImagePlaceholder() {
    return Container(
      color: const Color(0xFFF0F6F8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: const Color(0xFFD8E9EE),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.remove_red_eye_outlined,
              size: 38,
              color: Color(0xFF5A7A87),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'No fundus image selected',
            style: TextStyle(
              color: Color(0xFF5A7A87),
              fontWeight: FontWeight.w600,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Use the buttons below to capture or upload',
            style: TextStyle(color: Color(0xFF8AA5AF), fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildNoVizPlaceholder(String message) {
    return Container(
      color: const Color(0xFFF0F6F8),
      child: Center(
        child: Text(
          message,
          style: const TextStyle(color: Color(0xFF5A7A87), fontSize: 15),
        ),
      ),
    );
  }

  Widget _buildVisualizationToggle() {
    final result = _result!;
    final hasHeatmap = result.heatmapBytes != null;
    final hasOverlay = result.overlayBytes != null;

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(title: 'Visualization', icon: Icons.layers_outlined),
          const SizedBox(height: 10),
          SegmentedButton<_VisualizationMode>(
            segments: [
              const ButtonSegment(
                value: _VisualizationMode.original,
                label: Text('Original'),
                icon: Icon(Icons.image_outlined, size: 15),
              ),
              ButtonSegment(
                value: _VisualizationMode.heatmap,
                label: const Text('Heatmap'),
                icon: const Icon(Icons.thermostat_outlined, size: 15),
                enabled: hasHeatmap,
              ),
              ButtonSegment(
                value: _VisualizationMode.overlay,
                label: const Text('Overlay'),
                icon: const Icon(Icons.blur_on_outlined, size: 15),
                enabled: hasOverlay,
              ),
            ],
            selected: {_vizMode},
            onSelectionChanged: (s) => setState(() => _vizMode = s.first),
          ),
          const SizedBox(height: 8),
          Text(
            _vizModeDescription(),
            style: const TextStyle(fontSize: 12, color: Color(0xFF7A9BAA)),
          ),
        ],
      ),
    );
  }

  String _vizModeDescription() {
    switch (_vizMode) {
      case _VisualizationMode.original:
        return 'Original fundus image as captured.';
      case _VisualizationMode.heatmap:
        return 'Raw Grad-CAM heatmap — warmer regions indicate model attention.';
      case _VisualizationMode.overlay:
        return 'Blended overlay of heatmap over the original fundus image.';
    }
  }

  Widget _buildActionButtons(bool isBusy) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: isBusy ? null : () => _pickImage(ImageSource.camera),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Camera'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0A4F6B),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: isBusy
                    ? null
                    : () => _pickImage(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Gallery'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF1A8E84),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: isBusy ? null : _startDetectionFlow,
          icon: isBusy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.analytics_outlined),
          label: Text(
            _isLoading
                ? 'Running Inference...'
                : _isPreludeRunning
                ? 'Preparing Scan...'
                : 'Run Screening',
          ),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF0D2E3A),
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: isBusy ? null : _clearAll,
          icon: const Icon(Icons.layers_clear_outlined, size: 18),
          label: const Text('Clear'),
        ),
      ],
    );
  }

  Widget _buildLoadingIndicator() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFCFDEE4)),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Text(
              'Analyzing retina features...',
              style: TextStyle(
                color: Color(0xFF244C59),
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard() {
    final isConnErr =
        _errorText!.contains('Wi-Fi') ||
        _errorText!.contains('reach server') ||
        _errorText!.contains('timed out');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF0F0),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFFB9B9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.error_outline_rounded,
                color: Color(0xFFB71C1C),
                size: 20,
              ),
              SizedBox(width: 8),
              Text(
                'Screening Failed',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF8C1717),
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _errorText!,
            style: const TextStyle(color: Color(0xFF8C1717), fontSize: 13),
          ),
          if (isConnErr) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E6),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFF4C77D)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.wifi_outlined, color: Color(0xFF8A5B08), size: 16),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Make sure your phone and the host PC are connected to the same Wi-Fi network, and the FastAPI server is running.',
                      style: TextStyle(
                        color: Color(0xFF734A05),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildResultPanel() {
    final result = _result!;
    final stage = _drStages[result.stagePrediction.clamp(0, 4)];
    final isDr = result.isDrDetected;

    return FadeTransition(
      opacity: _resultFadeAnim,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Primary verdict
          _buildVerdictCard(result, stage, isDr),
          const SizedBox(height: 12),
          // ── 5-stage probability breakdown
          _buildStageProbabilityCard(result),
        ],
      ),
    );
  }

  Widget _buildVerdictCard(
    _PredictionResult result,
    _StageInfo stage,
    bool isDr,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDr
              ? [const Color(0xFFFFF0F0), const Color(0xFFFDF4F4)]
              : [const Color(0xFFEDF9F3), const Color(0xFFF2FAF5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDr ? const Color(0xFFFFB9B9) : const Color(0xFFA8DEAD),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: (isDr ? const Color(0xFFD64045) : const Color(0xFF1B8E59))
                .withValues(alpha: 0.1),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isDr
                        ? const Color(0xFFFFB9B9)
                        : const Color(0xFFA8DEAD),
                  ),
                ),
                child: Icon(
                  isDr
                      ? Icons.warning_amber_rounded
                      : Icons.check_circle_outline_rounded,
                  color: isDr
                      ? const Color(0xFFD64045)
                      : const Color(0xFF1B8E59),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isDr ? 'DR Detected' : 'No DR Detected',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: isDr
                            ? const Color(0xFF8C1717)
                            : const Color(0xFF1B5E35),
                      ),
                    ),
                    Text(
                      'Stage: ${stage.label}',
                      style: TextStyle(
                        fontSize: 13,
                        color: stage.color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFCFDEE4)),
                ),
                child: Text(
                  '${result.inferenceMs}ms',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF4E6F7B),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFCFDEE4)),
            ),
            child: Text(
              _buildRecommendation(result),
              style: const TextStyle(
                color: Color(0xFF244C59),
                fontSize: 14,
                fontWeight: FontWeight.w500,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _buildRecommendation(_PredictionResult result) {
    if (!result.isDrDetected) {
      if (result.probability < 0.2) {
        return 'No DR signal detected. Retinal appearance is within normal limits. Continue routine eye screening annually.';
      }
      return 'Low-confidence non-DR result. Consider retaking a clearer fundus image and scheduling a follow-up.';
    }

    switch (result.stagePrediction) {
      case 1:
        return 'Mild DR signs detected. Schedule ophthalmology consultation within 3–6 months. Optimize glycemic control.';
      case 2:
        return 'Moderate DR detected. Ophthalmology referral recommended within 1–3 months. Close HbA1c monitoring required.';
      case 3:
        return 'Severe DR detected. Urgent ophthalmology referral required. Risk of vision loss is significant.';
      case 4:
        return 'Proliferative DR detected. Emergency ophthalmology referral required. Immediate intervention may be necessary.';
      default:
        return 'DR signal detected. Please consult with an ophthalmologist for clinical evaluation.';
    }
  }

  Widget _buildStageProbabilityCard(_PredictionResult result) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            title: 'Clinical Probability Breakdown',
            icon: Icons.bar_chart_outlined,
          ),
          const SizedBox(height: 4),
          const Text(
            '5-class joint probability distribution',
            style: TextStyle(fontSize: 12, color: Color(0xFF7A9BAA)),
          ),
          const SizedBox(height: 14),
          ...List.generate(_drStages.length, (i) {
            final stage = _drStages[i];
            final prob = i < result.stageProbs.length
                ? result.stageProbs[i]
                : 0.0;
            final isHighest = i == result.stagePrediction;
            return _StageProbRow(
              stage: stage,
              probability: prob,
              isHighest: isHighest,
            );
          }),
        ],
      ),
    );
  }

  Widget _buildNotesCard() {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(title: 'Clinical Notes', icon: Icons.notes_outlined),
          const SizedBox(height: 12),
          TextField(
            controller: _notesCtrl,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: 'Camp remarks, referral details, or follow-up notes...',
              alignLabelWithHint: true,
              prefixIcon: Padding(
                padding: EdgeInsets.only(bottom: 56),
                child: Icon(Icons.edit_note_outlined, size: 20),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: _saveNotes,
              icon: const Icon(Icons.save_alt_outlined, size: 16),
              label: const Text('Save Notes'),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// STAGE PROBABILITY ROW
// ─────────────────────────────────────────────────────────────────────────────

class _StageProbRow extends StatelessWidget {
  const _StageProbRow({
    required this.stage,
    required this.probability,
    required this.isHighest,
  });

  final _StageInfo stage;
  final double probability;
  final bool isHighest;

  @override
  Widget build(BuildContext context) {
    final pct = (probability * 100).toStringAsFixed(1);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isHighest ? stage.lightColor : const Color(0xFFF7FAFB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isHighest
              ? stage.color.withValues(alpha: 0.4)
              : const Color(0xFFDCE8EA),
          width: isHighest ? 1.4 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                stage.icon,
                size: 16,
                color: isHighest ? stage.color : const Color(0xFF8AA5AF),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  stage.label,
                  style: TextStyle(
                    fontWeight: isHighest ? FontWeight.w700 : FontWeight.w500,
                    color: isHighest ? stage.color : const Color(0xFF4E6F7B),
                    fontSize: 14,
                  ),
                ),
              ),
              if (isHighest)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: stage.color,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'Highest',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              const SizedBox(width: 8),
              Text(
                '$pct%',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: isHighest ? stage.color : const Color(0xFF5A7A87),
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: probability.clamp(0.0, 1.0),
              minHeight: isHighest ? 7 : 5,
              backgroundColor: isHighest
                  ? stage.color.withValues(alpha: 0.15)
                  : const Color(0xFFDCE8EA),
              valueColor: AlwaysStoppedAnimation<Color>(
                isHighest ? stage.color : const Color(0xFFB0C9D1),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SHARED WIDGETS
// ─────────────────────────────────────────────────────────────────────────────

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFD6E5E8)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140E3342),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xFF0A4F6B)),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Color(0xFF0D2E3A),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ERROR TYPE
// ─────────────────────────────────────────────────────────────────────────────

class _ApiException implements Exception {
  const _ApiException(this.message);
  final String message;

  @override
  String toString() => message;
}
