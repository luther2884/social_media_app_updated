import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'movie_screen.dart';

class MovieListDetailScreen extends StatelessWidget {
  final String listId;
  final String title;

  const MovieListDetailScreen({super.key, required this.listId, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F0F),
      appBar: AppBar(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('movie_lists').doc(listId).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          
          final listData = snapshot.data!.data() as Map<String, dynamic>;
          final List<String> movieIds = List<String>.from(listData['movieIds'] ?? []);

          if (movieIds.isEmpty) {
            return const Center(child: Text('No movies in this list.', style: TextStyle(color: Colors.grey)));
          }

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('movies')
                .where(FieldPath.documentId, whereIn: movieIds)
                .snapshots(),
            builder: (context, movieSnapshot) {
              if (!movieSnapshot.hasData) return const Center(child: CircularProgressIndicator());
              
              final movies = movieSnapshot.data!.docs;

              return GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  childAspectRatio: 0.65,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: movies.length,
                itemBuilder: (context, index) {
                  final movieDoc = movies[index];
                  final movie = movieDoc.data() as Map<String, dynamic>;
                  movie['id'] = movieDoc.id;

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
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildMoviePoster(String title, String rating, String imageUrl) {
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
