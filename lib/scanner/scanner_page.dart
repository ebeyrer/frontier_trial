import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:frontier_trial/detection/cow_detector.dart';
import 'package:frontier_trial/detection/detection.dart';
import 'package:frontier_trial/scanner/detection_overlay.dart';
import 'package:frontier_trial/theme.dart';
import 'package:image_picker/image_picker.dart';

/// A bundled picture visitors can try without a photo of their own.
class SamplePhoto {
  const SamplePhoto(this.asset, this.title);
  final String asset;
  final String title;
}

const samplePhotos = [
  SamplePhoto('assets/samples/pasture.jpg', 'Pasture'),
  SamplePhoto('assets/samples/mixed-flock.jpg', 'Cow and sheep'),
  SamplePhoto('assets/samples/empty-field.jpg', 'Just a sheep'),
];

enum _Stage { empty, analyzing, result, error }

/// Pick or take a photo, run the model on it and show what it found.
class ScannerPage extends StatefulWidget {
  const ScannerPage({
    super.key,
    this.detector,
    this.browserDemo = false,
    bool? showSamples,
    this.badge,
    this.onSaveCow,
    this.actions = const [],
    this.timeout = const Duration(seconds: 60),
  }) : showSamples = showSamples ?? browserDemo;

  /// Defaults to the detector for the current platform.
  final CowDetector? detector;

  /// Shows the browser demo notes and the "Web demo" badge.
  final bool browserDemo;

  /// Shows the bundled sample pictures. On by default in the browser demo.
  final bool showSamples;

  /// A short label next to the title, such as "Guest". The browser demo
  /// shows "Web demo" when this is not set.
  final String? badge;

  /// Called when the user saves a photo with a cow in it.
  final Future<void> Function(BuildContext context, XFile photo)? onSaveCow;

  final List<Widget> actions;

  /// How long to wait for the model before showing an error instead of the
  /// progress bar. The browser's first run also downloads the runtime.
  final Duration timeout;

  @override
  State<ScannerPage> createState() => ScannerPageState();
}

class ScannerPageState extends State<ScannerPage> {
  late final CowDetector _detector = widget.detector ?? CowDetector();
  final _picker = ImagePicker();

  _Stage _stage = _Stage.empty;
  XFile? _photo;
  Uint8List? _bytes;
  Size? _imageSize;
  DetectionResult? _result;
  String? _error;
  bool _saving = false;
  int _run = 0;

  @override
  void initState() {
    super.initState();
    // Load the model early so the first photo does not wait for it.
    _detector.warmUp().catchError((Object _) {});
    // Demo links such as `?sample=pasture` open straight on a sample.
    if (widget.browserDemo) {
      final name = Uri.base.queryParameters['sample'];
      for (final sample in samplePhotos) {
        if (sample.asset.endsWith('/$name.jpg')) {
          WidgetsBinding.instance
              .addPostFrameCallback((_) => _trySample(sample));
        }
      }
    }
  }

  @override
  void dispose() {
    _detector.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    final photo = await _picker.pickImage(source: source, maxWidth: 1600);
    if (photo == null) return;
    await analyze(photo, await photo.readAsBytes());
  }

  Future<void> _trySample(SamplePhoto sample) async {
    final data = await rootBundle.load(sample.asset);
    final bytes =
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    await analyze(
      XFile.fromData(bytes, name: sample.asset.split('/').last),
      bytes,
    );
  }

  /// Runs the model on [photo] and shows the result.
  Future<void> analyze(XFile photo, Uint8List bytes) async {
    final run = ++_run;
    final Size size;
    try {
      final image = await decodeImageFromList(bytes);
      size = Size(image.width.toDouble(), image.height.toDouble());
      image.dispose();
    } catch (e) {
      if (!mounted || run != _run) return;
      setState(() {
        _photo = null;
        _bytes = null;
        _imageSize = null;
        _result = null;
        _error = 'That file could not be read as an image.';
        _stage = _Stage.error;
      });
      return;
    }
    if (!mounted || run != _run) return;
    setState(() {
      _photo = photo;
      _bytes = bytes;
      _imageSize = size;
      _result = null;
      _error = null;
      _stage = _Stage.analyzing;
    });
    try {
      final result =
          await _detector.detect(photo, bytes).timeout(widget.timeout);
      if (!mounted || run != _run) return;
      setState(() {
        _result = result;
        _stage = _Stage.result;
      });
    } on TimeoutException {
      if (!mounted || run != _run) return;
      setState(() {
        _error = 'The model did not answer within '
            '${widget.timeout.inSeconds} seconds. Try again, or try another '
            'photo.';
        _stage = _Stage.error;
      });
    } catch (e) {
      if (!mounted || run != _run) return;
      setState(() {
        _error = '$e';
        _stage = _Stage.error;
      });
    }
  }

  void _clear() {
    _run++;
    setState(() {
      _photo = null;
      _bytes = null;
      _imageSize = null;
      _result = null;
      _error = null;
      _stage = _Stage.empty;
    });
  }

  Future<void> _save() async {
    final photo = _photo;
    if (photo == null || widget.onSaveCow == null) return;
    setState(() => _saving = true);
    try {
      await widget.onSaveCow!(context, photo);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFFE9D3B4), Color(0xFFF8F4EC)],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(builder: (context, constraints) {
            final wide = constraints.maxWidth >= 920;
            final header = _Header(
              badge: widget.badge ?? (widget.browserDemo ? 'Web demo' : null),
              badgeIcon:
                  widget.browserDemo ? Icons.language : Icons.person_outline,
              actions: widget.actions,
            );
            final stage = _StageCard(
              stage: _stage,
              bytes: _bytes,
              imageSize: _imageSize,
              result: _result,
              browserDemo: widget.browserDemo,
              onPick: _pick,
              onClear: _clear,
            );
            final panel = _SidePanel(
              stage: _stage,
              result: _result,
              error: _error,
              browserDemo: widget.browserDemo,
              saving: _saving,
              onSave: widget.onSaveCow == null ? null : _save,
              onSample: widget.showSamples ? _trySample : null,
            );

            if (wide) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(32, 20, 32, 32),
                child: Column(children: [
                  header,
                  const SizedBox(height: 20),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: stage),
                        const SizedBox(width: 24),
                        SizedBox(
                          width: 380,
                          child: SingleChildScrollView(child: panel),
                        ),
                      ],
                    ),
                  ),
                ]),
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                header,
                const SizedBox(height: 14),
                SizedBox(
                  height: _bytes == null
                      ? 520
                      : (constraints.maxWidth - 72) * 0.75 + 112,
                  child: stage,
                ),
                const SizedBox(height: 16),
                panel,
              ],
            );
          }),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(
      {required this.badge, required this.badgeIcon, required this.actions});

  final String? badge;
  final IconData badgeIcon;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(children: [
      Container(
        width: 44,
        height: 44,
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: CowSpotterColors.navy,
          borderRadius: BorderRadius.circular(14),
        ),
        child: SvgPicture.asset(
          'assets/images/cow_head.svg',
          colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
        ),
      ),
      const SizedBox(width: 12),
      Text(
        'Cow Spotter',
        style: text.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          color: CowSpotterColors.navy,
          letterSpacing: -.3,
        ),
      ),
      if (badge case final badge?) ...[
        const SizedBox(width: 10),
        Flexible(
          flex: 10,
          child: _Pill(icon: badgeIcon, label: badge),
        ),
      ],
      const Spacer(),
      ...actions,
    ]);
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    const fg = CowSpotterColors.navy;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: CowSpotterColors.navy.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: fg),
        const SizedBox(width: 6),
        Flexible(
          child: Text(label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}

class _StageCard extends StatelessWidget {
  const _StageCard({
    required this.stage,
    required this.bytes,
    required this.imageSize,
    required this.result,
    required this.browserDemo,
    required this.onPick,
    required this.onClear,
  });

  final _Stage stage;
  final Uint8List? bytes;
  final Size? imageSize;
  final DetectionResult? result;
  final bool browserDemo;
  final void Function(ImageSource) onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final bytes = this.bytes;
    final imageSize = this.imageSize;
    return Container(
      decoration: BoxDecoration(
        color: CowSpotterColors.navy,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: CowSpotterColors.navy.withValues(alpha: .25),
            blurRadius: 40,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: bytes == null || imageSize == null
          ? _EmptyStage(browserDemo: browserDemo, onPick: onPick)
          : Stack(children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 76),
                  child: Stack(children: [
                    Positioned.fill(
                      child: DetectionOverlay(
                        image: MemoryImage(bytes),
                        imageSize: imageSize,
                        detections: result?.ranked ?? const [],
                      ),
                    ),
                    if (stage == _Stage.analyzing)
                      Positioned.fill(child: _ScanSweep(imageSize: imageSize)),
                  ]),
                ),
              ),
              Positioned(
                left: 20,
                right: 20,
                bottom: 18,
                child: Row(children: [
                  Expanded(
                    child: Text(
                      stage == _Stage.analyzing
                          ? 'Looking for cows…'
                          : _summary(result),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white70, fontWeight: FontWeight.w500),
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.tonalIcon(
                    onPressed: onClear,
                    icon: const Icon(Icons.refresh),
                    label: const Text('New photo'),
                  ),
                ]),
              ),
            ]),
    );
  }

  static String _summary(DetectionResult? result) {
    if (result == null) return '';
    final n = result.detections.length;
    if (n == 0) return 'No boxes drawn';
    return '$n ${n == 1 ? 'box' : 'boxes'} drawn';
  }
}

class _EmptyStage extends StatelessWidget {
  const _EmptyStage({required this.browserDemo, required this.onPick});

  final bool browserDemo;
  final void Function(ImageSource) onPick;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24, width: 1.5),
        gradient: RadialGradient(
          colors: [
            CowSpotterColors.tan.withValues(alpha: .22),
            Colors.transparent,
          ],
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SvgPicture.asset(
              'assets/images/cow_head.svg',
              height: 120,
              colorFilter:
                  const ColorFilter.mode(CowSpotterColors.tan, BlendMode.srcIn),
            ),
            const SizedBox(height: 20),
            Text('Is this a cow?',
                textAlign: TextAlign.center,
                style: text.headlineMedium?.copyWith(
                    color: Colors.white, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Text(
                browserDemo
                    ? 'Upload a photo or try a sample. A custom model '
                        'looks for cows right here in your browser. '
                        'Nothing is uploaded.'
                    : 'Take a photo or pick one from your gallery. The '
                        'model runs on your phone.',
                textAlign: TextAlign.center,
                style: text.bodyLarge?.copyWith(color: Colors.white70),
              ),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                if (!kIsWeb)
                  FilledButton.icon(
                    onPressed: () => onPick(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Take photo'),
                    style: _buttonStyle,
                  ),
                FilledButton.icon(
                  onPressed: () => onPick(ImageSource.gallery),
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: Text(kIsWeb ? 'Upload a photo' : 'Choose photo'),
                  style: _buttonStyle,
                ),
              ],
            ),
          ]),
        ),
      ),
    );
  }

  static final _buttonStyle = FilledButton.styleFrom(
    backgroundColor: CowSpotterColors.tan,
    foregroundColor: CowSpotterColors.navy,
    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
    textStyle: const TextStyle(fontWeight: FontWeight.w700),
  );
}

/// A bright line that sweeps over the photo while the model runs.
class _ScanSweep extends StatefulWidget {
  const _ScanSweep({required this.imageSize});
  final Size imageSize;

  @override
  State<_ScanSweep> createState() => _ScanSweepState();
}

class _ScanSweepState extends State<_ScanSweep>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final outer = Offset.zero & constraints.biggest;
      final fitted = Alignment.center.inscribe(
        applyBoxFit(BoxFit.contain, widget.imageSize, outer.size).destination,
        outer,
      );
      return AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final y = fitted.top + fitted.height * _controller.value;
          return Stack(children: [
            Positioned.fromRect(
              rect: fitted,
              child: Container(
                decoration: BoxDecoration(
                  color: CowSpotterColors.navy.withValues(alpha: .25),
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
            Positioned(
              left: fitted.left,
              width: fitted.width,
              top: y - 40,
              height: 44,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0x003DDC84),
                      const Color(0xFF3DDC84).withValues(alpha: .45),
                    ],
                  ),
                  border: const Border(
                    bottom: BorderSide(color: Color(0xFF3DDC84), width: 2),
                  ),
                ),
              ),
            ),
          ]);
        },
      );
    });
  }
}

class _SidePanel extends StatelessWidget {
  const _SidePanel({
    required this.stage,
    required this.result,
    required this.error,
    required this.browserDemo,
    required this.saving,
    required this.onSave,
    required this.onSample,
  });

  final _Stage stage;
  final DetectionResult? result;
  final String? error;
  final bool browserDemo;
  final bool saving;
  final VoidCallback? onSave;

  /// Shows the sample pictures when set.
  final void Function(SamplePhoto)? onSample;

  @override
  Widget build(BuildContext context) {
    final result = this.result;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        switch (stage) {
          _Stage.empty => const _HowItWorks(),
          _Stage.analyzing => _AnalyzingCard(browserDemo: browserDemo),
          _Stage.error => _ErrorCard(message: error ?? ''),
          _Stage.result => _VerdictCard(
              result: result!,
              saving: saving,
              onSave: onSave,
            ),
        },
        if (stage == _Stage.result && result != null) ...[
          const SizedBox(height: 14),
          _ScoresCard(result: result),
        ],
        if (onSample != null) ...[
          const SizedBox(height: 14),
          _SamplesCard(
            onSample: stage == _Stage.analyzing ? null : onSample,
          ),
        ],
      ],
    );
  }
}

class _PanelCard extends StatelessWidget {
  const _PanelCard({required this.child, this.color});
  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: color ?? Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: CowSpotterColors.navy.withValues(alpha: .06)),
        boxShadow: [
          BoxShadow(
            color: CowSpotterColors.navy.withValues(alpha: .06),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget step(int n, String title, String body) => Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CircleAvatar(
              radius: 13,
              backgroundColor: CowSpotterColors.tan.withValues(alpha: .25),
              child: Text('$n',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: CowSpotterColors.navy)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: text.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(body,
                        style:
                            text.bodyMedium?.copyWith(color: Colors.black54)),
                  ]),
            ),
          ]),
        );
    return _PanelCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('How it works',
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        step(1, 'Pick a photo', 'Camera, gallery, or one of the samples.'),
        step(2, 'The model looks',
            'A custom 6-class image model (squirrel, cat, horse, cow, sheep, dog) runs on the device.'),
        step(3, 'See the verdict',
            'Boxes and confidence for every cow it finds. Over 50% counts as a cow.'),
      ]),
    );
  }
}

class _AnalyzingCard extends StatelessWidget {
  const _AnalyzingCard({required this.browserDemo});
  final bool browserDemo;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return _PanelCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Looking for cows…',
            style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(
          browserDemo
              ? 'Running the model in your browser. The first run also '
                  'downloads the runtime.'
              : 'Running the model on your phone.',
          style: text.bodyMedium?.copyWith(color: Colors.black54),
        ),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: const LinearProgressIndicator(
            minHeight: 6,
            color: CowSpotterColors.tan,
            backgroundColor: Color(0x22B6803A),
          ),
        ),
      ]),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return _PanelCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.error_outline, color: Theme.of(context).colorScheme.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text('The model could not run',
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          ),
        ]),
        const SizedBox(height: 8),
        Text(message, style: text.bodySmall?.copyWith(color: Colors.black54)),
      ]),
    );
  }
}

class _VerdictCard extends StatelessWidget {
  const _VerdictCard({
    required this.result,
    required this.saving,
    required this.onSave,
  });

  final DetectionResult result;
  final bool saving;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final cow = result.bestCow;
    final ms = result.elapsed.inMicroseconds / 1000;
    final stats = [
      _Stat(Icons.timer_outlined, '${ms.toStringAsFixed(ms < 10 ? 1 : 0)} ms'),
      if (result.cropsScored != null)
        _Stat(Icons.grid_view_rounded, '${result.cropsScored} crops scored'),
      _Stat(Icons.memory, result.runtime),
    ];
    return _PanelCard(
      color: cow != null ? const Color(0xFFE8F8EE) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: cow != null
                  ? const Color(0xFF3DDC84)
                  : CowSpotterColors.navy.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              cow != null ? Icons.check_rounded : Icons.search_off_rounded,
              color: CowSpotterColors.navy,
              size: 28,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(cow != null ? 'Cow found' : 'No cow here',
                  style: text.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800)),
              Text(
                cow != null
                    ? '${(cow.confidence * 100).round()}% sure'
                    : 'Nothing over the 50% cow threshold',
                style: text.bodyMedium?.copyWith(color: Colors.black54),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: stats),
        if (cow != null && onSave != null) ...[
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: saving ? null : onSave,
              icon: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.cloud_upload_outlined),
              label: const Text('Save cow photo'),
            ),
          ),
        ],
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: CowSpotterColors.navy.withValues(alpha: .1)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: Colors.black54),
        const SizedBox(width: 6),
        Flexible(
          child: Text(label,
              style: const TextStyle(fontSize: 12, color: Colors.black87)),
        ),
      ]),
    );
  }
}

class _ScoresCard extends StatelessWidget {
  const _ScoresCard({required this.result});
  final DetectionResult result;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scores = result.classScores;
    final List<(String, double)> rows = scores != null
        ? (scores.entries.map((e) => (e.key, e.value)).toList()
          ..sort((a, b) => b.$2.compareTo(a.$2)))
        : [for (final d in result.ranked) (d.label, d.confidence)];

    return _PanelCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(scores != null ? 'Whole-photo scores' : 'Detections',
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(
          scores != null
              ? 'What the model thinks of the full frame. Boxes come from '
                  'crops it scored as cow.'
              : 'Each object ML Kit found, with the label from the model.',
          style: text.bodySmall?.copyWith(color: Colors.black54),
        ),
        const SizedBox(height: 12),
        if (rows.isEmpty)
          Text('No objects found.',
              style: text.bodyMedium?.copyWith(color: Colors.black54)),
        for (final (label, value) in rows)
          _ScoreBar(label: label, value: value),
      ]),
    );
  }
}

class _ScoreBar extends StatelessWidget {
  const _ScoreBar({required this.label, required this.value});
  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    final isCow = label.toLowerCase() == 'cow';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        SizedBox(
          width: 72,
          child: Text(label,
              style: TextStyle(
                  fontWeight: isCow ? FontWeight.w800 : FontWeight.w500)),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: value.clamp(0, 1)),
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 8,
                color: isCow ? const Color(0xFF22A861) : CowSpotterColors.tan,
                backgroundColor: CowSpotterColors.navy.withValues(alpha: .06),
              ),
            ),
          ),
        ),
        SizedBox(
          width: 48,
          child: Text('${(value * 100).round()}%',
              textAlign: TextAlign.right,
              style: const TextStyle(
                  fontFeatures: [FontFeature.tabularFigures()])),
        ),
      ]),
    );
  }
}

class _SamplesCard extends StatelessWidget {
  const _SamplesCard({required this.onSample});
  final void Function(SamplePhoto)? onSample;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return _PanelCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Try a sample',
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(
          'Illustrations, not photos. Results are not scripted: the real '
          'model runs on them live, and it was trained on photos, so expect '
          'it to miss some.',
          style: text.bodySmall?.copyWith(color: Colors.black54),
        ),
        const SizedBox(height: 12),
        Row(children: [
          for (final (i, sample) in samplePhotos.indexed) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(
              child: Tooltip(
                message: sample.title,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: onSample == null ? null : () => onSample!(sample),
                  child: Column(children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: AspectRatio(
                        aspectRatio: 4 / 3,
                        child: Image.asset(sample.asset, fit: BoxFit.cover),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(sample.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelSmall),
                  ]),
                ),
              ),
            ),
          ],
        ]),
      ]),
    );
  }
}
