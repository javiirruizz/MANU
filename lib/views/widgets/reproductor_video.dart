import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

class ReproductorVideoWidget extends StatefulWidget {
  final String url;

  const ReproductorVideoWidget({super.key, required this.url});

  @override
  State<ReproductorVideoWidget> createState() => _ReproductorVideoWidgetState();
}

class _ReproductorVideoWidgetState extends State<ReproductorVideoWidget> {
  VideoPlayerController? _controller;
  bool _inicializado = false;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _iniciarController();
  }

  @override
  void didUpdateWidget(covariant ReproductorVideoWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _controller?.dispose();
      _controller = null;
      _inicializado = false;
      _error = false;
      _iniciarController();
    }
  }

  void _iniciarController() {
    final uri = Uri.tryParse(widget.url.trim());
    if (uri == null || !uri.hasScheme) {
      _error = true;
      return;
    }

    final controller = VideoPlayerController.networkUrl(uri);
    _controller = controller;
    controller.addListener(() {
      if (mounted) setState(() {});
    });
    controller
        .initialize()
        .then((_) {
          if (mounted && _controller == controller) {
            setState(() => _inicializado = true);
          }
        })
        .catchError((_) {
          if (mounted && _controller == controller) {
            setState(() => _error = true);
          }
        });
  }

  void _alternarReproduccion() {
    final c = _controller;
    if (c == null) return;
    if (c.value.isPlaying) {
      c.pause();
    } else {
      c.play();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: Text('No se pudo cargar el vídeo.')),
      );
    }

    final controller = _controller;
    if (!_inicializado || controller == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final bool reproduciendo = controller.value.isPlaying;
    final ratio = controller.value.aspectRatio;
    final aspectRatio = ratio.isFinite && ratio > 0 ? ratio : 16 / 9;

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: aspectRatio,
            child: Stack(
              alignment: Alignment.center,
              children: [
                VideoPlayer(controller),
                Semantics(
                  button: true,
                  label: reproduciendo ? 'Pausar vídeo' : 'Reproducir vídeo',
                  child: Material(
                    color: Colors.black26,
                    child: InkWell(
                      onTap: _alternarReproduccion,
                      child: Center(
                        child: Icon(
                          reproduciendo
                              ? Icons.pause_circle
                              : Icons.play_circle,
                          size: 64,
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          VideoProgressIndicator(
            controller,
            allowScrubbing: true,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
          ),
        ],
      ),
    );
  }
}
