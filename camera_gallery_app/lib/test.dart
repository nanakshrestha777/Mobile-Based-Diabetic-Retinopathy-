// import 'dart:convert';
// import 'dart:async';
// import 'dart:io';
// import 'dart:typed_data';

// import 'package:flutter/foundation.dart';
// import 'package:flutter/material.dart';
// import 'package:image_picker/image_picker.dart';
// import 'package:http/http.dart' as http;
// import 'package:video_player/video_player.dart';
// import 'auth_screen.dart';
// import 'home_screen.dart';
// import 'database/app_database.dart';
// import 'database/screening_record.dart';

// class _LocalInferenceResult {
//   _LocalInferenceResult({
//     required this.label,
//     required this.confidence,
//     required this.predictedStageLabel,
//     required this.stage1Prediction,
//     required this.severityStage,

//     required this.overlayBytes,
//     required this.highlightedBytes,
//     required this.detectedRegion,
//     required this.summary,
//     required this.inferenceLatencyMs,
//   });

//   final String label;
//   final double confidence;
//   final String predictedStageLabel;
//   final int stage1Prediction;
//   final String severityStage;
//   final Uint8List? overlayBytes;

//   final Uint8List? highlightedBytes;
//   final String detectedRegion;
//   final String summary;
//   final int? inferenceLatencyMs;
// }

// // Use your PC LAN IP so the phone can reach the FastAPI server.
// // Example: http://192.168.1.69:8000
// const String _gradCamApiBaseUrl = 'http://192.168.1.69:8000';

// void main() {
//   runApp(const MyApp());
// }

// class MyApp extends StatefulWidget {
//   const MyApp({super.key});

//   @override
//   State<MyApp> createState() => _MyAppState();
// }

// class _MyAppState extends State<MyApp> {
//   bool _isLoggedIn = false;
//   bool _showSplash = true;

//   @override
//   void initState() {
//     super.initState();
//     Future.delayed(const Duration(seconds: 4), () {
//       if (mounted) {
//         setState(() {
//           _showSplash = false;
//         });
//       }
//     });
//   }

//   void _handleLoginSuccess() {
//     setState(() {
//       _isLoggedIn = true;
//     });
//   }

//   void _handleLogout() {
//     setState(() {
//       _isLoggedIn = false;
//     });
//   }

//   void _startScreening(BuildContext context) {
//     Navigator.of(context).push(
//       MaterialPageRoute<void>(
//         builder: (BuildContext context) =>
//             ImageScreen(onBack: () => Navigator.of(context).pop()),
//       ),
//     );
//   }

//   @override
//   Widget build(BuildContext context) {
//     return MaterialApp(
//       debugShowCheckedModeBanner: false,
//       theme: ThemeData(
//         colorScheme: const ColorScheme.light(
//           primary: Color(0xFF0A5D73),
//           secondary: Color(0xFF1A8E84),
//           surface: Color(0xFFF2F7F7),
//         ),
//         fontFamily: 'Georgia',
//         useMaterial3: true,
//         appBarTheme: const AppBarTheme(
//           backgroundColor: Colors.transparent,
//           elevation: 0,
//           centerTitle: true,
//           titleTextStyle: TextStyle(
//             color: Color(0xFF0D2E3A),
//             fontSize: 21,
//             fontWeight: FontWeight.w700,
//             letterSpacing: 0.2,
//           ),
//         ),
//         inputDecorationTheme: InputDecorationTheme(
//           filled: true,
//           fillColor: const Color(0xFFFFFFFF),
//           border: OutlineInputBorder(
//             borderRadius: BorderRadius.circular(14),
//             borderSide: const BorderSide(color: Color(0xFFD3E2E6)),
//           ),
//           enabledBorder: OutlineInputBorder(
//             borderRadius: BorderRadius.circular(14),
//             borderSide: const BorderSide(color: Color(0xFFD3E2E6)),
//           ),
//           focusedBorder: OutlineInputBorder(
//             borderRadius: BorderRadius.circular(14),
//             borderSide: const BorderSide(color: Color(0xFF0A5D73), width: 1.3),
//           ),
//         ),
//       ),
//       home: _showSplash
//           ? const AppStartupScreen()
//           : _isLoggedIn
//           ? HomeScreen(
//               onStartScreening: _startScreening,
//               onLogout: _handleLogout,
//             )
//           : AuthScreen(onLoginSuccess: _handleLoginSuccess),
//     );
//   }
// }

// class AppStartupScreen extends StatefulWidget {
//   const AppStartupScreen({super.key});

//   @override
//   State<AppStartupScreen> createState() => _AppStartupScreenState();
// }

// class _AppStartupScreenState extends State<AppStartupScreen> {
//   late final VideoPlayerController _startupVideoController;
//   bool _isStartupVideoReady = false;

//   @override
//   void initState() {
//     super.initState();
//     _startupVideoController = VideoPlayerController.asset(
//       'assets/branding/nayan_animation.mp4',
//     );
//     _startupVideoController
//       ..setLooping(true)
//       ..setVolume(0);

//     _startupVideoController.initialize().then((_) {
//       if (!mounted) {
//         return;
//       }
//       _startupVideoController.play();
//       setState(() {
//         _isStartupVideoReady = true;
//       });
//     });
//   }

//   @override
//   void dispose() {
//     _startupVideoController.dispose();
//     super.dispose();
//   }

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       body: Container(
//         decoration: const BoxDecoration(
//           gradient: LinearGradient(
//             begin: Alignment.topLeft,
//             end: Alignment.bottomRight,
//             colors: [Color(0xFFF6FBFC), Color(0xFFE8F3F4), Color(0xFFFDFBF7)],
//           ),
//         ),
//         child: Stack(
//           children: [
//             Positioned(
//               top: -70,
//               right: -40,
//               child: Container(
//                 width: 210,
//                 height: 210,
//                 decoration: const BoxDecoration(
//                   shape: BoxShape.circle,
//                   color: Color(0x220A5D73),
//                 ),
//               ),
//             ),
//             Positioned(
//               bottom: -100,
//               left: -70,
//               child: Container(
//                 width: 250,
//                 height: 250,
//                 decoration: const BoxDecoration(
//                   shape: BoxShape.circle,
//                   color: Color(0x221A8E84),
//                 ),
//               ),
//             ),
//             Center(
//               child: Column(
//                 mainAxisSize: MainAxisSize.min,
//                 children: [
//                   Container(
//                     width: 295,
//                     height: 295,
//                     decoration: BoxDecoration(
//                       color: Colors.white.withValues(alpha: 0.92),
//                       shape: BoxShape.circle,
//                       border: Border.all(color: const Color(0xFFD8E7EA)),
//                       boxShadow: const [
//                         BoxShadow(
//                           color: Color(0x220E3342),
//                           blurRadius: 24,
//                           offset: Offset(0, 12),
//                         ),
//                       ],
//                     ),
//                     child: ClipOval(
//                       child: _isStartupVideoReady
//                           ? FittedBox(
//                               fit: BoxFit.cover,
//                               child: SizedBox(
//                                 width: _startupVideoController.value.size.width,
//                                 height:
//                                     _startupVideoController.value.size.height,
//                                 child: VideoPlayer(_startupVideoController),
//                               ),
//                             )
//                           : Padding(
//                               padding: const EdgeInsets.all(22),
//                               child: Image.asset(
//                                 'assets/branding/नयन.png',
//                                 fit: BoxFit.contain,
//                               ),
//                             ),
//                     ),
//                   ),
//                   const SizedBox(height: 18),
//                   const Text(
//                     'Loading diabetic retinopathy screen...',
//                     style: TextStyle(fontSize: 15, color: Color(0xFF4E6F7B)),
//                   ),
//                   const SizedBox(height: 18),
//                   const Text(
//                     'Please wait...',
//                     style: TextStyle(
//                       fontSize: 14,
//                       color: Color(0xFF4E6F7B),
//                       fontWeight: FontWeight.w600,
//                     ),
//                   ),
//                 ],
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }

// class ImageScreen extends StatefulWidget {
//   final VoidCallback onBack;

//   const ImageScreen({super.key, required this.onBack});

//   @override
//   State<ImageScreen> createState() => _ImageScreenState();
// }

// class _ImageScreenState extends State<ImageScreen> {
//   static const double _decisionThreshold = 0.5;

//   final ImagePicker _picker = ImagePicker();
//   final AppDatabase _appDatabase = AppDatabase.instance;
//   late final VideoPlayerController _loadingVideoController;
//   XFile? _selectedImage;
//   Uint8List? _selectedImageBytes;
//   bool _isLoadingVideoReady = false;

//   bool _isLoading = false;
//   bool _isPreludeRunning = false;
//   double _xaiIntensity = 0.65;
//   final TextEditingController _patientNameController = TextEditingController();
//   final TextEditingController _patientIdController = TextEditingController();
//   final TextEditingController _ageController = TextEditingController();
//   final TextEditingController _diabetesDurationController =
//       TextEditingController();
//   final TextEditingController _notesController = TextEditingController();
//   String _selectedGender = 'Male';
//   String _selectedDiabetesType = 'Type 2';
//   String _selectedEyeSide = 'Left';
//   String? _resultLabel;
//   int? _inferenceLatencyMs;
//   String? _predictedStageLabel;
//   double? _confidence;
//   String? _severityStage;
//   int? _stage1Prediction; // 0=Healthy, 1=DR detected

//   Uint8List? _xaiOverlayBytes;
//   Uint8List? _xaiHighlightedBytes;
//   String? _xaiDetectedRegion;
//   String? _xaiSummary;
//   String? _errorText;
//   String? _onDeviceStatus;
//   int? _savedRecordId;

//   @override
//   void initState() {
//     super.initState();
//     _appDatabase.init();
//     _initializeLoadingVideo();
//     _onDeviceStatus = 'Grad-CAM API screening ready.';
//   }

//   void _initializeLoadingVideo() {
//     _loadingVideoController = VideoPlayerController.asset(
//       'assets/branding/nayan_animation.mp4',
//     );
//     _loadingVideoController
//       ..setLooping(true)
//       ..setVolume(0);

//     _loadingVideoController.initialize().then((_) {
//       if (!mounted) {
//         return;
//       }
//       setState(() {
//         _isLoadingVideoReady = true;
//       });
//     });
//   }

//   Future<_LocalInferenceResult> _runGradCamInference(
//     Uint8List imageBytes,
//   ) async {
//     if (defaultTargetPlatform != TargetPlatform.android) {
//       throw StateError(
//         'This build is configured for Android Grad-CAM API inference only.',
//       );
//     }

//     final Stopwatch sw = Stopwatch()..start();
//     final Uri uri = Uri.parse('$_gradCamApiBaseUrl/predict');
//     final http.MultipartRequest request = http.MultipartRequest('POST', uri)
//       ..files.add(
//         http.MultipartFile.fromBytes(
//           'image',
//           imageBytes,
//           filename: 'fundus.jpg',
//         ),
//       );

//     final http.StreamedResponse streamedResponse = await request.send();
//     final String responseBody = await streamedResponse.stream.bytesToString();
//     sw.stop();

//     if (streamedResponse.statusCode != 200) {
//       throw StateError(
//         'Grad-CAM API failed (${streamedResponse.statusCode}): $responseBody',
//       );
//     }

//     final Map<String, dynamic> data =
//         jsonDecode(responseBody) as Map<String, dynamic>;
//     // Backend returns:
//     // - heatmap (base64 PNG) and overlay (base64 PNG)
//     // - prediction/label/probability and stage_* for ordinal stage-2
//     final String encodedHeatmap = (data['heatmap'] ?? '') as String;
//     final String encodedOverlay = (data['overlay'] ?? '') as String;

//     final Uint8List? heatmapBytes = encodedHeatmap.isEmpty
//         ? null
//         : base64Decode(encodedHeatmap);

//     final Uint8List? overlayBytes = encodedOverlay.isEmpty
//         ? null
//         : base64Decode(encodedOverlay);

//     // For now we only render the overlay image in UI (highlighted image can be
//     // introduced later by backend). Keep highlightedBytes null.
//     final Uint8List? highlightedBytes = null;

//     return _LocalInferenceResult(
//       label: (data['label'] ?? '').toString(),
//       confidence: (data['probability'] as num?)?.toDouble() ?? 0.0,
//       predictedStageLabel: (data['prediction'] as num?)?.toInt() == 1
//           ? 'DR'
//           : 'No_DR',
//       stage1Prediction: (data['prediction'] as num?)?.toInt() ?? 0,
//       severityStage: data['stage_label']?.toString() ?? 'No_DR',

//       overlayBytes: overlayBytes,
//       highlightedBytes: highlightedBytes,
//       detectedRegion: 'Grad-CAM heatmap',
//       summary: 'True Grad-CAM result from the backend API.',
//       inferenceLatencyMs: sw.elapsedMilliseconds,
//     );
//   }

//   bool _isReferableResult(String rawLabel) {
//     final String label = rawLabel.toLowerCase();
//     if (label.contains('no dr') || label.contains('negative')) {
//       return false;
//     }
//     if (label.contains('dr') ||
//         label.contains('positive') ||
//         label.contains('referable')) {
//       return true;
//     }
//     return false;
//   }

//   String _recommendation(String rawLabel, double confidence) {
//     final bool referable = _isReferableResult(rawLabel);
//     final int percent = (confidence * 100).round();

//     if (referable) {
//       if (percent >= 80) {
//         return 'Possible referable DR detected. Please book an ophthalmology consultation soon.';
//       }
//       return 'Possible DR signal found. Consider repeat capture and clinical review.';
//     }

//     if (percent >= 80) {
//       return 'No DR signal detected by this model. Continue routine eye screening.';
//     }
//     return 'Low-confidence non-DR result. Consider retaking a clearer fundus image.';
//   }

//   int? _parseIntegerOrNull(String raw) {
//     final String cleaned = raw.trim();
//     if (cleaned.isEmpty) {
//       return null;
//     }
//     return int.tryParse(cleaned);
//   }

//   Future<void> _saveDetectionToDatabase({
//     required String label,
//     required double confidence,
//     required String source,
//     String? predictedStageLabel,
//   }) async {
//     final ScreeningRecord record = ScreeningRecord(
//       patientName: _patientNameController.text.trim(),
//       patientId: _patientIdController.text.trim(),
//       age: _parseIntegerOrNull(_ageController.text),
//       gender: _selectedGender,
//       diabetesType: _selectedDiabetesType,
//       diabetesDurationYears: _parseIntegerOrNull(
//         _diabetesDurationController.text,
//       ),
//       eyeSide: _selectedEyeSide,
//       label: label,
//       confidence: confidence,
//       predictedStageLabel: predictedStageLabel,
//       notes: _notesController.text.trim(),
//       source: source,
//       createdAt: DateTime.now(),
//     );

//     final int id = await _appDatabase.insertScreening(record);
//     if (!mounted) {
//       return;
//     }
//     setState(() {
//       _savedRecordId = id;
//     });
//   }

//   Future<void> _saveNotesToDatabase() async {
//     if (_savedRecordId == null) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(
//           content: Text('No screening record available to update.'),
//         ),
//       );
//       return;
//     }

//     await _appDatabase.updateNotes(
//       _savedRecordId!,
//       _notesController.text.trim(),
//     );
//     if (!mounted) {
//       return;
//     }
//     ScaffoldMessenger.of(
//       context,
//     ).showSnackBar(const SnackBar(content: Text('Notes saved to history.')));
//   }

//   Future<void> _pickImage(ImageSource source) async {
//     final XFile? pickedFile = await _picker.pickImage(
//       source: source,
//       imageQuality: 85,
//       maxWidth: 1600,
//       maxHeight: 1600,
//     );
//     if (pickedFile == null) {
//       return;
//     }

//     Uint8List? imageBytes;
//     if (kIsWeb) {
//       imageBytes = await pickedFile.readAsBytes();
//     }

//     setState(() {
//       _selectedImage = pickedFile;
//       _selectedImageBytes = imageBytes;
//       _resultLabel = null;
//       _predictedStageLabel = null;
//       _severityStage = null;
//       _confidence = null;
//       _stage1Prediction = null;

//       _xaiOverlayBytes = null;
//       _xaiHighlightedBytes = null;
//       _xaiDetectedRegion = null;
//       _xaiSummary = null;
//       _errorText = null;
//     });
//   }

//   bool _validateDetectionInputs() {
//     if (_selectedImage == null) {
//       setState(() {
//         _errorText = 'Please select an image first.';
//       });
//       return false;
//     }
//     return true;
//   }

//   Future<void> _playPreRunAnimation() async {
//     if (!mounted) {
//       return;
//     }

//     const List<String> phases = <String>[
//       'Calibrating image...',
//       'Focusing retinal features...',
//       'Starting inference...',
//     ];
//     final ValueNotifier<int> phaseIndex = ValueNotifier<int>(0);

//     final Timer timer = Timer.periodic(const Duration(milliseconds: 700), (
//       Timer t,
//     ) {
//       final int next = phaseIndex.value + 1;
//       if (next >= phases.length) {
//         t.cancel();
//         if (mounted && Navigator.of(context, rootNavigator: true).canPop()) {
//           Navigator.of(context, rootNavigator: true).pop();
//         }
//       } else {
//         phaseIndex.value = next;
//       }
//     });

//     await showDialog<void>(
//       context: context,
//       barrierDismissible: false,
//       builder: (BuildContext context) {
//         return Dialog(
//           backgroundColor: Colors.white,
//           shape: RoundedRectangleBorder(
//             borderRadius: BorderRadius.circular(18),
//           ),
//           child: Padding(
//             padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
//             child: ValueListenableBuilder<int>(
//               valueListenable: phaseIndex,
//               builder: (BuildContext context, int value, Widget? child) {
//                 return Column(
//                   mainAxisSize: MainAxisSize.min,
//                   children: [
//                     ClipRRect(
//                       borderRadius: BorderRadius.circular(14),
//                       child: Container(
//                         width: 140,
//                         height: 90,
//                         color: const Color(0xFFF1F7F8),
//                         child: _isLoadingVideoReady
//                             ? FittedBox(
//                                 fit: BoxFit.cover,
//                                 child: SizedBox(
//                                   width:
//                                       _loadingVideoController.value.size.width,
//                                   height:
//                                       _loadingVideoController.value.size.height,
//                                   child: VideoPlayer(_loadingVideoController),
//                                 ),
//                               )
//                             : const Icon(
//                                 Icons.remove_red_eye_outlined,
//                                 color: Color(0xFF0A5D73),
//                                 size: 40,
//                               ),
//                       ),
//                     ),
//                     const SizedBox(height: 14),
//                     Text(
//                       phases[value],
//                       textAlign: TextAlign.center,
//                       style: const TextStyle(
//                         fontSize: 16,
//                         fontWeight: FontWeight.w700,
//                         color: Color(0xFF173E4F),
//                       ),
//                     ),
//                     const SizedBox(height: 10),
//                     ClipRRect(
//                       borderRadius: BorderRadius.circular(40),
//                       child: const LinearProgressIndicator(minHeight: 6),
//                     ),
//                   ],
//                 );
//               },
//             ),
//           ),
//         );
//       },
//     );

//     timer.cancel();
//     phaseIndex.dispose();
//   }

//   Future<void> _startDetectionFlow() async {
//     if (!_validateDetectionInputs()) {
//       return;
//     }

//     if (_isLoadingVideoReady) {
//       _loadingVideoController
//         ..seekTo(Duration.zero)
//         ..play();
//     }

//     setState(() {
//       _isPreludeRunning = true;
//       _errorText = null;
//     });

//     try {
//       await _playPreRunAnimation();
//       if (!mounted) {
//         return;
//       }
//       await _runDetection();
//     } finally {
//       if (mounted) {
//         setState(() {
//           _isPreludeRunning = false;
//         });
//       }
//       if (_isLoadingVideoReady) {
//         _loadingVideoController.pause();
//       }
//     }
//   }

//   Future<void> _runDetection() async {
//     if (!_validateDetectionInputs()) {
//       return;
//     }

//     setState(() {
//       _isLoading = true;
//       _errorText = null;
//     });

//     try {
//       final Uint8List imageBytes = kIsWeb
//           ? (_selectedImageBytes ??
//                 (throw Exception(
//                   'Selected image bytes are not available for web upload.',
//                 )))
//           : await _selectedImage!.readAsBytes();

//       final _LocalInferenceResult result = await _runGradCamInference(
//         imageBytes,
//       );

//       await Future.delayed(const Duration(milliseconds: 1200));

//       setState(() {
//         _resultLabel = result.label;
//         _predictedStageLabel = result.predictedStageLabel;
//         _stage1Prediction = result.stage1Prediction;
//         _severityStage = result.severityStage;
//         _confidence = result.confidence;

//         _xaiOverlayBytes = result.overlayBytes;
//         _xaiHighlightedBytes = result.highlightedBytes;
//         _xaiDetectedRegion = result.detectedRegion;
//         _xaiSummary = result.summary;
//         _errorText = null;
//         _inferenceLatencyMs = result.inferenceLatencyMs;
//         _onDeviceStatus =
//             'Grad-CAM API finished in ${(result.inferenceLatencyMs! / 1000).toStringAsFixed(2)}s';
//       });

//       await _saveDetectionToDatabase(
//         label: result.label,
//         confidence: result.confidence,
//         source: 'gradcam-api',
//         predictedStageLabel: result.predictedStageLabel,
//       );
//     } catch (e) {
//       setState(() {
//         _errorText = 'Could not run Grad-CAM API inference. Details: $e';
//       });
//     } finally {
//       setState(() {
//         _isLoading = false;
//       });
//     }
//   }

//   void _clearSelection() {
//     setState(() {
//       _selectedImage = null;
//       _selectedImageBytes = null;
//       _resultLabel = null;
//       _predictedStageLabel = null;
//       _confidence = null;
//       _xaiOverlayBytes = null;
//       _xaiHighlightedBytes = null;
//       _xaiDetectedRegion = null;
//       _xaiSummary = null;
//       _errorText = null;
//       _savedRecordId = null;
//       _notesController.clear();
//     });
//   }

//   @override
//   void dispose() {
//     _patientNameController.dispose();
//     _patientIdController.dispose();
//     _ageController.dispose();
//     _diabetesDurationController.dispose();
//     _notesController.dispose();
//     _loadingVideoController.dispose();
//     super.dispose();
//   }

//   @override
//   Widget build(BuildContext context) {
//     final bool hasResult = _resultLabel != null && _confidence != null;
//     final bool isBusy = _isLoading || _isPreludeRunning;
//     final bool isReferable = hasResult
//         ? _isReferableResult(_resultLabel!)
//         : false;

//     final Color panelColor = isReferable
//         ? const Color(0xFFFFEAEA)
//         : const Color(0xFFEAF8F0);

//     final Color panelBorderColor = isReferable
//         ? const Color(0xFFFFB7B7)
//         : const Color(0xFF9FDDBA);

//     return Scaffold(
//       extendBodyBehindAppBar: true,
//       appBar: AppBar(
//         title: const Text('Nayan'),
//         leading: IconButton(
//           icon: const Icon(Icons.arrow_back),
//           onPressed: widget.onBack,
//         ),
//       ),
//       body: Container(
//         decoration: const BoxDecoration(
//           gradient: LinearGradient(
//             begin: Alignment.topLeft,
//             end: Alignment.bottomRight,
//             colors: [Color(0xFFF6FBFC), Color(0xFFE5F0F2), Color(0xFFFDFBF7)],
//           ),
//         ),
//         child: Stack(
//           children: [
//             Positioned(
//               top: -80,
//               right: -50,
//               child: Container(
//                 width: 220,
//                 height: 220,
//                 decoration: const BoxDecoration(
//                   shape: BoxShape.circle,
//                   color: Color(0x2A0A5D73),
//                 ),
//               ),
//             ),
//             Positioned(
//               bottom: -90,
//               left: -60,
//               child: Container(
//                 width: 240,
//                 height: 240,
//                 decoration: const BoxDecoration(
//                   shape: BoxShape.circle,
//                   color: Color(0x221A8E84),
//                 ),
//               ),
//             ),
//             SafeArea(
//               child: SingleChildScrollView(
//                 padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
//                 child: Center(
//                   child: ConstrainedBox(
//                     constraints: const BoxConstraints(maxWidth: 620),
//                     child: Column(
//                       crossAxisAlignment: CrossAxisAlignment.stretch,
//                       children: [
//                         Container(
//                           padding: const EdgeInsets.all(18),
//                           decoration: BoxDecoration(
//                             color: Colors.white.withValues(alpha: 0.9),
//                             borderRadius: BorderRadius.circular(20),
//                             border: Border.all(color: const Color(0xFFDCE8EA)),
//                             boxShadow: const [
//                               BoxShadow(
//                                 color: Color(0x220E3342),
//                                 blurRadius: 18,
//                                 offset: Offset(0, 8),
//                               ),
//                             ],
//                           ),
//                           child: const Column(
//                             crossAxisAlignment: CrossAxisAlignment.start,
//                             children: [
//                               Text(
//                                 'Diabetic Retinopathy Screening',
//                                 style: TextStyle(
//                                   fontSize: 24,
//                                   fontWeight: FontWeight.w700,
//                                   color: Color(0xFF0D2E3A),
//                                 ),
//                               ),
//                               SizedBox(height: 6),
//                               Text(
//                                 'Stage 1 AI triage from fundus images.',
//                                 style: TextStyle(
//                                   color: Color(0xFF43616E),
//                                   fontSize: 15,
//                                 ),
//                               ),
//                             ],
//                           ),
//                         ),
//                         const SizedBox(height: 14),
//                         Container(
//                           padding: const EdgeInsets.all(12),
//                           decoration: BoxDecoration(
//                             color: const Color(0xFFFFF3DD),
//                             borderRadius: BorderRadius.circular(14),
//                             border: Border.all(color: const Color(0xFFF4C77D)),
//                           ),
//                           child: const Row(
//                             children: [
//                               Icon(
//                                 Icons.info_outline,
//                                 color: Color(0xFF8A5B08),
//                               ),
//                               SizedBox(width: 10),
//                               Expanded(
//                                 child: Text(
//                                   'Screening support only. Always confirm with clinical evaluation.',
//                                   style: TextStyle(
//                                     fontWeight: FontWeight.w600,
//                                     color: Color(0xFF734A05),
//                                   ),
//                                 ),
//                               ),
//                             ],
//                           ),
//                         ),
//                         const SizedBox(height: 14),
//                         Container(
//                           padding: const EdgeInsets.all(16),
//                           decoration: BoxDecoration(
//                             color: Colors.white.withValues(alpha: 0.9),
//                             borderRadius: BorderRadius.circular(18),
//                             border: Border.all(color: const Color(0xFFDCE8EA)),
//                           ),
//                           child: Column(
//                             crossAxisAlignment: CrossAxisAlignment.stretch,
//                             children: [
//                               const Text(
//                                 'Patient Info',
//                                 style: TextStyle(
//                                   fontSize: 18,
//                                   fontWeight: FontWeight.w700,
//                                   color: Color(0xFF0D2E3A),
//                                 ),
//                               ),
//                               const SizedBox(height: 12),
//                               Row(
//                                 children: [
//                                   Expanded(
//                                     child: TextField(
//                                       controller: _patientNameController,
//                                       decoration: const InputDecoration(
//                                         labelText: 'Name / ID',
//                                         hintText: 'Patient name or ID',
//                                         prefixIcon: Icon(Icons.badge_outlined),
//                                       ),
//                                     ),
//                                   ),
//                                   const SizedBox(width: 10),
//                                   Expanded(
//                                     child: TextField(
//                                       controller: _patientIdController,
//                                       decoration: const InputDecoration(
//                                         labelText: 'Patient ID',
//                                         hintText: 'Optional ID',
//                                         prefixIcon: Icon(
//                                           Icons.confirmation_number_outlined,
//                                         ),
//                                       ),
//                                     ),
//                                   ),
//                                 ],
//                               ),
//                               const SizedBox(height: 10),
//                               Row(
//                                 children: [
//                                   Expanded(
//                                     child: TextField(
//                                       controller: _ageController,
//                                       keyboardType: TextInputType.number,
//                                       decoration: const InputDecoration(
//                                         labelText: 'Age',
//                                         hintText: 'Years',
//                                         prefixIcon: Icon(Icons.cake_outlined),
//                                       ),
//                                     ),
//                                   ),
//                                   const SizedBox(width: 10),
//                                   Expanded(
//                                     child: DropdownButtonFormField<String>(
//                                       value: _selectedGender,
//                                       decoration: const InputDecoration(
//                                         labelText: 'Gender',
//                                         prefixIcon: Icon(Icons.person_outline),
//                                       ),
//                                       items: const [
//                                         DropdownMenuItem(
//                                           value: 'Male',
//                                           child: Text('Male'),
//                                         ),
//                                         DropdownMenuItem(
//                                           value: 'Female',
//                                           child: Text('Female'),
//                                         ),
//                                         DropdownMenuItem(
//                                           value: 'Other',
//                                           child: Text('Other'),
//                                         ),
//                                       ],
//                                       onChanged: (String? value) {
//                                         if (value == null) {
//                                           return;
//                                         }
//                                         setState(() {
//                                           _selectedGender = value;
//                                         });
//                                       },
//                                     ),
//                                   ),
//                                 ],
//                               ),
//                               const SizedBox(height: 10),
//                               DropdownButtonFormField<String>(
//                                 value: _selectedDiabetesType,
//                                 decoration: const InputDecoration(
//                                   labelText: 'Diabetes type',
//                                   prefixIcon: Icon(
//                                     Icons.medical_information_outlined,
//                                   ),
//                                 ),
//                                 items: const [
//                                   DropdownMenuItem(
//                                     value: 'Type 1',
//                                     child: Text('Type 1'),
//                                   ),
//                                   DropdownMenuItem(
//                                     value: 'Type 2',
//                                     child: Text('Type 2'),
//                                   ),
//                                   DropdownMenuItem(
//                                     value: 'Unknown',
//                                     child: Text('Unknown'),
//                                   ),
//                                 ],
//                                 onChanged: (String? value) {
//                                   if (value == null) {
//                                     return;
//                                   }
//                                   setState(() {
//                                     _selectedDiabetesType = value;
//                                   });
//                                 },
//                               ),
//                               const SizedBox(height: 10),
//                               TextField(
//                                 controller: _diabetesDurationController,
//                                 keyboardType: TextInputType.number,
//                                 decoration: const InputDecoration(
//                                   labelText: 'Diabetes duration',
//                                   hintText: 'Years',
//                                   prefixIcon: Icon(Icons.timeline_outlined),
//                                 ),
//                               ),
//                               const SizedBox(height: 10),
//                               SegmentedButton<String>(
//                                 segments: const [
//                                   ButtonSegment<String>(
//                                     value: 'Left',
//                                     label: Text('Left eye'),
//                                     icon: Icon(Icons.visibility_outlined),
//                                   ),
//                                   ButtonSegment<String>(
//                                     value: 'Right',
//                                     label: Text('Right eye'),
//                                     icon: Icon(Icons.visibility_outlined),
//                                   ),
//                                 ],
//                                 selected: <String>{_selectedEyeSide},
//                                 onSelectionChanged: (Set<String> selection) {
//                                   if (selection.isEmpty) {
//                                     return;
//                                   }
//                                   setState(() {
//                                     _selectedEyeSide = selection.first;
//                                   });
//                                 },
//                               ),
//                             ],
//                           ),
//                         ),
//                         const SizedBox(height: 14),
//                         AnimatedContainer(
//                           duration: const Duration(milliseconds: 280),
//                           curve: Curves.easeOutCubic,
//                           height: 380,
//                           decoration: BoxDecoration(
//                             borderRadius: BorderRadius.circular(18),
//                             color: Colors.white.withValues(alpha: 0.88),
//                             border: Border.all(
//                               color: const Color(0xFFD6E5E8),
//                               width: 1.2,
//                             ),
//                           ),
//                           child: ClipRRect(
//                             borderRadius: BorderRadius.circular(16),
//                             child: _selectedImage == null
//                                 ? const Center(
//                                     child: Column(
//                                       mainAxisAlignment:
//                                           MainAxisAlignment.center,
//                                       children: [
//                                         Icon(
//                                           Icons.visibility_outlined,
//                                           size: 44,
//                                           color: Color(0xFF587A86),
//                                         ),
//                                         SizedBox(height: 10),
//                                         Text(
//                                           'No fundus image selected',
//                                           style: TextStyle(
//                                             color: Color(0xFF4E6F7B),
//                                             fontWeight: FontWeight.w600,
//                                           ),
//                                         ),
//                                       ],
//                                     ),
//                                   )
//                                 : kIsWeb
//                                 ? Image.memory(
//                                     _selectedImageBytes!,
//                                     height: 380,
//                                     fit: BoxFit.cover,
//                                   )
//                                 : Image.file(
//                                     File(_selectedImage!.path),
//                                     height: 380,
//                                     width: double.infinity,
//                                     fit: BoxFit.cover,
//                                   ),
//                           ),
//                         ),
//                         if (hasResult) ...[
//                           const SizedBox(height: 14),
//                           Container(
//                             padding: const EdgeInsets.all(16),
//                             decoration: BoxDecoration(
//                               color: Colors.white.withValues(alpha: 0.9),
//                               borderRadius: BorderRadius.circular(18),
//                               border: Border.all(
//                                 color: const Color(0xFFDCE8EA),
//                               ),
//                             ),
//                             child: Column(
//                               crossAxisAlignment: CrossAxisAlignment.stretch,
//                               children: [
//                                 const Text(
//                                   'Notes after detection',
//                                   style: TextStyle(
//                                     fontSize: 18,
//                                     fontWeight: FontWeight.w700,
//                                     color: Color(0xFF0D2E3A),
//                                   ),
//                                 ),
//                                 const SizedBox(height: 10),
//                                 TextField(
//                                   controller: _notesController,
//                                   maxLines: 4,
//                                   decoration: const InputDecoration(
//                                     labelText: 'Free text notes',
//                                     hintText:
//                                         'Write camp remarks, referral details, or follow-up notes here',
//                                     alignLabelWithHint: true,
//                                     prefixIcon: Icon(Icons.notes_outlined),
//                                   ),
//                                 ),
//                                 const SizedBox(height: 10),
//                                 Align(
//                                   alignment: Alignment.centerRight,
//                                   child: OutlinedButton.icon(
//                                     onPressed: _saveNotesToDatabase,
//                                     icon: const Icon(Icons.save_alt_outlined),
//                                     label: const Text('Save Notes'),
//                                   ),
//                                 ),
//                               ],
//                             ),
//                           ),
//                         ],
//                         const SizedBox(height: 14),
//                         Container(
//                           padding: const EdgeInsets.all(12),
//                           decoration: BoxDecoration(
//                             color: const Color(0xFFF4FAFB),
//                             borderRadius: BorderRadius.circular(14),
//                             border: Border.all(color: const Color(0xFFD6E5E8)),
//                           ),
//                           child: Row(
//                             children: [
//                               const Icon(
//                                 Icons.memory_outlined,
//                                 size: 20,
//                                 color: Color(0xFF0A5D73),
//                               ),
//                               const SizedBox(width: 10),
//                               Expanded(
//                                 child: Text(
//                                   _onDeviceStatus ??
//                                       'Local on-device screening ready.',
//                                   style: const TextStyle(
//                                     color: Color(0xFF244C59),
//                                     fontWeight: FontWeight.w600,
//                                   ),
//                                 ),
//                               ),
//                             ],
//                           ),
//                         ),
//                         const SizedBox(height: 10),
//                         Row(
//                           children: [
//                             const Icon(
//                               Icons.tune,
//                               size: 18,
//                               color: Color(0xFF2B5968),
//                             ),
//                             const SizedBox(width: 8),
//                             Text(
//                               'Decision threshold: ${(_decisionThreshold * 100).toStringAsFixed(0)}%',
//                               style: const TextStyle(
//                                 fontWeight: FontWeight.w700,
//                                 color: Color(0xFF244C59),
//                               ),
//                             ),
//                           ],
//                         ),
//                         const SizedBox(height: 4),
//                         Text(
//                           'Explanation opacity: ${(100 * _xaiIntensity).round()}%',
//                           style: const TextStyle(
//                             color: Color(0xFF486370),
//                             fontWeight: FontWeight.w600,
//                           ),
//                         ),
//                         Slider(
//                           min: 0.25,
//                           max: 0.95,
//                           divisions: 14,
//                           value: _xaiIntensity,
//                           onChanged: isBusy
//                               ? null
//                               : (double value) {
//                                   setState(() {
//                                     _xaiIntensity = value;
//                                   });
//                                 },
//                         ),
//                         const SizedBox(height: 12),
//                         Row(
//                           children: [
//                             Expanded(
//                               child: FilledButton.icon(
//                                 onPressed: () => _pickImage(ImageSource.camera),
//                                 icon: const Icon(Icons.photo_camera_outlined),
//                                 label: const Text('Camera'),
//                                 style: FilledButton.styleFrom(
//                                   padding: const EdgeInsets.symmetric(
//                                     vertical: 14,
//                                   ),
//                                   backgroundColor: const Color(0xFF0A5D73),
//                                 ),
//                               ),
//                             ),
//                             const SizedBox(width: 10),
//                             Expanded(
//                               child: FilledButton.icon(
//                                 onPressed: () =>
//                                     _pickImage(ImageSource.gallery),
//                                 icon: const Icon(Icons.photo_library_outlined),
//                                 label: const Text('Gallery'),
//                                 style: FilledButton.styleFrom(
//                                   padding: const EdgeInsets.symmetric(
//                                     vertical: 14,
//                                   ),
//                                   backgroundColor: const Color(0xFF1A8E84),
//                                 ),
//                               ),
//                             ),
//                           ],
//                         ),
//                         const SizedBox(height: 12),
//                         FilledButton.icon(
//                           onPressed: isBusy ? null : _startDetectionFlow,
//                           icon: const Icon(Icons.analytics_outlined),
//                           label: Text(
//                             _isLoading
//                                 ? 'Running Inference...'
//                                 : _isPreludeRunning
//                                 ? 'Preparing Scan...'
//                                 : 'Run Screening',
//                           ),
//                           style: FilledButton.styleFrom(
//                             padding: const EdgeInsets.symmetric(vertical: 16),
//                             backgroundColor: const Color(0xFF133C55),
//                           ),
//                         ),
//                         const SizedBox(height: 10),
//                         SizedBox(
//                           width: double.infinity,
//                           child: OutlinedButton.icon(
//                             onPressed: isBusy ? null : _clearSelection,
//                             icon: const Icon(Icons.layers_clear),
//                             label: const Text('Clear'),
//                           ),
//                         ),
//                         if (isBusy) ...[
//                           const SizedBox(height: 12),
//                           ClipRRect(
//                             borderRadius: BorderRadius.circular(12),
//                             child: Container(
//                               height: 84,
//                               color: const Color(0xFFEAF3F5),
//                               child: _isLoadingVideoReady
//                                   ? FittedBox(
//                                       fit: BoxFit.cover,
//                                       child: SizedBox(
//                                         width: _loadingVideoController
//                                             .value
//                                             .size
//                                             .width,
//                                         height: _loadingVideoController
//                                             .value
//                                             .size
//                                             .height,
//                                         child: VideoPlayer(
//                                           _loadingVideoController,
//                                         ),
//                                       ),
//                                     )
//                                   : const LinearProgressIndicator(minHeight: 4),
//                             ),
//                           ),
//                         ],
//                         const SizedBox(height: 14),
//                         AnimatedSwitcher(
//                           duration: const Duration(milliseconds: 280),
//                           child: hasResult
//                               ? Container(
//                                   key: const ValueKey<String>('result'),
//                                   padding: const EdgeInsets.all(14),
//                                   decoration: BoxDecoration(
//                                     color: panelColor,
//                                     borderRadius: BorderRadius.circular(16),
//                                     border: Border.all(color: panelBorderColor),
//                                   ),
//                                   child: Column(
//                                     crossAxisAlignment:
//                                         CrossAxisAlignment.start,
//                                     children: [
//                                       Row(
//                                         children: [
//                                           Icon(
//                                             isReferable
//                                                 ? Icons.warning_amber_rounded
//                                                 : Icons.check_circle_outline,
//                                             color: isReferable
//                                                 ? const Color(0xFFC62828)
//                                                 : const Color(0xFF2E7D32),
//                                           ),
//                                           const SizedBox(width: 8),
//                                           Text(
//                                             isReferable
//                                                 ? 'Screening Flag: Referable'
//                                                 : 'Screening Flag: Non-Referable',
//                                             style: const TextStyle(
//                                               fontSize: 17,
//                                               fontWeight: FontWeight.w700,
//                                             ),
//                                           ),
//                                         ],
//                                       ),
//                                       const SizedBox(height: 8),
//                                       Text('Model Label: $_resultLabel'),
//                                       if (_inferenceLatencyMs != null) ...[
//                                         const SizedBox(height: 4),
//                                         Text(
//                                           'Inference Latency: $_inferenceLatencyMs ms',
//                                           style: TextStyle(
//                                             color: Colors.blueGrey,
//                                             fontSize: 14,
//                                             fontWeight: FontWeight.w500,
//                                           ),
//                                         ),
//                                       ],
//                                       if (_predictedStageLabel != null) ...[
//                                         const SizedBox(height: 4),
//                                         const SizedBox(height: 4),
//                                         Text('Stage-1: $_predictedStageLabel'),
//                                         const SizedBox(height: 4),
//                                         if (_severityStage != null)
//                                           Text('Stage-2: $_severityStage'),
//                                       ],
//                                       const SizedBox(height: 4),
//                                       const SizedBox(height: 8),
//                                       Container(
//                                         width: double.infinity,
//                                         padding: const EdgeInsets.symmetric(
//                                           horizontal: 12,
//                                           vertical: 10,
//                                         ),
//                                         decoration: BoxDecoration(
//                                           color: Colors.white,
//                                           borderRadius: BorderRadius.circular(
//                                             12,
//                                           ),
//                                           border: Border.all(
//                                             color: const Color(0xFFD6E5E8),
//                                           ),
//                                         ),
//                                         child: Text(
//                                           'Decision threshold: ${(_decisionThreshold * 100).toStringAsFixed(0)}%',
//                                           style: const TextStyle(
//                                             color: Color(0xFF244C59),
//                                             fontWeight: FontWeight.w600,
//                                           ),
//                                         ),
//                                       ),
//                                       const SizedBox(height: 10),
//                                       Text(
//                                         _recommendation(
//                                           _resultLabel!,
//                                           _confidence!,
//                                         ),
//                                       ),
//                                       if (_xaiDetectedRegion != null) ...[
//                                         const SizedBox(height: 8),
//                                         Text(
//                                           'Detected region: $_xaiDetectedRegion',
//                                           style: const TextStyle(
//                                             fontWeight: FontWeight.w600,
//                                             color: Color(0xFF244C59),
//                                           ),
//                                         ),
//                                       ],
//                                       if (_xaiSummary != null) ...[
//                                         const SizedBox(height: 4),
//                                         Text(
//                                           _xaiSummary!,
//                                           style: const TextStyle(
//                                             color: Color(0xFF486370),
//                                           ),
//                                         ),
//                                       ],
//                                       if (_xaiOverlayBytes != null) ...[
//                                         const SizedBox(height: 12),
//                                         const Text(
//                                           'Heatmap',
//                                           style: TextStyle(
//                                             fontWeight: FontWeight.w700,
//                                             color: Color(0xFF0D2E3A),
//                                           ),
//                                         ),
//                                         const SizedBox(height: 8),
//                                         ClipRRect(
//                                           borderRadius: BorderRadius.circular(
//                                             12,
//                                           ),
//                                           child: Opacity(
//                                             opacity: _xaiIntensity,
//                                             child: Image.memory(
//                                               _xaiOverlayBytes!,
//                                               fit: BoxFit.cover,
//                                             ),
//                                           ),
//                                         ),
//                                       ],
//                                       if (_xaiHighlightedBytes != null) ...[
//                                         const SizedBox(height: 12),
//                                         const Text(
//                                           'Highlighted image',
//                                           style: TextStyle(
//                                             fontWeight: FontWeight.w700,
//                                             color: Color(0xFF0D2E3A),
//                                           ),
//                                         ),
//                                         const SizedBox(height: 8),
//                                         ClipRRect(
//                                           borderRadius: BorderRadius.circular(
//                                             12,
//                                           ),
//                                           child: Image.memory(
//                                             _xaiHighlightedBytes!,
//                                             fit: BoxFit.cover,
//                                           ),
//                                         ),
//                                       ],
//                                     ],
//                                   ),
//                                 )
//                               : const SizedBox.shrink(),
//                         ),
//                         AnimatedSwitcher(
//                           duration: const Duration(milliseconds: 220),
//                           child: _errorText != null
//                               ? Container(
//                                   key: const ValueKey<String>('error'),
//                                   margin: const EdgeInsets.only(top: 10),
//                                   padding: const EdgeInsets.all(12),
//                                   decoration: BoxDecoration(
//                                     color: const Color(0xFFFFECEC),
//                                     borderRadius: BorderRadius.circular(14),
//                                     border: Border.all(
//                                       color: const Color(0xFFFFB9B9),
//                                     ),
//                                   ),
//                                   child: Row(
//                                     crossAxisAlignment:
//                                         CrossAxisAlignment.start,
//                                     children: [
//                                       const Icon(
//                                         Icons.error_outline,
//                                         color: Color(0xFFB71C1C),
//                                       ),
//                                       const SizedBox(width: 10),
//                                       Expanded(
//                                         child: Text(
//                                           _errorText!,
//                                           style: const TextStyle(
//                                             color: Color(0xFF8C1717),
//                                             fontWeight: FontWeight.w600,
//                                           ),
//                                         ),
//                                       ),
//                                     ],
//                                   ),
//                                 )
//                               : const SizedBox.shrink(),
//                         ),
//                       ],
//                     ),
//                   ),
//                 ),
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }
