import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'movie_screen.dart';

class PopularMoviesScreen extends StatefulWidget {
  const PopularMoviesScreen({super.key});

  @override
  State<PopularMoviesScreen> createState() => _PopularMoviesScreenState();
}

class _PopularMoviesScreenState extends State<PopularMoviesScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _popularMovies = [];

  @override
  void initState() {
    super.initState();
    _fetchPopularMovies();
  }

  Future<void> _fetchPopularMovies() async {
    setState(() => _isLoading = true);

    try {
      // 1. Get all reviews from the last 7 days
      final sevenDaysAgo = DateTime.now().subtract(const Duration(days: 7));
      final reviewsSnapshot = await FirebaseFirestore.instance
          .collection('reviews')
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(sevenDaysAgo))
          .get();

      // 2. Count reviews per movieId
      Map<String, int> movieReviewCounts = {};
      for (var doc in reviewsSnapshot.docs) {
        final data = doc.data();
        final movieId = data['movieId'] as String?;
        if (movieId != null) {
          movieReviewCounts[movieId] = (movieReviewCounts[movieId] ?? 0) + 1;
        }
      }

      // 3. Sort movieIds by count
      var sortedMovieIds = movieReviewCounts.keys.toList()
        ..sort((a, b) => movieReviewCounts[b]!.compareTo(movieReviewCounts[a]!));

      // 4. Fetch movie details for these IDs
      List<Map<String, dynamic>> moviesList = [];
      
      // If no recent reviews, just show movies with most reviews overall or latest movies
      if (sortedMovieIds.isEmpty) {
        final allMovies = await FirebaseFirestore.instance.collection('movies').limit(20).get();
        for (var doc in allMovies.docs) {
          final data = doc.data();
          data['id'] = doc.id;
          data['reviewCount'] = 0;
          moviesList.add(data);
        }
      } else {
        // Fetch specific movies
        for (var id in sortedMovieIds.take(20)) {
          final movieDoc = await FirebaseFirestore.instance.collection('movies').doc(id).get();
          if (movieDoc.exists) {
            final data = movieDoc.data()!;
            data['id'] = movieDoc.id;
            data['reviewCount'] = movieReviewCounts[id];
            moviesList.add(data);
          }
        }
      }

      setState(() {
        _popularMovies = moviesList;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error fetching popular movies: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F0F),
      appBar: AppBar(
        title: const Text('POPULAR THIS WEEK', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFF28C00)))
          : _popularMovies.isEmpty
              ? const Center(child: Text('No popular movies found.', style: TextStyle(color: Colors.grey)))
              : GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    childAspectRatio: 0.65,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: _popularMovies.length,
                  itemBuilder: (context, index) {
                    final movie = _popularMovies[index];
                    return GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => MovieScreen(movieData: movie),
                          ),
                        );
                      },
                      child: _buildMoviePoster(
                        movie['title'] ?? 'Unknown',
                        movie['rating']?.toString() ?? '0.0',
                        movie['img'] ?? '',
                        movie['reviewCount'] ?? 0,
                      ),
                    );
                  },
                ),
    );
  }

  Widget _buildMoviePoster(String title, String rating, String imageUrl, int reviews) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Colors.white.withOpacity(0.05),
        image: imageUrl.isNotEmpty
            ? DecorationImage(image: NetworkImage(imageUrl), fit: BoxFit.cover)
            : null,
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.black.withOpacity(0.8)],
          ),
        ),
        padding: const EdgeInsets.all(8),
        alignment: Alignment.bottomLeft,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (reviews > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                margin: const EdgeInsets.only(bottom: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF28C00).withOpacity(0.8),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '$reviews reviews',
                  style: const TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: Colors.black),
                ),
              ),
            Text(title, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white), maxLines: 1),
            Row(
              children: [
                const Icon(Icons.star, color: Color(0xFFF28C00), size: 10),
                const SizedBox(width: 4),
                Text(rating, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white70)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
