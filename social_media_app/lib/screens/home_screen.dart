import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'admin_add_movie_screen.dart';
import 'admin_add_list_screen.dart';
import 'movie_screen.dart';
import 'movie_list_detail_screen.dart';
import 'all_lists_screen.dart';
import 'popular_movies_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isAdmin = false;
  final _firestore = FirebaseFirestore.instance;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _checkAdminRole();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _checkAdminRole() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final doc = await _firestore.collection('users').doc(user.uid).get();
      if (doc.exists && doc.data()?['role'] == 'admin') {
        setState(() {
          _isAdmin = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: RichText(
          text: const TextSpan(
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 22,
              letterSpacing: 1.5,
            ),
            children: [
              TextSpan(text: 'CINE', style: TextStyle(color: Color(0xFFD81B60))),
              TextSpan(text: 'TRACK', style: TextStyle(color: Color(0xFF40C4FF))),
            ],
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFFD81B60),
          indicatorWeight: 3,
          labelColor: const Color(0xFFF28C00),
          unselectedLabelColor: Colors.grey,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1, fontSize: 13),
          tabs: const [
            Tab(text: 'FILMS'),
            Tab(text: 'REVIEWS'),
          ],
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF0F1113),
              Color(0xFF08090A),
            ],
          ),
        ),
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildFilms(),
            _buildReviewsFeed(),
          ],
        ),
      ),
      floatingActionButton: _isAdmin
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FloatingActionButton.small(
                  heroTag: 'add_list_btn',
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const AdminAddListScreen()),
                    );
                  },
                  backgroundColor: const Color(0xFF40C4FF),
                  child: const Icon(Icons.playlist_add, color: Colors.black),
                ),
                const SizedBox(height: 12),
                FloatingActionButton(
                  heroTag: 'add_movie_btn',
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const AdminAddMovieScreen()),
                    );
                  },
                  backgroundColor: const Color(0xFFF28C00),
                  child: const Icon(Icons.add, color: Colors.black),
                ),
              ],
            )
          : null,
    );
  }

  Widget _buildFilms() {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 20),
      children: [
        _buildHeader('RECOMMENDED LISTS', onTap: () {
          Navigator.push(context, MaterialPageRoute(builder: (context) => const AllListsScreen()));
        }),
        const SizedBox(height: 15),
        SizedBox(
          height: 200,
          child: StreamBuilder<QuerySnapshot>(
            stream: _firestore.collection('movie_lists').orderBy('createdAt', descending: true).limit(5).snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _buildPlaceholderCard('No lists yet', [Colors.grey, Colors.blueGrey]),
                  ],
                );
              }

              final lists = snapshot.data!.docs;
              return ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: lists.length,
                itemBuilder: (context, index) {
                  final listDoc = lists[index];
                  final listData = listDoc.data() as Map<String, dynamic>;
                  return GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => MovieListDetailScreen(
                            listId: listDoc.id,
                            title: listData['title'] ?? 'List',
                          ),
                        ),
                      );
                    },
                    child: _buildListCard(
                      listData['title'] ?? 'Untitled List',
                      [const Color(0xFFF28C00), const Color(0xFFD81B60)],
                      listData['imageUrl'] ?? '',
                      listData['createdBy'] ?? 'CineTrack',
                    ),
                  );
                },
              );
            },
          ),
        ),
        const SizedBox(height: 30),
        _buildHeader('POPULAR THIS WEEK', onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const PopularMoviesScreen()),
          );
        }),
        const SizedBox(height: 15),
        StreamBuilder<QuerySnapshot>(
          stream: _firestore.collection('movies').orderBy('createdAt', descending: true).snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(40.0),
                child: Center(child: Text('No movies available.', style: TextStyle(color: Colors.grey))),
              );
            }

            final List<DocumentSnapshot> movies = snapshot.data!.docs;

            return GridView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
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
        ),
      ],
    );
  }

  Widget _buildReviewsFeed() {
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore.collection('reviews').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: Color(0xFFF28C00)));
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(
            child: Text(
              'No reviews yet.',
              style: TextStyle(color: Colors.grey, fontSize: 16),
            ),
          );
        }

        // 1. Group reviews by movieId and count them
        Map<String, List<Map<String, dynamic>>> groupedReviews = {};
        for (var doc in snapshot.data!.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final movieId = data['movieId'] as String?;
          if (movieId != null) {
            if (!groupedReviews.containsKey(movieId)) {
              groupedReviews[movieId] = [];
            }
            groupedReviews[movieId]!.add(data);
          }
        }

        // 2. Sort movieIds by the number of reviews in descending order
        var sortedMovieIds = groupedReviews.keys.toList()
          ..sort((a, b) => groupedReviews[b]!.length.compareTo(groupedReviews[a]!.length));

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: sortedMovieIds.length,
          itemBuilder: (context, index) {
            final movieId = sortedMovieIds[index];
            final reviewsForMovie = groupedReviews[movieId]!;
            final firstReview = reviewsForMovie.first;
            
            // Calculate average rating
            double avgRating = 0;
            for (var review in reviewsForMovie) {
              avgRating += (review['rating'] ?? 0).toDouble();
            }
            avgRating = avgRating / reviewsForMovie.length;

            // Find top comment (most liked review for this movie)
            Map<String, dynamic> topCommentDoc = reviewsForMovie.first;
            int maxLikes = -1;
            for (var review in reviewsForMovie) {
              int likes = review['likeCount'] ?? 0;
              if (likes > maxLikes) {
                maxLikes = likes;
                topCommentDoc = review;
              }
            }

            return _buildReviewCard(
              movieId: movieId,
              title: firstReview['movieTitle'] ?? 'Unknown Movie',
              img: firstReview['movieImg'] ?? '',
              director: firstReview['director'] ?? 'Unknown Director',
              year: firstReview['year'] ?? '',
              rating: avgRating,
              reviewCount: reviewsForMovie.length,
              topComment: topCommentDoc['reviewText'] ?? 'No comments available.',
            );
          },
        );
      },
    );
  }

  Widget _buildHeader(String title, {VoidCallback? onTap}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: InkWell(
        onTap: onTap,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                color: Colors.white.withOpacity(0.5),
                letterSpacing: 1.5,
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, color: Colors.white.withOpacity(0.3), size: 12),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceholderCard(String title, List<Color> colors) {
    return Container(
      width: 280,
      margin: const EdgeInsets.only(right: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Colors.white.withOpacity(0.05),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.folder_open, color: Colors.white.withOpacity(0.2), size: 40),
            const SizedBox(height: 10),
            Text(title, style: TextStyle(color: Colors.white.withOpacity(0.5))),
          ],
        ),
      ),
    );
  }

  Widget _buildListCard(String title, List<Color> colors, String imageUrl, String author) {
    return Container(
      width: 280,
      margin: const EdgeInsets.only(right: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        image: imageUrl.isNotEmpty ? DecorationImage(
          image: NetworkImage(imageUrl),
          fit: BoxFit.cover,
          colorFilter: ColorFilter.mode(Colors.black.withOpacity(0.4), BlendMode.darken),
        ) : null,
        color: imageUrl.isEmpty ? Colors.white.withOpacity(0.05) : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [Colors.black.withOpacity(0.8), Colors.transparent],
            ),
          ),
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: colors),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text('LIST', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
              const Spacer(),
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white)),
              const SizedBox(height: 8),
              Row(
                children: [
                  const CircleAvatar(radius: 8, backgroundColor: Colors.grey),
                  const SizedBox(width: 8),
                  Text('By $author', style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.7))),
                ],
              ),
            ],
          ),
        ),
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

  Widget _buildReviewCard({
    required String movieId,
    required String title,
    required String img,
    required String director,
    required String year,
    required double rating,
    required int reviewCount,
    required String topComment,
  }) {
    return GestureDetector(
      onTap: () async {
        final movieDoc = await _firestore.collection('movies').doc(movieId).get();
        if (movieDoc.exists && mounted) {
          final movieData = movieDoc.data() as Map<String, dynamic>;
          movieData['id'] = movieDoc.id;
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => MovieScreen(movieData: movieData),
            ),
          );
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 20),
        decoration: BoxDecoration(
          color: const Color(0xFF14171A),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withOpacity(0.05)),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 70,
                    height: 100,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      image: img.isNotEmpty
                          ? DecorationImage(
                              image: NetworkImage(img),
                              fit: BoxFit.cover,
                            )
                          : null,
                      color: Colors.white.withOpacity(0.05),
                    ),
                    child: img.isEmpty ? const Icon(Icons.movie, color: Colors.white24) : null,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title.toUpperCase(),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white),
                        ),
                        Text(
                          director,
                          style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 12),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          topComment,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70, fontSize: 13, fontStyle: FontStyle.italic),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.02),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.star_rounded, color: Color(0xFFF28C00), size: 18),
                      const SizedBox(width: 4),
                      Text(
                        rating.toStringAsFixed(1),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      const Icon(Icons.people_outline, color: Color(0xFF40C4FF), size: 16),
                      const SizedBox(width: 6),
                      Text(
                        '$reviewCount reviews',
                        style: const TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
