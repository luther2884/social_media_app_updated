import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class UserProfileScreen extends StatefulWidget {
  final String userId;
  final Map<String, dynamic> userData;

  const UserProfileScreen({super.key, required this.userId, required this.userData});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  bool _isFollowing = false;
  final String _currentUserId = FirebaseAuth.instance.currentUser!.uid;

  @override
  void initState() {
    super.initState();
    _checkFollowingStatus();
  }

  Future<void> _checkFollowingStatus() async {
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(_currentUserId)
        .collection('following')
        .doc(widget.userId)
        .get();
    
    if (mounted) {
      setState(() {
        _isFollowing = doc.exists;
      });
    }
  }

  Future<void> _toggleFollow() async {
    final followingRef = FirebaseFirestore.instance
        .collection('users')
        .doc(_currentUserId)
        .collection('following')
        .doc(widget.userId);

    final followersRef = FirebaseFirestore.instance
        .collection('users')
        .doc(widget.userId)
        .collection('followers')
        .doc(_currentUserId);

    if (_isFollowing) {
      await followingRef.delete();
      await followersRef.delete();
    } else {
      final currentUserDoc = await FirebaseFirestore.instance.collection('users').doc(_currentUserId).get();
      final currentUsername = currentUserDoc.data()?['username'] ?? 'User';

      await followingRef.set({'timestamp': FieldValue.serverTimestamp()});
      await followersRef.set({'timestamp': FieldValue.serverTimestamp()});
      
      await FirebaseFirestore.instance.collection('activity').add({
        'fromUserId': _currentUserId,
        'fromUsername': currentUsername,
        'toUserId': widget.userId,
        'toUsername': widget.userData['username'] ?? 'Friend',
        'type': 'follow',
        'message': 'started following',
        'timestamp': FieldValue.serverTimestamp(),
      });
    }

    if (mounted) {
      setState(() {
        _isFollowing = !_isFollowing;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileImg = widget.userData['profileImageUrl'] ?? '';

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Image.asset(
          'assets/images/cinetrack_logo.png',
          height: 35,
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0F1113), Color(0xFF08090A)],
          ),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [Color(0xFFD81B60), Color(0xFFF28C00)],
                      ),
                    ),
                    child: CircleAvatar(
                      radius: 40,
                      backgroundColor: const Color(0xFF08090A),
                      backgroundImage: profileImg != '' 
                        ? (profileImg.startsWith('http') 
                            ? NetworkImage(profileImg) 
                            : MemoryImage(base64Decode(profileImg))) as ImageProvider
                        : null,
                      child: profileImg == '' ? const Icon(Icons.person, size: 40, color: Colors.white24) : null,
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.userData['fullName'] ?? 'User', 
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
                        const SizedBox(height: 4),
                        Text('@${widget.userData['username'] ?? 'username'}',
                          style: const TextStyle(color: Color(0xFF40C4FF), fontWeight: FontWeight.w500, fontSize: 13)),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            gradient: !_isFollowing ? const LinearGradient(colors: [Color(0xFFD81B60), Color(0xFFF28C00)]) : null,
                            color: _isFollowing ? Colors.white.withOpacity(0.1) : null,
                          ),
                          child: ElevatedButton(
                            onPressed: _toggleFollow,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              foregroundColor: Colors.white,
                              shadowColor: Colors.transparent,
                              minimumSize: const Size(double.infinity, 38),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: Text(_isFollowing ? 'FOLLOWING' : 'FOLLOW', 
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 1)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(color: Colors.white10),
            Expanded(
              child: DefaultTabController(
                length: 2,
                child: Column(
                  children: [
                    const TabBar(
                      indicatorColor: Color(0xFFD81B60),
                      indicatorWeight: 3,
                      labelStyle: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1),
                      unselectedLabelColor: Colors.grey,
                      tabs: [
                        Tab(text: 'LIKES'),
                        Tab(text: 'ACTIVITY'),
                      ],
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [
                          _buildLikesGrid(),
                          _buildActivityList(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLikesGrid() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userId)
          .collection('likedMovies')
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: Color(0xFFF28C00)));
        final docs = snapshot.data!.docs;
        if (docs.isEmpty) return const Center(child: Text('No liked movies yet.', style: TextStyle(color: Colors.grey)));

        return GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3, childAspectRatio: 0.67, crossAxisSpacing: 8, mainAxisSpacing: 8),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final movie = docs[index].data() as Map<String, dynamic>;
            return Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                image: DecorationImage(image: NetworkImage(movie['img'] ?? ''), fit: BoxFit.cover),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildActivityList() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('reviews')
          .where('userId', isEqualTo: widget.userId)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: Color(0xFFF28C00)));
        final docs = List.from(snapshot.data!.docs);
        if (docs.isEmpty) return const Center(child: Text('No recent activity.', style: TextStyle(color: Colors.grey)));

        docs.sort((a, b) {
          final t1 = (a.data() as Map<String, dynamic>)['timestamp'] as Timestamp?;
          final t2 = (b.data() as Map<String, dynamic>)['timestamp'] as Timestamp?;
          if (t1 == null) return 1;
          if (t2 == null) return -1;
          return t2.compareTo(t1);
        });

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final review = docs[index].data() as Map<String, dynamic>;
            return Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(12)),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.network(review['movieImg'] ?? '', width: 40, height: 60, fit: BoxFit.cover)
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Reviewed ${review['movieTitle']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text(review['reviewText'] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
