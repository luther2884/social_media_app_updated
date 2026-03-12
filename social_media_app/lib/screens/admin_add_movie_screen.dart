import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AdminAddMovieScreen extends StatefulWidget {
  final String? movieId;
  final Map<String, dynamic>? movieData;

  const AdminAddMovieScreen({super.key, this.movieId, this.movieData});

  @override
  State<AdminAddMovieScreen> createState() => _AdminAddMovieScreenState();
}

class _AdminAddMovieScreenState extends State<AdminAddMovieScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _imgController = TextEditingController();
  final _trailerController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _directorController = TextEditingController();
  final _yearController = TextEditingController();
  String _selectedGenre = 'Action';
  bool _isLoading = false;

  final List<String> _genres = [
    'Action', 'Comedy', 'Drama', 'Horror', 'Sci-Fi', 
    'Romance', 'Thriller', 'Animation', 'Documentary'
  ];

  @override
  void initState() {
    super.initState();
    if (widget.movieData != null) {
      _titleController.text = widget.movieData!['title'] ?? '';
      _imgController.text = widget.movieData!['img'] ?? '';
      _trailerController.text = widget.movieData!['trailerUrl'] ?? '';
      _descriptionController.text = widget.movieData!['description'] ?? '';
      _directorController.text = widget.movieData!['director'] ?? '';
      _yearController.text = widget.movieData!['year'] ?? '';
      _selectedGenre = widget.movieData!['genre'] ?? 'Action';
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _imgController.dispose();
    _trailerController.dispose();
    _descriptionController.dispose();
    _directorController.dispose();
    _yearController.dispose();
    super.dispose();
  }

  Future<void> _saveMovie() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final data = {
      'title': _titleController.text.trim(),
      'genre': _selectedGenre,
      'img': _imgController.text.trim(),
      'trailerUrl': _trailerController.text.trim(),
      'description': _descriptionController.text.trim(),
      'director': _directorController.text.trim(),
      'year': _yearController.text.trim(),
      'rating': 0.0, // Default rating, users will rate it later
      'createdAt': FieldValue.serverTimestamp(),
    };

    try {
      if (widget.movieId == null) {
        await FirebaseFirestore.instance.collection('movies').add(data);
      } else {
        await FirebaseFirestore.instance.collection('movies').doc(widget.movieId).update(data);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF08090A),
      appBar: AppBar(
        title: Text(widget.movieId == null ? 'ADD NEW MOVIE' : 'EDIT MOVIE',
            style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2)),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildTextField(_titleController, 'Movie Title', Icons.movie),
              
              const Text('Select Genre', style: TextStyle(color: Colors.grey, fontSize: 12)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedGenre,
                    isExpanded: true,
                    dropdownColor: const Color(0xFF14171A),
                    style: const TextStyle(color: Colors.white),
                    items: _genres.map((String genre) {
                      return DropdownMenuItem<String>(
                        value: genre,
                        child: Text(genre),
                      );
                    }).toList(),
                    onChanged: (String? newValue) {
                      setState(() {
                        _selectedGenre = newValue!;
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
              
              _buildTextField(_yearController, 'Release Year', Icons.calendar_today, keyboardType: TextInputType.number),
              _buildTextField(_directorController, 'Director', Icons.person),
              _buildTextField(_imgController, 'Poster Image URL', Icons.image),
              _buildTextField(_trailerController, 'Trailer URL', Icons.play_circle_fill),
              _buildTextField(_descriptionController, 'Description', Icons.description, maxLines: 5),
              const SizedBox(height: 30),
              _isLoading
                  ? const Center(child: CircularProgressIndicator(color: Color(0xFFF28C00)))
                  : ElevatedButton(
                      onPressed: _saveMovie,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFF28C00),
                        foregroundColor: Colors.black,
                        minimumSize: const Size(double.infinity, 50),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(widget.movieId == null ? 'POST MOVIE' : 'UPDATE MOVIE',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label, IconData icon,
      {TextInputType keyboardType = TextInputType.text, int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Colors.grey),
          prefixIcon: Icon(icon, color: const Color(0xFFF28C00)),
          filled: true,
          fillColor: Colors.white.withOpacity(0.05),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        ),
        validator: (value) => value == null || value.isEmpty ? 'Required' : null,
      ),
    );
  }
}
