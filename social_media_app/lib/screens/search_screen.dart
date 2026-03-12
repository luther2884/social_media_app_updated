import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'movie_screen.dart';
import 'user_profile_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  late TabController _tabController;
  
  String _searchQuery = '';
  String _selectedGenre = 'All';

  final List<String> _genres = [
    'All', 'Action', 'Comedy', 'Drama', 'Horror', 'Sci-Fi', 
    'Romance', 'Thriller', 'Animation', 'Documentary'
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  void _onSearchChanged(String query) {
    setState(() {
      _searchQuery = query;
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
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
          labelStyle: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2, fontSize: 13),
          unselectedLabelColor: Colors.grey,
          tabs: const [
            Tab(text: 'MOVIES'),
            Tab(text: 'USERS'),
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
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: Colors.white.withOpacity(0.1)),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: _onSearchChanged,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Search movies or users...',
                    hintStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
                    prefixIcon: const Icon(Icons.search, color: Color(0xFFF28C00)),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                ),
              ),
            ),

            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildMovieGrid(),
                  _buildUserSearch(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMovieGrid() {
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(left: 16, right: 16, bottom: 10),
          child: Row(
            children: _genres.map((genre) {
              final isSelected = _selectedGenre == genre;
              return Padding(
                padding: const EdgeInsets.only(right: 10),
                child: ChoiceChip(
                  label: Text(genre),
                  selected: isSelected,
                  onSelected: (bool selected) {
                    setState(() {
                      _selectedGenre = genre;
                    });
                  },
                  selectedColor: const Color(0xFFD81B60).withOpacity(0.2),
                  backgroundColor: Colors.white.withOpacity(0.05),
                  labelStyle: TextStyle(
                    color: isSelected ? const Color(0xFFD81B60) : Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                  showCheckmark: false,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: isSelected ? const Color(0xFFD81B60) : Colors.transparent,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('movies').snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator(color: Color(0xFFF28C00)));
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return const Center(child: Text('No movies found.', style: TextStyle(color: Colors.grey)));
              }

              final query = _searchQuery.toLowerCase();
              final filteredDocs = snapshot.data!.docs.where((doc) {
                final movie = doc.data() as Map<String, dynamic>;
                final title = (movie['title'] ?? '').toString().toLowerCase();
                final genre = (movie['genre'] ?? '');
                
                final matchesSearch = title.contains(query);
                final matchesGenre = _selectedGenre == 'All' || genre == _selectedGenre;
                
                return matchesSearch && matchesGenre;
              }).toList();

              if (filteredDocs.isEmpty) {
                 return const Center(child: Text('No movies match your criteria.', style: TextStyle(color: Colors.grey)));
              }

              return GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  childAspectRatio: 0.65,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: filteredDocs.length,
                itemBuilder: (context, index) {
                  final movieDoc = filteredDocs[index];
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
        ),
      ],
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

  Widget _buildUserSearch() {
    if (_searchQuery.isEmpty) {
      return const Center(child: Text('Search for friends...', style: TextStyle(color: Colors.grey)));
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .where('username', isGreaterThanOrEqualTo: _searchQuery.toLowerCase())
          .where('username', isLessThanOrEqualTo: '${_searchQuery.toLowerCase()}\uf8ff')
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: Color(0xFFF28C00)));
        
        final users = snapshot.data!.docs.where((doc) => doc.id != FirebaseAuth.instance.currentUser?.uid).toList();

        if (users.isEmpty) {
          return const Center(child: Text('No users found.', style: TextStyle(color: Colors.grey)));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: users.length,
          itemBuilder: (context, index) {
            final userData = users[index].data() as Map<String, dynamic>;
            final userId = users[index].id;
            return _buildUserTile(userData, userId);
          },
        );
      },
    );
  }

  Widget _buildUserTile(Map<String, dynamic> userData, String userId) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFD81B60).withOpacity(0.2),
          backgroundImage: userData['profileImageUrl'] != null && userData['profileImageUrl'] != ''
              ? (userData['profileImageUrl'].startsWith('http') 
                  ? NetworkImage(userData['profileImageUrl']) 
                  : MemoryImage(base64Decode(userData['profileImageUrl']))) as ImageProvider
              : null,
          child: userData['profileImageUrl'] == null || userData['profileImageUrl'] == ''
              ? const Icon(Icons.person, color: Color(0xFFD81B60))
              : null,
        ),
        title: Text(userData['fullName'] ?? 'User', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        subtitle: Text('@${userData['username']}', style: const TextStyle(color: Color(0xFF40C4FF))),
        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => UserProfileScreen(userId: userId, userData: userData),
            ),
          );
        },
      ),
    );
  }
}
