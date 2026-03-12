import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AddReviewsScreen extends StatefulWidget {
  final String? initialMovieId;
  final String? initialMovieTitle;
  final String? initialMovieImg;

  const AddReviewsScreen({
    super.key,
    this.initialMovieId,
    this.initialMovieTitle,
    this.initialMovieImg,
  });

  @override
  State<AddReviewsScreen> createState() => _AddReviewsScreenState();
}

class _AddReviewsScreenState extends State<AddReviewsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _reviewController = TextEditingController();
  final TextEditingController _tagsController = TextEditingController();
  
  String? _selectedMovieId;
  String? _selectedMovieTitle;
  String? _selectedMovieImg;
  
  double _rating = 0;
  bool _isLiked = false;
  DateTime _selectedDate = DateTime.now();
  final List<String> _tags = [];
  
  bool _isFirstTimeWatch = false;
  bool _noSpoilers = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _selectedMovieId = widget.initialMovieId;
    _selectedMovieTitle = widget.initialMovieTitle;
    _selectedMovieImg = widget.initialMovieImg;
  }

  @override
  void dispose() {
    _searchController.dispose();
    _reviewController.dispose();
    _tagsController.dispose();
    super.dispose();
  }

  void _addTag(String tag) {
    if (tag.trim().isNotEmpty) {
      setState(() {
        String formattedTag = tag.trim().startsWith('#') ? tag.trim() : '#${tag.trim()}';
        if (!_tags.contains(formattedTag)) _tags.add(formattedTag);
        _tagsController.clear();
      });
    }
  }

  void _resetForm() {
    setState(() {
      _selectedMovieId = null;
      _selectedMovieTitle = null;
      _selectedMovieImg = null;
      _searchController.clear();
      _reviewController.clear();
      _tagsController.clear();
      _rating = 0;
      _isLiked = false;
      _tags.clear();
      _isFirstTimeWatch = false;
      _noSpoilers = false;
      _selectedDate = DateTime.now();
    });
  }

  Future<void> _saveReview() async {
    if (_selectedMovieTitle == null || _rating == 0 || _selectedMovieId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a movie and rating')));
      return;
    }

    setState(() => _isSaving = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('User not logged in');

      // Logic: Only one review per movie
      final existingReview = await FirebaseFirestore.instance
          .collection('reviews')
          .where('movieId', isEqualTo: _selectedMovieId)
          .where('userId', isEqualTo: user.uid)
          .get();

      if (existingReview.docs.isNotEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('You have already reviewed this movie.'), backgroundColor: Colors.orange),
          );
        }
        setState(() => _isSaving = false);
        return;
      }

      final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final username = userDoc.data()?['username'] ?? user.email?.split('@')[0] ?? 'Anonymous';
      final profileImg = userDoc.data()?['profileImageUrl'] ?? '';

      await FirebaseFirestore.instance.collection('reviews').add({
        'movieId': _selectedMovieId,
        'movieTitle': _selectedMovieTitle,
        'movieImg': _selectedMovieImg,
        'userId': user.uid,
        'username': username,
        'userProfileImg': profileImg,
        'rating': _rating,
        'reviewText': _reviewController.text.trim(),
        'date': _selectedDate,
        'tags': _tags,
        'isLiked': _isLiked,
        'firstTimeWatch': _isFirstTimeWatch,
        'noSpoilers': _noSpoilers,
        'timestamp': FieldValue.serverTimestamp(),
        'likeCount': 0,
      });

      // Log activity
      await FirebaseFirestore.instance.collection('activity').add({
        'fromUserId': user.uid,
        'fromUsername': username,
        'type': 'review',
        'message': 'reviewed $_selectedMovieTitle',
        'timestamp': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Review Posted!')));
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        } else {
          _resetForm();
        }
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const bgColor = Color(0xFF0F1217); 
    const rowColor = Color(0xFF1C222E);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              _resetForm();
            }
          },
        ),
        centerTitle: true,
        title: const Text('I Watched', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 18)),
        actions: [
          IconButton(
            icon: _isSaving 
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.check, color: Colors.white, size: 28),
            onPressed: _saveReview,
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_selectedMovieTitle == null)
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    TextField(
                      controller: _searchController,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Search for a film...',
                        hintStyle: const TextStyle(color: Colors.white24),
                        prefixIcon: const Icon(Icons.search, color: Colors.white24),
                        filled: true,
                        fillColor: rowColor,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                      ),
                      onChanged: (val) => setState(() {}),
                    ),
                    if (_searchController.text.isNotEmpty)
                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('movies')
                            .snapshots(),
                        builder: (context, snapshot) {
                          if (!snapshot.hasData) return const SizedBox.shrink();
                          
                          final results = snapshot.data!.docs.where((doc) {
                            final title = (doc.data() as Map<String, dynamic>)['title']?.toString().toLowerCase() ?? '';
                            return title.contains(_searchController.text.toLowerCase());
                          }).take(5).toList();

                          if (results.isEmpty) return const Padding(padding: EdgeInsets.all(16), child: Text('No movies found.', style: TextStyle(color: Colors.white24)));

                          return Container(
                            margin: const EdgeInsets.only(top: 8),
                            decoration: BoxDecoration(color: rowColor, borderRadius: BorderRadius.circular(8)),
                            child: Column(
                              children: results.map((doc) {
                                final data = doc.data() as Map<String, dynamic>;
                                return ListTile(
                                  leading: ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: Image.network(data['img'] ?? '', width: 40, height: 60, fit: BoxFit.cover, errorBuilder: (_,__,___) => const Icon(Icons.movie, color: Colors.white24)),
                                  ),
                                  title: Text(data['title'] ?? '', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                  subtitle: Text(data['year'] ?? '', style: const TextStyle(color: Colors.white38, fontSize: 12)),
                                  onTap: () => setState(() {
                                    _selectedMovieId = doc.id;
                                    _selectedMovieTitle = data['title'];
                                    _selectedMovieImg = data['img'];
                                  }),
                                );
                              }).toList(),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),

            if (_selectedMovieTitle != null)
              Container(
                padding: const EdgeInsets.all(16),
                color: Colors.black26,
                child: Row(
                  children: [
                    if (_selectedMovieImg != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: Image.network(_selectedMovieImg!, width: 40, height: 60, fit: BoxFit.cover, errorBuilder: (_,__,___) => const Icon(Icons.movie, size: 40)),
                      ),
                    const SizedBox(width: 16),
                    Expanded(child: Text(_selectedMovieTitle!, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18))),
                    IconButton(icon: const Icon(Icons.edit, color: Colors.white24, size: 18), onPressed: () => setState(() {
                      _selectedMovieTitle = null;
                      _selectedMovieId = null;
                    })),
                  ],
                ),
              ),

            _buildRow(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Date', style: TextStyle(color: Colors.white54, fontSize: 15)),
                  Text(DateFormat('EEEE d MMMM yyyy').format(_selectedDate), style: const TextStyle(color: Colors.white70)),
                ],
              ),
            ),

            _buildRow(
              child: Row(
                children: [
                  const Text('Rate', style: TextStyle(color: Colors.white54, fontSize: 13)),
                  const SizedBox(width: 12),
                  ...List.generate(5, (index) => GestureDetector(
                    onTap: () => setState(() => _rating = index + 1.0),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(index < _rating ? Icons.star : Icons.star_border, color: const Color(0xFFF28C00), size: 36),
                    ),
                  )),
                  const Spacer(),
                  Column(
                    children: [
                      GestureDetector(
                        onTap: () => setState(() => _isLiked = !_isLiked),
                        child: Icon(_isLiked ? Icons.favorite : Icons.favorite_border, color: _isLiked ? Colors.orange : Colors.white24, size: 32),
                      ),
                      const Text('Like', style: TextStyle(color: Colors.white54, fontSize: 11)),
                    ],
                  ),
                ],
              ),
            ),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: TextField(
                controller: _reviewController,
                maxLines: null,
                style: const TextStyle(color: Colors.white, fontSize: 16),
                decoration: const InputDecoration(hintText: 'Add review...', hintStyle: TextStyle(color: Colors.white24), border: InputBorder.none),
              ),
            ),

            const Divider(color: Colors.white10),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _tagsController,
                onSubmitted: _addTag,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(hintText: 'Add tags...', hintStyle: TextStyle(color: Colors.white24), border: InputBorder.none),
              ),
            ),

            if (_tags.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(spacing: 8, children: _tags.map((tag) => Chip(label: Text(tag, style: const TextStyle(color: Colors.white, fontSize: 12)), backgroundColor: Colors.white10)).toList()),
              ),

            const Divider(color: Colors.white10),

            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildToggle(Icons.sync, 'First-time watch', _isFirstTimeWatch, () => setState(() => _isFirstTimeWatch = !_isFirstTimeWatch)),
                _buildToggle(Icons.theater_comedy, 'No spoilers', _noSpoilers, () => setState(() => _noSpoilers = !_noSpoilers)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRow({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white10))),
      child: child,
    );
  }

  Widget _buildToggle(IconData icon, String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Icon(icon, color: active ? const Color(0xFFF28C00) : Colors.white24, size: 36),
          const SizedBox(height: 8),
          Text(label, style: TextStyle(color: active ? Colors.white : Colors.white24, fontSize: 11)),
        ],
      ),
    );
  }
}
