import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class TrailersScreen extends StatelessWidget {
  const TrailersScreen({super.key});

  final List<Map<String, String>> trailers = const [
    {'title': 'SINNERS', 'year': '2025', 'duration': '2:15', 'asset': 'assets/trailers/sinners.mp4', 'img': 'https://m.media-amazon.com/images/M/MV5BNzlkM2VjNDctZDRjYS00ZDMyLThhYzAtZTI1NjlkZGY5ZTViXkEyXkFqcGc@._V1_.jpg'},
    {'title': 'WEAPONS', 'year': '2026', 'duration': '1:58', 'asset': 'assets/trailers/weapons.mp4', 'img': 'https://m.media-amazon.com/images/M/MV5BZDUxY2Y5Y2MtZGQ3YS00ZDU4LWIxNzQtNTc3NmY0OTY3YmYxXkEyXkFqcGc@._V1_.jpg'},
    {'title': 'BRING HER BACK', 'year': '2025', 'duration': '2:30', 'asset': 'assets/trailers/bring her back.mp4', 'img': 'https://m.media-amazon.com/images/M/MV5BMjMxNjY2MDU1OV5BMl5BanBnXkFtZTcwOTY5OTY2NQ@@._V1_.jpg'},
    {'title': 'UNTIL DAWN', 'year': '2025', 'duration': '2:05', 'asset': 'assets/trailers/sinners.mp4', 'img': 'https://m.media-amazon.com/images/M/MV5BMGUyM2ZiOTctY2E3Yy00ZGQ0LWIxZGEtNzk4Y2E4YjdiNGEzXkEyXkFqcGc@._V1_.jpg'},
  ];

  /// Builds the main UI for the Trailers Screen
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('TRAILERS', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5)),
        backgroundColor: Colors.transparent,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: trailers.length,
        itemBuilder: (context, index) {
          final trailer = trailers[index];
          return GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => VideoPlayerScreen(assetPath: trailer['asset']!, title: trailer['title']!),
                ),
              );
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 20),
              height: 220,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                image: DecorationImage(
                  image: NetworkImage(trailer['img']!),
                  fit: BoxFit.cover,
                ),
              ),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black.withOpacity(0.8)],
                  ),
                ),
                child: Stack(
                  children: [
                    Center(
                      child: CircleAvatar(
                        radius: 30,
                        backgroundColor: const Color(0xFFF28C00).withOpacity(0.8),
                        child: const Icon(Icons.play_arrow_rounded, color: Colors.black, size: 40),
                      ),
                    ),
                    Positioned(
                      bottom: 16,
                      left: 16,
                      right: 16,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            trailer['title']!,
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: Colors.white),
                          ),
                          Text('${trailer['year']} • ${trailer['duration']}', 
                            style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class VideoPlayerScreen extends StatefulWidget {
  final String assetPath;
  final String title;

  const VideoPlayerScreen({super.key, required this.assetPath, required this.title});

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  late VideoPlayerController _controller;

  /// Initializes the video player controller and starts playback
  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.asset(widget.assetPath)
      ..initialize().then((_) {
        setState(() {});
        _controller.play();
      });
  }

  /// Disposes of the video player controller when the screen is destroyed
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Builds the video player UI with controls
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: Colors.black,
      ),
      body: Center(
        child: _controller.value.isInitialized
            ? AspectRatio(
                aspectRatio: _controller.value.aspectRatio,
                child: Stack(
                  alignment: Alignment.bottomCenter,
                  children: [
                    VideoPlayer(_controller),
                    VideoProgressIndicator(_controller, allowScrubbing: true),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _controller.value.isPlaying ? _controller.pause() : _controller.play();
                        });
                      },
                      child: Center(
                        child: _controller.value.isPlaying
                            ? const SizedBox.shrink()
                            : const Icon(Icons.play_circle_fill, size: 80, color: Colors.white54),
                      ),
                    ),
                  ],
                ),
              )
            : const CircularProgressIndicator(color: Color(0xFFF28C00)),
      ),
    );
  }
}
