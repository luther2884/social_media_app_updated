import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:convert';
import 'user_profile_screen.dart';
import 'profile_screen.dart';

class MovieAllReviewsScreen extends StatefulWidget {
  final String movieId;
  final String movieTitle;

  const MovieAllReviewsScreen({super.key, required this.movieId, required this.movieTitle});

  @override
  State<MovieAllReviewsScreen> createState() => _MovieAllReviewsScreenState();
}

class _MovieAllReviewsScreenState extends State<MovieAllReviewsScreen> {
  final String _currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
  final TextEditingController _replyController = TextEditingController();
  String? _activeReplyId;

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  Future<void> _handleVote(String collectionPath, String docId, Map<String, dynamic> data, bool isUpvote) async {
    final List upvotedBy = data['upvotedByUsers'] ?? [];
    final List downvotedBy = data['downvotedByUsers'] ?? [];
    
    final bool alreadyUpvoted = upvotedBy.contains(_currentUid);
    final bool alreadyDownvoted = downvotedBy.contains(_currentUid);

    final docRef = FirebaseFirestore.instance.doc('$collectionPath/$docId');

    if (isUpvote) {
      if (alreadyUpvoted) {
        await docRef.update({'likeCount': FieldValue.increment(-1), 'upvotedByUsers': FieldValue.arrayRemove([_currentUid])});
      } else {
        await docRef.update({
          'likeCount': FieldValue.increment(alreadyDownvoted ? 2 : 1),
          'upvotedByUsers': FieldValue.arrayUnion([_currentUid]),
          'downvotedByUsers': FieldValue.arrayRemove([_currentUid]),
        });
      }
    } else {
      if (alreadyDownvoted) {
        await docRef.update({'likeCount': FieldValue.increment(1), 'downvotedByUsers': FieldValue.arrayRemove([_currentUid])});
      } else {
        await docRef.update({
          'likeCount': FieldValue.increment(alreadyUpvoted ? -2 : -1),
          'downvotedByUsers': FieldValue.arrayUnion([_currentUid]),
          'upvotedByUsers': FieldValue.arrayRemove([_currentUid]),
        });
      }
    }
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
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F0F),
      appBar: AppBar(
        title: Text('REVIEWS: ${widget.movieTitle}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white), onPressed: () => Navigator.pop(context)),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('reviews').where('movieId', isEqualTo: widget.movieId).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text('Error: ${snapshot.error}', style: const TextStyle(color: Colors.red)));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          
          final List<DocumentSnapshot> reviews = snapshot.data!.docs;
          reviews.sort((a, b) {
            final int c1 = (a.data() as Map<String, dynamic>)['likeCount'] ?? 0;
            final int c2 = (b.data() as Map<String, dynamic>)['likeCount'] ?? 0;
            return c2.compareTo(c1);
          });

          if (reviews.isEmpty) return const Center(child: Text('No reviews yet.', style: TextStyle(color: Colors.grey)));

          return ListView.builder(
            padding: const EdgeInsets.all(20),
            itemCount: reviews.length,
            itemBuilder: (context, index) {
              final doc = reviews[index];
              return _buildReviewItem(doc.id, doc.data() as Map<String, dynamic>);
            },
          );
        },
      ),
    );
  }

  Widget _buildReviewItem(String reviewId, Map<String, dynamic> data) {
    final String reviewerId = data['userId'] ?? '';
    final int score = data['likeCount'] ?? 0;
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
                    _buildVoteControl('reviews', reviewId, data, score, upvoted.contains(_currentUid), downvoted.contains(_currentUid)),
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
            isUp ? Icons.arrow_upward : Icons.arrow_upward,
            size: 18,
            color: isUp ? const Color(0xFFFF4500) : const Color(0xFF9CA3AF),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            score.toString(),
            style: TextStyle(
              color: isUp ? const Color(0xFFFF4500) : (isDown ? const Color(0xFF7193FF) : Colors.white),
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ),
        GestureDetector(
          onTap: () => _handleVote(path, id, data, false),
          child: Icon(
            isDown ? Icons.arrow_downward : Icons.arrow_downward,
            size: 18,
            color: isDown ? const Color(0xFF7193FF) : const Color(0xFF9CA3AF),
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
            icon: const Icon(Icons.send, color: Color(0xFF3B82F6)),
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
              final int score = data['likeCount'] ?? 0;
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
                          _buildVoteControl('reviews/$reviewId/replies', doc.id, data, score, upvoted.contains(_currentUid), downvoted.contains(_currentUid)),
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
