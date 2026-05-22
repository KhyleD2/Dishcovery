import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/admin_models.dart';
import '../models/chef_models.dart';
import '../services/chef_service.dart';
import '../services/user_service.dart';
import 'home_screen.dart' show RecipeDetailScreen;

class ChefDashboardScreen extends StatefulWidget {
  const ChefDashboardScreen({super.key});

  @override
  State<ChefDashboardScreen> createState() => _ChefDashboardScreenState();
}

class _ChefDashboardScreenState extends State<ChefDashboardScreen> {
  int _selectedIndex = 0;

  // Mirrors home_screen.dart: keep Firestore photo in sync for AppBar avatar
  String _firestorePhotoUrl = '';

  @override
  void initState() {
    super.initState();
    _loadFirestorePhoto();
  }

  Future<void> _loadFirestorePhoto() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) return;
    final profile = await UserService.getUserProfile(uid);
    if (mounted) {
      setState(() {
        _firestorePhotoUrl = profile?['photoUrl'] ?? '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Identical StreamBuilder pattern as home_screen.dart
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnapshot) {
        final user = authSnapshot.data;

        final avatarPhotoUrl = _firestorePhotoUrl.isNotEmpty
            ? _firestorePhotoUrl
            : (user?.photoURL ?? '');
        final avatarLabel = user?.displayName?.isNotEmpty == true
            ? user!.displayName![0].toUpperCase()
            : (user?.email?.isNotEmpty == true
                ? user!.email![0].toUpperCase()
                : 'C');

        final chefId = user?.uid ?? '';
        final displayName = user?.displayName ?? user?.email ?? 'Chef';
        final email = user?.email ?? '';

        return Scaffold(
          backgroundColor: Colors.white,
          // ── AppBar: identical to home_screen.dart ──────────────────────────
          appBar: AppBar(
            backgroundColor: Colors.white,
            elevation: 0,
            scrolledUnderElevation: 0,
            centerTitle: true,
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(
                color: Colors.orange.shade100,
                height: 1,
              ),
            ),
            title: const Text(
              'Chef Dashboard',
              style: TextStyle(
                color: Colors.orange,
                fontWeight: FontWeight.w700,
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: PopupMenuButton<String>(
                  offset: const Offset(0, 48),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  onSelected: (value) async {
                    if (value == 'profile') {
                      setState(() => _selectedIndex = 3);
                    } else if (value == 'signout') {
                      await FirebaseAuth.instance.signOut();
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'profile',
                      child: Row(
                        children: const [
                          Icon(Icons.person, color: Colors.orange, size: 20),
                          SizedBox(width: 10),
                          Text('View Profile'),
                        ],
                      ),
                    ),
                    const PopupMenuDivider(),
                    PopupMenuItem(
                      value: 'signout',
                      child: Row(
                        children: const [
                          Icon(Icons.logout, color: Colors.red, size: 20),
                          SizedBox(width: 10),
                          Text('Sign Out',
                              style: TextStyle(color: Colors.red)),
                        ],
                      ),
                    ),
                  ],
                  child: CircleAvatar(
                    radius: 20,
                    backgroundColor: Colors.orange.shade50,
                    backgroundImage: avatarPhotoUrl.isNotEmpty
                        ? NetworkImage(avatarPhotoUrl)
                        : null,
                    child: avatarPhotoUrl.isEmpty
                        ? Text(
                            avatarLabel,
                            style: const TextStyle(
                                color: Colors.orange,
                                fontWeight: FontWeight.bold),
                          )
                        : null,
                  ),
                ),
              ),
            ],
          ),
          // ── Body via IndexedStack (same pattern as home_screen.dart) ───────
          body: IndexedStack(
            index: _selectedIndex,
            children: [
              _ManageRecipesSection(chefId: chefId),
              _ChefUploadSection(chefId: chefId, chefName: displayName),
              _EarningsSection(chefId: chefId),
              _ChefProfileSection(
                chefId: chefId,
                chefName: displayName,
                email: email,
              ),
            ],
          ),
          // ── BottomNavigationBar: identical styling as home_screen.dart ─────
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: _selectedIndex,
            onTap: (index) => setState(() => _selectedIndex = index),
            selectedItemColor: Colors.orange,
            unselectedItemColor: Colors.grey.shade400,
            backgroundColor: Colors.white,
            // type needed when items > 3 to keep labels always visible
            type: BottomNavigationBarType.fixed,
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.home),
                label: 'Home',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.upload_file),
                label: 'Upload',
              ),
              // "View Sales" kept as third item (Earnings)
              BottomNavigationBarItem(
                icon: Icon(Icons.trending_up),
                label: 'View Sales',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.person),
                label: 'Profile',
              ),
            ],
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// HOME TAB  — social feed (identical to home_screen Browse Recipes) +
//             a collapsible "My Recipes" manage panel at the top
// ─────────────────────────────────────────────────────────────────────────────

class _ManageRecipesSection extends StatefulWidget {
  final String chefId;
  const _ManageRecipesSection({required this.chefId});

  @override
  State<_ManageRecipesSection> createState() => _ManageRecipesSectionState();
}

class _ManageRecipesSectionState extends State<_ManageRecipesSection> {
  // ── Feed state (mirrors home_screen _RecipeBrowserTab) ───────────────────
  String _searchQuery = '';
  String _selectedCategory = 'All';
  final _searchController = TextEditingController();

  // ── My-recipes panel toggle ───────────────────────────────────────────────
  static const _categories = ['All', 'Food', 'Drink'];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: Colors.orange,
      onRefresh: () async => setState(() {}),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Same Browse Recipes header as home_screen ──────────────────
          const Text(
            'Browse Recipes',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Colors.orange,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Search, filter, and discover your next meal.',
            style: TextStyle(fontSize: 16, color: Colors.black87),
          ),
          const SizedBox(height: 20),

          // ── Search bar ────────────────────────────────────────────────
          TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: 'Search recipes, chefs, ingredients...',
              prefixIcon: const Icon(Icons.search, color: Colors.orange),
              filled: true,
              fillColor: Colors.orange.shade50,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 16),

          // ── Category filter chips ─────────────────────────────────────
          Wrap(
            spacing: 10,
            children: _categories.map((cat) {
              final isSelected = cat == _selectedCategory;
              return ChoiceChip(
                label: Text(cat),
                selected: isSelected,
                selectedColor: Colors.orange,
                backgroundColor: Colors.orange.shade50,
                labelStyle: TextStyle(
                  color: isSelected ? Colors.white : Colors.orange.shade800,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) =>
                    setState(() => _selectedCategory = cat),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          // ── Public recipe feed — real-time stream ─────────────────────
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('recipes')
                .orderBy('createdAt', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                    child: CircularProgressIndicator(color: Colors.orange));
              }
              if (snapshot.hasError) {
                return Center(child: Text('Error: ${snapshot.error}'));
              }
              final allRecipes = (snapshot.data?.docs ?? [])
                  .map((doc) => Recipe.fromMap(
                      doc.data() as Map<String, dynamic>, doc.id))
                  .toList();

              final query = _searchQuery.toLowerCase();
              final recipes = allRecipes.where((recipe) {
                final categoryMatch = _selectedCategory == 'All' ||
                    recipe.category.toLowerCase() ==
                        _selectedCategory.toLowerCase();
                final searchMatch = query.isEmpty ||
                    recipe.title.toLowerCase().contains(query) ||
                    recipe.description.toLowerCase().contains(query) ||
                    recipe.chefName.toLowerCase().contains(query);
                return categoryMatch && searchMatch;
              }).toList();

              if (recipes.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 48),
                    child: Column(children: [
                      Icon(Icons.search_off,
                          size: 64, color: Colors.orange.shade200),
                      const SizedBox(height: 16),
                      const Text('No recipes match your search yet.',
                          style: TextStyle(color: Colors.grey)),
                    ]),
                  ),
                );
              }
              return Column(
                children: recipes
                    .map((recipe) => _ChefRecipeCard(recipe: recipe))
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SOCIAL FEED CARD — identical to home_screen.dart _RecipeCard
// ─────────────────────────────────────────────────────────────────────────────

class _ChefRecipeCard extends StatefulWidget {
  final Recipe recipe;
  const _ChefRecipeCard({required this.recipe});

  @override
  State<_ChefRecipeCard> createState() => _ChefRecipeCardState();
}

class _ChefRecipeCardState extends State<_ChefRecipeCard> {
  bool isLiked = false;
  int likeCount = 0;
  bool showComments = false;
  List<Map<String, dynamic>> comments = [];
  final TextEditingController _commentController = TextEditingController();
  final user = FirebaseAuth.instance.currentUser;

  @override
  void initState() {
    super.initState();
    isLiked = widget.recipe.likedBy.contains(user?.uid ?? '');
    likeCount = widget.recipe.likes;
    comments = List.from(widget.recipe.comments);
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _toggleLike() async {
    if (user == null) return;
    try {
      await ChefService.toggleLike(widget.recipe.id, user!.uid);
      setState(() {
        isLiked = !isLiked;
        likeCount += isLiked ? 1 : -1;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to toggle like: $e')));
      }
    }
  }

  Future<void> _addComment() async {
    if (user == null || _commentController.text.trim().isEmpty) return;
    try {
      await ChefService.addComment(
          widget.recipe.id,
          user!.uid,
          user!.displayName ?? user!.email ?? 'Chef',
          _commentController.text.trim());
      setState(() {
        comments.add({
          'userId': user!.uid,
          'userName': user!.displayName ?? user!.email ?? 'Chef',
          'text': _commentController.text.trim(),
          'timestamp': DateTime.now(),
        });
        _commentController.clear();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to add comment: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Cover image — tappable to open detail screen
          GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) =>
                      RecipeDetailScreen(recipe: widget.recipe)),
            ),
            child: ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(18)),
              child: widget.recipe.imageUrl.isNotEmpty
                  ? Image.network(
                      widget.recipe.imageUrl,
                      height: 180,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        height: 180,
                        color: Colors.orange.shade100,
                        child: const Center(
                            child: Icon(Icons.fastfood,
                                size: 64, color: Colors.orange)),
                      ),
                    )
                  : Container(
                      height: 180,
                      color: Colors.orange.shade50,
                      child: const Center(
                          child: Icon(Icons.fastfood,
                              size: 64, color: Colors.orange)),
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Category + Premium badge row
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      widget.recipe.category,
                      style: TextStyle(
                          color: Colors.orange.shade800,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                  const Spacer(),
                  if (widget.recipe.isPremium)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade100,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Premium',
                        style: TextStyle(
                            color: Colors.orange.shade900,
                            fontWeight: FontWeight.w700),
                      ),
                    ),
                ]),
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            RecipeDetailScreen(recipe: widget.recipe)),
                  ),
                  child: Text(
                    widget.recipe.title,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.recipe.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.black87),
                ),
                const SizedBox(height: 16),
                // Timer + chef name row
                Row(children: [
                  const Icon(Icons.timer, size: 16, color: Colors.grey),
                  const SizedBox(width: 6),
                  Text('${widget.recipe.cookTime.toInt()} min',
                      style: TextStyle(color: Colors.grey.shade700)),
                  const SizedBox(width: 18),
                  const Icon(Icons.person, size: 16, color: Colors.grey),
                  const SizedBox(width: 6),
                  Text(widget.recipe.chefName,
                      style: TextStyle(color: Colors.grey.shade700)),
                ]),
                const SizedBox(height: 12),
                // Like + comment row
                Row(children: [
                  IconButton(
                    icon: Icon(
                      isLiked ? Icons.favorite : Icons.favorite_border,
                      color: isLiked ? Colors.red : Colors.grey,
                    ),
                    onPressed: _toggleLike,
                  ),
                  Text('$likeCount'),
                  const SizedBox(width: 16),
                  IconButton(
                    icon: const Icon(Icons.comment, color: Colors.grey),
                    onPressed: () =>
                        setState(() => showComments = !showComments),
                  ),
                  Text('${comments.length}'),
                ]),
                // Comments section
                if (showComments) ...[
                  const SizedBox(height: 12),
                  const Text('Comments',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  ...comments.map((comment) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 16,
                              backgroundColor: Colors.orange.shade100,
                              child: Text(
                                (comment['userName'] as String?)
                                        ?.substring(0, 1)
                                        .toUpperCase() ??
                                    'U',
                                style: const TextStyle(
                                    color: Colors.orange,
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(comment['userName'] ?? 'User',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600)),
                                  Text(comment['text'] ?? ''),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _commentController,
                        decoration: InputDecoration(
                          hintText: 'Add a comment...',
                          filled: true,
                          fillColor: Colors.orange.shade50,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      icon:
                          const Icon(Icons.send, color: Colors.orange),
                      onPressed: _addComment,
                    ),
                  ]),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Recipe card — same rounded Card style as home_screen _RecipeCard
class _ManagingRecipeCard extends StatelessWidget {
  final Recipe recipe;
  final VoidCallback onChanged;

  const _ManagingRecipeCard(
      {required this.recipe, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final likeCount = recipe.likes;
    final commentCount = recipe.comments.length;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (recipe.imageUrl.isNotEmpty)
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
              child: Image.network(
                recipe.imageUrl,
                height: 180,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  height: 180,
                  color: Colors.grey.shade200,
                  alignment: Alignment.center,
                  child: const Icon(Icons.broken_image, size: 48, color: Colors.grey),
                ),
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return Container(
                    height: 180,
                    color: Colors.grey.shade100,
                    alignment: Alignment.center,
                    child: const CircularProgressIndicator(color: Colors.orange),
                  );
                },
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        recipe.title,
                        style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.orange),
                      ),
                    ),
                    if (recipe.isPremium)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Premium',
                          style: TextStyle(
                              color: Colors.orange.shade900,
                              fontWeight: FontWeight.w700,
                              fontSize: 12),
                        ),
                      ),
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert, color: Colors.grey),
                      onSelected: (value) async {
                        if (value == 'edit') {
                          await showDialog(
                              context: context,
                              builder: (_) => RecipeEditorDialog(recipe: recipe));
                          onChanged();
                        } else if (value == 'delete') {
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('Delete recipe?'),
                              content: const Text(
                                  'This action cannot be undone. Continue?'),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.of(context).pop(false),
                                  child: const Text('Cancel'),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.of(context).pop(true),
                                  child: const Text('Delete',
                                      style: TextStyle(color: Colors.red)),
                                ),
                              ],
                            ),
                          );

                          if (confirmed != true) return;

                          try {
                            await ChefService.deleteRecipe(recipe.id);
                            onChanged();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Recipe deleted')),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Error deleting: $e')),
                              );
                            }
                          }
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Icons.edit, size: 18, color: Colors.orange),
                              SizedBox(width: 8),
                              Text('Edit'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete, size: 18, color: Colors.red),
                              SizedBox(width: 8),
                              Text('Delete', style: TextStyle(color: Colors.red)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  recipe.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.black87),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        recipe.category,
                        style: TextStyle(
                            color: Colors.orange.shade800,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.timer,
                              size: 14, color: Colors.orange),
                          const SizedBox(width: 4),
                          Text(
                            '${recipe.cookTime.toInt()} min',
                            style: TextStyle(
                                color: Colors.orange.shade800,
                                fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(Icons.favorite, size: 18, color: Colors.red.shade400),
                    const SizedBox(width: 6),
                    Text('$likeCount'),
                    const SizedBox(width: 18),
                    const Icon(Icons.comment, size: 18, color: Colors.grey),
                    const SizedBox(width: 6),
                    Text('$commentCount'),
                    const Spacer(),
                    Text(
                      recipe.chefName,
                      style: const TextStyle(
                          fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// RECIPE EDITOR DIALOG  (unchanged logic, kept intact)
// ─────────────────────────────────────────────────────────────────────────────

class RecipeEditorDialog extends StatefulWidget {
  final Recipe recipe;
  const RecipeEditorDialog({required this.recipe});

  @override
  State<RecipeEditorDialog> createState() => _RecipeEditorDialogState();
}

class _RecipeEditorDialogState extends State<RecipeEditorDialog> {
  late TextEditingController _titleController;
  late TextEditingController _descriptionController;
  late TextEditingController _imageUrlController;
  late TextEditingController _priceController;
  late String _category;
  late double _cookTime;
  late List<TextEditingController> _ingredientControllers;
  late List<_RecipeStep> _steps;
  late bool _isPremium;
  bool _isSaving = false;
  bool _isVerifiedChef = false; // only verified chefs can toggle premium

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.recipe.title);
    _descriptionController =
        TextEditingController(text: widget.recipe.description);
    _imageUrlController =
        TextEditingController(text: widget.recipe.imageUrl);
    _priceController = TextEditingController(
        text: widget.recipe.premiumPrice?.toStringAsFixed(2) ?? '');
    _category = widget.recipe.category;
    _cookTime = widget.recipe.cookTime;
    _isPremium = widget.recipe.isPremium;
    _ingredientControllers = widget.recipe.ingredients
        .map((i) => TextEditingController(text: i))
        .toList();
    _steps = widget.recipe.instructions.asMap().entries.map((e) {
      final idx = e.key;
      return _RecipeStep(
        instruction: e.value,
        photoUrl: widget.recipe.stepPhotos.length > idx
            ? widget.recipe.stepPhotos[idx]
            : '',
      );
    }).toList();
    _checkRole();
  }

  Future<void> _checkRole() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();
      final role = doc.data()?['role'] as String? ?? 'user';
      if (mounted) {
        setState(() => _isVerifiedChef = role == 'chef' || role == 'admin');
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _imageUrlController.dispose();
    _priceController.dispose();
    for (final c in _ingredientControllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _saveChanges() async {
    setState(() => _isSaving = true);
    final ingredients = _ingredientControllers
        .map((c) => c.text.trim())
        .where((v) => v.isNotEmpty)
        .toList();
    final instructions = _steps
        .map((s) => s.instruction.trim())
        .where((v) => v.isNotEmpty)
        .toList();
    final stepPhotos = _steps
        .map((s) => s.photoUrl.trim())
        .where((v) => v.isNotEmpty)
        .toList();
    final price = double.tryParse(_priceController.text.trim());

    await ChefService.updateRecipe(
      widget.recipe.id,
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      imageUrl: _imageUrlController.text.trim(),
      category: _category,
      ingredients: ingredients,
      instructions: instructions,
      stepPhotos: stepPhotos,
      cookTime: _cookTime,
      servings: 1,
      isPremium: _isPremium,
      premiumPrice: _isPremium ? price : null,
    );

    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Recipe updated successfully.')));
  }

  Widget _sectionLabel(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: Colors.orange.shade800,
      ),
    );
  }

  Widget _buildTextField(
    TextEditingController controller,
    String label, {
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.orange.shade50,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Recipe',
          style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Basic Info ──────────────────────────────────────────────
              _sectionLabel('Basic Info'),
              const SizedBox(height: 8),
              _buildTextField(_titleController, 'Food Name'),
              const SizedBox(height: 10),
              _buildTextField(_descriptionController, 'Description',
                  maxLines: 3),
              const SizedBox(height: 10),
              _buildTextField(_imageUrlController, 'Cover Photo URL'),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: _category,
                items: ['Food', 'Drink']
                    .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _category = v);
                },
                decoration: InputDecoration(
                  labelText: 'Category',
                  filled: true,
                  fillColor: Colors.orange.shade50,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Cooking Duration: ${_cookTime.toInt()} min',
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Colors.orange.shade700,
                            fontSize: 13)),
                    Slider(
                      value: _cookTime,
                      min: 5,
                      max: 120,
                      divisions: 23,
                      activeColor: Colors.orange,
                      onChanged: (v) => setState(() => _cookTime = v),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),
              // ── Ingredients ─────────────────────────────────────────────
              _sectionLabel('Ingredients'),
              const SizedBox(height: 8),
              ..._ingredientControllers.asMap().entries.map((entry) {
                final idx = entry.key;
                final controller = entry.value;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                          child: _buildTextField(
                              controller, 'Ingredient ${idx + 1}')),
                      const SizedBox(width: 4),
                      IconButton(
                        icon: const Icon(Icons.remove_circle,
                            color: Colors.red, size: 22),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: _ingredientControllers.length > 1
                            ? () => setState(() {
                                  controller.dispose();
                                  _ingredientControllers.removeAt(idx);
                                })
                            : null,
                      ),
                    ],
                  ),
                );
              }),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => setState(() =>
                      _ingredientControllers.add(TextEditingController())),
                  icon: const Icon(Icons.add, color: Colors.orange, size: 18),
                  label: const Text('Add Ingredient',
                      style: TextStyle(color: Colors.orange, fontSize: 13)),
                ),
              ),

              const SizedBox(height: 8),
              // ── Steps ───────────────────────────────────────────────────
              _sectionLabel('Steps'),
              const SizedBox(height: 8),
              ..._steps.asMap().entries.map((entry) {
                final idx = entry.key;
                final step = entry.value;
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('Step ${idx + 1}',
                              style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: Colors.orange.shade700,
                                  fontSize: 13)),
                          const Spacer(),
                          if (_steps.length > 1)
                            GestureDetector(
                              onTap: () =>
                                  setState(() => _steps.removeAt(idx)),
                              child: const Icon(Icons.remove_circle,
                                  color: Colors.red, size: 20),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller:
                            TextEditingController(text: step.instruction),
                        maxLines: 2,
                        onChanged: (v) => step.instruction = v,
                        decoration: InputDecoration(
                          hintText: 'Instruction...',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide.none),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                        ),
                      ),
                    ],
                  ),
                );
              }),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => setState(() =>
                      _steps.add(_RecipeStep(instruction: '', photoUrl: ''))),
                  icon: const Icon(Icons.add, color: Colors.orange, size: 18),
                  label: const Text('Add Step',
                      style: TextStyle(color: Colors.orange, fontSize: 13)),
                ),
              ),

              // ── Premium toggle — only for verified chefs ────────────────
              if (_isVerifiedChef) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(children: [
                    const Icon(Icons.star, color: Colors.orange, size: 20),
                    const SizedBox(width: 10),
                    const Text('Premium Recipe',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    const Spacer(),
                    Switch(
                      value: _isPremium,
                      activeColor: Colors.orange,
                      onChanged: (v) => setState(() => _isPremium = v),
                    ),
                  ]),
                ),
                if (_isPremium) ...[
                  const SizedBox(height: 10),
                  _buildTextField(_priceController, 'Premium Price (₱)',
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true)),
                ],
              ],
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _saveChanges,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.orange,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ),
          child: _isSaving
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2))
              : const Text('Save',
                  style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// UPLOAD SECTION  (Upload tab) — same look as home_screen _RecipeUploadTab
// ─────────────────────────────────────────────────────────────────────────────

class _ChefUploadSection extends StatefulWidget {
  final String chefId;
  final String chefName;
  const _ChefUploadSection(
      {required this.chefId, required this.chefName});

  @override
  State<_ChefUploadSection> createState() => _ChefUploadSectionState();
}

class _ChefUploadSectionState extends State<_ChefUploadSection> {
  int _currentStep = 0;
  bool _isSubmitting = false;
  bool _uploadingImage = false;
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _imageUrlController = TextEditingController();
  final _priceController = TextEditingController();
  final _ingredientControllers = <TextEditingController>[
    TextEditingController()
  ];
  final _steps = <_RecipeStep>[
    _RecipeStep(instruction: '', photoUrl: '')
  ];
  double _cookTime = 25;
  String _category = 'Food';
  XFile? _pickedImage;
  Uint8List? _pickedImageData;
  String? _uploadedImageUrl;
  final ImagePicker _picker = ImagePicker();
  // ── Chef-only premium flag ───────────────────────────────────────────────
  bool _isPremium = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _imageUrlController.dispose();
    _priceController.dispose();
    for (final c in _ingredientControllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<String?> _uploadCoverImage(XFile imageFile, Uint8List bytes) async {
    try {
      final contentType = imageFile.name.toLowerCase().endsWith('.png')
          ? 'image/png'
          : 'image/jpeg';
      final ref = FirebaseStorage.instance
          .ref()
          .child('recipe_covers')
          .child(widget.chefId)
          .child('${DateTime.now().millisecondsSinceEpoch}_${imageFile.name}');
      final snapshot = await ref.putData(
        bytes,
        SettableMetadata(contentType: contentType),
      );
      return await snapshot.ref.getDownloadURL();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Image upload failed: $e')));
      }
      return null;
    }
  }

  Future<void> _selectCoverImage() async {
    final pickedImage = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      imageQuality: 70,
    );
    if (pickedImage == null) return;

    final bytes = await pickedImage.readAsBytes();
    setState(() {
      _pickedImage = pickedImage;
      _pickedImageData = bytes;
      _uploadedImageUrl = null;
      _uploadingImage = true;
    });

    final imageUrl = await _uploadCoverImage(pickedImage, bytes);
    if (!mounted) return;
    setState(() {
      _uploadingImage = false;
      if (imageUrl != null) {
        _uploadedImageUrl = imageUrl;
        _imageUrlController.text = imageUrl;
      }
    });
  }

  Future<void> _saveRecipe() async {
    final ingredients = _ingredientControllers
        .map((c) => c.text.trim())
        .where((v) => v.isNotEmpty)
        .toList();
    final instructions = _steps
        .map((s) => s.instruction.trim())
        .where((v) => v.isNotEmpty)
        .toList();
    final stepPhotos = _steps
        .map((s) => s.photoUrl.trim())
        .where((v) => v.isNotEmpty)
        .toList();
    final price = double.tryParse(_priceController.text.trim());

    if (_titleController.text.trim().isEmpty ||
        _descriptionController.text.trim().isEmpty ||
        ingredients.isEmpty ||
        instructions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please complete all required recipe fields.')));
      return;
    }
    if (_isPremium && (price == null || price <= 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a valid premium price.')));
      return;
    }

    if (_uploadingImage) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please wait for the cover image upload to finish.')));
      return;
    }

    final imageUrl = _uploadedImageUrl ?? _imageUrlController.text.trim();
    if (imageUrl.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Please select a cover image or provide an image URL.')));
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await ChefService.createRecipe(
        chefId: widget.chefId,
        chefName: widget.chefName,
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        imageUrl: imageUrl,
        category: _category,
        ingredients: ingredients,
        instructions: instructions,
        stepPhotos: stepPhotos,
        cookTime: _cookTime,
        servings: 1,
        isPremium: _isPremium,
        premiumPrice: _isPremium ? price : null,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Recipe uploaded successfully!')));
      // Reset form
      setState(() {
        _currentStep = 0;
        _titleController.clear();
        _descriptionController.clear();
        _imageUrlController.clear();
        _priceController.clear();
        _cookTime = 25;
        _category = 'Food';
        _isPremium = false;
        _uploadingImage = false;
        _pickedImage = null;
        _pickedImageData = null;
        _uploadedImageUrl = null;
        for (final c in _ingredientControllers) {
          c.dispose();
        }
        _ingredientControllers
          ..clear()
          ..add(TextEditingController());
        _steps
          ..clear()
          ..add(_RecipeStep(instruction: '', photoUrl: ''));
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Upload failed: $e')));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Same header style as home_screen Upload Recipe section
        const Text(
          'Upload Recipe',
          style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Colors.orange),
        ),
        const SizedBox(height: 8),
        const Text(
          'Follow the two-step form to submit your recipe.',
          style: TextStyle(color: Colors.black87),
        ),
        const SizedBox(height: 24),
        _buildStepIndicator(),
        const SizedBox(height: 20),
        if (_currentStep == 0) _buildBasicStep(),
        if (_currentStep == 1) _buildDetailsStep(),
        const SizedBox(height: 24),
        Row(children: [
          if (_currentStep > 0) ...[
            Expanded(
              child: OutlinedButton(
                onPressed:
                    _isSubmitting ? null : () => setState(() => _currentStep--),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.orange),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text('Back',
                    style: TextStyle(color: Colors.orange)),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: ElevatedButton(
              onPressed: _isSubmitting
                  ? null
                  : (_currentStep == 1
                      ? _saveRecipe
                      : () => setState(() => _currentStep = 1)),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: _isSubmitting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2))
                  : Text(
                      _currentStep == 1 ? 'Submit Recipe' : 'Continue',
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600),
                    ),
            ),
          ),
        ]),
      ],
    );
  }

  Widget _buildStepIndicator() {
    return Row(children: [
      _buildStepBubble(0, 'Basics'),
      Expanded(
          child:
              Container(height: 1, color: Colors.orange.shade100)),
      _buildStepBubble(1, 'Details'),
    ]);
  }

  Widget _buildStepBubble(int step, String label) {
    final active = _currentStep == step;
    return Row(children: [
      CircleAvatar(
        radius: 18,
        backgroundColor:
            active ? Colors.orange : Colors.orange.shade100,
        child: Text(
          '${step + 1}',
          style: TextStyle(
              color: active
                  ? Colors.white
                  : Colors.orange.shade900),
        ),
      ),
      const SizedBox(width: 8),
      Text(label,
          style: TextStyle(
              color: Colors.grey.shade700,
              fontWeight: FontWeight.w600)),
    ]);
  }

  Widget _buildBasicStep() {
    return Column(children: [
      _buildTextField(_imageUrlController, 'Cover Photo URL'),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: FilledButton.icon(
            icon: const Icon(Icons.photo_library),
            label: const Text('Upload Cover Photo'),
            onPressed: _uploadingImage ? null : _selectCoverImage,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.orange.shade100,
              foregroundColor: Colors.orange.shade900,
            ),
          ),
        ),
      ]),
      if (_uploadingImage)
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: LinearProgressIndicator(),
        ),
      if (_pickedImageData != null || _imageUrlController.text.trim().isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              height: 180,
              width: double.infinity,
              child: _pickedImageData != null
                  ? Image.memory(
                      _pickedImageData!,
                      fit: BoxFit.cover,
                    )
                  : Image.network(
                      _imageUrlController.text.trim(),
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: Colors.orange.shade50,
                        child: const Center(
                          child: Icon(Icons.broken_image,
                              size: 48, color: Colors.orange),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      const SizedBox(height: 12),
      _buildTextField(_titleController, 'Food Name'),
      const SizedBox(height: 12),
      _buildTextField(_descriptionController, 'Description',
          maxLines: 4),
      const SizedBox(height: 12),
      InputDecorator(
        decoration: InputDecoration(
          labelText: 'Category',
          filled: true,
          fillColor: Colors.orange.shade50,
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: _category,
            isExpanded: true,
            items: ['Food', 'Drink']
                .map((v) =>
                    DropdownMenuItem(value: v, child: Text(v)))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _category = v);
            },
          ),
        ),
      ),
      const SizedBox(height: 20),
      // Cook time slider — same as home_screen
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
            'Cooking Duration: ${_cookTime.toInt()} minutes',
            style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.orange.shade700)),
        Slider(
          value: _cookTime,
          min: 5,
          max: 120,
          divisions: 23,
          activeColor: Colors.orange,
          onChanged: (v) => setState(() => _cookTime = v),
        ),
      ]),
      const SizedBox(height: 20),
      // ── Premium toggle: chef-only, styled to match the page ──────────
      Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.orange.shade50,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(children: [
          const Icon(Icons.star, color: Colors.orange, size: 20),
          const SizedBox(width: 10),
          const Text('Premium recipe',
              style: TextStyle(fontWeight: FontWeight.w600)),
          const Spacer(),
          Switch(
            value: _isPremium,
            activeColor: Colors.orange,
            onChanged: (v) => setState(() => _isPremium = v),
          ),
        ]),
      ),
      if (_isPremium) ...[
        const SizedBox(height: 12),
        _buildTextField(_priceController, 'Premium Price (₱)',
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true)),
      ],
    ]);
  }

  Widget _buildDetailsStep() {
    return Column(children: [
      Align(
          alignment: Alignment.centerLeft,
          child: Text('Ingredients',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.orange.shade700))),
      const SizedBox(height: 12),
      ..._ingredientControllers.map((controller) {
        final idx = _ingredientControllers.indexOf(controller);
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            Expanded(
                child: _buildTextField(
                    controller, 'Ingredient ${idx + 1}')),
            const SizedBox(width: 8),
            if (_ingredientControllers.length > 1)
              IconButton(
                icon:
                    const Icon(Icons.remove_circle, color: Colors.red),
                onPressed: () => setState(() {
                  controller.dispose();
                  _ingredientControllers.removeAt(idx);
                }),
              ),
          ]),
        );
      }),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: () => setState(
              () => _ingredientControllers.add(TextEditingController())),
          icon: const Icon(Icons.add, color: Colors.orange),
          label: const Text('Add Ingredient',
              style: TextStyle(color: Colors.orange)),
        ),
      ),
      const SizedBox(height: 20),
      Align(
          alignment: Alignment.centerLeft,
          child: Text('Preparation Steps',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.orange.shade700))),
      const SizedBox(height: 12),
      ..._steps.map((step) {
        final idx = _steps.indexOf(step);
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 1,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                      mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Step ${idx + 1}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700)),
                        if (_steps.length > 1)
                          IconButton(
                            icon: const Icon(Icons.remove_circle,
                                color: Colors.red),
                            onPressed: () =>
                                setState(() => _steps.removeAt(idx)),
                          ),
                      ]),
                  const SizedBox(height: 8),
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'Instruction',
                      filled: true,
                      fillColor: Colors.orange.shade50,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none),
                    ),
                    onChanged: (v) => step.instruction = v,
                    maxLines: 3,
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'Optional photo URL',
                      filled: true,
                      fillColor: Colors.orange.shade50,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none),
                    ),
                    onChanged: (v) => step.photoUrl = v,
                  ),
                ]),
          ),
        );
      }),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: () => setState(() =>
              _steps.add(_RecipeStep(instruction: '', photoUrl: ''))),
          icon: const Icon(Icons.add, color: Colors.orange),
          label: const Text('Add Step',
              style: TextStyle(color: Colors.orange)),
        ),
      ),
    ]);
  }

  Widget _buildTextField(
    TextEditingController controller,
    String label, {
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.orange.shade50,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// EARNINGS / VIEW SALES  (third tab — kept as required)
// ─────────────────────────────────────────────────────────────────────────────

class _EarningsSection extends StatelessWidget {
  final String chefId;
  const _EarningsSection({required this.chefId});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<dynamic>>(
      future: Future.wait([
        ChefService.getChefEarnings(chefId),
        ChefService.getChefTransactions(chefId),
      ]),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: Colors.orange));
        }
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }

        final earnings = snapshot.data?[0] as ChefEarnings;
        final transactions =
            snapshot.data?[1] as List<AdminTransaction>;

        return ListView(padding: const EdgeInsets.all(16), children: [
          // Same header style
          const Text(
            'View Sales',
            style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.orange),
          ),
          const SizedBox(height: 8),
          const Text(
            'Track your premium recipe earnings and transactions.',
            style: TextStyle(fontSize: 16, color: Colors.black87),
          ),
          const SizedBox(height: 20),
          Card(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18)),
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Total Earnings',
                        style: TextStyle(
                            fontSize: 16, color: Colors.black54)),
                    const SizedBox(height: 8),
                    Text(
                      '₱${earnings.totalEarnings.toStringAsFixed(2)}',
                      style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: Colors.orange),
                    ),
                    const SizedBox(height: 16),
                    Row(children: [
                      _MetricBadge(
                          label: 'Premium Tips',
                          value: '${earnings.premiumSales}'),
                      const SizedBox(width: 12),
                      _MetricBadge(
                          label: 'Recipe Sales',
                          value: '${earnings.recipeSales}'),
                    ]),
                  ]),
            ),
          ),
          const SizedBox(height: 20),
          const Text('Transaction History',
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          if (transactions.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Column(children: [
                  Icon(Icons.receipt_long,
                      size: 48, color: Colors.orange.shade200),
                  const SizedBox(height: 12),
                  const Text('No transactions yet.',
                      style: TextStyle(color: Colors.grey)),
                ]),
              ),
            )
          else
            ...transactions.map(
                (t) => _TransactionHistoryCard(transaction: t)),
        ]);
      },
    );
  }
}

class _MetricBadge extends StatelessWidget {
  final String label;
  final String value;
  const _MetricBadge({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: Colors.orange.shade50,
            borderRadius: BorderRadius.circular(14)),
        child: Column(children: [
          Text(value,
              style: const TextStyle(
                  fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(label,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black54)),
        ]),
      ),
    );
  }
}

class _TransactionHistoryCard extends StatelessWidget {
  final AdminTransaction transaction;
  const _TransactionHistoryCard({required this.transaction});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 1,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.orange.shade50,
          child: const Icon(Icons.receipt, color: Colors.orange),
        ),
        title: Text(transaction.recipeTitle.isNotEmpty
            ? transaction.recipeTitle
            : transaction.type),
        subtitle: Text(
            '${transaction.date.toLocal().toString().split(' ').first} • ${transaction.status}'),
        trailing: Text(
          '₱${transaction.amount.toStringAsFixed(2)}',
          style: const TextStyle(
              fontWeight: FontWeight.bold, color: Colors.orange),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PROFILE  (fourth tab) — same card/stat style as home_screen _ProfileTab
// ─────────────────────────────────────────────────────────────────────────────

class _ChefProfileSection extends StatefulWidget {
  final String chefId;
  final String chefName;
  final String email;
  const _ChefProfileSection(
      {required this.chefId,
      required this.chefName,
      required this.email});

  @override
  State<_ChefProfileSection> createState() => _ChefProfileSectionState();
}

class _ChefProfileSectionState extends State<_ChefProfileSection> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _photoUrlController = TextEditingController();
  bool _uploadingImage = false;
  bool _isSavingUrl = false;
  String _photoUrl = '';

  @override
  void initState() {
    super.initState();
    _loadPhoto();
  }

  @override
  void dispose() {
    _photoUrlController.dispose();
    super.dispose();
  }

  Future<void> _loadPhoto() async {
    if (widget.chefId.isEmpty) return;
    final profile = await UserService.getUserProfile(widget.chefId);
    if (mounted) setState(() => _photoUrl = profile?['photoUrl'] ?? '');
  }

  Future<void> _changeProfilePicture() async {
    try {
      final picked = await _picker.pickImage(
          source: ImageSource.gallery, maxWidth: 800, imageQuality: 80);
      if (picked == null) return;
      setState(() => _uploadingImage = true);
      final bytes = await picked.readAsBytes();
      final contentType = picked.name.toLowerCase().endsWith('.png')
          ? 'image/png'
          : 'image/jpeg';
      final ref = FirebaseStorage.instance
          .ref()
          .child('profile_pictures')
          .child(widget.chefId)
          .child('${DateTime.now().millisecondsSinceEpoch}_${picked.name}');
      final snapshot =
          await ref.putData(bytes, SettableMetadata(contentType: contentType));
      final url = await snapshot.ref.getDownloadURL();
      await UserService.updateUserProfilePhoto(widget.chefId, url);
      if (!mounted) return;
      setState(() {
        _uploadingImage = false;
        _photoUrl = url;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profile picture updated.')));
    } catch (e) {
      if (mounted) {
        setState(() => _uploadingImage = false);
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to update picture: $e')));
      }
    }
  }

  Future<void> _savePhotoUrl() async {
    final url = _photoUrlController.text.trim();
    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter a valid URL.')));
      return;
    }
    setState(() => _isSavingUrl = true);
    try {
      await UserService.updateUserProfilePhoto(widget.chefId, url);
      if (!mounted) return;
      setState(() {
        _isSavingUrl = false;
        _photoUrl = url;
        _photoUrlController.clear();
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profile photo saved.')));
    } catch (e) {
      if (mounted) {
        setState(() => _isSavingUrl = false);
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to save URL: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final avatarLabel =
        widget.chefName.isNotEmpty ? widget.chefName[0].toUpperCase() : 'C';

    return FutureBuilder<List<dynamic>>(
      future: Future.wait([
        ChefService.getChefRecipes(widget.chefId),
        ChefService.getChefTransactions(widget.chefId),
      ]),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: Colors.orange));
        }

        final recipes = snapshot.data?[0] as List<Recipe>? ?? [];
        final transactions =
            snapshot.data?[1] as List<AdminTransaction>? ?? [];

        return ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Profile',
              style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.orange)),
          const SizedBox(height: 8),
          const Text('Manage your chef account.',
              style: TextStyle(fontSize: 16, color: Colors.black87)),
          const SizedBox(height: 24),

          // ── Profile card ──────────────────────────────────────────────
          Card(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18)),
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Avatar with camera button
                      Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          CircleAvatar(
                            radius: 42,
                            backgroundColor: Colors.orange.shade100,
                            backgroundImage: _photoUrl.isNotEmpty
                                ? NetworkImage(_photoUrl)
                                : null,
                            child: _photoUrl.isEmpty
                                ? Text(avatarLabel,
                                    style: const TextStyle(
                                        fontSize: 28, color: Colors.orange))
                                : null,
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: _uploadingImage ? null : _changeProfilePicture,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: Colors.orange, width: 1.5),
                              ),
                              child: _uploadingImage
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.orange))
                                  : const Icon(Icons.camera_alt,
                                      size: 18, color: Colors.orange),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(widget.chefName,
                                style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold)),
                            const SizedBox(height: 4),
                            Text(widget.email,
                                style:
                                    const TextStyle(color: Colors.grey)),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.orange.shade50,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.verified,
                                      size: 14,
                                      color: Colors.orange.shade700),
                                  const SizedBox(width: 4),
                                  Text('Verified Chef',
                                      style: TextStyle(
                                          color: Colors.orange.shade700,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  // Photo URL field
                  TextField(
                    controller: _photoUrlController,
                    decoration: InputDecoration(
                      labelText: 'Profile Photo URL',
                      hintText: 'Paste image URL here',
                      filled: true,
                      fillColor: Colors.orange.shade50,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _isSavingUrl ? null : _savePhotoUrl,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                            padding:
                                const EdgeInsets.symmetric(vertical: 14),
                          ),
                          icon: _isSavingUrl
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white))
                              : const Icon(Icons.save, color: Colors.white),
                          label: const Text('Save Profile Photo',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed:
                            _uploadingImage ? null : _changeProfilePicture,
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.orange),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          padding: const EdgeInsets.symmetric(
                              vertical: 14, horizontal: 12),
                        ),
                        icon: _uploadingImage
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.orange))
                            : const Icon(Icons.photo_library,
                                color: Colors.orange, size: 18),
                        label: const Text('Upload',
                            style: TextStyle(color: Colors.orange)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(children: [
                    _ProfileStat(
                        title: 'Recipes',
                        value: recipes.length.toString()),
                    const SizedBox(width: 16),
                    _ProfileStat(
                        title: 'Transactions',
                        value: transactions.length.toString()),
                  ]),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),
          const Text('Your Recipes',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          if (recipes.isEmpty)
            const Text('No recipes yet. Upload one through the Upload tab.')
          else
            ...recipes.map((recipe) => _ManagingRecipeCard(
                recipe: recipe, onChanged: () => setState(() {}))),
        ]);
      },
    );
  }
}

// Matches home_screen.dart _ProfileStat exactly
class _ProfileStat extends StatelessWidget {
  final String title;
  final String value;
  const _ProfileStat({required this.title, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.orange.shade50,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 8),
          Text(value,
              style: const TextStyle(
                  fontSize: 20, fontWeight: FontWeight.bold)),
        ]),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SHARED HELPER
// ─────────────────────────────────────────────────────────────────────────────

class _RecipeStep {
  String instruction;
  String photoUrl;
  _RecipeStep({required this.instruction, required this.photoUrl});
}