import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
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
            Tab(text: 'FRIENDS'),
            Tab(text: 'MY ACTIVITY'),
          ],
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
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildFeed(isFriends: true),
            _buildFeed(isFriends: false),
          ],
        ),
      ),
    );
  }

  Widget _buildFeed({required bool isFriends}) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(_uid)
          .collection('following')
          .snapshots(),
      builder: (context, followingSnapshot) {
        if (followingSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: Color(0xFFF28C00)));
        }

        final followingIds = followingSnapshot.data?.docs.map((doc) => doc.id).toList() ?? [];

        if (isFriends && followingIds.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(32.0),
              child: Text('Follow friends to see their activity here!', 
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white38)),
            ),
          );
        }

        Query reviewsQuery = FirebaseFirestore.instance.collection('reviews');
        Query activityQuery = FirebaseFirestore.instance.collection('activity');

        if (isFriends) {
          final limitedIds = followingIds.take(10).toList();
          reviewsQuery = reviewsQuery.where('userId', whereIn: limitedIds);
          activityQuery = activityQuery.where('fromUserId', whereIn: limitedIds);
        } else {
          reviewsQuery = reviewsQuery.where('userId', isEqualTo: _uid);
          activityQuery = activityQuery.where('fromUserId', isEqualTo: _uid);
        }

        return StreamBuilder<QuerySnapshot>(
          stream: reviewsQuery.snapshots(),
          builder: (context, reviewsSnap) {
            return StreamBuilder<QuerySnapshot>(
              stream: activityQuery.snapshots(),
              builder: (context, socialSnap) {
                if (reviewsSnap.connectionState == ConnectionState.waiting || 
                    socialSnap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator(color: Color(0xFFF28C00)));
                }

                final List<DocumentSnapshot> allDocs = [];
                if (reviewsSnap.hasData) allDocs.addAll(reviewsSnap.data!.docs);
                if (socialSnap.hasData) allDocs.addAll(socialSnap.data!.docs);

                allDocs.sort((a, b) {
                  final t1 = (a.data() as Map<String, dynamic>)['timestamp'] as Timestamp?;
                  final t2 = (b.data() as Map<String, dynamic>)['timestamp'] as Timestamp?;
                  if (t1 == null) return 1;
                  if (t2 == null) return -1;
                  return t2.compareTo(t1);
                });

                if (allDocs.isEmpty) {
                  return const Center(child: Text('No activity found.', style: TextStyle(color: Colors.white54)));
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: allDocs.length,
                  itemBuilder: (context, index) {
                    final doc = allDocs[index];
                    final data = doc.data() as Map<String, dynamic>;
                    final isReview = doc.reference.parent.id == 'reviews';

                    if (isReview) {
                      return _buildActivityItem(
                        isFriends ? (data['username'] ?? 'Friend') : 'You',
                        'reviewed ${data['movieTitle']}',
                        data['timestamp'],
                        data['isLiked'] == true ? Icons.favorite : Icons.rate_review,
                        data['isLiked'] == true ? const Color(0xFFD81B60) : const Color(0xFFF28C00),
                        profileImg: data['userProfileImg'],
                      );
                    } else {
                      String fromName = data['fromUsername'] ?? 'User';
                      String toName = data['toUsername'] ?? 'someone';
                      String displayName = isFriends ? fromName : 'You';
                      String action = isFriends ? 'started following $toName' : 'followed $toName';
                      
                      if (data['toUserId'] == _uid && isFriends) {
                        action = 'started following you';
                      }

                      return _buildActivityItem(
                        displayName,
                        action,
                        data['timestamp'],
                        Icons.person_add,
                        const Color(0xFF40C4FF),
                      );
                    }
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildActivityItem(String user, String action, dynamic timestamp, IconData icon, Color iconColor, {String? profileImg}) {
    String timeStr = 'Just now';
    if (timestamp != null && timestamp is Timestamp) {
      final date = timestamp.toDate();
      timeStr = DateFormat('MMM d, h:mm a').format(date);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.03)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [iconColor.withOpacity(0.5), iconColor],
              ),
            ),
            child: CircleAvatar(
              radius: 20,
              backgroundColor: const Color(0xFF08090A),
              backgroundImage: (profileImg != null && profileImg != '' && !profileImg.startsWith('http'))
                  ? MemoryImage(base64Decode(profileImg)) 
                  : (profileImg != null && profileImg.startsWith('http') ? NetworkImage(profileImg) : null) as ImageProvider?,
              child: (profileImg == null || profileImg == '') 
                  ? Icon(icon, color: Colors.white, size: 18) : null,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RichText(
                  text: TextSpan(
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    children: [
                      TextSpan(
                        text: user, 
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF40C4FF))
                      ),
                      TextSpan(text: ' $action'),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(timeStr, style: const TextStyle(color: Colors.grey, fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
