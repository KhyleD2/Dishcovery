import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/chef_models.dart';
import '../models/admin_models.dart';
import '../services/chef_service.dart';
import '../services/user_service.dart';
import 'chef_dashboard_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  String _searchQuery = '';
  String _selectedCategory = 'All';
  final _searchController = TextEditingController();

  String _firestorePhotoUrl = '';

  static const _categories = ['All', 'Food', 'Drink'];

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
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
                : 'U');

        return Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            backgroundColor: Colors.white,
            elevation: 0,
            scrolledUnderElevation: 0,
            centerTitle: true,
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(color: Colors.orange.shade100, height: 1),
            ),
            title: const Text(
              'Dishcovery',
              style: TextStyle(color: Colors.orange, fontWeight: FontWeight.w700),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: PopupMenuButton<String>(
                  offset: const Offset(0, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
                          Text('Sign Out', style: TextStyle(color: Colors.red)),
                        ],
                      ),
                    ),
                  ],
                  child: CircleAvatar(
                    radius: 20,
                    backgroundColor: Colors.orange.shade50,
                    backgroundImage:
                        avatarPhotoUrl.isNotEmpty ? NetworkImage(avatarPhotoUrl) : null,
                    child: avatarPhotoUrl.isEmpty
                        ? Text(avatarLabel,
                            style: const TextStyle(
                                color: Colors.orange, fontWeight: FontWeight.bold))
                        : null,
                  ),
                ),
              ),
            ],
          ),
          body: IndexedStack(
            index: _selectedIndex,
            children: [
              _RecipeBrowserTab(
                searchQuery: _searchQuery,
                selectedCategory: _selectedCategory,
                onCategoryChanged: (value) =>
                    setState(() => _selectedCategory = value),
                onSearchChanged: (value) => setState(() => _searchQuery = value),
                searchController: _searchController,
              ),
              _RecipeUploadTab(
                chefId: user?.uid ?? '',
                chefName: user?.displayName ?? user?.email ?? 'Guest Chef',
              ),
              const _NotificationsTab(),
              _ProfileTab(
                userId: user?.uid ?? '',
                onPhotoUpdated: _loadFirestorePhoto,
              ),
            ],
          ),
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: _selectedIndex,
            onTap: (index) => setState(() => _selectedIndex = index),
            selectedItemColor: Colors.orange,
            unselectedItemColor: Colors.grey.shade400,
            backgroundColor: Colors.white,
            items: [
              const BottomNavigationBarItem(
                  icon: Icon(Icons.home), label: 'Home'),
              const BottomNavigationBarItem(
                  icon: Icon(Icons.upload_file), label: 'Upload'),
              BottomNavigationBarItem(
                icon: _NotificationBadgeIcon(uid: user?.uid ?? ''),
                label: 'Notification',
              ),
              const BottomNavigationBarItem(
                  icon: Icon(Icons.person), label: 'Profile'),
            ],
          ),
        );
      },
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// RECIPE BROWSER TAB
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _RecipeBrowserTab extends StatelessWidget {
  final String searchQuery;
  final String selectedCategory;
  final ValueChanged<String> onCategoryChanged;
  final ValueChanged<String> onSearchChanged;
  final TextEditingController searchController;

  const _RecipeBrowserTab({
    required this.searchQuery,
    required this.selectedCategory,
    required this.onCategoryChanged,
    required this.onSearchChanged,
    required this.searchController,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async {},
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Browse Recipes',
              style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.orange)),
          const SizedBox(height: 8),
          const Text('Search, filter, and discover your next meal.',
              style: TextStyle(fontSize: 16, color: Colors.black87)),
          const SizedBox(height: 20),
          _SearchBar(controller: searchController, onChanged: onSearchChanged),
          const SizedBox(height: 16),
          _CategoryFilter(
              selectedCategory: selectedCategory,
              onCategoryChanged: onCategoryChanged),
          const SizedBox(height: 16),
          // Real-time stream so deletions and new posts appear instantly
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('recipes')
                .orderBy('createdAt', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Column(
                      children: [
                        Icon(Icons.error_outline, size: 48, color: Colors.orange.shade300),
                        const SizedBox(height: 12),
                        const Text('Unable to load recipes'),
                      ],
                    ),
                  ),
                );
              }
              final allRecipes = (snapshot.data?.docs ?? [])
                  .map((doc) => Recipe.fromMap(
                      doc.data() as Map<String, dynamic>, doc.id))
                  .toList();

              // Apply category + search filter client-side
              final query = searchQuery.toLowerCase();
              final recipes = allRecipes.where((recipe) {
                final categoryMatch = selectedCategory == 'All' ||
                    recipe.category.toLowerCase() ==
                        selectedCategory.toLowerCase();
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
                    child: Column(
                      children: [
                        Icon(Icons.search_off,
                            size: 64, color: Colors.orange.shade200),
                        const SizedBox(height: 16),
                        const Text('No recipes match your search yet.',
                            style: TextStyle(color: Colors.grey)),
                      ],
                    ),
                  ),
                );
              }
              return Column(
                children: recipes.map((recipe) => _RecipeCard(recipe: recipe)).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  const _SearchBar({required this.controller, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: 'Search recipes, chefs, ingredients...',
        prefixIcon: const Icon(Icons.search, color: Colors.orange),
        filled: true,
        fillColor: Colors.orange.shade50,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      ),
    );
  }
}

class _CategoryFilter extends StatelessWidget {
  final String selectedCategory;
  final ValueChanged<String> onCategoryChanged;

  const _CategoryFilter(
      {required this.selectedCategory, required this.onCategoryChanged});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      children: _HomeScreenState._categories.map((category) {
        final isSelected = category == selectedCategory;
        return ChoiceChip(
          label: Text(category),
          selected: isSelected,
          selectedColor: Colors.orange,
          backgroundColor: Colors.orange.shade50,
          labelStyle: TextStyle(
            color: isSelected ? Colors.white : Colors.orange.shade800,
            fontWeight: FontWeight.w600,
          ),
          onSelected: (_) => onCategoryChanged(category),
        );
      }).toList(),
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// RECIPE IMAGE WIDGET (fixes broken image issue)
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _RecipeImage extends StatelessWidget {
  final String imageUrl;
  final double height;

  const _RecipeImage({required this.imageUrl, this.height = 180});

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isEmpty) {
      return _placeholder(height);
    }
    return Image.network(
      imageUrl,
      height: height,
      width: double.infinity,
      fit: BoxFit.cover,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return Container(
          height: height,
          color: Colors.orange.shade50,
          child: Center(
            child: CircularProgressIndicator(
              value: loadingProgress.expectedTotalBytes != null
                  ? loadingProgress.cumulativeBytesLoaded /
                      loadingProgress.expectedTotalBytes!
                  : null,
              color: Colors.orange,
            ),
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) => _placeholder(height),
    );
  }

  Widget _placeholder(double h) {
    return Container(
      height: h,
      color: Colors.orange.shade50,
      child: const Center(
          child: Icon(Icons.fastfood, size: 64, color: Colors.orange)),
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// PAYMENT MODAL
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _PaymentModal extends StatefulWidget {
  final Recipe recipe;
  final String userId;
  final VoidCallback onPurchaseSuccess;

  const _PaymentModal({
    required this.recipe,
    required this.userId,
    required this.onPurchaseSuccess,
  });

  @override
  State<_PaymentModal> createState() => _PaymentModalState();
}

class _PaymentModalState extends State<_PaymentModal> {
  String? _selectedMethod;
  bool _isProcessing = false;
  final TextEditingController _paymentInfoController = TextEditingController();

  final _methods = [
    {'id': 'gcash', 'label': 'GCash', 'icon': Icons.account_balance_wallet},
    {'id': 'maya', 'label': 'Maya', 'icon': Icons.payment},
    {'id': 'card', 'label': 'Credit / Debit Card', 'icon': Icons.credit_card},
  ];

  Future<void> _processPayment() async {
    if (_selectedMethod == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a payment method.')),
      );
      return;
    }

    // Validate payment info
    if (_paymentInfoController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your payment details.')),
      );
      return;
    }

    setState(() => _isProcessing = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      final commissionRate = 0.15; // 15% to admin, 85% to chef
      final totalAmount = widget.recipe.premiumPrice ?? 0.0;
      final adminCommission = totalAmount * commissionRate;
      final chefEarnings = totalAmount - adminCommission;
      final now = DateTime.now();

      // Save transaction to Firestore with payment details and type
      await FirebaseFirestore.instance.collection('transactions').add({
        'userId': widget.userId,
        'userName': user?.displayName ?? user?.email ?? '',
        'recipeId': widget.recipe.id,
        'recipeTitle': widget.recipe.title,
        'chefId': widget.recipe.chefId,
        'chefName': widget.recipe.chefName,
        'amount': totalAmount,
        'adminCommission': adminCommission,
        'chefEarnings': chefEarnings,
        'paymentMethod': _selectedMethod,
        'paymentDetails': _paymentInfoController.text.trim(),
        'type': 'recipe_sale',
        'status': 'completed',
        'date': Timestamp.fromDate(now), // For admin dashboard
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Update chef earnings: increment recipeSales and add to earnings
      final earningsRef = FirebaseFirestore.instance.collection('chef_earnings').doc(widget.recipe.chefId);
      final earningsDoc = await earningsRef.get();
      if (earningsDoc.exists) {
        await earningsRef.update({
          'totalEarnings': FieldValue.increment(chefEarnings),
          'monthlyEarnings': FieldValue.increment(chefEarnings),
          'recipeSales': FieldValue.increment(1),
          'lastUpdated': FieldValue.serverTimestamp(),
        });
      } else {
        await earningsRef.set({
          'totalEarnings': chefEarnings,
          'monthlyEarnings': chefEarnings,
          'recipeSales': 1,
          'premiumSales': 0,
          'lastUpdated': FieldValue.serverTimestamp(),
        });
      }

      if (!mounted) return;
      Navigator.pop(context); // close modal
      
      // Show success confirmation dialog
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: const [
              Icon(Icons.check_circle, color: Colors.green, size: 32),
              SizedBox(width: 12),
              Text('Payment Successful!'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Your payment has been processed successfully.',
                style: TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.recipe.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Amount Paid:'),
                        Text(
                          'PHP ${totalAmount.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.green,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                '🎉 Recipe unlocked! You can now view the full recipe details.',
                style: TextStyle(
                  color: Colors.green,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              child: const Text(
                'View Recipe',
                style: TextStyle(color: Colors.white, fontSize: 16),
              ),
            ),
          ],
        ),
      );
      
      // Update purchase status and open detail
      widget.onPurchaseSuccess();
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Payment failed: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    _paymentInfoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final price = widget.recipe.premiumPrice ?? 0.0;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Handle bar
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Recipe preview
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 70,
                  height: 70,
                  child: _RecipeImage(imageUrl: widget.recipe.imageUrl, height: 70),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.recipe.title,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text('By ${widget.recipe.chefName}',
                        style: const TextStyle(color: Colors.grey, fontSize: 13)),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'PHP ${price.toStringAsFixed(2)}',
                        style: TextStyle(
                            color: Colors.orange.shade800,
                            fontWeight: FontWeight.w700,
                            fontSize: 15),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          const Text('Select Payment Method',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 14),

          // Payment options
          ..._methods.map((method) {
            final isSelected = _selectedMethod == method['id'];
            return GestureDetector(
              onTap: () => setState(() => _selectedMethod = method['id'] as String),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: isSelected ? Colors.orange.shade50 : Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isSelected ? Colors.orange : Colors.grey.shade200,
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(method['icon'] as IconData,
                        color: isSelected ? Colors.orange : Colors.grey),
                    const SizedBox(width: 14),
                    Text(method['label'] as String,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: isSelected ? Colors.orange.shade800 : Colors.black87,
                        )),
                    const Spacer(),
                    if (isSelected)
                      const Icon(Icons.check_circle,
                          color: Colors.orange, size: 20),
                  ],
                ),
              ),
            );
          }),

          const SizedBox(height: 12),
          if (_selectedMethod != null) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                controller: _paymentInfoController,
                keyboardType: _selectedMethod == 'card'
                    ? TextInputType.text
                    : TextInputType.phone,
                decoration: InputDecoration(
                  labelText: _selectedMethod == 'gcash'
                      ? 'GCash number'
                      : _selectedMethod == 'maya'
                          ? 'Maya number'
                          : 'Card details (last 4 digits)',
                  filled: true,
                  fillColor: Colors.orange.shade50,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none),
                ),
              ),
            ),
          ],

          const SizedBox(height: 20),

          // Pay button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isProcessing ? null : _processPayment,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              child: _isProcessing
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2))
                  : Text(
                      'Pay PHP ${price.toStringAsFixed(2)}',
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white),
                    ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
          ),
          // Safe area padding
          SizedBox(height: MediaQuery.of(context).viewInsets.bottom),
        ],
      ),
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// RECIPE CARD
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _RecipeCard extends StatefulWidget {
  final Recipe recipe;

  const _RecipeCard({required this.recipe});

  @override
  State<_RecipeCard> createState() => _RecipeCardState();
}

class _RecipeCardState extends State<_RecipeCard> {
  bool isLiked = false;
  int likeCount = 0;
  bool showComments = false;
  bool _isPurchased = false;
  bool _checkingPurchase = true;
  List<Map<String, dynamic>> comments = [];
  final TextEditingController _commentController = TextEditingController();
  final user = FirebaseAuth.instance.currentUser;

  @override
  void initState() {
    super.initState();
    isLiked = widget.recipe.likedBy.contains(user?.uid ?? '');
    likeCount = widget.recipe.likes;
    comments = List.from(widget.recipe.comments);
    _checkIfPurchased();
  }

  @override
  void didUpdateWidget(covariant _RecipeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.recipe.id == widget.recipe.id) {
      // Recipe was edited, update display
      isLiked = widget.recipe.likedBy.contains(user?.uid ?? '');
      likeCount = widget.recipe.likes;
      comments = List.from(widget.recipe.comments);
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _checkIfPurchased() async {
    if (user == null || !widget.recipe.isPremium) {
      setState(() => _checkingPurchase = false);
      return;
    }
    try {
      final snap = await FirebaseFirestore.instance
          .collection('transactions')
          .where('userId', isEqualTo: user!.uid)
          .where('recipeId', isEqualTo: widget.recipe.id)
          .where('status', isEqualTo: 'completed')
          .limit(1)
          .get();
      if (mounted) {
        setState(() {
          _isPurchased = snap.docs.isNotEmpty;
          _checkingPurchase = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _checkingPurchase = false);
    }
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
      await ChefService.addComment(widget.recipe.id, user!.uid,
          user!.displayName ?? user!.email ?? 'User', _commentController.text.trim());
      setState(() {
        comments.add({
          'userId': user!.uid,
          'userName': user!.displayName ?? user!.email ?? 'User',
          'text': _commentController.text.trim(),
          'timestamp': DateTime.now(),
        });
        _commentController.clear();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to add comment: $e')));
      }
    }
  }

  Future<void> _deleteRecipe() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Recipe'),
        content: const Text('Are you sure you want to delete this recipe? This action cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    ) ?? false;

    if (!confirmed) return;

    try {
      await ChefService.deleteRecipe(widget.recipe.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Recipe deleted successfully')),
        );
        // Rebuild the parent feed by triggering a state change on the card
        // The FutureBuilder above will re-fetch and the card will be gone
        setState(() {});
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete recipe: $e')),
        );
      }
    }
  }

  Future<void> _reportRecipe() async {
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to report content.')),
      );
      return;
    }

    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Report Recipe'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Why are you reporting this recipe?'),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Reason for report...',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Report'),
          ),
        ],
      ),
    ) ?? false;

    if (!confirmed || reasonController.text.trim().isEmpty) {
      reasonController.dispose();
      return;
    }

    try {
      await FirebaseFirestore.instance.collection('reported_content').add({
        'contentId': widget.recipe.id,
        'contentType': 'recipe',
        'title': widget.recipe.title,
        'reason': reasonController.text.trim(),
        'reportedBy': user!.uid,
        'reportCount': 1,
        'reportedAt': Timestamp.now(),
        'status': 'pending',
      });

      reasonController.dispose();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Recipe reported successfully')),
        );
      }
    } catch (e) {
      reasonController.dispose();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to report recipe: $e')),
        );
      }
    }
  }

  /// Called when user taps the card image or title
  void _onTapRecipe() {
    // Not premium â†’ go straight to detail
    if (!widget.recipe.isPremium) {
      _openDetail();
      return;
    }

    // Premium + already purchased â†’ go to detail
    if (_isPurchased) {
      _openDetail();
      return;
    }

    // Premium + NOT purchased â†’ show payment modal
    _showPaymentModal();
  }

  void _openDetail() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => RecipeDetailScreen(recipe: widget.recipe)),
    );
  }

  void _showPaymentModal() {
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to purchase recipes.')),
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PaymentModal(
        recipe: widget.recipe,
        userId: user!.uid,
        onPurchaseSuccess: () {
          if (mounted) {
            // Immediately update purchase status and refresh
            setState(() {
              _isPurchased = true;
              _checkingPurchase = false;
            });
          }
          _openDetail();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPremiumLocked = widget.recipe.isPremium && !_isPurchased;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // â”€â”€ Image (always visible, lock overlay if premium & not purchased) â”€â”€
          GestureDetector(
            onTap: _onTapRecipe,
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(18)),
                  child: _RecipeImage(
                      imageUrl: widget.recipe.imageUrl, height: 180),
                ),
                // Lock overlay for premium-locked recipes
                if (isPremiumLocked && !_checkingPurchase)
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(18)),
                      child: Container(
                        color: Colors.black.withOpacity(0.45),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.lock,
                                color: Colors.white, size: 40),
                            const SizedBox(height: 8),
                            Text(
                              'Premium Recipe',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                shadows: [
                                  Shadow(
                                      blurRadius: 4,
                                      color: Colors.black.withOpacity(0.6))
                                ],
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Tap to unlock for PHP ${(widget.recipe.premiumPrice ?? 0).toStringAsFixed(2)}',
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                // Loading indicator while checking purchase status
                if (_checkingPurchase && widget.recipe.isPremium)
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(18)),
                      child: Container(
                        color: Colors.black.withOpacity(0.2),
                        child: const Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // â”€â”€ Card body â”€â”€
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                          color: _isPurchased
                              ? Colors.green.shade50
                              : Colors.amber.shade100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _isPurchased
                                  ? Icons.check_circle
                                  : Icons.lock,
                              size: 14,
                              color: _isPurchased
                                  ? Colors.green
                                  : Colors.orange.shade900,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _isPurchased ? 'Purchased' : 'Premium',
                              style: TextStyle(
                                color: _isPurchased
                                    ? Colors.green
                                    : Colors.orange.shade900,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: _onTapRecipe,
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
                Row(
                  children: [
                    const Icon(Icons.timer, size: 16, color: Colors.grey),
                    const SizedBox(width: 6),
                    Text('${widget.recipe.cookTime.toInt()} min',
                        style: TextStyle(color: Colors.grey.shade700)),
                    const SizedBox(width: 18),
                    const Icon(Icons.person, size: 16, color: Colors.grey),
                    const SizedBox(width: 6),
                    Text(widget.recipe.chefName,
                        style: TextStyle(color: Colors.grey.shade700)),
                    const Spacer(),
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert, color: Colors.grey),
                      onSelected: (value) {
                        if (value == 'edit') {
                          showDialog(
                            context: context,
                            builder: (_) => RecipeEditorDialog(recipe: widget.recipe),
                          ).then((_) {
                            if (mounted) setState(() {});
                          });
                        } else if (value == 'delete') {
                          _deleteRecipe();
                        } else if (value == 'report') {
                          _reportRecipe();
                        }
                      },
                      itemBuilder: (BuildContext context) {
                        final isOwner = user?.uid == widget.recipe.chefId;
                        if (isOwner) {
                          return [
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
                          ];
                        }
                        return [
                          const PopupMenuItem(
                            value: 'report',
                            child: Row(
                              children: [
                                Icon(Icons.flag, size: 18, color: Colors.red),
                                SizedBox(width: 8),
                                Text('Report', style: TextStyle(color: Colors.red)),
                              ],
                            ),
                          ),
                        ];
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Like / Comment row
                // For premium locked: show purchase button instead of like/comment
                if (isPremiumLocked && !_checkingPurchase)
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _showPaymentModal,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      icon: const Icon(Icons.lock_open,
                          color: Colors.white, size: 18),
                      label: Text(
                        'Unlock for PHP ${(widget.recipe.premiumPrice ?? 0).toStringAsFixed(2)}',
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w600),
                      ),
                    ),
                  )
                else
                  Row(
                    children: [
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
                    ],
                  ),

                // Comments section (only visible when not locked)
                if (showComments && !isPremiumLocked) ...[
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
                              child: Text(
                                (comment['userName'] as String?)
                                        ?.substring(0, 1)
                                        .toUpperCase() ??
                                    'U',
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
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
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _commentController,
                          decoration: const InputDecoration(
                            hintText: 'Add a comment...',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.send, color: Colors.orange),
                        onPressed: _addComment,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// RECIPE UPLOAD TAB
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _RecipeUploadTab extends StatefulWidget {
  final String chefId;
  final String chefName;

  const _RecipeUploadTab({required this.chefId, required this.chefName});

  @override
  State<_RecipeUploadTab> createState() => _RecipeUploadTabState();
}

class _RecipeUploadTabState extends State<_RecipeUploadTab> {
  int _currentStep = 0;
  bool _isSubmitting = false;
  bool _uploadingImage = false;
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _imageUrlController = TextEditingController();
  final _ingredientControllers = <TextEditingController>[];
  final _stepInstructions = <_RecipeStep>[];
  final ImagePicker _picker = ImagePicker();
  XFile? _pickedImage;
  Uint8List? _pickedImageData;
  String? _uploadedImageUrl;
  double _cookTime = 25;
  String _category = 'Food';

  static const _categories = ['Food', 'Drink'];

  @override
  void initState() {
    super.initState();
    _ingredientControllers.add(TextEditingController());
    _stepInstructions.add(_RecipeStep(instruction: '', photoUrl: ''));
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _imageUrlController.dispose();
    for (final controller in _ingredientControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<String?> _uploadCoverImage(XFile imageFile, Uint8List bytes) async {
    try {
      final contentType =
          imageFile.name.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg';
      final ref = FirebaseStorage.instance
          .ref()
          .child('recipe_covers')
          .child(widget.chefId)
          .child('${DateTime.now().millisecondsSinceEpoch}_${imageFile.name}');
      final uploadTask = ref.putData(bytes, SettableMetadata(contentType: contentType));
      final snapshot = await uploadTask;
      return await snapshot.ref.getDownloadURL();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Image upload failed: $e')));
      }
      return null;
    }
  }

  Future<void> _selectCoverImage() async {
    final pickedImage =
        await _picker.pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 70);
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
    if (_titleController.text.trim().isEmpty ||
        _descriptionController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please fill in all required fields.')));
      return;
    }

    final ingredients = _ingredientControllers
        .map((c) => c.text.trim())
        .where((v) => v.isNotEmpty)
        .toList();
    final instructions = _stepInstructions
        .map((s) => s.instruction.trim())
        .where((v) => v.isNotEmpty)
        .toList();
    final stepPhotos = _stepInstructions
        .map((s) => s.photoUrl.trim())
        .where((v) => v.isNotEmpty)
        .toList();

    if (ingredients.isEmpty || instructions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Add at least one ingredient and one preparation step.')));
      return;
    }

    if (_uploadingImage) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content:
              Text('Please wait for the cover image upload to finish.')));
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
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Recipe uploaded successfully!')));
        setState(() {
          _currentStep = 0;
          _titleController.clear();
          _descriptionController.clear();
          _imageUrlController.clear();
          _cookTime = 25;
          _category = 'Food';
          for (final c in _ingredientControllers) {
            c.dispose();
          }
          _ingredientControllers.clear();
          _ingredientControllers.add(TextEditingController());
          _stepInstructions.clear();
          _stepInstructions.add(_RecipeStep(instruction: '', photoUrl: ''));
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Upload failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Upload Recipe',
            style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.orange)),
        const SizedBox(height: 8),
        const Text('Follow the two-step form to submit your recipe.',
            style: TextStyle(color: Colors.black87)),
        const SizedBox(height: 24),
        _buildStepIndicator(),
        const SizedBox(height: 20),
        if (_currentStep == 0) _buildBasicInfoStep(),
        if (_currentStep == 1) _buildIngredientsStep(),
        const SizedBox(height: 24),
        Row(
          children: [
            if (_currentStep > 0)
              Expanded(
                child: OutlinedButton(
                  onPressed: _isSubmitting
                      ? null
                      : () => setState(() => _currentStep--),
                  child: const Text('Back'),
                ),
              ),
            if (_currentStep > 0) const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: _isSubmitting || _uploadingImage
                    ? null
                    : () {
                        if (_currentStep == 0) {
                          setState(() => _currentStep = 1);
                        } else {
                          _saveRecipe();
                        }
                      },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                child: _isSubmitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                    : Text(_currentStep == 1 ? 'Submit Recipe' : 'Continue'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStepIndicator() {
    return Row(
      children: [
        _buildStepBubble(0, 'Basics'),
        Expanded(child: Container(height: 1, color: Colors.orange.shade100)),
        _buildStepBubble(1, 'Ingredients'),
      ],
    );
  }

  Widget _buildStepBubble(int step, String label) {
    final isSelected = _currentStep == step;
    return Row(
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor:
              isSelected ? Colors.orange : Colors.orange.shade100,
          child: Text('${step + 1}',
              style: TextStyle(
                  color:
                      isSelected ? Colors.white : Colors.orange.shade900)),
        ),
        const SizedBox(width: 8),
        Text(label,
            style: TextStyle(
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _buildBasicInfoStep() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildTextField(
                  controller: _imageUrlController, label: 'Cover Photo URL'),
            ),
            const SizedBox(width: 12),
            ElevatedButton.icon(
              onPressed: _selectCoverImage,
              style:
                  ElevatedButton.styleFrom(backgroundColor: Colors.orange),
              icon: const Icon(Icons.photo_library),
              label: const Text('Choose File'),
            ),
          ],
        ),
        if (_pickedImageData != null ||
            _imageUrlController.text.trim().isNotEmpty) ...[
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Container(
              color: Colors.orange.shade50,
              child: Stack(
                children: [
                  _pickedImageData != null
                      ? Image.memory(_pickedImageData!,
                          height: 180,
                          width: double.infinity,
                          fit: BoxFit.cover)
                      : Image.network(
                          _imageUrlController.text.trim(),
                          height: 180,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            height: 180,
                            color: Colors.orange.shade100,
                            child: const Center(
                                child: Icon(Icons.broken_image,
                                    size: 48, color: Colors.orange)),
                          ),
                        ),
                  if (_uploadingImage)
                    Positioned.fill(
                      child: Container(
                        color: Colors.black.withOpacity(0.4),
                        child: const Center(
                          child: SizedBox(
                            width: 40,
                            height: 40,
                            child: CircularProgressIndicator(
                                color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        _buildTextField(controller: _titleController, label: 'Food Name'),
        const SizedBox(height: 12),
        _buildTextField(
            controller: _descriptionController,
            label: 'Description',
            maxLines: 4),
        const SizedBox(height: 12),
        _buildDropdownField(),
        const SizedBox(height: 24),
        _buildCookTimeSlider(),
      ],
    );
  }

  Widget _buildIngredientsStep() {
    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text('Ingredients',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.orange.shade700)),
        ),
        const SizedBox(height: 12),
        ..._ingredientControllers.map((controller) {
          final index = _ingredientControllers.indexOf(controller);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    decoration: InputDecoration(
                      hintText: 'Ingredient ${index + 1}',
                      filled: true,
                      fillColor: Colors.orange.shade50,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none),
                    ),
                  ),
                ),
                if (_ingredientControllers.length > 1)
                  IconButton(
                    icon: const Icon(Icons.remove_circle, color: Colors.red),
                    onPressed: () => setState(() {
                      controller.dispose();
                      _ingredientControllers.removeAt(index);
                    }),
                  ),
              ],
            ),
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
                  color: Colors.orange.shade700)),
        ),
        const SizedBox(height: 12),
        ..._stepInstructions.map((step) {
          final index = _stepInstructions.indexOf(step);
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
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Step ${index + 1}',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      if (_stepInstructions.length > 1)
                        IconButton(
                          icon: const Icon(Icons.remove_circle,
                              color: Colors.red),
                          onPressed: () =>
                              setState(() => _stepInstructions.removeAt(index)),
                        ),
                    ],
                  ),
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
                    onChanged: (value) => step.instruction = value,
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
                    onChanged: (value) => step.photoUrl = value,
                  ),
                ],
              ),
            ),
          );
        }),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => setState(() =>
                _stepInstructions.add(_RecipeStep(instruction: '', photoUrl: ''))),
            icon: const Icon(Icons.add, color: Colors.orange),
            label:
                const Text('Add Step', style: TextStyle(color: Colors.orange)),
          ),
        ),
      ],
    );
  }

  Widget _buildTextField(
      {required TextEditingController controller,
      required String label,
      int maxLines = 1}) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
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

  Widget _buildDropdownField() {
    return InputDecorator(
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
          items: _categories
              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
              .toList(),
          onChanged: (value) {
            if (value != null) setState(() => _category = value);
          },
        ),
      ),
    );
  }

  Widget _buildCookTimeSlider() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Cooking Duration: ${_cookTime.toInt()} minutes',
            style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.orange.shade700)),
        Slider(
          value: _cookTime,
          min: 5,
          max: 120,
          divisions: 23,
          activeColor: Colors.orange,
          onChanged: (value) => setState(() => _cookTime = value),
        ),
      ],
    );
  }
}

class _RecipeStep {
  String instruction;
  String photoUrl;
  _RecipeStep({required this.instruction, required this.photoUrl});
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// NOTIFICATION BADGE ICON (for bottom nav)
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _NotificationBadgeIcon extends StatelessWidget {
  final String uid;
  const _NotificationBadgeIcon({required this.uid});

  @override
  Widget build(BuildContext context) {
    if (uid.isEmpty) return const Icon(Icons.notifications);
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('notifications')
          .where('recipientId', isEqualTo: uid)
          .where('isRead', isEqualTo: false)
          .snapshots(),
      builder: (context, snapshot) {
        final count = snapshot.data?.docs.length ?? 0;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            const Icon(Icons.notifications),
            if (count > 0)
              Positioned(
                top: -4,
                right: -4,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                  constraints:
                      const BoxConstraints(minWidth: 16, minHeight: 16),
                  child: Text(
                    count > 99 ? '99+' : '$count',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// NOTIFICATIONS TAB
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _NotificationsTab extends StatelessWidget {
  const _NotificationsTab();

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return const Center(child: Text('Sign in to see notifications.'));
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('notifications')
          .where('recipientId', isEqualTo: uid)
          .limit(50)
          .snapshots(),
      builder: (context, snapshot) {
        // Sort client-side â€” avoids needing a Firestore composite index
        final docs = [...(snapshot.data?.docs ?? [])];
        docs.sort((a, b) {
          final aTs = (a.data() as Map)['createdAt'] as Timestamp?;
          final bTs = (b.data() as Map)['createdAt'] as Timestamp?;
          if (aTs == null && bTs == null) return 0;
          if (aTs == null) return 1;
          if (bTs == null) return -1;
          return bTs.compareTo(aTs);
        });

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Notifications',
                style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange)),
            const SizedBox(height: 8),
            const Text('Likes and comments on your recipes.',
                style: TextStyle(color: Colors.black87)),
            const SizedBox(height: 24),
            if (docs.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 48),
                  child: Column(
                    children: [
                      Icon(Icons.notifications_none,
                          size: 64, color: Colors.orange.shade200),
                      const SizedBox(height: 16),
                      const Text('No notifications yet.',
                          style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                ),
              )
            else
              ...docs.map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final type = data['type'] as String? ?? 'like';
                final actorName = data['actorName'] as String? ?? 'Someone';
                final recipeTitle = data['recipeTitle'] as String? ?? 'your recipe';
                final isRead = data['isRead'] as bool? ?? false;
                final ts = data['createdAt'] as Timestamp?;
                final time = ts != null ? _timeAgo(ts.toDate()) : '';

                final isLike = type == 'like';
                final isComment = type == 'comment';
                final isApproved = type == 'application_approved';
                final isRejected = type == 'application_rejected';
                final displayTitle = isLike
                    ? '$actorName liked "$recipeTitle"'
                    : isComment
                        ? '$actorName commented on "$recipeTitle"'
                        : isApproved
                            ? 'Your chef application was approved.'
                            : isRejected
                                ? 'Your chef application was rejected.'
                                : data['message'] as String? ?? 'You have a new notification.';
                final icon = isLike
                    ? Icons.favorite
                    : isComment
                        ? Icons.comment
                        : isApproved
                            ? Icons.verified_user
                            : isRejected
                                ? Icons.cancel
                                : Icons.notifications;
                final iconColor = isLike
                    ? Colors.red
                    : isComment
                        ? Colors.blue
                        : isApproved
                            ? Colors.green
                            : isRejected
                                ? Colors.red
                                : Colors.orange;
                final subtitleText = (data['message'] as String?)?.isNotEmpty == true
                    ? data['message'] as String?
                    : time;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  color: isRead ? Colors.white : Colors.orange.shade50,
                  child: ListTile(
                    onTap: () {
                      // Mark as read
                      doc.reference.update({'isRead': true});
                    },
                    leading: CircleAvatar(
                      backgroundColor:
                          iconColor.withOpacity(0.15),
                      child: Icon(
                        icon,
                        color: iconColor,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      displayTitle,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight:
                            isRead ? FontWeight.normal : FontWeight.w600,
                      ),
                    ),
                    subtitle: subtitleText != null
                        ? Text(subtitleText,
                            style: const TextStyle(
                                fontSize: 12, color: Colors.grey))
                        : null,
                    trailing: !isRead
                        ? Container(
                            width: 10,
                            height: 10,
                            decoration: const BoxDecoration(
                              color: Colors.orange,
                              shape: BoxShape.circle,
                            ),
                          )
                        : null,
                  ),
                );
              }),
          ],
        );
      },
    );
  }

  String _timeAgo(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inSeconds < 60) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${date.day}/${date.month}/${date.year}';
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// PROFILE TAB
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _ProfileTab extends StatefulWidget {
  final String userId;
  final VoidCallback? onPhotoUpdated;

  const _ProfileTab({required this.userId, this.onPhotoUpdated});

  @override
  State<_ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<_ProfileTab> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _photoUrlController = TextEditingController();
  bool _uploadingImage = false;
  bool _isUpdatingPhotoFromUrl = false;
  Future<Map<String, dynamic>>? _profileFuture;

  @override
  void initState() {
    super.initState();
    _profileFuture = _loadProfileData();
  }

  @override
  void dispose() {
    _photoUrlController.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _loadProfileData() async {
    if (widget.userId.isEmpty) {
      return {
        'profile': null,
        'myRecipes': <Recipe>[],
        'purchasedRecipes': <Recipe>[],
        'userTransactions': <AdminTransaction>[],
        'application': null
      };
    }
    final profile = await UserService.getUserProfile(widget.userId);
    final myRecipes = await ChefService.getChefRecipes(widget.userId);
    final purchasedRecipes = await ChefService.getPurchasedRecipes(widget.userId);
    final userTransactions = await ChefService.getUserTransactions(widget.userId);
    final application = await UserService.getChefApplicationStatus(widget.userId);
    return {
      'profile': profile,
      'myRecipes': myRecipes,
      'purchasedRecipes': purchasedRecipes,
      'userTransactions': userTransactions,
      'application': application,
    };
  }

  Future<void> _changeProfilePicture() async {
    try {
      final pickedImage = await _picker.pickImage(
          source: ImageSource.gallery, maxWidth: 800, imageQuality: 80);
      if (pickedImage == null) return;
      setState(() => _uploadingImage = true);
      final bytes = await pickedImage.readAsBytes();
      final contentType = pickedImage.name.toLowerCase().endsWith('.png')
          ? 'image/png'
          : 'image/jpeg';
      final ref = FirebaseStorage.instance
          .ref()
          .child('profile_pictures')
          .child(widget.userId)
          .child('${DateTime.now().millisecondsSinceEpoch}_${pickedImage.name}');
      final snapshot =
          await ref.putData(bytes, SettableMetadata(contentType: contentType));
      final imageUrl = await snapshot.ref.getDownloadURL();
      await UserService.updateUserProfilePhoto(widget.userId, imageUrl);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profile picture updated.')));
      setState(() {
        _uploadingImage = false;
        _profileFuture = _loadProfileData();
      });
      widget.onPhotoUpdated?.call();
    } catch (e) {
      if (mounted) {
        setState(() => _uploadingImage = false);
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to update profile picture: $e')));
      }
    }
  }

  Future<void> _updateProfilePictureByUrl() async {
    final url = _photoUrlController.text.trim();
    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter a valid profile photo URL.')));
      return;
    }
    setState(() => _isUpdatingPhotoFromUrl = true);
    try {
      await UserService.updateUserProfilePhoto(widget.userId, url);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profile photo URL saved.')));
      setState(() {
        _isUpdatingPhotoFromUrl = false;
        _profileFuture = _loadProfileData();
        _photoUrlController.clear();
      });
      widget.onPhotoUpdated?.call();
    } catch (e) {
      if (mounted) {
        setState(() => _isUpdatingPhotoFromUrl = false);
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to update profile photo URL: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _profileFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }
        final data = snapshot.data ?? {};
        final profile = data['profile'] as Map<String, dynamic>?;
        final recipes = data['myRecipes'] as List<Recipe>? ?? [];
        final purchases = data['purchasedRecipes'] as List<Recipe>? ?? [];
        final userTransactions = data['userTransactions'] as List<AdminTransaction>? ?? [];
        final application = data['application'] as Map<String, dynamic>?;

        final authUser = FirebaseAuth.instance.currentUser;
        final String displayName =
            (profile?['displayName'] as String?)?.isNotEmpty == true
                ? profile!['displayName']
                : (profile?['email'] as String?)?.split('@').first?.isNotEmpty == true
                    ? profile!['email'].split('@').first
                    : authUser?.displayName?.isNotEmpty == true
                        ? authUser!.displayName!
                        : authUser?.email?.split('@').first ?? 'Guest';

        final String email = (profile?['email'] as String?)?.isNotEmpty == true
            ? profile!['email']
            : authUser?.email ?? 'No email';

        final String photoUrl = profile?['photoUrl'] ?? '';
        final String avatarLabel =
            displayName.isNotEmpty ? displayName[0].toUpperCase() : 'G';

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Profile',
                style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange)),
            const SizedBox(height: 8),
            const Text('Manage your account and chef application.',
                style: TextStyle(color: Colors.black87)),
            const SizedBox(height: 24),
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Stack(
                          alignment: Alignment.bottomRight,
                          children: [
                            CircleAvatar(
                              radius: 42,
                              backgroundColor: Colors.orange.shade100,
                              backgroundImage: photoUrl.isNotEmpty
                                  ? NetworkImage(photoUrl)
                                  : null,
                              child: photoUrl.isEmpty
                                  ? Text(avatarLabel,
                                      style: const TextStyle(
                                          fontSize: 28, color: Colors.orange))
                                  : null,
                            ),
                            InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: _uploadingImage
                                  ? null
                                  : _changeProfilePicture,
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
                              Text(displayName,
                                  style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(height: 6),
                              Text(email,
                                  style: const TextStyle(color: Colors.grey)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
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
                            onPressed: _isUpdatingPhotoFromUrl
                                ? null
                                : _updateProfilePictureByUrl,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.orange,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                              padding:
                                  const EdgeInsets.symmetric(vertical: 14),
                            ),
                            icon: _isUpdatingPhotoFromUrl
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: Colors.white))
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
                    Row(
                      children: [
                        _ProfileStat(
                            title: 'My Recipes',
                            value: recipes.length.toString()),
                        const SizedBox(width: 16),
                        _ProfileStat(
                            title: 'Purchases',
                            value: purchases.length.toString()),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _ProfileStat(
                            title: 'Total Spent',
                            value: 'PHP ${userTransactions.fold<double>(0, (sum, t) => sum + t.amount).toStringAsFixed(2)}'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            if (application != null) ...[
              _ApplicationStatusCard(application: application),
              if ((application['status'] as String? ?? 'pending').toLowerCase() == 'rejected') ...[
                const SizedBox(height: 12),
                _ApplyChefButton(
                  userId: widget.userId,
                  displayName: displayName,
                  email: email,
                  buttonLabel: 'Submit Another Application',
                  onSubmitted: () => setState(() {}),
                ),
              ],
            ] else ...[
              _ApplyChefButton(
                userId: widget.userId,
                displayName: displayName,
                email: email,
                buttonLabel: 'Apply to Become a Verified Chef',
                onSubmitted: () => setState(() {}),
              ),
            ],
            const SizedBox(height: 20),
            const Text('My Recipes',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            if (recipes.isEmpty)
              const Text('You have not posted any recipes yet.')
            else
              ...recipes.map((recipe) => _ProfileRecipeCard(recipe: recipe)),
            const SizedBox(height: 24),
            const Text('Payment History',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            if (userTransactions.isEmpty)
              const Text('No payment history yet.')
            else
              ...userTransactions.map((transaction) => _UserTransactionCard(transaction: transaction)),
            const SizedBox(height: 24),
            const Text('Purchased Recipes',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            if (purchases.isEmpty)
              const Text(
                  'No purchases yet. Browse the home tab to find recipes.')
            else
              ...purchases.map((recipe) => _RecipeCard(recipe: recipe)),
          ],
        );
      },
    );
  }
}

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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 8),
            Text(value,
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}

class _ProfileRecipeCard extends StatelessWidget {
  final Recipe recipe;

  const _ProfileRecipeCard({required this.recipe});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => RecipeDetailScreen(recipe: recipe)),
        ),
        borderRadius: BorderRadius.circular(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (recipe.imageUrl.isNotEmpty)
              ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(18)),
                child: Image.network(
                  recipe.imageUrl,
                  height: 160,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: 160,
                    color: Colors.orange.shade50,
                    child: const Center(
                        child: Icon(Icons.fastfood,
                            size: 48, color: Colors.orange)),
                  ),
                ),
              )
            else
              Container(
                height: 160,
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(18)),
                ),
                child: const Center(
                    child:
                        Icon(Icons.fastfood, size: 48, color: Colors.orange)),
              ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(recipe.category,
                            style: TextStyle(
                                color: Colors.orange.shade800,
                                fontSize: 12,
                                fontWeight: FontWeight.w600)),
                      ),
                      const Spacer(),
                      if (recipe.isPremium)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade100,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text('Premium',
                              style: TextStyle(
                                  color: Colors.orange.shade900,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(recipe.title,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(recipe.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.black54, fontSize: 13)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(Icons.timer, size: 14, color: Colors.grey),
                      const SizedBox(width: 4),
                      Text('${recipe.cookTime.toInt()} min',
                          style: TextStyle(
                              color: Colors.grey.shade600, fontSize: 12)),
                      const SizedBox(width: 14),
                      const Icon(Icons.person, size: 14, color: Colors.grey),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(recipe.chefName,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: Colors.grey.shade600, fontSize: 12)),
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

class _ApplicationStatusCard extends StatelessWidget {
  final Map<String, dynamic> application;

  const _ApplicationStatusCard({required this.application});

  @override
  Widget build(BuildContext context) {
    final status = application['status'] ?? 'pending';
    final validIdUrl = application['validIdUrl'] ?? '';
    final credentialsUrl = application['credentialsUrl'] ?? '';
    final sampleUrls =
        List<String>.from(application['sampleRecipeUrls'] ?? []);

    return Card(
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Chef Application',
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange)),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text('Status: ',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _statusColor(status).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status.toString().toUpperCase(),
                    style: TextStyle(
                        color: _statusColor(status),
                        fontWeight: FontWeight.w700,
                        fontSize: 13),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Text('Bio', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(application['bio'] ?? '',
                style: const TextStyle(color: Colors.black87)),
            const SizedBox(height: 16),
            if (validIdUrl.isNotEmpty) ...[
              const Text('Valid ID',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              _ApplicationImage(url: validIdUrl),
              const SizedBox(height: 16),
            ],
            if (credentialsUrl.isNotEmpty) ...[
              const Text('Credentials',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              _ApplicationImage(url: credentialsUrl),
              const SizedBox(height: 16),
            ],
            if (sampleUrls.isNotEmpty) ...[
              const Text('Sample Recipes',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              ...sampleUrls.map((url) {
                final isImage = url.startsWith('data:image') ||
                    url.contains('.jpg') ||
                    url.contains('.jpeg') ||
                    url.contains('.png') ||
                    url.contains('.webp');
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: isImage
                      ? _ApplicationImage(url: url)
                      : Text(url,
                          style: const TextStyle(color: Colors.blueAccent),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 2),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }
}

class _ApplicationImage extends StatelessWidget {
  final String url;

  const _ApplicationImage({required this.url});

  @override
  Widget build(BuildContext context) {
    Widget imageWidget;
    if (url.startsWith('data:image')) {
      try {
        final base64Str = url.substring(url.indexOf(',') + 1);
        final bytes = base64Decode(base64Str);
        imageWidget = Image.memory(bytes, fit: BoxFit.contain, width: double.infinity);
      } catch (_) {
        imageWidget = const Center(
            child: Text('Could not decode image',
                style: TextStyle(color: Colors.grey)));
      }
    } else if (url.startsWith('http')) {
      imageWidget = Image.network(url,
          fit: BoxFit.contain,
          width: double.infinity,
          errorBuilder: (_, __, ___) =>
              const Center(child: Icon(Icons.broken_image, size: 48, color: Colors.orange)));
    } else {
      imageWidget = const Center(
          child: Text('No image available', style: TextStyle(color: Colors.grey)));
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxHeight: 220),
        color: Colors.orange.shade50,
        child: imageWidget,
      ),
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// APPLY CHEF BUTTON â€” shows form on tap
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _ApplyChefButton extends StatefulWidget {
  final String userId;
  final String displayName;
  final String email;
  final String buttonLabel;
  final VoidCallback onSubmitted;

  const _ApplyChefButton({
    required this.userId,
    required this.displayName,
    required this.email,
    required this.buttonLabel,
    required this.onSubmitted,
  });

  @override
  State<_ApplyChefButton> createState() => _ApplyChefButtonState();
}

class _ApplyChefButtonState extends State<_ApplyChefButton> {
  bool _showForm = false;

  void _handleSubmitted() {
    setState(() => _showForm = false);
    widget.onSubmitted();
  }

  @override
  Widget build(BuildContext context) {
    if (!_showForm) {
      return SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: () => setState(() => _showForm = true),
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: Colors.orange, width: 1.5),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
          icon: const Icon(Icons.verified_user, color: Colors.orange),
          label: Text(
            widget.buttonLabel,
            style: const TextStyle(
                color: Colors.orange,
                fontWeight: FontWeight.w600,
                fontSize: 15),
          ),
        ),
      );
    }
    return _ChefApplicationForm(
      userId: widget.userId,
      displayName: widget.displayName,
      email: widget.email,
      onSubmitted: _handleSubmitted,
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// CHEF APPLICATION FORM
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _ChefApplicationForm extends StatefulWidget {
  final String userId;
  final String displayName;
  final String email;
  final VoidCallback onSubmitted;

  const _ChefApplicationForm(
      {required this.userId,
      required this.displayName,
      required this.email,
      required this.onSubmitted});

  @override
  State<_ChefApplicationForm> createState() => _ChefApplicationFormState();
}

class _ChefApplicationFormState extends State<_ChefApplicationForm> {
  final _bioController = TextEditingController();
  final _idUrlController = TextEditingController();
  final _credentialsUrlController = TextEditingController();
  final _sampleRecipeControllers = <TextEditingController>[
    TextEditingController()
  ];
  bool _isSubmitting = false;

  final ImagePicker _picker = ImagePicker();
  Uint8List? _idImageBytes;
  bool _uploadingId = false;
  Uint8List? _credImageBytes;
  bool _uploadingCred = false;

  @override
  void dispose() {
    _bioController.dispose();
    _idUrlController.dispose();
    _credentialsUrlController.dispose();
    for (final c in _sampleRecipeControllers) c.dispose();
    super.dispose();
  }

  Future<String?> _uploadImage(XFile file, Uint8List bytes, String folder) async {
    try {
      final contentType =
          file.name.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg';
      final ref = FirebaseStorage.instance
          .ref()
          .child(folder)
          .child(widget.userId)
          .child('${DateTime.now().millisecondsSinceEpoch}_${file.name}');
      final snapshot =
          await ref.putData(bytes, SettableMetadata(contentType: contentType));
      return await snapshot.ref.getDownloadURL();
    } catch (e) {
      return null;
    }
  }

  Future<void> _pickIdImage() async {
    final picked = await _picker.pickImage(
        source: ImageSource.gallery, maxWidth: 1024, imageQuality: 80);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    setState(() {
      _idImageBytes = bytes;
      _uploadingId = true;
    });
    final url = await _uploadImage(picked, bytes, 'chef_applications/ids');
    setState(() {
      _uploadingId = false;
      if (url != null) _idUrlController.text = url;
    });
  }

  Future<void> _pickCredImage() async {
    final picked = await _picker.pickImage(
        source: ImageSource.gallery, maxWidth: 1024, imageQuality: 80);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    setState(() {
      _credImageBytes = bytes;
      _uploadingCred = true;
    });
    final url =
        await _uploadImage(picked, bytes, 'chef_applications/credentials');
    setState(() {
      _uploadingCred = false;
      if (url != null) _credentialsUrlController.text = url;
    });
  }

  Future<void> _submitApplication() async {
    final sampleUrls = _sampleRecipeControllers
        .map((c) => c.text.trim())
        .where((url) => url.isNotEmpty)
        .toList();
    if (_bioController.text.trim().isEmpty ||
        _idUrlController.text.trim().isEmpty ||
        _credentialsUrlController.text.trim().isEmpty ||
        sampleUrls.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Please fill all fields and add at least one sample recipe URL.')));
      return;
    }
    // Show T&C before submitting
    final agreed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Row(children: [
            Icon(Icons.gavel, color: Colors.orange, size: 22),
            const SizedBox(width: 10),
            const Text('Terms & Conditions',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          ]),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'By submitting this application, you agree to the following:',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  const SizedBox(height: 14),
                  _TncRow(icon: Icons.upload_file, text: 'Your personal data (name, email, bio, valid ID, and credentials) will be collected and reviewed by the Dishcovery admin team for verification purposes.'),
                  _TncRow(icon: Icons.lock_outline, text: 'Your submitted documents will be stored securely and used solely for chef verification. They will not be shared with third parties.'),
                  _TncRow(icon: Icons.verified_user, text: 'Approval is not guaranteed. The admin team reserves the right to approve or reject any application at their discretion.'),
                  _TncRow(icon: Icons.star_outline, text: 'Once verified, you agree to follow Dishcovery content guidelines when uploading and selling premium recipes.'),
                  _TncRow(icon: Icons.monetization_on_outlined, text: 'A platform commission (currently 15%) will be deducted from all premium recipe sales as per the platform revenue policy.'),
                  _TncRow(icon: Icons.info_outline, text: 'Providing false or misleading information may result in permanent account suspension.'),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'By tapping "I Agree & Submit", you confirm that all information provided is accurate and that you have read and understood these terms.',
                      style: TextStyle(fontSize: 12, color: Colors.black87),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('I Agree & Submit', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );

    if (agreed != true) return;

    setState(() => _isSubmitting = true);
    try {
      await UserService.submitChefApplication(
        uid: widget.userId,
        name: widget.displayName,
        email: widget.email,
        bio: _bioController.text.trim(),
        validIdUrl: _idUrlController.text.trim(),
        credentialsUrl: _credentialsUrlController.text.trim(),
        sampleRecipeUrls: sampleUrls,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Application submitted. Await admin review.')));
        widget.onSubmitted();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Submission failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Apply to Become Verified Chef',
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange)),
            const SizedBox(height: 12),
            const Text(
                'Upload your documents and sample recipes to start the verification process.'),
            const SizedBox(height: 16),
            TextField(
              controller: _bioController,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'Bio / Chef Story',
                filled: true,
                fillColor: Colors.orange.shade50,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Valid ID', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            _ImagePickerField(
              controller: _idUrlController,
              imageBytes: _idImageBytes,
              uploading: _uploadingId,
              label: 'Valid ID URL',
              onPickImage: _pickIdImage,
            ),
            const SizedBox(height: 16),
            const Text('Certificates / Credentials',
                style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            _ImagePickerField(
              controller: _credentialsUrlController,
              imageBytes: _credImageBytes,
              uploading: _uploadingCred,
              label: 'Credentials URL',
              onPickImage: _pickCredImage,
            ),
            const SizedBox(height: 16),
            const Text('Sample Recipe URLs',
                style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            ..._sampleRecipeControllers.map((controller) {
              final index = _sampleRecipeControllers.indexOf(controller);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controller,
                        decoration: InputDecoration(
                          hintText: 'Recipe URL ${index + 1}',
                          filled: true,
                          fillColor: Colors.orange.shade50,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none),
                        ),
                      ),
                    ),
                    if (_sampleRecipeControllers.length > 1)
                      IconButton(
                        icon: const Icon(Icons.remove_circle, color: Colors.red),
                        onPressed: () => setState(() {
                          controller.dispose();
                          _sampleRecipeControllers.removeAt(index);
                        }),
                      ),
                  ],
                ),
              );
            }),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => setState(
                    () => _sampleRecipeControllers.add(TextEditingController())),
                icon: const Icon(Icons.add, color: Colors.orange),
                label: const Text('Add sample recipe',
                    style: TextStyle(color: Colors.orange)),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : _submitApplication,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                child: _isSubmitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                    : const Text('Submit Application'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ImagePickerField extends StatelessWidget {
  final TextEditingController controller;
  final Uint8List? imageBytes;
  final bool uploading;
  final String label;
  final VoidCallback onPickImage;

  const _ImagePickerField({
    required this.controller,
    required this.imageBytes,
    required this.uploading,
    required this.label,
    required this.onPickImage,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                decoration: InputDecoration(
                  labelText: label,
                  filled: true,
                  fillColor: Colors.orange.shade50,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none),
                ),
              ),
            ),
            const SizedBox(width: 10),
            ElevatedButton.icon(
              onPressed: uploading ? null : onPickImage,
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
              icon: uploading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2))
                  : const Icon(Icons.photo_library),
              label: const Text('Upload'),
            ),
          ],
        ),
        if (imageBytes != null) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              children: [
                Image.memory(imageBytes!,
                    height: 160, width: double.infinity, fit: BoxFit.cover),
                if (uploading)
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withOpacity(0.4),
                      child: const Center(
                          child: CircularProgressIndicator(color: Colors.white)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// RECIPE DETAIL SCREEN
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class RecipeDetailScreen extends StatefulWidget {
  final Recipe recipe;

  const RecipeDetailScreen({super.key, required this.recipe});

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  bool isLiked = false;
  int likeCount = 0;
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
      await ChefService.addComment(widget.recipe.id, user!.uid,
          user!.displayName ?? user!.email ?? 'User',
          _commentController.text.trim());
      setState(() {
        comments.add({
          'userId': user!.uid,
          'userName': user!.displayName ?? user!.email ?? 'User',
          'text': _commentController.text.trim(),
          'timestamp': DateTime.now(),
        });
        _commentController.clear();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to add comment: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recipe Details'),
        backgroundColor: Colors.orange,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GestureDetector(
            onTap: () {
              if (widget.recipe.imageUrl.isEmpty) return;
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => _FullScreenImageViewer(
                    imageUrl: widget.recipe.imageUrl,
                    title: widget.recipe.title,
                  ),
                ),
              );
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: [
                  _RecipeImage(imageUrl: widget.recipe.imageUrl, height: 250),
                  // Tap hint overlay
                  Positioned(
                    bottom: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.45),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.zoom_in,
                          color: Colors.white, size: 18),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(widget.recipe.title,
              style:
                  const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(widget.recipe.category,
                    style: TextStyle(
                        color: Colors.orange.shade800,
                        fontWeight: FontWeight.w600)),
              ),
              const Spacer(),
              const Icon(Icons.timer, size: 16, color: Colors.grey),
              const SizedBox(width: 6),
              Text('${widget.recipe.cookTime.toInt()} min',
                  style: TextStyle(color: Colors.grey.shade700)),
              const SizedBox(width: 18),
              const Icon(Icons.person, size: 16, color: Colors.grey),
              const SizedBox(width: 6),
              Text(widget.recipe.chefName,
                  style: TextStyle(color: Colors.grey.shade700)),
            ],
          ),
          const SizedBox(height: 16),
          Text(widget.recipe.description,
              style: const TextStyle(fontSize: 16, color: Colors.black87)),
          const SizedBox(height: 20),
          const Text('Ingredients',
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.orange)),
          const SizedBox(height: 8),
          ...widget.recipe.ingredients.map((ingredient) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    const Text('â€¢ ', style: TextStyle(fontSize: 16)),
                    Expanded(
                        child: Text(ingredient,
                            style: const TextStyle(fontSize: 16))),
                  ],
                ),
              )),
          const SizedBox(height: 20),
          const Text('Instructions',
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.orange)),
          const SizedBox(height: 8),
          ...widget.recipe.instructions.asMap().entries.map((entry) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${entry.key + 1}. ',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                    Expanded(
                        child: Text(entry.value,
                            style: const TextStyle(fontSize: 16))),
                  ],
                ),
              )),
          const SizedBox(height: 20),
          Row(
            children: [
              IconButton(
                icon: Icon(
                  isLiked ? Icons.favorite : Icons.favorite_border,
                  color: isLiked ? Colors.red : Colors.grey,
                ),
                onPressed: _toggleLike,
              ),
              Text('$likeCount likes'),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Comments',
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.orange)),
          const SizedBox(height: 8),
          ...comments.map((comment) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 20,
                      child: Text(
                          (comment['userName'] as String?)
                                  ?.substring(0, 1)
                                  .toUpperCase() ??
                              'U'),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(comment['userName'] ?? 'User',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                          Text(comment['text'] ?? ''),
                        ],
                      ),
                    ),
                  ],
                ),
              )),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _commentController,
                  decoration: const InputDecoration(
                    hintText: 'Add a comment...',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.send, color: Colors.orange),
                onPressed: _addComment,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// FULL SCREEN IMAGE VIEWER
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _FullScreenImageViewer extends StatelessWidget {
  final String imageUrl;
  final String title;

  const _FullScreenImageViewer({
    required this.imageUrl,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(title,
            style: const TextStyle(color: Colors.white, fontSize: 16)),
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.5,
          maxScale: 4.0,
          child: Image.network(
            imageUrl,
            fit: BoxFit.contain,
            loadingBuilder: (context, child, progress) {
              if (progress == null) return child;
              return const CircularProgressIndicator(color: Colors.orange);
            },
            errorBuilder: (_, __, ___) => const Icon(
              Icons.broken_image,
              color: Colors.white54,
              size: 64,
            ),
          ),
        ),
      ),
    );
  }
}


// T&C ROW WIDGET
class _TncRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _TncRow({required this.icon, required this.text});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: Colors.orange),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13, color: Colors.black87))),
        ],
      ),
    );
  }
}

// USER TRANSACTION CARD WIDGET
class _UserTransactionCard extends StatelessWidget {
  final AdminTransaction transaction;
  const _UserTransactionCard({required this.transaction});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 1,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.green.shade50,
          child: const Icon(Icons.receipt_long, color: Colors.green),
        ),
        title: Text(
          transaction.recipeTitle.isNotEmpty
              ? transaction.recipeTitle
              : transaction.type,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              'Chef: ${transaction.chefName}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 2),
            Text(
              '${transaction.date.toLocal().toString().split(' ').first} • ${transaction.status}',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              'PHP ${transaction.amount.toStringAsFixed(2)}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.green,
                fontSize: 16,
              ),
            ),
            Text(
              transaction.status == 'completed' ? 'Paid' : 'Pending',
              style: TextStyle(
                fontSize: 11,
                color: transaction.status == 'completed' 
                    ? Colors.green.shade700 
                    : Colors.orange.shade700,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
