import 'package:flutter/material.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'add_reviews_screen.dart';
import 'user_profile_screen.dart';
import 'profile_screen.dart';
import 'movie_all_reviews_screen.dart';
import 'dart:convert';

class MovieScreen extends StatefulWidget {
  final Map<String, dynamic> movieData;

  const MovieScreen({super.key, required this.movieData});

  @override
  State<MovieScreen> createState() => _MovieScreenState();
}

class _MovieScreenState extends State<MovieScreen> {
  YoutubePlayerController? _controller;
  bool _isPlaying = false;
  final TextEditingController _replyController = TextEditingController();
  String? _activeReplyId;
  final String _currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
  bool _isInWatchlist = false;

  @override
  void initState() {
    super.initState();
    _setupPlayer();
    _checkWatchlistStatus();
  }

  void _setupPlayer() {
    final String trailerUrl = widget.movieData['trailerUrl'] ?? '';
    if (trailerUrl.isNotEmpty) {
      final String? videoId = YoutubePlayer.convertUrlToId(trailerUrl);
      if (videoId != null) {
        _controller = YoutubePlayerController(
          initialVideoId: videoId,
          flags: const YoutubePlayerFlags(autoPlay: true, mute: false),
        );
      }
    }
  }

  Future<void> _checkWatchlistStatus() async {
    final String title = widget.movieData['title'] ?? 'Unknown';
    final String movieId = widget.movieData['id'] ?? widget.movieData['movieId'] ?? title.replaceAll(' ', '_').toLowerCase();
    
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(_currentUid)
        .collection('watchlist')
        .doc(movieId)
        .get();
    
    if (mounted) {
      setState(() {
        _isInWatchlist = doc.exists;
      });
    }
  }

  Future<void> _toggleWatchlist() async {
    final String title = widget.movieData['title'] ?? 'Unknown';
    final String movieId = widget.movieData['id'] ?? widget.movieData['movieId'] ?? title.replaceAll(' ', '_').toLowerCase();
    
    final docRef = FirebaseFirestore.instance
        .collection('users')
        .doc(_currentUid)
        .collection('watchlist')
        .doc(movieId);

    if (_isInWatchlist) {
      await docRef.delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Removed from Watchlist')));
      }
    } else {
      await docRef.set({
        ...widget.movieData,
        'addedAt': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Added to Watchlist')));
      }
    }

    setState(() {
      _isInWatchlist = !_isInWatchlist;
    });
  }

  @override
  void dispose() {
    _controller?.dispose();
    _replyController.dispose();
    super.dispose();
  }

  void _playInApp() {
    if (_controller != null) {
      setState(() => _isPlaying = true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No trailer available')));
    }
  }

  Future<void> _handleVote(String collectionPath, String docId, Map<String, dynamic> data, bool isUpvote) async {
    final List upvotedBy = data['upvotedByUsers'] ?? [];
    final List downvotedBy = data['downvotedByUsers'] ?? [];
    
    final bool alreadyUpvoted = upvotedBy.contains(_currentUid);
    final bool alreadyDownvoted = downvotedBy.contains(_currentUid);

    final docRef = FirebaseFirestore.instance.doc('$collectionPath/$docId');

    if (isUpvote) {
      if (alreadyUpvoted) {
        await docRef.update({
          'upCount': FieldValue.increment(-1),
          'upvotedByUsers': FieldValue.arrayRemove([_currentUid])
        });
      } else {
        await docRef.update({
          'upCount': FieldValue.increment(1),
          'upvotedByUsers': FieldValue.arrayUnion([_currentUid]),
          if (alreadyDownvoted) 'downCount': FieldValue.increment(-1),
          'downvotedByUsers': FieldValue.arrayRemove([_currentUid]),
        });
      }
    } else {
      if (alreadyDownvoted) {
        await docRef.update({
          'downCount': FieldValue.increment(-1),
          'downvotedByUsers': FieldValue.arrayRemove([_currentUid])
        });
      } else {
        await docRef.update({
          'downCount': FieldValue.increment(1),
          'downvotedByUsers': FieldValue.arrayUnion([_currentUid]),
          if (alreadyUpvoted) 'upCount': FieldValue.increment(-1),
          'upvotedByUsers': FieldValue.arrayRemove([_currentUid]),
        });
      }
    }
    
    final updatedDoc = await docRef.get();
    final updatedData = updatedDoc.data() as Map<String, dynamic>;
    final up = updatedData['upCount'] ?? 0;
    final down = updatedData['downCount'] ?? 0;
    await docRef.update({'likeCount': up - down});
  }

  Future<void> _postReply(String reviewId) async {
    if (_replyController.text.trim().isEmpty) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final username = userDoc.data()?['username'] ?? user.email?.split('@')[0] ?? 'Anonymous';
      final profileImg = userDoc.data()?['profileImageUrl'] ?? '';

      await FirebaseFirestore.instance.collection('reviews').doc(reviewId).collection('replies').add({
        'userId': user.uid,
        'username': username,
        'userProfileImg': profileImg,
        'replyText': _replyController.text.trim(),
        'timestamp': FieldValue.serverTimestamp(),
        'likeCount': 0,
        'upCount': 0,
        'downCount': 0,
        'upvotedByUsers': [],
        'downvotedByUsers': [],
      });

      _replyController.clear();
      setState(() => _activeReplyId = null);
    } catch (e) {
      debugPrint('Error posting reply: $e');
    }
  }

  void _navigateToUser(String userId) async {
    if (userId == _currentUid) {
      Navigator.push(context, MaterialPageRoute(builder: (context) => const ProfileScreen()));
      return;
    }
    final doc = await FirebaseFirestore.instance.collection('users').doc(userId).get();
    if (doc.exists && mounted) {
      Navigator.push(context, MaterialPageRoute(builder: (context) => UserProfileScreen(userId: userId, userData: doc.data() as Map<String, dynamic>)));
    }
  }

  String _getTimeAgo(Timestamp? timestamp) {
    if (timestamp == null) return 'just now';
    final date = timestamp.toDate();
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inDays > 365) return '${(diff.inDays / 365).floor()}y';
    if (diff.inDays > 30) return '${(diff.inDays / 30).floor()}mo';
    if (diff.inDays > 0) return '${diff.inDays}d';
    if (diff.inHours > 0) return '${diff.inHours}h';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m';
    return 'now';
  }

  @override
  Widget build(BuildContext context) {
    final String title = widget.movieData['title'] ?? 'Unknown';
    final String img = widget.movieData['img'] ?? '';
    final String year = widget.movieData['year'] ?? '2024';
    final String director = widget.movieData['director'] ?? 'Unknown';
    final String description = widget.movieData['description'] ?? 'No description available.';
    final String genre = widget.movieData['genre'] ?? 'Drama';
    final String movieId = widget.movieData['id'] ?? widget.movieData['movieId'] ?? title.replaceAll(' ', '_').toLowerCase();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0F1113), Color(0xFF08090A)],
          ),
        ),
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              expandedHeight: _isPlaying ? 220 : 300,
              pinned: true,
              backgroundColor: const Color(0xFF0F1113),
              leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white), onPressed: () => Navigator.pop(context)),
              flexibleSpace: FlexibleSpaceBar(
                background: _isPlaying && _controller != null
                    ? YoutubePlayer(controller: _controller!)
                    : Image.network(img, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: Colors.black)),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
                              Text('$year • DIRECTED BY $director', style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 12)),
                              const SizedBox(height: 16),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  ElevatedButton.icon(
                                    onPressed: _playInApp,
                                    icon: const Icon(Icons.play_arrow, size: 18),
                                    label: const Text('TRAILER', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.white.withOpacity(0.1), 
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 12),
                                    ),
                                  ),
                                  Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(20),
                                      gradient: _isInWatchlist ? const LinearGradient(colors: [Color(0xFFD81B60), Color(0xFFF28C00)]) : null,
                                      color: !_isInWatchlist ? Colors.white.withOpacity(0.1) : null,
                                    ),
                                    child: ElevatedButton.icon(
                                      onPressed: _toggleWatchlist,
                                      icon: Icon(_isInWatchlist ? Icons.bookmark : Icons.bookmark_border, size: 18),
                                      label: Text(_isInWatchlist ? 'WATCHLISTED' : 'WATCHLIST', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.transparent,
                                        foregroundColor: Colors.white,
                                        shadowColor: Colors.transparent,
                                        padding: const EdgeInsets.symmetric(horizontal: 12),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          width: 100, 
                          height: 150, 
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8), 
                            image: DecorationImage(image: NetworkImage(img), fit: BoxFit.cover),
                            boxShadow: [
                              BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 10, offset: const Offset(0, 5))
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text(description, style: const TextStyle(color: Color(0xFF9CA3AF), height: 1.5, fontSize: 14)),
                    const SizedBox(height: 40),
                    const Text('REVIEWS', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14, letterSpacing: 1.2)),
                    const Divider(color: Color(0xFF2A2A2A), height: 32),
                    _buildReviewsList(movieId),
                    _buildRelatedMovies(movieId, genre),
                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReviewsList(String movieId) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('reviews').where('movieId', isEqualTo: movieId).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return Text('Error: ${snapshot.error}', style: const TextStyle(color: Colors.red));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        
        final List<DocumentSnapshot> reviews = snapshot.data!.docs;

        reviews.sort((a, b) {
          final int c1 = (a.data() as Map<String, dynamic>)['likeCount'] ?? 0;
          final int c2 = (b.data() as Map<String, dynamic>)['likeCount'] ?? 0;
          return c2.compareTo(c1);
        });

        final bool hasMore = reviews.length > 3;
        final displayedReviews = reviews.take(3).toList();
        
        return Column(
          children: [
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: displayedReviews.length,
              itemBuilder: (context, index) {
                final doc = displayedReviews[index];
                return _buildReviewItem(doc.id, doc.data() as Map<String, dynamic>);
              },
            ),
            if (hasMore)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => MovieAllReviewsScreen(
                          movieId: movieId,
                          movieTitle: widget.movieData['title'] ?? 'Movie',
                        ),
                      ),
                    );
                  },
                  child: const Text(
                    'See More',
                    style: TextStyle(color: Color(0xFFF28C00), fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildRelatedMovies(String currentMovieId, String currentGenre) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 40),
        const Text('RELATED MOVIES', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14, letterSpacing: 1.2)),
        const Divider(color: Color(0xFF2A2A2A), height: 32),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('movies')
              .where('genre', isEqualTo: currentGenre)
              .limit(10)
              .snapshots(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const SizedBox(height: 100, child: Center(child: CircularProgressIndicator()));
            
            final relatedMovies = snapshot.data!.docs
                .where((doc) => doc.id != currentMovieId)
                .take(3)
                .toList();

            if (relatedMovies.isEmpty) {
              return const Text('No related movies found.', style: TextStyle(color: Colors.grey, fontSize: 12));
            }

            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: relatedMovies.map((movieDoc) {
                final movie = movieDoc.data() as Map<String, dynamic>;
                movie['id'] = movieDoc.id;
                
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => MovieScreen(movieData: movie)),
                        );
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AspectRatio(
                            aspectRatio: 2 / 3,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.network(
                                movie['img'] ?? '',
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(color: Colors.white10),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            movie['title'] ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                          Row(
                            children: [
                              const Icon(Icons.star, color: Color(0xFFF28C00), size: 10),
                              const SizedBox(width: 4),
                              Text(
                                (movie['rating'] ?? 0.0).toString(),
                                style: const TextStyle(color: Colors.white70, fontSize: 10),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildReviewItem(String reviewId, Map<String, dynamic> data) {
    final String reviewerId = data['userId'] ?? '';
    final int upCount = data['upCount'] ?? 0;
    final int downCount = data['downCount'] ?? 0;
    final List upvoted = data['upvotedByUsers'] ?? [];
    final List downvoted = data['downvotedByUsers'] ?? [];
    final Timestamp? timestamp = data['timestamp'] as Timestamp?;

    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => _navigateToUser(reviewerId),
            child: CircleAvatar(
              radius: 16,
              backgroundColor: Colors.white10,
              backgroundImage: data['userProfileImg'] != null && data['userProfileImg'] != '' 
                ? (data['userProfileImg'].startsWith('http') ? NetworkImage(data['userProfileImg']) : MemoryImage(base64Decode(data['userProfileImg']))) as ImageProvider 
                : null,
              child: data['userProfileImg'] == null || data['userProfileImg'] == '' ? const Icon(Icons.person, size: 16, color: Colors.white54) : null,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => _navigateToUser(reviewerId),
                      child: Text(data['username'] ?? 'Anonymous', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                    ),
                    const SizedBox(width: 8),
                    Text('• ${_getTimeAgo(timestamp)}', style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 12)),
                    const Spacer(),
                    Row(children: List.generate(5, (i) => Icon(Icons.star, size: 10, color: i < (data['rating'] ?? 0) ? const Color(0xFFF28C00) : Colors.white10))),
                  ],
                ),
                const SizedBox(height: 4),
                Text(data['reviewText'] ?? '', style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _buildVoteControl('reviews', reviewId, data, upCount - downCount, upvoted.contains(_currentUid), downvoted.contains(_currentUid)),
                    const SizedBox(width: 16),
                    GestureDetector(
                      onTap: () => setState(() => _activeReplyId = (_activeReplyId == reviewId ? null : reviewId)),
                      child: const Row(
                        children: [
                          Icon(Icons.mode_comment_outlined, size: 14, color: Color(0xFF9CA3AF)),
                          SizedBox(width: 6),
                          Text('Reply', style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 12, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ],
                ),
                if (_activeReplyId == reviewId) _buildReplyInput(reviewId),
                _buildRepliesList(reviewId),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVoteControl(String path, String id, Map<String, dynamic> data, int score, bool isUp, bool isDown) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: () => _handleVote(path, id, data, true),
          child: Icon(
            Icons.arrow_upward,
            size: 18,
            color: isUp ? const Color(0xFFD81B60) : const Color(0xFF9CA3AF),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            score.toString(),
            style: TextStyle(
              color: isUp ? const Color(0xFFD81B60) : (isDown ? const Color(0xFFFF5252) : Colors.white),
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ),
        GestureDetector(
          onTap: () => _handleVote(path, id, data, false),
          child: Icon(
            Icons.arrow_downward,
            size: 18,
            color: isDown ? const Color(0xFFFF5252) : const Color(0xFF9CA3AF),
          ),
        ),
      ],
    );
  }

  Widget _buildReplyInput(String reviewId) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _replyController,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Add a reply...',
                hintStyle: const TextStyle(color: Color(0xFF9CA3AF)),
                filled: true,
                fillColor: const Color(0xFF1A1A1B),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.send, color: Color(0xFFD81B60)),
            onPressed: () => _postReply(reviewId),
          ),
        ],
      ),
    );
  }

  Widget _buildRepliesList(String reviewId) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('reviews').doc(reviewId).collection('replies').snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) return const SizedBox.shrink();
        
        final List<DocumentSnapshot> replies = snapshot.data!.docs;
        replies.sort((a, b) {
          final int c1 = (a.data() as Map<String, dynamic>)['likeCount'] ?? 0;
          final int c2 = (b.data() as Map<String, dynamic>)['likeCount'] ?? 0;
          return c2.compareTo(c1);
        });

        return Container(
          margin: const EdgeInsets.only(top: 16),
          decoration: const BoxDecoration(
            border: Border(left: BorderSide(color: Color(0xFF2A2A2A), width: 1.5)),
          ),
          padding: const EdgeInsets.only(left: 16),
          child: Column(
            children: replies.map((doc) {
              final data = doc.data() as Map<String, dynamic>;
              final Timestamp? timestamp = data['timestamp'] as Timestamp?;
              final String replierId = data['userId'] ?? '';
              final int upCount = data['upCount'] ?? 0;
              final int downCount = data['downCount'] ?? 0;
              final List upvoted = data['upvotedByUsers'] ?? [];
              final List downvoted = data['downvotedByUsers'] ?? [];

              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GestureDetector(
                      onTap: () => _navigateToUser(replierId),
                      child: CircleAvatar(
                        radius: 12,
                        backgroundColor: Colors.white10,
                        backgroundImage: data['userProfileImg'] != null && data['userProfileImg'] != '' 
                          ? (data['userProfileImg'].startsWith('http') ? NetworkImage(data['userProfileImg']) : MemoryImage(base64Decode(data['userProfileImg']))) as ImageProvider 
                          : null,
                        child: data['userProfileImg'] == null || data['userProfileImg'] == '' ? const Icon(Icons.person, size: 12, color: Colors.white54) : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start, 
                        children: [
                          Row(
                            children: [
                              GestureDetector(
                                onTap: () => _navigateToUser(replierId),
                                child: Text(data['username'] ?? 'User', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                              ),
                              const SizedBox(width: 6),
                              Text(_getTimeAgo(timestamp), style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 11)),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(data['replyText'] ?? '', style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.4)),
                          const SizedBox(height: 6),
                          _buildVoteControl('reviews/$reviewId/replies', doc.id, data, upCount - downCount, upvoted.contains(_currentUid), downvoted.contains(_currentUid)),
                        ]
                      )
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }
}
